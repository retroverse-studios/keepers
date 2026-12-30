"""Write src/gen/tables*.inc: the pictures, the words and the rules' numbers.

Pictures are drawn here as text, top row first. The kernel counts its line
number down, so each picture is written to the file bottom row first.
"""
import os
import sys

sys.path.insert(0, os.path.join(os.path.dirname(__file__), "..", "sims"))
import field_model as R

MX, PITCH = 32, 16          # left edge of the first parking place, and the step to the next
ROW_H, AISLE_H = 13, 10     # a parking place is 13 lines; the path under it 10, the last of them empty
FIELD_H, RW_H = 92, 28      # the sky and the runway together; the runway's share, at the bottom
KEEP_B = 9                  # the keeper's feet, in lines above the bottom of the runway's band
PLANE_H = 10

# ---- parked planes, seen from above
ART = {
    "LIGHT": """
........
........
...XX...
...XX...
.XXXXXX.
XXXXXXXX
.XXXXXX.
...XX...
...XX...
...XX...
..XXXX..
..XXXX..
........
""",
    "TWIN": """
........
...XX...
...XX...
.X.XX.X.
XXXXXXXX
XXXXXXXX
.X.XX.X.
...XX...
...XX...
...XX...
.XXXXXX.
..XXXX..
........
""",
    "LINER": """
...XX...
..XXXX..
..XXXX..
..XXXX..
.XXXXXX.
XXXXXXXX
XXXXXXXX
X.XXXX.X
..XXXX..
..XXXX..
.XXXXXX.
XXXXXXXX
...XX...
""",
    "PLACE": "\n" + "........\n" * 10 + ".X....X.\n........\n.X....X.\n",
    "BLANK": "\n" + "........\n" * 13,
}
SMOKE = ["X..X..X.", ".X..X..X"]        # over the top of a plane that came in with trouble


def parked(kind, trouble=False, hangar=False):
    lines = [l for l in ART[kind].strip().splitlines()]
    assert len(lines) == ROW_H, kind
    if trouble:
        lines[0], lines[1] = SMOKE
    if hangar:                           # a roof and two walls round it
        lines = ["XXXXXXXX"] + ["X" + l[1:7] + "X" for l in lines[1:]]
    return lines


# ---- planes in the air, seen from the side, flying left. Drawn twice as wide.
AIR = ["""
........
......X.
......XX
.XXXXXXX
XXXXXXXX
.XXXXX..
..X.....
........
........
........
""", """
........
......X.
.....XXX
XXXXXXXX
XXXXXXXX
.XXXXXX.
..XX.X..
...X....
........
........
""", """
.......X
......XX
......XX
.XXXXXXX
XXXXXXXX
XXXXXXXX
.XXXXXXX
...XXX..
....X...
........
"""]

# ---- what a parked plane wants, drawn over it: a drop of fuel, a spanner
SIGN_H = 7
SIGNS = {"NONE": ["........"] * 7,
         "FUEL": ["...X....", "...X....", "..XXX...", ".XXXXX..", ".XXXXX..", "..XXX...", "........"],
         "MEND": ["....X.X.", "....XXX.", "...XXX..", "..XXX...", ".XXX....", ".XX.....", "........"]}

# ---- the shed, at the left end of the path. Drawn twice as wide.
SHED = """
...XX... 36
..XXXX.. 36
.XXXXXX. 36
XXXXXXXX 34
.XXXXXX. 0C
.XX..XX. 0C
.XX..XX. 0C
.XX..XX. 0C
.XX..XX. 0C
........ 00
"""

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


def rows(art):
    return [line.split()[0] for line in art.strip().splitlines()]


def cols(art):
    return [line.split()[1] for line in art.strip().splitlines()]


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


def padded(f, label, lines, as_colour=False):
    """A picture with FIELD_H empty lines under it and over it, in a page of its
    own. The kernel points FIELD_H - height below it, so the picture can be put at any height."""
    f.write(f"\n        ALIGN 256\n{label}\n        ds {FIELD_H}, 0\n")
    for line in reversed(lines):
        f.write(f"        .byte ${line}\n" if as_colour else "        .byte %" + line.replace(".", "0").replace("X", "1") + "\n")
    f.write(f"        ds {FIELD_H}, 0\n")


