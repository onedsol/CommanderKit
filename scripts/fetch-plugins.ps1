<#
.SYNOPSIS
  Downloads the plugins listed in pack\plugins\plugins.json and unpacks them into pack\.

.DESCRIPTION
  Each archive is downloaded once into the cache folder and checked against its SHA-256 in the
  manifest; a mismatch stops that plugin. The archive type is recognised from its contents:
  zip files are unpacked with .NET, RAR and 7z files (and the RAR files nested in
  wcx_rpm_cpio.zip) need 7-Zip; without it they are reported and the old plugin stays.

  Entries with an empty sha256 are not pinned yet and are skipped. -Pin downloads them, scans
  each with Windows Defender, and records its SHA-256 and size in plugins.json (a package
  Defender flags is not pinned). Review the result, then commit plugins.json.

  Before replacing a plugin, the package must contain the entry's "expect" file (when given);
  otherwise the old plugin is left untouched. An existing .ini file is never overwritten: if
  the archive's copy differs it is saved next to it as .ini.new.

.EXAMPLE
  .\scripts\fetch-plugins.ps1
.EXAMPLE
  .\scripts\fetch-plugins.ps1 -Pin
#>
param(
  [string] $Cache = (Join-Path $PSScriptRoot '..\downloads'),
  # In the repository the pack lives in pack\; in an unpacked release it is the folder itself
  [string] $To = $(if (Test-Path (Join-Path $PSScriptRoot '..\pack\plugins\plugins.json')) {
      Join-Path $PSScriptRoot '..\pack' } else { Join-Path $PSScriptRoot '..' }),
  [switch] $Pin
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.IO.Compression.FileSystem
$Cache = [IO.Path]::GetFullPath($Cache); $To = [IO.Path]::GetFullPath($To)
New-Item -ItemType Directory -Force $Cache | Out-Null
$manifestPath = Join-Path $To 'plugins\plugins.json'
$manifest = Get-Content $manifestPath -Raw | ConvertFrom-Json
$sevenZip = @("$env:ProgramFiles\7-Zip\7z.exe", "${env:ProgramFiles(x86)}\7-Zip\7z.exe") |
  Where-Object { $_ -and (Test-Path $_) } | Select-Object -First 1
$defender = Join-Path $env:ProgramFiles 'Windows Defender\MpCmdRun.exe'

# Cache file name: the URL's file name, or for links like .../download/<id>/main the id and
# the last part, so packages do not overwrite each other
function Get-CacheName($Entry) {
  $parts = ([Uri]$Entry.url).AbsolutePath.Trim('/').Split('/')
  $last = $parts[-1]
  if ($last -match '\.\w{2,4}$') { return $last }
  ($parts[-2] + '-' + $last) -replace '[^\w.-]', '_'
}

function Get-ArchiveType([string] $Path) {
  $b = [byte[]]::new(6); $fs = [IO.File]::OpenRead($Path); $null = $fs.Read($b, 0, 6); $fs.Close()
  if ($b[0] -eq 0x50 -and $b[1] -eq 0x4B) { return 'zip' }
  if ($b[0] -eq 0x52 -and $b[1] -eq 0x61 -and $b[2] -eq 0x72 -and $b[3] -eq 0x21) { return 'rar' }
  if ($b[0] -eq 0x37 -and $b[1] -eq 0x7A -and $b[2] -eq 0xBC -and $b[3] -eq 0xAF) { return '7z' }
  'unknown'
}

function Expand-Any([string] $Archive, [string] $Dest) {
  # Returns $false when the archive type cannot be unpacked here
  New-Item -ItemType Directory -Force $Dest | Out-Null
  $type = Get-ArchiveType $Archive
  if ($type -eq 'zip') {
    try { [IO.Compression.ZipFile]::ExtractToDirectory($Archive, $Dest); return $true }
    catch {
      # .NET only reads "deflate" zips; some packages use other methods, which 7-Zip reads
      if (-not $sevenZip) { throw }
      Remove-Item $Dest -Recurse -Force; New-Item -ItemType Directory -Force $Dest | Out-Null
    }
  }
  if ($type -eq 'unknown' -or -not $sevenZip) { return $false }
  & $sevenZip x "-o$Dest" -y $Archive | Out-Null
  if ($LASTEXITCODE -ne 0) { throw "7-Zip failed ($LASTEXITCODE): $Archive" }
  $true
}

$cleared = @{}
function Clear-OldPlugin([string] $Dest) {
  # Remove the old version's files (they may be stale 32-bit DLLs) but keep its settings.
  # Once per folder per run: the 32-bit and 64-bit packages of a plugin share one folder.
  if ($cleared[$Dest] -or -not (Test-Path $Dest)) { return }
  Get-ChildItem $Dest -Recurse -File | Where-Object { $_.Extension -notin '.ini', '.cfg' } | Remove-Item -Force
  Get-ChildItem $Dest -Recurse -Directory | Sort-Object { $_.FullName.Length } -Descending |
    Where-Object { -not (Get-ChildItem $_.FullName -Force) } | Remove-Item -Force
  $cleared[$Dest] = $true
}

function Install-Files([string] $From, [string] $Dest) {
  Clear-OldPlugin $Dest
  $n = 0
  foreach ($file in Get-ChildItem $From -Recurse -File) {
    $rel = $file.FullName.Substring($From.Length).TrimStart('\')
    $target = Join-Path $Dest $rel
    New-Item -ItemType Directory -Force (Split-Path $target) | Out-Null
    if ($file.Extension -eq '.ini' -and (Test-Path $target)) {
      if ((Get-FileHash $target).Hash -ne (Get-FileHash $file.FullName).Hash) { Copy-Item $file.FullName "$target.new" -Force }
      continue
    }
    Copy-Item $file.FullName $target -Force; $n++
  }
  $n
}

# Unpacked packages sometimes keep the plugin in one subfolder; use that folder as the root
function Get-PackageRoot([string] $Work, [string] $Expect) {
  if (-not $Expect) { return $Work }
  $hit = Get-ChildItem $Work -Recurse -File | Where-Object { $_.Name -eq $Expect } | Select-Object -First 1
  if (-not $hit) { return $null }
  $hit.DirectoryName
}

function Save-Manifest {
  $json = $manifest | ConvertTo-Json -Depth 6
  [IO.File]::WriteAllText($manifestPath, ($json -replace "`r?`n", "`r`n"), (New-Object Text.UTF8Encoding $false))
}

Remove-Item (Join-Path $Cache 'work') -Recurse -Force -EA 0
$pinned = 0
$results = foreach ($p in $manifest.plugins) {
 # One failing package (download, unpacking) is reported and the others still run
 try {
  $file = Join-Path $Cache (Get-CacheName $p)

  if (-not $p.sha256) {
    if (-not $Pin) { [pscustomobject]@{ Plugin = $p.name; Result = 'not pinned yet (run with -Pin)' }; continue }
    Invoke-WebRequest -Uri $p.url -OutFile $file -UseBasicParsing
    if (-not (Test-Path $defender)) { [pscustomobject]@{ Plugin = $p.name; Result = 'not pinned: Windows Defender not found to scan it' }; continue }
    & $defender -Scan -ScanType 3 -File $file -DisableRemediation | Out-Null
    if ($LASTEXITCODE -ne 0) {
      Remove-Item $file -Force
      [pscustomobject]@{ Plugin = $p.name; Result = "NOT pinned: Windows Defender reported it (exit $LASTEXITCODE)" }; continue
    }
    $p.sha256 = (Get-FileHash $file -Algorithm SHA256).Hash.ToLower()
    $p.size = (Get-Item $file).Length
    $pinned++
    Save-Manifest   # straight away, so an interrupted run keeps what it pinned
  }

  if (-not (Test-Path $file) -or (Get-FileHash $file -Algorithm SHA256).Hash -ne $p.sha256.ToUpper()) {
    Invoke-WebRequest -Uri $p.url -OutFile $file -UseBasicParsing
  }
  if ((Get-FileHash $file -Algorithm SHA256).Hash -ne $p.sha256.ToUpper()) {
    [pscustomobject]@{ Plugin = $p.name; Result = 'SHA-256 mismatch, not installed' }; continue
  }

  # Work inside the cache: %TEMP% can be a short 8.3 path, which breaks the relative paths below
  $work = Join-Path $Cache ('work\' + [IO.Path]::GetFileNameWithoutExtension($file))
  if (Test-Path $work) { Remove-Item $work -Recurse -Force }
  if (-not (Expand-Any $file $work)) {
    Remove-Item $work -Recurse -Force
    [pscustomobject]@{ Plugin = $p.name; Result = "$(Get-ArchiveType $file): install 7-Zip, or open it in Total Commander to install" }; continue
  }
  foreach ($pattern in @($p.exclude)) {
    if ($pattern) { Get-ChildItem $work -Recurse | Where-Object { $_.FullName.Substring($work.Length + 1).Replace('\', '/') -like $pattern } | Remove-Item -Recurse -Force -EA 0 }
  }

  $dest = Join-Path $To ($p.target -replace '/', '\')
  if ($p.nested) {
    # Archives inside the package: "inner.zip": "<subfolder of target>" ("." = the target itself).
    # Unpack them all and check for the expected file before anything is replaced.
    $parts = @(); $ok = $true
    foreach ($inner in $p.nested.PSObject.Properties) {
      $innerWork = Join-Path $work ('_' + [IO.Path]::GetFileNameWithoutExtension($inner.Name))
      if (Expand-Any (Join-Path $work $inner.Name) $innerWork) { $parts += , @($innerWork, (Join-Path $dest $inner.Value)) } else { $ok = $false }
    }
    if (-not $ok) {
      [pscustomobject]@{ Plugin = $p.name; Result = 'RAR inside: install 7-Zip, or open it in Total Commander to install' }
    } elseif ($p.expect -and -not ($parts | Where-Object { Get-ChildItem $_[0] -Recurse -Filter $p.expect })) {
      [pscustomobject]@{ Plugin = $p.name; Result = "package has no $($p.expect); old plugin kept" }
    } else {
      $n = 0; foreach ($part in $parts) { $n += Install-Files $part[0] ([IO.Path]::GetFullPath($part[1])) }
      [pscustomobject]@{ Plugin = $p.name; Result = "installed ($n files)" }
    }
  } else {
    $rootDir = Get-PackageRoot $work $p.expect
    if (-not $rootDir) {
      [pscustomobject]@{ Plugin = $p.name; Result = "package has no $($p.expect); old plugin kept" }
    } else {
      $n = Install-Files $rootDir $dest
      [pscustomobject]@{ Plugin = $p.name; Result = "installed ($n files)" }
    }
  }
  Remove-Item $work -Recurse -Force
 } catch {
  [pscustomobject]@{ Plugin = $p.name; Result = "FAILED: $($_.Exception.Message)" }
 }
}
Remove-Item (Join-Path $Cache 'work') -Recurse -Force -EA 0

if ($pinned) { "Pinned $pinned package(s) in plugins.json: review and commit it." }
$results | Format-Table -AutoSize
if (Get-ChildItem $To -Recurse -Filter *.ini.new) { 'Settings files kept; new defaults saved as *.ini.new:'; Get-ChildItem $To -Recurse -Filter *.ini.new | ForEach-Object { '  ' + $_.FullName.Substring($To.Length + 1) } }
