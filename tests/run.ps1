# Regression tests of the TM-D700 replacement head.
#
#   tests\run.ps1                    screen tests: needs the P2 on USB, not the radio
#   tests\run.ps1 -Radio             also the tests with the radio connected and powered (radio.txt); the
#                                    radio must be on the main screen settings listed there
#   tests\run.ps1 -RadioOnly         just those
#   tests\run.ps1 -Match visual      only the tests whose name matches
#   tests\run.ps1 -Update            accept the present screens as good: rewrites golden\*.txt and the
#                                    contact sheets golden\*.png (look at them before committing)
#   -Binary x.binary                 test this build instead of compiling the sources
#   -Keep                            test the program running in the P2: no load, no reset
#
# Every test feeds recorded deck frames to a hidden copy of the screen code in the P2 and compares
# the checksum of the picture in both blink phases and the layout of the touch keys.  Pictures of
# failed tests go to tests\out\.  Exit code = number of failed tests.
param([string]$Port = 'COM3', [string]$Match = '.', [switch]$Update, [switch]$Radio, [switch]$RadioOnly, [string]$Binary, [switch]$Keep,
      [string]$SpinTools = 'C:\spin-tools')
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot
. "$root\tools\p2load.ps1"
Add-Type -AssemblyName System.Drawing
$outDir = "$PSScriptRoot\out"; $gold = "$PSScriptRoot\golden"
$null = New-Item -ItemType Directory -Force $outDir, $gold

function Build {
  $bin = "$outDir\head"
  if (Test-Path "$bin.binary") { [IO.File]::Delete("$bin.binary") }
  Push-Location $root
  $msg = & "$SpinTools\spinc.exe" --no-warn-unused-methods -b -L "$SpinTools\library\spin2" -o $bin TMD700_Head_Top.spin2
  Pop-Location
  if (-not (Test-Path "$bin.binary")) { $msg | Out-Host; throw 'build failed' }
  "$bin.binary"
}

# test files -> list of @{ file; name; frames }, "+name" replaced by that test's frames
function Read-Cases([string]$file) {
  $all = @{}; $list = New-Object Collections.ArrayList; $cur = $null
  foreach ($l in [IO.File]::ReadAllLines("$PSScriptRoot\$file.txt")) {
    if ($l -match '^\[(\S+)\]\s*$') {
      $cur = @{ file = $file; name = $Matches[1]; frames = New-Object Collections.ArrayList }
      if ($all.ContainsKey($cur.name)) { throw "$file.txt: two tests named $($cur.name)" }
      $all[$cur.name] = $cur; $null = $list.Add($cur)
    }
    elseif ($l -match '^\+(\S+)') {
      if (-not $all.ContainsKey($Matches[1])) { throw "$file.txt: +$($Matches[1]) is not defined above" }
      $cur.frames.AddRange($all[$Matches[1]].frames)
    }
    elseif ($l -match '^  (.+)$') { $null = $cur.frames.Add($Matches[1]) }
    elseif ($l -and $l[0] -ne '#') { throw "$file.txt: cannot read: $l" }
  }
  , $list
}

$script:rx = New-Object Text.StringBuilder
function Pump { $s = $p.ReadExisting(); if ($s) { $null = $rx.Append($s); if ($script:radioLog) { $script:radioLog.Write($s) } } else { Start-Sleep -Milliseconds 1 } }

# Send TNEW, the frames and TDRAW.  The P2 answers each frame with "." and has a 512-byte buffer.
function Run-Case($c) {
  $null = $rx.Clear(); $p.Write("TNEW`r"); $sent = New-Object Collections.Queue; $open = 5; $acked = 0
  $sw = [Diagnostics.Stopwatch]::StartNew()
  $lines = @($c.frames | ForEach-Object { if ($_ -match '^touch \d{3} \d{3}$') { "TTOUCH $($_.Substring(6))`r" } else { "TFEED $_`r" } }) + "TDRAW $($c.name)`r"
  foreach ($l in $lines) {
    while ($open + $l.Length -gt 380) {
      Pump; if ($sw.ElapsedMilliseconds -gt 5000) { return $null }
      $n = ([regex]::Matches($rx.ToString(), '(?m)^\.+|(?<=\.)\.+') | ForEach-Object { $_.Length } | Measure-Object -Sum).Sum
      while ($acked -lt $n -and $sent.Count) { $open -= $sent.Dequeue(); $acked++ }
    }
    $p.Write($l); $open += $l.Length; $sent.Enqueue($l.Length)
  }
  while ($sw.ElapsedMilliseconds -lt 5000) {
    if ($rx.ToString() -match "TEST $([regex]::Escape($c.name)) (\w{8}) (\w{8}) (\w{8}) (\w*)\r\n") { return "$($Matches[1]) $($Matches[2]) $($Matches[3]) $($Matches[4])" }
    Pump
  }
}

