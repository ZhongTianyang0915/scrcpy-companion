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
. "$homeDir\Locales.ps1"
$codes=@('en','zh-CN','zh-TW')
$ui=@{Code=Get-CompanionLanguage;State='NoDevice'}
$ui.Words=Get-CompanionText $ui.Code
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
if($Diagnose){$result=Get-Status;"$($ui.Words[$result]) - $($ui.Words[('Help'+$result)])";return}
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
$title=New-Control Label '' 22 17 268 38
$title.Font=[Drawing.Font]::new('Segoe UI',13,[Drawing.FontStyle]::Bold)
$language=New-Control ComboBox '' 300 17 126 34
$language.DropDownStyle='DropDownList'
$language.Items.AddRange([object[]]@('English','简体中文','繁體中文'))
$language.SelectedIndex=$codes.IndexOf($ui.Code)
$refresh=New-Control Button '' 438 12 108 38
$info=New-Control Label '' 24 64 520 74
$mirror=New-Control Button '' 22 144 166 50
$keys=New-Control Button '' 201 144 166 50
$otg=New-Control Button '' 380 144 166 50
$hint=New-Control Label '' 24 209 520 62
$check=New-Control Button '' 22 282 166 44
$shortcuts=New-Control Button '' 201 282 166 44
$close=New-Control Button '' 380 282 166 44
function Set-View($result){
    $ui.State=$result
    $t=$ui.Words
    $title.Text="USB  ·  $($t[$result])"
    $info.Text=$t[('Help'+$result)]
    $language.AccessibleName=$t.Language
    $refresh.Text=$t.Refresh
    $mirror.Text=$t.Mirror
    $keys.Text=$t.Keyboard
    $otg.Text=$t.OTG
    $hint.Text=$t.Hint
    $check.Text=$t.Check
    $shortcuts.Text=$t.Shortcuts
    $close.Text=$t.Close
    $mirror.Enabled=$keys.Enabled=$result -eq 'Ready'
    $otg.Enabled=$result -notin 'Missing','Multiple'
}
function Set-UiLanguage([string]$code){
    $ui.Code=$code
    $ui.Words=Get-CompanionText $code
    Set-View $ui.State
}
$language.Add_SelectedIndexChanged({
    if($language.SelectedIndex -lt 0){return}
    $choice=$codes[$language.SelectedIndex]
    if($choice -eq $ui.Code){return}
    try{Save-CompanionLanguage $choice}
    catch{
        $language.SelectedIndex=$codes.IndexOf($ui.Code)
        [void][Windows.Forms.MessageBox]::Show($form,$ui.Words.SaveError,$form.Text)
        return
    }
    Set-UiLanguage $choice
})
Set-View $ui.State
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
    try {
        $launcher=Join-Path $homeDir 'QuietStart.exe'
        if(Test-Path -LiteralPath $launcher){
            $launch=[Diagnostics.ProcessStartInfo]::new($launcher,$mode)
        }else{
            $argsLine='-NoProfile -NonInteractive -STA -ExecutionPolicy Bypass -File "'+$homeDir+'\Companion.ps1" -Mode '+$mode+' -Quiet'
            $launch=[Diagnostics.ProcessStartInfo]::new("$PSHOME\powershell.exe",$argsLine)
        }
        $launch.UseShellExecute=$false
        $launch.CreateNoWindow=$true
        $launch.WorkingDirectory=$homeDir
        [Diagnostics.Process]::Start($launch).Dispose()
    } catch {
        [void][Windows.Forms.MessageBox]::Show($form,$ui.Words.StartError,'scrcpy Companion')
    }
}
$refresh.Add_Click({Refresh-Status});$mirror.Add_Click({Start-Action 'Mirror'})
$keys.Add_Click({Start-Action 'Keyboard'});$otg.Add_Click({Start-Action 'OTG'})
$check.Add_Click({Start-Action 'Check'});$close.Add_Click({$form.Close()})
$shortcuts.Add_Click({
    try { & "$homeDir\Companion.ps1" -Mode Configure -Language $ui.Code }
    catch { [void][Windows.Forms.MessageBox]::Show($form,$ui.Words.ConfigureError,'scrcpy Companion') }
})
$form.Add_Shown({Refresh-Status})
if($SelfTest){
    foreach($case in @('A device|Ready','A offline|Offline','B unauthorized|Authorize','A device,B offline|Multiple','|NoDevice','A recovery|Mode','host:123 device|NoUsb')){
        $raw,$want=$case.Split('|')
        $got=Get-Connection ($raw.Split(',')) $false
        Set-View $got
        if($got -ne $want -or $mirror.Enabled -ne ($got -eq 'Ready') -or !$info.Text -or !$shortcuts.Enabled){throw $case}
    }
    foreach($locale in $codes){
        Set-UiLanguage $locale
        foreach($stateCode in 'Ready','NoAdb','NoDevice','Missing','Multiple','Mode','NoUsb','Authorize','Offline','Error'){
            Set-View $stateCode
            if(!$info.Text -or !$title.Text.Contains($ui.Words[$stateCode]) -or $mirror.Enabled -ne ($stateCode -eq 'Ready')){throw "Bad status $locale $stateCode"}
        }
        if(!$language.AccessibleName -or !$shortcuts.Text -or !$hint.Text){throw "Incomplete UI $locale"}
    }
    if((Get-Connection @() $true) -ne 'NoAdb'){throw 'PnP'}
    'PASS: USB, driver, authorization, offline, multiple, network, recovery and button states'
}else{[void]$form.ShowDialog()}
$form.Dispose()
