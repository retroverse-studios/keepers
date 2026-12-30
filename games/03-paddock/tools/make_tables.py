"""Write src/gen/*.inc: the pictures, the words and the tables the cartridge reads.

Pictures are drawn here as text, top row first. The kernel counts its line
number down, so each is written to the file bottom row first.
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "sims"))
sys.path.insert(1, os.path.join(HERE, "..", "..", "01-arcade", "tools"))
sys.path.insert(2, os.path.join(HERE, "..", "..", "01-arcade", "sims"))
import park_model as M                                   # noqa: E402
from make_tables import Cells, number_cells, emit_lines, cell, table   # noqa: E402

BAND_H = 28                  # lines in a pen's band
GROUND, KEEPER_TOP = 8, 11   # the row the animals stand on, and the row of the keeper's cap
X0 = 16                      # the dot on screen where a pen's gate is
PATH_X = 134                 # where a loose animal stands on the visitors' path

# The animals face left as drawn, and are drawn twice as wide.
ANIMALS = {
    "IGUANODON": (0xC8, """
.XX.....
X.XX....
XXXX....
.XXX....
..XXX...
..XXXX..
.XXXXXX.
X.XXXXXX
..XXXXXX
..XXXXX.
..XX.XX.
..XX.XX.
..X...X.
.XX..XX.
"""),
    "STEGOSAUR": (0xDA, """
...X.X..
..XXXXX.
.X.XXX.X
..XXXXX.
.XXXXXXX
X.XXXXXX
XXXXXXXX
.XXXXXX.
.XX..XX.
.XX..XX.
.XX..XX.
"""),
    "TRICERATOPS": (0x2A, """
.XX.....
XX.X....
.XXXXXX.
X.XXXXXX
XXXXXXXX
.XXXXXXX
.XXXXXXX
.XX..XX.
.XX..XX.
.XX..XX.
"""),
    "BRACHIOSAUR": (0x9A, """
XX......
X.X.....
.XX.....
.XX.....
.XX.....
.XX.....
.XXX....
.XXXXX..
.XXXXXX.
.XXXXXXX
.XXXXXXX
.XXXXXXX
.XX..XX.
.XX..XX.
.XX..XX.
.XX..XX.
"""),
    "ALLOSAUR": (0x38, """
XXX.....
XX.X....
X.XX....
.XXX....
.XXXX...
X.XXXX..
..XXXXXX
..XXXXXX
..XXXX..
..XX.X..
..XX.X..
..X..X..
.XX.XX..
"""),
    "TYRANNOSAUR": (0x46, """
