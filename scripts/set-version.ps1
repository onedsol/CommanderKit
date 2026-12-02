<#
.SYNOPSIS
  Shows or sets the CommanderKit version.

.DESCRIPTION
  The version (MAJOR.MINOR.PATCH) lives in VERSION at the repository root. Setting it writes it
  there and into the launcher's version resource (src\CommanderKit.rc: file version
  MAJOR.MINOR.PATCH.0, product version MAJOR.MINOR.PATCH), and in CHANGELOG.md turns the
  "Unreleased" notes into the new version's section with today's date.

    show (or nothing)  print the version as recorded in each place, and any mismatch
    patch              1.2.3 -> 1.2.4   fixes
    minor              1.2.3 -> 1.3.0   new features
    major              1.2.3 -> 2.0.0   incompatible changes
    X.Y.Z              that version; lower than the current one only with -Force

  After setting a version: rebuild the launcher, commit, then tag it vMAJOR.MINOR.PATCH to
  publish a release.

.EXAMPLE
  .\scripts\set-version.ps1
.EXAMPLE
  .\scripts\set-version.ps1 patch
.EXAMPLE
  .\scripts\set-version.ps1 2.0.0
#>
param(
  [Parameter(Position = 0)]
  [ValidatePattern('^(show|patch|minor|major|\d+\.\d+\.\d+)$')]
  [string] $Version = 'show',
  [switch] $Force
)
$ErrorActionPreference = 'Stop'
$root = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
$ascii = [Text.Encoding]::ASCII
$versionPath = Join-Path $root 'VERSION'
$rcPath = Join-Path $root 'src\CommanderKit.rc'
$logPath = Join-Path $root 'CHANGELOG.md'

$current = (Get-Content $versionPath -TotalCount 1).Trim()
if ($current -notmatch '^\d+\.\d+\.\d+$') { throw "VERSION holds '$current', expected MAJOR.MINOR.PATCH." }
$cur = [int[]]$current.Split('.')

if ($Version -eq 'show') {
  $rc = [IO.File]::ReadAllText($rcPath, $ascii)
  $rcFile = if ($rc -match '"FileVersion", "([^"\\]*)') { $Matches[1] } else { '?' }
  $rcProduct = if ($rc -match '"ProductVersion", "([^"\\]*)') { $Matches[1] } else { '?' }
  $exePath = Join-Path $root 'build\Win32\Release\CommanderKit.exe'
  $exe = if (Test-Path $exePath) { (Get-Item $exePath).VersionInfo.FileVersion } else { 'not built' }
  $log = [IO.File]::ReadAllText($logPath)
  $logLatest = if ($log -match '(?m)^## \[(\d+\.\d+\.\d+)\]') { $Matches[1] } else { 'none' }
  $unreleased = [regex]::Match($log, '(?ms)^## \[Unreleased\][^\n]*\n(.*?)(?=^## \[|\z)').Groups[1].Value.Trim()
  # No tag yet makes git describe fail; that only means "none"
  $tag = $null
  if (Get-Command git -EA 0) {
    try { $tag = & { $ErrorActionPreference = 'Continue'; git -C $root describe --tags --abbrev=0 --match 'v*' 2>$null } } catch { $tag = $null }
    if ($LASTEXITCODE -ne 0) { $tag = $null }
    $global:LASTEXITCODE = 0   # not a failure of this script
  }

  "Version:             $current"
  "Launcher resource:   file $rcFile, product $rcProduct"
  "Built launcher:      $exe"
  "CHANGELOG latest:    $logLatest" + $(if ($unreleased) { ' (Unreleased has notes)' } else { '' })
  "Latest git tag:      $(if ($tag) { $tag } else { 'none' })"
  ''
  $problems = @()
  if ($rcFile -ne "$current.0" -or $rcProduct -ne $current) { $problems += 'src\CommanderKit.rc differs: run set-version.ps1 ' + $current }
  if ($exe -ne 'not built' -and $exe -ne "$current.0") { $problems += 'built launcher differs: rebuild it' }
  if ($logLatest -ne $current) {
    $problems += if ($log -match "(?m)^## \[$([regex]::Escape($current))\]") { "CHANGELOG.md's newest section is $logLatest, not $current" }
                 else { "CHANGELOG.md has no $current section" }
  }
  if ($problems) { 'Out of sync:'; $problems | ForEach-Object { "  - $_" } } else { 'All in sync.' }
  ''
  'Next: patch {0}.{1}.{2}, minor {0}.{3}.0, major {4}.0.0' -f $cur[0], $cur[1], ($cur[2] + 1), ($cur[1] + 1), ($cur[0] + 1)
  return
}

$new = switch ($Version) {
  'patch' { '{0}.{1}.{2}' -f $cur[0], $cur[1], ($cur[2] + 1) }
  'minor' { '{0}.{1}.0' -f $cur[0], ($cur[1] + 1) }
  'major' { '{0}.0.0' -f ($cur[0] + 1) }
  default { $Version }
}
if ([version]$new -lt [version]$current -and -not $Force) {
  throw "$new is lower than the current version $current. Use -Force to go back."
}

$parts = $new.Split('.')
$fileVersion = "$new.0"

# VERSION
[IO.File]::WriteAllText($versionPath, "$new`r`n", $ascii)

# Version resource
$rc = [IO.File]::ReadAllText($rcPath, $ascii)
$comma = ($parts + '0') -join ','
$rc = $rc -replace '(?m)^(FILEVERSION|PRODUCTVERSION) [\d,]+', "`$1 $comma"
$rc = $rc -replace '("FileVersion", ")[^"\\]*', "`${1}$fileVersion"
$rc = $rc -replace '("ProductVersion", ")[^"\\]*', "`${1}$new"
[IO.File]::WriteAllText($rcPath, $rc, $ascii)

# CHANGELOG: the Unreleased notes become this version's section
$log = [IO.File]::ReadAllText($logPath)
if ($log -match "(?m)^## \[$([regex]::Escape($new))\]") {
  "CHANGELOG.md already has a $new section; left unchanged."
} else {
  $heading = "## [Unreleased]`r`n`r`n## [$new] - $(Get-Date -Format 'yyyy-MM-dd')"
  $log = [regex]::Replace($log, '(?m)^## \[Unreleased\]\r?$', $heading.Replace('$', '$$'), 1)
  [IO.File]::WriteAllText($logPath, $log)
}

"Version $current -> $new in VERSION, src\CommanderKit.rc ($fileVersion) and CHANGELOG.md."
"Next: rebuild the launcher, commit, then: git tag v$new"
