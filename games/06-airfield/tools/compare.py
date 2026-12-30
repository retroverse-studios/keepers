"""Hold the cartridge to the Python rules, tick by tick.

    python3 tools/compare.py [--ticks N] [--seed S] [--level L] [--idle] [--greedy] [--fidget] [--sellat SEASON]

A code player keeps the Python version's field. The same stick pushes are
fed to the cartridge in an emulator, and after every tick the cartridge's
memory must match the Python version's. Every frame must be 262 lines.
"""
import argparse
import json
import os
import subprocess
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "sims"))
from field_model import Field, NONE, TICKS_PER_WEEK, WEEKS  # noqa: E402
from bots import Fidget, Walker                              # noqa: E402

END_SCREEN = 240         # frames from the last tick until the end screen is up and its rank worked out
BUILD = os.path.join(HERE, "..", "build")


def symbols():
    sym = {}
    for line in open(os.path.join(BUILD, "field.sym")):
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


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--ticks", type=int, default=4000)
    ap.add_argument("--seed", type=int, default=1)
    ap.add_argument("--level", type=int, default=1, help="0 easy, 1 normal, 2 hard")
    ap.add_argument("--idle", action="store_true", help="the keeper never moves or builds")
    ap.add_argument("--greedy", action="store_true", help="he builds without stopping, and the bank closes him")
    ap.add_argument("--fidget", action="store_true", help="he hires the hand, gives him notice and asks him back, over and over")
    ap.add_argument("--sellat", type=int, default=None, help="sell the lease in this season or after")
    args = ap.parse_args()
    sym = symbols()

    rom = bytearray(open(os.path.join(BUILD, "field.bin"), "rb").read())
    def patch(name, bank, *values):
        at = bank * 0x1000 + (sym[name] & 0xFFF)
        rom[at:at + len(values)] = bytes(values)

    patch("Seed", 1, args.seed & 0xFF, args.seed >> 8)
    patch("TestMode", 1, 1, args.level)         # no title screen, this level
    patch("TestFlag2", 3, 1)                    # the title screen is in bank 3
    rom_path = os.path.join(BUILD, f"compare-{args.seed}.bin")
    open(rom_path, "wb").write(rom)

    g = Field(args.seed, args.level)
    if args.idle:
        bot = Walker(fires=False, expand=False, orders=False, hand_from=99)
    elif args.greedy:
        bot = Walker(max_debt=11500, reserve=-3000)
    elif args.fidget:
        bot = Fidget(seed=args.seed, pause=(18, 35), sell_at=args.sellat)
    else:
        bot = Walker(pause=(18, 35), sell_at=args.sellat)
    pages = 0
    held = True                                 # the button a tick ago: a page opens on a new press only
    schedule, expected = [], []
    for t in range(args.ticks):
        keys = ""
        if t and not g.busy and not held and g.work_here() is None and not args.idle:
            keys = bot.visit(g)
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
    sched_path = os.path.join(BUILD, f"schedule-{args.seed}.json")
    json.dump(schedule, open(sched_path, "w"))

    out_path = os.path.join(BUILD, f"trace-{args.seed}.bin")
    t0 = time.time()
    res = subprocess.run(["node", os.path.join(HERE, "trace.mjs"), rom_path, sched_path, out_path,
                          f"{sym['TickNo']:x}", str(len(expected) + (1 if g.over else 0)),
                          f"{sym['ShopOpen']:x}", str(END_SCREEN if g.over else 0)],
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
        bad = [(n, want[n], read(final, sym, n)) for n in ("Over", "Season", "Cash", "Cash+1", "Debt", "Debt+1", "Hand")
               if read(final, sym, n) != want[n]]
        if read(final, sym, "ERank") != g.rank():
            bad.append(("ERank", g.rank(), read(final, sym, "ERank")))
        if bad:
            print("MISMATCH at the end of the game:", bad)
            sys.exit(1)
        end = f", to the end of the game ({g.over}, rank {g.rank()})"
    if info["oddCount"]:
        print(f"TIMING: {info['oddCount']} frames were not 262 lines. First: {info['odd']} (frame, lines, tick)")
        sys.exit(2)
    seasons = len(ticks) / (TICKS_PER_WEEK * WEEKS)
    if args.fidget:
        print(f"the hand: hired {bot.hired} times, given notice {bot.notices}, asked back {bot.kept}, refused for an empty till {bot.refused}")
    print(f"seed {args.seed}: {len(ticks)} ticks match ({seasons:.1f} seasons{end}), {pages} visits to a page, "
          f"{g.places} places, {g.hangars} hangars, runway {g.runway}, {info['frames']} frames all 262 lines, {time.time() - t0:.0f}s")


if __name__ == "__main__":
    main()
