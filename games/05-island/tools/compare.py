"""Hold the cartridge to the Python rules, tick by tick.

    python3 tools/compare.py [--ticks N] [--seed S] [--level L] [--idle] [--greedy] [--sellat SEASON] [--hightax]
                             [--moodtax] [--fickle] [--tear] [--rich] [--verbose]

A code player walks the Python version's island. The same stick pushes are
fed to the cartridge in an emulator, and after every tick the cartridge's
memory must match the Python version's. Every frame must be 262 lines, and
the stack must keep out of the variables. If the game ends, the cartridge
goes on to its report's code: the letters, the message and the squares must
be those tools/report.py and shared/qr/send.py make.
"""
import argparse
import json
import os
import random
import subprocess
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "sims"))
from island_model import (NONE, LEFT, RIGHT, UP, DOWN, COLS, SQUARES, FARM, BOAT, NO_KIND, KINDS_TABLE,       # noqa: E402
                          TICKS_PER_WEEK, WEEKS)
from bots import Pages, Walker                                                # noqa: E402
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(HERE, "..", "..", "..", "shared", "qr"))
import report                                                                 # noqa: E402
import send                                                                   # noqa: E402
from report import Recorded as Island                                         # noqa: E402  (the rules, taking the report's notes)


class Fickle(Walker):
    """He asks for another rate of tax every week or two, and lets his hands go
    before pay day to hire them again after it. If the till is low he pays all of
    it to the Company first, so that the hand's wage goes on the debt."""
    asked = let_go = on_debt = 0

    def set_rate(self, g):
        self.tax = (g.week * 3 // 2 + g.season) % 4 if g.week < 12 else (3 if g.mood >= 70 else 2 if g.mood >= 45 else 0)

    def wants_hand(self, g, sq):
        return g.week < 10 and super().wants_hand(g, sq)

    def visit(self, g):
        before = g.next_tax
        if g.week >= 10 and g.hand[g.sq]:
            p = Pages(g, g.sq)
            p.hand()
            self.let_go += 1
            return p.leave()
        if self.wants_hand(g, g.sq) and 0 < g.cash <= 1000 < g.debt:
            p = Pages(g, g.sq)
            while g.cash:
                p.repay()
            p.close_books()
            p.hand()
            self.on_debt += 1
            return p.leave()
        keys = super().visit(g)
        self.asked += g.next_tax != before
        return keys


class Tearer(Walker):
    """One who hires and lets go on a whim, several times on one page, and pulls down as readily, so that
    squares are built on over and over. With nothing to do he wanders."""
    whim, often, to = random.Random(5), .25, 15

    def visit(self, g):
        whim = self.whim
        if whim.random() > self.often:
            return super().visit(g)
        p = Pages(g, g.sq)
        kind = g.kind[g.sq]
        if kind == NO_KIND:
            can = [k for k in range(6) if g.on_sale(k) and g.fits(g.sq, k) and g.cash >= KINDS_TABLE[k][2]]
            if not can:
                return super().visit(g)
            p.build(whim.choice(can))
        else:
            for _ in range(whim.randint(0, 3)):
                p.hand()
            if whim.random() < .7:
                p.pull_down()
        return p.leave()

    def act(self, g):
        stick, fire = super().act(g)
        if stick or fire or g.busy:
            return stick, fire
        if g.sq == self.to:
            self.to = self.whim.randrange(SQUARES)
            return NONE, False
        r, c, tr, tc = g.sq // COLS, g.sq % COLS, self.to // COLS, self.to % COLS
        if c != tc:
            return (RIGHT if tc > c else LEFT), False
        return (DOWN if tr > r else UP), False


BUILD = os.path.join(HERE, "..", "build")


def symbols():
    sym = {}
    for line in open(os.path.join(BUILD, "island.sym")):
        parts = line.split()
        if len(parts) >= 2:
            try:
                sym[parts[0]] = int(parts[1], 16)
            except ValueError:
                pass
    return sym


def read(record, sym, name):
    base, _, plus = name.partition("+")
    addr = sym[base] + int(plus or 0)
    return record[addr - 0x80] if addr >= 0x80 else record[128 + addr]


# the pieces of the work on the report's code: the slices each is in, and where the time it needs is written
PIECES = {"CdCopy": (("SL_CODE",), "CdNeed", 0), "CdWalk": (("SL_CODE",), "CdNeed", 4), "MsText": (("SL_MESS",), "MsNeed", 0),
          "PkFix": (("SL_MESS",), "MsNeed", 1), "PkStep": (("SL_PACK", "SL_PACK2"), "PK_TICKS", None)}


def pieces(sym):
    return [[n, sym[s], sym[n]] for n, (slices, _, _) in PIECES.items() for s in slices]


def too_long(rom, sym, piece, took):
    """Did a piece of the work take longer than it is given? It is begun with so many whole ticks left, and the loop needs some."""
    slices, tab, i = PIECES[piece]
    given = sym[tab] if i is None else rom[sym[slices[0]] * 0x800 + (sym[tab] & 0x7FF) + i]
    return f"{piece} took {took} cycles of {64 * given}" if took > 64 * given - 60 else None


def look(g, ram, took):
    """The report's code of a finished game: is the cartridge's the same as Python's? -> what is wrong."""
    link = report.pack(g if isinstance(g, dict) else report.facts(g))
    want = [report.LETTERS.index(c) for c in link[1:]]
    got = list(ram[2 * 1024 + 0x200:][:len(want)])
    if got != want:
        n = next(i for i, (a, b) in enumerate(zip(got, want)) if a != b)
        show = "".join(report.LETTERS[v] if v < 32 else "?" for v in got)
        return link, f"letter {n + 1} of the report:\n  Python    {link[1:]}\n  cartridge {show}\n  {report.unpack(link)}"
    if list(ram[2 * 1024 + 0x300:][:156]) != send.message(link):
        return link, "the code's message"
    if [list(ram[3 * 1024 + 64 * i:][:45]) for i in range(6)] != send.strips(send.squares(link)):
        return link, "the code's squares"
    return (link, "it took too long") if took >= 900 else (link, None)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--ticks", type=int, default=4000)
    ap.add_argument("--seed", type=int, default=1)
    ap.add_argument("--level", type=int, default=1, help="0 easy, 1 normal, 2 hard")
    ap.add_argument("--idle", action="store_true", help="the keeper never moves or builds")
    ap.add_argument("--greedy", action="store_true", help="he builds without stopping, and the bank closes him")
    ap.add_argument("--sellat", type=int, default=None, help="resign in this season or after")
    ap.add_argument("--hightax", action="store_true", help="a high tax all through: the people send him home")
    ap.add_argument("--moodtax", action="store_true", help="a high tax while the people are content, a low one when they are not")
    ap.add_argument("--fickle", action="store_true", help="another rate of tax every week or two, and hands let go before pay day")
    ap.add_argument("--tear", action="store_true", help="he hires, lets go and pulls down on a whim, and builds again")
    ap.add_argument("--rich", action="store_true", help="the till is all but full from the start")
    ap.add_argument("--verbose", action="store_true", help="and say what the end screens were like, and the report")
    args = ap.parse_args()
    sym = symbols()

    rom = bytearray(open(os.path.join(BUILD, "island.bin"), "rb").read())
    def patch(name, bank, *values):
        at = bank * 0x800 + (sym[name] & 0x7FF)
        rom[at:at + len(values)] = bytes(values)

    patch("Seed", sym["SL_RULES"], args.seed & 0xFF, args.seed >> 8)
    patch("TestMode", sym["SL_RULES"], 1, args.level)         # no title screen, this level
    patch("TestFlag2", sym["SL_TITLE"], 1)      # and none here
    if args.rich:
        patch("StartCashLo", sym["SL_RULES"], *[9900 & 0xFF] * 3)
        patch("StartCashHi", sym["SL_RULES"], *[9900 >> 8] * 3)
    kind = next((k for k in ("idle", "greedy", "hightax", "fickle", "moodtax", "tear") if getattr(args, k)), "walker")
    name = f"{args.seed}-{args.level}-{kind}" + (f"-resign{args.sellat}" if args.sellat is not None else "") + ("-rich" if args.rich else "")
    rom_path = os.path.join(BUILD, f"compare-{name}.bin")
    open(rom_path, "wb").write(rom)

    g = Island(args.seed, args.level)
    if args.rich:
        g.cash = 99000
    if args.idle:
        bot = Walker(fires=False, expand=False, hands=False)
    elif args.greedy:
        bot = Walker(max_debt=11500, reserve=0, food_first=False, pulls=True)
    elif args.hightax:
        bot = Walker(pause=(22, 35), tax=3)
    elif args.fickle:
        bot = Fickle(pause=(22, 35), pulls=True)
    elif args.moodtax:
        bot = Walker(pause=(22, 35), tax_plan="mood", pulls=True, resign_at=args.sellat)
    elif args.tear:
        bot = Tearer(pause=(22, 35), tax_plan="mood", pulls=True, resign_at=args.sellat)
    else:
        bot = Walker(pause=(22, 35), resign_at=args.sellat, pulls=True)
    pages = 0
    held = True                                 # the button a tick ago: a page opens on a new press only
    schedule, expected = [], []
    for t in range(args.ticks):
        keys = ""
        if t and not g.busy and not held and g.work_here() is None and not args.idle:
            before = (list(g.kind), g.cash)
            keys = bot.visit(g)
            if keys and g.kind[g.sq] in (FARM, BOAT) and before[0][g.sq] != g.kind[g.sq]:
                bot.fed_at = bot.now(g)
        if keys:
            # a page stops the clock; the tick after it has the stick at rest
            schedule.append([5, keys])
            pages += 1
            stick, fire, held = NONE, False, True
        else:
            stick, fire = bot.act(g) if t else (NONE, False)
            schedule.append(stick + (5 if fire else 0))
            held = fire if t else True          # the button that started the game counts as held for one tick more
        g.step(stick, fire)
        if g.over:
            break
        expected.append(g.dump())
    sched_path = os.path.join(BUILD, f"schedule-{name}.json")
    json.dump(schedule, open(sched_path, "w"))

    out_path = os.path.join(BUILD, f"trace-{name}.bin")
    pieces_path = os.path.join(BUILD, f"pieces-{name}.json")
    json.dump([["curslice", 0, sym["curslice"]]] + pieces(sym), open(pieces_path, "w"))
    t0 = time.time()
    res = subprocess.run(["node", os.path.join(HERE, "trace.mjs"), rom_path, sched_path, out_path,
                          f"{sym['TickNo']:x}", str(len(expected) + (1 if g.over else 0)),
                          f"{sym['ShopOpen']:x}"] + ([f"{sym['QST']:x}", pieces_path] if g.over else []),
                         capture_output=True, text=True)  # one more tick if the game ends: the last one
    if res.returncode:
        sys.exit("the emulator failed:\n" + res.stdout + res.stderr)
    info = json.loads(res.stdout.strip().splitlines()[-1])
    data = open(out_path, "rb").read()
    records = [data[i:i + 256] for i in range(0, len(data), 256)]
    ticks, final = records[:-1], records[-1]

    for t, (rec, exp) in enumerate(zip(ticks, expected)):
        bad = [(n, v, read(rec, sym, n)) for n, v in exp.items() if read(rec, sym, n) != v]
        if bad:
            print(f"MISMATCH after tick {t + 1} (asked for: {schedule[t]}), seed {args.seed}:")
            for n, want, got in bad[:12]:
                print(f"  {n:10} Python {want:3}   cartridge {got:3}")
            sys.exit(1)
    if len(ticks) < len(expected):
        sys.exit(f"the cartridge stopped after {len(ticks)} ticks; expected {len(expected)}")
    end = ""
    if g.over:
        want = g.dump()
        bad = [(n, want[n], read(final, sym, n)) for n in ("Over", "Season", "Cash", "Cash+1", "Debt", "Debt+1")
               if read(final, sym, n) != want[n]]
        shown = open(out_path + ".zp", "rb").read()
        if read(shown, sym, "ERank") != g.rank():
            bad.append(("ERank", g.rank(), read(shown, sym, "ERank")))
        if read(shown, sym, "EKinds") != sum(1 << k for k in range(6) if g.count(k)):
            bad.append(("EKinds", "", read(shown, sym, "EKinds")))
        if bad:
            print("MISMATCH at the end of the game:", bad)
            sys.exit(1)
        end = f", to the end of the game ({g.over}, rank {g.rank()})"
        link, wrong = look(g, open(out_path + ".ram", "rb").read(), info["report"]["took"])
        if wrong:
            sys.exit(f"MISMATCH in the report, {wrong}")
        if args.verbose:
            print(info)
            print(link)
        end += f", its report of {len(link)} letters, {report.unpack(link)['left']} left out, made in {info['report']['took']} frames"
        for piece, took in sorted(info["report"]["longest"].items()):
            late = too_long(rom, sym, piece, took)
            if late:
                sys.exit("TIMING: " + late)
        if info["report"]["odd"]:
            sys.exit(f"TIMING on the end screens: {info['report']['odd']} frames were not 262 lines: {info['odd']}")
    if info["low"] + 1 < sym["RamEnd"]:
        sys.exit(f"the stack went down to ${info['low'] + 1:02X}, into the variables")
    if info["oddCount"]:
        print(f"TIMING: {info['oddCount']} frames were not 262 lines. First: {info['odd']} (frame, lines, tick)")
        sys.exit(2)
    seasons = len(ticks) / (TICKS_PER_WEEK * WEEKS)
    print(f"seed {args.seed}: {len(ticks)} ticks match ({seasons:.1f} seasons{end}), {pages} visits to a page, "
          f"{sum(k != 6 for k in g.kind)} buildings, {info['frames']} frames all 262 lines, "
          f"the stack down to ${info['low'] + 1:02X} of ${sym['RamEnd']:02X}, {time.time() - t0:.0f}s"
          + (f", {bot.asked} changes of tax, {bot.let_go} hands let go, {bot.on_debt} hired on the debt" if args.fickle else ""))


if __name__ == "__main__":
    main()
