# TM-D700 Menu Map — head-side name/value table

The RF deck only sends the menu **number** (tag `b`) and the current **value** (tag `c`); the
**menu category and item names below are supplied by the head**, keyed by menu number. This table
is therefore the data source the replacement-head renderer needs to draw the menu screen:

```
<category>          <number>     ← top line   (category name + number, from b + this table)
▶<item name>                     ← item line  (item name, from b + this table)
              <value>            ← value line (from c)
ESC BACK   ↑   ↓    OK           ← menu-mode soft-keys (head-generated)
```

Source: TM-D700 instruction manual "MENU CONFIGURATION" table (pp.23–27), cross-checked against
our reverse-engineered `b`-tag menu map (`tmd700_tag_reference.md`).

**Numbering:** Group 1 (RADIO) is **3-level** (`1-L2-L3`); groups 2/3/4 are **2-level** (`G-L2`).
Level indices run `1`..`9` then `A`,`B`,… (single hex-ish char), matching the `b`-tag encoding.
`(ref)` = value is free-form / described on a manual reference page. Items marked *(US/Can)* exist
only on U.S./Canada units.

---

## What the screens look like

Observed 2026-12-30 by walking every item on the real radio (photos in `menu_screens/`).
The **Screen text** column below is the exact on-screen wording; "Item" is the manual's name.
"—" = not shown on this radio in its current setup (1-2-4/5 need the VS-3 option, 1-3-6 is
D700E-only). 1-4-3 and 1-4-4 appear only in memory-recall mode.

The menu fills the whole LCD: three lines of large text plus the soft-key row.

```
 Group level (focus 0)     Category level (focus 1)    Item level (focus 2)
 ▶RADIO          -1-1       RADIO         1- -1         DISPLAY       1-1-
                    ▶      ▶DISPLAY                    ▶CONTRAST
                                              ▶                LEVEL  8
 ESC BACK  ↑   ↓     OK    ESC BACK  ↑   ↓     OK      ESC BACK  ↑   ↓     OK
```

- **Line 1** = parent name + full menu number. **Line 2** = `▶` + highlighted name. At group level
  the group itself is on line 1 with the `▶`, and line 2 is empty.
- **The digit for the current level blinks** (blank in the sketches above).
- **A `▶` at the lower right** means "OK goes deeper". The head draws it at group and category
  level; for items 2-7 and 2-8 the deck sends it as `[0x06]` in the `c` value.
- **Line 3** = the value, exactly as padded in `c`: skip the 4 characters `c000`, then 18 columns.
- **Grid** (measured dot for dot 2026-12-30): 18 columns of 9 dots, *including* the `▶` column; menu numbers
  start at column 13 whatever their length. Large font 8 x 12 dots, small 5 x 7, short frequency digits 8 x 10.
- **Groups 2, 3 and 4** have no category level: OK goes from focus 0 to focus 2.

`b` tag = `b 0 <group> <category> <item> <focus> <sub> <cursor>`, e.g. `b0112200` = 1-1-2 at item level.

| Key | Code | Browsing | In the text editor |
|---|---|---|---|
| F | `0x87` | ESC (leave the menu, nothing saved) | BACK (nothing saved) |
| TONE | `0x88` | BACK (up one level) | **DEL** |
| REV | `0x89` | ↑ (next, higher number; wraps) | ← |
| LOW | `0x8A` | ↓ (previous; wraps) | → |
| MUTE | `0x8B` | (no label) | INS |
| CTRL | `0x8C` | OK (deeper / open / **save**) | OK (save) |

The text editor also shows CLR at the far right, beyond the six keys, plus character-set labels
in the left column (see "Changing a value").

**Changing a value** (`menu_screens/edit_screens.jpg`)
- Level / list / icon (focus 3): same screen, but the value blinks and the menu number is steady.
- Time and date (focus 3): same layout, value on line 3.
- Short text (focus 4): text between `▶` (`0x06`) and `◀` (`0x0F`) on line 3; editor soft-keys.
- Long text, e.g. 3-B (focus 4): item name moves to line 1, and the text fills four lines of small
  type; `0x14` is an unused position, drawn as a low dash.
- 1-1-5 KEY FUNC (focus 5): a small-type table of the soft-key labels for the normal, [F] and
  [F](1s) sets. No `c` value was logged for it, so the head probably draws it itself.