.XXXX...
XX.XX...
XXXXX...
X.X.X...
XXXX....
..XXX...
..XXXX..
.XXXXXX.
X.XXXXXX
..XXXXXX
..XXXXXX
..XXXXX.
..XX.XX.
..XX.XX.
..XX.XX.
.XXX.XX.
"""),
}
assert list(ANIMALS) == [a[0] for a in M.ANIMALS]

# The keeper: the same figure, in the same clothes, as the arcade's attendant
# and the railway's stationmaster.
KEEPER = ["""
..XXXX..
.XXXXXX.
..XXXX..
..XXXX..
.XXXXXX.
X.XXXX.X
X.XXXX.X
..XXXX..
..X..X..
.XX..XX.
""", """
..XXXX..
.XXXXXX.
..XXXX..
..XXXX..
.XXXXXX.
.XXXXXX.
..XXXX..
..XXXX..
...XX...
..XXX...
"""]
DRESS = [0xF4, 0xF4, 0x3C, 0x3C, 0x0E, 0x0E, 0x0E, 0x86, 0x86, 0x04]
GROUNDS = [0xE2, 0xD2, 0xC2, 0xB2, 0xA2]      # each pen's ground


# A visitor in the queue at the gate: hat, face, coat, legs.
VISITOR = """
.XXXX... 04
XXXXXX.. 04
.XXXX... 3C
.XXXX... 3C
XXXXXX.. 66
XXXXXX.. 66
.XXXX... 66
.X..X... 02
"""


# What the top line says for a moment when fire is pressed.
MESSAGES = [("FED", "    FED     "), ("MENDED", "   MENDED   "), ("DARTED", "   DARTED   "),
            ("NOTHUNGRY", " NOT HUNGRY "), ("FENCEOK", "FENCE IS OK "), ("GOTOEND", "GO TO AN END"),
            ("NOTHING", "NOTHING HERE")]
assert len(MESSAGES) <= 7


def rows(art):
    return art.strip().splitlines()


def picture(f, label, art, top):
    """A picture as a band-high column: its top line on row `top`."""
    lines = rows(art)
    col = ["........"] * BAND_H
    for i, line in enumerate(lines):
        assert len(line) == 8, (label, line)
        col[BAND_H - 1 - top + i] = line
    assert col[0] == col[-1] == "........", label
    f.write(f"{label}\n")
    for line in reversed(col):
        f.write("        .byte %" + line.replace(".", "0").replace("X", "1") + "\n")


def playfield(f):
    """A pen's playfield, row by row. The playfield is mirrored, so each
    register has a value for the left half of a line and one for the right.
    The gate post is at dots 12 to 15; the fence at dots 120 to 123."""
    t = {k: [0] * BAND_H for k in ("Pf0L", "Pf1L", "Pf2", "Pf0R", "Pf1R")}
    # The gate post is missile 0: see GATE_X. The fence has four rails when
    # it is sound and loses them from the top as it wears: RailPage holds
    # the right half's PF1 for each number of rails.
    assert all(v[0] == 0 and v[-1] == 0 for v in t.values()), "a band's first and last lines are bare"
    f.write("\n        ALIGN 256\n")
    for k, v in t.items():
        if k != "Pf1R":
            table(f, k, v)
    f.write("\n        ALIGN 256\nRailPage\n")
    rail_rows = [7, 13, 19, 25]                          # bottom rail first
    for n in range(5):
        v = [0] * BAND_H
        for row in range(2, 26):
            v[row] = 0x0C if row in rail_rows[:n] else 0x04
        table(f, f"Rail{n}", v)


def packed(f, cells, name, whole=False):
    """Cells.emit, with the cells begun wherever the slice has got to: where one would cross a page it moves to the next."""
    for i, c in enumerate(cells.order):
        f.write("        IF (* & $FF) > $FB\n        ALIGN 256\n        ENDIF\n")
        f.write(f"{name}{i}  .byte " + ", ".join(f"${v:02X}" for v in c) + "\n")
    for label, idx in cells.groups:
        for half, op in (("Lo", "<"), ("Hi", ">")):
            if whole and len(idx) > 100:                         # and the long tables may not either: DrawLab counts cycles
                f.write(f"        IF (* & $FF) + {len(idx)} > 256\n        ALIGN 256\n        ENDIF\n")
            table(f, label + half, [f"{op}{name}{j}" for j in idx])


def main():
    out = os.path.join(HERE, "..", "src", "gen")
    os.makedirs(out, exist_ok=True)
    tens = lambda v: v // 10
    lo = lambda vals: [v & 255 for v in vals]
    hi = lambda vals: [v >> 8 for v in vals]
    A = M.ANIMALS

    def begin(name, what):
        f = open(os.path.join(out, name), "w")
        f.write(f"; Made by tools/make_tables.py. Do not edit. {what}\n")
        return f

    # the sounds, quietest first: frames, AUDC, AUDF, and how far the pitch slides as it plays
    sounds = [("NO", 4, 6, 28, 0), ("FEED", 8, 12, 14, 0), ("MEND", 10, 8, 6, 0), ("DART", 14, 4, 4, 3), ("SEASON", 30, 12, 6, 7),
              ("STORM", 40, 8, 24, 3), ("SICK", 50, 12, 20, 7), ("ESCAPE", 60, 4, 10, 7), ("HURT", 40, 6, 20, 7)]

    with begin("consts.inc", "The rules' numbers.") as f:
        f.write(f"BAND_H = {BAND_H}\nX0 = {X0}\nPATH_X = {PATH_X}\nGATE_X = 8\n")
        for i, snd in enumerate(sounds):
            f.write(f"SND_{snd[0]} = {i + 1}\n")
        for i, (name, _) in enumerate(MESSAGES):
            f.write(f"MSG_{name} = {i + 1}\n")
        for name in ("TICKS_PER_WEEK", "WEEKS", "SEASONS", "PENS", "KINDS", "NO_KIND", "IN", "LOOSE", "DARTED",
                     "HUNGRY", "STARVING", "FEED_AT", "SICK_MAX", "SICK_CHANCE", "STARVE_CHANCE", "WEAK",
                     "CAUGHT_FENCE", "LENGTH", "NEAR", "ROW_TICKS", "FEED_TICKS", "MEND_TICKS", "DART_TICKS",
                     "WARDEN_TICKS", "NAME_ESCAPE", "NAME_SCARE", "NAME_HURT", "NAME_DEATH", "PRICE_MAX",
                     "START_NAME"):
            f.write(f"{name} = {getattr(M, name)}\n")
        assert M.SCARE_EVERY == 16, "the cartridge masks the tick with 15"
        assert M.TICKS_PER_WEEK == 64, "and shifts the week's ticks by 6"
        for name in ("VET", "WARDEN_FEE", "HURT_COST", "START_DEBT", "PEN_UPKEEP", "MONEY_MAX"):
            f.write(f"{name} = {tens(getattr(M, name))}\n")

    with begin("tables0.inc", "The park's pictures, slice 0.") as f:
        f.write("\n        ALIGN 256\nGfxPage\n")
        f.write("BlankGfx\n        ds %d, 0\n" % BAND_H)
        for name, (_, art) in ANIMALS.items():
            picture(f, f"Anim{name.title()}", art, GROUND + len(rows(art)) - 1)
        for i, art in enumerate(KEEPER):
            picture(f, f"Keeper{i}", art, KEEPER_TOP)
        f.write("GfxEnd\n")
        f.write("\n        ALIGN 256\nColPage\n")
        col = [0] * BAND_H
        for i, c in enumerate(DRESS):
            col[KEEPER_TOP - i] = c
        table(f, "ColKeeper", col)
        for name, (colour, _) in ANIMALS.items():
            table(f, f"Col{name.title()}", [colour] * BAND_H)
        playfield(f)
        table(f, "SndLen", [0] + [x[1] for x in sounds])
        table(f, "SndC", [0] + [x[2] for x in sounds])
        table(f, "SndF", [0] + [x[3] for x in sounds])
        table(f, "SndSlide", [0] + [x[4] for x in sounds])
        vis = [line.split() for line in VISITOR.strip().splitlines()]
        f.write("VisGfx  ; a visitor, bottom row first\n")
        for g, _ in reversed(vis):
            f.write("        .byte %" + g.replace(".", "0").replace("X", "1") + "\n")
        f.write("VisCol\n")
        for _, c in reversed(vis):
            f.write(f"        .byte ${c}\n")

    with begin("tables15.inc", "What the last slice needs.") as f:
        table(f, "AnimLo", [f"<Anim{n.title()}" for n in ANIMALS])
        table(f, "AnimCol", [c for c, _ in ANIMALS.values()], "an animal's colour, as player 0")
        table(f, "AnimColLo", [f"<Col{n.title()}" for n in ANIMALS], "and its table of colours, as player 1")
        table(f, "HomeX", [44, 68, 52, 76, 60], "where each pen's animal stands")
        table(f, "Ground", GROUNDS, "each pen's ground,")
        table(f, "Faint", [g + 2 for g in GROUNDS], "and a pen not built: a faint plan of it")
        table(f, "RailLo", [f"<Rail{n}" for n in range(5)], "the fence's rails, by how many")
        table(f, "KMove", [a[8] for a in A], "by kind")
        table(f, "KMeat", [int(a[9]) for a in A])

    # Some of the rules' tables are in more than one slice, where they have the
    # slice's name for a start: macros, so that each is written once.
    def shared(f, name, *tables):
        f.write(f"        MAC {name}\n")
        for label, values, *note in tables:
            table(f, label, values, *note)
        f.write("        ENDM\n")
    with begin("tables1.inc", "The rules' tables, slices 1, 4 and 12.") as f:
        shared(f, "TABLES_RULES",
               ("KFeed", [tens(a[4]) for a in A], "tens of dollars"),
               ("KDanger", [a[7] for a in A]),
               ("MendCost", [tens(x[3]) for x in M.FENCES]),
               ("RFenceMax", [x[1] for x in M.FENCES], "by grade"),
               ("HurtMax", [lv["hurt_max"] for lv in M.LEVELS]),
               ("StartCashLo", lo([tens(lv["start_cash"]) for lv in M.LEVELS])),
               ("StartCashHi", hi([tens(lv["start_cash"]) for lv in M.LEVELS])),
               ("RCreditLo", lo([tens(lv["credit"]) for lv in M.LEVELS])),
               ("RCreditHi", hi([tens(lv["credit"]) for lv in M.LEVELS])))
        shared(f, "TABLES_COSTS",
               ("{1}By10", [0, 10, 20]),
               ("{1}Rates", [tens(r) for lv in M.LEVELS for r in lv["rates"]], "level * 10 + year, tens of dollars"),
               ("{1}WagesLo", lo([tens(a[10]) for a in A])),
               ("{1}WagesHi", hi([tens(a[10]) for a in A])))
        shared(f, "TABLES_DRAW",
               ("{1}Draw", [a[3] for a in A]))
        shared(f, "TABLES_WEEK",
               ("KAppetite", [a[5] for a in A]),
               ("KWear", [a[6] for a in A]),
               ("PriceCrowd", M.PRICE_CROWD),
               ("LevelBy4", [0, 4, 8]),
               ("LevelBy40", [0, 40, 80]),
               ("CrowdA", [M.SEASON_CROWD[s % 4] * lv["year"][s // 4] // 4 for lv in M.LEVELS
                           for s in range(M.SEASONS)], "level * 40 + season: the season's and the year's part of the crowd"),
               ("Storm", [lv["storm"] * M.STORM_SEASON[s] for lv in M.LEVELS for s in range(4)], "level * 4 + season"))
        half = [0] + [tens(sum(c // 2 for c in M.PEN_COST[:n])) for n in range(1, 6)]
        assert M.RANK_WORTH[0] == 0
        shared(f, "TABLES_SUMS",
               ("KOut", [a[1] for a in A], "by kind: the year it comes out"),
               ("KPriceLo", lo([tens(a[2]) for a in A])),
               ("KPriceHi", hi([tens(a[2]) for a in A])),
               ("KResaleLo", lo([tens(M.resale(k)) for k in range(M.KINDS)])),
               ("KResaleHi", hi([tens(M.resale(k)) for k in range(M.KINDS)])),
               ("FenceMax", [x[1] for x in M.FENCES], "by grade"),
               ("FenceCostLo", lo([tens(x[2]) for x in M.FENCES])),
               ("FenceCostHi", hi([tens(x[2]) for x in M.FENCES])),
               ("PenCostLo", lo([tens(c) for c in M.PEN_COST])),
               ("PenCostHi", hi([tens(c) for c in M.PEN_COST])),
               ("HalfPensLo", lo(half), "by pens built: half what they cost"),
               ("HalfPensHi", hi(half)),
               ("CreditLo", lo([tens(lv["credit"]) for lv in M.LEVELS])),
               ("CreditHi", hi([tens(lv["credit"]) for lv in M.LEVELS])),
               ("RankLo", lo([tens(w) for w in M.RANK_WORTH[1:]]), "tens of dollars"),
               ("RankHi", hi([tens(w) for w in M.RANK_WORTH[1:]])))
        g = M.Park(1)
        assert g.kind[0] == M.IGUANODON and g.fence[0] == M.FENCES[0][1] and g.price == 1

    with begin("tables2.inc", "The strip's words, slice 2.") as f:
        emit_lines(f, [("SCLOSED", "PARK CLOSED "), ("SOPEN", " STILL OPEN "), ("SSHUT", " SHUT DOWN  "),
                       ("SSOLD", " PARK SOLD  "), ("SALARM", "PATH CLEARED"), ("NNOTBUILT", " NOT BUILT  "), ("NEMPTY", " EMPTY PEN  "),
                       ("NLOOSE", "IT IS LOOSE "), ("NMEND", " MEND FENCE "), ("NVET", "SICK GET VET"),
                       ("NFEED", "FEED AT GATE"), ("NWELL", "ALL IS WELL ")] + [(f"MSG{i + 1}", t) for i, (_, t) in enumerate(MESSAGES)],
                   "Line")
        cells = Cells()
        cells.group("StSeaA", [n[:2] for n in M.SEASON_NAMES])
        cells.group("StSeaB", [n[2] + " " for n in M.SEASON_NAMES])
        cells.group("StYear", [f"{(M.FIRST_YEAR + y) % 100:02}" for y in range(10)])
        number_cells(cells, "St")
        packed(f, cells, "Cell")

    with begin("tables3.inc", "The title's words, slice 3.") as f:
        lines = [("KEEPERS", "  KEEPERS   "), ("PADDOCK", "  PADDOCK   ")]
        lines += [(n, f"LEVEL {n}".ljust(12)) for n in M.LEVEL_NAMES]
        lines += [("SOUNDON", "SOUND ON    "), ("SOUNDOFF", "SOUND OFF   "), ("FIRE", " PRESS FIRE ")]
        emit_lines(f, lines, "TLine")
        art = rows(ANIMALS["TYRANNOSAUR"][1])
        f.write(f"TDINO_H = {len(art)}\nTDino    ; the title's tyrannosaur, bottom row first\n")
        for line in reversed(art):
            f.write("        .byte %" + line.replace(".", "0").replace("X", "1") + "\n")

    with begin("tables5.inc", "The pages' labels and numbers, slice 6.") as f:
        labels = ["CASH", "DEBT", "COST", "TAKEN", "WORTH", "NAME", "DRAW", "WAGES", "HUNGER", "FENCE", "SELL",
                  "TIMBER", "STEEL", "TICKET", "FAIR", "STALLS", "SEASON"]
        assert len(labels) <= 17, "a page of labels"
        f.write("\n        ALIGN 256\n")
        for i, name in enumerate(labels):
            f.write(f"LAB_{name.strip()} = {i}\nSLab{i}    ; \"{name}\"\n")
            for c in range(3):
                f.write("        .byte " + ", ".join(f"${v:02X}" for v in cell(f"{name:6}"[2 * c:2 * c + 2])) + "\n")
        table(f, "SLabLo", [f"<SLab{i}" for i in range(len(labels))])
        table(f, "SLabHi", [f">SLab{i}" for i in range(len(labels))])
        cells = Cells()
        number_cells(cells, "Nm")
        # three more things to say in a number's place: a price of $1 to $4, where the pairs of
        # digits have places to spare, and SHORT
        groups = {name: idx for name, idx in cells.groups}

        def put(name, at, text):
            if cell(text) not in cells.order:
                cells.order.append(cell(text))
            groups[name][at:at + 1] = [cells.order.index(cell(text))]
        for d in range(1, M.PRICE_MAX + 1):
            put("NmPair", 0x0A + d, f"${d}")
        assert len(groups["NmSign"]) == 23 and len(groups["NmLast"]) == 12
        put("NmSign", 23, " S")
        put("NmPair", 0x0F, "HO")
        put("NmLast", 12, "RT")
        packed(f, cells, "NCell", whole=True)

    with begin("tables6.inc", "Lines of words for the pages, the end screen and the code's, slice 7.") as f:
        assert len(M.RANKS) == 5
        lines = [(f"PEN{i}", f"PEN {i + 1}".ljust(12)) for i in range(M.PENS)]
        lines += [(f"K{i}", a[0].ljust(12)) for i, a in enumerate(A)]
        lines += [("BUILD", "BUILD PEN   "), ("NOTYET", "NOT YET     "), ("BORROW", "BORROW $500 "),
                  ("BOOKS", "THE BOOKS   "), ("BACK", "BACK TO WORK"), ("BUY", "BUY THIS ONE"),
                  ("NEXT", "NEXT ANIMAL "), ("VET", f"VET    ${M.VET} ".ljust(12)), ("BEST", "BEST FENCE  "),
                  ("WELL", "IT IS WELL  "), ("SICK", "IT IS SICK  "), ("HUNGRY", "IT IS HUNGRY"),
                  ("OUT", "IT IS LOOSE ")]
        lines += [("REPAY", "REPAY $500  "), ("GOBACK", "GO BACK     "), ("SELLPARK", "SELL PARK   "), ("ALARM", "   ALARM    "),
                  ("STAY", "STAY OPEN   "), ("CLEAR", "CLEAR PATH  "),
                  ("WARDENS", f"WARDENS ${M.WARDEN_FEE}".ljust(12))]
        lines += [("ECLOSED", "PARK CLOSED "), ("EOPEN", " STILL OPEN "), ("ESHUT", " SHUT DOWN  "),
                  ("ESOLD", " PARK SOLD  ")]
        lines += [(f"RANK{i}", r.center(12)) for i, r in enumerate(M.RANKS)]
        lines += [("GONE", f"GONE IN {M.FIRST_YEAR // 100}  "), ("DEBTFREE", " DEBT FREE  "),
                  ("NEVERSHORT", "NEVER SHORT "), ("FULLPARK", " FULL PARK  "), ("NOESCAPE", " NO ESCAPE  "),
                  ("REPORT", "REPORT CODE "), ("AGAIN", " PLAY AGAIN "),
                  ("SCAN1", " SCAN WITH  "), ("SCAN2", " YOUR PHONE "), ("FIREBACK", " FIRE  BACK ")]
        assert all(len(t) == 12 for _, t in lines), [t for _, t in lines if len(t) != 12]
        emit_lines(f, lines, "SLine")
        f.write("\n        IF (* & $FF) > 206        ; the years' cells, in one page\n        ALIGN 256\n        ENDIF\n")
        for y in range(10):
            f.write(f"YCell{y}  .byte " + ", ".join(f"${v:02X}" for v in cell(f"{(M.FIRST_YEAR + y) % 100:02}")) + "\n")
        table(f, "YearLo", [f"<YCell{y}" for y in range(10)])
    print("tables written.")


if __name__ == "__main__":
    main()
