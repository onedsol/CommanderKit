<#
.SYNOPSIS
  Copies the shareable PowerPack settings from a working pack into pack\, with personal data removed.

.DESCRIPTION
  Reads conf\*.ini and the *.BAR files of a working TC PowerPack folder and writes clean
  defaults to pack\conf and pack\ in this repository:
    - pp_conf.ini: drops history, window positions, tabs and caches, the panel paths, the
      personal directory menu, and the plugins that are obsolete or built into TC 11;
      renumbers the Lister and Content plugin lists.
    - pp_ftp.ini: keeps the general settings and the public sample connection only.
    - Plugin settings that hold no personal data are copied unchanged.
  Files are written in the source's ANSI code page (Windows-1252), as Total Commander expects.

.EXAMPLE
  .\scripts\export-config.ps1 -From "$env:USERPROFILE\Desktop\TC PowerPack"
#>
param(
  [Parameter(Mandatory)] [string] $From,
  [string] $To = (Join-Path $PSScriptRoot '..\pack')
)
$ErrorActionPreference = 'Stop'
$enc = [Text.Encoding]::GetEncoding(1252)
$To = [IO.Path]::GetFullPath($To)
New-Item -ItemType Directory -Force (Join-Path $To 'conf') | Out-Null

# Sections that only hold history, window positions or caches
$dropSections = @(
  'Command line history', 'SearchText', 'SearchName', 'SearchIn', 'MkDirHistory',
  'RenameSearchFind', 'RenameSearchReplace', 'NewFileHistory', 'LeftHistory', 'RightHistory',
  'lefttabs', 'righttabs', 'ButtonbarCache', 'SplitPerFile',
  'PackerPlugins64', 'FileSystemPlugins64', 'ContentPlugins64', 'ListerPlugins64'
)
$dropSectionPattern = '^\d+x\d+ \(\d+x\d+\)$'   # per-resolution window positions
$dropKeys = @{
  'left' = @('path'); 'right' = @('path')
  'Configuration' = @('LastRunAs', 'InstallDir')
}

# Plugins that are obsolete, built into TC 11, or replaced by a plugin already in the pack
# (see docs\plugins-64bit.md)
$removedPlugins = @(
  'NokiaFS.wfx', 'MotoP2K.wfx', 'SGHFS.wfx', 'SymbFS.wfx', 'CanonCam.wfx', 'neropanel.wfx',
  'TCBurner.wfx', 'complex.wfx', 'TWinAmp.wfx', 'POP3Plugin.wfx', 'NetworkAlt.wfx',
  'seeker.wfx', 'fsnetstat.wfx', 'versions.wfx', 'IECache.wfx',
  'flashview.wlx', 'SWFView.wlx', 'swflst.wlx', 'Playlist.wlx', 'arcview.wlx', 'tcCld.wlx',
  'dbx.wcx', 'dsp.wcx', 'Ppmd.wcx',
  'checksum.wcx', 'bzip2dll.wcx', '7zip.wcx', 'filesys.wdx',
  'UnInstTC.wfx', 'wmdmplug.wfx', 'plugin_sftp.wfx'
)
$pluginSections = 'PackerPlugins', 'FileSystemPlugins', 'ListerPlugins', 'ContentPlugins'
$numberedSections = 'ListerPlugins', 'ContentPlugins'

$genericDirMenu = @(
  'menu1=Desktop', 'cmd1=cd %USERPROFILE%\Desktop',
  'menu2=Documents', 'cmd2=cd %USERPROFILE%\Documents',
  'menu3=Downloads', 'cmd3=cd %USERPROFILE%\Downloads',
  'menu4=Program Files', 'cmd4=cd %ProgramFiles%',
  'menu5=Temp', 'cmd5=cd %TEMP%',
  'menu6=-',
  'menu7=TC PowerPack', 'cmd7=cd %COMMANDER_PATH%'
)

function Read-Ini([string] $Path) {
  # Ordered list of sections, each an ordered list of raw lines; '' holds lines before the first section
  $sections = [ordered]@{ '' = [Collections.Generic.List[string]]::new() }
  $current = ''
  foreach ($line in [IO.File]::ReadAllLines($Path, $enc)) {
    if ($line -match '^\s*\[(.+)\]\s*$') {
      $current = $Matches[1]
      if (-not $sections.Contains($current)) { $sections[$current] = [Collections.Generic.List[string]]::new() }
      continue
    }
    $sections[$current].Add($line)
  }
  $sections
}

function Write-Ini($Sections, [string] $Path) {
  $out = [Collections.Generic.List[string]]::new()
  foreach ($name in $Sections.Keys) {
    $lines = @($Sections[$name] | Where-Object { $_.Trim() -ne '' })
    if ($name -eq '') { $out.AddRange([string[]]$lines); continue }
    $out.Add("[$name]")
    if ($lines) { $out.AddRange([string[]]$lines) }
    $out.Add('')
  }
  [IO.File]::WriteAllText($Path, (($out | ForEach-Object { Convert-PackPath $_ }) -join "`r`n"), $enc)
}

# Total Commander lives in totalcmd\, so %COMMANDER_PATH% points there. Paths to the pack's own
# files use %TCPP_ROOT%, which the launcher sets to the pack folder.
function Convert-PackPath([string] $Line) {
  $Line = $Line -replace '(?i)%COMMANDER_PATH%\\+(plugins|skins|Tools|conf|temp|powerpack_)', '%TCPP_ROOT%\$1'
  $Line -replace '(?i)^(cmd\d+=cd )%COMMANDER_PATH%\s*$', '$1%TCPP_ROOT%'
}

