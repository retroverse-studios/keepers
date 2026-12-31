"""Write src/gen/tables*.inc: the pictures, the words and the rules' numbers.

Pictures are drawn here as text, top row first. The kernel counts its line
number down, so each picture is written to the file bottom row first.
"""
import os
import sys

sys.path.insert(0, os.path.join(os.path.dirname(__file__), "..", "sims"))
import island_model as R
from island_model import KINDS_TABLE, ROWS, COLS, SQUARES

KINDS = 6
MX, PITCH = 32, 16          # left edge of the first square, and the step to the next
ROW_H, AISLE_H = 13, 10     # a square is 13 lines; the path under it 10, the last of them empty

# ---- what stands on a square. The H pictures have a hired hand in them.
ART = {
    "FARM": """
........
X.X.X.X.
X.X.X.X.
.X.X.X.X
.X.X.X.X
X.X.X.X.
X.X.X.X.
.X.X.X.X
.X.X.X.X
X.X.X.X.
X.X.X.X.
.X.X.X.X
.X.X.X.X
XXXXXXXX
""",
    "FARMH": """
.....XX.
X.X..XX.
X.X.XXXX
.X.X.XX.
.X.X.XX.
X.X..X.X
X.X.X.X.
.X.X.X.X
.X.X.X.X
X.X.X.X.
X.X.X.X.
.X.X.X.X
.X.X.X.X
XXXXXXXX
""",
    "BOAT": """
...X....
...XX...
...XXX..
...XXXX.
...XXXXX
...X....
...X....
XXXXXXXX
XXXXXXXX
.XXXXXX.
..XXXX..
........
X.XX.XX.
.X..X..X
""",
    "BOATH": """
...X....
...XX...
...XXX..
...XXXX.
...XXXXX
.X.X....
XXXX....
XXXXXXXX
XXXXXXXX
.XXXXXX.
..XXXX..
........
X.XX.XX.
.X..X..X
""",
    "HOUSES": """
........
..X.....
.XXX..X.
XXXXXXXX
XXXXXXXX
X.XXX.XX
XXXXXXXX
........
.....X..
.X..XXX.
XXXXXXXX
XXXXXXXX
XX.XXX.X
XXXXXXXX
""",
    "WORKSHOP": """
......XX
......XX
......XX
.....XXX
X.X.XXXX
XXXXXXXX
XXXXXXXX
X.X.X.XX
XXXXXXXX
XXXXXXXX
X..XX.XX
X..XXXXX
X..XXXXX
XXXXXXXX
""",
    "WORKSHOPH": """
......XX
.XX...XX
.XX...XX
XXXX.XXX
.XX.XXXX
XXXXXXXX
XXXXXXXX
X.X.X.XX
XXXXXXXX
XXXXXXXX
X..XX.XX
X..XXXXX
X..XXXXX
XXXXXXXX
""",
    "WALL": """
........
........
........
........
........
X.XX.XX.
XXXXXXXX
XX.XX.XX
XXXXXXXX
X.XX.XX.
XXXXXXXX
XX.XX.XX
XXXXXXXX
XXXXXXXX
""",
    "CLINIC": """
...XX...
...XX...
.XXXXXX.
.XXXXXX.
...XX...
...XX...
XXXXXXXX
X......X
X.XXXX.X
X.XXXX.X
X......X
X..XX..X
X..XX..X
XXXXXXXX
""",
    "LAND": """
........
........
........
........
........
........
........
........
........
........
.X....X.
..X..X..
X..XX..X
........
""",
    "SHORE": """
........
........
........
........
........
........
........
........
.XX...XX
X..X.X..
....X...
..XX...X
.X..X.X.
X....X..
""",
    "RUBBLE": """
........
........
........
........
........
........
........
X.......
X.....X.
XX...XX.
XX.X.XXX
XXXXXXXX
X.XX.XXX
XXXXXXXX
""",
    "BLANK": "\n" + "........\n" * 14,
}
PICS = ["FARM", "BOAT", "HOUSES", "WORKSHOP", "WALL", "CLINIC", "FARMH", "BOATH", "WORKSHOPH",
        "LAND", "SHORE", "RUBBLE", "BLANK"]

