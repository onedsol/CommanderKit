<#
.SYNOPSIS
  Downloads the plugins listed in pack\plugins\plugins.json and unpacks them into pack\.

.DESCRIPTION
  Each archive is downloaded once into the cache folder and checked against its SHA-256 in the
  manifest; a mismatch stops that plugin. Zip files are unpacked with .NET. RAR files (and the
  RAR files nested in wcx_rpm_cpio.zip) need 7-Zip; without it they are kept in the cache and
  reported, and the old plugin from import-legacy.ps1 stays in place.
  An existing .ini file is never overwritten: if the archive's copy differs it is saved next to
  it as .ini.new.

.EXAMPLE
  .\scripts\fetch-plugins.ps1
#>
param(
  [string] $Cache = (Join-Path $PSScriptRoot '..\downloads'),
  # In the repository the pack lives in pack\; in an unpacked release it is the folder itself
  [string] $To = $(if (Test-Path (Join-Path $PSScriptRoot '..\pack\plugins\plugins.json')) {
      Join-Path $PSScriptRoot '..\pack' } else { Join-Path $PSScriptRoot '..' })
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.IO.Compression.FileSystem
$Cache = [IO.Path]::GetFullPath($Cache); $To = [IO.Path]::GetFullPath($To)
New-Item -ItemType Directory -Force $Cache | Out-Null
$manifest = Get-Content (Join-Path $To 'plugins\plugins.json') -Raw | ConvertFrom-Json
$sevenZip = @("$env:ProgramFiles\7-Zip\7z.exe", "${env:ProgramFiles(x86)}\7-Zip\7z.exe") |
  Where-Object { $_ -and (Test-Path $_) } | Select-Object -First 1

function Expand-Any([string] $Archive, [string] $Dest) {
  # Returns $false when the archive type cannot be unpacked here
  New-Item -ItemType Directory -Force $Dest | Out-Null
  if ($Archive -match '\.zip$') { [IO.Compression.ZipFile]::ExtractToDirectory($Archive, $Dest); return $true }
  if (-not $sevenZip) { return $false }
  & $sevenZip x "-o$Dest" -y $Archive | Out-Null
  if ($LASTEXITCODE -ne 0) { throw "7-Zip failed ($LASTEXITCODE): $Archive" }
  $true
}

$cleared = @{}
function Clear-OldPlugin([string] $Dest) {
  # Remove the old version's files (they may be stale 32-bit DLLs) but keep its settings.
  # Once per folder per run: the 32-bit and 64-bit Imagine packages share one folder.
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

$results = foreach ($p in $manifest.plugins) {
  $file = Join-Path $Cache ([IO.Path]::GetFileName($p.url))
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
    [pscustomobject]@{ Plugin = $p.name; Result = 'RAR: install 7-Zip, or open it in Total Commander to install' }; continue
  }
  foreach ($pattern in @($p.exclude)) {
    if ($pattern) { Get-ChildItem $work -Recurse | Where-Object { $_.FullName.Substring($work.Length + 1).Replace('\', '/') -like $pattern } | Remove-Item -Recurse -Force -EA 0 }
  }

  $dest = Join-Path $To ($p.target -replace '/', '\')
  if ($p.nested) {
    $done = @()
    foreach ($inner in $p.nested.PSObject.Properties) {
      $innerWork = Join-Path $work ([IO.Path]::GetFileNameWithoutExtension($inner.Name))
      if (Expand-Any (Join-Path $work $inner.Name) $innerWork) { $null = Install-Files $innerWork (Join-Path $dest $inner.Value); $done += $inner.Value }
    }
    $result = if ($done.Count -eq @($p.nested.PSObject.Properties).Count) { 'installed' } else { 'RAR inside: install 7-Zip, or open it in Total Commander to install' }
    [pscustomobject]@{ Plugin = $p.name; Result = $result }
  } else {
    $n = Install-Files $work $dest
    [pscustomobject]@{ Plugin = $p.name; Result = "installed ($n files)" }
  }
  Remove-Item $work -Recurse -Force
}
Remove-Item (Join-Path $Cache 'work') -Recurse -Force -EA 0
$results | Format-Table -AutoSize
if (Get-ChildItem $To -Recurse -Filter *.ini.new) { 'Settings files kept; new defaults saved as *.ini.new:'; Get-ChildItem $To -Recurse -Filter *.ini.new | ForEach-Object { '  ' + $_.FullName.Substring($To.Length + 1) } }
