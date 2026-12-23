using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Globalization;
using System.Linq;
using System.Runtime.InteropServices;
using System.Text;
using System.Text.RegularExpressions;
using System.Threading;

namespace Companion
{
    internal sealed class ReleaseGate
    {
        string chord;
        long start, released;
        uint settledInput;
        public bool Pending { get { return chord != null; } }
        public void Cancel() { chord=null; released=-1; }
        public void Press(string key, long now)
        {
            if (Pending) { Cancel(); return; }
            chord=key; start=now; released=-1;
        }
        public string Tick(bool valid, bool held, long now, uint lastInput=0)
        {
            if (!Pending) return null;
            if (!valid || now-start > 5000 || (held && released >= 0)) { Cancel(); return null; }
            if (held) return null;
            if (released < 0) { released=now; settledInput=lastInput; }
            if (settledInput!=lastInput) { Cancel(); return null; }
            if (now-released < 200) return null;
            var result=chord;
            Cancel();
            return result;
        }
    }

    public sealed class ShortcutSession
    {
        const uint HotkeyMessage=0x312, NoRepeat=0x4000, RemoveMessage=1;
        [StructLayout(LayoutKind.Sequential)]
        struct Message {
            public IntPtr Window;
            public uint Code;
            public IntPtr Id, Data;
            public uint Time;
            public int X,Y;
            public uint Private;
        }
        [StructLayout(LayoutKind.Sequential)]
        struct InputTime { public uint Size, Time; }
        [DllImport("user32.dll")] static extern bool RegisterHotKey(IntPtr window,int id,uint modifiers,uint key);
        [DllImport("user32.dll")] static extern bool UnregisterHotKey(IntPtr window,int id);
        [DllImport("user32.dll")] static extern bool PeekMessage(out Message msg,IntPtr window,uint min,uint max,uint remove);
        [DllImport("user32.dll")] static extern IntPtr GetForegroundWindow();
        [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr handle,out uint pid);
        [DllImport("user32.dll")] static extern short GetAsyncKeyState(int vk);
        [DllImport("user32.dll")] static extern bool GetLastInputInfo(ref InputTime state);

        readonly Dictionary<int,string> bindings=new Dictionary<int,string>();
        readonly HashSet<string> conflicts=new HashSet<string>();
        readonly ReleaseGate gate=new ReleaseGate();
        readonly ShortcutStore store;
        readonly Process mirror;
        readonly string adb, serial, transport;
        readonly Stopwatch clock=Stopwatch.StartNew();
        public bool Quiet { get; set; }
        int showingNotice;
        void Notice(string message)
        {
            if (!Quiet) { Console.Error.WriteLine(message); return; }
            if (Interlocked.Exchange(ref showingNotice,1)!=0) return;
            ThreadPool.QueueUserWorkItem(delegate {
                try { System.Windows.Forms.MessageBox.Show(message,"scrcpy Companion"); }
                finally { Interlocked.Exchange(ref showingNotice,0); }
            });
        }
        IntPtr window;
        int pendingKey;
        bool active;
        string stamp;
        long nextCheck;

        public ShortcutSession(Process mirror,string adb,string serial,string transport,ShortcutStore store)
        {
            if (!Regex.IsMatch(serial,@"\A[A-Za-z0-9_.-]+\z")) throw new InvalidOperationException(Strings.InvalidUsbIdentity);
            if (!Regex.IsMatch(transport,@"\A[0-9]+\z")) throw new InvalidOperationException(Strings.InvalidUsbTransport);
            this.mirror=mirror; this.adb=adb; this.serial=serial; this.transport=transport; this.store=store;
        }

