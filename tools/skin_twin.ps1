# Makes tmd700_skin_twin.dat: the pictures and lettering of the twin-meter skin (tmd700_skin.spin2).
#   powershell -File tools\skin_twin.ps1            writes the file and prints its layout
#   -Preview x.png                                 also saves a picture of the parts
# Pictures are RGB565, low byte first.  Lettering is 4 bits per dot (0 = background .. 15 = ink), two
# dots per byte, left dot in the high half.  Lettering is drawn from Cascadia Mono, copyright
# Microsoft Corporation, SIL Open Font License 1.1 (part of Windows 11).
param([string]$Out = "$(Split-Path $PSScriptRoot)\tmd700_skin_twin.dat", [string]$Preview = '')
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition @'
using System; using System.Drawing; using System.IO;
public static class Px {
  static readonly int[] B = {0,8,2,10,12,4,14,6,3,11,1,9,15,7,13,5};
  public static int C565(int r, int g, int b) { return ((r*31+127)/255 << 11) | ((g*63+127)/255 << 5) | ((b*31+127)/255); }
  static int Q(int v, int m, int d) { return Math.Min(m, (v*m*16 + 255*d) / (255*16)); }
  public static void Pic(Bitmap p, Stream s, bool dither) {
    for (int y = 0; y < p.Height; y++) for (int x = 0; x < p.Width; x++) {
      Color c = p.GetPixel(x, y); int v;
      if (dither && c.R > 150 && c.B > 60 && c.G > 120) { int d = B[(y&3)*4 + (x&3)]; v = Q(c.R,31,d) << 11 | Q(c.G,63,d) << 5 | Q(c.B,31,d); }
      else v = C565(c.R, c.G, c.B);
      s.WriteByte((byte)v); s.WriteByte((byte)(v >> 8)); } }
  public static int Alpha(Bitmap p, Stream s) { int n = 0;
    for (int y = 0; y < p.Height; y++) for (int x = 0; x < p.Width; x += 2) {
      int a = (p.GetPixel(x, y).R + 8) / 17, b = x + 1 < p.Width ? (p.GetPixel(x + 1, y).R + 8) / 17 : 0; n += a + b;
      s.WriteByte((byte)(a << 4 | b)); } return n; }
}
'@
function C($h) { [Drawing.ColorTranslator]::FromHtml($h) }
function Brush($h) { New-Object Drawing.SolidBrush (C $h) }
function Pen($h, $w) { $p = New-Object Drawing.Pen (C $h), $w; $p.StartCap = 'Round'; $p.EndCap = 'Round'; $p }
function Font($s, $n = 'Cascadia Mono SemiBold') { $f = New-Object Drawing.Font $n, $s, ([Drawing.FontStyle]::Regular), ([Drawing.GraphicsUnit]::Pixel)
  if ($f.Name -ne $n) { throw "font $n is not installed" }; $f }
function Round($x, $y, $w, $h, $r) { $p = New-Object Drawing.Drawing2D.GraphicsPath; $d = 2 * $r
  $p.AddArc($x, $y, $d, $d, 180, 90); $p.AddArc($x + $w - $d, $y, $d, $d, 270, 90); $p.AddArc($x + $w - $d, $y + $h - $d, $d, $d, 0, 90); $p.AddArc($x, $y + $h - $d, $d, $d, 90, 90); $p.CloseFigure(); $p }
function Canvas($w, $h, $c) { $b = New-Object Drawing.Bitmap $w, $h; $script:g = [Drawing.Graphics]::FromImage($b); $g.SmoothingMode = 'AntiAlias'; $g.TextRenderingHint = 'AntiAliasGridFit'; $g.Clear((C $c)); $b }
function Put($s, $f, $c, $cx, $cy) { $q = New-Object Drawing.StringFormat ([Drawing.StringFormat]::GenericTypographic); $q.Alignment = 'Center'; $q.LineAlignment = 'Center'; $q.FormatFlags = 'NoWrap,NoClip'
  $g.DrawString($s, $f, (Brush $c), [single]$cx, [single]$cy, $q) }
function Pt($cx, $cy, $r, $a) { $t = $a * [math]::PI / 180; New-Object Drawing.PointF ([single]($cx + $r * [math]::Sin($t))), ([single]($cy - $r * [math]::Cos($t))) }
function Ang($l) { -41 + 82 * $l / 7 }                          # meter level 0..7 -> degrees; same in tmd700_skin.spin2

$PANEL = '#16191e'; $KEY = '#2a2f37'; $HUB = '#1b1d21'; $BLACK = '#241f18'; $RED = '#c0281c'; $BLUE = '#3f5f8a'
$ms = New-Object IO.MemoryStream; $parts = New-Object Collections.ArrayList
function Part($name, [scriptblock]$body) { $at = $ms.Position; & $body; "{0,-10} = {1,6}    ' {2} bytes" -f $name, $at, ($ms.Position - $at) }