- 3-4 MY POSITION: name moves to line 1; position name, latitude, longitude and grid square in small type.
- 1-9-7 RESET opens as an ordinary value screen showing `NO`.
- 2-8 TX MODE shows `CONFIRMING` while it looks for the VC-H1, then returns. 2-7 stays on the same screen without one.
- Side keys in the text editor (left column; the label at the top left is only an indicator, `0x85` did nothing): VFO `0x83` = CHAR (pick a character), MR `0x84` = A/a,
  MNU `0x82` leaves the menu without saving. CLR is `0x8D` (Vol A press).

---

## Group 1 — RADIO  (3-level)

### 1-1 DISPLAY
| No. | Item | Screen text | Selections | Default |
|-----|------|-------------|-----------|---------|
| 1-1-1 | Power-ON Message | `POWER-ON MSG` | text | `HELLO !!` |
| 1-1-2 | Contrast | `CONTRAST` | Level 1–16 | Level 8 |
| 1-1-3 | Reverse mode | `REVERSE MODE` | Positive / Negative | Positive |
| 1-1-4 | Auto Dimmer Change | `AUTO DIMMER` | ON / OFF | OFF |
| 1-1-5 | Multi-function button | `KEY FUNC` | Mode 1 / 2 / 3 | Mode 1 |

### 1-2 AUDIO
| No. | Item | Screen text | Selections | Default |
|-----|------|-------------|-----------|---------|
| 1-2-1 | Beep volume | `BEEP VOLUME` | Level 1–7 / OFF | Level 5 |
| 1-2-2 | Key Beep | `KEY BEEP` | ON / OFF | ON |
| 1-2-3 | Speaker configuration | `SPEAKER` | Mode 1 / 2 | Mode 1 |
| 1-2-4 | Voice Synthesizer *(VS-3 opt.)* | — | English / APRS only / Japanese / OFF | OFF |
| 1-2-5 | Voice volume *(VS-3 opt.)* | — | Level 1–7 | Level 5 |

### 1-3 TX/RX
| No. | Item | Screen text | Selections | Default |
|-----|------|-------------|-----------|---------|
| 1-3-1 | Programmable VFO | `PROGRAMMABLE VFO` | (ref) | — |
| 1-3-2 | S-meter Squelch | `S-METER SQUELCH` | ON / OFF | OFF |
| 1-3-3 | Squelch hang time | `SQUELCH HANG TIME` | 125 / 250 / 500 msec / OFF | OFF |
| 1-3-4 | FM/AM mode | `FM/AM MODE` | FM / AM | (ref) |
| 1-3-5 | Advanced Intercept Point | `VHF AIP` | ON / OFF | OFF |
| 1-3-6 | TX/RX deviation *(D700E only)* | — | Wide / Narrow | Wide |

### 1-4 MEMORY
| No. | Item | Screen text | Selections | Default |
|-----|------|-------------|-----------|---------|
| 1-4-1 | Auto PM Channel Store | `AUTO PM STORE` | ON / OFF | ON |
| 1-4-2 | Channel Display | `CHANNEL DISPLAY` | ON / OFF | OFF |
| 1-4-3 | Memory Channel Lockout | `LOCKOUT` | ON / OFF | OFF |
| 1-4-4 | Memory channel name | `MEMORY NAME` | text | — |

### 1-5 DTMF
| No. | Item | Screen text | Selections | Default |
|-----|------|-------------|-----------|---------|
| 1-5-1 | Number Store | `STORE` | (ref) | — |
| 1-5-2 | TX speed | `TX SPEED` | Fast / Slow | Fast |
| 1-5-3 | Pause | `PAUSE` | 100 / 250 / 500 / 750 / 1000 / 1500 / 2000 msec | 500 msec |

### 1-6 TNC
| No. | Item | Screen text | Selections | Default |
|-----|------|-------------|-----------|---------|
| 1-6-1 | Data band | `DATA BAND` | (ref) | Band A |
| 1-6-2 | DCD sense | `DCD SENSE` | A & B bands / Data (RX) band | Data (RX) band |
| 1-6-3 | Time | `TIME` | (ref) | — |
| 1-6-4 | Date | `DATE` | (ref) | — |
| 1-6-5 | Time zone | `TIME ZONE` | (ref) | — |

