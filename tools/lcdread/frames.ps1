param([string]$Video, [string]$Out, [double]$From = 0, [double]$Step = 1, [int]$Count = 40, [int]$Cols = 4, [int]$W = 400, [string]$Crop = '', [string]$Dir = '')
# Contact sheet of video frames (turned upright, cropped); with -Dir also saves each full-size crop.
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Runtime.WindowsRuntime, System.Drawing
$null = [Windows.Media.Editing.MediaComposition, Windows.Media.Editing, ContentType=WindowsRuntime]
$null = [Windows.Media.Editing.MediaClip, Windows.Media.Editing, ContentType=WindowsRuntime]
$null = [Windows.Storage.StorageFile, Windows.Storage, ContentType=WindowsRuntime]
$null = [Windows.Graphics.Imaging.ImageStream, Windows.Graphics.Imaging, ContentType=WindowsRuntime]
$null = [Windows.Storage.Streams.DataReader, Windows.Storage.Streams, ContentType=WindowsRuntime]
$ext = [System.WindowsRuntimeSystemExtensions].GetMethods() | Where-Object { $_.Name -eq 'AsTask' -and $_.GetParameters().Count -eq 1 }
$opM = $ext | Where-Object { $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncOperation`1' } | Select-Object -First 1
function Wait-Op($op, [Type]$t) { $k = $opM.MakeGenericMethod($t).Invoke($null, @($op)); $null = $k.Wait(-1); $k.Result }
$file = Wait-Op ([Windows.Storage.StorageFile]::GetFileFromPathAsync($Video)) ([Windows.Storage.StorageFile])
$clip = Wait-Op ([Windows.Media.Editing.MediaClip]::CreateFromFileAsync($file)) ([Windows.Media.Editing.MediaClip])
$comp = New-Object Windows.Media.Editing.MediaComposition; $null = [Collections.Generic.ICollection[Windows.Media.Editing.MediaClip]].GetMethod('Add').Invoke($comp.Clips, @($clip))
$sheet = $null
for ($i = 0; $i -lt $Count; $i++) {
  $t = $From + $i * $Step; if ($t -ge $comp.Duration.TotalSeconds) { break }
  $s = Wait-Op ($comp.GetThumbnailAsync([TimeSpan]::FromSeconds($t), 1920, 1080, [Windows.Media.Editing.VideoFramePrecision]::NearestFrame)) ([Windows.Graphics.Imaging.ImageStream])
  $rd = New-Object Windows.Storage.Streams.DataReader($s.GetInputStreamAt(0)); $n = Wait-Op ($rd.LoadAsync([uint32]$s.Size)) ([uint32]); $by = New-Object byte[] $n; $rd.ReadBytes($by); $rd.Dispose()
  $img = [Drawing.Bitmap]::FromStream((New-Object IO.MemoryStream(, $by))); $img.RotateFlip('Rotate180FlipNone')
  $c = if ($Crop) { $k = $Crop -split ',' | ForEach-Object { [int]$_ }; New-Object Drawing.Rectangle $k[0], $k[1], $k[2], $k[3] } else { New-Object Drawing.Rectangle 0, 0, $img.Width, $img.Height }
  $h = [int]($W * $c.Height / $c.Width)
  if (-not $sheet) { $sheet = New-Object Drawing.Bitmap ($Cols * ($W + 6)), ([int][math]::Ceiling($Count / $Cols) * ($h + 6)); $g = [Drawing.Graphics]::FromImage($sheet); $g.Clear('Black'); $g.InterpolationMode = 'HighQualityBicubic'; $ft = New-Object Drawing.Font 'Consolas', 11 }
  $x = ($i % $Cols) * ($W + 6); $y = [math]::Floor($i / $Cols) * ($h + 6)
  $g.DrawImage($img, (New-Object Drawing.Rectangle $x, $y, $W, $h), $c, 'Pixel'); $g.DrawString(('{0:F2}' -f $t), $ft, [Drawing.Brushes]::Red, $x + 2, $y + 1)
  if ($Dir) { $null = New-Item -ItemType Directory -Force $Dir; $o = $img.Clone($c, 'Format24bppRgb'); $o.Save(('{0}\f{1:D3}.png' -f $Dir, $i)); $o.Dispose() }
  $img.Dispose() }
$sheet.Save($Out, [Drawing.Imaging.ImageFormat]::Png); "duration $([math]::Round($comp.Duration.TotalSeconds, 1)) s"
