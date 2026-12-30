"""Write src/gen/tables*.inc: the pictures, the words and the rules' numbers.

Pictures are drawn here as text, top row first. The kernel counts its line
number down, so each picture is written to the file bottom row first.
"""
import os
import sys

sys.path.insert(0, os.path.join(os.path.dirname(__file__), "..", "sims"))
import road_model as R
from road_model import KINDS_TABLE, KINDS, LOTS, COLS

MX, PITCH = 32, 16          # left edge of the first lot, and the step to the next
ROW_H, AISLE_H, ROADCAR_H = 18, 20, 8     # a building is 18 rows, each drawn on two lines
ROW = 13                                  # bytes in a line of the report's notes: see src/road.asm

# ---- the six buildings, an empty lot and a building that has sold out
ART = {
    "GAS": """
..XXXX..
.X.XX.X.
.X.XX.X.
..XXXX..
...XX...
...XX...
XXXXXXXX
XXXXXXXX
.X....X.
.X....X.
.X.XX.X.
.X.XX.X.
.X.XX.X.
.X.XX.X.
.X.XX.X.
.X.XX.X.
XXXXXXXX
""",
    "DINER": """
.XXXXXX.
.X....X.
.X.XX.X.
.X....X.
.XXXXXX.
...XX...
XXXXXXXX
XXXXXXXX
X.X.X.XX
XXXXXXXX
X.XX.XXX
X.XX.X.X
X.XX.X.X
XXXX.XXX
XXXX.XXX
XXXXXXXX
""",
    "MOTEL": """
XXX.....
X.X.....
XXX.....
X.......
X.......
X..XXXXX
X.XXXXXX
XXXXXXXX
XXXXXXXX
X.XX.XX.
X.XX.XX.
XXXXXXXX
X.XX.XX.
X.XX.XX.
X.XX.XX.
XXXXXXXX
""",
    "GARAGE": """
XXXXXXXX
X......X
X.XXXX.X
X......X
XXXXXXXX
XXXXXXXX
XX....XX
X.XXXX.X
X.X..X.X
X.XXXX.X
X.X..X.X
X.XXXX.X
X.X..X.X
X.XXXX.X
XXXXXXXX
""",
    "CURIOS": """
..X..X..
...XX...
...XX...
..XXXX..
..XXXX..
.XXXXXX.
.XX..XX.
.XXXXXX.
XXX..XXX
XXXXXXXX
XXX..XXX
XX....XX
XX....XX
XX....XX
""",
    "DRIVE-IN": """
XXXXXXXX
X......X
X.X..X.X
X......X
X..XX..X
X......X
X.X..X.X
X......X
XXXXXXXX
.X....X.
.X....X.
.X....X.
.X.XX.X.
.X.XX.X.
XXXXXXXX
""",
    "EMPTY": """
.XXXXXX.
.X....X.
.XXXXXX.
...XX...
...XX...
..X..X..
""",
    "OUT": """
XXXXXXXX
X......X
XX....XX
X.X..X.X
X..XX..X
X..XX..X
X.X..X.X
XX....XX
X......X
XXXXXXXX
""",
}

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

# A car that has pulled in, seen from the front.
CAR = """
........ 00
........ 00
........ 00
........ 00
........ 00
..XXXX.. 46
.XXXXXX. 46
.X....X. 9E
.X....X. 9E
XXXXXXXX 46
XXXXXXXX 46
X.XXXX.X 1E
XXXXXXXX 46
XXXXXXXX 46
.XXXXXX. 0A
XX....XX 08
XX....XX 08
........ 00
........ 00
........ 00
"""

# A car on the road, seen from the side. It is drawn twice as wide.
ROADCAR = """
........
..XXXX..
.XX.X.X.
XXXXXXXX
XXXXXXXX
XXXXXXXX
.XX..XX.
.XX..XX.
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
    """A building's picture, standing on the bottom of its band."""
    lines = rows(ART[name])
    assert len(lines) <= ROW_H, name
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


