$ErrorActionPreference='Stop'
$root=Split-Path -Parent $PSScriptRoot
$file=Join-Path $root 'Locales.ps1'
if(!(Test-Path -LiteralPath $file)){throw 'Missing language selection and localized interface'}
. $file
$testDir=Join-Path ([IO.Path]::GetTempPath()) ('CompanionLanguage-'+[guid]::NewGuid().ToString('N'))
$path=Join-Path $testDir 'language.txt'
try {
    foreach($sample in @('zh-CN|zh-CN','zh-SG|zh-CN','zh-Hans|zh-CN','zh-Hant|zh-TW','zh-TW|zh-TW','zh-HK|zh-TW','zh-MO|zh-TW','en-GB|en','fr-FR|en')){
        $name,$expected=$sample.Split('|')
        if((Get-CompanionLanguage $path $name) -cne $expected){throw "Wrong fallback for $name"}
    }
    if(Test-Path -LiteralPath $path){throw 'First run should be read-only'}
    $all=@('en','zh-CN','zh-TW')
    foreach($code in $all){
        Save-CompanionLanguage $code $path
        if((Get-CompanionLanguage $path 'de-DE') -cne $code){throw "Lost selection $code"}
        $words=Get-CompanionText $code
        if($words.Count -lt 35){throw 'Incomplete translations'}
        foreach($v in $words.Values){
            if(!$v -or ($code -eq 'en' -and $v -match '[一-龥]') -or ($code -ne 'en' -and $v -notmatch '[一-龥]')){throw "Wrong language for $code"}
        }
    }
    [IO.File]::WriteAllText($path,'invalid')
    if((Get-CompanionLanguage $path 'zh-TW') -cne 'zh-TW'){throw 'Invalid preference should fall back safely'}
    'PASS Windows language mapping, all three dictionaries, settings persistence and invalid data fallback'
}finally{
    if(Test-Path -LiteralPath $path){[IO.File]::Delete($path)}
    if(Test-Path -LiteralPath $testDir){[IO.Directory]::Delete($testDir)}
}