### 1-7 REPEATER
| No. | Item | Screen text | Selections | Default |
|-----|------|-------------|-----------|---------|
| 1-7-1 | Offset frequency | `OFFSET FREQUENCY` | 0.00–29.95 MHz (50 kHz steps) | (ref) |
| 1-7-2 | Automatic Repeater Offset | `AUTO OFFSET` | ON / OFF | ON |
| 1-7-3 | Call Button Function | `1750 KEY` | Call / 1750 Hz TX | Call |
| 1-7-4 | TX Hold | `TX HOLD` | ON / OFF | OFF |
| 1-7-5 | Repeater Hold *(US/Can)* | `REPEATER HOLD` | ON / OFF | OFF |
| 1-7-6 | Repeater function *(US/Can)* | `REPEATER` | Locked-band / Cross-band / OFF | OFF |

### 1-8 MIC
| No. | Item | Screen text | Selections | Default |
|-----|------|-------------|-----------|---------|
| 1-8-1 | Mic PF Key | `PF1(PF)` | (ref) | A/B |
| 1-8-2 | Mic MR Key | `PF2(MR)` | (ref) | MR |
| 1-8-3 | Mic VFO Key | `PF3(VFO)` | (ref) | VFO |
| 1-8-4 | Mic CALL Key | `PF4(CALL)` | (ref) | CALL *(D700E: 1750 Hz Tone)* |
| 1-8-5 | Microphone Control | `MIC CONTROL` | ON / OFF | OFF |
| 1-8-6 | DTMF Monitor | `DTMF MONITOR` | ON / OFF | OFF |

### 1-9 AUX
| No. | Item | Screen text | Selections | Default |
|-----|------|-------------|-----------|---------|
| 1-9-1 | Scan Resume | `SCAN RESUME` | Time-Operated / Carrier-Operated / Seek | Time-Operated |
| 1-9-2 | Number of Channels for Visual Scan | `VISUAL SCAN` | 31 / 61 / 91 / 181 | 61 |
| 1-9-3 | Automatic Power Off (APO) | `APO` | ON / OFF | OFF |
| 1-9-4 | Time-Out Timer (TOT) | `TOT` | 3 / 5 / 10 minutes | 10 minutes |
| 1-9-5 | COM port | `COM PORT` | 9600 / 19200 / 38400 / 57600 bps | 9600 bps |
| 1-9-6 | Data port | `DATA SPEED` | 1200 / 9600 bps | 1200 bps |
| 1-9-7 | Reset | `RESET` | (ref) | — |

### 1-A REMOTE CON  *(US/Can)*
| No. | Item | Screen text | Selections | Default |
|-----|------|-------------|-----------|---------|
| 1-A-1 | Secret code | `CODE` | (ref) | 000 |
| 1-A-2 | Acknowledgement | `ANSWER BACK` | ON / OFF | OFF |
| 1-A-3 | Remote Control | `CONTROL` | ON / OFF | OFF |

---

## Group 2 — SSTV  (2-level)

| No. | Item | Screen text | Selections | Default |
|-----|------|-------------|-----------|---------|
| 2-1 | My call sign | `MY CALLSIGN` | (ref) | — |
| 2-2 | Color for call sign | `CALLSIGN COLOR` | White / Black / Blue / Red / Magenta / Green / Cyan / Yellow | White |
| 2-3 | Message | `MESSAGE` | (ref) | — |
| 2-4 | Color for message | `MESSAGE COLOR` | (8 colors, as 2-2) | White |
| 2-5 | RSV report | `RSV` | (ref) | — |
| 2-6 | Color for RSV report | `RSV COLOR` | (8 colors, as 2-2) | White |
| 2-7 | Superimposition Execute | `SUPERIMPOSE` | (ref) | — |
| 2-8 | SSTV mode | `TX MODE` | (ref) | — |
| 2-9 | VC-H1 Control | `VC SHUTTER` | ON / OFF | OFF |

---

## Group 3 — APRS  (2-level)

