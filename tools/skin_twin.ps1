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

# ---- station icons, 32 x 32, in the order of the radio's codes 00..0I ----
# Our own drawings in the colours of the usual APRS symbols, made 8 times as large and reduced.
$TILE = '#f7ebd6'; $SIGNAL = '#e0261c'; $WINDOW = '#bfe3f5'
function Pts($a) { $l = @(); for ($i = 0; $i -lt $a.Count; $i += 2) { $l += New-Object Drawing.PointF ([single]$a[$i]), ([single]$a[$i + 1]) }; , [Drawing.PointF[]]$l }
function IPen($h, $w) { $p = Pen $h $w; $p.LineJoin = 'Round'; $p }
function Poly($f, $a, $o = '#1a1a1a', $w = 1) { $q = Pts $a; if ($f) { $g.FillPolygon((Brush $f), $q) }; if ($o) { $g.DrawPolygon((IPen $o $w), $q) } }
function Ell($f, $x, $y, $w, $h, $o = '#1a1a1a', $pw = 1) { if ($f) { $g.FillEllipse((Brush $f), $x, $y, $w, $h) }; if ($o) { $g.DrawEllipse((IPen $o $pw), $x, $y, $w, $h) } }
function Rec($f, $x, $y, $w, $h, $o = '#1a1a1a', $pw = 1) { if ($f) { $g.FillRectangle((Brush $f), $x, $y, $w, $h) }; if ($o) { $g.DrawRectangle((IPen $o $pw), $x, $y, $w, $h) } }
function Lin($c, $w, $a) { $g.DrawLines((IPen $c $w), (Pts $a)) }
function Txt($s, $c, $z, $x, $y) { $f = New-Object Drawing.Font 'Arial', $z, ([Drawing.FontStyle]::Bold), ([Drawing.GraphicsUnit]::Pixel); $q = New-Object Drawing.StringFormat; $q.Alignment = 'Center'; $q.LineAlignment = 'Center'; $g.DrawString($s, $f, (Brush $c), [single]$x, [single]$y, $q) }
function Wheel($x, $y, $r = 3.2) { Ell '#1a1a1a' ($x - $r) ($y - $r) (2 * $r) (2 * $r) $null; Ell '#d8d8d8' ($x - $r * 0.45) ($y - $r * 0.45) ($r * 0.9) ($r * 0.9) $null }
function Star($cx, $cy, $r, $n, $in, $f) { $a = @(); for ($i = 0; $i -lt 2 * $n; $i++) { $t = $i * [math]::PI / $n; $q = if ($i % 2) { $r * $in } else { $r }; $a += ($cx + $q * [math]::Sin($t)), ($cy - $q * [math]::Cos($t)) }; Poly $f $a '#0d3d12' 1 }
$art = @(
 @('Kenwood',{Txt 'W' '#1a1a1a' 30 16 17; Poly $SIGNAL (12,3,20,3,16,10) $null}),
 @('House',{Poly '#ffd83a' (6,15,26,15,26,28,6,28);Poly '#2a2a2a' (2,16,16,4,30,16);Rec '#7a4a20' 13.5 20 5 8;Rec $WINDOW 20.5 18.5 3.5 4;Rec $WINDOW 8 18.5 3.5 4}),
 @('Tent',{Poly '#2f9e3f' (16,5,30,28,2,28);Poly '#14501d' (16,11,21,28,11,28);Lin '#1a1a1a' 1.2 (16,5,14,2);Lin '#1a1a1a' 1.2 (16,5,18,2)}),
 @('Sailboat',{Poly '#ffffff' (15,3,15,21,4,21);Poly $SIGNAL (17,6,27,21,17,21);Lin '#1a1a1a' 1.4 (16,2,16,24);Poly '#2f6fd0' (3,23,29,23,24,29,8,29)}),
 @('SSTV',{Lin '#1a1a1a' 1.4 (10,2,16,8,22,2);Rec '#8a5a2b' 3 8 26 20;Rec '#ffffff' 6 11 16 14 $null;$i=0;foreach($c in '#f2e33a','#35d0d8','#35c045','#d63ad0','#e0261c','#2b45d8'){Rec $c (6+$i*2.67) 11 2.7 14 $null;$i++};Rec $null 6 11 16 14;Ell '#e8e8e8' 24 12 3 3;Ell '#e8e8e8' 24 18 3 3}),
 @('Aircraft',{Poly '#9fb4c8' (16,2,18.5,6,18.5,12,30,17,30,20,18.5,18,18,25,22,28,22,30,16,28.5,10,30,10,28,14,25,13.5,18,2,20,2,17,13.5,12,13.5,6)}),
 @('Power boat',{Poly $WINDOW (13,10,20,10,24,18,11,18);Poly '#ffffff' (3,18,30,18,25,26,7,26);Poly $SIGNAL (4.5,21,28,21,26.5,23.5,5.8,23.5) $null;Lin '#2f6fd0' 1.6 (2,28,7,27,12,29,17,27,22,29,30,27)}),
 @('Car',{Poly $SIGNAL (2,17,7,16,11,9,21,9,25,16,30,18,30,24,2,24);Poly $WINDOW (9.5,16,12.3,11,15.2,11,15.2,16);Poly $WINDOW (16.8,16,16.8,11,20,11,22.8,16);Wheel 8.5 24 3.6;Wheel 23.5 24 3.6}),
 @('Motorcycle',{Ell $null 2 16 11 11 '#1a1a1a' 2.2;Ell $null 19 16 11 11 '#1a1a1a' 2.2;Lin '#8a8a8a' 2 (7.5,21.5,12,15,19,15,24.5,21.5);Lin '#8a8a8a' 2 (19,15,20,8,23,8);Poly $SIGNAL (12,12,19,11,20,15,13,16);Lin '#1a1a1a' 2.4 (6,13,12,13);Rec '#777777' 13 17 5 4.5}),
 @('Jeep',{Poly '#2f9e3f' (2,15,18,15,18,14,29,15,30,24,2,24);Lin '#1a1a1a' 1.6 (18,14,16,7,4,7,4,15);Poly $WINDOW (16.3,8.3,18,14,14,14,13,8.3) $null;Wheel 8 24 3.8;Wheel 24 24 3.8}),
 @('RV',{Poly '#f7efd8' (2,7,24,7,24,11,28,12,30,18,30,24,2,24);Poly '#d98324' (2,17,30,17,30,19.5,2,19.5) $null;Rec $WINDOW 5 10 5.5 4.5;Rec $WINDOW 13 10 5.5 4.5;Poly $WINDOW (23,12,27,13,28.3,16.5,23,16.5);Wheel 8 24.3 3.4;Wheel 24 24.3 3.4}),
 @('Pickup',{Poly $SIGNAL (2,16,15,16,17,9,23,9,26,15,30,17,30,24,2,24);Poly $WINDOW (17.5,15.5,18.8,11,22,11,24,15.5);Lin '#8a130c' 1 (3,18.5,15,18.5);Wheel 8 24 3.6;Wheel 24 24 3.6}),
 @('Van',{Poly '#35a8e0' (2,8,21,8,27,15,30,17,30,24,2,24);Rec $WINDOW 4.5 10.5 5 4.8;Rec $WINDOW 11.5 10.5 5 4.8;Poly $WINDOW (18.5,10.5,20.3,10.5,24.5,15.3,18.5,15.3);Wheel 8 24 3.6;Wheel 24 24 3.6}),
 @('Truck',{Rec '#5a3fc0' 1.5 6 19 17;Poly '#7a62d8' (21,11,27,11,30.5,17,30.5,24,21,24);Poly $WINDOW (23,13,26,13,28.3,17,23,17);Rec '#3a3a3a' 1.5 22.5 29 2 $null;Wheel 6.5 24.8 3.1;Wheel 13 24.8 3.1;Wheel 25.5 24.8 3.1}),
 @('Digipeater',{Star 16 16 14.5 6 0.577 '#1fa032'}),
 @('Gateway',{Poly '#1a1a1a' (16,1,31,16,16,31,1,16);Poly '#ffd83a' (16,5,27,16,16,27,5,16) $null;Txt 'G' '#1a1a1a' 15 16.3 16.8}),
 @('Weather',{Ell '#1f3fd0' 1.5 1.5 29 29;Txt 'WX' '#ffffff' 14.5 16.3 17}),
 @('Runner',{Ell '#e8b088' 18 2.5 6 6;Lin '#2f6fd0' 4.2 (19,11,15,18);Lin '#e8b088' 2.4 (18.5,11,24,14.5,27.5,11.5);Lin '#e8b088' 2.4 (18,10.5,11.5,10.5,8.5,15);Lin '#1a1a1a' 2.8 (15.5,19,20.5,22.5,18.5,29);Lin '#1a1a1a' 2.8 (15,19,11,24.5,4.5,24.5)}),
 @('Triangle',{Poly $SIGNAL (16,4,30,28,2,28)})
)
Part 'P_ICON' {
  foreach ($d in $art) {
    $big = Canvas 256 256 $TILE; $g.TextRenderingHint = 'AntiAlias'; $g.ScaleTransform(8, 8); & $d[1]
    $b = Canvas 32 32 $TILE; $g.InterpolationMode = 'HighQualityBicubic'; $g.PixelOffsetMode = 'HighQuality'; $g.DrawImage($big, 0, 0, 32, 32)
    $null = $parts.Add($b); [Px]::Pic($b, $ms, $false) } }

[IO.File]::WriteAllBytes($Out, $ms.ToArray())
"total $($ms.Length) bytes -> $Out"
foreach ($c in @('PANEL', $PANEL), @('KEY', $KEY), @('HUB', $HUB), @('AMBER', '#ffb43c'), @('GREY', '#9aa3ae'), @('LIGHT', '#e6eaf0'), @('TILE', $TILE)) { $q = C $c[1]; "C_{0,-6} = `${1:X4}    ' {2}" -f $c[0], [Px]::C565($q.R, $q.G, $q.B), $c[1] }
if ($Preview) {
  $s = New-Object Drawing.Bitmap 760, 700; $g = [Drawing.Graphics]::FromImage($s); $g.Clear([Drawing.Color]::DimGray); $x = 0; $y = 0; $rh = 0
  foreach ($b in $parts) { if ($x + $b.Width + 2 -gt 760) { $x = 0; $y += $rh + 2; $rh = 0 }; $g.DrawImage($b, $x, $y, $b.Width, $b.Height); $x += $b.Width + 2; $rh = [Math]::Max($rh, $b.Height) }
  $s.Save($Preview) }
