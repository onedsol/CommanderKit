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

function Copy-Missing([string] $Source, [string] $Dest, [string[]] $ExcludeFiles = @()) {
  # /XC /XN /XO: skip files that already exist in the destination
  $exclude = if ($ExcludeFiles) { @('/XF') + $ExcludeFiles } else { @() }
  robocopy $Source $Dest /E /XC /XN /XO /NJH /NJS /NFL /NDL /NP @exclude | Out-Null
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

# Skins (icon and bar libraries) and the editor. TC PowerPack's skins.exe is left out: it edits
# pp_conf.ini and %COMMANDER_PATH%; CommanderKit.exe /skin <name> switches skins instead.
# smooth, futurist and wincmd are left out too: their icon libraries are 16-bit (NE) files that
# 64-bit Total Commander cannot load. tcpck works (icons by samlab.ws, via TC PowerPack 1.6).
$skipSkins = 'smooth', 'futurist', 'wincmd'
if (Test-Path (Join-Path $From 'skins')) {
  robocopy (Join-Path $From 'skins') (Join-Path $To 'skins') /E /XC /XN /XO /NJH /NJS /NFL /NDL /NP /XF skins.exe /XD @skipSkins | Out-Null
  if ($LASTEXITCODE -ge 8) { throw "robocopy failed ($LASTEXITCODE): skins" }
}
foreach ($old in @('skins.exe') + $skipSkins) {
  $p = Join-Path $To "skins\$old"
  if (Test-Path $p) { Remove-Item $p -Recurse -Force }
}

# Button bars point at their icons as %COMMANDER_PATH%\skins\...; Total Commander is in
# totalcmd\ now, so the pack's own files are %COMMANDERKIT_ROOT%\... (safe to repeat)
$enc = [Text.Encoding]::GetEncoding(1252)
foreach ($bar in Get-ChildItem (Join-Path $To 'skins') -Recurse -Filter *.bar -EA 0) {
  $t = [IO.File]::ReadAllText($bar.FullName, $enc)
  $new = $t -replace '(?i)%COMMANDER_PATH%\\+(skins|plugins|Tools|conf)\\', '%COMMANDERKIT_ROOT%\$1\'
  if ($new -ne $t) { [IO.File]::WriteAllText($bar.FullName, $new, $enc) }
}
New-Item -ItemType Directory -Force (Join-Path $To 'Tools') | Out-Null
# (the 2006 powerpack_*.txt are not copied: build-pack.ps1 writes the pack's own CommanderKit.txt)
foreach ($f in 'Tools\notepad2.exe', 'Tools\Notepad2.txt') {
  $src = Join-Path $From $f; $dst = Join-Path $To $f
  if ((Test-Path $src) -and -not (Test-Path $dst)) { Copy-Item $src $dst }
}

# Remove plugin folders nothing refers to any more (plugins removed or replaced), so builds do
# not carry them: kept are folders the config points to and targets of the plugin manifest
$manifestDirs = @()
$manifestFile = Join-Path $To 'plugins\plugins.json'
if (Test-Path $manifestFile) {
  foreach ($p in (Get-Content $manifestFile -Raw | ConvertFrom-Json).plugins) {
    $t = $p.target -replace '/', '\'
    if ($p.nested) { foreach ($n in $p.nested.PSObject.Properties) { $manifestDirs += (Join-Path $t $n.Value) -replace '\\\.$', '' } } else { $manifestDirs += $t }
  }
}
$manifestDirs = @($manifestDirs | ForEach-Object { $_.TrimEnd('\').ToLower() })
$keepDirs = @($dirs | ForEach-Object { $_.TrimEnd('\').ToLower() }) + $manifestDirs
$pruned = foreach ($d in Get-ChildItem (Join-Path $To 'plugins') -Directory | ForEach-Object { Get-ChildItem $_.FullName -Directory }) {
  $rel = $d.FullName.Substring($To.Length + 1).ToLower()
  if ($keepDirs | Where-Object { $_ -eq $rel -or $_.StartsWith("$rel\") }) { continue }
  Remove-Item $d.FullName -Recurse -Force; $rel
}

# Folders the manifest provides (fetch-plugins.ps1) are not expected in the old pack
$missing = @($missing | Where-Object { $_.ToLower() -notin $manifestDirs })

"Plugin folders copied: $copied of $($dirs.Count)"
if ($pruned) { "Removed $(@($pruned).Count) plugin folders nothing refers to: $($pruned -join ', ')" }
if ($missing) { "Not found in ${From}:"; $missing | ForEach-Object { "  $_" } }
exit 0   # robocopy leaves 1 ("files copied") in $LASTEXITCODE