GOVERNOR = """
..XXX... F4
..XXX... 3C
..XXX... 3C
.XXXXX.. 0E
.XXXXX.. 0E
..XXX... 86
..X.X... 86
..X.X... 86
.XX.XX.. 04
........ 00
"""

WORKING = """
..XXX... F4
X.XXX.X. 3C
X.XXX.X. 3C
.XXXXX.. 0E
..XXX... 0E
..XXX... 86
..X.X... 86
..X.X... 86
.XX.XX.. 04
........ 00
"""

RAINCLOUD = """
..XXX...
.XXXXXX.
XXXXXXXX
XXXXXXXX
.XXXXXX.
X..X..X.
..X..X..
.X..X..X
X..X..X.
........
"""

STORMCLOUD = """
..XXX...
.XXXXXX.
XXXXXXXX
XXXXXXXX
.XXXXXX.
...XX...
..XX....
.XXXX...
..XX....
........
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


def packed(f, cells, name, whole=False):
    """Cells.emit, with the cells begun wherever the slice has got to: where one would cross a page it moves to the next."""
    for i, c in enumerate(cells.order):
        f.write("        IF (* & $FF) > $FB\n        ALIGN 256\n        ENDIF\n")
        f.write(f"{name}{i}  .byte " + ", ".join(f"${v:02X}" for v in c) + "\n")
    for label, idx in cells.groups:
        for half, op in (("Lo", "<"), ("Hi", ">")):
            if whole:                                           # and the tables may not either: DrawLab counts cycles
                f.write(f"        IF (* & $FF) + {len(idx)} > 256\n        ALIGN 256\n        ENDIF\n")
            table(f, label + half, [f"{op}{name}{j}" for j in idx])


def rows(art):
    return [line.split()[0] for line in art.strip().splitlines()]


def cols(art):
    return [line.split()[1] for line in art.strip().splitlines()]


def building(name):
    """A square's picture, standing on the bottom of its band."""
    lines = rows(ART[name])[-ROW_H:]         # drawn 14 high; the band has room for 13
    return ["........"] * (ROW_H - len(lines)) + lines


def emit(f, label, lines, height, as_colour=False):
    assert len(lines) == height, (label, len(lines))
    f.write(f"{label}\n")
    for line in reversed(lines):
        if as_colour:
            f.write(f"        .byte ${line}\n")
        else:
            assert len(line) == 8, (label, line)
            f.write("        .byte %" + line.replace(".", "0").replace("X", "1") + "\n")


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


def emit_labels(f, labels, prefix, const, used=None):
    """`used`: bytes already in this page, if the labels are to share it. No label may cross a page."""
    if used is None:
        f.write("\n        ALIGN 256\n")
        used = 0
    assert used + len(labels) * 15 <= 256
    f.write("; labels: the left half of a line, with a number to its right\n")
    for i, name in enumerate(labels):
        text = name.ljust(6)
        f.write(f"{const}{name} = {i}\n{prefix}{i}    ; \"{text}\"\n")
        for c in range(3):
            f.write("        .byte " + ", ".join(f"${v:02X}" for v in cell(text[2 * c:2 * c + 2])) + "\n")
    f.write(f"{prefix}Lo\n        .byte " + ", ".join(f"<{prefix}{i}" for i in range(len(labels))) + "\n")
    f.write(f"{prefix}Hi\n        .byte " + ", ".join(f">{prefix}{i}" for i in range(len(labels))) + "\n")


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


NAMES = ["    FARM    ", "    BOAT    ", "   HOUSES   ", "  WORKSHOP  ", "  SEA WALL  ", "   CLINIC   "]