# Picture of the test just run, blink phase 0 or 1
function Get-Picture([int]$phase) {
  for ($try = 0; $try -lt 3; $try++) {
    $null = $rx.Clear(); $p.Write("TDUMP $phase`r"); $sw = [Diagnostics.Stopwatch]::StartNew()
    while ($rx.ToString() -notmatch 'FB END (\d+)\r\n' -and $sw.ElapsedMilliseconds -lt 4000) { Pump }
    $want = [regex]::Match($rx.ToString(), 'FB END (\d+)').Groups[1].Value
    $rows = [regex]::Matches($rx.ToString(), 'FB (\d+) ([0-9A-F]{120})\r')
    if ("$($rows.Count)" -eq $want) { break }
  }
  $bmp = New-Object Drawing.Bitmap 480, 320, ([Drawing.Imaging.PixelFormat]::Format1bppIndexed)
  $pal = $bmp.Palette; $pal.Entries[0] = [Drawing.Color]::FromArgb(255, 170, 0); $pal.Entries[1] = [Drawing.Color]::FromArgb(30, 20, 0); $bmp.Palette = $pal
  foreach ($m in $rows) {
    $r = New-Object byte[] 60
    for ($i = 0; $i -lt 60; $i++) { $r[$i] = [Convert]::ToByte($m.Groups[2].Value.Substring($i * 2, 2), 16) }
    $d = $bmp.LockBits((New-Object Drawing.Rectangle 0, ([int]$m.Groups[1].Value), 480, 1), 'WriteOnly', 'Format1bppIndexed')
    [Runtime.InteropServices.Marshal]::Copy($r, 0, $d.Scan0, 60); $bmp.UnlockBits($d)
  }
  $bmp
}

# The same with the twin-meter skin: "x y runs" lines, a run = 2 hex digits count, 4 digits RGB565.
# Pages other than the main screen: first their one-colour picture as above, then the keys over it
function Get-SkinPicture([int]$phase) {
  for ($try = 0; $try -lt 3; $try++) {                         # the PC loses a row now and then
    $null = $rx.Clear(); $p.Write("TSDUMP $phase`r"); $sw = [Diagnostics.Stopwatch]::StartNew()
    while ($rx.ToString() -notmatch 'SK END \d+\r\n' -and $sw.ElapsedMilliseconds -lt 20000) { Pump }
    $s = $rx.ToString(); $want = [regex]::Match($s, 'SK END (\d+)').Groups[1].Value
    $rows = [regex]::Matches($s, 'FB (\d+) ([0-9A-F]{120})\r'); $fb = [regex]::Match($s, 'FB END (\d+)').Groups[1].Value
    if ("$([regex]::Matches($s, 'SK \d+ \d+ (?:[0-9A-F]{6})+\r').Count)" -eq $want -and (-not $fb -or "$($rows.Count)" -eq $fb)) { break }
  }
  $bmp = New-Object Drawing.Bitmap 480, 320, ([Drawing.Imaging.PixelFormat]::Format16bppRgb565)
  $g = [Drawing.Graphics]::FromImage($bmp); $g.Clear([Drawing.Color]::FromArgb(24, 24, 32)); $g.Dispose()      # C_PANEL
  $ink = [BitConverter]::ToInt16([BitConverter]::GetBytes([uint16]0xFD87), 0); $panel = [int16]0x18C4      # C_AMBER
  foreach ($m in $rows) {
    $r = New-Object int16[] 480
    for ($i = 0; $i -lt 60; $i++) { $v = [Convert]::ToByte($m.Groups[2].Value.Substring($i * 2, 2), 16); for ($k = 0; $k -lt 8; $k++) { $r[$i * 8 + $k] = if ($v -band (128 -shr $k)) { $ink } else { $panel } } }
    $d = $bmp.LockBits((New-Object Drawing.Rectangle 0, ([int]$m.Groups[1].Value), 480, 1), 'WriteOnly', 'Format16bppRgb565')
    [Runtime.InteropServices.Marshal]::Copy($r, 0, $d.Scan0, 480); $bmp.UnlockBits($d)
  }
  foreach ($m in [regex]::Matches($rx.ToString(), 'SK (\d+) (\d+) ((?:[0-9A-Fa-f]{6})+)\r')) {
    $r = New-Object Collections.Generic.List[int16]; $s = $m.Groups[3].Value
    for ($i = 0; $i -lt $s.Length; $i += 6) {
      $v = [Convert]::ToInt16($s.Substring($i + 2, 4), 16)
      for ($n = [Convert]::ToInt32($s.Substring($i, 2), 16); $n -gt 0; $n--) { $r.Add($v) }
    }
    $d = $bmp.LockBits((New-Object Drawing.Rectangle ([int]$m.Groups[1].Value), ([int]$m.Groups[2].Value), $r.Count, 1), 'WriteOnly', 'Format16bppRgb565')
    [Runtime.InteropServices.Marshal]::Copy($r.ToArray(), 0, $d.Scan0, $r.Count); $bmp.UnlockBits($d)
  }
  $bmp
}

