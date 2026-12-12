"""Write src/gen/tables.inc: the pictures and the tables the floor kernel reads.

Pictures are drawn here as text, top row first. The kernel counts its line
number down, so each picture is written to the file bottom row first.
"""
import os
import sys

sys.path.insert(0, os.path.join(os.path.dirname(__file__), "..", "sims"))
from arcade_model import KINDS

MX, PITCH = 36, 16          # left edge of the first place, and the step to the next
ROW_H, AISLE_H = 24, 20

CABINET = """
..XXXX..
.XXXXXX.
.XmmmmX.
.XXXXXX.
XXXXXXXX
XssssssX
XssssssX
XssssssX
XssssssX
XssssssX
XssssssX
XXXXXXXX
.XXXXXX.
XXppppXX
XXXXXXXX
.XXXXXX.
.XXXXXX.
.XX..XX.
.XX..XX.
.XXXXXX.
.XXXXXX.
.XXXXXX.
XXXXXXXX
XXXXXXXX
"""

# marquee (4 wide), screen (6 by 6), panel (4 wide)
PARTS = {
    "ROCK STORM": ("X.X.", ["X...X.", "...X..", ".X....", "....XX", "X.....", "..XX.."], ".XX."),
    "MAZE MOUSE": ("XX.X", ["XXXXXX", "X....X", "X.XX.X", "X.X..X", "X...XX", "XXX.XX"], "X..X"),
    "DUSK RALLY": (".XX.", ["......", "..XX..", "..XX..", ".X..X.", ".X..X.", "X....X"], ".XX."),
    "GIRDER GUS": ("X.XX", ["XXXXX.", "....X.", ".XXXXX", ".X....", "XXXXX.", "....X."], "X.X."),
    "BUG GARDEN": ("XX..", [".XXX..", "...X.X", "X.....", "..X.X.", "X.....", "..XX.."], ".X.X"),
    "STAR PICKET": (".X.X", ["X.X.X.", ".X.X.X", "......", "X.X.X.", "......", "..XX.."], "XX.."),
    "LASER LANES": ("XXXX", ["X....X", ".X..X.", "..XX..", "..XX..", ".X..X.", "X....X"], "X.XX"),
}

SILVERBALL = """
........
XXXXXXXX
X.X..X.X
X..XX..X
X.X..X.X
XXXXXXXX
.XXXXXX.
.X....X.
.X.XX.X.
.X....X.
.XX..XX.
.X....X.
.X.X..X.
.X....X.
XX..X.XX
X......X
X.X..X.X
XXXXXXXX
XXXXXXXX
X......X
X......X
X......X
X......X
X......X
"""

EMPTY = "\n".join(["........"] * 23 + ["..X..X.."])

ATTENDANT = """
........ 00
..XXXX.. F4
.XXXXXX. F4
.XXXXXX. 3C
.XXXXXX. 3C
..XXXX.. 3C
.XXXXXX. 0E
XXXXXXXX 0E
XXXXXXXX 0E
XXXXXXXX 0E
X.XXXX.X 0E
X.XXXX.X 3C
..XXXX.. 86
..XXXX.. 86
..X..X.. 86
..X..X.. 86
..X..X.. 86
..X..X.. 86
.XX..XX. 04
........ 00
"""

KID = """
..XXX... 14
.XXXXX.. 14
.XXXXX.. 3C
..XXX... 3C
.XXXXX.. 46
XXXXXXX. 46
X.XXX.X. 46
X.XXX.X. 3C
..XXX... 88
..X.X... 88
..X.X... 88
.XX.XX.. 0E
........ 00
........ 00
........ 00
........ 00
........ 00
........ 00
........ 00
........ 00
"""


def rows(art):
    return [line.split()[0] for line in art.strip().splitlines()]


def cols(art):
    return [line.split()[1] for line in art.strip().splitlines()]