# ---- dial, 180 x 126 with 3 dots of panel left and right; the pivot is at 90,128 (just below) ----
Part 'P_FACE' {
  $b = Canvas 180 126 $PANEL
  $g.FillPath((Brush '#0b0d10'), (Round 3.5 0.5 173 125 9)); $g.DrawPath((Pen '#5a616b' 1.5), (Round 4 1 172 124 9))
  $in = Round 8 5 164 116 6
  $grad = New-Object Drawing.Drawing2D.PathGradientBrush $in; $grad.CenterPoint = New-Object Drawing.PointF 90, 91
  $grad.CenterColor = C '#fff6d2'; $grad.SurroundColors = @((C '#e9cf90')); $g.FillPath((Brush '#e9cf90'), $in); $g.FillPath($grad, $in); $g.SetClip($in)
  $cx = 90; $cy = 128; $r = 88; $a0 = Ang 0; $a5 = Ang 5; $a7 = Ang 7
  $box = New-Object Drawing.RectangleF ($cx - $r), ($cy - $r), (2 * $r), (2 * $r)
  $g.DrawArc((Pen $BLACK 2), $box, (-90 + $a0), ($a5 - $a0)); $g.DrawArc((Pen $RED 4), $box, (-90 + $a5), ($a7 - $a5))
  $lab = 'S', '1', '3', '5', '7', '9', '+20', '+40'
  foreach ($i in 0..14) { $a = Ang ($i / 2); $big = $i % 2 -eq 0; $c = if ($i -gt 10) { $RED } else { $BLACK }
    $g.DrawLine((Pen $c $(if ($big) { 2 } else { 1 })), (Pt $cx $cy $r $a), (Pt $cx $cy ($r + $(if ($big) { 8 } else { 5 })) $a))
    if ($big) { $q = Pt $cx $cy ($r + 16) $a; Put $lab[$i / 2] (Font 13) $c $q.X $q.Y } }
  $r2 = 70; $b2 = New-Object Drawing.RectangleF ($cx - $r2), ($cy - $r2), (2 * $r2), (2 * $r2); $g.DrawArc((Pen $BLUE 1.5), $b2, (-90 + $a0), ($a7 - $a0))
  foreach ($k in @(2, 'L'), @(5, 'M'), @(7, 'H')) { $a = Ang $k[0]; $g.DrawLine((Pen $BLUE 1.5), (Pt $cx $cy ($r2 - 4) $a), (Pt $cx $cy $r2 $a)); $q = Pt $cx $cy ($r2 - 12) $a; Put $k[1] (Font 12) $BLUE $q.X $q.Y }
  Put 'PWR' (Font 10) $BLUE $cx ($cy - 46)
  $g.FillEllipse((Brush $HUB), ($cx - 27), ($cy - 27), 54, 54); $g.ResetClip()
  $null = $parts.Add($b); [Px]::Pic($b, $ms, $true) }

# ---- keys: side 56 x 56, bottom 76 x 44 ----
foreach ($k in @('P_SIDE', 56, 56), @('P_SOFT', 76, 44)) { Part $k[0] {
  $b = Canvas $k[1] $k[2] $PANEL; $p = Round 0.5 0.5 ($k[1] - 1.5) ($k[2] - 1.5) 7; $g.FillPath((Brush $KEY), $p); $g.DrawPath((Pen '#4a525d' 1), $p)
  $null = $parts.Add($b); [Px]::Pic($b, $ms, $false) } }

# ---- lamps, 42 x 16: dark ones, then lit ones ----
Part 'P_LAMP' {
  foreach ($l in @('BUSY', ''), @('ONAIR', ''), @('PTT', ''), @('BUSY', '#5fd36b'), @('ONAIR', '#ff5040'), @('PTT', '#ffb43c'), @('CTRL', '-')) {
    $b = Canvas 42 16 $PANEL; $p = Round 0.5 0.5 40 14 4; $f = Font 11
    if ($l[1] -eq '') { $g.DrawPath((Pen '#3a4049' 1), $p); Put $l[0] $f '#4b525c' 21 8.5 }
    elseif ($l[1] -eq '-') { $g.DrawPath((Pen '#ffb43c' 1), $p); Put $l[0] $f '#ffb43c' 21 8.5 }
    else { $g.FillPath((Brush $l[1]), $p); Put $l[0] $f '#101214' 21 8.5 }
    $null = $parts.Add($b); [Px]::Pic($b, $ms, $false) } }

