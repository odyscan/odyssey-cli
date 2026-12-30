# Installs odyssey on Windows: downloads the binary for this
# architecture from the latest GitHub release, checks its SHA-256 and puts it on PATH.
#
# Environment overrides:
#   ODYSSEY_VERSION       install this version (default: the latest release, never a prerelease)
#   ODYSSEY_INSTALL_DIR   install directory    (default: %USERPROFILE%\.odyssey\bin)
[CmdletBinding()]
param(
    [string] $Version = $env:ODYSSEY_VERSION
)

$ErrorActionPreference = 'Stop'
# Windows PowerShell 5.1 draws a progress bar per chunk, which makes the ~80 MB
# download many times slower. Without -UseBasicParsing, it can also stop to ask a question.
$ProgressPreference = 'SilentlyContinue'

$Repo = 'odyscan/odyssey-cli'
$InstallDir = if ($env:ODYSSEY_INSTALL_DIR) { $env:ODYSSEY_INSTALL_DIR } else { Join-Path $env:USERPROFILE '.odyssey\bin' }

switch ($env:PROCESSOR_ARCHITECTURE) {
    'AMD64' { $Arch = 'x64' }
    'ARM64' { $Arch = 'arm64' }
    default { throw "odyssey installer: unsupported architecture '$($env:PROCESSOR_ARCHITECTURE)'" }
}

if (-not $Version) {
    try {
        $latest = Invoke-RestMethod -UseBasicParsing -Uri "https://api.github.com/repos/$Repo/releases/latest"
    } catch {
        throw "odyssey installer: cannot find the latest release ($($_.Exception.Message)); set ODYSSEY_VERSION to a version from https://github.com/$Repo/releases"
    }
    $Version = $latest.tag_name
}
$Version = $Version -replace '^v', ''

$Asset = "odyssey-win-$Arch.zip"
$Base = "https://github.com/$Repo/releases/download/v$Version"

$Tmp = Join-Path ([IO.Path]::GetTempPath()) ("odyssey-install-" + [IO.Path]::GetRandomFileName())
New-Item -ItemType Directory -Path $Tmp | Out-Null

Write-Host "==> installing odyssey $Version (win-$Arch)"

try {
    try {
        Invoke-WebRequest -UseBasicParsing -Uri "$Base/$Asset" -OutFile (Join-Path $Tmp $Asset)
        Invoke-WebRequest -UseBasicParsing -Uri "$Base/$Asset.sha256" -OutFile (Join-Path $Tmp "$Asset.sha256")
    } catch {
        throw "odyssey installer: download failed from $Base ($($_.Exception.Message))"
    }

    $expected = (Get-Content (Join-Path $Tmp "$Asset.sha256") -Raw).Trim().Split()[0]
    $actual = (Get-FileHash (Join-Path $Tmp $Asset) -Algorithm SHA256).Hash.ToLower()
    if ($actual -ne $expected) { throw "odyssey installer: checksum mismatch: expected $expected, got $actual" }

    Expand-Archive -Path (Join-Path $Tmp $Asset) -DestinationPath $Tmp -Force
    if (-not (Test-Path (Join-Path $Tmp 'odyssey.exe'))) {
        throw "odyssey installer: archive did not contain 'odyssey.exe'"
    }

    New-Item -ItemType Directory -Path $InstallDir -Force | Out-Null
    Move-Item -Path (Join-Path $Tmp 'odyssey.exe') -Destination (Join-Path $InstallDir 'odyssey.exe') -Force
} finally {
    Remove-Item -Path $Tmp -Recurse -Force
}

$userPath = [Environment]::GetEnvironmentVariable('Path', 'User')
if (($userPath -split ';') -notcontains $InstallDir) {
    # A new profile may have no user Path value at all.
    $newPath = if ($userPath) { $userPath.TrimEnd(';') + ';' + $InstallDir } else { $InstallDir }
    [Environment]::SetEnvironmentVariable('Path', $newPath, 'User')
    Write-Host "==> added $InstallDir to the user PATH; open a new terminal to use it"
}

& (Join-Path $InstallDir 'odyssey.exe') --version
if ($LASTEXITCODE -ne 0) { throw "odyssey installer: odyssey $Version is installed but does not run (exit code $LASTEXITCODE)" }
Write-Host "==> odyssey $Version installed to $(Join-Path $InstallDir 'odyssey.exe')"
