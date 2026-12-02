<#
.SYNOPSIS
  Sets the TC PowerPack version everywhere it is stored.

.DESCRIPTION
  The version (MAJOR.MINOR.PATCH) lives in VERSION at the repository root. This script
  writes it there and into the launcher's version resource (src\TCPowerPack.rc: file version
  MAJOR.MINOR.PATCH.0, product version MAJOR.MINOR.PATCH), and in CHANGELOG.md turns the
  "Unreleased" notes into the new version's section with today's date.
  Commit the result, then tag it vMAJOR.MINOR.PATCH to publish a release.

.EXAMPLE
  .\scripts\set-version.ps1 1.0.1
#>
param(
  [Parameter(Mandatory)] [ValidatePattern('^\d+\.\d+\.\d+$')] [string] $Version
)
$ErrorActionPreference = 'Stop'
$root = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
$parts = $Version.Split('.')
$fileVersion = "$Version.0"
$ascii = [Text.Encoding]::ASCII

# VERSION
[IO.File]::WriteAllText((Join-Path $root 'VERSION'), "$Version`r`n", $ascii)

# Version resource
$rcPath = Join-Path $root 'src\TCPowerPack.rc'
$rc = [IO.File]::ReadAllText($rcPath, $ascii)
$comma = ($parts + '0') -join ','
$rc = $rc -replace '(?m)^(FILEVERSION|PRODUCTVERSION) [\d,]+', "`$1 $comma"
$rc = $rc -replace '("FileVersion", ")[^"\\]*', "`${1}$fileVersion"
$rc = $rc -replace '("ProductVersion", ")[^"\\]*', "`${1}$Version"
[IO.File]::WriteAllText($rcPath, $rc, $ascii)

# CHANGELOG: the Unreleased notes become this version's section
$logPath = Join-Path $root 'CHANGELOG.md'
$log = [IO.File]::ReadAllText($logPath)
if ($log -match "(?m)^## \[$([regex]::Escape($Version))\]") {
  "CHANGELOG.md already has a $Version section; left unchanged."
} else {
  $heading = "## [Unreleased]`r`n`r`n## [$Version] - $(Get-Date -Format 'yyyy-MM-dd')"
  $log = [regex]::Replace($log, '(?m)^## \[Unreleased\]\r?$', $heading.Replace('$', '$$'), 1)
  [IO.File]::WriteAllText($logPath, $log)
}

"Version $Version set in VERSION, src\TCPowerPack.rc ($fileVersion) and CHANGELOG.md."
'Rebuild the launcher, commit, then tag: git tag v' + $Version
