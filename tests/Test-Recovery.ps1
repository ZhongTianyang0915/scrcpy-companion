param([switch]$Quick)
$ErrorActionPreference='Stop'
$root=Split-Path -Parent $PSScriptRoot
$box=Join-Path ([IO.Path]::GetTempPath()) ('MirrorTest-'+[guid]::NewGuid().ToString('N'))
[void][IO.Directory]::CreateDirectory($box)
try{
    $sources=@('ShortcutSession.cs','ShortcutStore.cs','Strings.cs','MirrorRecovery.cs') |
        ForEach-Object {Join-Path $root $_} | Where-Object {Test-Path -LiteralPath $_}
    Add-Type -Path $sources -ReferencedAssemblies System.Security,System.Core,System.Drawing,System.Windows.Forms
    $fake=Join-Path $box 'mock-adb.exe'
    Add-Type -TypeDefinition @'
using System;
using System.IO;
using System.Threading;
class MockAdb {
    public static int Main(string[] args) {
        string root=AppDomain.CurrentDomain.BaseDirectory;
        string scenario=File.ReadAllText(root+"case.txt");
        string cmd=String.Join(" ",args);
        string history=root+"calls.txt";
        bool first=!File.Exists(history);
        File.AppendAllText(history,cmd+"\n");
        if(cmd!="-d get-serialno")return 2;
        if(scenario=="slow") Thread.Sleep(5250);
        if(scenario=="timeout" || (scenario=="timeout-once" && first)) Thread.Sleep(25000);
        if(scenario=="transient"&&first) {Console.Error.WriteLine("ADB server didn't ACK");return 1;}
        if(scenario=="unauthorized"){Console.Error.WriteLine("error: device unauthorized");return 1;}
        Console.WriteLine("TEST_USB");
        return 0;
    }
}
'@ -OutputAssembly $fake -OutputType ConsoleApplication
    foreach($mode in 'slow','transient','unauthorized','timeout-once','timeout'){
        if($Quick -and $mode -like 'timeout*'){continue}
        [IO.File]::WriteAllText("$box\case.txt",$mode)
        [IO.File]::Delete("$box\calls.txt")
        $value=$null
        try{$value=[Companion.ShortcutSession]::UsbSerial($fake)}
        catch{
            if($mode -eq 'timeout'){
                if($_.Exception.GetBaseException() -isnot [TimeoutException]){throw}
            }elseif($mode -ne 'unauthorized'){throw}
        }
        $calls=[IO.File]::ReadAllLines("$box\calls.txt")
        $want=if($mode -in 'transient','timeout-once','timeout'){2}else{1}
        if($calls.Count -ne $want -or ($calls|Where-Object {$_ -ne '-d get-serialno'})){throw "Unexpected retry policy: $mode"}
        if($mode -in 'unauthorized','timeout'){if($null -ne $value){throw 'Failed probe accepted'}}
        elseif($value -cne 'TEST_USB'){throw "Missing USB result: $mode"}
        "PASS direct mirror USB detection: $mode"
    }
    if(!('Companion.MirrorRecovery' -as [type])){throw 'Missing mirror recovery'}
    $client=Join-Path $box 'scrcpy.exe'
    Add-Type -Path "$PSScriptRoot\MockMirror.cs" -ReferencedAssemblies System,System.Windows.Forms -OutputAssembly $client -OutputType WindowsApplication
    $children=@{}
    try{
        foreach($mode in 'hung','healthy','socket','recovering','socket6','vanished'){
            if($mode -eq 'socket6' -and ![Net.Sockets.Socket]::OSSupportsIPv6){continue}
            $children[$mode]=Start-Process -FilePath $client -ArgumentList $mode -WorkingDirectory $box -PassThru -WindowStyle Hidden
        }
        $deadline=[DateTime]::UtcNow.AddSeconds(6)
        foreach($mode in $children.Keys){
            while(!(Test-Path "$box\$mode.ready")){
                if($children[$mode].HasExited -or [DateTime]::UtcNow -gt $deadline){throw "Mock mirror did not initialize: $mode"}
                Start-Sleep -Milliseconds 80
            }
        }
        if([Companion.MirrorRecovery]::TryRecover($children['hung'],$client)){throw 'Startup was interrupted'}
        'PASS newly started process protected'
        $owned=[Companion.MirrorRecovery]::new($children['vanished'],$client)
        $owned.Observe([IntPtr]([long][IO.File]::ReadAllText("$box\vanished.ready")))
        [IO.File]::WriteAllText("$box\destroy.fixture",'close')
        Start-Sleep -Seconds 13
        if(!(Test-Path "$box\destroyed.fixture") -or [Companion.MirrorRecovery]::TryRecover($children['vanished'],$client)){throw 'Missing history allowed an unsafe cleanup'}
        'PASS windowless client without ownership history protected'
        if(!$owned.RecoverOwned() -or !$children['vanished'].HasExited){throw 'Known destroyed mirror still holds session'}
        'PASS previously observed mirror with destroyed window safely retired'
        foreach($mode in 'healthy','socket','socket6'){
            if(!$children.ContainsKey($mode)){continue}
            if([Companion.MirrorRecovery]::TryRecover($children[$mode],$client) -or $children[$mode].HasExited){throw "Unexpected cleanup: $mode"}
            "PASS protected $mode"
        }
        if([Companion.MirrorRecovery]::TryRecover($children['hung'],"$box\other\scrcpy.exe")){throw 'Wrong path accepted'}
        'PASS unrelated executable path rejected'
        $signal="$box\recovering.respond"
        $notify=[Threading.Tasks.Task]::Delay(800)
        $job=[PowerShell]::Create()
        try {
            [void]$job.AddScript('param($delay,$file) $delay.Wait();[IO.File]::WriteAllText($file,"ready")').AddArgument($notify).AddArgument($signal)
            $writer=$job.BeginInvoke()
            if([Companion.MirrorRecovery]::TryRecover($children['recovering'],$client) -or $children['recovering'].HasExited){throw 'Recovered process terminated'}
            [void]$job.EndInvoke($writer)
            if(!(Test-Path $signal)){throw 'Recovery signal failed'}
            'PASS transient hang recovers during the grace period'
        } finally {$job.Dispose()}
        if(![Companion.MirrorRecovery]::TryRecover($children['hung'],$client) -or !$children['hung'].HasExited){throw 'Hung disconnected mirror was not cleaned up'}
        'PASS only the disconnected hidden hung mirror exited'
    }finally{
        foreach($p in $children.Values){
            if(!$p.HasExited -and $p.Path -eq $client){$p.Kill();[void]$p.WaitForExit(2500)}
            $p.Dispose()
        }
    }
}finally{
    if([IO.Path]::GetFileName($box) -match '^MirrorTest-[a-f0-9]{32}$' -and [IO.Path]::GetDirectoryName($box) -eq [IO.Path]::GetTempPath().TrimEnd('\')){
        Remove-Item -LiteralPath $box -Recurse -Force
    }
}
