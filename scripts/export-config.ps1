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
  'UnInstTC.wfx', 'wmdmplug.wfx', 'plugin_sftp.wfx',
  'AceHelper.wfx', 'ex2fs.wfx',  # covered by PROC (task manager) and DiskInternals Reader
  # 32-bit only, and covered elsewhere: AmpView by mMedia, xBaseView by DBFViewer (DBF), NFO
  # files by Lister's DOS character set (key S), Device Manager by devmgmt.msc, Shared files by
  # fsmgmt.msc; calendar: little use
  'AmpView.wlx', 'nfoviewer.wlx', 'xBaseView.wlx', 'DevMan.wfx', 'netmon.wfx', 'calendar.wfx'
)
# Custom column fields of replaced content plugins (media.wdx and images.wdx -> MediaInfo, see
# plugins.json) -> the successor's fields, and header renames for a column set that used them
# (images.Misc said progressive/interlaced; Windows' bit depth, via ShellDetails, replaces it)
$columnFields = [ordered]@{
  '[=media.duration (time).h:m:s]' = '[=mediainfo.duration]'
  '[=media.bitrate]' = '[=mediainfo.overall bitrate.kbps]'
  '[=media.audio channels]' = '[=mediainfo.audio channels]'
  '[=media.audio compressor (popular)][=media.video compressor (popular)]' = '[=mediainfo.video format.name] [=mediainfo.audio format.name]'
  '[=images.Compression]' = '[=mediainfo.general format]'
  '[=images.Width]' = '[=mediainfo.width]'
  '[=images.Height]' = '[=mediainfo.height]'
  '[=images.Misc]' = '[=shelldetails.Bit depth]'   # MediaInfo's depth is empty for images
}
$columnHeaders = @{ 'images' = @{ 'Compress' = 'Format'; 'Other' = 'Depth' } }
# File types added to a plugin's detect string, beyond those of the plugins it replaces (the
# 2006 ones predate MP4, MKV and WebP)
$extraDetect = @{
  'mediainfo.wdx' = 'EXT="MP4" | EXT="M4V" | EXT="MKV" | EXT="WEBM" | EXT="FLV" | EXT="TS" | EXT="M2TS" | EXT="OPUS" | EXT="WEBP"'
}
# Plugins replaced by a 64-bit successor in another folder (old file name -> new path): Services2,
# and every plugins.json entry with "replaces" (its "file" in its "target" folder)
$replacedPlugins = @{
  'Services.wfx' = '%COMMANDERKIT_ROOT%\plugins\wfx\services2\Services2.wfx'
}
$manifestFile = Join-Path $To 'plugins\plugins.json'
if (Test-Path $manifestFile) {
  foreach ($p in (Get-Content $manifestFile -Raw | ConvertFrom-Json).plugins) {
    if (-not $p.replaces -or -not $p.file) { continue }
    foreach ($old in $p.replaces) { $replacedPlugins[$old] = "%COMMANDERKIT_ROOT%\$($p.target -replace '/', '\')\$($p.file)" }
  }
}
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

