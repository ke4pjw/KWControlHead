# How the station icons are stored

The twin-meter look of the replacement head shows a colour icon for every APRS symbol. This page describes
how the icons are packed into `tmd700_skin_twin.dat` and unpacked by the P2.

| Where | What |
|---|---|
| [`tools/skin_twin.ps1`](tools/skin_twin.ps1) | Draws the icons, packs them (`Pack`) and writes the `.dat` file. `Unpack` turns one back into a picture. |
| [`tmd700_skin.spin2`](tmd700_skin.spin2) | `decode()` picks the icon, `unpack()` draws it, `badge()` adds the light tile and the overlay character. |
| [`tests/run.ps1`](tests/run.ps1) | The test `skin_icons` compares every icon as the P2 unpacks it with a second decoder on the PC. |

There are 112 icons for the 188 symbols; related symbols share one. All are our own drawings.

## Size

| Method | 112 icons |
|---|---|
| RGB565, 32 x 32 dots, 2 bytes each | 229,376 bytes |
| 16 colours per icon, 4 bits per dot, a palette each, no runs | 61,152 bytes |
| **16 colours + difference from the row above + runs (used)** | **33,270 bytes** |

The last two include a 224-byte table of positions. A packed icon takes 116 to 460 bytes, 295 on average.
Unpacking one takes 0.45 ms at most on the P2.

Plain run-length encoding saves little here: the smoothed edges of the drawings are full of single dots.
Most rows look much like the one above, though. Storing only the difference turns everything that repeats
downwards into zeros, and those form long runs, often over many rows.

## Layout in the .dat file

**`P_ICON`**, all words low byte first:

1. One word per icon: where it starts, in bytes from the beginning of `P_ICON`.
2. The icons, one after the other, at any byte address.

**`P_MAP`**, right behind it: 188 bytes, the icon number for each symbol. First the 94 characters `!` to `~` of
the primary table (`/`), then the 94 of the alternate table (`\`, also used with an overlay character). The
first 19 icons are in the order of the radio's own icon codes `0`-`9`, `A`-`I`.

The positions of both parts are constants in `tmd700_skin.spin2`. `tools/skin_twin.ps1` prints them; copy them,
and the number of icons (`ICONS`), when the drawings change.

## One icon

**Palette:** 16 words RGB565 (32 bytes). Colour 0 is always the background. The generator joins the most
similar colours of the smoothed drawing until 16 are left; unused entries are 0.

**Dots:** a stream of half bytes, the high half of each byte first, for 32 x 32 dots from left to right and top
to bottom. If the number of half bytes is odd, a 0 is added at the end.

Each value is the colour number of the dot **XOR** the colour number of the dot above it. Above the first
row, all colour numbers count as 0.

- A value that differs from the one before it stands for one dot.
- **The same value twice in a row starts a run.** The next half byte is the length of the run minus 2. If it is
  15, the next half byte is added as well, and so on until one is not 15.
- A run does not stop at the end of a row.

So a single dot costs half a byte, and a run of any length at least one and a half.

| Run length | Half bytes after the value pair |
|---|---|
| 2 | `0` |
| 16 | `E` |
| 17 | `F 0` |
| 32 | `F F 0` |

### Example

The dots of the icon "Bar" (`/|` and `\|`) begin with the bytes `01 00 FB 10 00`:

| Half bytes | Meaning | Dots so far |
|---|---|---|
| `0` | one dot, value 0 | 1 |
| `1` | one dot, value 1 | 2 |
| `0 0 F B` | run of value 0: 2 + 15 + 11 = 28 dots | 30 |
| `1` | one dot, value 1 | 31 |
| `0 0 0` | run of value 0: 2 dots, the second already in row 2 | 33 |

In the middle of this icon, nothing changes from row to row: one run of 703 dots, about 22 rows, takes
24.5 bytes.

## Unpacking

```
above[0..31] = 0
last = none
until 1024 dots are drawn:
    value = next half byte;  n = 1
    if value = last:                     (the first dot of the run is drawn already)
        repeat  h = next half byte;  n = n + h  while h = 15
    last = value
    repeat n times:
        colour = value XOR above[column]
        above[column] = colour
        draw palette[colour];  next column, next row after 32
```

`last` is not cleared after a run: runs are as long as they can be, so the next value always differs.

## Overlay characters

They are not part of the drawings. `badge()` writes the character over the upper left corner. The digipeater
star is the exception: its white middle takes the character, or a `D` if the station sends none.
