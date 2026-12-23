param([switch]$SelfTest,[switch]$Diagnose)
$ErrorActionPreference='Stop'
$homeDir=$PSScriptRoot
$bin=Join-Path $env:LOCALAPPDATA 'ScrcpyCompanion\scrcpy-win64-v5.0.1'
$adb=Join-Path $bin 'adb.exe'
$exe=Join-Path $bin 'scrcpy.exe'
$connectionProbe={
    param([string]$adb,[string]$exe,[Threading.CancellationToken]$cancellation,[switch]$SelfTest)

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
    function Invoke-AdbRead([string]$command,[int]$timeout){
        $cancellation.ThrowIfCancellationRequested()
        $psi=[Diagnostics.ProcessStartInfo]::new($adb,$command)
        $psi.UseShellExecute=$false;$psi.CreateNoWindow=$true
        $psi.RedirectStandardOutput=$true;$psi.RedirectStandardError=$true
        $elapsed=[Diagnostics.Stopwatch]::StartNew()
        $p=[Diagnostics.Process]::Start($psi)
        try{
            $stdout=$p.StandardOutput.ReadToEndAsync()
            $stderr=$p.StandardError.ReadToEndAsync()
            while($true){
                $cancellation.ThrowIfCancellationRequested()
                $remaining=$timeout-$elapsed.ElapsedMilliseconds
                if($remaining -le 0){return @{Status='Timeout'}}
                if($p.HasExited -and $stdout.IsCompleted -and $stderr.IsCompleted){break}
                [void]$cancellation.WaitHandle.WaitOne([int][Math]::Min(50,$remaining))
            }
            if($p.ExitCode -eq 0){return @{Status='Success';Output=$stdout.Result.Trim()}}
            $errorText=$stderr.Result
            if($errorText -match "server didn't ACK|failed to start daemon|cannot connect to daemon"){
                return @{Status='ServerStartupError'}
            }
            return @{Status='Error'}
        }finally{
            try{
                if(!$p.HasExited){
                    $p.Kill()
                    [void]$p.WaitForExit(100)
                }
            }catch{}
            $p.Dispose()
        }
    }
    if($SelfTest){
        foreach($case in @('A device|Ready','A offline|Offline','B unauthorized|Authorize','A device,B offline|Multiple','|NoDevice','A recovery|Mode','host:123 device|NoUsb')){
            $raw,$want=$case.Split('|')
            $got=Get-Connection ($raw.Split(',')) $false
            if($got -ne $want){throw $case}
            $got
        }
        if((Get-Connection @() $true) -ne 'NoAdb'){throw 'PnP'}
    }else{
        if(!(Test-Path -LiteralPath $adb) -or !(Test-Path -LiteralPath $exe)){return 'Missing'}
        try{
            $probe=Invoke-AdbRead 'devices' 15000
            if($probe.Status -in 'Timeout','ServerStartupError'){$probe=Invoke-AdbRead 'devices' 15000}
            if($probe.Status -eq 'Timeout'){return 'Timeout'}
            if($probe.Status -ne 'Success'){return 'Error'}
            $result=Get-Connection ($probe.Output -split '\r?\n') $false
            if($result -eq 'Ready'){
                try{$usb=Invoke-AdbRead '-d get-state' 5000}catch{return 'NoUsb'}
                if($usb.Status -eq 'Timeout'){return 'Timeout'}
                if($usb.Status -ne 'Success' -or $usb.Output -ne 'device'){return 'NoUsb'}
            }
            if($result -eq 'NoDevice'){
                try{
                    $cancellation.ThrowIfCancellationRequested()
                    $pnp=Get-CimInstance Win32_PnPEntity -Filter "Present=True AND (PNPClass='WPD' OR Name LIKE '%Android%')" -OperationTimeoutSec 3 -ErrorAction Stop
                    if($pnp|Where-Object {$_.PNPDeviceID -like 'USB\*' -or $_.PNPDeviceID -like '*USB#VID_*'}){return 'NoAdb'}
                }catch{}
            }
            return $result
        }catch{return 'Error'}
    }
}
. "$homeDir\Locales.ps1"
$codes=@('en','zh-CN','zh-TW')
$ui=@{Code=Get-CompanionLanguage;State='Checking'}
$ui.Words=Get-CompanionText $ui.Code
if($Diagnose){
    $result=& $connectionProbe $adb $exe ([Threading.CancellationToken]::None)
    "$($ui.Words[$result]) - $($ui.Words[('Help'+$result)])"
    return
}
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
    $refresh.Enabled=$check.Enabled=$result -ne 'Checking'
    $otg.Enabled=$result -notin 'Checking','Missing','Multiple'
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
function Start-Action($mode){
    if($mode -notin 'Check','Mirror','Keyboard','OTG'){return}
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
$pending=@{Worker=$null;Async=$null;Cancellation=$null;Mode=$null}
$probeTimer=[Windows.Forms.Timer]::new()
$probeTimer.Interval=75
function Clear-Probe{
    if($pending.Worker){$pending.Worker.Dispose()}
    if($pending.Cancellation){$pending.Cancellation.Dispose()}
    $pending.Worker=$pending.Async=$pending.Cancellation=$pending.Mode=$null
}
function Refresh-Status([string]$mode){
    if($pending.Worker){return}
    Set-View 'Checking'
    try{
        $pending.Cancellation=[Threading.CancellationTokenSource]::new()
        $pending.Worker=[PowerShell]::Create()
        [void]$pending.Worker.AddScript($connectionProbe.ToString()).AddArgument($adb).AddArgument($exe).AddArgument($pending.Cancellation.Token)
        $pending.Mode=$mode
        $pending.Async=$pending.Worker.BeginInvoke()
        $probeTimer.Start()
    }catch{
        Clear-Probe
        Set-View 'Error'
    }
}
$probeTimer.Add_Tick({
    if(!$pending.Async -or !$pending.Async.IsCompleted){return}
    $probeTimer.Stop()
    $mode=$pending.Mode
    $state='Error'
    try{
        $result=$pending.Worker.EndInvoke($pending.Async)
        if($result.Count -eq 1){$state=[string]$result[0]}
    }catch{}finally{Clear-Probe}
    Set-View $state
    if($state -eq 'Ready' -and $mode){Start-Action $mode}
})
Set-View $ui.State
$refresh.Add_Click({Refresh-Status});$mirror.Add_Click({Refresh-Status 'Mirror'})
$keys.Add_Click({Refresh-Status 'Keyboard'});$otg.Add_Click({Start-Action 'OTG'})
$check.Add_Click({Start-Action 'Check'});$close.Add_Click({$form.Close()})
$shortcuts.Add_Click({
    try { & "$homeDir\Companion.ps1" -Mode Configure -Language $ui.Code }
    catch { [void][Windows.Forms.MessageBox]::Show($form,$ui.Words.ConfigureError,'scrcpy Companion') }
})
$form.Add_Shown({Refresh-Status})
try{
    if($SelfTest){
        foreach($stateCode in (& $connectionProbe -SelfTest)){
            Set-View $stateCode
            if($mirror.Enabled -ne ($stateCode -eq 'Ready') -or !$info.Text -or !$shortcuts.Enabled){throw "Bad status $stateCode"}
        }
        foreach($locale in $codes){
            Set-UiLanguage $locale
            foreach($stateCode in 'Checking','Ready','NoAdb','NoDevice','Missing','Multiple','Mode','NoUsb','Authorize','Offline','Error','Timeout'){
                Set-View $stateCode
                if(!$info.Text -or !$title.Text.Contains($ui.Words[$stateCode]) -or $mirror.Enabled -ne ($stateCode -eq 'Ready')){throw "Bad status $locale $stateCode"}
                if($refresh.Enabled -ne ($stateCode -ne 'Checking')){throw "Bad refresh button state $locale $stateCode"}
            }
            if(!$language.AccessibleName -or !$shortcuts.Text -or !$hint.Text){throw "Incomplete UI $locale"}
        }
        'PASS: USB, driver, authorization, offline, multiple, network, recovery and button states'
    }else{[void]$form.ShowDialog()}
}finally{
    $probeTimer.Stop()
    if($pending.Cancellation){$pending.Cancellation.Cancel()}
    if($pending.Async){try{[void]$pending.Worker.EndInvoke($pending.Async)}catch{}}
    Clear-Probe
    $probeTimer.Dispose()
    $form.Dispose()
}