# The Skins submenu (skin, label) and the skin the base configuration uses
$menuSkins = @(
  , @('commanderkit', 'CommanderKit')
  , @('tcpck', 'tcpck (icons by samlab.ws)')
  , @('default', 'Default (Total Commander icons)')
)
$baseSkin = 'commanderkit'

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

  # Menu items, each a list of key lines without their number ("menu=", "cmd=", "param=")
  $items = [Collections.Generic.List[object]]::new(); $byIndex = [ordered]@{}
  foreach ($line in $conf['user']) {
    if ($line -match '^([a-z]+)(\d+)=(.*)$') {
      if (-not $byIndex.Contains($Matches[2])) { $byIndex[$Matches[2]] = [Collections.Generic.List[string]]::new() }
      $byIndex[$Matches[2]].Add("$($Matches[1])=$($Matches[3])")
    }
  }
  foreach ($idx in ($byIndex.Keys | Sort-Object { [int]$_ })) { $items.Add($byIndex[$idx]) }

  # Skins submenu: always CommanderKit, tcpck and Default, using the launcher's /skin switch
  # (TC PowerPack's skins.exe entries and removed skins go). build-pack.ps1 drops entries for
  # skins a pack does not contain.
  $isSkinItem = { param($it) [bool]($it | Where-Object { $_ -match '(?i)^cmd=\S*\\skins\\skins\.exe\b' -or $_ -match '(?i)^param=/skin\s' }) }
  $kept = [Collections.Generic.List[object]]::new()
  foreach ($it in $items) { if (-not (& $isSkinItem $it)) { $kept.Add($it) } }
  $header = -1; for ($i = 0; $i -lt $kept.Count; $i++) { if ($kept[$i] -match '(?i)^menu=-Skins\s*$') { $header = $i } }
  if ($header -lt 0) { $kept.Add([Collections.Generic.List[string]]@('menu=-')); $kept.Add([Collections.Generic.List[string]]@('menu=-Skins')); $header = $kept.Count - 1 }
  $skinItems = foreach ($s in $menuSkins) {
    , [Collections.Generic.List[string]]@("menu=$($s[1])", 'cmd=%COMMANDERKIT_ROOT%\CommanderKit.exe', "param=/skin $($s[0])")
  }
  $kept.InsertRange($header + 1, [object[]]$skinItems)

  # Renumber from 1: Total Commander stops reading the menu at a gap
  $renumbered = [Collections.Generic.List[string]]::new(); $n = 0
  foreach ($it in $kept) { $n++; foreach ($line in $it) { $renumbered.Add(($line -replace '^([a-z]+)=', "`${1}$n=")) } }
  $conf['user'] = $renumbered
}

# The base look is the CommanderKit skin: its button bar, Total Commander's own file and drive
# icons and the system colours (what a release has)
$conf['Configuration'] = [Collections.Generic.List[string]]@($conf['Configuration'] | Where-Object { $_ -notmatch '^(IconLib|DriveLib)=' })
if (-not $conf.Contains('Buttonbar')) { $conf['Buttonbar'] = [Collections.Generic.List[string]]::new() }
$conf['Buttonbar'] = [Collections.Generic.List[string]]@(@($conf['Buttonbar'] | Where-Object { $_ -notmatch '^Buttonbar=' }) +
  "Buttonbar=%COMMANDERKIT_ROOT%\skins\$baseSkin\$baseSkin.bar")
# ...with its vertical bar (between the panels)...
$conf['ButtonbarVertical'] = [Collections.Generic.List[string]]@(@($(if ($conf.Contains('ButtonbarVertical')) { $conf['ButtonbarVertical'] | Where-Object { $_ -notmatch '^Buttonbar=' } })) +
  "Buttonbar=%COMMANDERKIT_ROOT%\skins\$baseSkin\$baseSkin-vertical.bar")
