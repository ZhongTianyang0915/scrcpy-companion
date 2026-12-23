$ErrorActionPreference='Stop'
$root=Split-Path -Parent $PSScriptRoot
$box=Join-Path ([IO.Path]::GetTempPath()) ('CompanionTest-'+[guid]::NewGuid().ToString('N'))
[void][IO.Directory]::CreateDirectory($box)
try{
    $files=@("$root\ShortcutStore.cs","$root\ShortcutSession.cs","$PSScriptRoot\ShortcutTests.cs")
    if(!(Test-Path $files[0]) -or !(Test-Path $files[1])){throw 'Missing shortcut store and listener. No presets can be added.'}
    $files+=@("$root\ShortcutEditor.cs","$root\MirrorRecovery.cs")
    $files+=@("$root\Strings.cs","$PSScriptRoot\EditorLanguages.cs")
    Add-Type -Path $files -ReferencedAssemblies System.Security,System.Core,System.Drawing,System.Windows.Forms
    Add-Type -TypeDefinition @'
using System;
using System.IO;
class FakeUsb {
    static int Main(string[] args) {
        switch (String.Join(" ",args)) {
            case "devices -l": Console.WriteLine("List of devices attached\nA\tdevice product:dummy transport_id:81"); return 0;
            case "-d get-serialno": Console.WriteLine("A"); return 0;
            case "-t 81 shell -T":
                File.WriteAllText(Path.Combine(AppDomain.CurrentDomain.BaseDirectory,"stdin.fixture"),Console.In.ReadToEnd());
                return 0;
            default: return 1;
        }
    }
}
'@ -OutputAssembly "$box\fake-adb.exe" -OutputType ConsoleApplication
    $data=Join-Path $box 'test-data'
    [void][IO.Directory]::CreateDirectory($data)
    $test=ConvertTo-SecureString '019' -AsPlainText -Force
    try{ConvertFrom-SecureString $test | Set-Content -LiteralPath "$data\X.dpapi" -Encoding ascii}finally{$test.Dispose()}
    [Companion.ShortcutTests]::Run($data)
    $editorDir=Join-Path $box 'test-editor'
    [void][IO.Directory]::CreateDirectory($editorDir)
    [Companion.EditorLanguages]::Run($editorDir)
}finally{
    if([IO.Path]::GetFileName($box) -match '^CompanionTest-[a-f0-9]{32}$' -and [IO.Path]::GetDirectoryName($box) -eq [IO.Path]::GetTempPath().TrimEnd('\')){
        Remove-Item -LiteralPath $box -Recurse -Force
    }
}
