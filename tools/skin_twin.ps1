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
  // Icon of 32 x 32 dots in 16 colours: palette of 16 RGB565 words, then half bytes, high half first.
  // Each is a colour number XORed with that of the dot above (0 above the first row).  The same one
  // twice = a run: then follows its length - 2, where 15 means: add the next one too.  Runs go on
  // from row to row.  Described in tmd700_icon_format.md.  Returns the largest error of a dot, 0..255.
  public static int Pack(Bitmap p, Stream s, Color keep) {
    int n = p.Width * p.Height; var px = new int[n][]; var at = new System.Collections.Generic.List<double[]>();
    var seen = new System.Collections.Generic.Dictionary<int,int>();
    for (int i = 0; i < n; i++) { Color c = p.GetPixel(i % p.Width, i / p.Width); px[i] = new int[] {c.R, c.G, c.B}; int k = C565(c.R, c.G, c.B), j;
      if (!seen.TryGetValue(k, out j)) { j = at.Count; seen[k] = j; at.Add(new double[4]); }
      at[j][0] += c.R; at[j][1] += c.G; at[j][2] += c.B; at[j][3]++; }
    int kk = seen[C565(keep.R, keep.G, keep.B)]; var t = at[kk]; at.RemoveAt(kk); at.Insert(0, t);      // background: colour 0, never mixed
    while (at.Count > 16) { double best = 1e99; int a = 0, b = 0;                                        // join the two that differ least
      for (int i = 1; i < at.Count; i++) for (int j = i + 1; j < at.Count; j++) { double d = D(at[i], at[j]) * at[i][3] * at[j][3] / (at[i][3] + at[j][3]); if (d < best) { best = d; a = i; b = j; } }
      for (int i = 0; i < 4; i++) at[a][i] += at[b][i]; at.RemoveAt(b); }
    var ix = new int[n]; int worst = 0;
    for (int r = 0; r < 12; r++) { var nw = new double[at.Count][]; for (int i = 0; i < at.Count; i++) nw[i] = new double[4]; worst = 0;
      for (int i = 0; i < n; i++) { double best = 1e99; for (int j = 0; j < at.Count; j++) { double d = 0; for (int k = 0; k < 3; k++) { double e = px[i][k] - at[j][k] / at[j][3]; d += e * e; } if (d < best) { best = d; ix[i] = j; } }
        worst = Math.Max(worst, (int)Math.Sqrt(best / 3)); for (int k = 0; k < 3; k++) nw[ix[i]][k] += px[i][k]; nw[ix[i]][3]++; }
      if (r == 11) break; for (int i = 1; i < at.Count; i++) if (nw[i][3] > 0) at[i] = nw[i]; }
    for (int j = 0; j < 16; j++) { int v = j < at.Count ? C565((int)(at[j][0]/at[j][3]+.5), (int)(at[j][1]/at[j][3]+.5), (int)(at[j][2]/at[j][3]+.5)) : 0; s.WriteByte((byte)v); s.WriteByte((byte)(v >> 8)); }
    var h = new System.Collections.Generic.List<int>(); Func<int,int> up = i => ix[i] ^ (i >= p.Width ? ix[i - p.Width] : 0);
    for (int i = 0; i < n; ) { int l = 1; while (i + l < n && up(i + l) == up(i)) l++; h.Add(up(i)); if (l > 1) { h.Add(up(i)); int e = l - 2; while (e >= 15) { h.Add(15); e -= 15; } h.Add(e); } i += l; }
    if (h.Count % 2 > 0) h.Add(0); for (int i = 0; i < h.Count; i += 2) s.WriteByte((byte)(h[i] << 4 | h[i + 1]));
    return worst; }
  static double D(double[] a, double[] b) { double d = 0; for (int k = 0; k < 3; k++) { double e = a[k]/a[3] - b[k]/b[3]; d += e * e; } return d; }
  // ... and back into a picture, as the P2 does it
  public static Bitmap Unpack(byte[] m, int at) { var p = new Bitmap(32, 32); var x = new int[1024]; int q = (at + 32) * 2, i = 0; Func<int> half = () => { int b = m[q >> 1]; return (q++ & 1) == 0 ? b >> 4 : b & 15; };
    while (i < 1024) { int v = half(), l = 1; if (i < 1023) { int save = q; if (half() == v) { int e; l = 2; do { e = half(); l += e; } while (e == 15); } else q = save; }
      for (; l > 0; l--, i++) { x[i] = v ^ (i >= 32 ? x[i - 32] : 0); int c = m[at + x[i] * 2] | m[at + x[i] * 2 + 1] << 8; p.SetPixel(i % 32, i / 32, Color.FromArgb((c >> 11) * 255 / 31, (c >> 5 & 63) * 255 / 63, (c & 31) * 255 / 31)); } }
    return p; }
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
 @('Digipeater',{Star 16 16 15 6 0.56 '#109a14';Ell '#ffffff' 9.4 9.4 13.2 13.2 $null}),
 @('Gateway',{Poly '#1a1a1a' (16,1,31,16,16,31,1,16);Poly '#ffd83a' (16,5,27,16,16,27,5,16) $null;Txt 'G' '#1a1a1a' 15 16.3 16.8}),
 @('Weather',{Ell '#1f3fd0' 1.5 1.5 29 29;Txt 'WX' '#ffffff' 14.5 16.3 17}),
 @('Runner',{Ell '#e8b088' 18 2.5 6 6;Lin '#2f6fd0' 4.2 (19,11,15,18);Lin '#e8b088' 2.4 (18.5,11,24,14.5,27.5,11.5);Lin '#e8b088' 2.4 (18,10.5,11.5,10.5,8.5,15);Lin '#1a1a1a' 2.8 (15.5,19,20.5,22.5,18.5,29);Lin '#1a1a1a' 2.8 (15,19,11,24.5,4.5,24.5)}),
 @('Triangle',{Poly $SIGNAL (16,4,30,28,2,28)}),
 # not in the radio: for the other symbols it passes on
 @('Police car',{Poly '#1f3fd0' (2,17,7,16,11,10,21,10,25,16,30,18,30,24,2,24);Poly '#ffffff' (11,17,22,17,22,23.5,11,23.5) $null;Poly $WINDOW (9.5,16,12.3,12,15.2,12,15.2,16);Poly $WINDOW (16.8,16,16.8,12,20,12,22.8,16);Rec $SIGNAL 12 7 4 2.6;Rec '#35a8e0' 16 7 4 2.6;Wheel 8.5 24 3.6;Wheel 23.5 24 3.6}),
 @('Police station',{Poly '#1f3fd0' (16,2,28,6,27,18,16,30,5,18,4,6);Star 16 15 8.5 5 0.42 '#ffd83a'}),
 @('Phone',{Poly '#3a3a3a' (8,15,24,15,28,28,4,28);Lin '#3a3a3a' 5 (5,12,8,8,24,8,27,12);Ell '#ffffff' 11.5 17 9 9}),
 @('Satellite',{Rec '#35a8e0' 2 12 8 8;Rec '#35a8e0' 22 12 8 8;Lin '#1a1a1a' 1 (6,12,6,20);Lin '#1a1a1a' 1 (26,12,26,20);Lin '#1a1a1a' 1.6 (10,16,22,16);Rec '#ffd83a' 12 9 8 14;Ell '#d8d8d8' 12 23 8 5}),
 @('Wheelchair',{Rec '#1f3fd0' 2 2 28 28;Ell '#ffffff' 12 4.5 4.5 4.5 $null;Ell $null 7.5 13.5 13 13 '#ffffff' 2;Lin '#ffffff' 2.6 (14.3,10,15,18,21,18,23.5,25,26,24);Lin '#ffffff' 2 (15,13.5,20,13.5)}),
 @('First aid',{Rec '#ffffff' 2 2 28 28;Rec $SIGNAL 12.5 6 7 20 $null;Rec $SIGNAL 6 12.5 20 7 $null}),
 @('Scouts',{Poly '#1f3fd0' (16,2,20.5,10,18.5,18,13.5,18,11.5,10);Lin '#1f3fd0' 4 (12,20,9,13,5,12,4,16,6.5,18);Lin '#1f3fd0' 4 (20,20,23,13,27,12,28,16,25.5,18);Rec '#ffd83a' 9 18 14 3.4;Poly '#1f3fd0' (13.5,21.5,18.5,21.5,20,26,16,30,12,26)}),
 @('Cross mark',{Lin '#1a1a1a' 7 (7,7,25,25);Lin '#1a1a1a' 7 (25,7,7,25);Lin $SIGNAL 5 (7,7,25,25);Lin $SIGNAL 5 (25,7,7,25)}),
 @('Dot',{Ell $SIGNAL 9 9 14 14}),
 @('Circle',{Ell '#ffffff' 3 3 26 26 '#1f3fd0' 3.4}),
 @('Fire',{Poly '#f07818' (16,2,20,8,25,13,26,21,22,28,16,30,10,28,6,21,8,14,11,17,13,10);Poly '#ffd83a' (16,14,20,20,20,25,16,28.5,12,25,12,21,14.5,20) $null}),
 @('Train',{Rec '#3a3a3a' 3 13 17 9;Rec $SIGNAL 19 6 9 16;Rec $WINDOW 21.5 8.5 4.5 5;Rec '#3a3a3a' 6 7 4 6;Poly '#8a8a8a' (3,22,3,27,0.8,27);Wheel 7.5 25 3.2;Wheel 15 25 3.2;Wheel 24 24.5 4}),
 @('Computer',{Rec '#c8ccd2' 4 4 24 17;Rec '#1f3fd0' 6.5 6.5 19 12;Poly '#e8e8e8' (5,23,27,23,30,28.5,2,28.5);Lin '#8a8a8a' 1 (7,25.7,25,25.7)}),
 @('Hurricane',{Lin $SIGNAL 4.5 (8,14,10,8,16,4,24,4);Lin $SIGNAL 4.5 (24,18,22,24,16,28,8,28);Ell $SIGNAL 7 7 18 18 $null;Ell $TILE 12 12 8 8 $null}),
 @('Canoe',{Poly '#c87a30' (1,15,7,20,25,20,31,15,28,25,23,27,9,27,4,25);Lin '#7a4a20' 2 (9,4,20,24);Poly '#7a4a20' (7,2,11,3,12,9,9,9)}),
 @('Eye',{Poly '#ffffff' (1.5,16,8,9.5,16,7,24,9.5,30.5,16,24,22.5,16,25,8,22.5);Ell '#2f6fd0' 10.5 10.5 11 11;Ell '#1a1a1a' 13.5 13.5 5 5 $null}),
 @('Tractor',{Poly '#2f9e3f' (11,8,20,8,21,14,30,15,30,23,11,23);Poly $WINDOW (13,10,18.3,10,19,14,13,14);Lin '#1a1a1a' 2 (26,15,26,8);Wheel 10 21.5 7.5;Wheel 25.5 25 4}),
 @('Grid square',{Rec '#ffffff' 3 3 26 26;foreach($i in 1..3){$q=3+6.5*$i;Lin '#2f6fd0' 1.2 ($q,3,$q,29);Lin '#2f6fd0' 1.2 (3,$q,29,$q)};Rec $SIGNAL 16 9.5 6.5 6.5}),
 @('Hotel',{Lin '#7a4a20' 2.6 (3,7,3,27);Lin '#7a4a20' 2.6 (29,17,29,27);Rec '#1f3fd0' 4 16 25 6.5;Ell '#ffffff' 5 10.5 8 5.5}),
 @('Network',{foreach($q in (6,7),(26,7),(6,25),(26,25)){Lin '#1a1a1a' 1.6 (16,16,$q[0],$q[1]);Ell '#35a8e0' ($q[0]-4) ($q[1]-4) 8 8};Ell '#ffd83a' 10.5 10.5 11 11}),
 @('Wireless',{foreach($r in 13,8.5){$l=@();foreach($i in -45,-30,-15,0,15,30,45){$a=$i*[math]::PI/180;$l+=(16+$r*1.35*[math]::Sin($a)),(26-$r*1.5*[math]::Cos($a))};Lin '#1f3fd0' 3.2 $l};Ell '#1f3fd0' 13 21 6 6 $null}),
 @('School',{Rec '#c0503a' 3 14 26 14;Poly '#7a2a1a' (9,14,16,8,23,14);Lin '#1a1a1a' 1.2 (16,8,16,1.5);Poly $SIGNAL (16,1.5,22,3.2,16,5) $null;Rec '#7a4a20' 13.5 20 5 8;Rec $WINDOW 5.5 18 4.5 4.5;Rec $WINDOW 22 18 4.5 4.5}),
 @('Mail',{Rec '#ffffff' 2.5 7 27 18;Lin '#1a1a1a' 1.4 (3,7.5,16,18,29,7.5);Ell $SIGNAL 14 15.5 4 4 $null}),
 @('Balloon',{Ell $SIGNAL 6 1.5 20 20;Poly '#ffd83a' (13,1.9,19,1.9,20.5,11,19,21.2,13,21.2,11.5,11) $null;Ell $null 6 1.5 20 20;Lin '#1a1a1a' 1 (10,19.5,13,26);Lin '#1a1a1a' 1 (22,19.5,19,26);Rec '#8a5a2b' 12.5 25.5 7 5}),
 @('Bus',{Rec '#ffb020' 1.5 8 29 16;foreach($x in 4,10,16,22){Rec $WINDOW $x 10.5 5 5};Lin '#1a1a1a' 1 (2,19,30,19);Wheel 8 24.5 3.4;Wheel 24 24.5 3.4}),
 @('Rocket',{Poly '#ffffff' (16,1.5,20,8,20,22,12,22,12,8);Poly $SIGNAL (16,1.5,20,8,12,8);Poly $SIGNAL (12,15,7,24,12,22);Poly $SIGNAL (20,15,25,24,20,22);Ell $WINDOW 14 10.5 4 4;Poly '#f07818' (13,23,19,23,16,30.5)}),
 @('Helicopter',{Lin '#1a1a1a' 1.8 (4,5,28,5);Lin '#1a1a1a' 1.6 (17,5,17,9);Poly '#2f9e3f' (30,8,28,13,20,18,11,18,9,13,2,11.5,2,8.5,4,8.5,5,10,13,9,22,9,27,13,27,20,22,23,13,23,9,17) $null;Poly '#2f9e3f' (12,10,21,9,27,14,28,19,23,23,14,23,10.5,15,2.5,12.5,2,7,4.5,7,5.5,10.5);Poly $WINDOW (20,11,25,15,25.5,17.5,20,17.5);Lin '#1a1a1a' 1.6 (9,28,28,28);Lin '#1a1a1a' 1.4 (15,23,14,28);Lin '#1a1a1a' 1.4 (22,23,23,28)}),
 @('Dish',{Poly '#d8d8d8' (5,4,6,13,11,20,18,24.5,26,25);Lin '#1a1a1a' 1.6 (15,14.5,24,6);Ell $SIGNAL 22 3.5 5 5;Poly '#8a8a8a' (13,22,18,25,20,30,7,30)}),
 @('Ambulance',{Poly '#ffffff' (2,8,21,8,27,15,30,17,30,24,2,24);Poly $WINDOW (19.5,10.5,21,10.5,25,15.3,19.5,15.3);Rec $SIGNAL 9 10 3.4 10 $null;Rec $SIGNAL 5.7 13.3 10 3.4 $null;Rec $SIGNAL 16 5.5 4 2.5;Wheel 8 24.5 3.4;Wheel 24 24.5 3.4}),
 @('Bicycle',{Ell $null 1.5 15 12 12 '#1a1a1a' 2;Ell $null 18.5 15 12 12 '#1a1a1a' 2;Lin $SIGNAL 2.2 (7.5,21,12,12,21,12,15.5,21,7.5,21);Lin $SIGNAL 2.2 (15.5,21,11,9);Lin $SIGNAL 2.2 (24.5,21,20.5,8);Lin '#1a1a1a' 2.4 (8.5,9,13.5,9);Lin '#1a1a1a' 2.2 (20.5,8,25,7.5)}),
 @('Emergency operations',{Ell '#1f3fd0' 1.5 1.5 29 29;Poly '#ffffff' (16,5,26.3,23,5.7,23) $null}),
 @('Fire truck',{Poly $SIGNAL (1.5,13,21,13,21,10,27,10,30.5,16,30.5,24,1.5,24);Poly $WINDOW (23,12,26.2,12,28.5,16,23,16);Lin '#f4f4f4' 2 (3,9.5,19,9.5);Lin '#1a1a1a' 0.8 (3,8.3,19,8.3);Lin '#1a1a1a' 0.8 (3,10.7,19,10.7);Rec '#ffffff' 2 18 18 2 $null;Wheel 8 24.5 3.4;Wheel 24.5 24.5 3.4}),
 @('Glider',{Poly '#ffffff' (1,14,15,15,31,8,31,10.5,17,18,1,17);Poly '#ffffff' (11,8,14,8,18,17,20,25,18,26,14,18);Poly $SIGNAL (17,23,23,23.5,22,26,18,26)}),
 @('Hospital',{Rec '#1f3fd0' 2 2 28 28;Rec '#ffffff' 8 7 4.5 18 $null;Rec '#ffffff' 19.5 7 4.5 18 $null;Rec '#ffffff' 11 13.8 10 4.5 $null}),
 @('Node',{Ell '#1a1a1a' 3 3 26 26 $null;Ell $TILE 7.5 7.5 17 17 $null;Ell '#1a1a1a' 12 12 8 8 $null}),
 @('Dog',{Ell '#7a4a20' 9 15 14 12 $null;Ell '#7a4a20' 3 11 6 8 $null;Ell '#7a4a20' 9 4 6 8.5 $null;Ell '#7a4a20' 17 4 6 8.5 $null;Ell '#7a4a20' 23 11 6 8 $null}),
 @('Repeater',{Lin '#3a3a3a' 2 (9,30,16,9,23,30);Lin '#3a3a3a' 1.3 (14,15.5,20.3,22,10.7,25,21.6,26);Lin '#3a3a3a' 1.3 (18,15.5,11.7,22);Ell $SIGNAL 13.5 5.5 5 5;foreach($s in -1,1){Lin '#1f3fd0' 2 ((16+$s*6),3.5,(16+$s*7.5),8,(16+$s*6),12.5);Lin '#1f3fd0' 2 ((16+$s*10.5),1.5,(16+$s*12.8),8,(16+$s*10.5),14.5)}}),
 @('Fuel',{Rec $SIGNAL 5 3 14 25;Rec $WINDOW 7.5 6 9 7;Rec '#3a3a3a' 3 27 18 3;Lin '#1a1a1a' 2 (19,15,23,16,23,24,27,24,27,11,23,6)}),
 @('Water',{Poly '#35a8e0' (16,2,21,10,25,17,25,23,21,28,16,30,11,28,7,23,7,17,11,10);Lin '#ffffff' 2.2 (11.5,18,11.5,22.5,14,25.5)}),
 @('Yagi',{Lin '#3a3a3a' 2.2 (3,13,29,13);foreach($q in (5,9),(11,8),(17,7),(22,6),(27,5)){Lin '#1f3fd0' 1.8 ($q[0],(13-$q[1]),$q[0],(13+$q[1]))};Lin '#3a3a3a' 2.6 (14,13,14,30)}),
 @('Emergency',{Poly '#ffd83a' (16,2,31,29,1,29) $SIGNAL 2.4;Rec '#1a1a1a' 14.4 10.5 3.2 9.5 $null;Ell '#1a1a1a' 14 22 4 4 $null}),
 @('Bank',{Rec '#1fa032' 2 2 28 28;Txt '$' '#ffffff' 25 16.3 17}),
 @('Crash',{Star 16 16 15 9 0.55 '#f07818';Star 16 16 8.5 9 0.55 '#ffd83a'}),
 @('Cloud',{foreach($o in 1,0){$c=if($o){'#1a1a1a'}else{'#c4ccd6'};$e=$o*1.1;foreach($q in (2,13,12),(8,7,14),(18,11,12)){Ell $c ($q[0]-$e) ($q[1]-$e) ($q[2]+2*$e) ($q[2]+2*$e) $null};Rec $c (8-$e) (16-$e) (16+2*$e) (9+2*$e) $null}}),
 @('Snow',{foreach($a in 0,60,120){$x=13.5*[math]::Sin($a*[math]::PI/180);$y=13.5*[math]::Cos($a*[math]::PI/180);Lin '#2f6fd0' 2.4 ((16-$x),(16-$y),(16+$x),(16+$y));foreach($s in -1,1){foreach($d in -35,35){$b=($a+$d)*[math]::PI/180;Lin '#2f6fd0' 1.8 ((16+$s*$x*0.6),(16+$s*$y*0.6),(16+$s*($x*0.6+5*[math]::Sin($b))),(16+$s*($y*0.6+5*[math]::Cos($b))))}}}}),
 @('Church',{Rec '#f4f4f4' 10 17 18 12;Poly '#8a3a2a' (9,17,13,12,26,12,29.5,17);Rec '#f4f4f4' 4 13 8 16;Poly '#8a3a2a' (3,13,8,6,13,13);Lin '#1a1a1a' 1.6 (8,6,8,1);Lin '#1a1a1a' 1.6 (6,2.8,10,2.8);Rec '#7a4a20' 6.3 23 3.5 6;Rec $WINDOW 17 20.5 6 4.5}),
 @('Park',{Rec '#7a4a20' 14 21 4 9;Ell '#2f9e3f' 4.5 2 23 21}),
 @('Flag',{Lin '#1a1a1a' 2.2 (6,2,6,30);Poly $SIGNAL (7,3,28,9.5,7,16)}),
 @('Question',{Ell '#8a5fc8' 1.5 1.5 29 29;Txt '?' '#ffffff' 24 16.3 17}),
 @('Information',{Ell '#1f3fd0' 1.5 1.5 29 29;Ell '#ffffff' 13.7 6 4.6 4.6 $null;Rec '#ffffff' 13.9 12.8 4.2 12.5 $null}),
 @('Rain',{foreach($o in 1,0){$c=if($o){'#1a1a1a'}else{'#c4ccd6'};$e=$o*1.1;foreach($q in (2,8,11),(8,3,13),(18,6,11)){Ell $c ($q[0]-$e) ($q[1]-$e) ($q[2]+2*$e) ($q[2]+2*$e) $null};Rec $c (8-$e) (11-$e) (16+2*$e) (8+2*$e) $null};foreach($x in 9,16,23){Lin '#2f6fd0' 2.2 ($x,22.5,($x-3),29)}}),
 @('Lightning',{Poly '#ffd83a' (18,1.5,7,18,14.5,18,11,30.5,25,12.5,17,12.5,22,1.5)}),
 @('Sun',{foreach($a in 0,45,90,135,180,225,270,315){$x=[math]::Sin($a*[math]::PI/180);$y=[math]::Cos($a*[math]::PI/180);Lin '#f0a018' 2.6 ((16+11*$x),(16+11*$y),(16+14.3*$x),(16+14.3*$y))};Ell '#ffd83a' 8 8 16 16}),
 @('Fog',{foreach($y in 7,13,19,25){$d=if($y%4 -eq 1){2}else{0};Lin '#7f8a98' 2.8 ((4+$d),$y,(10+$d),($y-1.6),(16+$d),$y,(22+$d),($y+1.6),(26+$d),$y)}}),
 @('Lighthouse',{Poly '#ffffff' (12,10,20,10,23,29,9,29);Poly $SIGNAL (11.3,15,20.7,15,21.5,20,10.5,20) $null;Poly $SIGNAL (9.9,24.5,22.3,24.5,23,29,9,29) $null;Poly $null (12,10,20,10,23,29,9,29);Rec '#ffd83a' 13 5.5 6 4.5;Poly '#3a3a3a' (12,5.5,16,2,20,5.5);Poly '#ffd83a' (11,7.5,1.5,4,1.5,11.5) $null;Poly '#ffd83a' (21,7.5,30.5,4,30.5,11.5) $null}),
 @('Buoy',{Poly $SIGNAL (12,10,20,10,24,22,8,22);Lin '#1a1a1a' 1.6 (16,10,16,5);Ell '#ffd83a' 14 2 4 4;Lin '#2f6fd0' 2.2 (2,25,7,23,12,25.5,17,23,22,25.5,27,23,30,25)}),
 @('Parking',{Rec '#1f3fd0' 2 2 28 28;Txt 'P' '#ffffff' 25 16.8 17.2}),
 @('Earthquake',{Lin $SIGNAL 2 (1.5,16,7,16,9,11,12,23,15,4,18,28,21,10,23.5,19,25,16,30.5,16)}),
 @('Restaurant',{Lin '#3a3a3a' 2.6 (10,14,10,29);foreach($x in 6.5,10,13.5){Lin '#3a3a3a' 1.6 ($x,3,$x,11)};Lin '#3a3a3a' 2.4 (6.5,11,8,14,12,14,13.5,11);Poly '#3a3a3a' (21,2.5,25,7,25,17,21,17) $null;Lin '#3a3a3a' 2.6 (22.3,16,22.3,29)}),
 @('Pharmacy',{Rec '#ffffff' 2 2 28 28;Txt 'Rx' '#1fa032' 19 16.3 17}),
 @('Radio',{Lin '#1a1a1a' 2.6 (11,10,11,1.5);Rec '#3a3a3a' 8 9 16 21;Rec '#ffb43c' 10.5 11.5 11 6;foreach($y in 20.5,23,25.5,28){Lin '#9a9a9a' 1 (11.5,$y,20.5,$y)}}),
 @('ARES',{Poly $SIGNAL (16,1,26,16,16,31,6,16);Lin '#ffffff' 1.8 (16,7,16,25);Lin '#ffffff' 1.6 (12.5,11.5,16,15,19.5,11.5)}),
 @('Tornado',{$n=26;for($i=0;$i -lt $n;$i++){$u=$i/($n-1);$w=1.5+11*[math]::Pow(1-$u,1.15);$m=14.5+2.5*$u+5.5*[math]::Sin([math]::PI*[math]::Pow($u,1.7));$y=5+23*$u;$h=1.6+3*(1-$u);
  $q=New-Object Drawing.Drawing2D.LinearGradientBrush (New-Object Drawing.PointF ($m-$w-1),0),(New-Object Drawing.PointF ($m+$w+1),0),(C $(if($i%3){'#dbe8f4'}else{'#8fa0b2'})),(C $(if($i%3){'#66717e'}else{'#414a55'}));
  $g.FillEllipse($q,[single]($m-$w),[single]($y-$h/2),[single](2*$w),[single]$h)};Ell '#59636f' 2.6 3.2 23.8 3.4 $null}),
 @('Restrooms',{$g.FillPath((Brush '#14149a'),(Round 1.5 1.5 29 29 4));Ell '#ffffff' 7.6 5 4.8 4.8 $null;Poly '#ffffff' (6.3,10.6,13.7,10.6,14,19.5,12.8,20,12.8,27,10.6,27,10.6,20,9.4,20,9.4,27,7.2,27,7.2,20,6,19.5) $null
  Ell '#ffffff' 19.6 5 4.8 4.8 $null;Poly '#ffffff' (20.6,10.6,23.4,10.6,27.4,21.5,24.8,21.5,24.8,27,22.8,27,22.8,21.5,21.2,21.5,21.2,27,19.2,27,19.2,21.5,16.6,21.5) $null}),
 @('Store',{Rec '#f4f4f4' 4 12 24 16;Poly $SIGNAL (5,5,27,5,30,13,2,13);Poly '#ffffff' (10.5,5,15,5,15,13,9,13) $null;Poly '#ffffff' (20,5,23,5,25.5,13,20,13) $null;Rec '#7a4a20' 7 17 6 11;Rec $WINDOW 16 17 9 7}),
 @('Work zone',{Poly '#f07818' (16,1,31,16,16,31,1,16);Ell '#1a1a1a' 15.5 6.5 4.5 4.5 $null;Lin '#1a1a1a' 3 (17,12,13,17,16,20,14,25);Lin '#1a1a1a' 1.8 (16,13,20,17,11,22)}),
 @('Shelter',{Poly '#1f3fd0' (2,15,16,3,30,15);Rec '#1f3fd0' 5 15 22 14;Ell '#ffffff' 13.5 11.5 5 5 $null;Poly '#ffffff' (11,18,21,18,19.5,29,12.5,29) $null}),
 @('Box',{Rec '#ffffff' 4 4 24 24 '#1f3fd0' 3.4}),
 @('Red house',{Poly $SIGNAL (16,3,30.5,16.5,26,16.5,26,29,6,29,6,16.5,1.5,16.5)}),
 @('DX',{Rec '#ffffff' 1.5 6 29 20;Txt 'DX' '#1f3fd0' 17 16.3 17}),
 @('Firenet',{Rec $SIGNAL 2 2 28 28;foreach($a in 0,45,90,135){$x=11*[math]::Sin($a*[math]::PI/180);$y=11*[math]::Cos($a*[math]::PI/180);Lin '#1a1a1a' 2 ((16-$x),(16-$y),(16+$x),(16+$y))};Rec '#ffd83a' 13 13 6 6}),
 @('VORTAC',{Poly '#ffffff' (10,7,22,7,28,17,22,27,10,27,4,17) '#1a1a1a' 1.4;Poly '#1a1a1a' (4,2,11,5,7.5,12,1,8.5) $null;Poly '#1a1a1a' (28,2,21,5,24.5,12,31,8.5) $null;Rec '#1a1a1a' 11.5 24 9 7 $null;Ell '#1a1a1a' 13.5 14.5 5 5 $null}),
 @('Value sign',{Rec '#1f3fd0' 14 17 4 14 $null;Rec '#ffffff' 2.5 4 27 14 '#1f3fd0' 2.4;Txt '888' '#1a1a1a' 12.5 16.3 11.8}),
 @('Number 0',{Rec '#1a1a1a' 4 4 24 24 '#1a1a1a' 1.6;Txt '0' '#ffffff' 22 16.3 17}),
 @('Number 1',{Rec '#6a3a10' 4 4 24 24 '#1a1a1a' 1.6;Txt '1' '#ffffff' 22 16.3 17}),
 @('Number 2',{Rec '#d01818' 4 4 24 24 '#1a1a1a' 1.6;Txt '2' '#ffffff' 22 16.3 17}),
 @('Number 3',{Rec '#f07818' 4 4 24 24 '#1a1a1a' 1.6;Txt '3' '#ffffff' 22 16.3 17}),
 @('Number 4',{Rec '#f2e33a' 4 4 24 24 '#1a1a1a' 1.6;Txt '4' '#1a1a1a' 22 16.3 17}),
 @('Number 5',{Rec '#28b838' 4 4 24 24 '#1a1a1a' 1.6;Txt '5' '#ffffff' 22 16.3 17}),
 @('Number 6',{Rec '#1f3fd0' 4 4 24 24 '#1a1a1a' 1.6;Txt '6' '#ffffff' 22 16.3 17}),
 @('Number 7',{Rec '#e0309a' 4 4 24 24 '#1a1a1a' 1.6;Txt '7' '#ffffff' 22 16.3 17}),
 @('Number 8',{Rec '#14206a' 4 4 24 24 '#1a1a1a' 1.6;Txt '8' '#ffffff' 22 16.3 17}),
 @('Number 9',{Rec '#ffffff' 4 4 24 24 '#1a1a1a' 1.6;Txt '9' '#1a1a1a' 22 16.3 17}),
 @('Snowmobile',{Lin '#1a1a1a' 2.2 (1.5,24,5,27.5,13,27.5);Lin '#1a1a1a' 1.6 (7,20,8,27);Rec '#3a3a3a' 13 23 16 5;Poly '#2f6fd0' (3,20,10,14,16,15,18,18,29,17,30,22,14,23,5,22);Lin '#1a1a1a' 1.8 (11,14,15,9);Lin '#1a1a1a' 1.8 (13,8,17,10);Poly $WINDOW (7.5,15.5,11,9.5,12.5,14)}),
 @('Horse',{Lin '#7a4a20' 2.4 (9,19,8,29);Lin '#7a4a20' 2.4 (12,19,12.5,29);Lin '#7a4a20' 2.4 (20,19,20,29);Lin '#7a4a20' 2.4 (23,18,24.5,29);Lin '#3a2410' 2.2 (7,15,4,18,4,24);Poly '#a8662c' (7,13,12,12.5,19,13,23,6,25,4,26,6,30.5,10.5,29,12.5,25.5,11.5,24.5,20,15,21,8,20.5);Lin '#3a2410' 1.8 (23,5.5,19.5,12)}),
 @('Island',{Ell '#35a8e0' 1 21 30 9;Ell '#ffe08a' 6 19.5 20 7;Lin '#7a4a20' 2.6 (14,23,15,15,18,8.5);foreach($q in (8,8),(11,15),(27,7),(27,14),(19,2)){Lin '#2f9e3f' 3.4 (18,8.5,((18+$q[0])/2),((8.5+$q[1])/2-2),$q[0],$q[1])}}),
 @('Coast Guard',{Ell $null 6.5 6.5 19 19 '#f07818' 7.5;Ell $null 2.7 2.7 26.6 26.6 '#1a1a1a' 1;Ell $null 10.3 10.3 11.4 11.4 '#1a1a1a' 1;foreach($a in 45,135,225,315){$x=[math]::Sin($a*[math]::PI/180);$y=[math]::Cos($a*[math]::PI/180);$p=IPen '#ffffff' 4;$p.StartCap='Flat';$p.EndCap='Flat';$g.DrawLines($p,(Pts ((16+6.4*$x),(16+6.4*$y),(16+12.6*$x),(16+12.6*$y))))}}),
 @('Girl scouts',{Lin '#1fa032' 4 (16,17,17,29);foreach($q in (9.5,3),(3.5,11),(15.5,11)){Ell '#1fa032' $q[0] $q[1] 13 13 $null}}),
 @('Partly cloudy',{foreach($a in 180,225,135,270,90){$x=[math]::Sin($a*[math]::PI/180);$y=[math]::Cos($a*[math]::PI/180);Lin '#f0a018' 2.2 ((19+8.8*$x),(12+8.8*$y),(19+11*$x),(12+11*$y))};Ell '#ffd83a' 12.5 5.5 13 13 '#f0a018';foreach($o in 1,0){$c=if($o){'#1a1a1a'}else{'#c4ccd6'};$e=$o*1.1;foreach($q in (3,18,10),(8,13,12),(16,16,12)){Ell $c ($q[0]-$e) ($q[1]-$e) ($q[2]+2*$e) ($q[2]+2*$e) $null};Rec $c (8-$e) (20-$e) (14+2*$e) (8+2*$e) $null}}),
 @('BBS',{Rec '#8fdcf5' 1.5 8 29 16;Txt 'BBS' '#1a1a1a' 12.5 16.3 16.6}),
 @('Unassigned',{Lin '#1a1a1a' 4 (16,4,16,28);Lin '#1a1a1a' 4 (4,16,28,16);Ell $SIGNAL 12 12 8 8 $null}),
 @('Bar',{Lin '#1a1a1a' 3.4 (16,4,16,28)}),
 @('Tilde',{Lin '#1a1a1a' 3.6 (5,19,8,14.5,12,13.5,16,16,20,18.5,24,17.5,27,13)})
)
# APRS symbols -> drawings: table "/", then table "\" (also with an overlay character).  The name, then
# the symbol characters of each table.  Every symbol has to be named.
$symbols = @'
Kenwood               . K
House                 - -
Tent                  ; .
Sailboat              Y .
SSTV                  TV .
Aircraft              '^ ^
Power boat            s s
Car                   > >
Motorcycle            < .
Jeep                  j k
RV                    R .
Van                   v v
Truck                 ku u
Digipeater            # #
Gateway               & &
Weather               _W _W
Runner                [ .
Triangle              \ n
Police car            P .
Police station        ! .
Phone                 $ .
Satellite             ( S
Wheelchair            ) .
First aid             +A .
Scouts                , .
Cross mark            . x
Dot                   / /
Circle                . 0o
Fire                  : .
Train                 = .
Computer              ?LMZlx .
Hurricane             @ @
Canoe                 C .
Eye                   E y
Tractor               F .
Grid square           Gq .
Hotel                 H .
Network               I .
Wireless              . 8
School                K .
Mail                  ]N .
Balloon               O .
Bus                   U .
Rocket                S O
Helicopter            X .
Dish                  ` .
Ambulance             a .
Bicycle               b .
Emergency operations  co c
Fire truck            df .
Glider                g .
Hospital              h .
Node                  nQ .
Dog                   p .
Repeater              rm .
Fuel                  t 9
Water                 w w
Yagi                  y .
Emergency             . !
Bank                  . $
Crash                 . '
Cloud                 . ([
Snow                  . *BG
Church                . +
Park                  . ;
Flag                  . <g
Question              . .
Information           . ?
Rain                  . `DIFe:
Lightning             . JT
Sun                   . U
Fog                   . {EHb
Lighthouse            . L
Buoy                  . N
Parking               . P
Earthquake            . Q
Restaurant            . R
Pharmacy              . X
Radio                 . Y
ARES                  . a
Tornado               . tf
Restrooms             . r
Store                 . h
Work zone             . j
Shelter               . z
Box                   . Ai
Red house             z .
DX                    % d
Firenet               . )
VORTAC                . V
Value sign            . m
Number 0              0 .
Number 1              1 .
Number 2              2 .
Number 3              3 .
Number 4              4 .
Number 5              5 .
Number 6              6 .
Number 7              7 .
Number 8              8 .
Number 9              9 .
Snowmobile            * .
Horse                 e .
Island                i .
Coast Guard           . C
Girl scouts           . ,
Partly cloudy         . p
BBS                   B .
Unassigned            "DJ{} "%1234567=MZ\]lq}
Bar                   | |
Tilde                 ~ ~
'@ -split "`n"
$icons = New-Object Collections.ArrayList
foreach ($d in $art) {
  $big = Canvas 256 256 $TILE; $g.TextRenderingHint = 'AntiAlias'; $g.ScaleTransform(8, 8); & $d[1]
  $b = Canvas 32 32 $TILE; $g.InterpolationMode = 'HighQualityBicubic'; $g.PixelOffsetMode = 'HighQuality'; $g.DrawImage($big, 0, 0, 32, 32); $null = $icons.Add($b) }