        internal static bool SameDevice(string devices,string usb,string expected)
        {
            var rows=devices.Split(new[] {'\r','\n'},StringSplitOptions.RemoveEmptyEntries)
                .Select(x=>x.Trim()).Where(x=>x!="" && x!="List of devices attached").ToArray();
            if (rows.Length!=1 || usb!=expected || String.IsNullOrEmpty(expected)) return false;
            var parts=Regex.Split(rows[0],@"\s+");
            return parts.Length>=2 && parts[0]==expected && parts[1]=="device";
        }
        public static string UsbSerial(string adb)
        {
            // Only this initial, read-only probe can start the daemon. Never
            // retry a shortcut, or extend the time it can wait after a keypress.
            string serial;
            try { serial=ProbeUsb(adb); }
            catch (TimeoutException) { serial=ProbeUsb(adb,false); }
            catch (RetryStartupException) { serial=ProbeUsb(adb,false); }
            if (!Regex.IsMatch(serial,@"\A[A-Za-z0-9_.-]+\z")) throw new InvalidOperationException(Strings.CheckUsb);
            return serial;
        }
        sealed class RetryStartupException : InvalidOperationException
        {
            public RetryStartupException() : base(Strings.AdbFailed) {}
        }
        static string ProbeUsb(string adb,bool allowRetry=true)
        {
            using (var p=Start(adb,"-d get-serialno",false)) return Read(p,15000,allowRetry);
        }
        public static string Identify(string adb,string serial)
        {
            string devices=Query(adb,"devices -l");
            var ids=Regex.Matches(devices,@"(?:^|\s)transport_id:([0-9]+)(?=\s|$)");
            if (!SameDevice(devices,Query(adb,"-d get-serialno"),serial) || ids.Count!=1)
                throw new InvalidOperationException(Strings.CannotIdentifyUsb);
            return ids[0].Groups[1].Value;
        }

        static uint LastInput()
        {
            InputTime state=new InputTime {Size=(uint)Marshal.SizeOf(typeof(InputTime))};
            if (!GetLastInputInfo(ref state)) throw new InvalidOperationException(Strings.InputUnavailable);
            return state.Time;
        }
        static bool Down(int vk) { return GetAsyncKeyState(vk)<0; }
        static bool ModifierDown() { return Down(16)||Down(17)||Down(18)||Down(91)||Down(92); }
        bool Focused()
        {
            uint pid;
            return window!=IntPtr.Zero && !mirror.HasExited && GetForegroundWindow()==window &&
                GetWindowThreadProcessId(window,out pid)!=0 && pid==mirror.Id;
        }
        static bool Next(out Message msg)
        {
            return PeekMessage(out msg,IntPtr.Zero,HotkeyMessage,HotkeyMessage,RemoveMessage);
        }
        void Deactivate()
        {
            foreach (int id in bindings.Keys) UnregisterHotKey(IntPtr.Zero,id);
            bindings.Clear();
            Message discarded;
            while (Next(out discarded)) {}
            active=false; gate.Cancel();
        }
        void Activate()
        {
            stamp=store.Stamp();
            int id=0x3100;
            foreach (var item in store.List())
            {
                if (item.Cipher.Length==0) continue;
                string[] parts=item.Chord.Split('+');
                uint modifiers=NoRepeat | 2u | (parts[1]=="Shift" ? 4u : 1u);
                uint vk=parts[2].Length==1 ? parts[2][0] : 111u+UInt32.Parse(parts[2].Substring(1),CultureInfo.InvariantCulture);
                if (RegisterHotKey(IntPtr.Zero,++id,modifiers,vk)) bindings.Add(id,item.Chord);
                else if (conflicts.Add(item.Chord))
                    Notice(String.Format(Strings.ShortcutUnavailable, item.Chord));
            }
            active=true;
            nextCheck=clock.ElapsedMilliseconds+400;
        }
        void Poll()
        {
            Message msg;
            while (Next(out msg))
            {
                string chord;
                if (!bindings.TryGetValue(msg.Id.ToInt32(),out chord)) continue;
                if (gate.Pending || Down(165) || Down(91) || Down(92) || !Focused())
                {
                    Deactivate();
                    return;
                }
                pendingKey=(int)((msg.Data.ToInt64()>>16)&0xffff);
                gate.Press(chord,clock.ElapsedMilliseconds);
            }
            if (!gate.Pending) return;
            bool safe=Focused() && !Down(1) && !Down(2) && !Down(27) && !Down(165) &&
                !Down(9) && !Down(13) && !Down(91) && !Down(92);
            uint inputTime=LastInput();
            var ready=gate.Tick(safe,ModifierDown() || Down(pendingKey),clock.ElapsedMilliseconds,inputTime);
            if (ready==null) return;
            // Release registrations before waiting for ADB. Never queue a second send.
            Deactivate();
            Send(adb,serial,transport,store,ready,delegate {return Focused() && LastInput()==inputTime;});
        }