function Run-Skin([string]$name) {
  $null = $rx.Clear(); $p.Write("TSKIN $name`r"); $sw = [Diagnostics.Stopwatch]::StartNew()
  while ($sw.ElapsedMilliseconds -lt 5000) {
    if ($rx.ToString() -match "TSKIN $([regex]::Escape($name)) (\w{8}) (\w{8})\r\n") { return "$($Matches[1]) $($Matches[2])" }
    Pump
  }
}

# Every station icon as the P2 unpacks it against the same done here
Add-Type -TypeDefinition @'
public static class Icons {
  public static uint Sum(byte[] m, int at) {                   // format: see Pack() in tools/skin_twin.ps1
    var x = new int[1024]; uint h = 0; int q = (at + 32) * 2, last = 16, i = 0;
    while (i < 1024) {
      int v = Half(m, q++), n = 1;
      if (v == last) { int e; do { e = Half(m, q++); n += e; } while (e == 15); }
      last = v;
      for (; n > 0; n--, i++) { x[i] = v ^ (i < 32 ? 0 : x[i - 32]); int a = at + 2 * x[i]; h = unchecked(((h << 5 | h >> 27) ^ (uint)(m[a] | m[a + 1] << 8)) + 0x9E3779B9); }
    }
    return h; }
  static int Half(byte[] m, int q) { return (q & 1) == 0 ? m[q >> 1] >> 4 : m[q >> 1] & 15; }
}
'@
function Test-Icons {
  $dat = [IO.File]::ReadAllBytes("$root\tmd700_skin_twin.dat")
  $base = [int]([regex]::Match([IO.File]::ReadAllText("$root\tmd700_skin.spin2"), 'P_ICON\s+= ([\d_]+)').Groups[1].Value -replace '_')
  $n = [BitConverter]::ToUInt16($dat, $base) / 2
  $null = $rx.Clear(); $p.Write("TICONS`r"); $sw = [Diagnostics.Stopwatch]::StartNew()
  while ($rx.ToString() -notmatch 'TICONS END\r\n' -and $sw.ElapsedMilliseconds -lt 5000) { Pump }
  $got = [regex]::Matches($rx.ToString(), 'TICON (\d+) (\w{8}) (\d+)\r'); $bad = @(); $us = 0
  foreach ($m in $got) { $i = [int]$m.Groups[1].Value; $us = [Math]::Max($us, [int]$m.Groups[3].Value)
    if ($m.Groups[2].Value -ne '{0:X8}' -f [Icons]::Sum($dat, $base + [BitConverter]::ToUInt16($dat, $base + 2 * $i))) { $bad += $i } }
  $script:iconTime = "$n icons, longest to unpack: $us us"
  if ($got.Count -ne $n) { "only $($got.Count) of $n" } elseif ($bad) { "wrong: $bad" }
}

# Contact sheet: small pictures with their names, at most 60 to a sheet
function Save-Sheets([string]$file, $pics) {
  Get-ChildItem $gold -Filter "$file-*.png" | ForEach-Object { [IO.File]::Delete($_.FullName) }
  $font = New-Object Drawing.Font 'Consolas', 9; $w = 240; $h = 160; $cols = 6
  for ($s = 0; $s -lt $pics.Count; $s += 60) {
    $part = @($pics[$s..([Math]::Min($s + 59, $pics.Count - 1))])
    $sheet = New-Object Drawing.Bitmap ($cols * ($w + 8)), ([int][Math]::Ceiling($part.Count / $cols) * ($h + 22))
    $g = [Drawing.Graphics]::FromImage($sheet); $g.Clear([Drawing.Color]::White); $g.InterpolationMode = 'HighQualityBicubic'
    for ($i = 0; $i -lt $part.Count; $i++) {
      $x = ($i % $cols) * ($w + 8); $y = [Math]::Floor($i / $cols) * ($h + 22)
      $g.DrawString($part[$i].name, $font, [Drawing.Brushes]::Black, $x, $y)
      $g.DrawImage($part[$i].pic, [int]$x, [int]($y + 16), $w, $h)
    }
    $sheet.Save("$gold\$file-$([int]($s / 60) + 1).png"); $g.Dispose(); $sheet.Dispose()
  }
}

