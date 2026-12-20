using System;
using System.Collections.Generic;
using System.Globalization;
using System.IO;
using System.Linq;
using System.Security.Cryptography;
using System.Text;
using System.Text.RegularExpressions;
using System.Threading;

namespace Companion
{
    public sealed class ShortcutInfo
    {
        public string Chord { get; private set; }
        public string Label { get; private set; }
        internal byte[] Cipher;
        internal ShortcutInfo(string chord, string label, byte[] cipher)
        {
            Chord = chord; Label = label; Cipher = cipher;
        }
    }

    public sealed class ShortcutStore
    {
        const DataProtectionScope Scope = DataProtectionScope.CurrentUser;
        const string Changed = "Shortcuts changed. Reopen the editor and try again.";
        const string Unavailable = "Cannot read the shortcuts. Check the Windows account and local settings.";
        readonly string file;
        readonly string[] legacy;
        string revision;
        public bool CleanupPending { get { return File.Exists(file) && legacy.Any(File.Exists); } }
        public ShortcutStore(string directory)
        {
            file = Path.Combine(directory, "Shortcuts.dpapi");
            legacy = new[] { Path.Combine(directory,"X.dpapi"), Path.Combine(directory,"Z.dpapi") };
        }

        internal static void ValidateChord(string chord)
        {
            if (chord == null || !Regex.IsMatch(chord, @"\ACtrl\+(Shift|Alt)\+([A-Z0-9]|F(?:[1-9]|10))\z") ||
                chord == "Ctrl+Alt+F10")
                throw new InvalidOperationException("Choose a valid shortcut. Ctrl+Alt+F10 is reserved.");
        }

        static void ValidateText(string text)
        {
            if (String.IsNullOrEmpty(text) || text.Length > 128 || text.Any(c => c < ' ' || c > '~'))
                throw new InvalidOperationException("Enter 1 to 128 printable ASCII characters.");
        }

        // Legacy ConvertFrom-SecureString used Windows DPAPI on UTF-16LE bytes.
        static byte[] ReadLegacy(string path)
        {
            string hex = File.ReadAllText(path).Trim();
            if (hex.Length == 0 || hex.Length > 8192 || (hex.Length & 1) != 0) throw new InvalidDataException();
            var cipher = new byte[hex.Length/2];
            for (int i=0; i<cipher.Length; ++i)
                cipher[i] = Byte.Parse(hex.Substring(i*2,2), NumberStyles.HexNumber, CultureInfo.InvariantCulture);
            byte[] decoded=ProtectedData.Unprotect(cipher,null,Scope);
            try {
                if (decoded.Length<2 || decoded.Length>64 || decoded.Length%2!=0) throw new InvalidDataException();
                for (int i=0;i<decoded.Length;i+=2)
                    if (decoded[i]<'0' || decoded[i]>'9' || decoded[i+1]!=0) throw new InvalidDataException();
            }
            finally { Array.Clear(decoded,0,decoded.Length); }
            return cipher;
        }

        internal string Stamp()
        {
            return String.Join("/", new[] {file,legacy[0],legacy[1]}.Select(p => File.GetLastWriteTimeUtc(p).Ticks.ToString(CultureInfo.InvariantCulture)));
        }

        List<ShortcutInfo> Read(out string version)
        {
            try
            {
                var entries = new List<ShortcutInfo>();
                if (!File.Exists(file))
                {
                    foreach (var path in legacy)
                    {
                        if (!File.Exists(path)) continue;
                        var chord="Ctrl+Shift+"+Path.GetFileNameWithoutExtension(path);
                        try { entries.Add(new ShortcutInfo(chord,"",ReadLegacy(path))); }
                        catch (Exception) { entries.Add(new ShortcutInfo(chord,"Unavailable / 请替换或移除",new byte[0])); }
                    }
                    version = "legacy:" + String.Join(":",entries.Select(x=>x.Chord+Convert.ToBase64String(x.Cipher)));
                    return entries;
                }
                if (new FileInfo(file).Length > 1048576) throw new InvalidDataException();
                var bytes = ProtectedData.Unprotect(File.ReadAllBytes(file), null, Scope);
                try
                {
                    using (var r = new BinaryReader(new MemoryStream(bytes, false), Encoding.UTF8))
                    {
                        if (r.ReadString() != "Companion/2") throw new InvalidDataException();
                        version = r.ReadString();
                        int count = r.ReadInt32();
                        if (count < 0 || count > 91) throw new InvalidDataException();
                        for (int i=0; i<count; ++i)
                        {
                            var chord=r.ReadString(); var label=r.ReadString();
                            ValidateChord(chord);
                            int length=r.ReadInt32();
                            if (length <= 0 || length > 4096 || entries.Any(x => x.Chord == chord)) throw new InvalidDataException();
                            var cipher=r.ReadBytes(length);
                            if (cipher.Length != length) throw new InvalidDataException();
                            entries.Add(new ShortcutInfo(chord,label,cipher));
                        }
                        if (r.BaseStream.Position != bytes.Length) throw new InvalidDataException();
                    }
                }
                finally { Array.Clear(bytes,0,bytes.Length); }
                return entries;
            }
            catch (Exception) { throw new InvalidOperationException(Unavailable); }
        }