function Get-PluginFile([string] $Line) {
  if ($Line -match '(?i)([^\\,=]+\.(wcx|wlx|wfx|wdx))\s*$') { $Matches[1] }
}

# --- pp_conf.ini
$conf = Read-Ini (Join-Path $From 'conf\pp_conf.ini')
$report = [Collections.Generic.List[string]]::new()
foreach ($name in @($conf.Keys)) {
  if ($name -in $dropSections -or $name -match $dropSectionPattern) {
    $conf.Remove($name); $report.Add("dropped section [$name]"); continue
  }
  if ($dropKeys.ContainsKey($name)) {
    $keep = $conf[$name] | Where-Object { $_ -notmatch ('^(' + ($dropKeys[$name] -join '|') + ')=') }
    $conf[$name] = [Collections.Generic.List[string]]@($keep)
  }
}
$conf['DirMenu'] = [Collections.Generic.List[string]]$genericDirMenu

# User menu: "TC PowerPack Info" shows this pack's own TCPowerPack.txt (made by build-pack.ps1)
# instead of the 2006 powerpack_en.txt, and the home page is this project
if ($conf.Contains('user')) {
  $conf['user'] = [Collections.Generic.List[string]]@($conf['user'] | ForEach-Object {
    $_ -replace '(?i)%(COMMANDER_PATH|TCPP_ROOT)%\\+powerpack_(en|pl)\.txt\b', '%TCPP_ROOT%\TCPowerPack.txt' `
       -replace '(?i)^(cmd\d+=)https?://totalcmd\.pl/powerpack/?\s*$', '$1https://github.com/onedsol/TCPowerPack' })
}

foreach ($name in $pluginSections) {
  if (-not $conf.Contains($name)) { continue }
  if ($name -in $numberedSections) {
    # Entries are "N=path" plus "N_detect=..."; TC stops at the first missing number, so renumber
    $groups = [ordered]@{}
    foreach ($line in $conf[$name]) {
      if ($line -match '^(\d+)(_\w+)?=(.*)$') {
        if (-not $groups.Contains($Matches[1])) { $groups[$Matches[1]] = [Collections.Generic.List[string]]::new() }
        $groups[$Matches[1]].Add($line)
      }
    }
    $kept = [Collections.Generic.List[string]]::new(); $n = 0
    foreach ($idx in ($groups.Keys | Sort-Object { [int]$_ })) {
      $main = $groups[$idx] | Where-Object { $_ -match '^\d+=' } | Select-Object -First 1
      if ($main -and (Get-PluginFile $main) -in $removedPlugins) { $report.Add("removed $name $(Get-PluginFile $main)"); continue }
      foreach ($line in $groups[$idx]) { $kept.Add(($line -replace '^\d+', "$n")) }
      $n++
    }
    $conf[$name] = $kept
  } else {
    $keep = [Collections.Generic.List[string]]::new()
    foreach ($line in $conf[$name]) {
      $file = Get-PluginFile $line
      if ($file -and $file -in $removedPlugins) { $report.Add("removed $name $file"); continue }
      $keep.Add($line)
    }
    $conf[$name] = $keep
  }
}
Write-Ini $conf (Join-Path $To 'conf\pp_conf.ini')

# --- pp_ftp.ini: general settings and the public sample connection only
$ftp = Read-Ini (Join-Path $From 'conf\pp_ftp.ini')
$cleanFtp = [ordered]@{ '' = [Collections.Generic.List[string]]::new() }
if ($ftp.Contains('General')) {
  $cleanFtp['General'] = [Collections.Generic.List[string]]@($ftp['General'] |
    Where-Object { $_ -notmatch '^e-mail=' } | ForEach-Object { $_ -replace '^LogFile=\.\\', 'LogFile=%TCPP_ROOT%\' })
}
if ($ftp.Contains('default')) { $cleanFtp['default'] = $ftp['default'] }
$cleanFtp['connections'] = [Collections.Generic.List[string]]@('1=ftp.icm.edu.pl')
$cleanFtp['ftp.icm.edu.pl'] = [Collections.Generic.List[string]]@(
  'host=ftp.icm.edu.pl', 'username=anonymous', 'anonymous=1', 'pasvmode=1')
Write-Ini $cleanFtp (Join-Path $To 'conf\pp_ftp.ini')

# --- plugin settings without personal data, and the text button bars
foreach ($f in 'lsplugin.ini', 'ShellDetails.ini', 'DirSizeCalc.ini', '3dsmax.ini', 'Uninstaller64.ini') {
  $src = Join-Path $From "conf\$f"
  if (Test-Path $src) {
    $lines = [IO.File]::ReadAllLines($src, $enc) | ForEach-Object { Convert-PackPath $_ }
    [IO.File]::WriteAllText((Join-Path $To "conf\$f"), (($lines -join "`r`n") + "`r`n"), $enc)
  }
}
foreach ($f in 'DEFAULT.BAR', 'NO.BAR', 'VERTICAL.BAR') {
  $src = Join-Path $From $f
  if (Test-Path $src) { Copy-Item $src (Join-Path $To $f) -Force }
}

$report | Group-Object { ($_ -split ' ')[0] } | ForEach-Object { "{0}: {1}" -f $_.Name, $_.Count }
"Written to $To"