def machine(name):
    if name == "SILVERBALL":
        return rows(SILVERBALL)
    marquee, screen, panel = PARTS[name]
    out, s = [], iter(screen)
    for line in rows(CABINET):
        if "m" in line:
            line = line.replace("mmmm", marquee)
        elif "s" in line:
            line = line.replace("ssssss", next(s))
        elif "p" in line:
            line = line.replace("pppp", panel)
        out.append(line)
    return out


def emit(f, label, lines, height, as_colour=False):
    assert len(lines) == height, (label, len(lines))
    f.write(f"{label}\n")
    for line in reversed(lines):
        if as_colour:
            f.write(f"        .byte ${line}\n")
        else:
            assert len(line) == 8, (label, line)
            f.write("        .byte %" + line.replace(".", "0").replace("X", "1") + "\n")


def one_player(mask):
    """Can one player object draw children at these places? Returns its
    NUSIZ value, or None. Copies sit 16, 32 or 64 pixels apart."""
    places = [c for c in range(6) if mask >> c & 1]
    if len(places) <= 1:
        return 0
    gaps = [b - a for a, b in zip(places, places[1:])]
    return {(1,): 1, (2,): 2, (4,): 4, (1, 1): 3, (2, 2): 6}.get(tuple(gaps))


def split(mask):
    """Part of the mask one player can draw, leaving a rest another can."""
    if one_player(mask) is not None:
        return mask
    for a in sorted(range(1, 64), key=lambda a: -bin(a).count("1")):
        if a & mask == a and one_player(a) is not None and one_player(mask ^ a) is not None:
            return a
    raise ValueError(mask)


def main():
    here = os.path.dirname(os.path.abspath(__file__))
    out = os.path.join(here, "..", "src", "gen")
    os.makedirs(out, exist_ok=True)
    with open(os.path.join(out, "tables.inc"), "w") as f:
        f.write("; Made by tools/make_tables.py. Do not edit.\n\n")
        f.write(f"MX = {MX}\nROW_H = {ROW_H}\nAISLE_H = {AISLE_H}\nEMPTY_KIND = {len(KINDS)}\n\n")
        f.write("        ALIGN 256\nMachineGfx\n")
        for k, kind in enumerate(KINDS):
            emit(f, f"Machine{k}", machine(kind[0]), ROW_H)
        emit(f, f"Machine{len(KINDS)}", rows(EMPTY), ROW_H)
        f.write("MachineLo\n")
        for k in range(len(KINDS) + 1):
            f.write(f"        .byte <Machine{k}\n")
        f.write("\n        ALIGN 256\nAisleGfx\n")
        emit(f, "GfxNone", ["........"] * AISLE_H, AISLE_H)
        emit(f, "GfxAttendant", rows(ATTENDANT), AISLE_H)
        emit(f, "GfxKid", rows(KID), AISLE_H)
        emit(f, "ColAttendant", cols(ATTENDANT), AISLE_H, True)
        emit(f, "ColKid", cols(KID), AISLE_H, True)
        f.write("AisleGfxLo\n        .byte <GfxNone, <GfxAttendant, <GfxKid\n")
        f.write("AisleColLo\n        .byte <ColKid, <ColAttendant, <ColKid\n")
        f.write("\n        ALIGN 256\n; by the six-bit mask of places taken in an aisle\n")
        f.write("SplitA  ; the part of the mask the first player draws\n")
        for m in range(64):
            f.write(f"        .byte {split(m)}\n")
        f.write("DrawNu  ; NUSIZ for a mask one player can draw\n")
        for m in range(64):
            f.write(f"        .byte {one_player(m) or 0}\n")
        f.write("DrawX   ; x of the leftmost child in the mask\n")
        for m in range(64):
            first = next((c for c in range(6) if m >> c & 1), 0)
            f.write(f"        .byte {MX + PITCH * first}\n")
    flick = [m for m in range(64) if bin(m).count("1") <= 3 and one_player(m) is None]
    print(f"tables.inc written. {len(flick)} of 42 ways to seat up to three children need two players.")


if __name__ == "__main__":
    main()
