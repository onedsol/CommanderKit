<#
.SYNOPSIS
  Draws the CommanderKit icon and writes src\CommanderKit.ico.

.DESCRIPTION
  The icon is a teal diskette with a white "CK" label: a nod to Total Commander's floppy in the
  project's own colours. Every size (16 to 256 px) is drawn natively from the same vector
  shapes rather than scaled from one bitmap, and stored as a 32-bit PNG image in the .ico.
  Optionally also writes a PNG of each size for previews (-PreviewDir).
  Rebuild the launcher afterwards so the new icon is linked in.

.EXAMPLE
  .\scripts\make-icon.ps1
#>
param(
  [string] $Out = (Join-Path $PSScriptRoot '..\src\CommanderKit.ico'),
  [string] $PreviewDir
)
$ErrorActionPreference = 'Stop'

# WPF drawing needs a single-threaded apartment (PowerShell 7 runs MTA by default)
if ([Threading.Thread]::CurrentThread.ApartmentState -ne 'STA') {
  $argList = @('-NoProfile', '-STA', '-File', $PSCommandPath, '-Out', $Out) + $(if ($PreviewDir) { @('-PreviewDir', $PreviewDir) })
  & powershell.exe @argList
  exit $LASTEXITCODE
}
Add-Type -AssemblyName PresentationCore, WindowsBase

$sizes = 16, 20, 24, 32, 40, 48, 64, 256

function Brush([string] $Hex) {
  $b = [Windows.Media.SolidColorBrush]::new([Windows.Media.ColorConverter]::ConvertFromString($Hex)); $b.Freeze(); $b
}
function Gradient([string] $Top, [string] $Bottom) {
  $g = [Windows.Media.LinearGradientBrush]::new([Windows.Media.ColorConverter]::ConvertFromString($Top),
    [Windows.Media.ColorConverter]::ConvertFromString($Bottom), 90.0); $g.Freeze(); $g
}
function Box([double] $X, [double] $Y, [double] $W, [double] $H, [double] $S) { [Windows.Rect]::new($X * $S, $Y * $S, $W * $S, $H * $S) }

# Diskette outline: rounded square with the top-right corner cut off
function Get-DiskGeometry([double] $S) {
  $g = [Windows.Media.StreamGeometry]::new(); $c = $g.Open()
  $r = 0.08 * $S; $l = 0.06 * $S; $t = 0.06 * $S; $rt = 0.94 * $S; $b = 0.94 * $S; $cut = 0.16 * $S
  $c.BeginFigure([Windows.Point]::new($l + $r, $t), $true, $true)
  $c.LineTo([Windows.Point]::new($rt - $cut, $t), $true, $true)
  $c.LineTo([Windows.Point]::new($rt, $t + $cut), $true, $true)
  $c.LineTo([Windows.Point]::new($rt, $b - $r), $true, $true)
  $c.ArcTo([Windows.Point]::new($rt - $r, $b), [Windows.Size]::new($r, $r), 0, $false, 'Clockwise', $true, $true)
  $c.LineTo([Windows.Point]::new($l + $r, $b), $true, $true)
  $c.ArcTo([Windows.Point]::new($l, $b - $r), [Windows.Size]::new($r, $r), 0, $false, 'Clockwise', $true, $true)
  $c.LineTo([Windows.Point]::new($l, $t + $r), $true, $true)
  $c.ArcTo([Windows.Point]::new($l + $r, $t), [Windows.Size]::new($r, $r), 0, $false, 'Clockwise', $true, $true)
  $c.Close(); $g.Freeze(); $g
}