def one_player(mask):
    """Can one player object draw cars at these lots? Returns its NUSIZ
    value, or None. Copies sit 16, 32 or 64 pixels apart."""
    places = [c for c in range(6) if mask >> c & 1]
    if len(places) <= 1:
        return 0
    gaps = [b - a for a, b in zip(places, places[1:])]
    return {(1,): 1, (2,): 2, (4,): 4, (1, 1): 3, (2, 2): 6}.get(tuple(gaps))


def split(mask):
    """Two parts of the mask, each of which one player can draw. Between
    them they cover as much of it as two players can."""
    if one_player(mask) is not None:
        return mask, 0
    best = (0, 0, 0)
    for a in range(1, 64):
        if a & mask != a or one_player(a) is None:
            continue
        rest = mask ^ a
        for b in range(64):
            if b & rest == b and one_player(b) is not None:
                n = bin(a | b).count("1")
                if n > best[0]:
                    best = (n, a, b)
    return best[1], best[2]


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


NAMES = ["GAS STATION ", "   DINER    ", "   MOTEL    ", "   GARAGE   ", "   CURIOS   ", "  DRIVE-IN  "]


def main():
    here = os.path.dirname(os.path.abspath(__file__))
    out = os.path.join(here, "..", "src", "gen")
    os.makedirs(out, exist_ok=True)
    kinds = [k[0] for k in KINDS_TABLE]
    T = lambda dollars: dollars // 10               # the cartridge counts money in tens of dollars

    with open(os.path.join(out, "tables0.inc"), "w") as f:
        f.write("; Made by tools/make_tables.py. Do not edit.\n\n")
        f.write(f"MX = {MX}\nROW_H = {ROW_H}\nAISLE_H = {AISLE_H}\nROADCAR_H = {ROADCAR_H}\n\n")
        f.write("; The buildings, each row twice: the row's loop has no time to count in twos.\n")
        f.write("; No picture crosses a page: the loop counts on five cycles for each read.\n")
        pics = [(f"Lot{k}", name) for k, name in enumerate(kinds)] + [("LotEmpty", "EMPTY"), ("LotOut", "OUT")]
        for i, (label, name) in enumerate(pics):
            if i % (256 // (2 * ROW_H)) == 0:
                f.write("        ALIGN 256\n")
            emit(f, label, [row for row in building(name) for _ in (0, 1)], 2 * ROW_H)
        f.write("; the rest share the last building's page\nAisleGfx\n")
        emit(f, "GfxNone", ["........"] * AISLE_H, AISLE_H)
        emit(f, "GfxAttendant", rows(ATTENDANT), AISLE_H)
        emit(f, "GfxCar", rows(CAR), AISLE_H)
        emit(f, "GfxWorking", rows(WORKING), AISLE_H)
        emit(f, "ColAttendant", cols(ATTENDANT), AISLE_H, True)
        emit(f, "ColCar", cols(CAR), AISLE_H, True)
        emit(f, "RoadCarGfx", rows(ROADCAR), ROADCAR_H)
        f.write("AisleGfxLo\n        .byte <GfxNone, <GfxAttendant, <GfxCar, <GfxWorking\n")
        f.write("AisleColLo\n        .byte <ColCar, <ColAttendant, <ColCar, <ColAttendant\n")
        f.write("AisleEnd\n")

    with open(os.path.join(out, "tables4.inc"), "w") as f:
        f.write("; Made by tools/make_tables.py. Do not edit. For Plan, slice 1.\n\n")
        f.write("; by the six-bit mask of lots with a car waiting, on one side of the road\n")
        parts = [split(m) for m in range(64)]
        table(f, "SplitA", [a for a, b in parts], "the part of the mask the first player draws")
        table(f, "SplitB", [b for a, b in parts], "and the second")
        table(f, "DrawNu", [one_player(m) or 0 for m in range(64)], "NUSIZ for a mask one player can draw")
        table(f, "DrawX", [MX + 8 + PITCH * next((c for c in range(6) if m >> c & 1), 0) for m in range(64)],
              "x of the leftmost car in the mask")

    with open(os.path.join(out, "tables15.inc"), "w") as f:
        f.write("; Made by tools/make_tables.py. Do not edit. What the last slice needs, or more than one of the others.\n\n")
        f.write("; By kind. Add 8 and a building with nothing left to sell shows its shutters:\n")
        f.write("; the kernel adds it on alternate spells, so the building blinks.\n")
        lo = [f"<Lot{k}" for k in range(KINDS)] + ["<LotEmpty"] * 2 + ["<LotOut"] * KINDS + ["<LotEmpty"] * 2
        f.write("LotLo\n        .byte " + ", ".join(lo) + "\n")
        f.write("LotHi\n        .byte " + ", ".join(">" + v[1:] for v in lo) + "\nLotEnd\n")
        table(f, "PayTab", [T(k[3]) for k in KINDS_TABLE], "tens of dollars a car pays, by kind")
        table(f, "FullTab", [k[4] for k in KINDS_TABLE] + [0], "stock when full")
        table(f, "WageTab", [T(k[6]) for k in KINDS_TABLE], "a hand, a season")
        table(f, "UpTab", [T(k[7]) for k in KINDS_TABLE], "upkeep, a season")
        table(f, "CreditLo", [T(lv["credit"]) & 255 for lv in R.LEVELS])
        table(f, "CreditHi", [T(lv["credit"]) >> 8 for lv in R.LEVELS])
        table(f, "Across", [(lot + COLS) % LOTS for lot in range(LOTS)])

    with open(os.path.join(out, "tables1.inc"), "w") as f:
        f.write("; Made by tools/make_tables.py. Do not edit. The rules' numbers, and slice 2's tables.\n\n")
        c = {"NO_KIND": R.NO_KIND, "PATIENCE": R.PATIENCE, "HAND_TICKS": R.HAND_TICKS, "CHAIN": R.CHAIN,
             "LOST_NAME": R.LOST_NAME, "SOLD_OUT_NAME": R.SOLD_OUT_NAME, "LENGTH": R.LENGTH,
             "ROW_TICKS": R.ROW_TICKS, "SERVE_TICKS": R.SERVE_TICKS, "RESTOCK_TICKS": R.RESTOCK_TICKS,
             "START_NAME": R.START_NAME, "SIGNS_MAX": R.SIGNS_MAX, "LONG_STREET": R.LONG_STREET, "SIGN_COST_T": T(R.SIGN_COST),
             "SIGN_UPKEEP_T": T(R.SIGN_UPKEEP), "SIGN_HALF_T": T(R.SIGN_COST // 2),
             "EXIT_YEAR": R.EXIT_YEAR, "EXIT_COST_T": T(R.EXIT_COST), "EXIT_HALF_T": T(R.EXIT_COST // 2),
             "HOLIDAY": R.HOLIDAY, "START_DEBT_T": T(R.START_DEBT), "MONEY_MAX_T": T(R.MONEY_MAX),
             "TICKS_PER_WEEK": R.TICKS_PER_WEEK, "WEEKS": R.WEEKS, "SEASONS": R.SEASONS,
             "START_LOT": R.START_LOT, "START_X": R.START_LOT % COLS * R.LOT_DOTS + R.LOT_DOTS // 2,
             "LOTS": LOTS, "ROW": ROW}
        assert R.LOT_DOTS == 8 and R.SIGN_SHIFT == 4 and COLS == 6 and KINDS == 6 and R.FIRST_YEAR == 1950
        assert T(R.EXIT_COST // 2) < 256 and T(R.SIGN_COST) < 256
        for k, v in c.items():
            f.write(f"{k} = {v}\n")
        f.write("\n")
        # tables that are only read with the lots' RAM in the window: they are copied there as a game starts
        base, lvl = [], []              # the stock gauge under a building: none to four dots lit
        for k in KINDS_TABLE:
            base.append(len(lvl))
            lvl += [0 if s == 0 else -(-s * 4 // k[4]) for s in range(k[4] + 1)]
        cum = []
        for n in R.NEEDS:
            assert sum(n) == 16
            cum += [sum(n[:k + 1]) for k in range(KINDS)]
        ram = [("StockBase", base + [0, 0], ""),
               ("StockLvl", lvl, "by StockBase of the kind, plus the stock"),
               ("GM", [0, 8, 12, 14, 15], "a gauge in the low half of a byte, lit from its high bit down"),
               ("GMH", [0, 0x80, 0xC0, 0xE0, 0xF0], "and in the high half"),
               ("GL", [0, 1, 3, 7, 15], "lit from its low bit up"),
               ("GLH", [0, 0x10, 0x30, 0x70, 0xF0], ""),
               ("SideBase", [0, COLS], ""), ("SideEnd", [COLS - 1, 2 * COLS - 1], ""),
               ("NeedCum", cum, "by season, what a car wants: a number from 0 to 15 is below the entry of its kind"),
               ("NeedBase", [0, 6, 12, 18], ""),
               ("ColOf", [lot % COLS for lot in range(LOTS)], ""),
               ("RowOf", [ROW * lot for lot in range(LOTS)], "where a lot's line of the report's notes is")]
        f.write("; Tables in the lots' RAM: they are copied there as a game starts (InitGame)\n")
        at = 0
        for name, values, _ in ram:
            f.write(f"{name} = SC_R+RAM_TABS+{at}\n")
            at += len(values)
        f.write(f"RAM_TABS_N = {at}\n\n")
        f.write("        MAC TABLES_RULES\nRamTabs ; copied to the RAM\n")
        for name, values, note in ram:
            table(f, "; " + name, values, note)
        table(f, "UnitTab", [T(k[5]) for k in KINDS_TABLE], "to restock, for each car served")
        traf = [R.SEASON_ROAD[s % 4] * years[s // 4] // 4
                for lv in R.LEVELS for years in (lv["year"], lv["exit"]) for s in range(R.SEASONS)]
        assert R.LONG_DRAW == 2, "SetRoad doubles by a shift"
        assert max(traf) + (max(traf) >> 4) * (R.SIGNS_MAX + R.LONG_DRAW * (LOTS - R.LONG_STREET)) < 256
        f.write("\n        ALIGN 256\n")
        table(f, "TrafTab", traf, "the road, by level, exit sign or none, and season")
        table(f, "TrafBase", [R.SEASONS * i for i in range(6)])
        rates = [T(r) for lv in R.LEVELS for r in lv["rates"]]
        assert max(rates) < 256
        table(f, "RatesTab", rates, "tens of dollars, ten years for each level")
        table(f, "LevelBase10", [0, 10, 20])
        table(f, "StartCashLo", [T(lv["start_cash"]) & 255 for lv in R.LEVELS])
        table(f, "StartCashHi", [T(lv["start_cash"]) >> 8 for lv in R.LEVELS])
        f.write("        ENDM\n\n        MAC TABLES_SUMS\n")
        table(f, "CostLo", [T(k[2]) & 255 for k in KINDS_TABLE])
        table(f, "CostHi", [T(k[2]) >> 8 for k in KINDS_TABLE])
        table(f, "ResaleLo", [T(R.resale(k)) & 255 for k in range(KINDS)])
        table(f, "ResaleHi", [T(R.resale(k)) >> 8 for k in range(KINDS)])
        loss = [T(k[2]) - T(R.resale(i)) for i, k in enumerate(KINDS_TABLE)]
        assert all(k[2] % 20 == 0 for k in KINDS_TABLE)
        table(f, "LossLo", [v & 255 for v in loss], "what a building costs, less what it fetches")
        table(f, "LossHi", [v >> 8 for v in loss])
        outs = [k[1] for k in KINDS_TABLE]
        assert outs == sorted(outs) and outs[0] == 0, "the page counts on kinds coming out in order"
        table(f, "OutTab", outs, "the year each kind comes out")
        table(f, "BitTab", [1 << k for k in range(KINDS)])
        assert R.RANK_WORTH[0] == 0 and len(R.RANKS) == 5
        table(f, "RankLo", [T(w) & 255 for w in R.RANK_WORTH[1:]], "tens of dollars")
        table(f, "RankHi", [T(w) >> 8 for w in R.RANK_WORTH[1:]])
        f.write("        ENDM\n")

    with open(os.path.join(out, "tables2.inc"), "w") as f:
        f.write("; Made by tools/make_tables.py. Do not edit. Words and numbers, slice 3.\n")
        # ---- the status strip: "SPR 50$1500", twelve characters in six cells
        cells = Cells()
        cells.group("StMonA", [s[:2] for s in R.SEASON_NAMES])
        cells.group("StMonB", [s[2] + " " for s in R.SEASON_NAMES])
        cells.group("StYear", [str(50 + y) for y in range(10)])
        number_cells(cells, "St")
        cells.emit(f)
        emit_lines(f, [("CLOSED", "   CLOSED   "), ("SURVIVED", " STILL OPEN "), ("SOLD", "    SOLD    ")], "Line")

    with open(os.path.join(out, "tables5.inc"), "w") as f:
        f.write("; Made by tools/make_tables.py. Do not edit. Labels and numbers, slice 7.\n")
        emit_labels(f, ["CASH", "DEBT", "COST", "PAYS", "WAGES", "STOCK", "SELL", "COSTS", "TAKEN", "NAME",
                        "WORTH", "YEAR"], "Lab", "LAB_")
        cells = Cells()
        number_cells(cells, "Nm")
        packed(f, cells, "NCell", whole=True)

    with open(os.path.join(out, "tables6.inc"), "w") as f:
        f.write("; Made by tools/make_tables.py. Do not edit. The pages' words, and the end's, slice 8.\n")
        lines = [(f"NAME{k}", NAMES[k]) for k in range(KINDS)]
        lines += [("BUILD", " BUILD HERE "), ("BOOKS", " THE BOOKS  "),
                  ("BUILDIT", " BUILD THIS "), ("NEXT", " NEXT KIND  "),
                  ("HIRE", "HIRE A HAND "), ("LETGO", "LET HAND GO "),
                  ("SEEBOOKS", " SEE BOOKS  "),
                  ("BORROW", "BORROW  $500"), ("REPAY", "REPAY   $500"), ("BACK", "BACK TO WORK"),
                  ("GOBACK", "  GO BACK   "), ("SELLUP", " SELL TOWN  "),
                  ("SIGN0", "SIGN 1 $1000"), ("SIGN1", "SIGN 2 $1000"), ("SIGN2", "SIGN 3 $1000"),
                  ("SIGN3", " 3 SIGNS UP "),
                  ("EXIT0", " NO BYPASS  "), ("EXIT1", "EXIT   $4000"), ("EXIT2", "EXIT SIGN UP")]
        assert R.SIGN_COST == 1000 and R.EXIT_COST == 4000 and R.SIGNS_MAX == 3
        lines += [(f"RANK{i}", r.center(12)) for i, r in enumerate(R.RANKS)]
        lines += [("RANK5", "BANK TOOK IT"),
                  ("OPEN", " STILL OPEN "), ("SHUT", "   CLOSED   "), ("ESOLD", " TOWN SOLD  "),
                  ("DEBTFREE", " DEBT FREE  "), ("NEVERSHORT", "NEVER SHORT "),
                  ("FULLSTREET", "FULL STREET "), ("EVERYKIND", " EVERY KIND "),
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
        emit_lines(f, [("KEEPERS", "  KEEPERS   "), ("ROADSIDE", "  ROADSIDE  "),
                       ("EASY", " LEVEL EASY "), ("NORMAL", "LEVEL NORMAL"), ("HARD", " LEVEL HARD "),
                       ("SOUND_ON", "  SOUND ON  "), ("SOUND_OFF", " SOUND OFF  "),
                       ("FIRE", " PRESS FIRE ")], "TLine")
        f.write("\n        ALIGN 256\n; the buildings and the keeper again, for the title's picture\n")
        for k, name in enumerate(kinds):
            emit(f, f"TPic{k}", building(name), ROW_H)
        order = [0, 1, 2, 3, 4, 5, 1, 2]
        f.write("TPicLo\n        .byte " + ", ".join(f"<TPic{k}" for k in order) + "\n")
        f.write("TPicHi\n        .byte " + ", ".join(f">TPic{k}" for k in order) + "\n")
        emit(f, "TAttGfx", rows(ATTENDANT), AISLE_H)
        emit(f, "TAttCol", cols(ATTENDANT), AISLE_H, as_colour=True)
    lost = [m for m in range(64) if bin(parts[m][0] | parts[m][1]).count("1") < bin(m).count("1")]
    print(f"tables written. {len(lost)} of 64 ways to park cars on one side cannot all be drawn.")


if __name__ == "__main__":
    main()
