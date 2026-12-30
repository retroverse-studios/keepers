"""Write src/gen/*.inc: the pictures, the words and the tables the cartridge reads.

Pictures are drawn here as text, top row first. The kernel counts its line
number down, so each is written to the file bottom row first.
"""
import io
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "sims"))
sys.path.insert(1, os.path.join(HERE, "..", "..", "01-arcade", "tools"))
sys.path.insert(2, os.path.join(HERE, "..", "..", "01-arcade", "sims"))
import line_model as M                                   # noqa: E402
from make_tables import Cells, number_cells, emit_lines, cell, table   # noqa: E402

BAND_H = 36                  # lines in a track's band
TRAIN_TOP, RAIL_TOP, MASTER_TOP = 24, 16, 12   # the row each thing's top line is on
X0 = 16                      # the dot on screen where a track starts

# Engines face left as drawn: chimney first.
TRAINS = {
    "TANK": """
..X.....
..X.XXX.
XXXXX.X.
XXXXXXX.
XXXXXXXX
XXXXXXXX
.XX..XX.
.XX..XX.
""",
    "GOODS": """
.X......
.X...XXX
XXXXXX.X
XXXXXXXX
XXXXXXXX
XXXXXXXX
XX.XX.XX
XX.XX.XX
""",
    "HEAVY": """
XX......
XX..XXXX
XXXXXX.X
XXXXXXXX
XXXXXXXX
XXXXXXXX
X.XX.XX.
XXXXXXXX
""",
}
MASTER = ["""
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
WASH = """
X..X..X.
.XX.XX.X
X..X..X.
.XX.XX.X
X..X..X.
.XX.XX.X
"""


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


def shape(f, name, far_block, rail_far):
    """A band's playfield, row by row. The playfield is mirrored, so each
    register has a value for the left half of a line and one for the right.
    far_block: (register, value) of the far station. rail_far: PF1 on the
    right half of the rail's lines."""
    t = {k: [0] * BAND_H for k in ("Pf0L", "Pf1L", "Pf2", "Pf0R", "Pf1R")}
    for row in range(TRAIN_TOP - 7, 31):                 # the platform and the far station
        t["Pf0L"][row] = 0xC0
        t[far_block[0]][row] = far_block[1]
    for row in (RAIL_TOP, RAIL_TOP - 1):                 # the rail
        t["Pf0L"][row] = 0xC0
        t["Pf0R"][row] = 0xC0 if far_block[0] == "Pf0R" else 0
        t["Pf1L"][row] = t["Pf2"][row] = 0xFF
        t["Pf1R"][row] = rail_far
    for row in (30, 29):                                 # roofs
        t["Pf0L"][row] = 0x80
        t[far_block[0]][row] = far_block[2]
    assert all(v[0] == 0 and v[-1] == 0 for v in t.values()), "a band's first and last lines are bare"
    f.write("\n        ALIGN 256\n")
    for k, v in t.items():
        table(f, f"{k}{name}", v)


def main():
    out = os.path.join(HERE, "..", "src", "gen")
    os.makedirs(out, exist_ok=True)
    tens = lambda v: v // 10

    with open(os.path.join(out, "tables0.inc"), "w") as f:
        f.write("; Made by tools/make_tables.py. Do not edit. The floor's pictures, slice 0.\n")
        f.write(f"BAND_H = {BAND_H}\nX0 = {X0}\n")
        f.write("\n        ALIGN 256\nGfxPage\n")
        f.write("BlankGfx\n        ds %d, 0\n" % BAND_H)
        for name, art in TRAINS.items():
            picture(f, f"Train{name.title()}", art, TRAIN_TOP)
        for i, art in enumerate(MASTER):
            picture(f, f"Master{i}", art, MASTER_TOP)
        picture(f, "WashGfx", WASH, RAIL_TOP + 2)
        f.write("GfxEnd\n")
        # The stationmaster's colours, line by line: the arcade attendant's cap,
        # face, white shirt, blue trousers and dark shoes. One figure for the series.
        dress = [0xF4, 0xF4, 0x3C, 0x3C, 0x0E, 0x0E, 0x0E, 0x86, 0x86, 0x04]
        assert len(dress) == len(rows(MASTER[0]))
        col = [0] * BAND_H
        for i, c in enumerate(dress):
            col[MASTER_TOP - i] = c
        f.write("        IF (* & 255) > %d\n        ALIGN 256\n        ENDIF\nColPage\n" % (255 - 2 * BAND_H))
        table(f, "ColMaster", col)
        table(f, "ColWash", [0x9C] * BAND_H)
        shape(f, "A", ("Pf1R", 0x03, 0x01), 0x00)        # the station at dots 112 to 119, the rail to 111
        shape(f, "B", ("Pf0R", 0xC0, 0x80), 0xFF)        # the station at 144 to 151, the rail to 143
        # the sounds, quietest first: frames, AUDC, AUDF, and how far the pitch slides as it plays
        sounds = [("SALE", 6, 4, 12, 0), ("DEPART", 22, 4, 7, 1), ("FIX", 8, 12, 9, 0), ("SEASON", 30, 12, 6, 7),
                  ("WASH", 30, 8, 18, 3), ("BREAK", 40, 6, 22, 7)]
        for i, snd in enumerate(sounds):
            f.write(f"SND_{snd[0]} = {i + 1}\n")
        table(f, "SndLen", [0] + [x[1] for x in sounds])
        table(f, "SndC", [0] + [x[2] for x in sounds])
        table(f, "SndF", [0] + [x[3] for x in sounds])
        table(f, "SndSlide", [0] + [x[4] for x in sounds])

    with open(os.path.join(out, "tables1.inc"), "w") as f:
        f.write("; Made by tools/make_tables.py. Do not edit. The rules' numbers, in the last slice.\n")
        for name in ("TICKS_PER_WEEK", "WEEKS", "SEASONS", "STOCK_MAX", "GLUT_MAX", "DWELL", "NEAR", "ROW_TICKS",
                     "TURN_TICKS", "SERVICE_TICKS", "MEND_TICKS", "WASH_TICKS"):
            f.write(f"{name} = {getattr(M, name)}\n")
        assert M.WAGON_TICKS == 4, "the cartridge shifts twice"
        for name in ("SERVICE_COST", "MEND_COST", "WASH_COST", "WAGES", "START_DEBT"):
            f.write(f"{name} = {tens(getattr(M, name))}\n")
        table(f, "Length", M.LENGTH)
        table(f, "SpotBase", M.SPOT_BASE)
        table(f, "SpotMask", M.SPOT_MASK)
        table(f, "Wagons", [e[3] for e in M.ENGINES])
        table(f, "Speed", [e[4] for e in M.ENGINES])
        table(f, "Coal", [tens(e[5]) for e in M.ENGINES], "tens of dollars")
        table(f, "Wear", [e[6] for e in M.ENGINES])
        table(f, "FixedConds", M.FIXED_CONDS)
        table(f, "Makes", [M.MAKES[p][s] for p in range(5) for s in range(4)], "place * 4 + season")
        table(f, "WashChance", [lv["wash"] * M.WASH_SEASON[s] for lv in M.LEVELS for s in range(4)], "level * 4 + season")
        table(f, "LevelBy10", [0, 10, 20])
        table(f, "Dues", [tens(d) for lv in M.LEVELS for d in lv["dues"]], "level * 10 + year, tens of dollars")
        table(f, "UpkeepSum", [0] + [tens(sum(M.TRACK_UPKEEP[:n])) for n in range(1, 5)], "by tracks open")
        table(f, "StartCashLo", [tens(lv["start_cash"]) & 255 for lv in M.LEVELS])
        table(f, "StartCashHi", [tens(lv["start_cash"]) >> 8 for lv in M.LEVELS])
        table(f, "CreditLo", [tens(lv["credit"]) & 255 for lv in M.LEVELS])
        table(f, "CreditHi", [tens(lv["credit"]) >> 8 for lv in M.LEVELS])
        g = M.Line(1)
        table(f, "EngOut", [e[1] for e in M.ENGINES], "the year an engine comes out")
        table(f, "EngPriceLo", [tens(e[2]) & 255 for e in M.ENGINES])
        table(f, "EngPriceHi", [tens(e[2]) >> 8 for e in M.ENGINES])
        table(f, "Resale", [tens(M.engine_resale(k)) for k in range(3)])
        table(f, "OpenCostLo", [tens(c) & 255 for c in M.OPEN_COST])
        table(f, "OpenCostHi", [tens(c) >> 8 for c in M.OPEN_COST])
        whole = [0] + [tens(sum(M.OPEN_COST[:n])) for n in range(1, 5)]
        table(f, "TrackWorthLo", [v & 255 for v in whole], "by tracks open: what they cost")
        table(f, "TrackWorthHi", [v >> 8 for v in whole])
        assert M.RANK_WORTH[0] == 0
        table(f, "RankLo", [tens(w) & 255 for w in M.RANK_WORTH[1:]], "tens of dollars")
        table(f, "RankHi", [tens(w) >> 8 for w in M.RANK_WORTH[1:]])
        table(f, "YardStart", g.yard)
        table(f, "StockStart", g.stock)
        assert g.trains[0].kind == M.TANK and g.order == [M.MAIL] * 4
        table(f, "TrainLo", [f"<Train{n.title()}" for n in TRAINS])

    with open(os.path.join(out, "tables2.inc"), "w") as f:
        f.write("; Made by tools/make_tables.py. Do not edit. The strip's words, slice 2.\n")
        cells = Cells()
        cells.group("StSeaA", [n[:2] for n in M.SEASON_NAMES])
        cells.group("StSeaB", [n[2] + " " for n in M.SEASON_NAMES])
        cells.group("StYear", [f"{(M.FIRST_YEAR + y) % 100:02}" for y in range(10)])
        number_cells(cells, "St")
        cells.emit(f)
        emit_lines(f, [("SSHUT", "LINE CLOSED "), ("SOPEN", " STILL OPEN "), ("SSOLD", " LINE SOLD  ")], "Line")

    with open(os.path.join(out, "tables3.inc"), "w") as f:
        f.write("; Made by tools/make_tables.py. Do not edit. The title's engine, slice 3.\n")
        f.write("TEng    ; bottom row first\n")
        for line in reversed(rows(TRAINS["GOODS"])):
            f.write("        .byte %" + line.replace(".", "0").replace("X", "1") + "\n")

    with open(os.path.join(out, "tables6.inc"), "w") as f:
        f.write("; Made by tools/make_tables.py. Do not edit. Every line of twelve letters, slice 6.\n")
        assert len(M.RANKS) == 5
        names = ["MINE TRACK", "FARM TRACK", "FOREST TRACK", "PORT TRACK"]
        lines = [(f"NAME{i}", n.ljust(12)) for i, n in enumerate(names)]
        lines += [("CHANGE", "CHANGE LOAD "), ("SERVICE", f"SERVICE ${M.SERVICE_COST} ".ljust(12)),
                  ("YARD", "THE YARD    "), ("BACK", "BACK TO WORK"), ("BUY", "BUY THIS ONE"),
                  ("NEXT", "NEXT ENGINE "), ("BORROW", "BORROW $500 "), ("REPAY", "REPAY $500  "),
                  ("OPEN", "OPEN TRACK  "), ("NOTYET", "NOT YET     "), ("BOOKS", "SEE BOOKS   "),
                  ("GOBACK", "GO BACK     "), ("SELLUP", "SELL LINE   ")]
        lines += [("KEEPERS", "  KEEPERS   "), ("BRANCH", "  JUNCTION  ")]
        lines += [(n, f"LEVEL {n}".ljust(12)) for n in M.LEVEL_NAMES]
        lines += [("SOUNDON", "SOUND ON    "), ("SOUNDOFF", "SOUND OFF   "), ("FIRE", " PRESS FIRE "),
                  ("ESHUT", "LINE CLOSED "), ("EOPEN", " STILL OPEN "), ("ESOLD", " LINE SOLD  ")]
        lines += [(f"RANK{i}", r.center(12)) for i, r in enumerate(M.RANKS)]
        lines += [(f"GONE{y}", f"GONE IN {M.FIRST_YEAR + y}") for y in range(10)]
        lines += [("DEBTFREE", " DEBT FREE  "), ("NEVERSHORT", "NEVER SHORT "),
                  ("FOURTRACKS", "FOUR TRACKS "), ("NOBREAK", "NO BREAKDOWN"),
                  ("REPORT", "REPORT CODE "), ("AGAIN", " PLAY AGAIN "),
                  ("SCAN1", " SCAN WITH  "), ("SCAN2", " YOUR PHONE "), ("FIREBACK", " FIRE  BACK ")]
        emit_lines(f, lines, "SLine")

    with open(os.path.join(out, "tables5.inc"), "w") as f:
        f.write("; Made by tools/make_tables.py. Do not edit. Labels of six letters and numbers, slice 5.\n")
        # seventeen to a page, so the last starts another: SEASON, for the end screen
        labels = ["CASH", "DEBT", "TAKEN", "LAST", "WORTH", "COST", "WAGONS", "COND", "FIXES",
                  "PAYS", "SELL", "TOWN", "LOADS", "ENGINE"] + [e[0] for e in M.ENGINES] + ["SEASON"]
        assert len(labels) == 18
        f.write("\n        ALIGN 256\n")
        for i, name in enumerate(labels):
            if i == 17:
                f.write("        ALIGN 256\n")
            f.write(f"LAB_{name} = {i}\nSLab{i}    ; \"{name}\"\n")
            for c in range(3):
                f.write("        .byte " + ", ".join(f"${v:02X}" for v in cell(f"{name:6}"[2 * c:2 * c + 2])) + "\n")
        table(f, "SLabLo", [f"<SLab{i}" for i in range(len(labels))])
        table(f, "SLabHi", [f">SLab{i}" for i in range(len(labels))])
        cells = Cells()
        number_cells(cells, "Nm")
        cells.group("YdLab", [f"{g:6}"[2 * c:2 * c + 2] for g in M.GOODS + ["NONE"] for c in range(3)])
        cells.group("YdWord", ["KE", "EP", "SE", "LL", "  ", "  "])
        cells.group("YdCnt", [f"{n} " if n < 10 else str(n) for n in range(M.STOCK_MAX + 1)])
        # the pairs' low bytes go in the page SEASON starts, before the cells
        out5 = io.StringIO()
        cells.emit(out5, "NCell")
        text = out5.getvalue()
        i, j = text.index("NmPairLo\n"), text.index("NmPairHi\n")
        f.write(text[i:j] + text[:i] + text[j:])

    # What each place pays for a wagon of each good in each of the 40 seasons, in tens of
    # dollars, before the glut: a row for each level, place and good.
    seen, names = {}, []
    for level in range(3):
        for place in range(5):
            for good in range(5):
                row = tuple(tens(M.list_price(place, good, s, level)) for s in range(M.SEASONS))
                names.append(seen.setdefault(row, len(seen)))
    top = max(max(row) for row in seen)
    first, six = 7 * 6, 256 // M.SEASONS                 # rows in the first of the two slices; six fit a page
    assert six == 6
    with open(os.path.join(out, "tables7.inc"), "w") as f:
        f.write("; Made by tools/make_tables.py. Do not edit. What each place pays, slice 7: where the\n"
                "; row for a level, place and good is, and most of the rows, 40 seasons each.\n")
        table(f, "RowLo", [f"<Pr{n}" for n in names], "level * 25 + place * 5 + good")
        table(f, "RowHi", [f">Pr{n}" for n in names])
        table(f, "RowSl", ["SL_PRICES" if n < first else "SL_GLUT" for n in names])
        table(f, "LevelBy25", [0, 25, 50])
        for i, row in enumerate(list(seen)[:first]):
            if i % six == 0:
                f.write("        ALIGN 256\n")
            table(f, f"Pr{i}", row)
    with open(os.path.join(out, "tables8.inc"), "w") as f:
        f.write("; Made by tools/make_tables.py. Do not edit. Slice 8: the other rows of prices, and a price\n"
                "; after the glut: a row for each glut, read by the list price.\n")
        for i, row in enumerate(list(seen)[first:]):
            if i % six == 0:
                f.write("        ALIGN 256\n")
            table(f, f"Pr{first + i}", row)
        for glut in range(M.GLUT_MAX + 1):
            f.write("        IF (* & 255) > %d\n        ALIGN 256\n        ENDIF\n" % (255 - top))
            table(f, f"Gl{glut}", [max(1, p * (16 - glut) // 16) if p else 0 for p in range(top + 1)])
        table(f, "GRowLo", [f"<Gl{g}" for g in range(M.GLUT_MAX + 1)])
        table(f, "GRowHi", [f">Gl{g}" for g in range(M.GLUT_MAX + 1)])
    print("tables written.")


if __name__ == "__main__":
    main()
