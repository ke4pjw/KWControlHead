# Kenwood TM-D700 Control Head — Protocol RE & P2 Replacement Head

Reverse-engineering the proprietary UART protocol between the Kenwood TM-D700
control head and its RF deck, and building a [Parallax Propeller 2](https://www.parallax.com/propeller-2/)
based software replacement control head — with the longer-term goal of a generic
Kenwood aftermarket head platform.

**Author:** Terry Trapp (KE4PJW) · GitHub [@ke4pjw](https://github.com/ke4pjw)

> ⚠️ This is active research on one irreplaceable control head. All hardware work
> is non-destructive; the P2 taps the head↔deck cable inline and is transparent
> in passthrough mode.

## Current status (2026-12-31)

**A 3.5" 480×320 touch display on the P2 works as a second control head**, live beside the original
Kenwood head. It draws the radio's screens from the same data and its touch keys operate the radio.

| Part | State |
|------|-------|
| Transparent passthrough, monitor, key injection | ✅ Working |
| Main screen, function keys, memory, scan, menus, text editors | ✅ Working |
| APRS lists, messages, packet details, packet monitor, DX | ✅ Working |
| On-screen keyboard for APRS messages and the text fields of the menu | ✅ Working |
| Demo mode (hold PWR on the touch display) | ✅ Working |
| Odd split memories, clear/reset warnings, reset screen | ✅ Working |
| Screen regression tests | ✅ 376 of 376 pass |
| Live radio tests | 🔧 In progress |
| Firmware in flash | ⏳ Not yet: loaded into P2 RAM from the PC |
| Knobs and real buttons | ⏳ Not started |
| Running without the original head | ⏳ Not tested as a finished setup |

![Main screen as drawn by the P2](screen_previews/main.png)

## The protocol in one paragraph

Four wires between head (J1) and RF deck (J602): 9.65 V, GND, and two UART lines.
**57600 baud, 8N1, idle-high, CMOS 3.3 V.** Each frame is a single tag byte + an
ASCII/binary payload + `0x0D` (CR); no checksum. Idle keepalive is a bare byte
(`0xFF`, or `0x0D` polls on this unit) roughly every 1.4 s. The control head is a
**dumb display/input panel** — all radio state lives in the deck; the head reports
buttons/knobs and renders what the deck pushes. This is why the same head works on
both the TM-D700 and TS-2000. See the tag reference for the full decode
(42 BODY→HEAD tags and 24 HEAD→BODY keycodes confirmed).

## Repository contents

| File | What it is |
|------|-----------|
| [`tmd700_tag_reference.md`](tmd700_tag_reference.md) | **Complete tag / keycode reference** — the master decode. CTCSS/DCS tables, menu map, keycode modifier-bit scheme. |
| [`tmd700_protocol_re.md`](tmd700_protocol_re.md) | Hardware teardown, protocol parameters, architecture. |
| [`tmd700_p2_mitm_architecture.md`](tmd700_p2_mitm_architecture.md) | P2 MITM design spec — pin map, PC protocol, COG layout, modes. |
| [`tmd700_capture_scenarios.md`](tmd700_capture_scenarios.md) | Systematic capture scenarios used to identify tags. |
| [`tmd700_project_handoff.md`](tmd700_project_handoff.md) | Project summary / phase roadmap. |
| [`TMD700_MITM_Top.spin2`](TMD700_MITM_Top.spin2) | **P2 MITM firmware** (Spin2/PASM2) — transparent passthrough + live decoded monitor. |
| [`TMD700_Head_Top.spin2`](TMD700_Head_Top.spin2) | **Replacement head** — live radio on the touch display, touch keys, PC commands. |
| [`tmd700_screen.spin2`](tmd700_screen.spin2) / [`tmd700_demo.spin2`](tmd700_demo.spin2) | Draws the radio's screens from deck frames / the demo mode animation. |
| [`tmd700_mitm.spin2`](tmd700_mitm.spin2) | The inline tap as an object: passthrough, frame capture, injection. |
| [`ili9486_xpt2046.spin2`](ili9486_xpt2046.spin2) / [`LCD_Test_Top.spin2`](LCD_Test_Top.spin2) | Display + touch driver (fork of an OBEX driver, MIT) / its bring-up test. |
| [`tmd700_skin.spin2`](tmd700_skin.spin2) / [`tmd700_icon_format.md`](tmd700_icon_format.md) | Another look with two analog meters, chosen by holding a finger on the meters / how its station icons are packed. |
| [`tmd700_keyboard.spin2`](tmd700_keyboard.spin2) / [`tmd700_typist.spin2`](tmd700_typist.spin2) | On-screen keyboard of the message page and the text fields of the menu: its keys / writes by turning the tuning knob for you, as the radio takes no characters. |
| [`tmd700_encoder.spin2`](tmd700_encoder.spin2) | Tuning knob of our own: rotary encoder with pushbutton ([MHz], OK in menus) on `P16` (DT), `P17` (button), `P18` (CLK), powered from 3.3 V. |
| [`display_wiring.html`](display_wiring.html) | How the display is wired to the P2. |
| [`TMD700_Remote_Top.spin2`](TMD700_Remote_Top.spin2) | Monitor + remote control from the PC, without a display. |
| [`TMD700_Passthru.spin2`](TMD700_Passthru.spin2) | Minimal passthrough only, for troubleshooting. |
| [`tmd700_menu.md`](tmd700_menu.md) / [`menu_screens/`](menu_screens) | Every menu item with its values / photos of the real head. |
| [`screen_previews/`](screen_previews) | Screens as drawn by the P2. |
| [`tests/`](tests) / [`tools/`](tools) | Regression tests / PC scripts to load and control the P2. |
| [`uart_decoder.py`](uart_decoder.py) | Python decoder for Saleae CSV captures. |
| [`SPINC_BUILD.md`](SPINC_BUILD.md) / [`detect_p2.sh`](detect_p2.sh) | Spin Tools build/upload/debug pipeline + P2 COM-port auto-detect. |
| `tmd700_capture_*.log` | Raw decoded captures from the P2 MITM. |

## P2 MITM firmware

The P2 sits inline in the J1 cable. A dedicated PASM2 cog forwards every byte
transparently between head and deck (byte-exact, non-blocking) while pushing a
tagged copy into a hub ring buffer; a second cog decodes complete frames and
prints them over the DEBUG terminal:

```
HEAD: [0x83]              VFO button
HEAD: [0x8F]01            encoder one click CW
BODY: N0144.390          VFO A frequency
BODY: T10<callsign>...    received APRS station
```

Pin map (data-flow-grouped inline tap): `P0`=TX→head, `P1`=RX←deck (BODY→HEAD
repeater); `P2`=TX→deck, `P3`=RX←head (HEAD→BODY repeater). Radio links at
57600; PC/DEBUG at higher rate.

**Build & run** (Spin Tools `spinc.exe`, see [`SPINC_BUILD.md`](SPINC_BUILD.md)):

```bash
source ./detect_p2.sh
"C:/spin-tools/spinc.exe" -p $P2_PORT -d -t -r "TMD700_MITM_Top.spin2"
```

Engineering note: on an inline UART repeater, slew-limit the TX pins — they sit
next to the RX pins, and fast edges couple into them and corrupt received bytes.

## Replacement head

`TMD700_Head_Top.spin2` uses the same tap plus a common 3.5" Raspberry Pi display (ILI9486 + XPT2046) on
`P8`–`P15`. Build it **without** `-d` (DEBUG uses the PC command pin), then load it into RAM and keep the log
open:

```powershell
C:\spin-tools\spinc.exe -b -L C:\spin-tools\library\spin2 -o head TMD700_Head_Top.spin2
tools\p2remote.ps1 -Port COM3 -Binary head.binary -Log head.log -Inbox head.cmd
```

Lines added to `head.cmd` are sent as commands (`ON`, `OFF`, `KEY 87`, `UP`, `DUMP` ...); the list is at the top
of the source file. Switch the radio off before loading. After a long press of F, `KEY 8A` is the beacon key
and **transmits**.

## Regression tests

`tests/run.ps1` builds the replacement-head program, loads it into the P2 (RAM only) and feeds recorded
deck frames to a hidden copy of the screen code. Pictures (both blink phases) and touch keys are compared
with known good checksums; `tests/golden/*.png` shows what they look like. Takes about a minute and needs
only the P2 on USB. `-Radio` adds live tests with the radio (`tests/radio.txt`); they never transmit.
`-RadioOnly -Match <names>` runs just a few of them.
After a wanted change of the display: `-Update`.

## Roadmap

1. **P2 MITM bridge** — transparent passthrough, decoded monitor, injection ✅
2. **Hybrid head** — P2 drives a display alongside the original head ✅, live tests to finish
3. **Full software head** — firmware in flash, knobs and buttons, original head disconnected (next)
4. **Other radios** — TM-G707, TM-V7A and TM-733, the TS-2000 delta, then a **generic Kenwood platform** with a
   radio-type config layer

## Reference

Parallax Spin2 documentation (v54) is used as the firmware language reference but
is not redistributed here — get it from [Parallax](https://www.parallax.com/).
