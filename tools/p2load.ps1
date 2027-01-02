# Dot-source this: Connect-P2 loads a binary into the P2's RAM over the ROM loader (no flash) and
# returns the open serial port; whatever the program already sent is in $script:P2First.
function Connect-P2([string]$Port, [string]$Binary, [int]$Baud = 2000000, [switch]$Keep) {
  # -Keep: no load and no reset, attach to the program that is running
  if ($Keep) {
    $p = New-Object System.IO.Ports.SerialPort $Port, $Baud, 'None', 8, 'One'
    $p.ReadBufferSize = 262144; $p.WriteBufferSize = 65536; $p.DtrEnable = $false; $p.RtsEnable = $false
    $p.Open(); $script:P2First = ''; $script:P2Bytes = 0
    return $p
  }
  # image as longs, plus a checksum long that makes the total equal "Prop"
  $img = [IO.File]::ReadAllBytes($Binary)
  $pad = (4 - $img.Length % 4) % 4
  if ($pad) { $img += New-Object byte[] $pad }
  [long]$sum = 0
  for ($i = 0; $i -lt $img.Length; $i += 4) { $sum = ($sum + [BitConverter]::ToUInt32($img, $i)) -band 0xFFFFFFFFL }
  $chk = (0x706F7250L - $sum) -band 0xFFFFFFFFL
  $b64 = [Convert]::ToBase64String([byte[]]($img + [BitConverter]::GetBytes([uint32]$chk)))

  $p = New-Object System.IO.Ports.SerialPort $Port, $Baud, 'None', 8, 'One'
  $p.ReadBufferSize = 262144; $p.WriteBufferSize = 65536
  $p.Open()
  try {
    $p.DtrEnable = $true; Start-Sleep -Milliseconds 10; $p.DtrEnable = $false
    Start-Sleep -Milliseconds 30
    $p.DiscardInBuffer()
    $p.Write("> Prop_Chk 0 0 0 0`r"); Start-Sleep -Milliseconds 100
    if ($p.ReadExisting() -notmatch 'Prop_Ver') { throw "no Propeller 2 on $Port" }

    $sb = New-Object Text.StringBuilder '> Prop_Txt 0 0 0 0 '
    for ($i = 0; $i -lt $b64.Length; $i += 96) {          # each "> " lets the ROM re-tune its baud
      [void]$sb.Append('> ').Append($b64.Substring($i, [Math]::Min(96, $b64.Length - $i))).Append(' ')
    }
    $p.Write($sb.Append('?').ToString())
    $rx = ''; $sw = [Diagnostics.Stopwatch]::StartNew()
    while ($sw.ElapsedMilliseconds -lt 3000 -and $rx -notmatch '[.!]') { $rx += $p.ReadExisting(); Start-Sleep -Milliseconds 5 }
    if ($rx -notmatch '^\s*\.') { throw "load failed, reply [$rx]" }
    $script:P2First = $rx.Substring($rx.IndexOf('.') + 1)
    $script:P2Bytes = $img.Length
    return $p
  } catch { $p.Close(); throw }
}