def runway(strip, colour, grass=0xC4, line=None):
    """The runway's band, top line first: grass, the strip, grass."""
    edge = (RW_H - strip) // 2
    rows = [grass] * edge + [colour] * strip + [grass] * (RW_H - strip - edge)
    if line is not None:
        rows[RW_H // 2] = line
    return [f"${v:02X}" for v in reversed(rows)]


def main():
    here = os.path.dirname(os.path.abspath(__file__))
    out = os.path.join(here, "..", "src", "gen")
    os.makedirs(out, exist_ok=True)
    T = lambda dollars: dollars // 10               # the cartridge counts money in tens of dollars
    P = R.PLANES
    assert R.PLACES == 6 and R.PLACE_DOTS == 8 and R.FIRST_YEAR == 1946 and R.TICKS_PER_WEEK == 64
    assert R.STAY == 128 and R.APPROACH == 16 and R.FUEL_BUY == 10 and len(P) == 3

    with open(os.path.join(out, "tables0.inc"), "w") as f:
        f.write("; Made by tools/make_tables.py. Do not edit.\n\n")
        f.write(f"SIGN_H = {SIGN_H}\n")
        f.write(f"MX = {MX}\nROW_H = {ROW_H}\nAISLE_H = {AISLE_H}\nFIELD_H = {FIELD_H}\nRW_H = {RW_H}\n")
        f.write(f"KEEP_B = {KEEP_B}\nKPAD = {FIELD_H}\nNO_PLANE0 = {R.NO_PLANE}\nAPPROACH0 = {R.APPROACH}\n")
        f.write(f"PLACES0 = {R.PLACES}\nROUGH_MAX0 = {R.ROUGH_MAX}\nMOW0 = {R.MOW}\n\n")
        f.write("; The parked planes' pictures, all in one page: the kernel keeps one high byte for them all.\n")
        f.write("        ALIGN 256\nSqGfx\n")
        names = []
        for k in ("LIGHT", "TWIN", "LINER"):
            for trouble in (False, True):
                for hangar in (False, True):
                    name = f"Sq{k}{'T' if trouble else ''}{'H' if hangar else ''}"
                    emit(f, name, parked(k, trouble, hangar), ROW_H)
                    names.append(name)
        emit(f, "SqPLACE", parked("PLACE"), ROW_H)
        emit(f, "SqHANGAR", parked("BLANK", hangar=True), ROW_H)
        emit(f, "SqBLANK", parked("BLANK"), ROW_H)
        for k in ("NONE", "FUEL", "MEND"):
            emit(f, "Sg" + k, SIGNS[k], SIGN_H)
        assert 15 * ROW_H + 3 * SIGN_H <= 256
        f.write("\n        ALIGN 256\nAisleGfx\n")
        emit(f, "GfxNone", ["........"] * AISLE_H, AISLE_H)
        emit(f, "GfxGov", rows(GOVERNOR), AISLE_H)
        emit(f, "GfxWorking", rows(WORKING), AISLE_H)
        emit(f, "ColGov", cols(GOVERNOR), AISLE_H, True)
        # the runway's colours, a line at a time: mown, grown, too long; then the same for the long runway; then paved
        bands = [runway(12, 0xDA), runway(12, 0xC8), runway(12, 0xC2), runway(18, 0xDA), runway(18, 0xC8),
                 runway(18, 0xC2), runway(18, 0x06, line=0x0C)]
        for i, b in enumerate(bands):
            f.write(f"Rw{i}\n        .byte " + ", ".join(b) + "\n")
        f.write("RwLo    ; by the runway * 3 + how long the grass is\n        .byte "
                + ", ".join(f"<Rw{i}" for i in (0, 1, 2, 3, 4, 5, 6, 6, 6)) + "\n")
        f.write("        IF (>AisleGfx) != (>(. - 1))\n            ECHO \"the path's pictures and the runway's colours must share a page\"\n            ERR\n        ENDIF\n")
        padded(f, "KGovPage", rows(GOVERNOR))
        # small tables go in the room left in that page
        f.write("ShedPics\n")
        emit(f, "ShedGfx", rows(SHED), AISLE_H)
        emit(f, "ShedCol", cols(SHED), AISLE_H, True)
        f.write("        IF (>ShedPics) != (>(. - 1))\n            ECHO \"the shed's picture crosses a page\"\n            ERR\n        ENDIF\n")
        table(f, "GM", [0, 8, 12, 14, 15], "a gauge in the low half of a byte, lit from its high bit down")
        table(f, "GMH", [0, 0x80, 0xC0, 0xE0, 0xF0], "and in the high half")
        table(f, "GL", [0, 1, 3, 7, 15], "lit from its low bit up")
        table(f, "GLH", [0, 0x10, 0x30, 0x70, 0xF0])
        padded(f, "KWorkPage", rows(WORKING))
        f.write("SignLo  ; by what the plane wants: nothing, fuel, mending\n        .byte <SgNONE, <SgFUEL, <SgMEND\n")
        f.write("PicLo   ; by kind * 4 + 2 for trouble + 1 for a hangar\n        .byte " + ", ".join(f"<{n}" for n in names) + "\n")
        padded(f, "KColPage", cols(GOVERNOR), True)
        for k in range(3):
            lines = AIR[k].strip().splitlines()
            assert len(lines) == PLANE_H
            padded(f, f"PlanePage{k}", lines)
        f.write("PlaneHi\n        .byte >PlanePage0, >PlanePage1, >PlanePage2\n")

    with open(os.path.join(out, "tables1.inc"), "w") as f:
        f.write("; Made by tools/make_tables.py. Do not edit. The rules' tables, bank 1.\n\n")
        # the stores, as playfield: parts are dots with a gap between, fuel is a bar of sixteen
        table(f, "PaA", [sum(0x08 >> (2 * i) for i in range(min(n, 2))) for n in range(7)], "parts in stock, the first two")
        table(f, "PaB", [sum(1 << (2 * i) for i in range(max(0, n - 2))) for n in range(7)], "the other four")
        bar = lambda n, lo, hi: [i for i in range(lo, hi) if i < n]
        table(f, "FuA", [sum(0x10 << i for i in bar(n, 0, 4)) for n in range(17)], "the fuel bar's first four dots")
        table(f, "FuB", [sum(0x80 >> (i - 4) for i in bar(n, 4, 12)) for n in range(17)], "the next eight")
        table(f, "FuC", [sum(1 << (i - 12) for i in bar(n, 12, 16)) for n in range(17)], "the last four")
        c = {"NO_PLANE": R.NO_PLANE, "WANT_FUEL": R.WANT_FUEL, "WANT_MEND": R.WANT_MEND, "PLACES": R.PLACES,
             "LENGTH": R.LENGTH, "START_PLACES": R.START_PLACES, "STAY": R.STAY, "HAND_TICKS": R.HAND_TICKS,
             "APPROACH": R.APPROACH, "ROW_TICKS": R.ROW_TICKS, "MOW": R.MOW, "ROUGH_MAX": R.ROUGH_MAX,
             "STORM": R.STORM, "STORM_ROUGH": R.STORM_ROUGH, "SHOW": R.SHOW, "START_NAME": R.START_NAME,
             "LOST_NAME": R.LOST_NAME, "AWAY_NAME": R.AWAY_NAME, "PARTS_LOT": R.PARTS_LOT,
             "PARTS_COST_T": T(R.PARTS_COST), "FUEL_WEEKS": R.FUEL_WEEKS, "PARTS_WEEKS": R.PARTS_WEEKS,
             "HAND_WAGE_T": T(R.HAND_WAGE), "NO_HAND": R.NO_HAND, "HIRED": R.HIRED, "LEAVING": R.LEAVING, "FRESH": R.FRESH,
             "SOLD_RANK": R.SOLD_RANK, "PLACE_COST_T": T(R.PLACE_COST), "HANGAR_COST_T": T(R.HANGAR_COST),
             "START_DEBT_T": T(R.START_DEBT), "MONEY_MAX_T": T(R.MONEY_MAX), "START_FUEL": R.TANKS[0],
             "START_PARTS": 2, "START_KX": R.PLACE_DOTS // 2, "FIRST_YEAR2": R.FIRST_YEAR % 100,
             "TICKS_PER_WEEK": R.TICKS_PER_WEEK, "WEEKS": R.WEEKS, "SEASONS": R.SEASONS}
        g = R.Field(1)
        assert (g.fuel, g.parts, g.x, g.side) == (c["START_FUEL"], c["START_PARTS"], c["START_KX"], R.APRON)
        assert (R.RUNWAY, R.APRON) == (0, 1) and T(R.PARTS_COST) < 256 and T(R.HANGAR_COST) < 256
        for k, v in c.items():
            f.write(f"{k} = {v}\n")
        f.write("\n")
        table(f, "TakesTab", [p[3] for p in P], "the fuel each kind takes")
        table(f, "FuelPayTab", [T(p[3] * R.FUEL_SELL) for p in P], "and pays for it, in tens of dollars")
        table(f, "FeeTab", [T(p[2]) for p in P], "the landing fee")
        table(f, "RepairTab", [T(p[4]) for p in P], "what a repair pays")
        table(f, "TroubleTab", [p[5] for p in P], "the chance in 256 of landing with trouble")
        table(f, "RentTab", [T(p[6]) for p in P], "a visit in a hangar")
        table(f, "MixA", [m[0] for m in R.MIX], "by runway: of 16 planes, this many are light")
        table(f, "MixB", [m[0] + m[1] for m in R.MIX], "and this many light or twin")
        table(f, "JobTicks", [0, R.FUEL_TICKS, R.MEND_TICKS, R.MOW_TICKS])
        table(f, "TankTab", R.TANKS)
        table(f, "GrassTab", R.GRASS, "a week's growth, by season")
        table(f, "FogTab", R.FOG)
        traffic = [R.SEASON_AIR[s % 4] * lv["year"][s // 4] // 4 for lv in R.LEVELS for s in range(R.SEASONS)]
        assert max(traffic) < 128
        table(f, "TrafficTab", traffic, "how busy the sky is, by level and season")
        table(f, "SeasonBase", [0, R.SEASONS, 2 * R.SEASONS])
        table(f, "LeaseTab", [T(v) for v in R.LEASE], "tens of dollars a season, by year")
        table(f, "PlaceUp", [T(n * R.PLACE_UPKEEP) for n in range(7)])
        table(f, "HangarUp", [T(n * R.HANGAR_UPKEEP) for n in range(7)])
        table(f, "TankUp", [T(n * R.TANK_UPKEEP) for n in range(3)])
        table(f, "RunwayUp", [T(v) for v in R.RUNWAY_UPKEEP])
        assert max(T(6 * R.HANGAR_UPKEEP), T(max(R.RUNWAY_UPKEEP)), T(max(R.LEASE))) < 256
        half = lambda v: T(v) // 2
        worth = {"PlaceW": [half(max(0, n - R.START_PLACES) * R.PLACE_COST) for n in range(7)],
                 "HangarW": [half(n * R.HANGAR_COST) for n in range(7)],
                 "TankW": [half(sum(R.TANK_COST[:n + 1])) for n in range(3)],
                 "RunwayW": [half(sum(R.RUNWAY_COST[:n + 1])) for n in range(3)]}
        for name, vals in worth.items():
            table(f, name + "Lo", [v & 255 for v in vals], "half of what was spent")
            table(f, name + "Hi", [v >> 8 for v in vals])
        table(f, "TankCostLo", [T(v) & 255 for v in R.TANK_COST[1:]], "the next size of tank")
        table(f, "TankCostHi", [T(v) >> 8 for v in R.TANK_COST[1:]])
        table(f, "RunwayCostLo", [T(v) & 255 for v in R.RUNWAY_COST[1:]])
        table(f, "RunwayCostHi", [T(v) >> 8 for v in R.RUNWAY_COST[1:]])
        table(f, "StartCashLo", [T(lv["cash"]) & 255 for lv in R.LEVELS])
        table(f, "StartCashHi", [T(lv["cash"]) >> 8 for lv in R.LEVELS])
        table(f, "CreditLo", [T(lv["credit"]) & 255 for lv in R.LEVELS])
        table(f, "CreditHi", [T(lv["credit"]) >> 8 for lv in R.LEVELS])
        assert R.RANK_WORTH[0] == 0 and len(R.RANKS) == 5
        table(f, "RankLo", [T(v) & 255 for v in R.RANK_WORTH[1:]])
        table(f, "RankHi", [T(v) >> 8 for v in R.RANK_WORTH[1:]])

    with open(os.path.join(out, "tables2.inc"), "w") as f:
        f.write("; Made by tools/make_tables.py. Do not edit. Words and numbers, bank 2.\n")
        # ---- the status strips: "SPR 46$1500" and "P02 N128 F24", twelve characters in six cells
        cells = Cells()
        cells.group("StMonA", [s[:2] for s in R.SEASON_NAMES])
        cells.group("StMonB", [s[2] + " " for s in R.SEASON_NAMES])
        cells.group("StYear", [str(R.FIRST_YEAR % 100 + y) for y in range(10)])
        number_cells(cells, "St")
        cells.group("StP", [f"P{d}" for d in range(10)])
        cells.group("StD", [f"{d} " for d in range(10)])
        cells.group("StF", [f"N{d}" for d in range(10)])
        cells.group("StM", [" F"])
        cells.emit(f)
        emit_lines(f, [("RECALLED", "BANK TOOK IT"), ("SURVIVED", " TEN YEARS  "), ("RESIGNED", " LEASE SOLD ")], "Line")

    with open(os.path.join(out, "tables5.inc"), "w") as f:
        f.write("; Made by tools/make_tables.py. Do not edit. The pages' words, bank 5.\n")
        cells = Cells()
        number_cells(cells, "Nm")
        cells.emit(f, "NCell")
        lines = [("NAME0", " NEW PLACE  "), ("NAME1", "   HANGAR   "), ("NAME2", "BIGGER TANK "),
                 ("NAME3", "LONG RUNWAY "), ("NAME4", "PAVED RUNWAY"), ("NAME5", "PAVED RUNWAY"),
                 ("SHED", "  THE SHED  "), ("BUILDHDR", "   BUILD    "), ("BOOKS", " THE BOOKS  "),
                 ("FUELDUE", "FUEL ON WAY "), ("ORDERPARTS", "PARTS   $200"), ("PARTSDUE", "PARTS ON WAY"),
                 ("HIRE", "HIRE    $250"), ("LETGO", "LET HAND GO "), ("KEEPON", "KEEP HAND ON"), ("BUILD", "   BUILD    "),
                 ("SEEBOOKS", " SEE BOOKS  "), ("BACK", "BACK TO WORK"),
                 ("BUILDIT", " BUILD THIS "), ("NEXT", " NEXT KIND  "), ("GOBACK", "  GO BACK   "),
                 ("BORROW", "BORROW  $500"), ("REPAY", "REPAY   $500"), ("SELLUP", " SELL LEASE ")]
        assert R.PARTS_COST == 200 and R.HAND_WAGE == 250
        emit_lines(f, lines, "SLine")
        emit_labels(f, ["CASH", "FUEL", "PARTS", "FILL", "COST", "HAVE", "DEBT", "COSTS", "TAKEN", "WORTH"], "Lab", "LAB_")

    with open(os.path.join(out, "tables6.inc"), "w") as f:
        f.write("; Made by tools/make_tables.py. Do not edit. The end screen's words, bank 6.\n")
        cells = Cells()
        number_cells(cells, "En")
        cells.emit(f, "ECell")
        lines = [(f"RANK{i}", r.center(12)) for i, r in enumerate(R.RANKS)]
        lines += [("RANK5", "BANK TOOK IT"),
                  ("OPEN", " TEN YEARS  "), ("SHUT", " GAME OVER  "), ("ESOLD", " LEASE SOLD "),
                  ("DEBTFREE", " DEBT FREE  "), ("NEVERSHORT", "NEVER SHORT "),
                  ("FULLAPRON", " FULL APRON "), ("PAVED", "   PAVED    "),
                  ("AGAIN", " PRESS FIRE ")]
        emit_lines(f, lines, "ELine")
        emit_labels(f, ["YEAR", "PLACES", "WORTH"], "ELab", "ELAB_")

    with open(os.path.join(out, "tables3.inc"), "w") as f:
        f.write("; Made by tools/make_tables.py. Do not edit. The title screen's words, bank 3.\n")
        emit_lines(f, [("KEEPERS", "  KEEPERS   "), ("ROADSIDE", "  AIRFIELD  "),
                       ("EASY", " LEVEL EASY "), ("NORMAL", "LEVEL NORMAL"), ("HARD", " LEVEL HARD "),
                       ("SOUND_ON", "  SOUND ON  "), ("SOUND_OFF", " SOUND OFF  "),
                       ("FIRE", " PRESS FIRE ")], "TLine")
        f.write("\n        ALIGN 256\n; planes and the keeper again, for the title's picture\n")
        pics = [parked("LIGHT"), parked("TWIN"), parked("LINER"), parked("LIGHT", hangar=True),
                parked("TWIN", trouble=True), parked("LINER", hangar=True)]
        for k, p in enumerate(pics):
            emit(f, f"TPic{k}", p, ROW_H)
        order = [0, 1, 2, 3, 5, 4, 0, 2]
        f.write("TPicLo\n        .byte " + ", ".join(f"<TPic{k}" for k in order) + "\n")
        f.write("TPicHi\n        .byte " + ", ".join(f">TPic{k}" for k in order) + "\n")
        emit(f, "TAttGfx", rows(GOVERNOR), AISLE_H)
        emit(f, "TAttCol", cols(GOVERNOR), AISLE_H, as_colour=True)
    print("tables written.")


if __name__ == "__main__":
    main()
