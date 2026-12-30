"""The report's code of games no one would play.

    python3 tools/strange.py [HOW_MANY] [SEED]      (after make)

compare.py checks the report of the games it plays. Here made-up ones, with
everything built and sums off the scale, go straight into the cartridge's
memory on its end screen. Its letters, message and squares must be those that
report.py and shared/qr/send.py make, and every piece of the work must keep to
its time. They reach both ways a report is written, and the longest there can be.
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
    sort = k % 6                                # 0, 1 any; 2 all built and forty seasons, the longest; 3 near the point where books go; 4 sums off the scale; 5 a short one
    n = 40 if sort in (2, 4) else rnd.randrange(34, 41) if sort == 3 else rnd.randrange(1, 5) if sort == 5 else rnd.choice((1, 4, 5, 8, 9, 13, 16, 17, 24, 33, 39, 40))
    over = rnd.choice((0, 2)) if n < 40 else rnd.randrange(3)
    top = lambda most, low=0: rnd.choice((low, most, rnd.randrange(low, most + 1)))     # noqa: E731
    big = sort == 4
    places, tank, runway = (4, 2, 2) if sort in (2, 4) else (rnd.randrange(3 if sort == 3 else 0, 5), rnd.randrange(3), rnd.randrange(3))
    hangars = places + 2 if sort in (2, 4) else rnd.randrange(places + 3)
    todo = [R.PLACE] * places + [R.HANGAR] * hangars + [R.TANK] * tank + [R.RUNWAY] * runway
    rnd.shuffle(todo)
    built = list(zip(sorted(rnd.choice((rnd.randrange(n), 0 if big else rnd.randrange(n))) for _ in todo), todo))
    money = lambda: 10 * rnd.choice((0, rnd.randrange(400), rnd.randrange(310, 325), rnd.randrange(625, 645), rnd.randrange(F.MONEY_MAX // 10 + 1)))    # noqa: E731
    debt = lambda: 10 * rnd.choice((0, rnd.randrange(700), rnd.randrange(2048)))        # noqa: E731
    years = [[top(255), top(255) if big else rnd.randrange(60), top(255) if big else rnd.randrange(12), top(255) if big else rnd.randrange(40)] for _ in range((n + 3) // 4)]
    shorts = sorted(rnd.sample(range(n), rnd.randrange(n + 1)))
    ends = [[money(), debt(), 0] for _ in range(n)]
    sheds = [(10 * rnd.choice((0, rnd.randrange(800), rnd.randrange(6000 if big else 900))) if p < hangars else 0) for p in range(F.PLACES)]
    f = dict(level=rnd.randrange(3), over=over, seasons=n, takings=[money() for _ in range(n)], cash=money(), debt=debt(), name=rnd.randrange(256), shorts=shorts, ends=ends,
             kinds=[top(1023) for _ in range(3)], sold=4 * top(2047), hand=4 * top(2047), bought=4 * top(2047), repairs=50 * top(1023), lots=top(63), sheds=sheds[:hangars], hangars=sum(sheds),
             why=[top(63) for _ in range(3)], full=top(2047), grass=sum(y[R.GRASS] for y in years), spots=[10 * rnd.choice((0, rnd.randrange(700), rnd.randrange(6000))) for _ in range(F.PLACES)],
             helped=[rnd.randrange(2) for _ in range(n)], built=built, years=years)
    if f["hangars"] > 40950:
        f["sheds"], f["hangars"], sheds = [6000] * hangars, 6000 * hangars, [6000] * hangars + [0] * (F.PLACES - hangars)
    ram = [0] * 1024
    S = SYM

    def two(at, apart, value):
        ram[at], ram[at + apart] = value & 255, value >> 8
    for i, v in enumerate(f["kinds"]):
        two(S["V_KINDS"] + i, 3, v)
    for name, v in (("V_SOLD", f["sold"]), ("V_HAND", f["hand"]), ("V_BOUGHT", f["bought"]), ("V_REP", f["repairs"] // 50), ("V_FULLS", f["full"])):
        two(S[name], 1, v)
    ram[S["V_LOTS"]], ram[S["V_SHORTS"]], ram[S["V_FIRST"]], ram[S["V_BUILT"]] = f["lots"], len(shorts), shorts[0] + 1 if shorts else 0, len(built)
    for i, v in enumerate(f["why"]):
        ram[S["V_WHY"] + i] = v
    for i, (season, what) in enumerate(built):
        ram[S["BUILT"] + i] = season * 4 + what
    for p in range(F.PLACES):
        two(S["V_SHEDS"] + p, 6, sheds[p] // 10)
        two(S["V_SPOTS"] + p, 6, f["spots"][p] // 10)
    for y, row in enumerate(years):
        for j, v in enumerate(row):
            ram[S["V_YEARS"] + 10 * j + y] = v
    for s in range(n):
        two(256 + s, 40, f["takings"][s] // 10)
        ram[256 + S["HELPED"] + s] = f["helped"][s]
    for s in range(3, n, 4):
        two(256 + S["BOOKS"] + s // 4, 10, ends[s][0] // 10)
        two(256 + S["BOOKS"] + 20 + s // 4, 10, ends[s][1] // 10)
    zp = [[S["Over"], over + 1], [S["Season"], n - 1], [S["Level"], f["level"]], [S["Name"], f["name"]], [S["Hangars"], hangars], [S["Places"], places + 2], [S["Tank"], tank], [S["Runway"], runway],
          [S["Cash"], f["cash"] // 10 & 255], [S["Cash"] + 1, f["cash"] // 10 >> 8], [S["Debt"], f["debt"] // 10 & 255], [S["Debt"] + 1, f["debt"] // 10 >> 8], [S["ESel"], 0]]
    return f, dict(zp=zp, ram=[[0, 0, ram]])


def main():
    global SYM
    many, seed = int(sys.argv[1]) if len(sys.argv) > 1 else 24, int(sys.argv[2]) if len(sys.argv) > 2 else 1
    SYM = C.symbols()
    rnd = random.Random(seed)
    games = [made(rnd, k) for k in range(many)]
    rom = bytearray(open(os.path.join(C.BUILD, "field.bin"), "rb").read())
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
    print("\n".join(bad[:4]) or f"{many} strange games, their reports right: {ways} by whether books were left out, the longest link {longest} letters; "
          f"the longest took {max(info['took'])} frames; the longest pieces {({n: v[0] for n, v in info['longest'].items()})}")
    sys.exit(bool(bad))


if __name__ == "__main__":
    main()
