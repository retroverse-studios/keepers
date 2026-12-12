"""Hold the cartridge to the Python rules, tick by tick.

    python3 tools/compare.py [--ticks N] [--seed S] [--level L] [--idle]

A code player works the Python version's park. The same stick pushes are
fed to the cartridge in an emulator, and after every tick the cartridge's
memory must match the Python version's. Every frame must be 262 lines.
"""
import argparse
import copy
import json
import os
import subprocess
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "sims"))
from park_model import Park, NONE, TICKS_PER_WEEK, WEEKS   # noqa: E402
from bots import Hand, Pages                   # noqa: E402

BUILD = os.path.join(HERE, "..", "build")


def symbols():
    sym = {}
    for line in open(os.path.join(BUILD, "park.sym")):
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
    ap.add_argument("--mend", type=int, default=120, help="how weak a fence before the keeper goes to it")
    ap.add_argument("--alarm", type=int, default=1, help="the answer to the alarm: 0 stay open, 1 clear, 2 wardens")
    ap.add_argument("--idle", action="store_true", help="the keeper never moves")
    ap.add_argument("--sellpark", type=int, default=None, help="sell the park in this season or after")
    args = ap.parse_args()
    sym = symbols()

    rom = bytearray(open(os.path.join(BUILD, "park.bin"), "rb").read())
    def patch(name, bank, *values):
        at = bank * 0x1000 + (sym[name] & 0xFFF)
        rom[at:at + len(values)] = bytes(values)

    patch("Seed", 1, args.seed & 0xFF, args.seed >> 8)
    patch("TestMode", 1, 1, args.level)        # no title screen, this level
    patch("TestFlag3", 3, 1)                    # the title screen is in bank 3
    rom_path = os.path.join(BUILD, f"compare-{args.seed}.bin")
    open(rom_path, "wb").write(rom)

    g = Park(args.seed, level=args.level)
    bot = Hand(walks=not args.idle, fires=not args.idle, mend_at=args.mend, alarm=args.alarm, pause=(16, 30),
               sells=True)
    bot.sell_park_at = args.sellpark
    shopped = 0
    schedule, expected = [], []
    for t in range(args.ticks):
        if g.pending:
            # the alarm page comes up by itself; the stick is read before it
            o = Pages(g, alarm=True)
            o.choose(args.alarm)
            stick, fire = bot.act(g)
            schedule.append([stick + (5 if fire else 0), o.keys])
            shopped += 1
        else:
            keys = None
            if t and not args.idle:
                # a page opens on a new push left, not on a stick held left from the walk to the
                # gate: if the player would open one now, he lets go for a tick first
                last = schedule[-1] if not isinstance(schedule[-1], list) else 1   # a page was opened with a push left
                if last % 5 == 1 and copy.deepcopy(bot).visit(copy.deepcopy(g)):
                    schedule.append(0)
                    g.step(NONE, False)
                    if g.over:
                        break
                    expected.append(g.dump())
                    continue
                keys = bot.visit(g)
            if keys:
                # a page stops the clock; the tick after it has the stick at rest
                schedule.append([1, keys])
                shopped += keys.count("F")
                stick, fire = NONE, False
            else:
                stick, fire = bot.act(g) if t else (NONE, False)
                schedule.append(stick + (5 if fire else 0))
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
                          f"{sym['OfficeOpen']:x}"],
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
    print(f"seed {args.seed}: {len(ticks)} ticks match ({seasons:.1f} seasons{end}), {shopped} things chosen on the pages, "
          f"{info['frames']} frames all 262 lines, {time.time() - t0:.0f}s")


if __name__ == "__main__":
    main()
