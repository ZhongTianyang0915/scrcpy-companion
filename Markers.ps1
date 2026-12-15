param([int]$MirrorId)
Add-Type -AssemblyName System.Windows.Forms,System.Drawing
Add-Type -ReferencedAssemblies System.Windows.Forms,System.Drawing -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
public static class OverlayNative {
    [StructLayout(LayoutKind.Sequential)] public struct Rect { public int L,T,R,B; }
    [StructLayout(LayoutKind.Sequential)] public struct Point { public int X,Y; }
    [DllImport("user32.dll")] public static extern bool GetClientRect(IntPtr h, out Rect r);
    [DllImport("user32.dll")] public static extern bool ClientToScreen(IntPtr h, ref Point p);
    [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll")] public static extern bool SetProcessDpiAwarenessContext(IntPtr context);
    [DllImport("user32.dll")] public static extern short GetAsyncKeyState(int key);
}
'@
[void][OverlayNative]::SetProcessDpiAwarenessContext([IntPtr](-4))
$video=[Drawing.Bitmap]::new(689,1407)
$g=[Drawing.Graphics]::FromImage($video)
$g.Clear([Drawing.Color]::Lime)
$pen=[Drawing.Pen]::new([Drawing.Color]::OrangeRed,3)
$font=[Drawing.Font]::new('Segoe UI',15)
$i=0
foreach($y in 765,910,1024){
    $i++
    $g.DrawEllipse($pen,554,$y-18,36,36)
    $g.DrawString("$i",$font,[Drawing.Brushes]::OrangeRed,518,$y-15)
}
$g.Dispose();$font.Dispose();$pen.Dispose()
$form = [Windows.Forms.Form]::new()
$form.FormBorderStyle = 'None'
$form.ShowInTaskbar = $false
$form.TopMost = $true
$form.BackColor = [Drawing.Color]::Lime
$form.TransparencyKey = $form.BackColor
$form.BackgroundImage = $video
$form.BackgroundImageLayout = 'Stretch'
Add-Type @'
using System;
using System.Runtime.InteropServices;
public static class OverlayStyles {
    [DllImport("user32.dll", EntryPoint="GetWindowLongW")] public static extern int Get(IntPtr h,int index);
    [DllImport("user32.dll", EntryPoint="SetWindowLongW")] public static extern int Set(IntPtr h,int index,int value);
}
'@
$handle = $form.Handle
[void][OverlayStyles]::Set($handle,-20,([OverlayStyles]::Get($handle,-20) -bor 0x08080020))
$timer = [Windows.Forms.Timer]::new()
$timer.Interval = 25
$markerState=@{Visible=$false;ToggleHeld=$false}
$timer.Interval=80
$timer.Add_Tick({
    $target=Get-Process -Id $MirrorId -ErrorAction SilentlyContinue
    if(!$target){$form.Close();return}
    $foreground=[OverlayNative]::GetForegroundWindow()
    if($target.MainWindowHandle -ne $foreground -or $foreground -eq [IntPtr]::Zero){$form.Hide();return}
    $rect = [OverlayNative+Rect]::new()
    $origin = [OverlayNative+Point]::new()
    if (![OverlayNative]::GetClientRect($foreground,[ref]$rect) -or
        ![OverlayNative]::ClientToScreen($foreground,[ref]$origin) -or
        $rect.R -le 0 -or $rect.B -le 0) { $form.Hide(); return }
    $scale = [Math]::Min($rect.R / 1184.0, $rect.B / 2400.0)
    $width = [int][Math]::Round(1184 * $scale)
    $height = [int][Math]::Round(2400 * $scale)
    $form.Bounds = [Drawing.Rectangle]::new(
        $origin.X + [int](($rect.R - $width)/2),
        $origin.Y + [int](($rect.B - $height)/2), $width, $height)
    $ctrl = [OverlayNative]::GetAsyncKeyState(0x11) -lt 0
    $alt = [OverlayNative]::GetAsyncKeyState(0x12) -lt 0
    $toggle = $ctrl -and $alt -and ([OverlayNative]::GetAsyncKeyState(0x79) -lt 0)
    if ($toggle -and !$markerState.ToggleHeld) { $markerState.Visible = !$markerState.Visible }
    $markerState.ToggleHeld = $toggle
    if ($markerState.Visible) {
        if (!$form.Visible) { $form.Show() }
    } elseif ($form.Visible) { $form.Hide() }
})
$context=[Windows.Forms.ApplicationContext]::new();$form.Add_FormClosed({$context.ExitThread()});$timer.Start()
try{[Windows.Forms.Application]::Run($context)}
finally{$timer.Dispose();$form.Dispose();$video.Dispose()}
