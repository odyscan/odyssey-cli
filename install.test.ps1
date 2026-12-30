# Runs install.ps1 against a made-up release: functions here take the place of the two download commands.
$ErrorActionPreference = 'Stop'
$installer = Join-Path $PSScriptRoot 'install.ps1'
$scratch = Join-Path ([IO.Path]::GetTempPath()) ('install-test-' + [IO.Path]::GetRandomFileName())
New-Item -ItemType Directory -Path "$scratch\release" | Out-Null
$env:TMP = $env:TEMP = "$scratch\temp"
New-Item -ItemType Directory -Path $env:TEMP | Out-Null
$env:ODYSSEY_INSTALL_DIR = "$scratch\bin"

# Only Windows PowerShell can compile a program with Add-Type.
@'
param($Output)
Add-Type -OutputType ConsoleApplication -OutputAssembly $Output -TypeDefinition @"
public static class Program
{
    public static int Main()
    {
        System.Console.WriteLine("9.8.7+fake");
        return System.Environment.GetEnvironmentVariable("FAKE_FAILS") == null ? 0 : 3;
    }
}
"@
'@ | Set-Content "$scratch\compile.ps1"
powershell -NoProfile -ExecutionPolicy Bypass -File "$scratch\compile.ps1" "$scratch\odyssey.exe"
if (-not (Test-Path "$scratch\odyssey.exe")) { throw 'cannot build the fake odyssey.exe' }
foreach ($arch in 'x64', 'arm64') {
    $zip = "$scratch\release\odyssey-win-$arch.zip"
    Compress-Archive -Path "$scratch\odyssey.exe" -DestinationPath $zip
    "$((Get-FileHash $zip -Algorithm SHA256).Hash.ToLower())  odyssey-win-$arch.zip" | Set-Content "$zip.sha256"
}

$global:FakeRelease = "$scratch\release"
$global:FakeLatest = $true
function global:Invoke-RestMethod {
    param($Uri, [switch] $UseBasicParsing)
    if (-not $global:FakeLatest) { throw '404' }
    if ($Uri -ne 'https://api.github.com/repos/odyscan/odyssey-cli/releases/latest') { throw "unexpected $Uri" }
    [pscustomobject]@{ tag_name = 'v9.8.7' }
}
function global:Invoke-WebRequest {
    param($Uri, $OutFile, [switch] $UseBasicParsing)
    # Without the switch, Windows PowerShell 5.1 can stop to ask a question.
    if (-not $UseBasicParsing) { throw "no -UseBasicParsing for $Uri" }
    $base = 'https://github.com/odyscan/odyssey-cli/releases/download/v9.8.7/'
    if (-not $Uri.StartsWith($base)) { throw "404 $Uri" }
    Copy-Item (Join-Path $global:FakeRelease $Uri.Substring($base.Length)) $OutFile
}

$script:failures = 0
function Check($what, $ok) {
    if ($ok) { Write-Host "ok: $what" } else { Write-Host "FAILED: $what"; $script:failures++ }
}
function Fails($message, [scriptblock] $run) {
    try { & $run *> $null; $false } catch { "$_" -like "*$message*" }
}
$binary = "$scratch\bin\odyssey.exe"

Get-Content $installer -Raw | Invoke-Expression
Check 'irm | iex installs the latest release' (Test-Path $binary)
Remove-Item $binary
& $installer -Version v9.8.7
Check 'installs a chosen version, with or without the v' (Test-Path $binary)
$entries = [Environment]::GetEnvironmentVariable('Path', 'User') -split ';' | Where-Object { $_ -eq "$scratch\bin" }
Check 'adds the folder to PATH once' (@($entries).Count -eq 1)

$env:FAKE_FAILS = '1'
Check 'fails when odyssey does not run' (Fails 'does not run' { & $installer })
Remove-Item Env:FAKE_FAILS
Check 'fails without the archive' (Fails 'download failed' { & $installer -Version 1.0.0 })
$global:FakeLatest = $false
Check 'says what to do without a release' (Fails 'set ODYSSEY_VERSION' { & $installer })
$global:FakeLatest = $true
Get-ChildItem "$scratch\release\*.sha256" | ForEach-Object { '0000  changed' | Set-Content $_ }
Remove-Item $binary
Check 'refuses an archive with another checksum' ((Fails 'checksum mismatch' { & $installer }) -and -not (Test-Path $binary))
Check 'leaves nothing in the temp folder' (@(Get-ChildItem $env:TEMP -Filter 'odyssey-install-*').Count -eq 0)

exit $script:failures
