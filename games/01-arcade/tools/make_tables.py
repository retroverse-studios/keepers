"""Write src/gen/tables.inc: the pictures and the tables the floor kernel reads.

Pictures are drawn here as text, top row first. The kernel counts its line
number down, so each picture is written to the file bottom row first.
"""
import os
import sys

sys.path.insert(0, os.path.join(os.path.dirname(__file__), "..", "sims"))
import arcade_model as A
from arcade_model import KINDS
from scenario import TEST_FLOOR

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

FULL = """
........
........
........
...XX...
..XXXX..
.XX..XX.
.XX.....
.XX.....
..XXX...
...XXX..
.....XX.
.....XX.
.XX..XX.
..XXXX..
...XX...
........
..XXXX..
.XXXXXX.
XXXXXXXX
XXXXXXXX
.XXXXXX.
..XXXX..
........
........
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

WORKING = """
X......X 3C
X.XXXX.X 3C
XXXXXXXX F4
.XXXXXX. 3C
.XXXXXX. 3C
..XXXX.. 3C
.XXXXXX. 0E
.XXXXXX. 0E
.XXXXXX. 0E
.XXXXXX. 0E
..XXXX.. 0E
..XXXX.. 0E
..XXXX.. 86
..XXXX.. 86
..X..X.. 86
..X..X.. 86
..X..X.. 86
..X..X.. 86
.XX..XX. 04
........ 00
"""

FONT = {
    "0": "XXX X.X X.X X.X XXX", "1": ".X. XX. .X. .X. XXX", "2": "XXX ..X XXX X.. XXX",
    "3": "XXX ..X .XX ..X XXX", "4": "X.X X.X XXX ..X ..X", "5": "XXX X.. XXX ..X XXX",
    "6": "XXX X.. XXX X.X XXX", "7": "XXX ..X ..X .X. .X.", "8": "XXX X.X XXX X.X XXX",
    "9": "XXX X.X XXX ..X XXX", " ": "... ... ... ... ...", "$": ".XX XX. .X. .XX XX.",
    "-": "... ... XXX ... ...", "A": ".X. X.X XXX X.X X.X", "B": "XX. X.X XX. X.X XX.",
    "C": ".XX X.. X.. X.. .XX", "D": "XX. X.X X.X X.X XX.", "E": "XXX X.. XX. X.. XXX",
    "F": "XXX X.. XX. X.. X..", "G": ".XX X.. X.X X.X .XX", "J": "..X ..X ..X X.X .X.",
    "L": "X.. X.. X.. X.. XXX", "M": "X.X XXX XXX X.X X.X", "N": "XX. X.X X.X X.X X.X",
    "O": ".X. X.X X.X X.X .X.", "P": "XX. X.X XX. X.. X..", "R": "XX. X.X XX. X.X X.X",
    "S": ".XX X.. .X. ..X XX.", "T": "XXX .X. .X. .X. .X.", "U": "X.X X.X X.X X.X XXX",
    "V": "X.X X.X X.X X.X .X.", "Y": "X.X X.X .X. .X. .X.", "H": "X.X X.X XXX X.X X.X",
    "I": "XXX .X. .X. .X. XXX", "K": "X.X X.X XX. X.X X.X", "Q": ".X. X.X X.X XXX .XX",
    "W": "X.X X.X XXX XXX X.X", "X": "X.X X.X .X. X.X X.X", "Z": "XXX ..X .X. X.. XXX",
}


def cell(pair):
    """Two characters as one 8-dot cell: five bytes, bottom row first."""
    a, b = (FONT[c].split() for c in pair)
    rows = [int((a[r] + "." + b[r] + ".").replace(".", "0").replace("X", "1"), 2) for r in range(5)]
    return tuple(reversed(rows))


class Cells:
    """The strip's pictures, each stored once, and tables that point at them."""

    def __init__(self):
        self.order, self.groups = [], []

    def group(self, label, pairs):
        for p in pairs:
            if cell(p) not in self.order:
                self.order.append(cell(p))
        self.groups.append((label, [self.order.index(cell(p)) for p in pairs]))

    def emit(self, f, cell_name="Cell"):
        f.write("\n        ALIGN 256\n; Cells of two characters. None crosses a page: the text loop\n; counts on five cycles for each read.\n")
        for i, c in enumerate(self.order):
            if i and i % 51 == 0:
                f.write("        .byte 0\n")
            f.write(f"{cell_name}{i}  .byte " + ", ".join(f"${v:02X}" for v in c) + "\n")
        for label, idx in self.groups:
            for half, op in (("Lo", "<"), ("Hi", ">")):
                f.write(f"{label}{half}\n")
                for i in range(0, len(idx), 8):
                    f.write("        .byte " + ", ".join(f"{op}{cell_name}{j}" for j in idx[i:i + 8]) + "\n")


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


