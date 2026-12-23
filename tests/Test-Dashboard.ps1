param([switch]$Quick)
$ErrorActionPreference='Stop'
$root=Split-Path -Parent $PSScriptRoot
$testDir=Join-Path ([IO.Path]::GetTempPath()) ('CompanionDashboard-'+[guid]::NewGuid().ToString('N'))
$bin=Join-Path $testDir 'ScrcpyCompanion\scrcpy-win64-v5.0.1'
$dashboard=Join-Path $root 'Dashboard.ps1'
$trace=Join-Path $testDir 'probe.log'
$originalLocalAppData=$env:LOCALAPPDATA
$originalScenario=$env:COMPANION_DASHBOARD_TEST_CASE
$originalTrace=$env:COMPANION_DASHBOARD_TEST_TRACE

# The empty-device case uses the normal status classifier with no real PnP query.
function Get-CimInstance { }

function Assert-Probe($scenario,$expected,$commands) {
    [IO.File]::WriteAllText($trace,'')
    $env:COMPANION_DASHBOARD_TEST_CASE=$scenario
    $result=& $dashboard -Diagnose
    if($result -notlike "$expected - *"){
        throw "Expected '$expected' for $scenario but got '$result'"
    }
    $actual=[IO.File]::ReadAllLines($trace) -join ','
    if($actual -cne $commands){throw "Expected '$commands' for $scenario but got '$actual'"}
    "PASS $scenario"
}

function Assert-ProbeCancellation($fakeAdb,$fakeScrcpy) {
    # Exercise the dashboard's worker in a runspace without constructing a window.
    $tokens=$parseErrors=$null
    $ast=[Management.Automation.Language.Parser]::ParseFile($dashboard,[ref]$tokens,[ref]$parseErrors)
    if($parseErrors){throw 'Cannot parse Dashboard.ps1'}
    $workerBody=$ast.Find({
        param($node)
        $node -is [Management.Automation.Language.AssignmentStatementAst] -and
            $node.Left.Extent.Text -eq '$connectionProbe'
    },$false).Right.Expression.ScriptBlock.GetScriptBlock()

    [IO.File]::WriteAllText($trace,'')
    $env:COMPANION_DASHBOARD_TEST_CASE='timeout'
    $cancel=[Threading.CancellationTokenSource]::new()
    $worker=[PowerShell]::Create()
    $operation=$null
    try {
        [void]$worker.AddScript($workerBody.ToString()).AddArgument($fakeAdb).AddArgument($fakeScrcpy).AddArgument($cancel.Token)
        $operation=$worker.BeginInvoke()
        $clock=[Diagnostics.Stopwatch]::StartNew()
        while(([IO.FileInfo]$trace).Length -eq 0 -and $clock.ElapsedMilliseconds -lt 4000){
            Start-Sleep -Milliseconds 25
        }
        if(([IO.FileInfo]$trace).Length -eq 0 -or $operation.IsCompleted){
            throw 'The running probe did not return control to its caller'
        }
        $cancel.Cancel()
        if(!$operation.AsyncWaitHandle.WaitOne(3000)){throw 'The probe remained active after cancellation'}
        if(([IO.File]::ReadAllLines($trace) -join ',') -cne 'devices'){
            throw 'A canceled probe should make only one devices call'
        }
        'PASS background cancellation'
    }finally{
        $cancel.Cancel()
        if($operation){[void]$worker.EndInvoke($operation)}
        $worker.Dispose()
        $cancel.Dispose()
    }
}

try {
    [void][IO.Directory]::CreateDirectory($bin)
    [IO.File]::WriteAllText((Join-Path $testDir 'ScrcpyCompanion\language.txt'),'en')
    [IO.File]::WriteAllText((Join-Path $bin 'scrcpy.exe'),'')
    $env:LOCALAPPDATA=$testDir
    $env:COMPANION_DASHBOARD_TEST_TRACE=$trace

    Add-Type -OutputAssembly (Join-Path $bin 'adb.exe') -OutputType ConsoleApplication -TypeDefinition @'
using System;
using System.IO;
using System.Threading;

public static class FakeDashboardAdb
{
    public static int Main(string[] args)
    {
        string command = String.Join(" ", args);
        string scenario = Environment.GetEnvironmentVariable("COMPANION_DASHBOARD_TEST_CASE");
        string trace = Environment.GetEnvironmentVariable("COMPANION_DASHBOARD_TEST_TRACE");
        int previousCalls = File.ReadAllLines(trace).Length;
        File.AppendAllText(trace, command + Environment.NewLine);
        if (command == "-d get-state")
        {
            Console.WriteLine(scenario == "usb-not-confirmed" ? "unknown" : "device");
            return 0;
        }
        if (command != "devices") return 2;

        if (scenario == "slow-start") Thread.Sleep(5250);
        if (scenario == "timeout" || (scenario == "timeout-retry" && previousCalls == 0))
            Thread.Sleep(19000);
        if (scenario == "server-failure" || (scenario == "server-retry" && previousCalls == 0))
        {
            Console.Error.WriteLine("* daemon not running; starting now at tcp:5037");
            Console.Error.WriteLine("ADB server didn't ACK");
            Console.Error.WriteLine("* failed to start daemon");
            Console.Error.WriteLine("adb.exe: failed to check server version: cannot connect to daemon");
            return 1;
        }
        if (scenario == "unexpected-error")
        {
            Console.Error.WriteLine("adb.exe: unexpected command failure");
            return 1;
        }

        Console.WriteLine("List of devices attached");
        if (scenario == "no-device") return 0;
        if (scenario == "unauthorized")
            Console.WriteLine("test1\tunauthorized");
        else
            Console.WriteLine("test1\tdevice");
        if (scenario == "multiple") Console.WriteLine("test2\toffline");
        return 0;
    }
}
'@

    Assert-Probe 'slow-start' 'Connected' 'devices,-d get-state'
    Assert-Probe 'server-retry' 'Connected' 'devices,devices,-d get-state'
    Assert-Probe 'server-failure' 'Check failed' 'devices,devices'
    Assert-Probe 'unauthorized' 'Authorization needed' 'devices'
    Assert-Probe 'no-device' 'No device' 'devices'
    Assert-Probe 'multiple' 'Multiple devices' 'devices'
    Assert-Probe 'usb-not-confirmed' 'USB not confirmed' 'devices,-d get-state'
    Assert-Probe 'unexpected-error' 'Check failed' 'devices'
    Assert-ProbeCancellation (Join-Path $bin 'adb.exe') (Join-Path $bin 'scrcpy.exe')
    if(!$Quick){
        Assert-Probe 'timeout-retry' 'Connected' 'devices,devices,-d get-state'
        Assert-Probe 'timeout' 'Check timed out' 'devices,devices'
    }
}finally{
    $env:LOCALAPPDATA=$originalLocalAppData
    $env:COMPANION_DASHBOARD_TEST_CASE=$originalScenario
    $env:COMPANION_DASHBOARD_TEST_TRACE=$originalTrace
    if([IO.Directory]::Exists($bin)){
        [IO.File]::Delete((Join-Path $bin 'scrcpy.exe'))
        [IO.File]::Delete((Join-Path $bin 'adb.exe'))
        [IO.Directory]::Delete($bin)
    }
    $preferences=Join-Path $testDir 'ScrcpyCompanion'
    if([IO.Directory]::Exists($preferences)){
        [IO.File]::Delete((Join-Path $preferences 'language.txt'))
        [IO.Directory]::Delete($preferences)
    }
    [IO.File]::Delete($trace)
    if([IO.Directory]::Exists($testDir)){[IO.Directory]::Delete($testDir)}
}
