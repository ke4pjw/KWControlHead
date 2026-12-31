param(
  [string]$OutDir,
  [string]$Name = "frame.jpg",
  [string]$Match = "C920",
  [int]$WarmupMs = 4000,
  [int]$Exposure = 1,                                     # -11 (dark) .. -2 locks the exposure; 1 = auto
  [int]$Focus = -1,                                      # 0-250 locks the focus (20 = sharp on the bench); -1 = auto
  [switch]$Rotate180,
  [string]$Crop = "",                                   # "x,y,w,h" in the (rotated) image
  [switch]$List
)
# Grab one JPEG from a webcam via WinRT MediaCapture (no extra software needed).
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Runtime.WindowsRuntime
$null = [Windows.Media.Capture.MediaCapture, Windows.Media.Capture, ContentType=WindowsRuntime]
$null = [Windows.Media.Capture.MediaCaptureInitializationSettings, Windows.Media.Capture, ContentType=WindowsRuntime]
$null = [Windows.Devices.Enumeration.DeviceInformation, Windows.Devices.Enumeration, ContentType=WindowsRuntime]
$null = [Windows.Storage.StorageFolder, Windows.Storage, ContentType=WindowsRuntime]
$null = [Windows.Media.MediaProperties.ImageEncodingProperties, Windows.Media.MediaProperties, ContentType=WindowsRuntime]

$ext = [System.WindowsRuntimeSystemExtensions].GetMethods() | Where-Object { $_.Name -eq 'AsTask' -and $_.GetParameters().Count -eq 1 }
$asTaskOp  = $ext | Where-Object { $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncOperation`1' } | Select-Object -First 1
$asTaskAct = $ext | Where-Object { $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncAction' } | Select-Object -First 1
function Wait-Op($op, [Type]$t) { $task = $asTaskOp.MakeGenericMethod($t).Invoke($null, @($op)); $task.Wait(-1) | Out-Null; $task.Result }
function Wait-Act($op) { $task = $asTaskAct.Invoke($null, @($op)); $task.Wait(-1) | Out-Null }

$devs = Wait-Op ([Windows.Devices.Enumeration.DeviceInformation]::FindAllAsync([Windows.Devices.Enumeration.DeviceClass]::VideoCapture)) ([Windows.Devices.Enumeration.DeviceInformationCollection])
if ($List) { $devs | ForEach-Object { $_.Name }; return }
$dev = $devs | Where-Object { $_.Name -match $Match } | Select-Object -First 1
if (-not $dev) { throw "No camera matching '$Match'" }

$settings = New-Object Windows.Media.Capture.MediaCaptureInitializationSettings
$settings.VideoDeviceId = $dev.Id
$settings.StreamingCaptureMode = [Windows.Media.Capture.StreamingCaptureMode]::Video
$mc = New-Object Windows.Media.Capture.MediaCapture
Wait-Act ($mc.InitializeAsync($settings))
try {
  # pick the largest available resolution on the stream used for photos
  $ctl = $mc.VideoDeviceController
  foreach ($st in @([Windows.Media.Capture.MediaStreamType]::Photo, [Windows.Media.Capture.MediaStreamType]::VideoPreview)) {
    try {
      $best = $ctl.GetAvailableMediaStreamProperties($st) | Where-Object { $_.Width } | Sort-Object { $_.Width * $_.Height } -Descending | Select-Object -First 1
      if ($best) { Wait-Act ($ctl.SetMediaStreamPropertiesAsync($st, $best)); "stream $st -> $($best.Width)x$($best.Height) $($best.Subtype)"; break }
    } catch { "stream $st not settable: $($_.Exception.Message)" }
  }
  try {
    if ($Focus -ge 0) { $null = $ctl.Focus.TrySetAuto($false); "focus ${Focus}: $($ctl.Focus.TrySetValue($Focus))" }
    else { "autofocus: $($ctl.Focus.TrySetAuto($true))" }
  } catch { "focus: n/a" }
  try { if ($Exposure -le 0) { $null = $ctl.Exposure.TrySetAuto($false); "exposure ${Exposure}: $($ctl.Exposure.TrySetValue($Exposure))" } else { $null = $ctl.Exposure.TrySetAuto($true) } } catch { "exposure: n/a" }
  # Low-lag capture keeps the camera streaming, so auto-exposure and autofocus can settle
  $null = [Windows.Media.Capture.LowLagPhotoCapture, Windows.Media.Capture, ContentType=WindowsRuntime]
  $null = [Windows.Media.Capture.CapturedPhoto, Windows.Media.Capture, ContentType=WindowsRuntime]
  $llp = Wait-Op ($mc.PrepareLowLagPhotoCaptureAsync([Windows.Media.MediaProperties.ImageEncodingProperties]::CreateJpeg())) ([Windows.Media.Capture.LowLagPhotoCapture])
  Start-Sleep -Milliseconds $WarmupMs
  $cap = Wait-Op ($llp.CaptureAsync()) ([Windows.Media.Capture.CapturedPhoto])
  $path = Join-Path $OutDir $Name
  $null = [Windows.Storage.Streams.DataReader, Windows.Storage.Streams, ContentType=WindowsRuntime]
  $size = [uint32]$cap.Frame.Size
  $reader = New-Object Windows.Storage.Streams.DataReader($cap.Frame.GetInputStreamAt(0))
  $n = Wait-Op ($reader.LoadAsync($size)) ([uint32])
  $bytes = New-Object byte[] $n
  $reader.ReadBytes($bytes)
  $reader.Dispose()
  [System.IO.File]::WriteAllBytes($path, $bytes)
  if ($Rotate180 -or $Crop) {
    Add-Type -AssemblyName System.Drawing
    $ms = New-Object System.IO.MemoryStream(,$bytes)
    $img = [System.Drawing.Bitmap]::FromStream($ms)
    if ($Rotate180) { $img.RotateFlip([System.Drawing.RotateFlipType]::Rotate180FlipNone) }
    if ($Crop) {
      $c = $Crop -split ',' | ForEach-Object { [int]$_ }
      $rect = New-Object System.Drawing.Rectangle($c[0], $c[1], $c[2], $c[3])
      $cropped = $img.Clone($rect, $img.PixelFormat); $img.Dispose(); $img = $cropped
    }
    $jpg = [System.Drawing.Imaging.ImageCodecInfo]::GetImageEncoders() | Where-Object { $_.MimeType -eq 'image/jpeg' }
    $ep = New-Object System.Drawing.Imaging.EncoderParameters(1)
    $ep.Param[0] = New-Object System.Drawing.Imaging.EncoderParameter([System.Drawing.Imaging.Encoder]::Quality, [long]92)
    $img.Save($path, $jpg, $ep)
    "post: rotate180=$Rotate180 crop=$Crop -> $($img.Width)x$($img.Height)"
    $img.Dispose(); $ms.Dispose()
  }
  Wait-Act ($llp.FinishAsync())
  "saved $path  ($((Get-Item $path).Length) bytes)  camera: $($dev.Name)"
} finally {
  $mc.Dispose()
}
