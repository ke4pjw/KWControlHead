# Kenwood TM-D700 Control Head ↔ RF Deck Protocol — Tag Reference

**Last updated:** 2026-06-30
**Source captures:** D700boot.csv, ctcss_test.csv, Scenario1–7 (Band A and B)

This is a standalone reference for every tag observed on the head↔body UART link. For the full hardware investigation and methodology, see `tmd700_protocol_re.md`.

---

## Physical / Framing Quick Reference

- **Baud rate:** 57600, 8N1, idle-high
- **Connector:** J1 (head) / J602 (deck) — 4 wires: 9.65V, GND, TXD, RXD
- **Frame format:** one tag byte + variable-length payload, terminated by `0x0D` (CR); no checksum
- **Idle/keepalive:** bare `0xFF` sent by both sides ~every 1.4s
- **Power-on handshake:** head sends bare `0x0D`; body replies bare `0x0D` ~37ms later

**BODY→HEAD** = transmitted by RF deck, received by control head.
**HEAD→BODY** = transmitted by control head, received by RF deck.

---

## Display Mode Indicator (tag `4`)

The `4` tag signals the current display context. The head uses this to know how to interpret other context-sensitive tags (especially `N`/`O` and `P`/`Q`).

| Value | Meaning |
|-------|---------|
| `40` | Normal VFO/MR display |
| `42` | [F] held 1 s: LIST / P.MON / BCON / MSG / POS labels |
| `43` | Odd split: choose the transmit frequency. Labels M.IN and ESC only; comes with `D4` or `E4` |
| `48` | PM selection mode active |
| `41` | `[F]` function key just pressed (menu hint active) |
| `45` | General encoder-driven list selection (step size, DIM level — any encoder-pick-from-list mode) |
| `46` | Tone/CTCSS/DCS frequency/code selection mode |
| `49` | Transceiver locked |
| `4C` | APRS received-station popup active (accompanies `T` tag; clears to `40`) |
| `4E` | Transceiver locked + [F] pressed (unlock in progress) |
| `47` | PM store: ESC 1 2 3 4 5 (`48` = recall: OFF 1 2 3 4 5) |
| `4D` | T / CT / DCS scan running: ESC only, `R` = `CT SCAN `, blinking through `X` |
| `4A` | ALL LOCK (all-control lock): only PWR works, the head shows `ALL LOCK` and no keys; no `g` when a key is pressed. Switched with [MHz] held at power-on (`0xA6`) while locked (`49`): the deck sends `49` in its report, then `4A`. Confirmed 2027-01-02. Also seen in the power-on report of a locked-up deck, together with `701`, `e1` and a running visual scan (2026-12-30 and 2026-12-31) |

## Visual Scan (display state `24`, 2026-12-30)

[F], [VISUAL].  Refused while the TNC is on (APRS or packet).  Keys: ESC, RESET, PAUSE, SET.

The refusal is `41`, then `40`, without `24` (2026-12-31). So `24` also means that the TNC line at the top is
blank, although the last `3` still says APRS or packet. The deck ignores the TNC key while it shows
"OPENING TNC" (`V12`); wait for `V0` before pressing it again.

| Tag | Payload | Meaning |
|-----|---------|---------|
| `8` | pause, width | Pause 1 = `PAUSE` blinks; width 0-3 = 31, 61, 91, 181 channels (menu 1-9-2) |
| `:` | 2 hex digits | Cursor: channel being received; the middle one is 0F, 1E, 2D, 5A |
| `9` | channel (2 hex digits), level 0-7 | One measurement, about 15 a second; channel `FF` clears the graph |

The frequency of the control band shows at the top left, also for Band B; a memory channel's number at
the top right.  On the LCD a channel is 6, 3, 2 or 1 dots apart and 4, 2, 1 or 1 dots wide, 3 dots high per
level, with a mark below the base line at every 5th (31, 61) or 10th channel counted from the middle.  The
base line is open at the cursor and at the channel being measured.

---

## Frequency / Display Payload Encoding

Tags `N`, `O`, `P`, and `Q` are context-sensitive — they carry different data depending on the current display mode (`4` tag value):

| Mode | `N`/`O` carries | `P`/`Q` carries |
|------|----------------|----------------|
| Normal VFO | Frequency (e.g. `0144.390  `) | `0`+channel# or blank |
| Step select (`45`) | Step size (e.g. `  5.0`, `100.0`) | Blank |
| Tone/CTCSS select (`46`) | Tone frequency in Hz (e.g. ` 123.0`) | `8`+tone index# |
| DCS select (`46`) | DCS code 3-digit (e.g. `023`, `125`) | `0` (blank) |

**Frequency separator byte** (between integer and decimal digits) encodes receive mode:
- `0x2E` (`.`) = FM standard, displays as dot
- `0x15` (NAK) = AM receive, displays as underscore `_` (aviation band 118 MHz)

**Frequency prefix byte** (before digit string) encodes leading digits in small font:
- `0x12` (DC2) = display "12" in small font before remaining digits (e.g. `¹²40.000` = 1240.000 MHz, 23cm band)

---

## Confirmed Tags — BODY→HEAD (RF Deck sends, Control Head displays)

### Radio state tags

