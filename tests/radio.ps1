# Tests with the radio, dot-sourced by run.ps1 -Radio, which provides $p (open port), $rx and Pump.
# The radio is switched on, checked and left as it was found.

# Commands go through here: BCON is the only key that transmits ([F] held, then $8A, or its touch
# key), and its place moves with KEY FUNC, so with that screen up only known keys are let through.
$script:mode = ''; $script:kfunc = '0'; $script:tncBusy = $false
function Send-Radio([string]$cmd) {
  Pump; $null = Frames                                          # a late "40" says that BCON is gone
  # While the TNC starts (notice "OPENING TNC" until V0) the deck refuses the TNC, list, monitor and message keys
  $sw = [Diagnostics.Stopwatch]::StartNew()
  while ($script:tncBusy -and $cmd -cne 'OFF' -and $sw.ElapsedMilliseconds -lt 8000) { Start-Sleep -Milliseconds 50; Pump; $null = Frames }
  if ($script:tncBusy) { $script:tncBusy = $false; Start-Sleep -Milliseconds 100 }
  if ($script:mode -eq '2') {
    $safe = if ($script:kfunc -eq '0') { 'KEY 8[24789BC]|TAP 040 296' } else { 'KEY 8[247]|TAP 040 296' }
    if ($cmd -cnotmatch "^($safe)$") { throw "refused while BCON is on the screen: $cmd" }
  }
  $null = $rx.Clear(); if ($script:radioLog) { $script:radioLog.WriteLine("`r`n>>> $(Get-Date -Format 'HH:mm:ss.fff') $cmd") }
  $p.Write("$cmd`r")
}

function Frames { [regex]::Matches($rx.ToString(), '(?m)BODY: (.*?)\r$') | ForEach-Object {
  $f = $_.Groups[1].Value
  # Channel display with scan and demo mode on: seen twice as a deck that ignores every key until RESET
  if ($f -cmatch '^(4A|e1|7.1)$') { throw "stopped: the radio reports $f, see the last command in the newest tests\out\radio_*.log" }
  if ($f -cmatch '^4(.)$') { $script:mode = $Matches[1] }
  if ($f -cmatch '^k(.)$') { $script:kfunc = $Matches[1] }
  if ($f -cmatch '^V.*OPENING TNC') { $script:tncBusy = $true } elseif ($f -cmatch '^V0$|^01$') { $script:tncBusy = $false }
  $f } }

# Nobody touches the real head during the tests, so all it may send is its knob positions; [0x80]2
# (the head has restarted) or junk means its supply sags, and junk reaches the deck as key presses.
$script:headOdd = New-Object Collections.ArrayList
function Watch-Head([switch]$Boot) {
  $h = @([regex]::Matches($rx.ToString(), '(?m)HEAD: (.*?)\r$') | ForEach-Object { $_.Groups[1].Value } |
         Where-Object { $_ -cnotmatch '^\[0xC[0-3]\][0-9A-F]{2}$|^\[0x13\]\[0x11\]\[0xFF\]$' })
  if ($Boot) { if (@($h | Where-Object { $_ -ceq '[0x80]2' }).Count -le 1) { $h = @($h | Where-Object { $_ -cne '[0x80]2' }) } }
  if ($h.Count) {
    $t = ($h -join ' '); $t = $t.Substring(0, [Math]::Min(80, $t.Length))
    if ($Boot -and $t -cnotmatch '\[0x00\]\[0x00\]') { $null = $script:headOdd.Add($t) }
    else { throw "stopped: unexpected data from the Kenwood head: $t" }
  }
}

# Wait until every pattern has matched a frame; returns those that did not
function Wait-Frames([string[]]$want, [int]$ms = 2000) {
  $sw = [Diagnostics.Stopwatch]::StartNew()
  do {
    Pump; $f = @(Frames)
    $left = @($want | Where-Object { $w = $_; -not ($f | Where-Object { $_ -cmatch "^(?:$w)$" }) })
  } while ($left.Count -and $sw.ElapsedMilliseconds -lt $ms)
  Start-Sleep -Milliseconds 120; Pump; $null = Frames           # the rest of the answer
  $left
}

