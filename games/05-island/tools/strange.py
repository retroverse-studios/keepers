"""The report's code of games no one would play.

    python3 tools/strange.py [HOW_MANY] [SEED]      (after make)

compare.py checks the report of the games it plays. Here made-up ones, with
every square built on, or built on again and again, and sums off the scale, go
straight into the cartridge's memory on its end screen. Its letters, message and squares must be those that
report.py and shared/qr/send.py make, and every piece of the work must keep to
its time. They reach all six ways a report is written, and the longest there can be.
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
    sort = k % 7            # 0, 1 any; 2 every square built on and forty seasons; 3 a few pulled down, near the points where things go; 4 many pulled down, more than there are lines for; 5 a short one; 6 a short one, with as many pulled down as there is room for
    n = 40 if sort in (2, 4) else rnd.randrange(28, 41) if sort == 3 else rnd.randrange(1, 5) if sort in (5, 6) else rnd.choice((1, 4, 5, 8, 9, 13, 16, 17, 24, 33, 39, 40))
    over = rnd.randrange(4) if n == 40 else rnd.choice((0, 2, 3))
    part = over > 1
    whole = n - part
    top = lambda most, low=0: rnd.choice((low, most, rnd.randrange(low, most + 1)))     # noqa: E731
    money = lambda: 10 * rnd.choice((0, rnd.randrange(400), rnd.randrange(620, 640), rnd.randrange(930, 960), rnd.randrange(F.MONEY_MAX // 10 + 1)))    # noqa: E731
    debt = lambda: 10 * rnd.choice((0, rnd.randrange(25), rnd.randrange(700), rnd.randrange(1300)))      # noqa: E731
    calm = rnd.random()                         # how often the mood is what the tax would have made of it

    # how many there have been on each square
    many = [rnd.choice((0, 1, 1, 1)) for _ in range(F.SQUARES)] if sort in (0, 1, 5) else [1] * F.SQUARES
    more = {0: rnd.randrange(3), 1: 0, 2: 0, 3: rnd.randrange(1, 20), 4: rnd.randrange(12, 90), 5: rnd.randrange(3), 6: rnd.randrange(8, 44)}[sort]
    for _ in range(more):
        many[rnd.choice([p for p in range(F.SQUARES) if many[p] or sort != 4])] += 1
    squares = []
    for sq, m in enumerate(many):
        at, here = sorted(rnd.choice((rnd.randrange(n), 0)) for _ in range(2 * m)), []
        for i in range(m):
            gone = at[2 * i + 1] if i < m - 1 or sort in (0, 3, 4, 6) and not rnd.randrange(5) else None
            b = dict(sq=sq, kind=rnd.choice(R.SHORE if F.is_shore(sq) else R.LAND), built=at[2 * i], gone=gone, ruin=gone is not None and not rnd.randrange(3), wreck=gone is None and sort != 2 and not rnd.randrange(6),
                     first=None, hires=0, paid=0, broke=rnd.choice((0, 0, 1, 2, 3, 5, 6, 7, 40)), spoiled=0)
            if sort == 6:
                b.update(kind=rnd.choice(R.SHORE if F.is_shore(sq) else R.LAND[1:2]), broke=0)
            if b["kind"] in R.MAKERS:
                b["spoiled"] = rnd.choice((0, rnd.randrange(10), rnd.randrange(70), 255))
                if rnd.randrange(4):
                    b["first"] = rnd.choice((b["built"], rnd.randrange(b["built"], n if gone is None else max(gone, b["built"]) + 1)))
                    b["paid"] = rnd.choice((R.always(b, whole), 1, rnd.randrange(1, 42), rnd.choice((126, 127, 128, 255))))
            here.append(b)
        squares.append(here)
    olds, left = [], [list(here[:-1]) for here in squares]     # those that others have followed, in the order of it
    while any(left):
        olds.append(rnd.choice([one for one in left if one]).pop(0))
    rates, people, mood, ends = [F.START_TAX], 16, F.START_MOOD, []
    for _ in range(1, n):
        rates.append(rates[-1] if rnd.randrange(3) else rnd.randrange(4))
    for s in range(whole):
        people = max(1, min(99, people + rnd.choice((0, 1, 2, 5, 6, 13, -1, -2, -13))))
        tax = R.expected(mood, rates[s:s + 1])
        mood = max(0, min(99, tax + rnd.randrange(-4, 5))) if rnd.random() < calm else rnd.randrange(100)
        ends.append([people, rnd.choice((0, 400, rnd.randrange(401))), mood, money(), debt()])
    weeks = lambda: rnd.choice((0, 1, 3, 4, rnd.randrange(521), rnd.randrange(500, 521)))       # noqa: E731
    shorts, hungry = sorted(rnd.sample(range(n), rnd.randrange(n + 1))), sorted(rnd.randrange(n) for _ in range(weeks()))
    f = dict(level=rnd.randrange(3), over=over, seasons=n, cash=money(), debt=rnd.choice((debt(), 10 * rnd.randrange(4000, 5000))), people=top(99, 1), food=top(400), mood=top(99), rates=rates, ends=ends, shorts=shorts, hungry=hungry,
             crowded=weeks(), idle=weeks(), lay=top(15000), wasted=rnd.choice((0, 5, 9, 10, rnd.randrange(12000), 50000)), full=10 * rnd.choice((0, 1, 65535, rnd.randrange(65536))), mending=10 * top(9000), storms=top(255), stopped=top(255),
             wrecks=top(255), spoiled=top(3000), byHand=[top(4000) for _ in range(3)], bySelf=[top(4000) for _ in range(3)], buildings=[b for here in squares for b in here])
    first, second, third, more, S = {}, {}, {}, {}, SYM

    def two(page, at, apart, value):
        page[at], page[at + apart] = value & 255, value >> 8

    def sums(at, those):
        first[at] = min(127, len(those))
        two(first, at + 1, 1, min(32767, sum(F.KINDS_TABLE[b["kind"]][2] - (0 if b["ruin"] else F.resale(b["kind"])) for b in those) // 10))
        two(first, at + 3, 1, min(16383, sum(R.upkeep(b, whole) + b["paid"] * F.KINDS_TABLE[b["kind"]][6] for b in those) // 10))
    sums(S["V_UNT"], olds)
    sums(S["V_GONE"], [b for b in f["buildings"] if b["gone"] is not None])
    for i, kind in enumerate(R.MAKERS):
        two(first, S["V_GOT"] + kind, 8, f["byHand"][i])
        two(first, S["V_GOT"] + 4 + kind, 8, f["bySelf"][i])
    for key, v in (("V_FULL", f["full"] // 10), ("V_WASTE", f["wasted"]), ("V_MEND", f["mending"] // 10), ("V_LAY", f["lay"]), ("V_CROWD", f["crowded"]), ("V_IDLE", f["idle"]), ("V_HUNG", len(hungry)),
                   ("V_SPOILT", f["spoiled"]), ("V_TAXES", sum(e[0] * F.TAX[r] for e, r in zip(ends, rates)) // 10)):
        two(first, S[key], 1, v)
    for key, v in (("V_SHORTS", len(shorts)), ("V_SHORT1", shorts[0] + 1 if shorts else 0), ("V_HUNG1", hungry[0] + 1 if hungry else 0), ("V_STORMS", f["storms"]), ("V_STOP", f["stopped"]), ("V_WRECK", f["wrecks"]), ("V_OLDS", min(len(olds), S["OLDS"] + 1))):
        first[S[key]] = v
    for s in range(40):                         # what is written of a season that never ended is not to be read
        e = ends[s] if s < whole else [rnd.randrange(256) for _ in range(3)] + [money(), debt()]
        second[S["S_PEOPLE"] + s], second[S["S_MOOD"] + s], second[S["S_RATE"] + s] = e[0], e[2], rates[s] if s < whole else rnd.randrange(4)
        two(second, S["S_FOOD"] + s, 40, e[1])
        if s % 4 == 3:
            two(second, S["BOOKS"] + s // 4, 10, e[3] // 10)
            two(second, S["BOOKS"] + 20 + s // 4, 10, e[4] // 10)
    notes = lambda b, sq: [sq * 8 + b["kind"] + 1, b["built"], S["NOT_GONE"] if b["gone"] is None else b["gone"] | (0x40 if b["ruin"] else 0), b["first"] or 0, b["paid"], b["broke"], b["spoiled"]]       # noqa: E731
    for sq, here in enumerate(squares):
        for i, v in enumerate(notes(here[-1], 0) if here else [0] * 7):
            third[i * 30 + sq] = v
        stands = bool(here) and here[-1]["gone"] is None
        first[S["SKIND"] + sq], first[S["SGROW"] + sq], first[S["SFLAG"] + sq] = here[-1]["kind"] if stands else F.NO_KIND, 0, 2 if stands and here[-1]["wreck"] else 0
    for i, b in enumerate(olds[:S["OLDS"]]):
        for j, v in enumerate(notes(b, b["sq"])):
            more[8 * i + j] = v
    ram = [[0, at, [v]] for at, v in first.items()] + [[0, 256 + at, [v]] for at, v in second.items()] + [[0, 512 + at, [v]] for at, v in third.items()] + [[1, at, [v]] for at, v in more.items()]
    zp = [[S["Over"], over + 1], [S["Season"], n - 1], [S["Level"], f["level"]], [S["People"], f["people"]], [S["Mood"], f["mood"]], [S["Tax"], rates[-1]], [S["NextTax"], rnd.randrange(4)],
          [S["Food"], f["food"] & 255], [S["Food"] + 1, f["food"] >> 8],
          [S["Cash"], f["cash"] // 10 & 255], [S["Cash"] + 1, f["cash"] // 10 >> 8], [S["Debt"], f["debt"] // 10 & 255], [S["Debt"] + 1, f["debt"] // 10 >> 8], [S["ESel"], 0]]
    return f, dict(zp=zp, ram=ram)


def main():
    global SYM
    many, seed = int(sys.argv[1]) if len(sys.argv) > 1 else 28, int(sys.argv[2]) if len(sys.argv) > 2 else 1
    SYM = C.symbols()
    rnd = random.Random(seed)
    games = [made(rnd, k) if k % 7 != 3 else max((made(rnd, k) for _ in range(40)), key=lambda g: len(R.pack(g[0])) + rnd.random()) for k in range(many)]      # the longest links are of sort 3
    rom = bytearray(open(os.path.join(C.BUILD, "island.bin"), "rb").read())
    for name, slot, v in (("TestMode", SYM["SL_RULES"], 1), ("TestFlag2", SYM["SL_TITLE"], 1)):
        rom[slot * 0x800 + (SYM[name] & 0x7FF)] = v
    paths = [os.path.join(C.BUILD, f"strange-{seed}.{e}") for e in ("bin", "json", "out")]
    open(paths[0], "wb").write(rom)
    json.dump(dict(addr={n: SYM[n] for n in ("Over", "EFrames", "QST", "PI", "curslice")}, pieces=C.pieces(SYM), cases=[c for _, c in games]), open(paths[1], "w"))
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
            bad.append(f"game {k} (sort {k % 7}): {wrong}"[:900])
    for name, (took, k, pi) in sorted(info["longest"].items()):
        late = C.too_long(rom, SYM, name, took)
        if late:
            bad.append(f"{late}, in game {k} (piece {pi})")
    if info["oddCount"]:
        bad.append(f"{info['oddCount']} frames not of 262 lines: {info['odd']}")
    if info["low"] + 1 < SYM["RamEnd"]:
        bad.append(f"the stack went down to ${info['low'] + 1:02X}")
    print("\n".join(bad[:4]) or f"{many} strange games, their reports right: {ways} by what was left out, the longest link {longest} letters; "
          f"the longest took {max(info['took'])} frames; the longest pieces {({n: v[0] for n, v in info['longest'].items()})}")
    sys.exit(bool(bad))


if __name__ == "__main__":
    main()
