<#
.SYNOPSIS
  Builds the CommanderKit skin (pack\skins\commanderkit) from Fluent UI System Icons.

.DESCRIPTION
  The skin is the button bars of pack\DEFAULT.BAR (top) and pack\VERTICAL.BAR (between the
  panels) with each button's icon replaced by an icon from Microsoft's Fluent UI System Icons
  (MIT License), drawn in CommanderKit teal. File and drive icons stay Total Commander's own,
  and the colours follow the system.

    skin\buttons.csv   which icon each command gets (command,icon,folder)
    skin\fluent\       the icons' SVG files (16, 20 and 24 px drawings) and Microsoft's licence

  With -Fetch, missing SVG files are downloaded from the icon repository at a fixed commit.
  Each icon is written as an .ico with 16, 20, 24 and 32 px images, each drawn from the
  closest SVG drawing, plus commanderkit.bar and commanderkit.tpl.

.EXAMPLE
  .\scripts\make-skin.ps1 -Fetch
#>
param(
  [switch] $Fetch,
  [string] $Color = '#0D9488'
)
$ErrorActionPreference = 'Stop'

# WPF drawing needs a single-threaded apartment (PowerShell 7 runs MTA by default)
if ([Threading.Thread]::CurrentThread.ApartmentState -ne 'STA') {
  $argList = @('-NoProfile', '-STA', '-File', $PSCommandPath, '-Color', $Color) + $(if ($Fetch) { @('-Fetch') })
  & powershell.exe @argList
  exit $LASTEXITCODE
}
Add-Type -AssemblyName PresentationCore, WindowsBase

$root = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
$src = Join-Path $root 'skin'
$fluent = Join-Path $src 'fluent'
$out = Join-Path $root 'pack\skins\commanderkit'
$commit = 'a3de63245b4fa49c30e20d9838593a105affe774'   # microsoft/fluentui-system-icons
$repoRaw = "https://raw.githubusercontent.com/microsoft/fluentui-system-icons/$commit"
$drawSizes = 16, 20, 24
$icoSizes = 16, 20, 24, 32

$buttons = Import-Csv (Join-Path $src 'buttons.csv')
New-Item -ItemType Directory -Force $fluent, (Join-Path $out 'icons') | Out-Null

if ($Fetch) {
  $license = Join-Path $fluent 'LICENSE'
  if (-not (Test-Path $license)) { Invoke-WebRequest "$repoRaw/LICENSE" -OutFile $license -UseBasicParsing }
  foreach ($b in $buttons) {
    foreach ($size in $drawSizes) {
      $file = Join-Path $fluent "$($b.icon)_$size.svg"
      if (Test-Path $file) { continue }
      $url = "$repoRaw/assets/$([Uri]::EscapeDataString($b.folder))/SVG/ic_fluent_$($b.icon)_$($size)_regular.svg"
      try { Invoke-WebRequest $url -OutFile $file -UseBasicParsing } catch { "  no $size px drawing of $($b.icon)" }
    }
  }
}

$brush = [Windows.Media.SolidColorBrush]::new([Windows.Media.ColorConverter]::ConvertFromString($Color)); $brush.Freeze()

# The SVG drawing closest to (not smaller than, if possible) the target size
function Get-Drawing([string] $Icon, [int] $Size) {
  $have = $drawSizes | Where-Object { Test-Path (Join-Path $fluent "${Icon}_$_.svg") }
  if (-not $have) { throw "No SVG for $Icon in $fluent (run with -Fetch)" }
  $pick = ($have | Where-Object { $_ -ge $Size } | Select-Object -First 1)
  if (-not $pick) { $pick = $have | Select-Object -Last 1 }
  $xml = [xml](Get-Content (Join-Path $fluent "${Icon}_$pick.svg") -Raw)
  $paths = $xml.svg.ChildNodes | Where-Object { $_.LocalName -eq 'path' } | ForEach-Object { $_.d }
  [pscustomobject]@{ Size = $pick; Paths = $paths }
}