| No. | Item | Screen text | Selections | Default |
|-----|------|-------------|-----------|---------|
| 3-1 | My call sign | `MY CALLSIGN` | (ref) | — |
| 3-2 | GPS receiver | `GPS UNIT` | Not used / NMEA / NMEA96 | Not used |
| 3-3 | Waypoint | `WAYPOINT` | (ref) | OFF |
| 3-4 | My position | `MY POSITION` | (ref) | — |
| 3-5 | Position Ambiguity | `POS AMBIGUITY` | 1 / 2 / 3 / 4 digits / OFF | OFF |
| 3-6 | Position comment | `POSITION COMMENT` | (ref) | Off Duty |
| 3-7 | Reception restriction distance | `POSITION LIMIT` | 10–2500 (steps of 10) / OFF | OFF |
| 3-8 | Station icon | `STATION ICON` | (ref) | — |
| 3-9 | Status text | `STATUS TEXT` | (ref) | — |
| 3-A | Status text transmit rate | `STATUS TX RATE` | (ref) | OFF |
| 3-B | Packet path | `PACKET PATH` | (ref) | RELAY,WIDE |
| 3-C | Packet transmit method | `PACKET TX` | Manual / PTT / Auto | Manual |
| 3-D | Packet transmit interval | `TX INTERVAL` | 0.2 / 0.5 / 1 / 2 / 3 / 5 / 10 / 20 / 30 minutes | 3 minutes |
| 3-E | Group code | `UNPROTOCOL` | (ref) | APK101 |
| 3-F | Beep | `BEEP` | Mine / All new / All / OFF | All |
| 3-G | Unit for distance | `MILE/KILOMETER` | Mile / Kilometer | Kilometer *(US/Can: Mile)* |
| 3-H | Unit for temperature | `TEMPERATURE` | °F / °C | °C *(US/Can: °F)* |
| 3-I | Data band | `DATA BAND` | (ref) | Band A |
| 3-J | Packet transfer rate | `PACKET SPEED` | 1200 / 9600 bps | 1200 bps |
| 3-K | Digipeater | `DIGIPEATER` | ON / OFF | OFF |
| 3-L | Digipeating path | `UIDIGI` | (ref) | RELAY |
| 3-M | Auto Answer Reply | `AUTO MSG REPLY` | ON / OFF | OFF |
| 3-N | Reply message | `REPLY MSG` | (ref) | — |
| 3-O | Bulletin group | `BLN GROUP` | (ref) | — |
| 3-P | Message group | `MSG GROUP` | (ref) | — |

---

## Group 4 — SKY COMMAND  *(US/Can)*  (2-level)

| No. | Item | Screen text | Selections | Default |
|-----|------|-------------|-----------|---------|
| 4-1 | Commander call sign | `CMD CALLSIGN` | (ref) | — |
| 4-2 | Transporter call sign | `TRP CALLSIGN` | (ref) | — |
| 4-3 | Tone frequency | `TONE FREQUENCY` | (ref) | 88.5 Hz |
| 4-4 | Sky Command mode | `SKY COMMAND` | Commander / Transporter / OFF | OFF |

---

## Choices exactly as shown

Read from the radio 2026-12-30 by stepping through each item without saving; in the order the
`↑` key gives them, starting at the value then set. `3-6` includes `EMERGENCY !` - take care when testing.