Part 'P_ICON' {                                                  # words: where each icon starts, from here; the icons
  $base = $ms.Position; $pos = New-Object IO.MemoryStream; $body = New-Object IO.MemoryStream
  foreach ($b in $icons) { $at = 2 * $icons.Count + $body.Position; $pos.WriteByte([byte]($at -band 255)); $pos.WriteByte([byte]($at -shr 8)); $null = [Px]::Pack($b, $body, (C $TILE)) }
  $pos.WriteTo($ms); $body.WriteTo($ms); if ($ms.Position % 2) { $ms.WriteByte(0) }
  foreach ($n in 0..($icons.Count - 1)) { $m = $ms.ToArray(); $null = $parts.Add([Px]::Unpack($m, $base + [BitConverter]::ToUInt16($m, $base + 2 * $n))) } }
Part 'P_MAP' {
  $map = [byte[]](,255 * 188)                                   # characters "!".."~" of both tables
  foreach ($l in $symbols) {
    if (-not $l.Trim()) { continue }
    $n = [array]::IndexOf(@($art | ForEach-Object { $_[0] }), $l.Substring(0, 22).Trim()); if ($n -lt 0) { throw "no drawing: $l" }
    $s = $l.Substring(22).Trim() -split ' '
    foreach ($k in 0, 1) {
      if (($s[$k] -eq '.') -and ($l.Substring(0, 22).Trim() -cne ('Cross mark', 'Question')[$k])) { continue }        # "." = none
      foreach ($c in $s[$k].ToCharArray()) { $i = $k * 94 + [int]$c - 33; if ($map[$i] -ne 255) { throw "symbol twice: $l" }; $map[$i] = $n } } }
  if ($map -contains 255) { throw "no drawing for symbol number $([array]::IndexOf($map, [byte]255))" }
  $ms.Write($map, 0, 188) }

[IO.File]::WriteAllBytes($Out, $ms.ToArray())
"total $($ms.Length) bytes -> $Out"
foreach ($c in @('PANEL', $PANEL), @('KEY', $KEY), @('HUB', $HUB), @('AMBER', '#ffb43c'), @('GREY', '#9aa3ae'), @('LIGHT', '#e6eaf0'), @('TILE', $TILE)) { $q = C $c[1]; "C_{0,-6} = `${1:X4}    ' {2}" -f $c[0], [Px]::C565($q.R, $q.G, $q.B), $c[1] }
if ($Preview) {
  $s = New-Object Drawing.Bitmap 760, 700; $g = [Drawing.Graphics]::FromImage($s); $g.Clear([Drawing.Color]::DimGray); $x = 0; $y = 0; $rh = 0
  foreach ($b in $parts) { if ($x + $b.Width + 2 -gt 760) { $x = 0; $y += $rh + 2; $rh = 0 }; $g.DrawImage($b, $x, $y, $b.Width, $b.Height); $x += $b.Width + 2; $rh = [Math]::Max($rh, $b.Height) }
  $s.Save($Preview) }