        public ShortcutInfo[] List()
        {
            var entries = Read(out revision);
            return entries.OrderBy(x=>x.Chord,StringComparer.Ordinal).ToArray();
        }

        List<ShortcutInfo> Current()
        {
            string version;
            var entries = Read(out version);
            if (version != revision) throw new InvalidOperationException(Changed);
            return entries;
        }

        void Write(List<ShortcutInfo> entries)
        {
            if (entries.Any(x=>x.Cipher.Length==0))
                throw new InvalidOperationException("Replace or remove the unavailable legacy preset first.");
            var version = Guid.NewGuid().ToString("N");
            var temp = file+"."+version+".tmp";
            using (var stream = new MemoryStream())
            using (var w = new BinaryWriter(stream,Encoding.UTF8))
            {
                w.Write("Companion/2"); w.Write(version); w.Write(entries.Count);
                foreach (var entry in entries)
                {
                    w.Write(entry.Chord); w.Write(entry.Label);
                    w.Write(entry.Cipher.Length); w.Write(entry.Cipher);
                }
                w.Flush();
                try
                {
                    File.WriteAllBytes(temp, ProtectedData.Protect(stream.ToArray(),null,Scope));
                    if (File.Exists(file)) File.Replace(temp,file,null);
                    else File.Move(temp,file);
                    revision = version;
                }
                finally { File.Delete(temp); }
            }
            // Never retire the old files until the new store is committed.
            foreach (var path in legacy)
            {
                try { File.Delete(path); }
                catch (IOException) { }
                catch (UnauthorizedAccessException) { }
            }
        }

        static void Exclusive(Action action)
        {
            using (var mutex = new Mutex(false, @"Local\ScrcpyCompanionSettings"))
            {
                try { if (!mutex.WaitOne(2000)) throw new InvalidOperationException("Settings are busy. Try again."); }
                catch (AbandonedMutexException) { }
                try { action(); }
                catch (InvalidOperationException) { throw; }
                catch (Exception) { throw new InvalidOperationException("Cannot update the local settings. Reopen the editor and check the list."); }
                finally { mutex.ReleaseMutex(); }
            }
        }

        public void Save(string previousChord, string chord, string label, string value)
        {
            ValidateChord(chord);
            label = (label ?? "").Trim();
            if (label.Length > 32 || label.Any(Char.IsControl)) throw new InvalidOperationException("Use a label up to 32 characters.");
            Exclusive(delegate {
                var entries = Current();
                var previous = entries.Find(x => x.Chord == previousChord);
                if (!String.IsNullOrEmpty(previousChord) && previous == null) throw new InvalidOperationException(Changed);
                if (entries.Any(x => x.Chord == chord && x != previous))
                    throw new InvalidOperationException("Shortcut already assigned. Choose another.");
                byte[] cipher;
                if (previous != null && String.IsNullOrEmpty(value)) cipher = previous.Cipher;
                else
                {
                    ValidateText(value);
                    var bytes = Encoding.Unicode.GetBytes(value);
                    try { cipher = ProtectedData.Protect(bytes,null,Scope); }
                    finally { Array.Clear(bytes,0,bytes.Length); }
                }
                if (previous != null) entries.Remove(previous);
                entries.Add(new ShortcutInfo(chord,label,cipher));
                Write(entries);
            });
        }

        public void Remove(string chord)
        {
            Exclusive(delegate {
                var entries = Current();
                if (entries.RemoveAll(x=>x.Chord == chord) != 1) throw new InvalidOperationException(Changed);
                Write(entries);
            });
        }

        public void Clear()
        {
            Exclusive(delegate {
                foreach (var path in legacy) File.Delete(path);
                File.Delete(file);
                revision = null;
            });
        }

        internal string Command(string chord)
        {
            var item = Current().Find(x=>x.Chord == chord);
            if (item == null || item.Cipher.Length==0) throw new InvalidOperationException(Changed);
            var bytes = ProtectedData.Unprotect(item.Cipher,null,Scope);
            try
            {
                var value = Encoding.Unicode.GetString(bytes);
                ValidateText(value);
                if (value.All(c=>c >= '0' && c <= '9'))
                    return "input keyevent " + String.Join(" ",value.Select(c => (c-'0'+7).ToString(CultureInfo.InvariantCulture)));
                // Android input text translates %s to space. Break only those pairs.
                // POSIX single quoting keeps all shell punctuation literal, including apostrophes.
                return String.Join(" && ",Regex.Split(value,@"(?<=%)(?=s)")
                    .Select(part => "input text '" + part.Replace("'","'\\''") + "'"));
            }
            finally { Array.Clear(bytes,0,bytes.Length); }
        }
    }
}
