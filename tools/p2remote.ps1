# Load a P2 binary to RAM and stay attached: log its serial output, relay commands to the P2.
# One process owns the port for the whole session, because reopening it can reset the P2.
#   Host : p2remote.ps1 -Port COM3 -Binary x.binary -Log x.log -Inbox x.cmd
#   Send : append a line (ON, OFF, UP, DN, KEY 8C, KNOB C1 10) to the inbox file; QUIT ends.
param([string]$Port = 'COM3', [string]$Binary, [string]$Log, [string]$Inbox, [int]$Baud = 2000000)
$ErrorActionPreference = 'Stop'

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
$out = New-Object IO.StreamWriter((New-Object IO.FileStream($Log, 'Create', 'Write', 'ReadWrite')))
$out.AutoFlush = $true
try {
  $p.DtrEnable = $true; Start-Sleep -Milliseconds 10; $p.DtrEnable = $false
  Start-Sleep -Milliseconds 30
  $p.DiscardInBuffer()
  $p.Write("> Prop_Chk 0 0 0 0`r"); Start-Sleep -Milliseconds 100
  $r = $p.ReadExisting()
  if ($r -notmatch 'Prop_Ver') { $out.WriteLine("HOST no Propeller 2 on $Port"); exit 1 }

  $sb = New-Object Text.StringBuilder '> Prop_Txt 0 0 0 0 '
  for ($i = 0; $i -lt $b64.Length; $i += 96) {            # each "> " lets the ROM re-tune its baud
    [void]$sb.Append('> ').Append($b64.Substring($i, [Math]::Min(96, $b64.Length - $i))).Append(' ')
  }
  $p.Write($sb.Append('?').ToString())
  $rx = ''; $sw = [Diagnostics.Stopwatch]::StartNew()
  while ($sw.ElapsedMilliseconds -lt 3000 -and $rx -notmatch '[.!]') { $rx += $p.ReadExisting(); Start-Sleep -Milliseconds 5 }
  if ($rx -notmatch '^\s*\.') { $out.WriteLine("HOST load failed, reply [$rx]"); exit 1 }
  $out.WriteLine("HOST loaded $($img.Length) bytes, checksum ok")
  $out.Write($rx.Substring($rx.IndexOf('.') + 1))

  [IO.File]::WriteAllText($Inbox, ''); $done = 0
  while ($true) {
    $s = $p.ReadExisting(); if ($s) { $out.Write($s) }
    $lines = @(Get-Content $Inbox -ErrorAction SilentlyContinue)
    while ($done -lt $lines.Count) {
      $c = $lines[$done].Trim(); $done++
      if ($c -eq 'QUIT') { $out.WriteLine('HOST quit'); return }
      $p.Write($c + "`r")
    }
    Start-Sleep -Milliseconds 20
  }
} finally { $p.Close(); $out.Close() }