function Get-Png([string] $Icon, [int] $Size) {
  $d = Get-Drawing $Icon $Size
  $visual = [Windows.Media.DrawingVisual]::new(); $dc = $visual.RenderOpen()
  $dc.PushTransform([Windows.Media.ScaleTransform]::new($Size / $d.Size, $Size / $d.Size))
  foreach ($p in $d.Paths) {
    # F1 = non-zero fill rule, as in SVG (WPF's default is even-odd)
    $dc.DrawGeometry($brush, $null, [Windows.Media.Geometry]::Parse("F1 $p"))
  }
  $dc.Pop(); $dc.Close()
  $bmp = [Windows.Media.Imaging.RenderTargetBitmap]::new($Size, $Size, 96, 96, [Windows.Media.PixelFormats]::Pbgra32)
  $bmp.Render($visual)
  $enc = [Windows.Media.Imaging.PngBitmapEncoder]::new(); $enc.Frames.Add([Windows.Media.Imaging.BitmapFrame]::Create($bmp))
  $ms = [IO.MemoryStream]::new(); $enc.Save($ms)
  , $ms.ToArray()
}

function Write-Ico([string] $Icon, [string] $Path) {
  $images = [Collections.Generic.List[byte[]]]::new()
  foreach ($size in $icoSizes) { $images.Add((Get-Png $Icon $size)) }
  $ms = [IO.MemoryStream]::new(); $w = [IO.BinaryWriter]::new($ms)
  $w.Write([uint16]0); $w.Write([uint16]1); $w.Write([uint16]$icoSizes.Count)
  $offset = 6 + 16 * $icoSizes.Count
  for ($i = 0; $i -lt $icoSizes.Count; $i++) {
    $w.Write([byte]$icoSizes[$i]); $w.Write([byte]$icoSizes[$i]); $w.Write([byte]0); $w.Write([byte]0)
    $w.Write([uint16]1); $w.Write([uint16]32); $w.Write([uint32]$images[$i].Length); $w.Write([uint32]$offset)
    $offset += $images[$i].Length
  }
  foreach ($img in $images) { $w.Write($img) }
  $w.Flush(); [IO.File]::WriteAllBytes($Path, $ms.ToArray())
}

foreach ($b in $buttons) { Write-Ico $b.icon (Join-Path $out "icons\$($b.icon).ico") }

# Icons and SVG files no longer in buttons.csv
$used = $buttons | ForEach-Object { $_.icon }
Get-ChildItem (Join-Path $out 'icons') -Filter *.ico | Where-Object { $_.BaseName -notin $used } | Remove-Item
Get-ChildItem $fluent -Filter *.svg | Where-Object { ($_.BaseName -replace '_\d+$', '') -notin $used } | Remove-Item

# Button bars: pack\DEFAULT.BAR (top) and pack\VERTICAL.BAR (between the panels) with this
# skin's icon for every mapped command
$enc = [Text.Encoding]::GetEncoding(1252)
$iconOf = @{}; foreach ($b in $buttons) { $iconOf[$b.command.ToLower()] = $b.icon }
$unmapped = @()
foreach ($pair in @(@('DEFAULT.BAR', 'commanderkit.bar'), @('VERTICAL.BAR', 'commanderkit-vertical.bar'))) {
  $bar = [IO.File]::ReadAllLines((Join-Path $root "pack\$($pair[0])"), $enc)
  $cmdOf = @{}
  foreach ($line in $bar) { if ($line -match '^cmd(\d+)=(.+)$') { $cmdOf[$Matches[1]] = $Matches[2].Trim() } }
  $newBar = foreach ($line in $bar) {
    if ($line -match '^button(\d+)=(.+)$') {
      $cmd = $cmdOf[$Matches[1]]
      if ($cmd -and $iconOf.ContainsKey($cmd.ToLower())) { "button$($Matches[1])=%COMMANDERKIT_ROOT%\skins\commanderkit\icons\$($iconOf[$cmd.ToLower()]).ico"; continue }
      if ($cmd) { $unmapped += $cmd }
    }
    $line
  }
  [IO.File]::WriteAllText((Join-Path $out $pair[1]), (($newBar -join "`r`n") + "`r`n"), $enc)
}

# The icons' licence travels with them
Copy-Item (Join-Path $fluent 'LICENSE') (Join-Path $out 'LICENSE-fluentui-system-icons.txt') -Force

# Colours: the system's (-1), so Total Commander's light and dark modes both work
@('[colors]', 'InverseCursor=0', 'InverseSelection=0', 'BackColor=-1', 'ForeColor=-1', 'MarkColor=-1',
  'CursorColor=-1', 'CursorText=-1') -join "`r`n" | Set-Content (Join-Path $out 'commanderkit.tpl') -Encoding ASCII

"Skin written to $out ($($buttons.Count) icons, sizes $($icoSizes -join ', '))"
if ($unmapped) { "Buttons without a mapped icon (keep their original icon): $($unmapped -join ', ')" }