def main():
    here = os.path.dirname(os.path.abspath(__file__))
    out = os.path.join(here, "..", "src", "gen")
    os.makedirs(out, exist_ok=True)
    kinds = [k[0].replace("SEA ", "") for k in KINDS_TABLE]
    T = lambda dollars: dollars // 10               # the cartridge counts money in tens of dollars
    assert (ROWS, COLS, KINDS) == (5, 6, len(KINDS_TABLE)) and R.FIRST_YEAR == 1720

    with open(os.path.join(out, "tables0.inc"), "w") as f:
        f.write("; Made by tools/make_tables.py. Do not edit.\n\n")
        f.write("; The squares' pictures, all in one page: the kernel keeps one high byte for them all.\n")
        f.write("        ALIGN 256\nSqGfx\n")
        assert len(PICS) * ROW_H <= 256
        for name in PICS:
            emit(f, f"Sq{name}", building(name), ROW_H)
        f.write("RowBase\n        .byte " + ", ".join(str(r * COLS) for r in range(ROWS)) + "\n")
        f.write("Row4\n        .byte " + ", ".join(str(4 * r) for r in range(ROWS)) + "\n")
        f.write("\n        ALIGN 256\nAisleGfx\n")
        emit(f, "GfxNone", ["........"] * AISLE_H, AISLE_H)
        emit(f, "GfxGov", rows(GOVERNOR), AISLE_H)
        emit(f, "GfxWorking", rows(WORKING), AISLE_H)
        emit(f, "GfxRain", rows(RAINCLOUD), AISLE_H)
        emit(f, "GfxStorm", rows(STORMCLOUD), AISLE_H)
        emit(f, "ColGov", cols(GOVERNOR), AISLE_H, True)
        f.write("AisleEnd\n")

    with open(os.path.join(out, "tables4.inc"), "w") as f:
        f.write("; Made by tools/make_tables.py. Do not edit. For Plan, slice 1.\n\n")
        table(f, "CloudLo", ["<GfxNone", "<GfxRain", "<GfxStorm"])
        table(f, "RowBase1", [r * COLS for r in range(ROWS)] + [SQUARES])
        table(f, "Row41", [4 * r for r in range(ROWS)])
        table(f, "RowOf", [s // COLS for s in range(SQUARES)])
        table(f, "CloudX", [0] + [MX + PITCH * c for c in range(COLS)] + [152], "by the cloud's column plus one")
        # the gauge under a square: none to four dots lit, by what it has made, in sixteenths of READY
        assert R.READY == 64 and R.SPOIL == 96
        table(f, "GM", [0, 8, 12, 14, 15], "a gauge in the low half of a byte, lit from its high bit down")
        table(f, "GMH", [0, 0x80, 0xC0, 0xE0, 0xF0], "and in the high half")
        table(f, "GL", [0, 1, 3, 7, 15], "lit from its low bit up")
        table(f, "GLH", [0, 0x10, 0x30, 0x70, 0xF0])

    with open(os.path.join(out, "tables15.inc"), "w") as f:
        f.write("; Made by tools/make_tables.py. Do not edit. What the last slice needs, or more than one of the others.\n\n")
        f.write("; the pictures, by kind, plus 8 for a hired hand\n")
        by = ["FARM", "BOAT", "HOUSES", "WORKSHOP", "WALL", "CLINIC", "BLANK", "BLANK",
              "FARMH", "BOATH", "HOUSES", "WORKSHOPH", "WALL", "CLINIC", "BLANK", "BLANK"]
        f.write("PicLo\n        .byte " + ", ".join(f"<Sq{n}" for n in by) + "\n")
        f.write("EmptyLo ; by column\n        .byte " + ", ".join("<SqSHORE" if c in (0, COLS - 1) else "<SqLAND" for c in range(COLS)) + "\n")
        table(f, "ColOf", [s % COLS for s in range(SQUARES)])
        table(f, "SqX", [MX + PITCH * c for c in range(COLS)], "where the governor stands, by column")
        table(f, "RowAt1", [r * COLS for r in range(ROWS)] + [SQUARES])
        table(f, "MakesTab", [k[4] for k in KINDS_TABLE] + [0], "0 nothing, 1 food, 2 money")
        table(f, "MuchTab", [k[5] if k[4] == 1 else T(k[5]) for k in KINDS_TABLE], "food, or tens of dollars")
        table(f, "UpTab", [T(k[7]) for k in KINDS_TABLE] + [0], "upkeep, a season,")
        table(f, "KeepTab", [T(k[7] + k[6]) for k in KINDS_TABLE] + [0], "and with a hand's wage")
        assert max(R.resale(k) for k in range(KINDS)) < 2560
        table(f, "Resale", [T(R.resale(k)) for k in range(KINDS)], "tens of dollars")
        table(f, "BitTab", [1 << k for k in range(KINDS)])
        assert R.FARM_GROWS == [1, 1, 1, 0], "DoRow knows that a farm stands still in winter only"
        table(f, "CreditLo", [T(lv["credit"]) & 255 for lv in R.LEVELS])
        table(f, "CreditHi", [T(lv["credit"]) >> 8 for lv in R.LEVELS])
        table(f, "TaxTab", [T(t) for t in R.TAX], "tens of dollars a head")

    with open(os.path.join(out, "tables1.inc"), "w") as f:
        f.write("; Made by tools/make_tables.py. Do not edit. The rules' numbers, and the tables of slices 2 and 5.\n\n")
        c = {"MX": MX, "ROW_H": ROW_H, "AISLE_H": AISLE_H,
             "NO_KIND": R.NO_KIND, "FARM": R.FARM, "BOAT": R.BOAT, "HOUSES": R.HOUSES, "WORKSHOP": R.WORKSHOP, "WALL": R.WALL,
             "CLINIC": R.CLINIC, "READY": R.READY, "SPOIL": R.SPOIL, "RAIN": R.RAIN,
             "ROW_TICKS": R.ROW_TICKS, "GATHER_TICKS": R.GATHER_TICKS, "MEND_TICKS": R.MEND_TICKS,
             "CLOUD_TICKS": R.CLOUD_TICKS, "STORM_HIT": R.STORM_HIT, "FRESH": R.FRESH, "HOUSE_ROOM": R.HOUSE_ROOM,
             "CAMP_ROOM": R.CAMP_ROOM, "PEOPLE_MAX": R.PEOPLE_MAX, "FOOD_MAX": R.FOOD_MAX,
             "GROW_CHANCE": R.GROW_CHANCE, "MOOD_MAX": R.MOOD_MAX, "START_MOOD": R.START_MOOD,
             "GROW_MOOD": R.GROW_MOOD, "RESTLESS": R.RESTLESS, "HUNGRY_MOOD": R.HUNGRY_MOOD,
             "START_TAX": R.START_TAX, "START_PEOPLE": 16, "START_FOOD": 60, "CONTENT": R.CONTENT,
             "START_DEBT_T": T(R.START_DEBT), "MONEY_MAX_T": T(R.MONEY_MAX),
             "TICKS_PER_WEEK": R.TICKS_PER_WEEK, "WEEKS": R.WEEKS, "SEASONS": R.SEASONS,
             "START_HOUSES": R.START_HOUSES, "START_FARM": R.START_FARM, "START_AT": R.START_AT,
             "ROWS": ROWS, "COLS": COLS, "SQUARES": SQUARES}
        assert R.HAND_PEOPLE == 8 and R.EATS_SHIFT == 2 and R.TICKS_PER_WEEK == 64
        g = R.Island(1)
        assert (g.people, g.food) == (c["START_PEOPLE"], c["START_FOOD"])
        for k, v in c.items():
            f.write(f"{k} = {v}\n")
        f.write("\n        MAC TABLES_RULES\n")
        mend = [T(R.mend_cost(k)) for k in range(KINDS)]
        assert max(mend) < 256
        table(f, "MendTab", mend, "tens of dollars to mend")
        table(f, "TaxMood", [t & 255 for t in R.TAX_MOOD], "what the tax does to the mood each week")
        storm = [min(255, R.STORM_CHANCE[s % 4] * lv["storm"][s // 4] // 4) for lv in R.LEVELS for s in range(R.SEASONS)]
        rain = [R.RAIN_CHANCE[s % 4] * lv["rain"][s // 4] // 4 for lv in R.LEVELS for s in range(R.SEASONS)]
        assert max(a + b for a, b in zip(storm, rain)) < 256
        table(f, "StormTab", storm, "the chance of a storm in a week, by level and season")
        table(f, "WetTab", [a + b for a, b in zip(storm, rain)], "and of any cloud")
        table(f, "SeasonBase", [0, R.SEASONS, 2 * R.SEASONS])
        table(f, "DryTab", [q for lv in R.LEVELS for q in lv["rain"]], "the farms' turns in four, by level and year")
        dues = [T(d) for lv in R.LEVELS for d in lv["due"]]
        assert max(dues) < 256
        table(f, "DueTab", dues, "tens of dollars, ten years for each level")
        table(f, "LevelBase10", [0, 10, 20])
        table(f, "StartCashLo", [T(lv["cash"]) & 255 for lv in R.LEVELS])
        table(f, "StartCashHi", [T(lv["cash"]) >> 8 for lv in R.LEVELS])
        f.write("        ENDM\n\n        MAC TABLES_SUMS\n")
        table(f, "ShoreTab", [k[3] for k in KINDS_TABLE], "1: built on the shore")
        table(f, "WageTab", [T(k[6]) for k in KINDS_TABLE], "a hand, a season")
        table(f, "CostLo", [T(k[2]) & 255 for k in KINDS_TABLE])
        table(f, "CostHi", [T(k[2]) >> 8 for k in KINDS_TABLE])
        table(f, "OutTab", [k[1] for k in KINDS_TABLE], "the year each kind comes out")
        assert R.RANK_PEOPLE[0] == 0 and len(R.RANKS) == 5
        table(f, "RankPeople", R.RANK_PEOPLE[1:])
        assert R.RANK_WORTH[0] == 0 and R.RANK_WORTH == sorted(R.RANK_WORTH)
        table(f, "RankWorthLo", [T(w) & 255 for w in R.RANK_WORTH[1:]])
        table(f, "RankWorthHi", [T(w) >> 8 for w in R.RANK_WORTH[1:]])
        f.write("        ENDM\n\n        MAC TABLES_PACK\n")
        shore, land = [k for k in range(KINDS) if KINDS_TABLE[k][3]], [k for k in range(KINDS) if not KINDS_TABLE[k][3]]
        assert len(shore) == 2 and len(land) == 4
        table(f, "PkKind", [2 + shore.index(k) if k in shore else 4 + land.index(k) for k in range(KINDS)], "for the report: a 1, and the kind,")
        table(f, "PkKindN", [2 if k in shore else 3 for k in range(KINDS)], "in so many bits")
        table(f, "PkWage", [T(k[6]) for k in KINDS_TABLE])
        f.write("        ENDM\n\n        MAC TABLES_PACK2\n")
        table(f, "TaxDrift", [R.WEEKS * (t + 1) & 255 for t in R.TAX_MOOD], "what a season of this tax does to the mood of people who are fed and housed")
        f.write("        ENDM\n")

    with open(os.path.join(out, "tables2.inc"), "w") as f:
        f.write("; Made by tools/make_tables.py. Do not edit. Words and numbers, slice 3.\n")
        # ---- the status strips: "SPR 20$1500" and "P16 F400 M60", twelve characters in six cells
        cells = Cells()
        cells.group("StMonA", [s[:2] for s in R.SEASON_NAMES])
        cells.group("StMonB", [s[2] + " " for s in R.SEASON_NAMES])
        cells.group("StYear", [str(20 + y) for y in range(10)])
        number_cells(cells, "St")
        cells.group("StP", [f"P{d}" for d in range(10)])
        cells.group("StD", [f"{d} " for d in range(10)])
        cells.group("StF", [f"F{d}" for d in range(10)])
        cells.group("StM", [" M"])
        packed(f, cells, "Cell")
        emit_lines(f, [("RECALLED", "  RECALLED  "), ("SURVIVED", " TEN YEARS  "), ("RESIGNED", "  RESIGNED  "),
                       ("SENTHOME", " SENT HOME  ")], "Line")

    with open(os.path.join(out, "tables5.inc"), "w") as f:
        f.write("; Made by tools/make_tables.py. Do not edit. Labels and numbers, slice 7.\n")
        emit_labels(f, ["CASH", "DEBT", "COST", "MAKES", "WAGES", "READY", "SELL", "COSTS", "TAXES", "HANDS",
                        "WORTH", "YEAR", "PEOPLE"], "Lab", "LAB_")
        cells = Cells()
        number_cells(cells, "Nm")
        packed(f, cells, "NCell", whole=True)

    with open(os.path.join(out, "tables6.inc"), "w") as f:
        f.write("; Made by tools/make_tables.py. Do not edit. The pages' words, and the end's, slice 8.\n")
        lines = [(f"NAME{k}", NAMES[k]) for k in range(KINDS)]
        lines += [("BUILD", " BUILD HERE "), ("BOOKS", " THE BOOKS  "),
                  ("BUILDIT", " BUILD THIS "), ("NEXT", " NEXT KIND  "),
                  ("HIRE", "HIRE A HAND "), ("LETGO", "LET HAND GO "), ("NOHAND", "  NO HANDS  "),
                  ("SEEBOOKS", " SEE BOOKS  "),
                  ("BORROW", "BORROW  $500"), ("REPAY", "REPAY   $500"), ("BACK", "BACK TO WORK"),
                  ("GOBACK", "  GO BACK   "), ("SELLUP", "   RESIGN   "),
                  ("TAX0", "  NO TAX    "), ("TAX1", "TAX LOW  $30"), ("TAX2", "TAX FAIR $40"),
                  ("TAX3", "TAX HIGH $50"),
                  ("FROM0", "FROM SUMMER "), ("FROM1", "FROM AUTUMN "),       # by the season now: when a new tax starts
                  ("FROM2", "FROM WINTER "), ("FROM3", "FROM SPRING ")]
        assert R.TAX == [0, 30, 40, 50]
        lines += [(f"RANK{i}", r.center(12)) for i, r in enumerate(R.RANKS)]
        lines += [("RANK5", "  RECALLED  "), ("RANK6", " SENT HOME  "),
                  ("OPEN", " TEN YEARS  "), ("SHUT", " GAME OVER  "), ("ESOLD", "  RESIGNED  "),
                  ("DEBTFREE", " DEBT FREE  "), ("NEVERHUNGRY", "NEVER HUNGRY"),
                  ("CONTENT", "  CONTENT   "), ("EVERYKIND", " EVERY KIND "),
                  ("REPORT", "REPORT CODE "), ("AGAIN", " PLAY AGAIN "),
                  ("SCAN1", " SCAN WITH  "), ("SCAN2", " YOUR PHONE "), ("FIREBACK", " FIRE  BACK ")]
        emit_lines(f, lines, "SLine")

    with open(os.path.join(out, "tables7.inc"), "w") as f:
        f.write("; Made by tools/make_tables.py. Do not edit. Slice 6.\n")
        f.write("; the buildings again, for the page's picture. One may cross a page: it is drawn a line at a time\n")
        for k, name in enumerate(kinds):
            emit(f, f"ShopPic{k}", building(name), ROW_H)
        f.write("ShopPicLo\n        .byte " + ", ".join(f"<ShopPic{k}" for k in range(KINDS)) + "\n")
        f.write("ShopPicHi\n        .byte " + ", ".join(f">ShopPic{k}" for k in range(KINDS)) + "\n")

    with open(os.path.join(out, "tables3.inc"), "w") as f:
        f.write("; Made by tools/make_tables.py. Do not edit. The title screen's words, slice 4.\n")
        emit_lines(f, [("KEEPERS", "  KEEPERS   "), ("ROADSIDE", "   ISLAND   "),
                       ("EASY", " LEVEL EASY "), ("NORMAL", "LEVEL NORMAL"), ("HARD", " LEVEL HARD "),
                       ("SOUND_ON", "  SOUND ON  "), ("SOUND_OFF", " SOUND OFF  "),
                       ("FIRE", " PRESS FIRE ")], "TLine")
        f.write("\n        ALIGN 256\n; the buildings and the governor again, for the title's picture\n")
        for k, name in enumerate(kinds):
            emit(f, f"TPic{k}", building(name), ROW_H)
        order = [1, 0, 2, 3, 5, 4, 0, 2]
        f.write("TPicLo\n        .byte " + ", ".join(f"<TPic{k}" for k in order) + "\n")
        f.write("TPicHi\n        .byte " + ", ".join(f">TPic{k}" for k in order) + "\n")
        emit(f, "TAttGfx", rows(GOVERNOR), AISLE_H)
        emit(f, "TAttCol", cols(GOVERNOR), AISLE_H, as_colour=True)
    print("tables written.")


if __name__ == "__main__":
    main()