function Wait-Off {
  for ($i = 0; $i -lt 2; $i++) {                                # a radio that is off already does not answer
    Send-Radio 'OFF'; $bad = @(Wait-Frames '00' 1500); $rx.ToString() -replace '\s+', ' '
    if (-not $bad.Count) { break }
  }
  Start-Sleep -Milliseconds 700
}

# Power-on report, without meters and texts that come and go
function Read-Boot {
  $script:mode = ''
  $off = @(Wait-Off)
  Send-Radio 'ON'; $bad = @(Wait-Frames '01', 'Q.*', '4.' 4000)
  if ($bad.Count) { throw "the radio does not switch on (off: $($off -join ' ')): $($rx.ToString() -replace '\s+', ' ')" }
  Start-Sleep -Milliseconds 5000; Pump; Watch-Head -Boot
  @(Frames | Where-Object { $_ -cnotmatch '^[JKLMVT6m]|^0|^2|^3' } | Select-Object -Unique)
}

function Test-Radio([string]$match) {
  $tests = New-Object Collections.ArrayList; $cur = $null
  foreach ($l in [IO.File]::ReadAllLines("$PSScriptRoot\radio.txt")) {
    if ($l -cmatch '^\[(\S+)\]') { $cur = @{ name = $Matches[1]; steps = New-Object Collections.ArrayList }; $null = $tests.Add($cur) }
    elseif ($l -cmatch '^  > (.+)$') { $null = $cur.steps.Add(@{ cmd = $Matches[1]; want = New-Object Collections.ArrayList }) }
    elseif ($l -cmatch '^  < (.+)$') { $null = $cur.steps[$cur.steps.Count - 1].want.Add($Matches[1]) }
    elseif ($l -and $l[0] -ne '#') { throw "radio.txt: cannot read: $l" }
  }
  $before = @(Read-Boot)
  foreach ($need in '=0', '@0', 'D0', 'F0', 'B0', '50', '700', 'P0 +', '40', 'k0') {
    if (-not ($before | Where-Object { $_ -cmatch "^$need$" })) { throw "radio not in the starting state: no $need in the power-on report ($($before -join ' '))" }
  }
  $script:radioTotal = 0; $script:radioFail = 0
  foreach ($t in $tests) {
    if ($t.name -notmatch $match) { continue }
    $script:radioTotal++; $why = $null
    foreach ($s in $t.steps) {
      Send-Radio $s.cmd; $left = @(Wait-Frames $s.want); Watch-Head
      if ($left.Count) { [IO.File]::AppendAllText("$PSScriptRoot\out\fail.log", "--- $($t.name) $($s.cmd)`r`n$($rx.ToString())") }
      if ($left.Count) { $why = "after $($s.cmd): no $($left -join ', no ')"; break }
    }
    if ($why) {
      $script:radioFail++; "FAIL $($t.name): $why"
      for ($i = 0; $i -lt 4 -and $script:mode -ne '0'; $i++) { Send-Radio 'KEY 87'; $null = Wait-Frames '40' 800 }
    }
  }
  $after = @(Read-Boot); $script:radioTotal++
  $diff = @(Compare-Object $before $after -CaseSensitive | ForEach-Object { "$($_.SideIndicator -replace '=>', 'now' -replace '<=', 'was') $($_.InputObject)" })
  if ($script:headOdd.Count) { $script:radioFail++; "FAIL head_start: the Kenwood head restarted or sent junk at power-on: $($script:headOdd -join ' | ')" }
  $script:radioTotal++
  if ($diff.Count) { $script:radioFail++; "FAIL radio_as_before: $($diff -join ', ')" }
}
