// Build as a Windows application with the .NET Framework compiler and System.Windows.Forms.
using System;
using System.Diagnostics;
using System.IO;
using System.Windows.Forms;

internal static class QuietStart
{
    [System.Runtime.InteropServices.DllImport("kernel32.dll")]
    static extern ushort GetUserDefaultUILanguage();
    static string StartError()
    {
        string language = System.Globalization.CultureInfo.CurrentUICulture.Name;
        try { language=System.Globalization.CultureInfo.GetCultureInfo((int)GetUserDefaultUILanguage()).Name; }
        catch (System.Globalization.CultureNotFoundException) { }
        try
        {
            string path=Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),
                                     "ScrcpyCompanion", "language.txt");
            if (File.Exists(path) && new FileInfo(path).Length <= 64)
            {
                string saved=File.ReadAllText(path).Trim();
                if (saved=="en" || saved=="zh-CN" || saved=="zh-TW") language=saved;
            }
        }
        catch (IOException) { }
        catch (UnauthorizedAccessException) { }
        if (language=="zh-TW" || language=="zh-MO" || language=="zh-HK" || language.StartsWith("zh-Hant"))
            return "無法啟動 scrcpy Companion，請檢查安裝檔。";
        if (language.StartsWith("zh-")) return "无法启动 scrcpy Companion，请检查安装文件。";
        return "Cannot start scrcpy Companion. Check the installation.";
    }
    [STAThread]
    private static int Main(string[] args)
    {
        string mode = args.Length == 0 ? "Dashboard" : args[0];
        string[] valid = { "Dashboard", "Mirror", "Keyboard", "OTG", "Check", "Configure", "Clear" };
        if (args.Length > 1 || Array.IndexOf(valid,mode) < 0) return 2;
        string home = AppDomain.CurrentDomain.BaseDirectory;
        string file = Path.Combine(home, mode == "Dashboard" ? "Dashboard.ps1" : "Companion.ps1");
        string ps = Path.Combine(Environment.SystemDirectory, @"WindowsPowerShell\v1.0\powershell.exe");
        string options = "-NoProfile -STA -NonInteractive -ExecutionPolicy Bypass -File \"" + file + "\"";
        if (mode != "Dashboard") options += " -Mode " + mode + " -Quiet";
        try
        {
            if (!File.Exists(file) || !File.Exists(Path.Combine(home,"Locales.ps1"))) throw new FileNotFoundException();
            using (var child = Process.Start(new ProcessStartInfo(ps, options) {
                UseShellExecute = false, CreateNoWindow = true, WorkingDirectory = home
            })) { }
            return 0;
        }
        catch (Exception)
        {
            MessageBox.Show(StartError(),
                "scrcpy Companion", MessageBoxButtons.OK, MessageBoxIcon.Warning);
            return 1;
        }
    }
}
