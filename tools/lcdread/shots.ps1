# Send test frames to the head (through a running p2remote.ps1 / TMD700_Head_Top) and photograph each
# result with the focus locked.  -List file: name <tab> x,y,w,h <tab> frame <tab> frame ...
param([string]$Log, [string]$Inbox, [string]$OutDir, [int]$Group = 0, [string]$List, [string]$L1To = 'F', [string]$Edit = '',
      [string]$Crop = "580,790,1150,400", [string]$Match = "C920")
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Runtime.WindowsRuntime, System.Drawing
foreach ($n in 'Media.Capture.MediaCapture','Media.Capture.LowLagPhotoCapture','Media.Capture.CapturedPhoto') { $null = [Type]::GetType("Windows.$n, Windows.Media.Capture, ContentType=WindowsRuntime") }
$null = [Windows.Devices.Enumeration.DeviceInformation, Windows.Devices.Enumeration, ContentType=WindowsRuntime]
$null = [Windows.Media.MediaProperties.ImageEncodingProperties, Windows.Media.MediaProperties, ContentType=WindowsRuntime]
$null = [Windows.Storage.Streams.DataReader, Windows.Storage.Streams, ContentType=WindowsRuntime]
$ext = [System.WindowsRuntimeSystemExtensions].GetMethods() | Where-Object { $_.Name -eq 'AsTask' -and $_.GetParameters().Count -eq 1 }
$opM = $ext | Where-Object { $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncOperation`1' } | Select-Object -First 1
$acM = $ext | Where-Object { $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncAction' } | Select-Object -First 1
function Wait-Op($op, [Type]$t) { $k = $opM.MakeGenericMethod($t).Invoke($null, @($op)); $null = $k.Wait(-1); $k.Result }
function Wait-Act($op) { $null = $acM.Invoke($null, @($op)).Wait(-1) }

function Read-New { $fs = New-Object IO.FileStream($Log, 'Open', 'Read', 'ReadWrite'); $null = $fs.Seek($script:pos, 'Begin')
  $r = New-Object IO.StreamReader($fs); $s = $r.ReadToEnd(); $script:pos = $fs.Position; $r.Close(); $s }
function Send-Key([string]$code) {           # returns after the deck's new b frame (or timeout)
  $null = Read-New; [IO.File]::AppendAllText($Inbox, "KEY $code`n"); $buf = ''
  $sw = [Diagnostics.Stopwatch]::StartNew(); $hit = 0
  while ($sw.ElapsedMilliseconds -lt 1500) { Start-Sleep -Milliseconds 20; $buf += Read-New
    if (-not $hit -and $buf -match 'BODY: (b[0-9A-Z]{7}|21)\s*\r?\n') { $hit = $sw.ElapsedMilliseconds }
    if ($hit -and $sw.ElapsedMilliseconds - $hit -gt 80) { break } }
  $m = [regex]::Matches($buf, 'BODY: (b[0-9A-Z]{7})\s*\r?\n'); if (-not $m.Count) { throw "no menu position after key $code : $buf" }
  $script:b = $m[$m.Count - 1].Groups[1].Value
  $script:c = ([regex]::Matches($buf, 'BODY: ([cpz][^\r\n]*)') | ForEach-Object { $_.Groups[1].Value.TrimEnd() }) -join ' / ' }
function Focus { [int]$b.Substring(5, 1) }
function Press-OK { if ((Focus) -ge 2) { throw "refusing OK at item level ($b)" }; Send-Key '8C' }
function Shoot {
  Start-Sleep -Milliseconds 350
  $cap = Wait-Op ($llp.CaptureAsync()) ([Windows.Media.Capture.CapturedPhoto])
  $rd = New-Object Windows.Storage.Streams.DataReader($cap.Frame.GetInputStreamAt(0)); $n = Wait-Op ($rd.LoadAsync([uint32]$cap.Frame.Size)) ([uint32])
  $by = New-Object byte[] $n; $rd.ReadBytes($by); $rd.Dispose()
  $ms = New-Object IO.MemoryStream(, $by); $img = [Drawing.Bitmap]::FromStream($ms); $img.RotateFlip('Rotate180FlipNone')
  $k = $Crop -split ',' | ForEach-Object { [int]$_ }
  $o = $img.Clone((New-Object Drawing.Rectangle($k[0], $k[1], $k[2], $k[3])), $img.PixelFormat); $img.Dispose()
  $o.Save("$OutDir\$b.jpg", [Drawing.Imaging.ImageFormat]::Jpeg); $o.Dispose()
  Add-Content "$OutDir\index.txt" "$b`t$c"; "$b`t$c" }
function Open-Item {                         # look at the edit screen, back out, verify nothing changed
  $b0 = $b; $c0 = $c; Send-Key '8C'; Shoot
  if (@(3, 5) -contains (Focus)) { Send-Key '88' } else { Send-Key '87' }     # text editors: 87 = BACK, 88 = DEL
  if ($b -ne $b0 -or $c -ne $c0) { throw "after BACK from ${b0}: now $b [$c], was [$c0]" } }
