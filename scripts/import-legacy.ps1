<#
.SYNOPSIS
  Copies plugins, skins and tools that pack\conf\wincmd.ini refers to from an existing pack.

.DESCRIPTION
  Every plugin folder that pack\conf\wincmd.ini points to is copied from an existing pack (a
  CommanderKit pack or a TC PowerPack 1.6 folder) into pack\plugins, including the external
  packers in plugins\arc. The skins and Notepad2 (the configured editor) are copied too.
  Existing files are never overwritten, so plugins already updated by fetch-plugins.ps1 stay
  updated whichever script runs first.
  Everything copied here is third-party software and is excluded from git (.gitignore).

.EXAMPLE
  .\scripts\import-legacy.ps1 -From "$env:USERPROFILE\Desktop\TC PowerPack"
#>
param(
  [Parameter(Mandatory)] [string] $From,
  [string] $To = (Join-Path $PSScriptRoot '..\pack')
)
$ErrorActionPreference = 'Stop'
$To = [IO.Path]::GetFullPath($To)
$conf = Join-Path $To 'conf\wincmd.ini'
if (-not (Test-Path $conf)) { throw "$conf not found. Run export-config.ps1 first." }

function Copy-Missing([string] $Source, [string] $Dest) {
  # /XC /XN /XO: skip files that already exist in the destination
  robocopy $Source $Dest /E /XC /XN /XO /NJH /NJS /NFL /NDL /NP | Out-Null
  if ($LASTEXITCODE -ge 8) { throw "robocopy failed ($LASTEXITCODE): $Source" }
}

# Folders under plugins\ that the config points to: plugins (.wcx/.wlx/.wfx/.wdx) and the
# external packers in plugins\arc (Rar.exe, Arj.exe...) alike, relative to the pack root
$text = [IO.File]::ReadAllText($conf, [Text.Encoding]::GetEncoding(1252))
$dirs = [regex]::Matches($text, '(?i)%(?:COMMANDERKIT_ROOT|TCPP_ROOT|COMMANDER_PATH)%\\+(plugins\\[^,;"|\r\n]+?\.[a-z0-9]{2,5})(?=["\s,;|]|$)') |
  ForEach-Object { Split-Path (($_.Groups[1].Value) -replace '\\+', '\') } |
  Sort-Object -Unique

$copied = 0; $missing = @()
foreach ($dir in $dirs) {
  $src = Join-Path $From $dir
  if (-not (Test-Path $src)) { $missing += $dir; continue }
  Copy-Missing $src (Join-Path $To $dir)
  $copied++
}

# Skins (icon and bar libraries, skins.exe) and the editor
if (Test-Path (Join-Path $From 'skins')) { Copy-Missing (Join-Path $From 'skins') (Join-Path $To 'skins') }
New-Item -ItemType Directory -Force (Join-Path $To 'Tools') | Out-Null
# (the 2006 powerpack_*.txt are not copied: build-pack.ps1 writes the pack's own CommanderKit.txt)
foreach ($f in 'Tools\notepad2.exe', 'Tools\Notepad2.txt') {
  $src = Join-Path $From $f; $dst = Join-Path $To $f
  if ((Test-Path $src) -and -not (Test-Path $dst)) { Copy-Item $src $dst }
}

"Plugin folders copied: $copied of $($dirs.Count)"
if ($missing) { "Not found in ${From}:"; $missing | ForEach-Object { "  $_" } }
exit 0   # robocopy leaves 1 ("files copied") in $LASTEXITCODE
