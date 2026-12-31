param([string]$OutDir, [string]$Name = 'demo.mp4', [int]$Seconds = 40, [int]$Focus = 20, [string]$Match = 'C920')
# Record silent video from the webcam with the focus locked (Windows camera API, nothing to install).
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Runtime.WindowsRuntime
$null = [Windows.Media.Capture.MediaCapture, Windows.Media.Capture, ContentType=WindowsRuntime]
$null = [Windows.Devices.Enumeration.DeviceInformation, Windows.Devices.Enumeration, ContentType=WindowsRuntime]
$null = [Windows.Storage.StorageFolder, Windows.Storage, ContentType=WindowsRuntime]
$null = [Windows.Media.MediaProperties.MediaEncodingProfile, Windows.Media.MediaProperties, ContentType=WindowsRuntime]
$ext = [System.WindowsRuntimeSystemExtensions].GetMethods() | Where-Object { $_.Name -eq 'AsTask' -and $_.GetParameters().Count -eq 1 }
$opM = $ext | Where-Object { $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncOperation`1' } | Select-Object -First 1
$acM = $ext | Where-Object { $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncAction' } | Select-Object -First 1
function Wait-Op($op, [Type]$t) { $k = $opM.MakeGenericMethod($t).Invoke($null, @($op)); $null = $k.Wait(-1); $k.Result }
function Wait-Act($op) { $null = $acM.Invoke($null, @($op)).Wait(-1) }
$dev = Wait-Op ([Windows.Devices.Enumeration.DeviceInformation]::FindAllAsync([Windows.Devices.Enumeration.DeviceClass]::VideoCapture)) ([Windows.Devices.Enumeration.DeviceInformationCollection]) | Where-Object { $_.Name -match $Match } | Select-Object -First 1
$set = New-Object Windows.Media.Capture.MediaCaptureInitializationSettings; $set.VideoDeviceId = $dev.Id; $set.StreamingCaptureMode = 'Video'
$mc = New-Object Windows.Media.Capture.MediaCapture; Wait-Act ($mc.InitializeAsync($set))
try {
  $ctl = $mc.VideoDeviceController
  foreach ($st in [Windows.Media.Capture.MediaStreamType]::VideoRecord, [Windows.Media.Capture.MediaStreamType]::VideoPreview) {
    try {
      $best = $ctl.GetAvailableMediaStreamProperties($st) | Where-Object { $_.Width -eq 1920 -and $_.Height -eq 1080 -and $_.FrameRate.Numerator / $_.FrameRate.Denominator -ge 24 } | Select-Object -First 1
      if ($best) { Wait-Act ($ctl.SetMediaStreamPropertiesAsync($st, $best)); "$st $($best.Subtype) $($best.Width)x$($best.Height) $([math]::Round($best.FrameRate.Numerator / $best.FrameRate.Denominator)) fps"; break }
    } catch { "$st not settable" } }
  $null = $ctl.Focus.TrySetAuto($false); $null = $ctl.Focus.TrySetValue($Focus)
  $folder = Wait-Op ([Windows.Storage.StorageFolder]::GetFolderFromPathAsync($OutDir)) ([Windows.Storage.StorageFolder])
  $file = Wait-Op ($folder.CreateFileAsync($Name, [Windows.Storage.CreationCollisionOption]::ReplaceExisting)) ([Windows.Storage.StorageFile])
  $prof = [Windows.Media.MediaProperties.MediaEncodingProfile]::CreateMp4([Windows.Media.MediaProperties.VideoEncodingQuality]::HD1080p)
  $prof.Audio = $null; $prof.Video.Bitrate = 16000000
  Wait-Act ($mc.StartRecordToStorageFileAsync($prof, $file)); Start-Sleep -Seconds $Seconds; Wait-Act ($mc.StopRecordAsync())
  "saved $($file.Path) $((Get-Item $file.Path).Length) bytes"
} finally { $mc.Dispose() }
