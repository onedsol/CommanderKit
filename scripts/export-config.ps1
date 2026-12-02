<#
.SYNOPSIS
  Copies the shareable settings from a working pack into pack\, with personal data removed.

.DESCRIPTION
  Reads conf\*.ini and the *.BAR files of a working CommanderKit pack, or of a TC PowerPack 1.6
  folder, and writes clean defaults to pack\conf and pack\ in this repository:
    - wincmd.ini (from wincmd.ini or TC PowerPack's pp_conf.ini): drops history, window
      positions, tabs and caches, the panel paths, the personal directory menu, and the
      plugins that are obsolete or built into TC 11; renumbers the Lister and Content plugin
      lists.
    - wcx_ftp.ini (from wcx_ftp.ini or pp_ftp.ini): keeps the general settings and the public
      sample connection only.
    - Plugin settings that hold no personal data are copied.
  Paths to the pack's own files become %COMMANDERKIT_ROOT%\..., set by the launcher.
  Files are written in the source's ANSI code page (Windows-1252), as Total Commander expects.

.EXAMPLE
  .\scripts\export-config.ps1 -From "$env:USERPROFILE\Desktop\CommanderKit"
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
  'menu7=CommanderKit', 'cmd7=cd %COMMANDERKIT_ROOT%'
)
$projectUrl = 'https://github.com/onedsol/CommanderKit'

# TC PowerPack skins whose icon libraries are 16-bit (NE) files that 64-bit Total Commander
# cannot load; tcpck (32-bit PE) works and stays
$removedSkins = 'smooth', 'futurist', 'wincmd'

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
# files use %COMMANDERKIT_ROOT%, which the launcher sets to the pack folder. %TCPP_ROOT% is the
# name used before the project was renamed; TC PowerPack's config file names become TC's own.
function Convert-PackPath([string] $Line) {
  $Line = $Line -replace '(?i)%(COMMANDER_PATH|TCPP_ROOT)%\\+(plugins|skins|Tools|conf|temp)', '%COMMANDERKIT_ROOT%\$2'
  $Line = $Line -replace '(?i)^(cmd\d+=cd )%(COMMANDER_PATH|TCPP_ROOT)%\s*$', '$1%COMMANDERKIT_ROOT%'
  $Line -replace '(?i)\\pp_conf\.ini\b', '\wincmd.ini' -replace '(?i)\\pp_ftp\.ini\b', '\wcx_ftp.ini'
}

function Get-PluginFile([string] $Line) {
  if ($Line -match '(?i)([^\\,=]+\.(wcx|wlx|wfx|wdx))\s*$') { $Matches[1] }
}

# Source file: a CommanderKit pack's name, or TC PowerPack 1.6's
function Find-Source([string] $Name, [string] $LegacyName) {
  foreach ($n in $Name, $LegacyName) { $p = Join-Path $From "conf\$n"; if (Test-Path $p) { return $p } }
  throw "Neither conf\$Name nor conf\$LegacyName found in $From"
}

# --- wincmd.ini
$conf = Read-Ini (Find-Source 'wincmd.ini' 'pp_conf.ini')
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

