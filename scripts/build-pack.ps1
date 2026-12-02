<#
.SYNOPSIS
  Builds the portable CommanderKit pack: a complete pack for yourself, or a public release zip.

.DESCRIPTION
  Default (complete pack in dist\CommanderKit):
    1. pack\ (configuration, button bars, skins, tools and plugins) at the root
    2. the launcher from build\Win32\Release at the root
    3. Total Commander from totalcmd\, unchanged, in its own totalcmd\ subfolder
    4. your licence key at the root, only when -LicenseKey is given; the launcher copies it
       into totalcmd\ when it is missing there
  Nothing of the pack lives in totalcmd\, so updating Total Commander means emptying
  totalcmd\ and copying the new version in.
  -Release (public zip in dist\): the launcher, the clean configuration, button bars, the
    plugin manifest, fetch-plugins.ps1, README.txt and an empty totalcmd\ folder. No Total
    Commander, no plugin files, no licence key.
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
  [string] $Launcher = (Join-Path $PSScriptRoot '..\build\Win32\Release\CommanderKit.exe'),
  [string] $LicenseKey,
  [switch] $Release,
  [switch] $Zip
)
$ErrorActionPreference = 'Stop'
$Out = [IO.Path]::GetFullPath($Out); $Pack = [IO.Path]::GetFullPath($Pack)
if ($Release -and $LicenseKey) { throw '-LicenseKey cannot be used with -Release: a public release must not contain your key.' }
$needs = @("$Pack\conf\wincmd.ini", $Launcher) + $(if (-not $Release) { "$TotalCmd\TOTALCMD64.EXE" })
foreach ($need in $needs) { if (-not (Test-Path $need)) { throw "Missing: $need" } }
$root = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
$version = (Get-Content (Join-Path $root 'VERSION') -TotalCount 1).Trim()
$launcherVersion = (Get-Item $Launcher).VersionInfo.FileVersion
if ($launcherVersion -ne "$version.0") {
  throw "Launcher version $launcherVersion does not match VERSION ($version). Rebuild the launcher."
}

# Drops Skins-menu entries ("param=/skin <name>") whose skin folder this pack does not contain,
# such as tcpck in a release, and renumbers the menu (Total Commander stops at a gap)
function Remove-MissingSkins([string] $Dir) {
  $enc = [Text.Encoding]::GetEncoding(1252); $ini = "$Dir\conf\wincmd.ini"
  $lines = [IO.File]::ReadAllLines($ini, $enc)
  $start = [Array]::FindIndex($lines, [Predicate[string]] { param($l) $l -match '^\[user\]\s*$' })
  if ($start -lt 0) { return }
  $end = $start + 1; while ($end -lt $lines.Count -and $lines[$end] -notmatch '^\[') { $end++ }
  $items = [ordered]@{}
  foreach ($l in $lines[($start + 1)..($end - 1)]) {
    if ($l -match '^([a-z]+)(\d+)=(.*)$') {
      if (-not $items.Contains($Matches[2])) { $items[$Matches[2]] = [Collections.Generic.List[string]]::new() }
      $items[$Matches[2]].Add("$($Matches[1])=$($Matches[3])")
    }
  }
  $user = [Collections.Generic.List[string]]::new(); $n = 0; $dropped = @()
  foreach ($idx in ($items.Keys | Sort-Object { [int]$_ })) {
    $skin = $items[$idx] | Where-Object { $_ -match '(?i)^param=/skin\s+(\S+)' } | ForEach-Object { $Matches[1] }
    if ($skin -and $skin -ne 'default' -and -not (Test-Path "$Dir\skins\$skin")) { $dropped += $skin; continue }
    $n++; foreach ($l in $items[$idx]) { $user.Add(($l -replace '^([a-z]+)=', "`${1}$n=")) }
  }
  if (-not $dropped) { return }
  $out = @($lines[0..$start]) + $user + '' + @(if ($end -lt $lines.Count) { $lines[$end..($lines.Count - 1)] })
  [IO.File]::WriteAllText($ini, (($out -join "`r`n") + "`r`n"), $enc)
  "Skins menu: left out $($dropped -join ', ') (not in this pack)"
}

# CommanderKit.txt: versions of the pack, launcher, Total Commander and every configured plugin
function Get-FileVersionText([string] $File) {
  $vi = (Get-Item -LiteralPath $File).VersionInfo
  $v = if ($vi.FileVersion) { $vi.FileVersion } else { $vi.ProductVersion }
  if (-not $v) { return '' }
  ($v -replace '\s*,\s*', '.' -replace '^(?i)version\s+', '').Trim()
}

