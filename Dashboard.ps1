param([switch]$SelfTest,[switch]$Diagnose)
$ErrorActionPreference='Stop'
$homeDir=$PSScriptRoot
$bin=Join-Path $env:LOCALAPPDATA 'ScrcpyCompanion\scrcpy-win64-v5.0.1'
$adb=Join-Path $bin 'adb.exe'
$exe=Join-Path $bin 'scrcpy.exe'
function Get-Connection([string[]]$lines,[bool]$usb){
    $devices=@($lines | Where-Object {$_ -match '^\S+\s+(?:device|unauthorized|offline|recovery|sideload|bootloader|no permissions)\b'})
    if($devices.Count -gt 1){return 'Multiple'}
    if(!$devices.Count){if($usb){return 'NoAdb'};return 'NoDevice'}
    $status=($devices[0] -split '\s+')[1]
    if($status -eq 'unauthorized'){return 'Authorize'}
    if($status -eq 'offline'){return 'Offline'}
    if($status -ne 'device'){return 'Mode'}
    if($devices[0] -match '^emulator-|^\S*:\d+\s'){return 'NoUsb'}
    return 'Ready'
}
$help=@{
    Missing='Install scrcpy with Check first.  请先点 Check 下载并校验 scrcpy。'
    Multiple='Multiple devices. Leave one USB phone connected.  请只保留一台 USB 手机，断开其他设备或模拟器。'
    NoAdb='Phone detected. Check USB debugging and the ADB driver.  检测到手机，请检查 USB 调试和 ADB 驱动。'
    NoDevice='No ADB device. Check the data cable, USB port, driver and debugging.  未检测到设备，请检查数据线、接口、驱动和 USB 调试。'
    Authorize='Approve this PC on the phone. With broken touch, use a USB mouse or OTG first.  请在手机上授权此电脑。触控失效可先用 USB 鼠标或 OTG。'
    Offline='Reconnect the cable and unlock the phone.  设备离线，请重新连接并解锁。'
    Mode='Start Android normally.  请先正常启动安卓系统。'
    NoUsb='No confirmed USB transport. Check the cable and close emulators.  未确认 USB 连接，检查数据线并关闭模拟器。'
    Ready='One authorized USB phone is ready.  已连接一台获得授权的 USB 手机。'
    Error='ADB check failed or timed out. Check the driver and retry.  ADB 检查失败或超时，请检查驱动并重试。'
}
function Invoke-AdbRead([string]$command){
    $psi=[Diagnostics.ProcessStartInfo]::new($adb,$command)
    $psi.UseShellExecute=$false;$psi.CreateNoWindow=$true
    $psi.RedirectStandardOutput=$true;$psi.RedirectStandardError=$true
    $p=[Diagnostics.Process]::Start($psi)
    try{
        $stdout=$p.StandardOutput.ReadToEndAsync()
        $stderr=$p.StandardError.ReadToEndAsync()
        if(!$p.WaitForExit(5000)){$p.Kill();throw 'ADB timeout'}
        if($p.ExitCode -ne 0 -or !$stdout.Wait(1500)){throw 'ADB command failed'}
        $stdout.Result.Trim()
    }finally{$p.Dispose()}
}
function Get-Status {
    if(!(Test-Path -LiteralPath $adb) -or !(Test-Path -LiteralPath $exe)){return 'Missing'}
    try{
        $raw=Invoke-AdbRead 'devices'
        $result=Get-Connection ($raw -split '\r?\n') $false
        if($result -eq 'Ready'){
            try{if((Invoke-AdbRead '-d get-state') -ne 'device'){return 'NoUsb'}}catch{return 'NoUsb'}
        }
        if($result -eq 'NoDevice'){
            try{
                $pnp=Get-CimInstance Win32_PnPEntity -Filter "Present=True AND (PNPClass='WPD' OR Name LIKE '%Android%')" -OperationTimeoutSec 3 -ErrorAction Stop
                if($pnp|Where-Object {$_.PNPDeviceID -like 'USB\*' -or $_.PNPDeviceID -like '*USB#VID_*'}){return 'NoAdb'}
            }catch{}
        }
        return $result
    }catch{return 'Error'}
}
if($Diagnose){$result=Get-Status;"$result - $($help[$result])";return}
Add-Type -AssemblyName System.Windows.Forms,System.Drawing
[Windows.Forms.Application]::EnableVisualStyles()
$form=New-Object Windows.Forms.Form
$form.Text='scrcpy Companion';$form.ClientSize=[Drawing.Size]::new(570,355)
$form.StartPosition='CenterScreen';$form.FormBorderStyle='FixedDialog';$form.MaximizeBox=$false
$form.AutoScaleDimensions=[Drawing.SizeF]::new(96,96);$form.AutoScaleMode='Dpi'
$form.Font=[Drawing.Font]::new('Segoe UI',10)
function New-Control($type,$text,$x,$y,$width,$height){
    $ctrl=New-Object "Windows.Forms.$type";$ctrl.Text=$text
    $ctrl.SetBounds($x,$y,$width,$height);$form.Controls.Add($ctrl);$ctrl
}
$title=New-Control Label 'USB' 22 17 350 34
$title.Font=[Drawing.Font]::new('Segoe UI',14,[Drawing.FontStyle]::Bold)
$refresh=New-Control Button 'Refresh  刷新' 386 13 160 38
$info=New-Control Label '' 24 64 520 80
$mirror=New-Control Button 'Mirror  投屏' 22 146 166 50
$keys=New-Control Button 'Keyboard  键盘' 201 146 166 50
$otg=New-Control Button 'OTG  仅输入' 380 146 166 50
[void](New-Control Label 'OTG provides input only. It cannot mirror or grant authorization.  OTG 仅提供键鼠输入，无法投屏或代替授权。' 24 212 520 53)
$check=New-Control Button 'Check  安装或验证' 22 282 166 44
$shortcuts=New-Control Button 'Shortcuts  快捷键' 201 282 166 44
$close=New-Control Button 'Close  关闭' 380 282 166 44
function Set-View($result){
    $title.Text="USB   /   $result"
    $info.Text=$help[$result]
    $mirror.Enabled=$keys.Enabled=$result -eq 'Ready'
    $otg.Enabled=$result -notin 'Missing','Multiple'
}
function Refresh-Status{
    $form.UseWaitCursor=$true
    try{Set-View (Get-Status)}finally{$form.UseWaitCursor=$false}
}
function Start-Action($mode){
    if($mode -notin 'Check','Mirror','Keyboard','OTG'){return}
    if($mode -in 'Keyboard','Mirror'){
        $state=Get-Status;Set-View $state
        if($state -ne 'Ready'){return}
    }
    Start-Process -FilePath (Join-Path $homeDir "$mode.cmd") -WorkingDirectory $homeDir -WindowStyle Normal
}
$refresh.Add_Click({Refresh-Status});$mirror.Add_Click({Start-Action 'Mirror'})
$keys.Add_Click({Start-Action 'Keyboard'});$otg.Add_Click({Start-Action 'OTG'})
$check.Add_Click({Start-Action 'Check'});$close.Add_Click({$form.Close()})
$shortcuts.Add_Click({
    try { & "$homeDir\Companion.ps1" -Mode Configure }
    catch { [void][Windows.Forms.MessageBox]::Show($form,'Cannot open shortcuts. Extract the complete ZIP and retry. 请完整解压安装包后再试。','scrcpy Companion') }
})
$form.Add_Shown({Refresh-Status})
if($SelfTest){
    foreach($case in @('A device|Ready','A offline|Offline','B unauthorized|Authorize','A device,B offline|Multiple','|NoDevice','A recovery|Mode','host:123 device|NoUsb')){
        $raw,$want=$case.Split('|')
        $got=Get-Connection ($raw.Split(',')) $false
        Set-View $got
        if($got -ne $want -or $mirror.Enabled -ne ($got -eq 'Ready') -or !$info.Text -or !$shortcuts.Enabled){throw $case}
    }
    if((Get-Connection @() $true) -ne 'NoAdb'){throw 'PnP'}
    'PASS: USB, driver, authorization, offline, multiple, network, recovery and button states'
}else{[void]$form.ShowDialog()}
$form.Dispose()