function Draw-Icon($Dc, [double] $S) {
  $outline = [Windows.Media.Pen]::new((Brush '#0B3B37'), [Math]::Max(1.0, 0.03 * $S))
  $Dc.DrawGeometry((Gradient '#14B8A6' '#0F766E'), $outline, (Get-DiskGeometry $S))
  # metal shutter with its window
  $Dc.DrawRoundedRectangle((Brush '#CBD5E1'), $null, (Box 0.26 0.06 0.40 0.26 $S), 0.03 * $S, 0.03 * $S)
  $Dc.DrawRectangle((Brush '#0B3B37'), $null, (Box 0.50 0.10 0.10 0.18 $S))
  # label with "CK", fitted to the label's height and width
  $Dc.DrawRoundedRectangle((Brush '#F8FAFC'), $null, (Box 0.16 0.44 0.68 0.44 $S), 0.05 * $S, 0.05 * $S)
  $tf = [Windows.Media.Typeface]::new([Windows.Media.FontFamily]::new('Segoe UI'), 'Normal', 'Black', 'Normal')
  $size = 0.40 * $S
  $text = [Windows.Media.FormattedText]::new('CK', [Globalization.CultureInfo]::InvariantCulture, 'LeftToRight', $tf, $size, (Brush '#0F766E'), 1.0)
  $maxW = 0.68 * $S * 0.92
  if ($text.Width -gt $maxW) {
    $size *= $maxW / $text.Width
    $text = [Windows.Media.FormattedText]::new('CK', [Globalization.CultureInfo]::InvariantCulture, 'LeftToRight', $tf, $size, (Brush '#0F766E'), 1.0)
  }
  $Dc.DrawText($text, [Windows.Point]::new(0.50 * $S - $text.Width / 2, 0.66 * $S - $text.Height / 2))
}

function Get-Png([int] $Size) {
  $visual = [Windows.Media.DrawingVisual]::new(); $dc = $visual.RenderOpen(); Draw-Icon $dc ([double]$Size); $dc.Close()
  $bmp = [Windows.Media.Imaging.RenderTargetBitmap]::new($Size, $Size, 96, 96, [Windows.Media.PixelFormats]::Pbgra32)
  $bmp.Render($visual)
  $enc = [Windows.Media.Imaging.PngBitmapEncoder]::new(); $enc.Frames.Add([Windows.Media.Imaging.BitmapFrame]::Create($bmp))
  $ms = [IO.MemoryStream]::new(); $enc.Save($ms)
  , $ms.ToArray()   # the comma keeps PowerShell from unrolling the byte array
}

# .ico: header, one 16-byte directory entry per image, then the PNG images
$images = [Collections.Generic.List[byte[]]]::new()
foreach ($size in $sizes) { $images.Add((Get-Png $size)) }
$ms = [IO.MemoryStream]::new(); $w = [IO.BinaryWriter]::new($ms)
$w.Write([uint16]0); $w.Write([uint16]1); $w.Write([uint16]$sizes.Count)
$offset = 6 + 16 * $sizes.Count
for ($i = 0; $i -lt $sizes.Count; $i++) {
  $dim = if ($sizes[$i] -ge 256) { 0 } else { $sizes[$i] }
  $w.Write([byte]$dim); $w.Write([byte]$dim); $w.Write([byte]0); $w.Write([byte]0)
  $w.Write([uint16]1); $w.Write([uint16]32)
  $w.Write([uint32]$images[$i].Length); $w.Write([uint32]$offset)
  $offset += $images[$i].Length
}
foreach ($img in $images) { $w.Write($img) }
$w.Flush()
$Out = [IO.Path]::GetFullPath($Out)
[IO.File]::WriteAllBytes($Out, $ms.ToArray())
'{0} ({1:N0} bytes, {2} sizes: {3})' -f $Out, $ms.Length, $sizes.Count, ($sizes -join ', ')

if ($PreviewDir) {
  New-Item -ItemType Directory -Force $PreviewDir | Out-Null
  for ($i = 0; $i -lt $sizes.Count; $i++) { [IO.File]::WriteAllBytes((Join-Path $PreviewDir "CommanderKit-$($sizes[$i]).png"), $images[$i]) }
}