function Write-PackInfo([string] $Dir, [bool] $IsRelease) {
  $enc = [Text.Encoding]::GetEncoding(1252)
  $manifest = (Get-Content "$Pack\plugins\plugins.json" -Raw | ConvertFrom-Json).plugins
  $manifestVersion = @{}
  foreach ($p in $manifest) {
    $manifestVersion[$p.target.Replace('/', '\')] = $p.version
    if ($p.nested) { foreach ($n in $p.nested.PSObject.Properties) { $manifestVersion["$($p.target.Replace('/', '\'))\$($n.Value)"] = $p.version } }
  }

  # Plugin entries: one row per plugin file, with the extensions or name it is registered for
  $types = @{ PackerPlugins = 'WCX'; FileSystemPlugins = 'WFX'; ListerPlugins = 'WLX'; ContentPlugins = 'WDX' }
  $rows = [ordered]@{}; $section = ''
  foreach ($line in [IO.File]::ReadAllLines("$Dir\conf\wincmd.ini", $enc)) {
    if ($line -match '^\[(.+)\]') { $section = $Matches[1]; continue }
    if (-not $types.ContainsKey($section)) { continue }
    if ($line -notmatch '^([^=]+)=(?:\d+,)?(.*\.w(cx|lx|fx|dx))\s*$') { continue }
    $key = $Matches[1]; $rel = ($Matches[2] -replace '(?i)%COMMANDERKIT_ROOT%\\+', '' -replace '\\+', '\')
    if (-not $rows.Contains($rel)) { $rows[$rel] = [pscustomobject]@{ Type = $types[$section]; Path = $rel; Keys = @() } }
    if ($section -in 'PackerPlugins', 'FileSystemPlugins') { $rows[$rel].Keys += $key }
  }
  $table = foreach ($r in $rows.Values) {
    $f32 = Join-Path $Dir $r.Path; $f64 = "${f32}64"
    $has32 = Test-Path -LiteralPath $f32; $has64 = Test-Path -LiteralPath $f64
    $folder = Split-Path $r.Path
    $v = if ($has64) { Get-FileVersionText $f64 } elseif ($has32) { Get-FileVersionText $f32 } else { '' }
    # The manifest's version only for plugins not in this build: an installed file may be
    # an older one the manifest has not replaced (a RAR package without 7-Zip)
    if (-not $has32 -and -not $has64 -and $manifestVersion.ContainsKey($folder)) { $v = $manifestVersion[$folder] }
    $state = if ($has32 -or $has64) { (@($(if ($has32) { '32' }), $(if ($has64) { '64' })) | Where-Object { $_ }) -join '+' }
             elseif ($manifestVersion.ContainsKey($folder)) { 'fetch' } else { '-' }
    $for = ($r.Keys | Sort-Object -Unique) -join ' '
    [pscustomobject]@{ Type = $r.Type; Plugin = [IO.Path]::GetFileNameWithoutExtension($r.Path); Version = $(if ($v) { $v } else { '?' }); Bits = $state; For = $for }
  }

  $tc = foreach ($exe in 'TOTALCMD64.EXE', 'TOTALCMD.EXE') {
    $f = Join-Path $Dir "totalcmd\$exe"
    if (Test-Path $f) { '{0} {1}' -f $exe, (Get-FileVersionText $f) }
  }
  $log = Get-Content (Join-Path $root 'CHANGELOG.md') -Raw
  $m = [regex]::Match($log, "(?ms)^## \[$([regex]::Escape($version))\][^\n]*\n(.*?)(?=^## \[|\z)")

  $out = [Collections.Generic.List[string]]::new()
  $out.Add("CommanderKit $version")
  $out.Add('=' * (13 + $version.Length))
  $out.Add('')
  $out.Add("Built:            $(Get-Date -Format 'yyyy-MM-dd')")
  $out.Add("Launcher:         CommanderKit.exe $launcherVersion")
  $out.Add('Total Commander:  ' + $(if ($tc) { $tc -join ', ' } else { 'not included - install it into the totalcmd folder (https://www.ghisler.com)' }))
  $out.Add('Plugins:          ' + $(if ($IsRelease) {
      "$(@($table).Count) configured, $(@($table | Where-Object { $_.Bits -eq 'fetch' }).Count) downloaded by scripts\fetch-plugins.ps1"
    } else {
      "$(@($table).Count) configured, $(@($table | Where-Object { $_.Bits -match '64' }).Count) with a 64-bit version"
    }))
  $out.Add('')
  $out.Add('Project, source and licence (MIT): https://github.com/onedsol/CommanderKit')
  $out.Add('Inspired by and based on TC PowerPack 1.6 (2006) by Adam Bukowinski [BuKoX], http://totalcmd.pl')
  $out.Add('Total Commander is shareware by Christian Ghisler. Plugins belong to their authors.')
  $out.Add('')
  $out.Add('Plugins')
  $out.Add('-------')
  $out.Add('Bits: 32+64 = both versions present, 32 = only 32-bit (start with CommanderKit.exe /32),')
  $out.Add('      fetch = downloaded by scripts\fetch-plugins.ps1, - = not included in this build.')
  $out.Add('')
  $out.AddRange([string[]](($table | Sort-Object Type, Plugin | Format-Table Type, Plugin, Version, Bits, For -AutoSize | Out-String -Width 200).Trim() -split "`r?`n" | ForEach-Object { $_.TrimEnd() }))
  if ($m.Success) {
    # Changelog section as plain text: headings without "###", no Markdown backticks
    $out.Add(''); $out.Add("Changes in $version"); $out.Add('-' * (11 + $version.Length))
    $out.AddRange([string[]]($m.Groups[1].Value.Trim() -split "`r?`n" | ForEach-Object { ($_ -replace '^###\s+(.+)$', '$1:') -replace '`', '' }))
  }
  [IO.File]::WriteAllText((Join-Path $Dir 'CommanderKit.txt'), (($out -join "`r`n") + "`r`n"), $enc)
}

$dest = Join-Path $Out $(if ($Release) { "CommanderKit-$version" } else { 'CommanderKit' })

# Clean: remove earlier output of the same kind (all release folders and zips for -Release,
# the complete pack and its zip otherwise) and output from before the rename to CommanderKit.
# The other kind is kept, so the complete pack and a release can be built one after the other.
New-Item -ItemType Directory -Force $Out | Out-Null
$stale = @(Get-ChildItem $Out -Force | Where-Object {
    $_.Name -like 'TC PowerPack*' -or $_.Name -like 'TCPowerPack-*' -or
    $(if ($Release) { $_.Name -like 'CommanderKit-*' } else { $_.Name -in 'CommanderKit', 'CommanderKit.zip' })
  })
# Refuse to delete a pack that is in use: removing it half-way would leave it broken
$running = Get-CimInstance Win32_Process | Where-Object { $p = $_.ExecutablePath
  $p -and ($stale | Where-Object { $_.PSIsContainer -and $p.StartsWith("$($_.FullName)\", 'OrdinalIgnoreCase') }) }
if ($running) {
  throw "Close these programs running from $Out first: $(($running | ForEach-Object Name | Sort-Object -Unique) -join ', ')"
}
foreach ($item in $stale) { Remove-Item $item.FullName -Recurse -Force }
if ($stale) { "Cleaned: $(($stale | ForEach-Object Name) -join ', ')" }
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
  Copy-Tree $Pack $dest @('*.BAR', 'CommanderKit.ini.sample')
  Copy-Tree "$Pack\plugins" "$dest\plugins" @('plugins.json')
  # CommanderKit's own skin (MIT-licensed icons); third-party skins stay out of releases
  Copy-Tree "$Pack\skins\commanderkit" "$dest\skins\commanderkit" @('/E')
  Copy-Tree $PSScriptRoot "$dest\scripts" @('fetch-plugins.ps1')
  New-Item -ItemType Directory -Force "$dest\totalcmd" | Out-Null
  "Install or copy Total Commander here (TOTALCMD64.EXE, TOTALCMD.EXE and their files).`r`n" |
    Set-Content "$dest\totalcmd\PUT TOTAL COMMANDER HERE.txt" -Encoding ASCII
  @"
CommanderKit $version - portable Total Commander pack, 32/64-bit

1. Install or copy Total Commander into the totalcmd folder.
   Get it from https://www.ghisler.com
2. Download the plugins (PowerShell):
     powershell -ExecutionPolicy Bypass -File scripts\fetch-plugins.ps1
3. Optional: put your wincmd.key licence file in this folder (not in totalcmd).
4. Start CommanderKit.exe. /32 or /64 picks the version; see CommanderKit.ini.sample.

To update Total Commander: delete everything in totalcmd and copy the new version in.
Settings, plugins and tools are outside totalcmd and stay as they are.

Launcher source and licence (MIT): https://github.com/onedsol/CommanderKit
Total Commander is shareware by Christian Ghisler. Plugins belong to their authors.
"@ -replace "`r?`n", "`r`n" | Set-Content "$dest\README.txt" -Encoding ASCII
} else {
  Copy-Tree $Pack $dest @('/E', '/XF', 'wincmd.key', 'plugins.json')
  Copy-Tree $TotalCmd "$dest\totalcmd" @('/E', '/XF', 'wincmd.key')
  if ($LicenseKey) { Copy-Item $LicenseKey (Join-Path $dest 'wincmd.key') }
}
Copy-Item $Launcher $dest
Remove-MissingSkins $dest
Write-PackInfo $dest $Release.IsPresent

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
