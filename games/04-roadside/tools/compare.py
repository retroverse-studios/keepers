"""Hold the cartridge to the Python rules, tick by tick.

    python3 tools/compare.py [--ticks N] [--seed S] [--level L] [--idle] [--sellat SEASON]
                             [--plan "a name from sims/plans.py"] [--churn] [--tear] [--rich] [--verbose]

A code player walks the Python version's town. The same stick pushes are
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
from road_model import NONE, UP, DOWN, FAR, TICKS_PER_WEEK, WEEKS, NO_KIND          # noqa: E402
from bots import Pages, Walker                                             # noqa: E402
from plans import PLANS, Plan                                              # noqa: E402
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(HERE, "..", "..", "..", "shared", "qr"))
import report                                                              # noqa: E402
import send                                                                # noqa: E402
from report import Recorded as Town                                        # noqa: E402  (the rules, taking the report's notes)

BUILD = os.path.join(HERE, "..", "build")


def symbols():
    sym = {}
    for line in open(os.path.join(BUILD, "road.sym")):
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


# the pieces of the work on the report's code: the slice each is in, and where the time it needs is written
PIECES = {"CdCopy": ("SL_CODE", "CdNeed", 0), "CdWalk": ("SL_CODE", "CdNeed", 4), "MsText": ("SL_MESS", "MsNeed", 0),
          "PkFix": ("SL_MESS", "MsNeed", 1), "PkStep": ("SL_PACK", "PK_TICKS", None)}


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


class Churner(Plan):
    """A player who hires and lets go on a whim, several times on one page, and now and then sells the place too."""
    whim, often, sells = random.Random(5), .006, .15

    def visit(self, g):
        here, whim = g.lot_here(), self.whim
        if g.kind[here] == NO_KIND or whim.random() > self.often:
            return super().visit(g)
        p = Pages(g, here)
        for _ in range(whim.randint(1, 3)):
            p.hand()
        if whim.random() < self.sells and self.built(g) > 3 and not g.wait[here]:
            p.pull_down()
        p.leave()
        return p.keys


class Tearer(Churner):
    """One who pulls down as readily as he hires, so that lots are built on over and over."""
    often, sells = .004, .9


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--ticks", type=int, default=4000)
    ap.add_argument("--seed", type=int, default=1)
    ap.add_argument("--level", type=int, default=1, help="0 easy, 1 normal, 2 hard")
    ap.add_argument("--idle", action="store_true", help="the keeper never moves or builds")
    ap.add_argument("--greedy", action="store_true", help="he builds without stopping, and the bank closes him")
    ap.add_argument("--sellat", type=int, default=None, help="sell the town in this season or after")
    ap.add_argument("--plan", choices=list(PLANS), metavar="NAME", help="a plan from sims/plans.py")
    ap.add_argument("--churn", action="store_true", help="he hires and lets go on a whim")
    ap.add_argument("--tear", action="store_true", help="he pulls down on a whim too, and builds again")
    ap.add_argument("--rich", action="store_true", help="the till is all but full from the start")
    ap.add_argument("--verbose", action="store_true", help="and say what the end screens were like, and the report")
    args = ap.parse_args()
    sym = symbols()

    rom = bytearray(open(os.path.join(BUILD, "road.bin"), "rb").read())
    def patch(name, bank, *values):
        at = bank * 0x800 + (sym[name] & 0x7FF)
        rom[at:at + len(values)] = bytes(values)

    patch("Seed", sym["SL_RULES"], args.seed & 0xFF, args.seed >> 8)
    patch("TestMode", sym["SL_RULES"], 1, args.level)         # no title screen, this level
    patch("TestFlag2", sym["SL_TITLE"], 1)      # and none here
    if args.rich:
        patch("StartCashLo", sym["SL_RULES"], *[9900 & 0xFF] * 3)
        patch("StartCashHi", sym["SL_RULES"], *[9900 >> 8] * 3)
    kind = "idle" if args.idle else "greedy" if args.greedy else "tear" if args.tear else "churn" if args.churn else "walker"
    name = f"{args.seed}-{args.level}-{kind}" + (f"-{args.plan}".replace(" ", "_").replace("/", "_") if args.plan else "") + (f"-sell{args.sellat}" if args.sellat is not None else "") + ("-rich" if args.rich else "")
    rom_path = os.path.join(BUILD, f"compare-{name}.bin")
    open(rom_path, "wb").write(rom)

    g = Town(args.seed, args.level)
    if args.rich:
        g.cash = 99000
    if args.idle:
        bot = Walker(fires=False, expand=False, exit=False, signs=False)
    elif args.churn or args.tear:
        bot = (Tearer if args.tear else Churner)(seed=args.seed, **dict(PLANS[args.plan or "careful"], sell_at=args.sellat))
    elif args.plan:
        bot = Plan(seed=args.seed, **dict(PLANS[args.plan], sell_at=args.sellat))
    elif args.greedy:
        bot = Walker(max_debt=10500)
    else:
        bot = Walker(pause=(22, 39), sell_at=args.sellat)
    pages = 0
    prev = NONE                                 # the stick a tick ago
    schedule, expected = [], []
    for t in range(args.ticks):
        toward = UP if g.side == FAR else DOWN  # the push that opens a page
        keys = bot.visit(g) if t and not g.busy and prev != toward and not args.idle else ""
        if keys:
            # a page stops the clock; the tick after it has the stick at rest
            schedule.append([toward, keys])
            pages += 1
            stick, fire, prev = NONE, False, toward
        else:
            stick, fire = bot.act(g) if t else (NONE, False)
            schedule.append(stick + (5 if fire else 0))
            prev = stick
        g.step(stick, fire)
        if g.over:
            break
        expected.append(g.dump())
    sched_path = os.path.join(BUILD, f"schedule-{name}.json")
    json.dump(schedule, open(sched_path, "w"))

    out_path = os.path.join(BUILD, f"trace-{name}.bin")
    pieces = os.path.join(BUILD, f"pieces-{name}.json")
    json.dump([["curslice", 0, sym["curslice"]]] + [[n, sym[s], sym[n]] for n, (s, _, _) in PIECES.items()], open(pieces, "w"))
    t0 = time.time()
    res = subprocess.run(["node", os.path.join(HERE, "trace.mjs"), rom_path, sched_path, out_path,
                          f"{sym['TickNo']:x}", str(len(expected) + (1 if g.over else 0)),
                          f"{sym['ShopOpen']:x}"] + ([f"{sym['QST']:x}", pieces] if g.over else []),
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
        if read(shown, sym, "ERank") != min(5, g.rank()):
            bad.append(("ERank", g.rank(), read(shown, sym, "ERank")))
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
        end += f", its report of {len(link)} letters made in {info['report']['took']} frames"
        for piece, took in sorted(info["report"]["longest"].items()):
            slot, tab, i = PIECES[piece]
            given = sym[tab] if i is None else rom[sym[slot] * 0x800 + (sym[tab] & 0x7FF) + i]
            if took > 64 * given - 60:              # it is begun with so many whole ticks left, and the loop needs some
                sys.exit(f"TIMING: {piece} took {took} cycles of {64 * given}")
        if info["report"]["odd"]:
            print(f"TIMING on the end screens: {info['report']['odd']} frames were not 262 lines")
    if info["low"] + 1 < sym["RamEnd"]:
        sys.exit(f"the stack went down to ${info['low'] + 1:02X}, into the variables")
    if info["oddCount"]:
        print(f"TIMING: {info['oddCount']} frames were not 262 lines. First: {info['odd']} (frame, lines, tick)")
        sys.exit(2)
    seasons = len(ticks) / (TICKS_PER_WEEK * WEEKS)
    print(f"seed {args.seed}: {len(ticks)} ticks match ({seasons:.1f} seasons{end}), {pages} visits to a page, "
          f"{sum(k != 6 for k in g.kind)} buildings, {info['frames']} frames all 262 lines, "
          f"the stack down to ${info['low'] + 1:02X} of ${sym['RamEnd']:02X}, {time.time() - t0:.0f}s")


if __name__ == "__main__":
    main()
