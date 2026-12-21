param(
    [ValidateSet('Mirror','Keyboard','OTG','Configure','Clear','Check','Test')][string]$Mode='Mirror',
    [switch]$Quiet,
    [ValidateSet('en','zh-CN','zh-TW')][string]$Language
)
$ErrorActionPreference='Stop'
$local=Join-Path $env:LOCALAPPDATA 'ScrcpyCompanion'
$bin=Join-Path $local 'scrcpy-win64-v5.0.1'
$exe=Join-Path $bin 'scrcpy.exe'
$adb=Join-Path $bin 'adb.exe'
. "$PSScriptRoot\Locales.ps1"
if(!$Language){$Language=Get-CompanionLanguage}
$words=Get-CompanionText $Language
trap {
    if(!$Quiet){throw $_}
    $detail=$_.Exception.Message
    Add-Type -AssemblyName System.Windows.Forms
    $message=switch ($Mode) {
        'Check' {$words.CheckError}
        'OTG' {$words.OTGError}
        'Configure' {$words.ConfigureError}
        'Clear' {$words.ClearError}
        default {if($detail -eq $words.MirrorActive){$words.MirrorActive}else{$words.MirrorError}}
    }
    [void][Windows.Forms.MessageBox]::Show($message,'scrcpy Companion','OK','Warning')
    exit 1
}
function Start-CompanionChild([string]$file,[string]$options,[string]$folder){
    $start=[Diagnostics.ProcessStartInfo]::new($file,$options)
    $start.UseShellExecute=$false
    $start.WorkingDirectory=$folder
    $start.CreateNoWindow=$true
    [Diagnostics.Process]::Start($start)
}
if($Mode -eq 'Test'){
    & "$PSScriptRoot\tests\Test-Languages.ps1"
    & "$PSScriptRoot\tests\Test-Shortcuts.ps1"
    return
}
[void][IO.Directory]::CreateDirectory($local)

function Initialize-Shortcuts {
    if(!('Companion.ShortcutSession' -as [type])){
        $files=@("$PSScriptRoot\Strings.cs","$PSScriptRoot\ShortcutStore.cs","$PSScriptRoot\ShortcutSession.cs","$PSScriptRoot\ShortcutEditor.cs")
        Add-Type -Path $files -ReferencedAssemblies System.Security,System.Core,System.Drawing,System.Windows.Forms
    }
    [Companion.Strings]::Language=$Language
}
if($Mode -in 'Configure','Clear'){
    Add-Type -AssemblyName System.Windows.Forms,System.Drawing
    Initialize-Shortcuts
    [Windows.Forms.Application]::EnableVisualStyles()
    $store=[Companion.ShortcutStore]::new($local)
    if($Mode -eq 'Clear'){
        $text=$words.ClearPrompt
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
    if($sum -ne 'b12a2c4ee8be317422451fc7dcf8ee20a71b5ea7ef9ad73ddd825a25316227a5'){throw $words.CheckError}
    Expand-Archive -LiteralPath $zip -DestinationPath $local -Force
    Remove-Item -LiteralPath $zip
}
if($Mode -in 'Check','OTG'){
    $option=if($Mode -eq 'Check'){'--version'}else{'--otg'}
    if(!$Quiet){& $exe $option;exit $LASTEXITCODE}
    $app=Start-CompanionChild $exe $option $bin
    try{
        $app.WaitForExit()
        if($app.ExitCode -ne 0){throw $words.StartError}
    }finally{$app.Dispose()}
    if($Mode -eq 'Check'){
        Add-Type -AssemblyName System.Windows.Forms
        [void][Windows.Forms.MessageBox]::Show($words.CheckOK,'scrcpy Companion')
    }
    return
}
$keyboard=if($Mode -eq 'Keyboard'){'uhid'}else{'sdk'}
$mutex=[Threading.Mutex]::new($false,'Local\ScrcpyCompanionSession')
try{$owned=$mutex.WaitOne(0)}catch [Threading.AbandonedMutexException]{$owned=$true}
if(!$owned){throw $words.MirrorActive}
try{
    Initialize-Shortcuts
    $store=[Companion.ShortcutStore]::new($local)
    $serial=[Companion.ShortcutSession]::UsbSerial($adb)
    $transport=[Companion.ShortcutSession]::Identify($adb,$serial)
    $env:SDL_AUDIO_DRIVER='directsound'
    if($Quiet){$mirror=Start-CompanionChild $exe "-d --keyboard=$keyboard" $bin}
    else{
        $mirror=Start-Process -FilePath $exe -ArgumentList "-d --keyboard=$keyboard" -WorkingDirectory $bin -PassThru -NoNewWindow
        Write-Host $words.MirrorHint
    }
    if(Test-Path "$PSScriptRoot\Markers.ps1"){
        $markers=Start-CompanionChild "$PSHOME\powershell.exe" ('-NoProfile -STA -ExecutionPolicy Bypass -File "'+$PSScriptRoot+'\Markers.ps1" -MirrorId '+$mirror.Id) $PSScriptRoot
        $markers.Dispose()
    }
    $session=[Companion.ShortcutSession]::new($mirror,$adb,$serial,$transport,$store)
    $session.Quiet=$Quiet.IsPresent
    $session.Run()
    if($Quiet -and $mirror.ExitCode -eq 1){throw $words.MirrorError}
}finally{$mutex.ReleaseMutex();$mutex.Dispose()}