def table(f, label, values, note=""):
    f.write(f"{label}" + (f"  ; {note}" if note else "") + "\n")
    for i in range(0, len(values), 8):
        f.write("        .byte " + ", ".join(str(v) for v in values[i:i + 8]) + "\n")


def emit_lines(f, lines, prefix):
    """Thirty bytes a line, eight lines a page, so no line crosses a page."""
    f.write("\n        ALIGN 256\n")
    for i, (name, text) in enumerate(lines):
        assert len(text) == 12, text
        if i and i % 8 == 0:
            f.write("        ALIGN 256\n")
        f.write(f"LINE_{name} = {i}\n{prefix}{i}   ; \"{text}\"\n")
        for c in range(6):
            f.write("        .byte " + ", ".join(f"${v:02X}" for v in cell(text[2 * c:2 * c + 2])) + "\n")
    f.write(f"{prefix}Lo\n        .byte " + ", ".join(f"<{prefix}{i}" for i in range(len(lines))) + "\n")
    f.write(f"{prefix}Hi\n        .byte " + ", ".join(f">{prefix}{i}" for i in range(len(lines))) + "\n")


def number_cells(cells, prefix):
    """The three cells a number is shown in: see NumDisp in the cartridge."""
    # by 11 * (below zero) + thousands digit, where 10 means no digit;
    # 22 is an empty cell, for a number with no dollar sign
    # with no digit the sign moves right, to sit against the number: " $3500"
    cells.group(prefix + "Sign", [sign + d if d != " " else " " + sign
                                  for sign in "$-" for d in "0123456789 "] + ["  "])
    # by a BCD byte; $A0 + d is a lone digit, $AA nothing
    pair = ["  "] * 0xAB
    for v in range(100):
        pair[v // 10 * 16 + v % 10] = f"{v:02d}"
    for d in range(10):
        pair[0xA0 + d] = f" {d}"
    cells.group(prefix + "Pair", pair)
    # 10 is an empty cell; 11 is nought, which has no second digit
    cells.group(prefix + "Last", [f"{d}0" for d in range(10)] + ["  ", " 0"])


def main():
    here = os.path.dirname(os.path.abspath(__file__))
    out = os.path.join(here, "..", "src", "gen")
    os.makedirs(out, exist_ok=True)
    with open(os.path.join(out, "tables0.inc"), "w") as f:
        f.write("; Made by tools/make_tables.py. Do not edit. The floor's pictures, slice 0.\n\n")
        f.write(f"ATT_X0 = {MX - PITCH}\nMX = {MX}\nROW_H = {ROW_H}\nAISLE_H = {AISLE_H}\nEMPTY_KIND = {len(KINDS)}\n\n")
        f.write("        ALIGN 256\nMachineGfx\n")
        for k, kind in enumerate(KINDS):
            emit(f, f"Machine{k}", machine(kind[0]), ROW_H)
        emit(f, f"Machine{len(KINDS)}", rows(EMPTY), ROW_H)
        emit(f, "MachineFull", rows(FULL), ROW_H)
        f.write("; By kind. Add $20 and a machine with a full coin box shows the coin sign;\n")
        f.write("; add $80 and a broken machine shows nothing. The kernel adds them on\n")
        f.write("; alternate spells, so one flashes and the other blinks.\n")
        n = len(KINDS)
        lo = [f"<Machine{n}"] * 0xA9
        for k in range(n + 1):
            lo[k] = f"<Machine{k}"
        for k in range(n):
            lo[0x20 + k] = "<MachineFull"
        f.write("MachineLo\n")
        for i in range(0, len(lo), 8):
            f.write("        .byte " + ", ".join(lo[i:i + 8]) + "\n")
        f.write("\n        ALIGN 256\nAisleGfx\n")
        emit(f, "GfxNone", ["........"] * AISLE_H, AISLE_H)
        emit(f, "GfxAttendant", rows(ATTENDANT), AISLE_H)
        emit(f, "GfxKid", rows(KID), AISLE_H)
        emit(f, "GfxWorking", rows(WORKING), AISLE_H)
        emit(f, "ColAttendant", cols(ATTENDANT), AISLE_H, True)
        emit(f, "ColKid", cols(KID), AISLE_H, True)
        f.write("AisleGfxLo\n        .byte <GfxNone, <GfxAttendant, <GfxKid, <GfxWorking\n")
        f.write("AisleColLo\n        .byte <ColKid, <ColAttendant, <ColKid, <ColAttendant\n")
    with open(os.path.join(out, "tables8.inc"), "w") as f:
        f.write("; Made by tools/make_tables.py. Do not edit. Who draws whom, slice 12.\n\n")
        f.write("        ALIGN 256\n; by the six-bit mask of places taken in an aisle\n")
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
        table(f, "ColX", [MX - PITCH + PITCH * c for c in range(8)], "the attendant's x by column")


    with open(os.path.join(out, "tables1.inc"), "w") as f:
        f.write("; Made by tools/make_tables.py. Do not edit. The rules' tables, slice 1.\n")
        # ---- the rules' numbers, from the Python version
        c = {"PATIENCE": A.PATIENCE, "PLAY_TICKS": A.PLAY_TICKS, "FIX_TICKS": A.FIX_TICKS,
             "EMPTY_TICKS": A.EMPTY_TICKS, "STEP_BUSY": A.STEP_TICKS - 1, "AISLE_BUSY": A.AISLE_TICKS - 1,
             "FIX_COST_T": A.FIX_COST // 10, "POWER_T": A.POWER // 10,
             "BOX_MAX": A.BOX_MAX, "PEST_TICKS": A.PEST_TICKS,
             "PEST_HARM": A.PEST_HARM, "DRAW_OVER": A.DRAW_OVER, "DEAR": A.DEAR, "START_DEBT_T": A.START_DEBT // 10, "MAX_KIDS": A.MAX_KIDS, "AISLE_KIDS": A.AISLE_KIDS,
             "MONTHS": A.MONTHS, "TICKS_PER_DAY": A.TICKS_PER_DAY, "DAYS_PER_MONTH": A.DAYS_PER_MONTH}
        assert A.DRAW_PER == 2, "DayStart halves the floor's draw"
        assert A.COIN == 10 and A.POWER == 20, "the cartridge counts money in tens and power as 2 a machine"
        f.write("\n")
        for k, v in c.items():
            f.write(f"{k} = {v}\n")

        f.write("\n        ALIGN 256\n")
        table(f, "DemandTab", A.DEMAND)
        table(f, "RentTab", [lv["rent"][m // 12] // 10 for lv in A.LEVELS for m in range(A.MONTHS)],
              "tens of dollars; 36 months for each level")
        table(f, "LevelBase", [0, A.MONTHS, 2 * A.MONTHS])
        table(f, "StartCashLo", [lv["start_cash"] // 10 & 255 for lv in A.LEVELS])
        table(f, "StartCashHi", [lv["start_cash"] // 10 >> 8 for lv in A.LEVELS])
        table(f, "CreditLo", [lv["credit"] // 10 & 255 for lv in A.LEVELS])
        table(f, "CreditHi", [lv["credit"] // 10 >> 8 for lv in A.LEVELS])
        table(f, "StartKinds", [len(KINDS) if not f_ else f_[0] | (16 if f_[1] == 2 else 0) for f_ in TEST_FLOOR],
              "the test floor, sims/scenario.py")
    with open(os.path.join(out, "tables7.inc"), "w") as f:
        f.write("; Made by tools/make_tables.py. Do not edit. The tables of the rules in the last slice.\n")
        table(f, "WearTab", [k[5] for k in KINDS])
        table(f, "PestChance", [lv["pest_chance"] for lv in A.LEVELS])
        table(f, "WalkTab", [4 + 2 * (s % 6) + 4 * (2 - s // 6) for s in range(18)],
              "ticks from the door to each place")
        table(f, "RowOf", [s // 6 for s in range(18)])
        table(f, "ColBit", [1 << (s % 6) for s in range(18)])
        table(f, "RowBase", [0, 6, 12])
        table(f, "FixedConds", A.FIXED_CONDS, "the condition a repair restores, by repairs so far")
    with open(os.path.join(out, "tables2.inc"), "w") as f:
        f.write("; Made by tools/make_tables.py. Do not edit. Words and numbers, slice 2.\n")
        # ---- the status strip: "JAN 81 $3500", twelve characters in six cells
        months = "JAN FEB MAR APR MAY JUN JUL AUG SEP OCT NOV DEC".split()
        cells = Cells()
        cells.group("StMonA", [m[:2] for m in months])
        cells.group("StMonB", [m[2] + " " for m in months])
        cells.group("StYear", ["81", "82", "83"])
        number_cells(cells, "St")
        cells.emit(f)
        emit_lines(f, [("CLOSED", "   CLOSED   "), ("SURVIVED", " STILL OPEN "), ("SOLD", "    SOLD    ")], "Line")
        table(f, "MonOf", [m % 12 for m in range(A.MONTHS)])
        table(f, "YearOf", [m // 12 for m in range(A.MONTHS)])

    with open(os.path.join(out, "pulltab.inc"), "w") as f:
        f.write("; Made by tools/make_tables.py. Do not edit. Eight kinds a month, 36 months: the end of slices 1 and 4.\n")
        for m in range(A.MONTHS):
            f.write("        .byte " + ", ".join(str(A.pull_of(k, m)) for k in range(8)) + "\n")
    with open(os.path.join(out, "tables4.inc"), "w") as f:
        f.write("; Made by tools/make_tables.py. Do not edit. The shop's sums, slice 4.\n")
        out_months = [max(0, k[1]) for k in KINDS]
        assert out_months == sorted(out_months), "the shop counts on kinds coming out in order"
        resale = [A.resale(k, m) // 10 for m in range(A.MONTHS) for k in range(8)]
        assert all(0 < r < 256 for r in resale)
        assert all(A.cost(k, m) == 2 * A.resale(k, m) for m in range(A.MONTHS) for k in range(8))
        table(f, "Resale4", resale, "tens of dollars; a machine costs twice this")
        table(f, "OutTab", out_months, "the month each kind comes out")
        table(f, "Rent4", [lv["rent"][m // 12] // 10 for lv in A.LEVELS for m in range(A.MONTHS)], "RentTab again")
        table(f, "LevelBase4", [0, A.MONTHS, 2 * A.MONTHS])
        table(f, "Credit4Lo", [lv["credit"] // 10 & 255 for lv in A.LEVELS])
        table(f, "Credit4Hi", [lv["credit"] // 10 >> 8 for lv in A.LEVELS])
        table(f, "Bit4", [1 << k for k in range(8)])
        table(f, "Rank4Lo", [w // 10 & 255 for w in A.RANK_WORTH[1:]], "tens of dollars")
        table(f, "Rank4Hi", [w // 10 >> 8 for w in A.RANK_WORTH[1:]])
        table(f, "YearOf4", [m // 12 for m in range(A.MONTHS)])

    with open(os.path.join(out, "tables5.inc"), "w") as f:
        f.write("; Made by tools/make_tables.py. Do not edit. Labels, numbers and pictures, slice 6.\n")
        cells = Cells()
        number_cells(cells, "Nm")
        cells.emit(f, "NCell")
        f.write("\n        ALIGN 256\n; labels: the left half of a line, with a number to its right\n")
        labels = ["CASH", "DEBT", "COST", "COINS", "PULL", "SELL", "OWNED", "COND", "FIXES",
                  "RENT", "TAKEN", "LAST", "WORTH", "MONTHS"]
        assert len(labels) * 15 <= 256
        for i, name in enumerate(labels):
            text = name.ljust(6)
            f.write(f"LAB_{name} = {i}\nLab{i}    ; \"{text}\"\n")
            for c in range(3):
                f.write("        .byte " + ", ".join(f"${v:02X}" for v in cell(text[2 * c:2 * c + 2])) + "\n")
        f.write("LabLo\n        .byte " + ", ".join(f"<Lab{i}" for i in range(len(labels))) + "\n")
        f.write("LabHi\n        .byte " + ", ".join(f">Lab{i}" for i in range(len(labels))) + "\n")
        f.write("\n        ALIGN 256\n; the machines again, for the shop's picture\n")
        for k, kind in enumerate(KINDS):
            emit(f, f"ShopPic{k}", machine(kind[0]), ROW_H)
        f.write("ShopPicLo\n        .byte " + ", ".join(f"<ShopPic{k}" for k in range(len(KINDS))) + "\n")
        f.write("ShopPicHi\n        .byte " + ", ".join(f">ShopPic{k}" for k in range(len(KINDS))) + "\n")

    with open(os.path.join(out, "tables6.inc"), "w") as f:
        f.write("; Made by tools/make_tables.py. Do not edit. Lines of words for the shop, the end screen and the code's, slice 7.\n")
        f.write(f"GOOD_NAME = {A.GOOD_NAME}\nALL_KINDS = {(1 << len(KINDS)) - 1}\n")
        lines = [(f"NAME{k}", kind[0].center(12)) for k, kind in enumerate(KINDS)]
        lines += [("SHOP", "  THE SHOP  "), ("MAINT", "MAINTENANCE "), ("BOOKS", " THE BOOKS  "),
                  ("BUY", "BUY THIS ONE"), ("NEXT", "NEXT MACHINE"),
                  ("PLAY25", "PLAY FOR 25C"), ("PLAY50", "PLAY FOR 50C"),
                  ("EMPTY", " EMPTY BOX  "), ("FIX", "FIX IT   $30"),
                  ("SEEBOOKS", " SEE BOOKS  "),
                  ("BORROW", "BORROW  $500"), ("REPAY", "REPAY   $500"), ("BACK", "BACK TO WORK"),
                  ("GOBACK", "  GO BACK   "), ("SELLUP", "SELL ARCADE ")]
        assert A.FIX_COST == 30, "the shop's FIX IT line says $30"
        assert len(A.RANKS) == 8
        lines += [(f"RANK{i}", r.center(12)) for i, r in enumerate(A.RANKS)]
        lines += [("OPEN", " STILL OPEN "), ("SHUT", "   CLOSED   "), ("ESOLD", "ARCADE SOLD "),
                  ("DEBTFREE", " DEBT FREE  "), ("NEVERSHORT", "NEVER SHORT "),
                  ("GOODNAME", " GOOD NAME  "), ("EVERYKIND", " EVERY KIND "),
                  ("REPORT", "REPORT CODE "), ("AGAIN", " PLAY AGAIN "),
                  ("SCAN1", " SCAN WITH  "), ("SCAN2", " YOUR PHONE "), ("FIREBACK", " FIRE  BACK ")]
        emit_lines(f, lines, "WLine")
        assert A.RANK_WORTH[0] == 0

    with open(os.path.join(out, "tables3.inc"), "w") as f:
        f.write("; Made by tools/make_tables.py. Do not edit. The title screen's words, slice 3.\n")
        emit_lines(f, [("KEEPERS", "  KEEPERS   "), ("ARCADE", "   ARCADE   "),
                       ("EASY", " LEVEL EASY "), ("NORMAL", "LEVEL NORMAL"), ("HARD", " LEVEL HARD "),
                       ("SOUND_ON", "  SOUND ON  "), ("SOUND_OFF", " SOUND OFF  "),
                       ("FIRE", " PRESS FIRE ")], "TLine")
        f.write("\n        ALIGN 256\n; the machines and the attendant again, for the title's picture\n")
        for k, kind in enumerate(KINDS):
            emit(f, f"TPic{k}", machine(kind[0]), ROW_H)
        f.write("TPicLo\n        .byte " + ", ".join(f"<TPic{k}" for k in range(len(KINDS))) + "\n")
        f.write("TPicHi\n        .byte " + ", ".join(f">TPic{k}" for k in range(len(KINDS))) + "\n")
        emit(f, "TAttGfx", rows(ATTENDANT), AISLE_H)
        emit(f, "TAttCol", cols(ATTENDANT), AISLE_H, as_colour=True)
    flick = [m for m in range(64) if bin(m).count("1") <= 3 and one_player(m) is None]
    print(f"tables written. {len(flick)} of 42 ways to seat up to three children need two players.")


if __name__ == "__main__":
    main()