        public void Run()
        {
            bool warned=false;
            long nextRecovery=12000;
            string expected=System.IO.Path.Combine(System.IO.Path.GetDirectoryName(adb),"scrcpy.exe");
            var recovery=new MirrorRecovery(mirror,expected);
            try
            {
                while (!mirror.HasExited)
                {
                    try
                    {
                        if (!Focused())
                        {
                            if (active) Deactivate();
                            mirror.Refresh();
                            window=mirror.MainWindowHandle;
                            recovery.Observe(window);
                            // A closed SDL window can disappear while scrcpy
                            // stays alive and holds the session mutex forever.
                            if (window==IntPtr.Zero && clock.ElapsedMilliseconds>=nextRecovery) {
                                nextRecovery=clock.ElapsedMilliseconds+3000;
                                if (recovery.RecoverOwned()) break;
                            }
                        }
                        if (!Focused()) { Thread.Sleep(55); continue; }
                        if (active && clock.ElapsedMilliseconds>=nextCheck)
                        {
                            nextCheck=clock.ElapsedMilliseconds+400;
                            if (stamp!=store.Stamp()) Deactivate();
                        }
                        if (!active && !ModifierDown()) Activate();
                        if (active) Poll();
                        warned=false;
                    }
                    catch (Exception)
                    {
                        Deactivate();
                        if (!warned) Notice(Strings.SessionWarning);
                        warned=true;
                        Thread.Sleep(800);
                    }
                    Thread.Sleep(20);
                }
            }
            finally { Deactivate(); }
        }

        static Process Start(string adb,string args,bool input)
        {
            return Process.Start(new ProcessStartInfo(adb,args) {
                UseShellExecute=false, CreateNoWindow=true, RedirectStandardInput=input,
                RedirectStandardOutput=true, RedirectStandardError=true
            });
        }
        static string Read(Process process,int timeout=5000,bool startup=false)
        {
            var deadline=Stopwatch.StartNew();
            var output=process.StandardOutput.ReadToEndAsync();
            var error=process.StandardError.ReadToEndAsync();
            if (!process.WaitForExit(timeout)) {
                try { process.Kill(); } catch (InvalidOperationException) {}
                if (!process.WaitForExit(500)) throw new InvalidOperationException(Strings.AdbFailed);
                throw new TimeoutException(Strings.AdbTimeout);
            }
            if (!output.Wait((int)Math.Max(0,timeout-deadline.ElapsedMilliseconds)) ||
                !error.Wait((int)Math.Max(0,timeout-deadline.ElapsedMilliseconds)))
                throw new TimeoutException(Strings.AdbTimeout);
            if (process.ExitCode!=0) {
                if (startup && Regex.IsMatch(error.Result,@"(?i)(server didn't ACK|failed to start daemon|cannot connect to daemon|failed to connect to daemon|daemon startup failed)"))
                    throw new RetryStartupException();
                throw new InvalidOperationException(Strings.AdbFailed);
            }
            return output.Result.Trim();
        }
        static string Query(string adb,string args)
        {
            using (var p=Start(adb,args,false)) return Read(p);
        }
        internal static void Send(string adb,string serial,string transport,ShortcutStore store,string chord,Func<bool> safe)
        {
            if (!safe()) return;
            if (Identify(adb,serial)!=transport)
                throw new InvalidOperationException(Strings.UsbChanged);
            if (!safe()) return;
            using (var child=Start(adb,"-t "+transport+" shell -T",true))
            {
                try
                {
                    if (safe())
                    {
                        var bytes=Encoding.ASCII.GetBytes(store.Command(chord)+"\n");
                        try
                        {
                            if (safe()) child.StandardInput.BaseStream.Write(bytes,0,bytes.Length);
                        }
                        finally { Array.Clear(bytes,0,bytes.Length); }
                    }
                }
                finally { child.StandardInput.Close(); }
                Read(child);
            }
        }
    }
}