# ...and shows the button bar, whatever the source pack had
if (-not $conf.Contains('Layout')) { $conf['Layout'] = [Collections.Generic.List[string]]::new() }
$conf['Layout'] = [Collections.Generic.List[string]]@(@($conf['Layout'] | Where-Object { $_ -notmatch '(?i)^ButtonBar=' }) + 'ButtonBar=1')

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
    # Replaced plugins point to their successor; when several old plugins have one successor
    # (SynWrite's three listers -> CudaLister) they become one entry at the first one's place,
    # with their detect strings combined (none if any of them had none: the plugin decides)
    $entries = [Collections.Generic.List[object]]::new(); $byPath = @{}
    foreach ($idx in ($groups.Keys | Sort-Object { [int]$_ })) {
      $main = $groups[$idx] | Where-Object { $_ -match '^\d+=' } | Select-Object -First 1
      if (-not $main) { continue }
      $file = Get-PluginFile $main
      if ($file -in $removedPlugins) { $report.Add("removed $name $file"); continue }
      $path = $main -replace '^\d+=', ''
      $detect = $groups[$idx] | Where-Object { $_ -match '^\d+_detect=' } | Select-Object -First 1 | ForEach-Object { $_ -replace '^\d+_detect=', '' }
      $other = @($groups[$idx] | Where-Object { $_ -notmatch '^\d+=' -and $_ -notmatch '^\d+_detect=' } | ForEach-Object { $_ -replace '^\d+', '' })
      if ($file -and $replacedPlugins.ContainsKey($file)) { $path = $replacedPlugins[$file]; $report.Add("replaced $name $file") }
      if ($byPath.ContainsKey($path)) {
        $e = $byPath[$path]; $e.Merged = $true
        if ($detect) { $e.Detects.Add($detect) } else { $e.NoDetect = $true }
        continue
      }
      $e = [pscustomobject]@{ Path = $path; Detects = [Collections.Generic.List[string]]::new(); NoDetect = -not $detect; Merged = $false; Other = $other }
      if ($detect) { $e.Detects.Add($detect) }
      $entries.Add($e); $byPath[$path] = $e
    }
    foreach ($e in $entries) {
      $extra = $extraDetect[(Split-Path $e.Path -Leaf)]
      if ($extra -and $e.Detects.Count -and -not $e.NoDetect) { $e.Detects.Add($extra); $e.Merged = $true }
    }
    $kept = [Collections.Generic.List[string]]::new(); $n = 0
    foreach ($e in $entries) {
      $kept.Add("$n=$($e.Path)")
      if (-not $e.Merged) {
        # unchanged detect string, exactly as it was
        if ($e.Detects.Count) { $kept.Add("${n}_detect=$($e.Detects[0])") }
      } elseif (-not $e.NoDetect) {
        # TC stores detect strings wrapped in one extra pair of quotes: unwrap, join, rewrap
        $parts = foreach ($d in $e.Detects) { $d = $d.Trim(); if ($d.Length -ge 2 -and $d.StartsWith('"') -and $d.EndsWith('"')) { $d.Substring(1, $d.Length - 2) } else { $d } }
        $kept.Add("${n}_detect=`"" + (($parts | ForEach-Object { "($_)" }) -join ' | ') + '"')
      }
      foreach ($o in $e.Other) { $kept.Add("$n$o") }
      $n++
    }
    $conf[$name] = $kept
  } else {
    # Replaced plugins point to their successor (packers keep their "flags," prefix); a file
    # system plugin listed under two names keeps only its first entry
    $keep = [Collections.Generic.List[string]]::new(); $seenPath = @{}
    foreach ($line in $conf[$name]) {
      $file = Get-PluginFile $line
      if ($file -and $file -in $removedPlugins) { $report.Add("removed $name $file"); continue }
      if ($file -and $replacedPlugins.ContainsKey($file)) {
        $line = $line -replace '=((?:\d+,)?).*$', "=`${1}$($replacedPlugins[$file])"; $report.Add("replaced $name $file")
        if ($name -eq 'FileSystemPlugins') {
          $path = $line -replace '^[^=]*=', ''
          if ($seenPath.ContainsKey($path)) { $report.Add("merged $name $file"); continue }
          $seenPath[$path] = $true
        }
      }
      $keep.Add($line)
    }
    $conf[$name] = $keep
  }
}
# Custom columns: fields of replaced plugins become their successor's fields (a field of a removed
# or replaced plugin left unmapped would show nothing, so it stops the export)
if ($conf.Contains('CustomFields')) {
  $cf = $conf['CustomFields']; $renameSets = @{}
  for ($i = 0; $i -lt $cf.Count; $i++) {
    if ($cf[$i] -notmatch '^Contents(\d+)=') { continue }
    $set = $Matches[1]; $line = $cf[$i]
    foreach ($plugin in $columnHeaders.Keys) { if ($line -match "\[=$plugin\.") { $renameSets[$set] = $columnHeaders[$plugin] } }
    foreach ($k in $columnFields.Keys) { $line = $line.Replace($k, $columnFields[$k]) }
    $left = @([regex]::Matches($line, '\[=(\w+)\.') | Where-Object { "$($_.Groups[1].Value).wdx" -in $removedPlugins -or $replacedPlugins.ContainsKey("$($_.Groups[1].Value).wdx") })
    if ($left) { throw "Custom column set $set still uses a removed plugin: $line" }
    if ($line -ne $cf[$i]) { $cf[$i] = $line; $report.Add("converted CustomFields Contents$set") }
  }
  for ($i = 0; $i -lt $cf.Count; $i++) {
    if ($cf[$i] -match '^Headers(\d+)=(.*)$' -and $renameSets.Contains($Matches[1])) {
      $map = $renameSets[$Matches[1]]
      $cf[$i] = "Headers$($Matches[1])=" + (($Matches[2] -split '\\n' | ForEach-Object { if ($map.Contains($_)) { $map[$_] } else { $_ } }) -join '\n')
    }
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
