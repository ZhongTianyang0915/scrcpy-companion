param(
    [ValidateSet('Mirror','Keyboard','OTG','Configure','Clear','Check','Test')][string]$Mode='Mirror'
)
$ErrorActionPreference='Stop'
$local=Join-Path $env:LOCALAPPDATA 'ScrcpyCompanion'
$bin=Join-Path $local 'scrcpy-win64-v5.0.1'
$exe=Join-Path $bin 'scrcpy.exe'
$adb=Join-Path $bin 'adb.exe'
New-Item -ItemType Directory -Force $local | Out-Null

function Numeric-Events([Security.SecureString]$digits){
    if($digits.Length -lt 1 -or $digits.Length -gt 32){throw 'Use 1 to 32 digits.'}
    $ptr=[Runtime.InteropServices.Marshal]::SecureStringToBSTR($digits)
    try{
        $events=for($i=0;$i -lt $digits.Length;$i++){
            $d=[Runtime.InteropServices.Marshal]::ReadInt16($ptr,2*$i)-48
            if($d -lt 0 -or $d -gt 9){throw 'Only digits 0-9 are supported.'}
            $d+7
        }
        $events -join ' '
    }finally{[Runtime.InteropServices.Marshal]::ZeroFreeBSTR($ptr)}
}
if($Mode -eq 'Test'){
    $test=ConvertTo-SecureString '019' -AsPlainText -Force
    if((Numeric-Events $test) -ne '7 8 16'){throw 'Conversion error'}
    $copy=ConvertTo-SecureString (ConvertFrom-SecureString $test)
    if((Numeric-Events $copy) -ne '7 8 16'){throw 'DPAPI failure'}
    $bad=$false
    try{Numeric-Events (ConvertTo-SecureString 'A' -AsPlainText -Force)}catch{$bad=$true}
    if(!$bad){throw 'Non-digit accepted'}
    'PASS: test digits, DPAPI round trip and invalid input rejection. No phone input.'
    exit
}
if($Mode -eq 'Clear'){
    foreach($k in 'X','Z'){
        $file=Join-Path $local "$k.dpapi"
        if(Test-Path $file){Remove-Item -LiteralPath $file}
    }
    'Local shortcuts cleared.'
    exit
}
if($Mode -eq 'Configure'){
    Write-Host 'Optional. Anyone using your Windows session could trigger these shortcuts.'
    Write-Host 'Use only on a trusted personal PC and your own phone. No automatic confirmation.'
    $key=(Read-Host 'Choose Ctrl+Shift+X or Ctrl+Shift+Z (X/Z)').Trim().ToUpperInvariant()
    if($key -notin 'X','Z'){throw 'Choose X or Z.'}
    $value=Read-Host 'Numeric value (hidden)' -AsSecureString
    try{
        [void](Numeric-Events $value)
        ConvertFrom-SecureString $value | Set-Content -LiteralPath "$local\$key.dpapi" -Encoding ascii
    }finally{$value.Dispose()}
    Write-Host 'Saved for this Windows user only.'
    exit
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
    Add-Type -AssemblyName System.Windows.Forms
    Add-Type -Namespace Companion -Name Window -MemberDefinition @'
[System.Runtime.InteropServices.DllImport("user32.dll")] public static extern System.IntPtr GetForegroundWindow();
[System.Runtime.InteropServices.DllImport("user32.dll")] public static extern short GetAsyncKeyState(int key);
'@
    function Down($k){[Companion.Window]::GetAsyncKeyState($k) -lt 0}
    function Focused {
        $mirror.Refresh()
        !$mirror.HasExited -and $mirror.MainWindowHandle -ne [IntPtr]::Zero -and $mirror.MainWindowHandle -eq [Companion.Window]::GetForegroundWindow()
    }
    $env:SDL_AUDIO_DRIVER='directsound'
    $mirror=Start-Process -FilePath $exe -ArgumentList "-d --keyboard=$keyboard" -WorkingDirectory $bin -PassThru -NoNewWindow
    Write-Host 'Close the mirror to stop. Focus the correct numeric field before using X/Z shortcuts.'
    if(Test-Path "$PSScriptRoot\Markers.ps1"){
        Start-Process -FilePath "$PSHOME\powershell.exe" -WindowStyle Hidden -ArgumentList ('-NoProfile -STA -ExecutionPolicy Bypass -File "'+$PSScriptRoot+'\Markers.ps1" -MirrorId '+$mirror.Id)
    }
    while(!$mirror.HasExited){
        Start-Sleep -Milliseconds 80
        if(!(Focused) -or !(Down 17) -or !(Down 16) -or (Down 18)){continue}
        $x=Down 88;$z=Down 90
        if(!($x -xor $z)){continue}
        $key=if($x){'X'}else{'Z'}
        $file="$local\$key.dpapi"
        while((Down 17) -or (Down 16) -or (Down 88) -or (Down 90)){Start-Sleep -Milliseconds 45}
        if(!(Test-Path $file)){continue}
        Start-Sleep -Milliseconds 250
        if(!(Focused) -or (& $adb -d get-serialno) -ne $serial){continue}
        $value=ConvertTo-SecureString (Get-Content -LiteralPath $file -First 1)
        $psi=[Diagnostics.ProcessStartInfo]::new($adb,"-s $serial shell -T")
        $psi.UseShellExecute=$false
        $psi.CreateNoWindow=$true
        $psi.RedirectStandardInput=$true
        $psi.RedirectStandardOutput=$true
        $psi.RedirectStandardError=$true
        $child=$null
        try{
            $child=[Diagnostics.Process]::Start($psi)
            if((Focused) -and (Test-Path $file)){
                $child.StandardInput.Write('input keyevent '+(Numeric-Events $value)+[char]10)
            }
            $child.StandardInput.Close()
            if(!$child.WaitForExit(5000)){$child.Kill();throw 'Phone input timed out. Check the field before trying again.'}
            if($child.ExitCode){throw 'ADB input failed. Check the field before trying again.'}
        }finally{if($child){$child.Dispose()};$value.Dispose()}
    }
}finally{$mutex.ReleaseMutex();$mutex.Dispose()}