if (-not $Binary -and -not $Keep) { $Binary = Build }
$p = Connect-P2 $Port $Binary -Keep:$Keep
$fail = 0; $total = 0; $clock = [Diagnostics.Stopwatch]::StartNew()
try {
  while (-not $Keep -and $clock.ElapsedMilliseconds -lt 5000 -and ($script:P2First + $rx.ToString()) -notmatch 'ready') { Pump }
  Start-Sleep -Milliseconds 200; $null = $p.ReadExisting()
  foreach ($file in 'screens', 'menus') {
    if ($RadioOnly) { break }
    $good = @{}; $gf = "$gold\$file.txt"
    if (Test-Path $gf) { foreach ($l in [IO.File]::ReadAllLines($gf)) { $n, $v = $l -split ' ', 2; $good[$n] = $v } }
    $pics = New-Object Collections.ArrayList; $new = New-Object Collections.ArrayList
    foreach ($c in (Read-Cases $file)) {
      if ($c.name -notmatch $Match) { if ($good[$c.name]) { $null = $new.Add("$($c.name) $($good[$c.name])") }; continue }
      $total++; $got = Run-Case $c
      if (-not $got) { $got = Run-Case $c }
      if (-not $got) { "FAIL $($c.name): no answer"; $fail++; continue }
      $null = $new.Add("$($c.name) $got")
      if ($Update) { $null = $pics.Add(@{ name = $c.name; pic = (Get-Picture 0) }) }
      elseif ($got -ne $good[$c.name]) {
        $fail++
        $a = $got -split ' '; $b = "$($good[$c.name])" -split ' '
        $why = if (-not $good[$c.name]) { 'no known good result' } else { (@('picture', 'picture (blink)', 'touch areas', 'touch keys') | Where-Object { $i = [array]::IndexOf(@('picture', 'picture (blink)', 'touch areas', 'touch keys'), $_); $a[$i] -ne $b[$i] }) -join ', ' }
        "FAIL $($c.name): $why"
        if ($fail -le 30) { (Get-Picture 0).Save("$outDir\$($c.name -replace "[^\w]", "_").png") }
      }
    }
    if ($Update) {
      [IO.File]::WriteAllLines($gf, [string[]]$new)
      if ($Match -eq '.') { Save-Sheets $file $pics }
    }
  }
  if (-not $RadioOnly) {                                       # twin-meter skin
    $good = @{}; $gf = "$gold\skin.txt"; $new = New-Object Collections.ArrayList; $pics = New-Object Collections.ArrayList
    if (Test-Path $gf) { foreach ($l in [IO.File]::ReadAllLines($gf)) { $n, $v = $l -split ' ', 2; $good[$n] = $v } }
    $cases = @{}; foreach ($c in (Read-Cases 'screens') + (Read-Cases 'menus')) { $cases[$c.name] = $c }
    foreach ($n in ([IO.File]::ReadAllLines("$PSScriptRoot\skin.txt") | Where-Object { $_ -match '^\w' })) {
      if (-not $cases.ContainsKey($n)) { throw "skin.txt: $n is not in screens.txt or menus.txt" }
      if ("skin_$n" -notmatch $Match) { if ($good[$n]) { $null = $new.Add("$n $($good[$n])") }; continue }
      $total++; $null = Run-Case $cases[$n]; $got = Run-Skin $n
      if (-not $got) { "FAIL skin_${n}: no answer"; $fail++; continue }
      $null = $new.Add("$n $got")
      if ($Update) { if ($Match -eq '.' -or $got -ne $good[$n]) { $pic = Get-SkinPicture 0; $pic.Save("$outDir\skin_$n.png"); $null = $pics.Add(@{ name = $n; pic = $pic }) } }
      elseif ($got -ne $good[$n]) {
        $fail++; "FAIL skin_${n}: $(if ($good[$n]) { 'picture' } else { 'no known good result' })"
        if ($fail -le 30) { (Get-SkinPicture 0).Save("$outDir\skin_$n.png") }
      }
    }
    if ('skin_icons' -match $Match) { $total++; if ($why = Test-Icons) { $fail++; "FAIL skin_icons: $why" }; $iconTime }
    if ($Update) { [IO.File]::WriteAllLines($gf, [string[]]$new); if ($Match -eq '.') { Save-Sheets 'skin' $pics } }
  }
  if (($Radio -or $RadioOnly) -and -not $Update) {
    $script:radioLog = New-Object IO.StreamWriter "$outDir\radio_$(Get-Date -Format 'yyyyMMdd_HHmmss').log"; $script:radioLog.AutoFlush = $true
    . "$PSScriptRoot\radio.ps1"; Test-Radio $Match
  }
} finally { $p.Close(); if ($script:radioLog) { $script:radioLog.Close() } }
if ($radioTotal) { "$($radioTotal - $radioFail) of $radioTotal radio tests passed, $radioFail failed" }
"$($total - $fail) of $total screen tests passed, $fail failed, $([int]$clock.Elapsed.TotalSeconds) s$(if ($Update) { ' (known good results rewritten)' })"
exit ($fail + $radioFail)
