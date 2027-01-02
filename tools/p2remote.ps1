# Load a P2 binary to RAM and stay attached: log its serial output, relay commands to the P2.
# One process owns the port for the whole session, because reopening it can reset the P2.
#   Host : p2remote.ps1 -Port COM3 -Binary x.binary -Log x.log -Inbox x.cmd
#   Send : append a line (ON, OFF, UP, DN, KEY 8C, KNOB C1 10) to the inbox file; QUIT ends.
param([string]$Port = 'COM3', [string]$Binary, [string]$Log, [string]$Inbox, [int]$Baud = 2000000, [switch]$Keep)
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\p2load.ps1"

$out = New-Object IO.StreamWriter((New-Object IO.FileStream($Log, 'Create', 'Write', 'ReadWrite')))
$out.AutoFlush = $true
try { $p = Connect-P2 $Port $Binary $Baud -Keep:$Keep } catch { $out.WriteLine("HOST $_"); $out.Close(); exit 1 }
$in = $null
try {
  $out.WriteLine($(if ($Keep) { 'HOST attached to the running program' } else { "HOST loaded $script:P2Bytes bytes, checksum ok" }))
  $out.Write($script:P2First)
  [IO.File]::WriteAllText($Inbox, '')
  $in = New-Object IO.StreamReader((New-Object IO.FileStream($Inbox, 'Open', 'Read', 'ReadWrite')))
  $part = ''
  while ($true) {
    $s = $p.ReadExisting(); if ($s) { $out.Write($s) }
    $part += $in.ReadToEnd()
    while (($n = $part.IndexOf("`n")) -ge 0) {
      $c = $part.Substring(0, $n).TrimEnd("`r"); $part = $part.Substring($n + 1)
      if ($c -eq 'QUIT') { $out.WriteLine('HOST quit'); return }
      if ($c) { $p.Write($c + "`r") }
    }
    Start-Sleep -Milliseconds 20
  }
} finally { $p.Close(); if ($in) { $in.Close() }; $out.Close() }
