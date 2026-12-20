param(
    [ValidateSet('Mirror','Keyboard','OTG','Configure','Clear','Check','Test')][string]$Mode='Mirror'
)
$ErrorActionPreference='Stop'
$local=Join-Path $env:LOCALAPPDATA 'ScrcpyCompanion'
$bin=Join-Path $local 'scrcpy-win64-v5.0.1'
$exe=Join-Path $bin 'scrcpy.exe'
$adb=Join-Path $bin 'adb.exe'
if($Mode -eq 'Test'){
    & "$PSScriptRoot\tests\Test-Shortcuts.ps1"
    return
}
[void][IO.Directory]::CreateDirectory($local)

function Initialize-Shortcuts {
    if(!('Companion.ShortcutSession' -as [type])){
        $files=@("$PSScriptRoot\ShortcutStore.cs","$PSScriptRoot\ShortcutSession.cs","$PSScriptRoot\ShortcutEditor.cs")
        Add-Type -Path $files -ReferencedAssemblies System.Security,System.Core,System.Drawing,System.Windows.Forms
    }
}
if($Mode -in 'Configure','Clear'){
    Add-Type -AssemblyName System.Windows.Forms,System.Drawing
    Initialize-Shortcuts
    [Windows.Forms.Application]::EnableVisualStyles()
    $store=[Companion.ShortcutStore]::new($local)
    if($Mode -eq 'Clear'){
        $text="Delete all saved shortcuts and presets for this Windows account?" + [Environment]::NewLine + "清除当前 Windows 用户保存的全部快捷键和预设？"
        $result=[Windows.Forms.MessageBox]::Show($text,'scrcpy Companion','YesNo','Warning','Button2')
        if($result -eq 'Yes'){$store.Clear()}
        return
    }
    $dialog=[Companion.ShortcutEditor]::new($store)
    try{
        $owner=[Windows.Forms.Form]::ActiveForm
        if($owner){[void]$dialog.ShowDialog($owner)}
        else{$dialog.StartPosition='CenterScreen';$dialog.ShowInTaskbar=$true;[void]$dialog.ShowDialog()}
    }finally{$dialog.Dispose()}
    return
}
if(!(Test-Path $exe) -or !(Test-Path $adb)){
    $zip=Join-Path $local 'scrcpy.zip'
    $ProgressPreference='SilentlyContinue'
    [Net.ServicePointManager]::SecurityProtocol=[Net.SecurityProtocolType]::Tls12
    Invoke-WebRequest 'https://github.com/Genymobile/scrcpy/releases/download/v5.0.1/scrcpy-win64-v5.0.1.zip' -UseBasicParsing -OutFile $zip
    $hash=[Security.Cryptography.SHA256]::Create()
    try{$sum=[BitConverter]::ToString($hash.ComputeHash([IO.File]::ReadAllBytes($zip))).Replace('-','')}finally{$hash.Dispose()}
    if($sum -ne 'b12a2c4ee8be317422451fc7dcf8ee20a71b5ea7ef9ad73ddd825a25316227a5'){throw 'scrcpy SHA-256 mismatch'}
    Expand-Archive -LiteralPath $zip -DestinationPath $local -Force
    Remove-Item -LiteralPath $zip
}
if($Mode -eq 'Check'){& $exe --version;exit $LASTEXITCODE}
if($Mode -eq 'OTG'){& $exe --otg;exit $LASTEXITCODE}
$keyboard=if($Mode -eq 'Keyboard'){'uhid'}else{'sdk'}
$devices=@(& $adb devices | Where-Object {$_ -match '^\S+\s+(device|offline|unauthorized)\b'})
if($devices.Count -ne 1 -or $devices[0] -notmatch '\sdevice\b'){throw 'Connect exactly one authorized USB phone. OTG does not require debugging.'}
$serial=$devices[0].Split()[0]
if($serial -notmatch '^[a-zA-Z0-9_.-]+$' -or (& $adb -d get-serialno) -ne $serial){throw 'Check the USB connection.'}
$mutex=[Threading.Mutex]::new($false,'Local\ScrcpyCompanionSession')
try{$owned=$mutex.WaitOne(0)}catch [Threading.AbandonedMutexException]{$owned=$true}
if(!$owned){throw 'Close the active Companion mirror first.'}
try{
    Initialize-Shortcuts
    $store=[Companion.ShortcutStore]::new($local)
    $transport=[Companion.ShortcutSession]::Identify($adb,$serial)
    $env:SDL_AUDIO_DRIVER='directsound'
    $mirror=Start-Process -FilePath $exe -ArgumentList "-d --keyboard=$keyboard" -WorkingDirectory $bin -PassThru -NoNewWindow
    Write-Host 'Close the mirror to stop. Select the intended phone field before using preset shortcuts.'
    if(Test-Path "$PSScriptRoot\Markers.ps1"){
        Start-Process -FilePath "$PSHOME\powershell.exe" -WindowStyle Hidden -ArgumentList ('-NoProfile -STA -ExecutionPolicy Bypass -File "'+$PSScriptRoot+'\Markers.ps1" -MirrorId '+$mirror.Id)
    }
    $session=[Companion.ShortcutSession]::new($mirror,$adb,$serial,$transport,$store)
    $session.Run()
}finally{$mutex.ReleaseMutex();$mutex.Dispose()}
