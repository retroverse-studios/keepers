"""The report's code of games no one would play.

    python3 tools/strange.py [HOW_MANY] [SEED]      (after make)

compare.py checks the report of the games it plays. Here made-up ones, with
every lot built on, or built on again and again, and sums off the scale, go
straight into the cartridge's memory on its end screen. Its letters, message and squares must be those that
report.py and shared/qr/send.py make, and every piece of the work must keep to
its time. They reach all four ways a report is written, and the longest there can be.
"""
import json
import os
import random
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import compare as C             # noqa: E402
import report as R              # noqa: E402
F = R.F


def made(rnd, k):
    """The facts of a game, as report.facts gives them, and the memory that says the same."""
    sort = k % 6            # 0, 1 any; 2 every lot built on and forty seasons; 3 a few pulled down, near the points where things go; 4 many pulled down, more than there are lines for; 5 a short one
    n = 40 if sort in (2, 4) else rnd.randrange(30, 41) if sort == 3 else rnd.randrange(1, 5) if sort == 5 else rnd.choice((1, 4, 5, 8, 9, 13, 16, 17, 24, 33, 39, 40))
    over = rnd.choice((0, 2)) if n < 40 else rnd.randrange(3)
    whole = n - (over == 2)
    top = lambda most, low=0: rnd.choice((low, most, rnd.randrange(low, most + 1)))     # noqa: E731
    money = lambda: 10 * rnd.choice((0, rnd.randrange(400), rnd.randrange(310, 325), rnd.randrange(625, 645), rnd.randrange(F.MONEY_MAX // 10 + 1)))    # noqa: E731
    debt = lambda: 10 * rnd.choice((0, rnd.randrange(700), rnd.randrange(2048)))        # noqa: E731
    cars = lambda: rnd.choice((0, rnd.randrange(20), rnd.randrange(240, 275), rnd.randrange(600), rnd.randrange(60000)))        # noqa: E731

    # how many there have been on each lot
    many = [rnd.choice((0, 1, 1, 1)) for _ in range(F.LOTS)] if sort in (0, 1, 5) else [1] * F.LOTS
    more = {0: rnd.randrange(3), 1: 0, 2: 0, 3: rnd.randrange(1, 13), 4: rnd.randrange(12, 70), 5: rnd.randrange(3)}[sort]
    for _ in range(more):
        many[rnd.choice([p for p in range(F.LOTS) if many[p] or sort != 4])] += 1
    lots = []
    for lot, m in enumerate(many):
        at, here = sorted(rnd.choice((rnd.randrange(n), 0)) for _ in range(2 * m)), []
        for i in range(m):
            b = dict(lot=lot, kind=rnd.randrange(F.KINDS), built=at[2 * i], gone=at[2 * i + 1] if i < m - 1 or sort in (0, 3, 4) and not rnd.randrange(5) else None)
            b["served"] = rnd.choice((0, 3, rnd.randrange(300), rnd.randrange(2100), rnd.randrange(20000)))
            b["own"] = rnd.choice((0, b["served"], rnd.randrange(b["served"] + 1), rnd.randrange(b["served"] // 40 + 1)))
            b["second"] = min(b["served"], rnd.choice((0, rnd.randrange(560), rnd.randrange(3000))))
            b["gave_up"] = cars()
            may = range(b["built"], R.last_paid(b, whole))
            b["hands"] = rnd.choice(([], list(may), sorted(rnd.sample(may, rnd.randrange(len(may) + 1))), list(may)[len(may) // 2:]))
            here.append(b)
        lots.append(here)
    olds, left = [], [list(here[:-1]) for here in lots]     # those that others have followed, in the order of it
    while any(left):
        olds.append(rnd.choice([one for one in left if one]).pop(0))
    shorts = sorted(rnd.sample(range(n), rnd.randrange(n + 1)))
    ends = [[money(), debt(), rnd.choice((255, rnd.randrange(256)))] for _ in range(n)]
    name, signs = rnd.choice((255, rnd.randrange(256))), rnd.randrange(4)
    f = dict(level=rnd.randrange(3), over=over, seasons=n, takings=[money() for _ in range(n)], cash=money(), debt=rnd.choice((debt(), 10 * rnd.randrange(4000, 5000))), name=name * 100 >> 8, shorts=shorts,
             ends=[[c, d, v * 100 >> 8] for c, d, v in ends], boards=sorted(rnd.randrange(n) for _ in range(signs)), exit=rnd.randrange(20, n) if n > 20 and rnd.randrange(4) else None,
             total=10 * top(65535), restock=10 * top(65535), rounds=top(3000), full=10 * rnd.choice((0, 1, 65535, rnd.randrange(65536))), soldOut=[cars() for _ in range(F.KINDS)], busy=cars(), noneHere=cars(),
             buildings=[b for here in lots for b in here])
    first, second, S = {}, {}, SYM

    def two(page, at, apart, value):
        page[at], page[at + apart] = value & 255, value >> 8
    for i, v in enumerate(f["soldOut"] + [f["noneHere"], f["busy"]]):
        two(first, S["V_CARS"] + i, 8, v)
    for key, v in (("V_STOCK", f["restock"] // 10), ("V_ROUNDS", f["rounds"]), ("V_FULL", f["full"] // 10), ("V_TOTAL", f["total"] // 10),
                   ("V_COST", min(32767, sum(F.KINDS_TABLE[b["kind"]][2] - F.resale(b["kind"]) for b in olds) // 10)),
                   ("V_RAN", min(16383, sum(R.upkeep(b, whole) + len(b["hands"]) * F.KINDS_TABLE[b["kind"]][6] for b in olds) // 10))):
        two(first, S[key], 1, v)
    for key, v in (("V_SHORTS", len(shorts)), ("V_FIRST", shorts[0] + 1 if shorts else 0), ("V_EXIT", f["exit"] or 0), ("V_PARTED", int(any(b["gone"] is not None for b in f["buildings"]))),
                   ("V_OLDS", min(len(olds), S["OLDS"] + 1)), ("V_UNTOLD", min(63, len(olds)))):
        first[S[key]] = v
    for i in range(3):
        first[S["V_BOARDS"] + i] = f["boards"][i] if i < signs else 0
    for s in range(40):
        two(second, S["TAKES"] + s, 40, f["takings"][s] // 10 if s < n else 0)
    for s in range(3, n, 4):
        two(second, S["BOOKS"] + s // 4, 10, ends[s][0] // 10)
        two(second, S["BOOKS"] + 20 + s // 4, 10, ends[s][1] // 10)
        second[S["BOOKS"] + 40 + s // 4] = ends[s][2]
    lines = []
    for b in [here[-1] if here else None for here in lots] + olds[:S["OLDS"]]:
        lines += [0] * S["ROW"] if b is None else [b["lot"] * 16 + b["kind"] + 1, b["built"], S["NOT_GONE"] if b["gone"] is None else b["gone"], len(b["hands"]), (b["hands"] or [0])[0],
                                                   *[v for key in ("served", "own", "second", "gave_up") for v in (b[key] & 255, b[key] >> 8)]]
    page = S["ROWS1"] * S["ROW"]        # the lines are in two pages
    ram = [[0, at, [v]] for at, v in first.items()] + [[0, 256 + at, [v]] for at, v in second.items()] + [[0, S["ROWS"], lines[:page]], [0, S["ROWS"] + 256, lines[page:]]]
    zp = [[S["Over"], over + 1], [S["Season"], n - 1], [S["Level"], f["level"]], [S["Name"], name], [S["Signs"], signs], [S["Exit"], int(f["exit"] is not None)],
          [S["Cash"], f["cash"] // 10 & 255], [S["Cash"] + 1, f["cash"] // 10 >> 8], [S["Debt"], f["debt"] // 10 & 255], [S["Debt"] + 1, f["debt"] // 10 >> 8], [S["ESel"], 0]]
    return f, dict(zp=zp, ram=ram)


def main():
    global SYM
    many, seed = int(sys.argv[1]) if len(sys.argv) > 1 else 24, int(sys.argv[2]) if len(sys.argv) > 2 else 1
    SYM = C.symbols()
    rnd = random.Random(seed)
    games = [made(rnd, k) if k % 6 != 3 else max((made(rnd, k) for _ in range(60)), key=lambda g: len(R.pack(g[0])) + rnd.random()) for k in range(many)]      # the longest links are of sort 3
    rom = bytearray(open(os.path.join(C.BUILD, "road.bin"), "rb").read())
    for name, slot, v in (("TestMode", SYM["SL_RULES"], 1), ("TestFlag2", SYM["SL_TITLE"], 1)):
        rom[slot * 0x800 + (SYM[name] & 0x7FF)] = v
    paths = [os.path.join(C.BUILD, f"strange-{seed}.{e}") for e in ("bin", "json", "out")]
    open(paths[0], "wb").write(rom)
    json.dump(dict(addr={n: SYM[n] for n in ("Over", "EFrames", "QST", "PI", "curslice")},
                   pieces=[[n, SYM[s], SYM[n]] for n, (s, _, _) in C.PIECES.items()], cases=[c for _, c in games]), open(paths[1], "w"))
    res = subprocess.run(["node", os.path.join(HERE, "strange.mjs"), *paths], capture_output=True, text=True)
    if res.returncode:
        sys.exit("the emulator failed:\n" + res.stderr[-1500:])
    info = json.loads(res.stdout.strip().splitlines()[-1])
    data = open(paths[2], "rb").read()
    ways, longest, bad = {}, 0, []
    for k, (f, _) in enumerate(games):
        link, wrong = C.look(f, bytes(2048) + data[2048 * k:][:2048], info["took"][k])
        r = R.unpack(link)
        ways[r["left"]] = ways.get(r["left"], 0) + 1
        longest = max(longest, len(link))
        if wrong:
            bad.append(f"game {k}: {wrong}"[:900])
    for name, (took, k, pi) in sorted(info["longest"].items()):
        slot, tab, i = C.PIECES[name]
        given = SYM[tab] if i is None else rom[SYM[slot] * 0x800 + (SYM[tab] & 0x7FF) + i]
        if took > 64 * given - 60:
            bad.append(f"{name} took {took} cycles of {64 * given}, in game {k} (piece {pi})")
    if info["oddCount"]:
        bad.append(f"{info['oddCount']} frames not of 262 lines: {info['odd']}")
    if info["low"] + 1 < SYM["RamEnd"]:
        bad.append(f"the stack went down to ${info['low'] + 1:02X}")
    print("\n".join(bad[:4]) or f"{many} strange games, their reports right: {ways} by what was left out, the longest link {longest} letters; "
          f"the longest took {max(info['took'])} frames; the longest pieces {({n: v[0] for n, v in info['longest'].items()})}")
    sys.exit(bool(bad))


if __name__ == "__main__":
    main()
