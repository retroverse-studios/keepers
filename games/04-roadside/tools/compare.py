"""Hold the cartridge to the Python rules, tick by tick.

    python3 tools/compare.py [--ticks N] [--seed S] [--level L] [--idle] [--sellat SEASON]
                             [--plan "a name from sims/plans.py"] [--churn]

A code player walks the Python version's town. The same stick pushes are
fed to the cartridge in an emulator, and after every tick the cartridge's
memory must match the Python version's. Every frame must be 262 lines.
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
from road_model import Town, NONE, UP, DOWN, FAR, TICKS_PER_WEEK, WEEKS, NO_KIND    # noqa: E402
from bots import Pages, Walker                                             # noqa: E402
from plans import PLANS, Plan                                              # noqa: E402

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


class Churner(Plan):
    """A player who hires and lets go on a whim, several times on one page, and now and then sells the place too."""
    whim = random.Random(5)

    def visit(self, g):
        here, whim = g.lot_here(), self.whim
        if g.kind[here] == NO_KIND or whim.random() > .006:
            return super().visit(g)
        p = Pages(g, here)
        for _ in range(whim.randint(1, 3)):
            p.hand()
        if whim.random() < .15 and self.built(g) > 5 and not g.wait[here]:
            p.pull_down()
        p.leave()
        return p.keys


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
    args = ap.parse_args()
    sym = symbols()

    rom = bytearray(open(os.path.join(BUILD, "road.bin"), "rb").read())
    def patch(name, bank, *values):
        at = bank * 0x1000 + (sym[name] & 0xFFF)
        rom[at:at + len(values)] = bytes(values)

    patch("Seed", 1, args.seed & 0xFF, args.seed >> 8)
    patch("TestMode", 1, 1, args.level)         # no title screen, this level
    patch("TestFlag2", 3, 1)                    # the title screen is in bank 3
    rom_path = os.path.join(BUILD, f"compare-{args.seed}.bin")
    open(rom_path, "wb").write(rom)

    g = Town(args.seed, args.level)
    if args.idle:
        bot = Walker(fires=False, expand=False, exit=False, signs=False)
    elif args.churn:
        bot = Churner(seed=args.seed, **PLANS[args.plan or "careful"])
    elif args.plan:
        bot = Plan(seed=args.seed, **PLANS[args.plan])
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
    sched_path = os.path.join(BUILD, f"schedule-{args.seed}.json")
    json.dump(schedule, open(sched_path, "w"))

    out_path = os.path.join(BUILD, f"trace-{args.seed}.bin")
    t0 = time.time()
    res = subprocess.run(["node", os.path.join(HERE, "trace.mjs"), rom_path, sched_path, out_path,
                          f"{sym['TickNo']:x}", str(len(expected) + (1 if g.over else 0)),
                          f"{sym['ShopOpen']:x}"],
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
        if bad:
            print("MISMATCH at the end of the game:", bad)
            sys.exit(1)
        end = f", to the end of the game ({g.over})"
    if info["oddCount"]:
        print(f"TIMING: {info['oddCount']} frames were not 262 lines. First: {info['odd']} (frame, lines, tick)")
        sys.exit(2)
    seasons = len(ticks) / (TICKS_PER_WEEK * WEEKS)
    print(f"seed {args.seed}: {len(ticks)} ticks match ({seasons:.1f} seasons{end}), {pages} visits to a page, "
          f"{sum(k != 6 for k in g.kind)} buildings, {info['frames']} frames all 262 lines, {time.time() - t0:.0f}s")


if __name__ == "__main__":
    main()
