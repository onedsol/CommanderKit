<#
.SYNOPSIS
  Builds CommanderKit.exe with Free Pascal, without RAD Studio.

.DESCRIPTION
  Compiles src\CommanderKit.dpr for Win32 into build\Win32\Release\CommanderKit.exe, the same
  place the Delphi Release build goes, so build-pack.ps1 works with either.
  Free Pascal is found, in order: -Fpc, fpc.exe on the PATH, then the usual Lazarus and FPC
  install folders. The i386-win32 compiler is needed, with windres for CommanderKit.rc; both
  come with the 32-bit Lazarus and FPC installers.

.EXAMPLE
  .\scripts\build-launcher.ps1
.EXAMPLE
  .\scripts\build-launcher.ps1 -Fpc 'D:\FPC\3.2.2\bin\i386-win32\fpc.exe'
#>
param(
  [string] $Fpc,
  [string] $Out = (Join-Path $PSScriptRoot '..\build\Win32\Release')
)
$ErrorActionPreference = 'Stop'
$root = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
$Out = [IO.Path]::GetFullPath($Out)

if (-not $Fpc) {
  $onPath = Get-Command fpc.exe -EA 0
  $candidates = @($(if ($onPath) { $onPath.Source })) + @(
    'C:\lazarus\fpc\*\bin\i386-win32\fpc.exe',
    "$env:ProgramFiles\Lazarus\fpc\*\bin\i386-win32\fpc.exe",
    "${env:ProgramFiles(x86)}\Lazarus\fpc\*\bin\i386-win32\fpc.exe",
    'C:\FPC\*\bin\i386-win32\fpc.exe') |
    Where-Object { $_ } | ForEach-Object { Get-Item $_ -EA 0 } | Sort-Object FullName -Descending
  $Fpc = $candidates | Select-Object -First 1 -ExpandProperty FullName
}
if (-not $Fpc -or -not (Test-Path $Fpc)) {
  throw 'Free Pascal not found. Install Lazarus or FPC (32-bit, i386-win32), or pass -Fpc <path to fpc.exe>.'
}

$units = Join-Path $root 'build\fpc\units'
New-Item -ItemType Directory -Force $Out, $units | Out-Null
"Free Pascal $(& $Fpc -iV): $Fpc"

# -B build all, -O2 optimise, -XX -CX smart-link, -Xs strip symbols; the .dpr sets the
# Unicode string mode, GUI app type and resources itself
Push-Location (Join-Path $root 'src')
try {
  & $Fpc -B -O2 -XX -CX -Xs -Pi386 -Twin32 "-FE$Out" "-FU$units" CommanderKit.dpr |
    Where-Object { $_ -match 'Error|Fatal|Warning|lines compiled' }
  if ($LASTEXITCODE -ne 0) { throw "Free Pascal failed (exit $LASTEXITCODE)" }
} finally { Pop-Location }

$exe = Join-Path $Out 'CommanderKit.exe'
$version = (Get-Content (Join-Path $root 'VERSION') -TotalCount 1).Trim()
$exeVersion = (Get-Item $exe).VersionInfo.FileVersion
if ($exeVersion -ne "$version.0") {
  throw "Launcher version $exeVersion does not match VERSION ($version). Run scripts\set-version.ps1 $version."
}
'{0} ({1:N0} bytes, version {2})' -f $exe, (Get-Item $exe).Length, $exeVersion