| No. | Choices |
|---|---|
| 1-1-2 | `LEVEL  1 ... LEVEL 16 (does not wrap)` |
| 1-1-3 | `POSITIVE`, `NEGATIVE` |
| 1-1-4 | `OFF`, `ON` |
| 1-2-1 | `LEVEL 5`, `LEVEL 6`, `LEVEL 7`, `OFF`, `LEVEL 1`, `LEVEL 2`, `LEVEL 3`, `LEVEL 4` |
| 1-2-2 | `ON`, `OFF` |
| 1-2-3 | `MODE1`, `MODE2` |
| 1-3-2 | `OFF`, `ON` |
| 1-3-3 | `OFF`, `125 ms`, `250 ms`, `500 ms` |
| 1-3-4 | `FM`, `AM` |
| 1-3-5 | `OFF`, `ON` |
| 1-4-1 | `ON`, `OFF` |
| 1-4-2 | `OFF`, `ON` |
| 1-5-2 | `FAST`, `SLOW` |
| 1-5-3 | `500 ms`, `750 ms`, `1000 ms`, `1500 ms`, `2000 ms`, `100 ms`, `250 ms` |
| 1-6-1 | `A`, `B`, `A:TX B:RX`, `A:RX B:TX` |
| 1-6-2 | `DATA (RX) BAND`, `A AND B BANDS` |
| 1-7-2 | `ON`, `OFF` |
| 1-7-3 | `CALL`, `1750` |
| 1-7-4 | `OFF`, `ON` |
| 1-7-5 | `OFF`, `ON` |
| 1-7-6 | `OFF`, `LOCKED-BAND`, `CROSS-BAND` |
| 1-8-1 | see list below |
| 1-8-2 | see list below |
| 1-8-3 | see list below |
| 1-8-4 | see list below |
| 1-8-5 | `OFF`, `ON` |
| 1-8-6 | `OFF`, `ON` |
| 1-9-1 | `TIME`, `CARRIER`, `SEEK` |
| 1-9-2 | `MODE 2: 61ch`, `MODE 3: 91ch`, `MODE 4:181ch`, `MODE 1: 31ch` |
| 1-9-3 | `OFF`, `ON` |
| 1-9-4 | `10 min`, `3 min`, `5 min` |
| 1-9-5 | `9600 bps`, `19200 bps`, `38400 bps`, `57600 bps` |
| 1-9-6 | `1200 bps`, `9600 bps` |
| 1-A-2 | `OFF`, `ON` |
| 1-A-3 | `OFF`, `ON` |
| 2-2 | `WHITE`, `BLACK`, `BLUE`, `RED`, `MAGENTA`, `GREEN`, `CYAN`, `YELLOW` |
| 2-9 | `OFF`, `ON` |
| 3-2 | `NOT USED`, `NMEA`, `NMEA96` |
| 3-3 | `OFF`, `6 DIGITS NMEA`, `7 DIGITS NMEA`, `8 DIGITS NMEA`, `9 DIGITS NMEA`, `6 DIGITS MAGELLAN`, `DGPS` |
| 3-5 | `OFF`, `1 DIGIT`, `2 DIGITS`, `3 DIGITS`, `4 DIGITS` |
| 3-6 | `Off Duty`, `Enroute`, `In Service`, `Returning`, `Committed`, `Special`, `PRIORITY`, `CUSTOM 0`, `CUSTOM 1`, `CUSTOM 2`, `CUSTOM 3`, `CUSTOM 4`, `CUSTOM 5`, `CUSTOM 6`, `EMERGENCY !` |
| 3-7 | `OFF`, `10 mi, 20 mi ... (steps of 10)` |
| 3-A | `OFF`, `1/1`, `1/2`, `1/3`, `1/4`, `1/5`, `1/6`, `1/7`, `1/8` |
| 3-C | `MANUAL`, `PTT`, `AUTO` |
| 3-D | `3 min`, `5 min`, `10 min`, `20 min`, `30 min`, `0.2 min`, `0.5 min`, `1 min`, `2 min` |
| 3-F | `ALL`, `OFF`, `MINE`, `ALL NEW` |
| 3-G | `mile`, `km` |
| 3-H | `°F`, `°C` |
| 3-J | `1200 bps`, `9600 bps` |
| 3-K | `OFF`, `ON` |
| 3-M | `OFF`, `ON` |
| 4-4 | `OFF`, `COMMANDER`, `TRANSPORTER` |

Mic key functions (1-8-1 to 1-8-4), from `A/B`: `MONITOR`, `ENTER`, `VOICE`, `1750`, `PM`, `MENU`, `VFO`, `MR`, `CALL`, `MHz`, `TONE`, `REV`, `LOW`, `MUTE`, `CTRL`, `PM.IN`, `A.B.C.`, `M>V`, `M.IN`, `C.IN`, `LOCK`, `T.SEL`, `SHIFT`, `STEP`, `VISUAL`, `DIM`, `SUB-BAND SEL`, `DX`, `TNC`, `LIST`, `P.MON`, `BCON`, `MSG`. The list may continue past `MSG`.

---

## Notes cross-linking to the protocol RE

- **`3-J` Packet transfer rate** is the rate the head shows at the top right (tag `6`, last digit).
  `1-9-6` is the speed of the rear DATA port and is not shown. (`1-9-5` COM port is the *PC* port rate,
  separate.)
- **`1-A` REMOTE CON → `1-A-3` Remote Control (ON/OFF)** is the source of the `S…REMOTE CON`
  VFO-B display we chased; a Kenwood remote-control feature, not a fault.
- **`4-4` Sky Command mode → Commander / Transporter (OFF)** is the "SKYTRP" (SkyCommand Transporter)
  mode. Both this and `1-A-3` put the radio into a locked-down "goofy" state for normal APRS use.
- The APRS group `3-1`…`3-P` matches the reverse-engineered `b`-tag menu map exactly
  (`3-1` MY CALLSIGN, `3-4` GPS/`p` tag, `3-9` status text/`z` tag, `3-B` WIDE path, etc.).