# ---- lettering ----
# The deck's own codes (see the G_ constants in tmd700_screen.spin2) come first: small shapes in a 1 x 1 cell
$own = @{ 0x06 = 'R'; 0x08 = 'R'; 0x0F = 'L'; 0x18 = 'U'; 0x19 = 'D' }                  # filled triangles
$uni = @{ 0x0B = 0x22; 0x14 = 0x2D; 0x1A = 0x2192; 0x1B = 0x2190; 0x1F = 0xB1; 0xDF = 0xB0 }
function Glyph($code, $w, $h, $f) {
  $b = Canvas $w $h '#000000'; $m = [Math]::Min($w, $h * 0.6); $cx = $w / 2; $cy = $h / 2; $s = $m * 0.42
  $tri = switch ($own[$code]) { 'R' { , @(-1, -1, 1, 0, -1, 1) } 'L' { , @(1, -1, -1, 0, 1, 1) } 'U' { , @(-1, 1, 0, -1, 1, 1) } 'D' { , @(-1, -1, 0, 1, 1, -1) } }
  if ($code -eq 0x1C) { $tri = @(-1, -1, 1, 0, -1, 1) }
  if ($tri) {
    $pts = 0, 2, 4 | ForEach-Object { New-Object Drawing.PointF ([single]($cx + $tri[$_] * $s)), ([single]($cy + $tri[$_ + 1] * $s * 1.15)) }
    if ($code -eq 0x1C) { $g.DrawPolygon((Pen '#ffffff' 1), [Drawing.PointF[]]$pts) } else { $g.FillPolygon((Brush '#ffffff'), [Drawing.PointF[]]$pts) } }
  elseif ($code -eq 0x07) {                                     # page
    $g.DrawRectangle((Pen '#ffffff' 1), [single]($cx - $s), [single]($cy - $s * 1.4), [single](2 * $s), [single](2.8 * $s)); foreach ($d in -0.6, 0, 0.6) { $g.DrawLine((Pen '#ffffff' 1), [single]($cx - $s * 0.5), [single]($cy + $d * $s), [single]($cx + $s * 0.5), [single]($cy + $d * $s)) } }
  elseif ($code -eq 0x1D) {                                     # antenna
    $g.DrawLine((Pen '#ffffff' 1.4), [single]$cx, [single]($cy - $s), [single]$cx, [single]($cy + $s * 1.5)); $g.DrawLine((Pen '#ffffff' 1.4), [single]($cx - $s), [single]($cy - $s * 1.3), [single]$cx, [single]$cy); $g.DrawLine((Pen '#ffffff' 1.4), [single]($cx + $s), [single]($cy - $s * 1.3), [single]$cx, [single]$cy) }
  elseif ($code -eq 0x1E) {                                     # star
    $pts = 0..9 | ForEach-Object { Pt $cx $cy $(if ($_ % 2) { $s * 0.5 } else { $s * 1.15 }) ($_ * 36) }; $g.FillPolygon((Brush '#ffffff'), [Drawing.PointF[]]$pts) }
  else { $u = if ($uni[$code]) { $uni[$code] } else { $code }; if ($u -gt 0x20) { Put ([string][char]$u) $f '#ffffff' $cx $cy } }
  $b }
# small and medium: codes $06..$7E, then $DF; large: $20..$5F
foreach ($k in @('P_SMALL', 9, 16, 15), @('P_MEDIUM', 11, 20, 18), @('P_LARGE', 24, 34, 41)) { Part $k[0] {
  $f = Font $k[3]; $codes = if ($k[0] -eq 'P_LARGE') { 0x20..0x5F } else { @(0x06..0x7E) + 0xDF }
  foreach ($c in $codes) { $b = Glyph $c $k[1] $k[2] $f; $null = $parts.Add($b); $ink = [Px]::Alpha($b, $ms)
    if (-not $ink -and ($c -gt 0x20 -or $own[$c] -or $uni[$c])) { throw "empty character $c" } } } }

[IO.File]::WriteAllBytes($Out, $ms.ToArray())
"total $($ms.Length) bytes -> $Out"
foreach ($c in @('PANEL', $PANEL), @('KEY', $KEY), @('HUB', $HUB), @('AMBER', '#ffb43c'), @('GREY', '#9aa3ae'), @('LIGHT', '#e6eaf0')) { $q = C $c[1]; "C_{0,-6} = `${1:X4}    ' {2}" -f $c[0], [Px]::C565($q.R, $q.G, $q.B), $c[1] }
if ($Preview) {
  $s = New-Object Drawing.Bitmap 760, 700; $g = [Drawing.Graphics]::FromImage($s); $g.Clear([Drawing.Color]::DimGray); $x = 0; $y = 0; $rh = 0
  foreach ($b in $parts) { if ($x + $b.Width + 2 -gt 760) { $x = 0; $y += $rh + 2; $rh = 0 }; $g.DrawImage($b, $x, $y, $b.Width, $b.Height); $x += $b.Width + 2; $rh = [Math]::Max($rh, $b.Height) }
  $s.Save($Preview) }