| Tag | Meaning | Example payload | Notes |
|-----|---------|-----------------|-------|
| `d` | Power-on message / station ID | `HELLO !!` (factory default); `KE4PJW` (Terry's setting, menu 1-1-1) | Carries whatever is programmed at menu 1-1-1 (POWER-ON MSG). Not a separate callsign register. Factory reset restores `HELLO !!`. |
| `N` | VFO A display field | `0144.390  ` (freq); `  5.0` (step); ` 123.0` (tone Hz); `023` (DCS) | Context-sensitive — see encoding table above. Updates on every encoder detent. |
| `R` | VFO A channel/memory name | `0APRS TS ` (memory); `0CALL` (on CALL channel) (memory); blank (VFO mode) | Goes blank when leaving memory mode. Resent on every encoder pulse even when blank. |
| `O` | VFO B display field | `0440.000  ` | Band B equivalent of `N`. Same context-sensitive encoding. |
| `S` | VFO B channel/memory name | `0FRS 10  ` (memory); `0CALL` (on CALL channel) | Band B equivalent of `R`. |
| `P` | VFO A memory/tone display | `0199`=ch.199; `0  1`=ch.1; `1200`=ch.200; `8 18`=tone idx 18; `P<199`=nearest ch when [F] pressed | First character = flags (2026-12-30): bit 0 = locked out of scans (star right of the power letter), bit 1 = unused channel (hollow marker), bit 2 = used channel (solid marker), bit 3 = the number blinks. So `0`=plain, `1`=locked out, `:`/`<`=after [F] on an empty/used channel, `8`=tone number. Then the number, right-justified in 3 characters. The head draws the name (`R`) at the left and the number at the right, above the last digits. Goes blank in VFO mode. Per-channel state (shift, tone) updates on every encoder click in memory mode. |
| `Q` | VFO B memory/tone display | `0 39`=ch.39; `0 44`=ch.44; `8  1`=tone idx 1 | Band B equivalent of `P`. Same channel number encoding. `Q< 39` pattern when [F] pressed. |
| `V` | Live boot-status / display text; `V10[0x06]MY MESSAGE` = own message heard back from a repeater | `12           OPENING TNC` → `0`; `V12[0x06]dP          AE4GC-10[0x00]` (incoming-packet notice) → `V0` | Carries literal UI strings. Body decides text; head just renders. Also used as the **incoming-APRS-packet notification** (`V12[0x06]dP`+spaces+callsign, then `V0` clears). **When the head reports `0x80` twice at power-on the deck never sends `V0`** (2026-12-31): drop the text when `01` comes. |
| `@` | Band A tone mode | `0`=off, `1`=Tone, `2`=CTCSS, `3`=DCS | See Appendix A for full tone/DCS tables. |
| `A` | Band B tone mode | `0`=off, `1`=Tone, `2`=CTCSS, `3`=DCS | Band B equivalent of `@`. Confirmed Scenario7_Band_B.csv. |
| `?` | Memory clear confirmation | `? 10`, `? U0` | 3-digit channel, with display state `2D`: "MR Ch  10 / CLEAR / ARE YOU SURE?", keys ESC and OK (2026-12-31). Reached with [MHz] held at power-on (`0xA6`) in memory recall; OK clears the channel, the deck answers `21`. |
| `=` | PTT × Control × Display band state | `0`=dual/PTT-A/Ctrl-A; `1`=dual/PTT-B/Ctrl-A; `2`=dual/PTT-A/Ctrl-B; `3`=dual/PTT-B/Ctrl-B; `4`=single-band-A/PTT-A/Ctrl-A; `7`=single-band-B/PTT-B/Ctrl-B | 3-bit field: Bit0(+1)=PTT on Band B; Bit1(+2)=Control on Band B; Bit2(+4)=Single-band display active. Toggled by long-hold VOL A (`0x9D`) or VOL B (`0x9E`). Values 5 and 6 theoretically possible but not yet observed. Confirmed Scenario13_V1.csv. **Digit height (2026-12-30):** the head draws a band's frequency about 20% taller when that band has PTT or Control; same baseline. Cross-band repeat not seen. |
| `3` | TNC mode | `31`=APRS; `32`=packet ("TNC PKT") | **Corrected 2026-12-30** (was read as PM status). Changes when the TNC key is cycled APRS → packet → off. Not resent when the TNC turns off: see display state `20`. |
| `4` | Display mode indicator | `40`, `41`, `45`, `46` | See Display Mode table above. Also used during frequency range cycling. |
| `B` | Band A TX power level | `B0`=High; `B1`=Medium (boot default); `B2`=Low | Cycle confirmed M→L→H→M: B1→B2→B0→B1. Both bands boot at Medium. Confirmed Scenario12_V1.csv. |
| `C` | Band B TX power level | `C0`=High; `C1`=Medium (boot default); `C2`=Low | Band B equivalent of `B`. Same cycle and encoding. |
| `D` | Band A repeater shift direction | `D0`=simplex, `D1`=+shift, `D2`=−shift, `D4`=odd split (±) | Each memory channel stores its own shift direction — `D` updates on every encoder click in memory mode. Confirmed Scenario8 and Scenario16. |
| `E` | Band B repeater shift direction | `E0`=simplex, `E1`=+shift, `E2`=−shift, `E4`=odd split (±, by analogy with `D4`) | Band B equivalent of `D`. **Corrects earlier hypothesis** that `E` was a "default-range flag." Confirmed Scenario8_V1.csv. |
| `F` | Band A REV / ASC status | `F0`=normal; `F1`=REV active (N shows offset/input freq); `F2`=ASC active (N reverts to simplex freq) | 3-state field. REV → F1; long-hold REV (ASC) → F2; cancel → F0 directly. Confirmed Scenario9 and Scenario10. |
| `G` | Band B REV / ASC status | `G0`=normal; `G1`=REV active; `G2`=ASC active | Band B equivalent of `F`. Same 3-state encoding. Confirmed Scenario10_V1.csv. |
| `5` | Mute and A.B.C. | `50`=both off; bit 0 = automatic band change on (`51`, `A.B.C.` below MNU); bit 1 = mute (`52`) | Retroactively explains `50` appearing in PM recall dumps and boot state dump. Confirmed ScenarioMUTE_V1.csv. |
| `H` | Band A blink mask | `H070`, `H?30`; `H000`=nothing blinks | **Decoded 2026-12-30.** Three characters, each `0` + 4 bits, lowest group first: bit n = character n of the `N` field (after its flag) blinks. `070` = characters 4-6 (the number in `DIM   1`); `?30` = characters 0-5. |
| `I` | Band B blink mask | `I?30`; `I000` | Same as `H`, for the `O` field. |
| `J` | Band A RX/TX status | `J0`=squelch closed; `J1`=squelch open (signal present); `J2`=transmitting | 3-state. During TX, body also sends L tag showing TX power level. Confirmed ScenarioTX_V1.csv. |
| `K` | Band B BUSY indicator | `K1`=squelch open; `K0`=squelch closed | Band B equivalent of `J`. |
| `L` / `M` (look) | S / TX-power meter, Band A / B | `L30`=3 blocks, `M70`=7, `L00`=blank | First digit 0-7 = blocks lit from the left, to the right of BUSY: two thin, three medium, two tall, bottoms aligned; unlit blocks show one dot each, except at level 0, when nothing shows. Drawn whether or not BUSY shows. With `J2` the label is `ONAIR`. Confirmed 2026-12-30 by sending levels to the real head. |
| `2` | Display state indicator | `20`=main, TNC off; `21`=main, TNC on; `22`=menu; `25`=Sky Command (menu 4-4): "TNC SKYTRP", "PUSH [0] KEY TO START COMMANDER!!" in place of band A, no GPS or rate, with `4G` (keys LOW and MNU only) and `S1REMOTE CON` (`S1` = 10 characters); `23`=APRS list; `2L`=position; `2N`=packet detail; `2O`=message menu; `2P`=message list; `2Q`=message; `2R`=message sent by this radio (keys RE-TX `0x8C` **transmits**, CANCEL `0x8D`); `2T`=message entry; `2E`=GPS position (POS key; keys ESC, COPY `0x8A`, TIMESET `0x8C`, the last two by their place, not pressed); `2U`=DX list; `2W`=packet monitor; `2D`=memory clear confirmation; `2K`=RESET button: "RESETTING!" "WAIT A MOMENT." for about 4 s (photo 2026-12-31) | **Extended and corrected 2026-12-30.** With `20` the head blanks the whole TNC line and the "D" mark. Single-band display is bit 2 of `=`, not this tag. |
| `0` | Power state indicator | `00`=standby (DC applied, last state OFF); `01`=powered on and active; a bare `0` without a value follows a PM recall and changes nothing | Body checks stored last-power-state in SPI EEPROM on DC application. If last OFF → `00` (standby); head must send `[0x0D]` (power button) to trigger `01`+state dump. If last ON → `01` immediately, state dump follows ~100ms later without button press. The `[0x0D]` handshake only occurs on soft power-on via button. Confirmed powerapplied-thenpresspower.csv and powerapplied-laststatepowedon.csv. |
| `1` | Unknown (boot state) | `11` observed in every boot dump, after `d` tag | Payload always `1` in all captures. Appears between power-on message and mute status. Meaning unclear — possibly display layout or configuration flag. Confirmed in factory-default boot. |
| `;` | Illumination / DIM level | `;0`=DIM OFF; `;1`=DIM level 1 (boot default); `;2`=DIM 2; `;3`=DIM 3; `;4`=DIM 4 | Confirmed Scenario17_V1.csv. DIM adjusted via [F]+[OK/CTRL]. (The boot-burst `0x80` payload is power state, not DIM — see `0x80`.) |
| `j` | Reverse display (menu 1-1-3) | `j0`=POSITIVE (dark on light); `j1`=NEGATIVE (light on dark) | In the boot block and when saved. Confirmed 2026-12-31 by photo of both displays. |
| `k` | KEY FUNC mode (menu 1-1-5) | `k0`=MODE1, `k1`=MODE2, `k2`=MODE3 | Rotates the three rows of bottom keys: plain / [F] / [F] held show rows (0,1,2), (1,2,0), (2,0,1) of TONE.. / T.SEL.. / LIST... Sent at boot and on saving. `k/` was seen at some boots in MODE2 and MODE3; the head then showed the MODE1 keys. Confirmed 2026-12-30. |
| `e` | DEMO mode indicator | `e1`=demo mode active; `e0`=normal (both confirmed) | Body sends `e1` right after the boot state dump when the head requested demo mode (head sends `0xA7` = `[F]` held at power-on). Lowercase — distinct from any uppercase tag. The demo itself (graphics screen, DIM cycling, video-invert) runs **entirely in the head** with no further tag exchange. Confirmed 2026-07-04 via P2 MITM. **2026-12-30:** sending `e1` to the head alone starts the demo and `e0` ends it at once, with no restart and no setting changed. Loop of about 11 s: a drive scene (car, moving road, KENWOOD scrolling left, oncoming car; headlight beams in the inverted "night" version), then the normal screen stepping through the dimmer levels, alternating normal and inverted. The TNC line is blank throughout. |
| `T` | APRS received-station popup | `T10[0x06]KM4BJZ-2[0x00]  ...Grundy County ARES...`; `T0`=clear | Carries a decoded APRS packet for on-screen display. Format: `T10` + `0x06` (field-start, same marker as text-edit) + station callsign + `0x00` + comment/status text (fixed-width, space-padded to display columns; `0x00` pads, `0x7F` seen for special glyphs). Accompanied by display-mode `4C`; `T0` + `40` clears the popup. Confirmed 2026-07-04 via P2 MITM on live 144.390 traffic. |
| `` ` `` | APRS packet DETAIL view (0x60) | `` `1N4CKV-1``; `` `4EM66HJ``; `` `7N 36[0xDF]22.50'``; `` `Cpw25W h0080' ant6dB omni`` | Sub-indexed: `` `X `` where X = `0`..`C`,`D` selects a field of the full station detail. Observed: `` `1 ``=callsign, `` `2 ``=time heard, `` `4 ``=grid square, `` `5 ``=distance, `` `7 ``=latitude, `` `8 ``=longitude, `` `9 ``=comment/status text, `` `B ``=station type (FIXED/MOVING/Mic-E/…), `` `C ``=capability field — **PHG** for fixed stations (`pw25W h0080' ant6dB omni`) or **course/speed** for moving (`cse247[0xDF] s000m`); `` `0 ``=list index/packet#; `` `3 ``=station icon (see icon table), `` `A ``=bearing in degrees, `` `6 ``=compass pointer (`0`=dial only, `1`=N, `2`=NE, clockwise to `8`=NW; confirmed 2026-12-30), `` `D ``=flag (TBD). Fields confirmed by comparing a FIXED vs MOVING station. `[0xDF]`=degree symbol. Entered from an APRS popup by pressing **Details** (`0x8C`); display-state → `2N`. Confirmed 2026-07-06. |
| `o` | APRS packet LIST view (0x6F) | `o11 1:WA4HR-2[0x00][0x00] 23:03 MOVING`; bare `o2` = move highlight to row 2 | Lowercase o (distinct from `O`=VFO B). Format: `o` + **highlight-row(1–5)** + **line-row(1–5)** + ` <index>:<callsign> <time> <type>`. A bare `oN` moves the cursor highlight to row N without redrawing content. Scrolled with the **tuning encoder `0x8F`** (01=up, FF=down); deck manages a scrolling window over the full buffer (40+ entries). Station types: FIXED/MOVING/Mic-E/WEATHER/OBJECT/STATUS/TM-D700/TH-D7/COMPRESS. Reached via **Back** (`0x87`) from detail; display-state → `23`. Confirmed 2026-07-06. |
| `m` | Unread message count | `m05`; `m04` after opening one message | Shown after a page icon on the TNC line; hidden when `00`. Confirmed 2026-12-30. |
| `v` | Message entry | `v01403 W4TST-3[0x00][0x00] [0x06]`+64×`[0x14]`+`[0x0F]` | Display state `2T`. `0`, cursor column (2 digits: callsign from 02, text from 14), characters allowed (`0` abc123, `1` ABC123, `2` symbols, `3` ABC123-; not the numbers of `b`), left keys (bit 0 CHAR, 1 A/a), then 11 places for the callsign and 3 rows of 22 for the text. `v1nn` = only the cursor moved. Tuning changes the character, `0x8A` next place, `0x8B` INS, `0x88` DEL, `0x8D` CLR, `0x84` A/a, `0x83` CHAR. `0x8C` in the text **sends**. 2027-01-01. |
| `t` | Message sent by this radio | `t[0x06]  1:[0x07][0x09]W4TST-3[0x00][0x00] 23:11(4)[0x00][0x00][0x00]1TEST` | Display state `2R`. `0x09` = arrow to the right; in brackets the transmissions left until it is confirmed; last digit = message number; then 64 characters of text. The list row (`r`) has the same form. 2027-01-01. |
| `>` | Own position from the GPS | `>   0mi/h 19001000N  00[0xDF]00.00'   ALT:------'E 000[0xDF]00.00'    GS:JJ00AA` | Display state `2E`. Speed (9), time (4), direction (`1` = north, clockwise to `8`), heading (3), latitude (12), altitude (14), longitude (12), grid square. 2027-01-01. |
| `q` | Message menu | `q1` | Highlighted entry: 1=LIST, 2=INPUT, 3=TRANSMIT (names drawn by the head). Display state `2O`. |
| `r` | Message list | `r11[0x07] 1:![0x08]BMXSVS[0x00].. 23:02   WARN` | `r` + highlighted row + row (as tag `o`), then 28 characters. `0x07`=page icon (unread; blank once read), `0x08`=received mark. Display state `2P`. |
| `s` | Message text | `s[0x06][0x07] 1:![0x08]BMXSVS.. 23:02   WARN` + 15 spaces + text | 29-character header, text from character 44, shown 23 per line. Opening a message marks it read. Display state `2Q`. |
| `w` | DX list | `w11` + 27 characters | Rows as tag `o`. Only seen empty. Display state `2U`. |
| `y` | Packet monitor | `y20cmd:00:00:41[0x0F]` | `y` + row (1-5) + `0` + 31 characters of raw TNC output. Display state `2W`. |
| `f` | Microphone key or PTT pressed | *(empty payload)* | Sent first when the mic (plugged into the main unit) does something: PTT (then `J2`/`K2` and the power level follow) and UP, DWN, VFO, MR, CALL (then the new name and frequency). The head sends nothing. Until 2026-12-31 taken for a TX-only indicator; mic keys recorded that day. |
| `g` | Locked key pressed | *(empty payload)* | While locked (`49`): the head adds `OFF :[F]→[MHz]` after `LOCK` for 2 s. It times this itself; no frame ends it. ESC on an APRS popup still works and also gives `g`. Confirmed on film 2026-12-31. |
| `p` | GPS/position data display | `p00B400   1: [lat/lon 0xFF=unlocked][0xDF=deg sym] OK51OE` | Raw APRS coordinate display in menu 3-4. 0xFF bytes = no GPS lock; 0xDF = degree symbol. Hemisphere may show S instead of N when unprogrammed (GPS not locked). Confirmed ScenarioMenu3. |
| `z` | APRS beacon comment/message | `z004008 * 1: Life is good !!` (browse); edit uses 0x06/0x14/0x0F cursor encoding | Lowercase z, distinct from uppercase Z. Carries APRS beacon text in menu 3-9. 29-char field. Confirmed ScenarioMenu3. |
| `b` | Menu navigation / position | `0134200`=Band A,bank1,L1=3,L2=4,focus=2 | 7-char: `[band][bank][L1][L2][focus][sub][cursor]`. Focus: 0=top, 1=L1, 2=L2-browse (c=stored value), 3=value-edit, 4=text-edit (sub/cursor encode field and position). In text edit, position 6 = characters allowed (`0` ABC123, `1` abc123, `4` symbols, `7` ABC123-, `A` digits, `B` ABC123- `C` ABC123-,* `D` ABC123/!?; 7 also takes the comma) and position 7 = left keys (bit 0 CHAR, 1 A/a, 2 comma). In 1-1-5 (focus 5) position 6 = mode shown (0-2). While a character is being changed the deck sends a short 4-digit form (`b0111`) before each new `c` or `p`: same item, focus and cursor unchanged (2026-12-30). Menu map: L1=1→(1-1=MY CALLSIGN text,1-2=LEVEL 9,1-3=POSITIVE polarity,1-4=ON,1-5=MODE1); L1=2→(2-1=KeyBeep,2-2=ON/OFF,2-3=MODE); L1=3→(3-1=136-199MHz,3-2=OFF,3-3=OFF,3-4=FM/AM,3-5=OFF); L1=4→(4-1=ON,4-2=OFF); L1=5→(5-1=APRS path text,5-2=FAST beacon rate,5-3=500ms delay); L1=6→(6-1=A/data band,6-2=DATA(RX)BAND,6-3=30:55 timer,6-4=DTMF ID,6-5=UTC-5:00); L1=7→(7-1=0.60MHz offset,7-2=ON,7-3=CALL,7-4=OFF,7-5=OFF,7-6=OFF); L1=8→(8-1=A/B,8-2=MR,8-3=VFO,8-4=CALL,8-5=OFF,8-6=OFF); L1=9→(9-1=TIME,9-2=MODE2:61ch,9-3=ON,9-4=10min,9-5=9600bps,9-6=1200bps,9-7=NO); L1=A→(A-1=000,A-2=OFF,A-3=OFF); BANK2-group0→(1=KE4PJW,2/4/6=WHITE,3/5=blank,7=EXECUTING,8=CONFIRMING,9=OFF); BANK3-APRS(3-1to3-P)→(1=KE4PJW-9,2=NMEA,3=9DIGITS NMEA,4=GPS[p tag],5=OFF,6=In Service,7=OFF,8=3007,9=beacon comment[z tag],A=1/1,B=WIDE2-2,C=AUTO,D=1min,E=APK101,F=ALL,G=mile,H=degF,I=A,J=1200bps,K=OFF,L=RELAY,M=OFF,N/O=blank,P=ALL,QST,CQ,KWD). L1 field uses HEX (groups 1-9 then A=10). c prefix in text-edit=field length (c009=9-char,c010=10-char,c015=15-char). c000=browse,c001=saved,c002=2nd save. Sub-field IDs also hex (A,D observed). Confirmed Menu1-7to1-9,Menu1-A-to-2-9. |
| `c` | Menu value display | `000                FM`; `001      136- 199 MHz`; `009[ctrl]text`=text-edit 9-char field; `EXECUTING`; `CONFIRMING` | Prefix `000`=browse; `001`=saved; `002`=2nd save; `0NN`=text-edit where NN=field character length (009=9-char,010=10-char,015=15-char). Values can be commands: `EXECUTING`=active command running, `CONFIRMING`=awaiting confirmation. A single digit is a reset confirmation in menu 1-9-7 (2026-12-31): `c7` VFO RESET, `c8` FULL RESET, `c9` PM RESET, each with "ARE YOU SURE?" and the keys ESC, BACK, OK. |
| `L` | Band A signal/power meter | RX (J1): `L00`=none...`L70`=full S-meter deflection. TX (J2): `L20`=Low power, `L50`=Medium, `L70`=High | Dual-purpose: S-meter during RX, TX power meter during TX. 2-digit ASCII decimal, ~100-200ms updates. `L00`≠`J0` (squelch hysteresis). Confirmed ScenarioBandA_SMETER and ScenarioTX. |
| `M` | Band B signal/power meter | RX (K1): `M00`=none...`M70`=full S-meter. TX (K2): `M20`=Low power, `M50`=Medium, `M70`=High | Dual-purpose same as `L`. Band B equivalent. Confirmed ScenarioBandB_SMETER and ScenarioTX. |
| `Z` | Single/dual-band display indicator | `Z0`=single-band mode active; `Z1`=dual-band display restored | Only observed for Band B single-band toggle. When Band B single-band is activated, Band A (which carries the TNC on 144.390 MHz) is suspended — on returning to dual-band (`Z1`), Band A re-enables and the TNC must re-initialize (`V` shows "OPENING TNC", tag `6` also fires). Band A single-band toggle does not trigger Z because Band A remains active. Confirmed Scenario13_V1.csv. **2026-12-30:** also `Z0` with the TNC off and when the APRS data band is B, so it looks like "Band A carries the active TNC" rather than single/dual display. |

### Structural / special bytes (BODY→HEAD)

| Byte | Meaning | Notes |
|------|---------|-------|
| `0x0D` bare | Power-on sync reply (button press path only) | Body replies ~37ms after head sends bare 0x0D (power button pressed). NOT sent when body auto-resumes to powered state (last state ON) — in that case body goes directly to tag `0` value `01`. |
| `0xFF` bare | Idle keepalive | Sent ~every 1.4s when link is otherwise quiet. |

---

## Confirmed Tags — HEAD→BODY (Control Head sends, RF Deck processes)

### Button keycodes

All physical button presses send a high-bit-set byte (0x80+). The RF deck interprets the same keycode differently depending on current context (e.g. 0x8C = CTRL normally, OK/confirm in menu mode; 0x87 = [F] normally, ESC/cancel in menu mode).

**Keycode modifier bits (confirmed 2026-07-04):** the base short-press code is `0x8x`. Two modifier bits layer on top of it:
- `| 0x10` → `0x9x` = **long-hold** of that button
- `| 0x20` → `0xAx` = that button **held while powering on**

This unifies the previously-listed long-holds and the new codes: `0x99`=REV long-hold (`0x89|0x10`), `0x9D`/`0x9E`=VOL A/B long-hold (`0x8D`/`0x8E |0x10`), `0x97`=`[F]` long-hold (`0x87|0x10`), `0xA7`=`[F]` held at power-on (`0x87|0x20`, enters demo). Other combinations are predictable (e.g. `0x92` would be MNU long-hold) but not yet individually confirmed.

| Tag | Physical button | Normal press meaning | [F]+ shifted meaning |
|-----|----------------|---------------------|---------------------|
| `0x81` | PM | Enter PM selection UI; in UI: [Tone]=select PM1, [F]=PM OFF (if PM active) or cancel | **Confirmed** ScenarioPM_V1.csv. |
| `0x82` | MNU | Open main menu | **Confirmed** Scenario11_V1.csv. Previous guess of CALL was wrong — CALL keycode still unknown. |
| `0x83` | VFO | Enter VFO mode | — |
| `0x84` | MR | Enter memory recall mode | — |
| `0x85` | CALL | Toggle CALL channel (jumps to/from configured CALL freq); CALL channel carries its own shift setting | **Confirmed** ScenarioCALL_V1.csv. |
| `0x86` | MHz | FM/AM toggle or lock (context-dependent); [F]+[0x86]=Transceiver Lock/Unlock | **Confirmed** Scenario15_V1.csv. |
| `0x87` | F | Function shift; ESC/cancel in menus | — |
| `0x88` | Tone cycle | Cycle tone mode (@/A) | T.sel — enter tone/DCS selection |
| `0x89` | REV / SHIFT | Reverse toggle (without [F]); cycle shift direction (after [F]) | Key-down fires immediately. Body responds F1/G1. If held ~930ms, head also sends `0x99`. Confirmed Scenario8 and 9. |
| `0x99` | REV long-hold | ASC (Automatic Simplex Checker) activate | Sent ~930ms after `0x89` if key still held. Head times the hold; body responds F2/G2 and reverts N/O to simplex freq. Confirmed Scenario10_V1.csv. |
| `0x8A` | LOW/STEP | Power level change | Step size selection |
| `0x8B` | MUTE | Toggle mute on/off | **Confirmed** ScenarioMUTE_V1.csv. |
| `0x8C` | CTRL / OK | CTRL (shift control band) | OK/confirm in menus |
| `0x8D` | VOL A (rotate=volume, **press**=band select) | Select Band A / move PTT to Band A | — |
| `0x8E` | VOL B (rotate=volume, **press**=band select) | Select Band B / move PTT to Band B | — |
| `0x8D` in lists/editors | (seventh label) | CLR in the text editor and APRS/DX lists; POS in messages | CLR confirmed in the text editor only 2026-12-30; it clears the field without saving. |
| `0x85` / `0x83` in lists | 5↑ / 5↓ | Jump five entries | Confirmed 2026-12-30. |
| after `0x97` (long [F], mode `42`) | | `0x88` LIST, `0x89` P.MON, `0x8A` BCON (**transmits**), `0x8B` MSG, `0x8C` POS, `0x84` TNC, `0x82` DX | Confirmed 2026-12-30 except BCON (label only). |
| after `0x87` ([F], mode `41`) | M.IN, long | `0x84` on press stores the channel at once; `0x94` ~0.9 s later opens the odd split screen (`43`, `D4`); tune the transmit frequency, `0x84` stores it, `0x87` = ESC | Seen on the real head 2026-12-31. `0x94` without the `0x84` does nothing; sent twice, the second one cancels the screen. |
| `0xA6` | MHz held at power-on | Clear the recalled memory channel | Confirmed by injection 2026-12-31: the deck sends its normal state dump, then `2D` and `? 10`. Same rule as `0xA7`, so MR held should be `0xA4` (full reset); never sent. |
| `0xA7` | F held at power-on | Switch DEMO mode on or off | Sent once, immediately after the power-on handshake, when `[F]` is held down while powering on the head. Body replies `e1` (demo active). Encoding: `0xA7 = 0x87 ([F]) \| 0x20` — the head flags the F-held-at-boot condition with a distinct variant of the normal `[F]` code. Confirmed 2026-07-04 via P2 MITM. **2026-12-30:** it is an on/off switch: `e1` when it turns demo on, `e0` when it turns it off. The deck remembers demo mode over a power-off and sends `e1` again in the boot dump (nothing when demo is off). It also accepts `0xA7` at any time while running, without a restart. |
| `?` | PM | Unknown keycode | Unknown |
| `?` | MNU | Unknown keycode | Unknown |
| `0xB0` | End-of-burst marker | Sent at close of every button-press burst | Not a button — constant structural byte. |

### Encoder

| Tag | Payload | Meaning |
|-----|---------|---------|
| `0x8F` | `0x01` | Tuning encoder one click clockwise (up) |
| `0x8F` | `0xFF` | Tuning encoder one click counter-clockwise (down) |
| `0x8F` | `0x02` | Tuning encoder two clicks clockwise (fast spin) |

The body responds to each `0x8F` within ~2ms, sending the updated display field set (`N`/`R`/`P` or `O`/`S`/`Q`).

### Analog control knobs (HEAD→BODY)

All four knobs send their current position as a raw hex byte payload on every detent. The RF deck processes silently with no acknowledgment for volume (no display indicator); squelch changes may trigger BUSY indicator updates.

| Tag | Control | Range | Resolution | Notes |
|-----|---------|-------|-----------|-------|
| `0xC0` | SQL A (Band A squelch) | `0x00`–`0x1F` | 32 levels | Body responds with `J1`/`J0` BUSY when squelch opens/closes |
| `0xC1` | VOL A (Band A volume) | `0x00`–`0x3F` | 64 levels | Body silently adjusts RF deck audio amp — no response (no volume indicator on radio) |
| `0xC2` | SQL B (Band B squelch) | `0x00`–`0x1F` | 32 levels | Body responds with `K1`/`K0` BUSY |
| `0xC3` | VOL B (Band B volume) | `0x00`–`0x3F` | 64 levels | Body silently adjusts RF deck audio amp |

### Boot control position report

At power-on, before any user interaction, the head sends the following burst reporting all current hardware control positions so the body knows initial knob states:

| Tag | Boot value observed | Meaning |
|-----|---------------------|---------|
| `0x80` | ASCII `1` / `0` / `2` | **Power control**, not DIM (corrected 2026-12-30): `1`=power on, `0`=power off, `2`=head asks for the power state. Body answers `01` (on, followed by the state dump) or `00` (off). A deck in standby sleeps: send bare `0x0D`, wait for its bare `0x0D`, then send `[0x80]1` at once — about 110 ms later the head sends `[0x80]2` and the deck goes back to sleep. **Confirmed** by powering the radio on and off from the P2, log and camera. |
| `0xC0` | `0x03` | SQL A at boot = level 3 |
| `0xC1` | `0x17` | VOL A at boot = level 23 |
| `0xC2` | `0x0F` | SQL B at boot = level 15 |
| `0xC3` | `0x1A` | VOL B at boot = level 26 |

### Structural / special bytes (HEAD→BODY)

| Byte | Meaning |
|------|---------|
| `0x0D` bare | Power-on sync — first byte head transmits at startup |
| `0xFF` bare | Idle keepalive ~every 1.4s |

---

## Paired Band A/B Tag Pattern

All radio state fields come in symmetric pairs using adjacent alphabetic tags:

| Function | Band A | Band B |
|----------|--------|--------|
| TX power | `B` | `C` |
| Tone mode | `@` | `A` |
| Shift direction | `D` | `E` |
| REV status | `F` | `G` |
| Menu display field | `H` | `I` |
| RX/TX status (0=closed,1=RX,2=TX) | `J` | `K` |
| S-meter level | `L` | `M` |

---

## Unidentified Tags (BODY→HEAD)

Observed in boot dump or scenario captures; meaning not yet confirmed:

| Tag | Example payload | Where seen | Notes |
|-----|-----------------|------------|-------|
| `0` | `1` | Boot | — |
| `i` | (blank) | Boot | — |
| `0xCC` | `8` | Boot | Non-ASCII tag |
| `1` | `1` | Boot settings block | — |
| `[` | `0` / `1` / `4` | Boot settings block, and on change | **Data band and packet rate** (2026-12-30): bit 0 = APRS data band (menu 3-I): `[0`=A, `[1`=B; the head draws the "D" mark on that band. Bit 2 (`[4` seen) is **not** the rate the head shows: that is tag `6`. Probably the data port speed, menu 1-9-6, which the head does not show and which sends nothing when changed. Values 2 and 3 are probably the split "A:TX B:RX" / "A:RX B:TX" choices (not tested). |
| `<` | `8` | ScenarioMenu (save of menu 1-2 LEVEL 9) | Standalone tag (distinct from `<` as payload char in P<199); fires on menu item save; meaning unclear |
| `7` | `00` / `50` | Boot, PM recall | **Programmable memory in use** (2026-12-30): first digit 1-5 = PM channel, shown as `PM5` top right, 0 = none. Second digit 0 with the marker in front of `PM`; `1` = seen only with Channel Display on (see `4A`). |
| `X` | `000` | Boot, tone scan | **Blink mask of the name `R`** (2026-12-30), coded as in `H`: `??3` = all of `CT SCAN `. |
| `Y` | `000` | Boot, tone scan | Blink mask of the name `S` (Band B), as `X`. |
| ~~`6`~~ | — | — | **RESOLVED — see confirmed tags: `6` = TNC status** (`6001` fired when TNC opened, 2026-07-04) |
| ~~`m`~~ | — | — | **RESOLVED — see confirmed tags: `m` = TNC status** (`m00` fired when TNC opened, 2026-07-04) |

---

## Summary Table — Confirmed Tags Only

| Tag | Direction | Meaning |
|-----|-----------|---------|
| `d` | BODY→HEAD | Callsign / display identity |
| `N` | BODY→HEAD | VFO A display field (freq/step/tone Hz/DCS code — context-sensitive) |
| `R` | BODY→HEAD | VFO A channel/memory name |
| `O` | BODY→HEAD | VFO B display field (same encoding as N) |
| `S` | BODY→HEAD | VFO B channel/memory name |
| `P` | BODY→HEAD | VFO A memory channel / tone index (prefix-encoded) |
| `Q` | BODY→HEAD | VFO B memory channel / tone index |
| `V` | BODY→HEAD | Live boot-status / display text |
| `@` | BODY→HEAD | Band A tone mode (0=off, 1=T, 2=CT, 3=DCS) |
| `A` | BODY→HEAD | Band B tone mode (0=off, 1=T, 2=CT, 3=DCS) |
| `=` | BODY→HEAD | PTT × Control × Display state (3-bit field, 8 states; values 0-4,7 observed) |
| `0` | BODY→HEAD | Power state (00=standby/DC-applied, 01=powered on) |
| `1` | BODY→HEAD | Boot state flag (always 1; appears after d tag in state dump) |
| `;` | BODY→HEAD | Illumination/DIM level (;0=OFF, ;1=DIM1/boot, ;2=DIM2, ;3=DIM3, ;4=DIM4) |
| `2` | BODY→HEAD | Display state (20=single-band, 21=dual-band VFO, 22=menu) |
| `3` | BODY→HEAD | TNC mode (31=APRS, 32=packet) |
| `4` | BODY→HEAD | Display mode indicator |
| `5` | BODY→HEAD | Mute status (50=off, 52=on) |
| `H` | BODY→HEAD | Band A menu/selection display field |
| `I` | BODY→HEAD | Band B menu/selection display field |
| `F` | BODY→HEAD | Band A REV/ASC status (F0=normal, F1=REV, F2=ASC) |
| `G` | BODY→HEAD | Band B REV/ASC status (G0=normal, G1=REV, G2=ASC) |
| `B` | BODY→HEAD | Band A TX power (B0=High, B1=Medium/boot, B2=Low; cycle M→L→H→M) |
| `C` | BODY→HEAD | Band B TX power (same encoding as B) |
| `D` | BODY→HEAD | Band A repeater shift direction (0=simplex,1=+shift,2=−shift) |
| `E` | BODY→HEAD | Band B repeater shift direction (same encoding as D) |
| `j` | BODY→HEAD | Reverse display, menu 1-1-3 (j0=positive, j1=negative) |
| `k` | BODY→HEAD | Mode setting status (k0 confirmed linked to menu 1-5 MODE1; distinct from K) |
| `f` | BODY→HEAD | Mic key or PTT pressed (bare tag, empty payload) |
| `e` | BODY→HEAD | DEMO mode indicator (e1=demo active; demo is head-local after this) |
| `6` | BODY→HEAD | TNC status, `600x`: last digit = packet rate shown at the top right (menu 3-J), `1`=1200, `2`=9600 (confirmed on the real head 2026-12-31); digit before it: bit 1 = GPS unit selected ("GPS" left of the rate, `6021` confirmed 2026-12-31; not Sky Command), bit 0 = beacon on ("BCON" left of that; `6031` = both, on the real head 2027-01-01; `6011` not seen yet). Sent when the TNC opens and when 3-J changes |
| `m` | BODY→HEAD | Unread APRS message count |
| `T` | BODY→HEAD | APRS received-station popup (callsign + comment; display-mode 4C; T0 clears) |
| `` ` `` | BODY→HEAD | APRS packet DETAIL view (0x60; sub-indexed `` `0 ``..`` `D `` fields; via Details=0x8C) |
| `o` | BODY→HEAD | APRS packet LIST view (0x6F; `o2N` per line; via Back=0x87 from detail) |
| `p` | BODY→HEAD | GPS/position data display (APRS menu 3-4; 0xFF=no lock) |
| `z` | BODY→HEAD | APRS beacon comment/text (menu 3-9; 29-char; distinct from Z uppercase) |
| `b` | BODY→HEAD | Menu navigation position (7-char structured path) |
| `c` | BODY→HEAD | Menu value display field |
| `J` | BODY→HEAD | Band A RX/TX status (J0=closed, J1=RX/open, J2=TX) |
| `K` | BODY→HEAD | Band B RX/TX status (K0=closed, K1=RX/open, K2=TX) |
| `L` | BODY→HEAD | Band A S-meter level (L00=none, L70=full; ~100-200ms updates) |
| `m` | BODY→HEAD | Unread APRS message count |
| `Z` | BODY→HEAD | Single/dual-band display indicator (Z0=single-band, Z1=dual-band restored) |
| `0x83` | HEAD→BODY | VFO button |
| `0x84` | HEAD→BODY | MR (Memory) button |
| `0x85` | HEAD→BODY | CALL button (toggle CALL channel) |
| `0x86` | HEAD→BODY | MHz button ([F]+0x86 = Transceiver Lock/Unlock) |
| `0x87` | HEAD→BODY | [F] function key / ESC in menus |
| `0x88` | HEAD→BODY | Tone cycle button / T.sel after [F] |
| `0x89` | HEAD→BODY | REV/SHIFT physical button (REV normally; SHIFT direction after [F]) |
| `0xA7` | HEAD→BODY | [F] held at power-on — enter DEMO mode (body replies e1; 0xA7 = 0x87\|0x20) |
| `0x97` | HEAD→BODY | [F] long-hold (0x87\|0x10); seen giving display-mode `42` |
| `0x99` | HEAD→BODY | REV long-hold — ASC activate (~930ms after 0x89) |
| `0x9C` | HEAD→BODY | CTRL/OK long-hold (0x8C\|0x10); seen scrolling/refreshing the APRS packet detail view |
| `0x9D` | HEAD→BODY | VOL A long-hold — single-band display toggle Band A |
| `0x9E` | HEAD→BODY | VOL B long-hold — single-band display toggle Band B |
| `0x8A` | HEAD→BODY | LOW/STEP button |
| `0x8C` | HEAD→BODY | CTRL button / OK in menus |
| `0x8D` | HEAD→BODY | VOL A press (Band A select) |
| `0x8E` | HEAD→BODY | VOL B press (Band B select) |
| `0x8F` | HEAD→BODY | Tuning encoder (payload = step count/direction) |
| `0xC0` | HEAD→BODY | SQL A position (0x00–0x1F, 32 levels) |
| `0xC1` | HEAD→BODY | VOL A position (0x00–0x3F, 64 levels) |
| `0xC2` | HEAD→BODY | SQL B position (0x00–0x1F, 32 levels) |
| `0xC3` | HEAD→BODY | VOL B position (0x00–0x3F, 64 levels) |
| `0x0D` bare | both | Power-on sync byte |
| `0xFF` bare | both | Idle/keepalive heartbeat |
| `0xB0` bare | HEAD→BODY | End-of-burst marker |

**Confirmed: 44 BODY→HEAD tags, 25 HEAD→BODY tags/codes, 3 structural bytes.**

*New 2026-07-06 (APRS packet detail/list capture): `` ` `` (0x60, packet DETAIL view, 14 sub-indexed fields), `o` (0x6F, packet LIST view), `V`-tag incoming-packet notification, `0x9C` (CTRL/OK long-hold, detail scroll). In the APRS-popup context the soft-keys relabel: CTRL/OK(`0x8C`)=Details, F/ESC(`0x87`)=Back/ESC. Display-state `2`: `2N`=detail, `23`=list, `21`=normal.*

*New 2026-07-04 (P2 MITM live decode):*
- *BODY→HEAD: `e` (demo indicator); `6` and `m` (TNC status — fire on TNC open, were previously unidentified boot-block tags).*
- *HEAD→BODY: `0xA7` ([F] held at power-on → demo), `0x97` ([F] long-hold) — and the general **keycode modifier-bit scheme**: `|0x10`=long-hold, `|0x20`=held-at-power-on (see Button keycodes).*
- *Demo mode is head-local (graphics, DIM cycle, video-invert), establishing the head LCD supports video inversion + head-driven DIM.*
- *APRS callsign = menu 3-1 (default `NOCALL`), a register distinct from the `d` power-on message. Text-edit `c` payload: `c0NN`=cursor at position NN, `c5NN`=cursor advanced right via `0x8A`; field wrapped in `0x06 … 0x14(pad) … 0x0F` — this supersedes the earlier "c0NN = field length" reading.*
- *`T` = APRS received-station popup (callsign + comment), with display-mode `4C`; confirmed on live 144.390 RX.*
- *Still open: `[`, `7`, `X`, `Y` — did NOT move on TNC-enable OR live packet RX; only ever in the boot dump. Now believed to be APRS/TNC config latched at boot (beacon/digipeat/path/etc.), re-sent only when that setting is changed. Next: toggle those config items.*

---

## Appendix A — Complete CTCSS/Tone Table (38 tones, Kenwood standard)

Used for both Tone (T) and CTCSS (CT) modes. Index is the value in `P8 NN`/`Q8 NN` during selection. Note: 69.3 Hz is not supported on this radio.

| Idx | Hz | Idx | Hz | Idx | Hz | Idx | Hz |
|-----|----|-----|----|-----|----|-----|----|
| 1 | 67.0 | 11 | 97.4 | 21 | 136.5 | 31 | 192.8 |
| 2 | 71.9 | 12 | 100.0 | 22 | 141.3 | 32 | 203.5 |
| 3 | 74.4 | 13 | 103.5 | 23 | 146.2 | 33 | 210.7 |
| 4 | 77.0 | 14 | 107.2 | 24 | 151.4 | 34 | 218.1 |
| 5 | 79.7 | 15 | 110.9 | 25 | 156.7 | 35 | 225.7 |
| 6 | 82.5 | 16 | 114.8 | 26 | 162.2 | 36 | 233.6 |
| 7 | 85.4 | 17 | 118.8 | 27 | 167.9 | 37 | 241.8 |
| 8 | 88.5 | 18 | 123.0 | 28 | 173.8 | 38 | 250.3 |
| 9 | 91.5 | 19 | 127.3 | 29 | 179.9 | | |
| 10 | 94.8 | 20 | 131.8 | 30 | 186.2 | | |

---

## Appendix B — Complete DCS Code List (104 codes)

Displayed in `N`/`O` as a 3-digit code during DCS selection mode. Originally captured (101 codes)
by scrolling through Scenario 7 Band B; validated 2026-07-06 against the full manual table, which
added **174, 225, 431** (missed during the scroll capture) for the complete set of 104.

```
023 025 026 031 032 036 043 047 051 053 054 065 071 072 073 074
114 115 116 122 125 131 132 134 143 145 152 155 156 162 165 172 174
205 212 223 225 226 243 244 245 246 251 252 255 261 263 265 266 271 274
306 311 315 325 331 332 343 346 351 356 364 365 371
411 412 413 423 431 432 445 446 452 454 455 462 464 465 466
503 506 516 523 526 532 546 565
606 612 624 627 631 632 654 662 664
703 712 723 731 732 734 743 754
```

---

## APRS Station Icon Codes (2026-12-30)

Drawn by the head from its own set; the deck sends only the code. Menu 3-8: `c30` + code (`c3001`).
Packet detail: `` `3 `` + code + overlay character + space (`` `30ES ``); the overlay is drawn at the
icon's upper left. Frames shorter than that are ignored. 17 x 16 dots each; the exact dots are in
`tmd700_screen.spin2` (`icons`). Menu 3-8 offers 00-0E; 0F-0I were only seen for received stations or
by sending the code. Higher codes show memory contents, not icons. Demo mode has its own larger artwork (see tag `e`).

| Code | Icon | Code | Icon | Code | Icon |
|---|---|---|---|---|---|
| `00` | Kenwood W | `07` | Car | `0E` | Star (digipeater) |
| `01` | House | `08` | Motorcycle | `0F` | Diamond with G (gateway) |
| `02` | Tent | `09` | Jeep | `0G` | WX (weather) |
| `03` | Sailboat | `0A` | Recreational vehicle | `0H` | Runner |
| `04` | SSTV | `0B` | Pickup | `0I` | Triangle |
| `05` | Aircraft | `0C` | Van | | |
| `06` | Power boat | `0D` | Truck | | |