function Walk-Items { $first = $b; do { if (-not $Edit) { Shoot } elseif ($b -match $Edit) { Open-Item }; Send-Key '89' } while ($b -ne $first) }

$null = New-Item -ItemType Directory -Force $OutDir
$dev = Wait-Op ([Windows.Devices.Enumeration.DeviceInformation]::FindAllAsync([Windows.Devices.Enumeration.DeviceClass]::VideoCapture)) ([Windows.Devices.Enumeration.DeviceInformationCollection]) | Where-Object { $_.Name -match $Match } | Select-Object -First 1
$set = New-Object Windows.Media.Capture.MediaCaptureInitializationSettings; $set.VideoDeviceId = $dev.Id; $set.StreamingCaptureMode = 'Video'
$mc = New-Object Windows.Media.Capture.MediaCapture; Wait-Act ($mc.InitializeAsync($set))
try {
  $ph = [Windows.Media.Capture.MediaStreamType]::Photo
  $best = $mc.VideoDeviceController.GetAvailableMediaStreamProperties($ph) | Where-Object { $_.Width } | Sort-Object { $_.Width * $_.Height } -Descending | Select-Object -First 1
  Wait-Act ($mc.VideoDeviceController.SetMediaStreamPropertiesAsync($ph, $best))
  $llp = Wait-Op ($mc.PrepareLowLagPhotoCaptureAsync([Windows.Media.MediaProperties.ImageEncodingProperties]::CreateJpeg())) ([Windows.Media.Capture.LowLagPhotoCapture])
  Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition @'
using System; using System.Drawing; using System.Drawing.Imaging; using System.IO; using System.Runtime.InteropServices;
public static class Ic {
  public static byte[] Gray(byte[] jpg, int x, int y, int w, int h) { using (var ms = new MemoryStream(jpg)) using (var b = new Bitmap(ms)) { b.RotateFlip(RotateFlipType.Rotate180FlipNone);
    var d = b.LockBits(new Rectangle(x, y, w, h), ImageLockMode.ReadOnly, PixelFormat.Format24bppRgb); var r = new byte[w * h]; var row = new byte[w * 3];
    for (int j = 0; j < h; j++) { Marshal.Copy(new IntPtr(d.Scan0.ToInt64() + (long)j * d.Stride), row, 0, w * 3); for (int i = 0; i < w; i++) r[j * w + i] = (byte)((row[i * 3 + 1] + row[i * 3 + 2]) / 2); }
    b.UnlockBits(d); return r; } }
  public static double Sharp(byte[] g, int w, int h) { double s = 0; for (int j = 1; j < h - 1; j++) for (int i = 1; i < w - 1; i++) { int a = g[j * w + i + 1] - g[j * w + i - 1], b = g[(j + 1) * w + i] - g[(j - 1) * w + i]; s += a * a + b * b; } return s / (w * h); }
  public static void Save(int[] acc, int n, int w, int h, string f) { using (var b = new Bitmap(w, h)) { for (int j = 0; j < h; j++) for (int i = 0; i < w; i++) { int v = acc[j * w + i] / n; b.SetPixel(i, j, Color.FromArgb(v, v, v)); } b.Save(f, ImageFormat.Png); } } }
'@
  $k = $Crop -split ',' | ForEach-Object { [int]$_ }
  function Grab { $cap = Wait-Op ($llp.CaptureAsync()) ([Windows.Media.Capture.CapturedPhoto]); $rd = New-Object Windows.Storage.Streams.DataReader($cap.Frame.GetInputStreamAt(0)); $n = Wait-Op ($rd.LoadAsync([uint32]$cap.Frame.Size)) ([uint32]); $by = New-Object byte[] $n; $rd.ReadBytes($by); $rd.Dispose(); , [Ic]::Gray($by, $k[0], $k[1], $k[2], $k[3]) }
  $f = $mc.VideoDeviceController.Focus; $null = $f.TrySetAuto($false); $null = $f.TrySetValue(20); Start-Sleep -Milliseconds 1500; $null = Grab
  foreach ($ln in [IO.File]::ReadAllLines($List)) {        # name <tab> x,y,w,h <tab> frame <tab> frame ...
    $p = $ln.Split("`t"); if ($p.Count -lt 3) { continue }; $k = $p[1] -split ',' | ForEach-Object { [int]$_ }
    foreach ($fr in $p[2..($p.Count - 1)]) { [IO.File]::AppendAllText($Inbox, "SHOW $fr`n"); Start-Sleep -Milliseconds 150 }
    Start-Sleep -Milliseconds 700; $null = Grab; $g = Grab; $acc = New-Object 'int[]' $g.Length; for ($i = 0; $i -lt $g.Length; $i++) { $acc[$i] = $g[$i] }
    [Ic]::Save($acc, 1, $k[2], $k[3], "$OutDir\$($p[0]).png"); $p[0] }
} finally { $mc.Dispose() }
