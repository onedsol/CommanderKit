<#
.SYNOPSIS
  Builds the portable TC PowerPack: a complete pack for yourself, or a public release zip.

.DESCRIPTION
  Default (complete pack in dist\TC PowerPack):
    1. Total Commander from totalcmd\ (without the installer's uninstaller files and wincmd.ini;
       the launcher always passes its own configuration with /I= and /F=)
    2. pack\ (configuration, button bars, skins, tools and plugins)
    3. the launcher from build\Win32\Release
    4. your licence key, only when -LicenseKey is given
  -Release (public zip in dist\): the launcher, the clean configuration, button bars, the
    plugin manifest, fetch-plugins.ps1 and README.txt. No Total Commander, no plugin files,
    no licence key: whoever downloads it adds Total Commander and runs fetch-plugins.ps1.
  Add -Zip to zip the complete pack too. Never publish a complete pack built with -LicenseKey.

.EXAMPLE
  .\scripts\build-pack.ps1 -LicenseKey "$env:USERPROFILE\Documents\wincmd.key"
.EXAMPLE
  .\scripts\build-pack.ps1 -Release
#>
param(
  [string] $Out = (Join-Path $PSScriptRoot '..\dist'),
  [string] $TotalCmd = (Join-Path $PSScriptRoot '..\totalcmd'),
  [string] $Pack = (Join-Path $PSScriptRoot '..\pack'),
  [string] $Launcher = (Join-Path $PSScriptRoot '..\build\Win32\Release\TCPowerPack.exe'),
  [string] $LicenseKey,
  [switch] $Release,
  [switch] $Zip
)
$ErrorActionPreference = 'Stop'
$Out = [IO.Path]::GetFullPath($Out); $Pack = [IO.Path]::GetFullPath($Pack)
if ($Release -and $LicenseKey) { throw '-LicenseKey cannot be used with -Release: a public release must not contain your key.' }
$needs = @("$Pack\conf\pp_conf.ini", $Launcher) + $(if (-not $Release) { "$TotalCmd\TOTALCMD64.EXE" })
foreach ($need in $needs) { if (-not (Test-Path $need)) { throw "Missing: $need" } }
$version = (Get-Item $Launcher).VersionInfo.FileVersion

$dest = Join-Path $Out $(if ($Release) { "TCPowerPack-$version" } else { 'TC PowerPack' })
if (Test-Path $dest) { Remove-Item $dest -Recurse -Force }
New-Item -ItemType Directory -Force $dest | Out-Null

function Copy-Tree([string] $Source, [string] $Target, [string[]] $Options) {
  # Options may start with file names, which robocopy expects right after the folders
  $a = @($Source, $Target) + $Options + @('/NJH', '/NJS', '/NFL', '/NDL', '/NP')
  robocopy @a | Out-Null
  if ($LASTEXITCODE -ge 8) { throw "robocopy failed ($LASTEXITCODE): $Source" }
}

if ($Release) {
  # Configuration and manifest only: no third-party files
  Copy-Tree "$Pack\conf" "$dest\conf" @()
  Copy-Tree $Pack $dest @('*.BAR', 'TCPowerPack.ini.sample')
  Copy-Tree "$Pack\plugins" "$dest\plugins" @('plugins.json')
  Copy-Tree $PSScriptRoot "$dest\scripts" @('fetch-plugins.ps1')
  @"
TC PowerPack $version - portable launcher for Total Commander 32/64-bit

1. Copy Total Commander (TOTALCMD64.EXE, TOTALCMD.EXE and its files) into this folder,
   or install Total Commander here. Get it from https://www.ghisler.com
2. Download the plugins (PowerShell):
     powershell -ExecutionPolicy Bypass -File scripts\fetch-plugins.ps1
3. Optional: put your wincmd.key licence file in this folder.
4. Start TCPowerPack.exe. /32 or /64 picks the version; see TCPowerPack.ini.sample.

Launcher source and licence (MIT): https://github.com/onedsol/TCPowerPack
Total Commander is shareware by Christian Ghisler. Plugins belong to their authors.
"@ -replace "`r?`n", "`r`n" | Set-Content "$dest\README.txt" -Encoding ASCII
} else {
  Copy-Tree $TotalCmd $dest @('/E', '/XF', 'wincmd.key', 'wincmd.ini', 'TCUNINST.EXE', 'TCUNIN64.EXE', '*.WUL')
  Copy-Tree $Pack $dest @('/E', '/XF', 'wincmd.key', 'plugins.json')
  if ($LicenseKey) { Copy-Item $LicenseKey (Join-Path $dest 'wincmd.key') }
}
Copy-Item $Launcher $dest

$files = Get-ChildItem $dest -Recurse -File
'{0} files, {1:N1} MB in {2}' -f $files.Count, (($files | Measure-Object Length -Sum).Sum / 1MB), $dest
if ($LicenseKey) { 'Contains your licence key: do not publish this build.' }
if ($Release -or $Zip) {
  $zipFile = "$dest.zip"
  if (Test-Path $zipFile) { Remove-Item $zipFile }
  Compress-Archive -Path $dest -DestinationPath $zipFile
  'Zip: {0} ({1:N1} MB)' -f $zipFile, ((Get-Item $zipFile).Length / 1MB)
}
exit 0   # robocopy leaves 1 ("files copied") in $LASTEXITCODE