# User menu: the info entry shows this pack's own CommanderKit.txt (made by build-pack.ps1)
# instead of TC PowerPack's powerpack_en.txt, and the home page is this project
if ($conf.Contains('user')) {
  $conf['user'] = [Collections.Generic.List[string]]@($conf['user'] | ForEach-Object {
    $_ -replace '(?i)%(COMMANDER_PATH|TCPP_ROOT|COMMANDERKIT_ROOT)%\\+(powerpack_(en|pl)|TCPowerPack)\.txt\b', '%COMMANDERKIT_ROOT%\CommanderKit.txt' `
       -replace '(?i)^(cmd\d+=)https?://(totalcmd\.pl/powerpack|github\.com/onedsol/TCPowerPack)/?\s*$', "`${1}$projectUrl" `
       -replace '(?i)^(menu\d+=)TC PowerPack HomePage\s*$', '$1CommanderKit home page' `
       -replace '(?i)^(menu\d+=)TC PowerPack Info\s*$', '$1CommanderKit info' })

  # Skins: TC PowerPack's skins.exe ("cmdN=...\skins\skins.exe smooth 0") becomes the launcher's
  # /skin switch, and a "Default" entry returns to Total Commander's own icons
  $user = [Collections.Generic.List[string]]::new(); $hasSkins = $false
  foreach ($line in $conf['user']) {
    if ($line -match '(?i)^cmd(\d+)=\S*\\skins\\skins\.exe\s+(\S+)') {
      $user.Add("cmd$($Matches[1])=%COMMANDERKIT_ROOT%\CommanderKit.exe"); $user.Add("param$($Matches[1])=/skin $($Matches[2])"); $hasSkins = $true
    } elseif ($line -match '(?i)^cmd(\d+)=%COMMANDERKIT_ROOT%\\CommanderKit\.exe\s*$') {
      $user.Add($line); $hasSkins = $true
    } else { $user.Add($line) }
  }
  if ($hasSkins -and -not ($user -match '(?i)^param\d+=/skin default\s*$')) {
    $next = 1 + (($user | Where-Object { $_ -match '^menu(\d+)=' } | ForEach-Object { [int]($_ -replace '^menu(\d+)=.*', '$1') }) | Measure-Object -Maximum).Maximum
    $user.Add("menu$next=Default (Total Commander icons)"); $user.Add("cmd$next=%COMMANDERKIT_ROOT%\CommanderKit.exe"); $user.Add("param$next=/skin default")
  }

  # Drop the entries of removed skins, then renumber: TC stops reading the menu at a gap
  $items = [ordered]@{}
  foreach ($line in $user) {
    if ($line -match '^([a-z]+)(\d+)=(.*)$') {
      if (-not $items.Contains($Matches[2])) { $items[$Matches[2]] = [Collections.Generic.List[string]]::new() }
      $items[$Matches[2]].Add($line)
    }
  }
  $renumbered = [Collections.Generic.List[string]]::new(); $n = 0
  foreach ($idx in ($items.Keys | Sort-Object { [int]$_ })) {
    if ($items[$idx] | Where-Object { $_ -match "(?i)^param\d+=/skin ($($removedSkins -join '|'))\s*$" }) { continue }
    $n++
    foreach ($line in $items[$idx]) { $renumbered.Add(($line -replace '^([a-z]+)\d+=', "`${1}$n=")) }
  }
  $conf['user'] = $renumbered
}

# The base configuration uses Total Commander's own icons and DEFAULT.BAR (what a release has)
# when it pointed at a removed skin
$skinRef = "(?i)\\skins\\($($removedSkins -join '|'))\\"
if ($conf.Contains('Configuration')) {
  $conf['Configuration'] = [Collections.Generic.List[string]]@($conf['Configuration'] | Where-Object { -not ($_ -match '^(IconLib|DriveLib)=' -and $_ -match $skinRef) })
}
if ($conf.Contains('Buttonbar')) {
  $conf['Buttonbar'] = [Collections.Generic.List[string]]@($conf['Buttonbar'] | ForEach-Object {
    if ($_ -match '^Buttonbar=' -and $_ -match $skinRef) { 'Buttonbar=%COMMANDERKIT_ROOT%\DEFAULT.BAR' } else { $_ } })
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
Write-Ini $conf (Join-Path $To 'conf\wincmd.ini')

# --- wcx_ftp.ini: general settings and the public sample connection only
$ftp = Read-Ini (Find-Source 'wcx_ftp.ini' 'pp_ftp.ini')
$cleanFtp = [ordered]@{ '' = [Collections.Generic.List[string]]::new() }
if ($ftp.Contains('General')) {
  $cleanFtp['General'] = [Collections.Generic.List[string]]@($ftp['General'] |
    Where-Object { $_ -notmatch '^e-mail=' } | ForEach-Object { $_ -replace '^LogFile=\.\\', 'LogFile=%COMMANDERKIT_ROOT%\' })
}
if ($ftp.Contains('default')) { $cleanFtp['default'] = $ftp['default'] }
$cleanFtp['connections'] = [Collections.Generic.List[string]]@('1=ftp.icm.edu.pl')
$cleanFtp['ftp.icm.edu.pl'] = [Collections.Generic.List[string]]@(
  'host=ftp.icm.edu.pl', 'username=anonymous', 'anonymous=1', 'pasvmode=1')
Write-Ini $cleanFtp (Join-Path $To 'conf\wcx_ftp.ini')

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
