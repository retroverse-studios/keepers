"""The report's code of games no one would play.

    python3 tools/strange.py [HOW_MANY] [SEED]      (after make)

compare.py checks the report of the games it plays. Here made-up ones, with
far too many escapes and sums off the scale, go straight into the cartridge's
memory on its end screen. Its letters, message and squares must be those that
report.py and shared/qr/send.py make, and every piece of the work must keep to
its time. They reach all the ways a report is cut to fit.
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
P = R.P


def made(rnd, k):
    """The facts of a game, as report.facts gives them, and the memory that says the same."""
    sort = k % 6
    n = rnd.choice((1, 2, 3, 4, 5, 8, 9, 13, 16, 17, 24, 33, 39, 40, 40, 40))
    if sort in (1, 2, 3):
        n = 40
    big = sort == 5
    over = rnd.choice((0, 2, 3)) if n < 40 else rnd.choice((0, 1, 2, 3))
    many = [rnd.randrange(0, 6), rnd.randrange(16, 26), rnd.randrange(24, 40), rnd.randrange(40, 70), R.EVENTS, rnd.randrange(0, R.EVENTS + 1)][sort]
    full = sort == 4 and rnd.random() < .5
    events, built, kinds = [], 1, [P.IGUANODON] + [P.NO_KIND] * (P.PENS - 1)
    for season in sorted(rnd.randrange(n) for _ in range(many)):
        what = rnd.choice((0, 1, 2, 3, 4, 4, 5, 5, 5, 5))
        if what == R.PEN and built == P.PENS:
            what = R.FENCE
        e = dict(season=season, what=what, pen=rnd.randrange(P.PENS))
        if what == R.PEN:
            e["pen"], built = built, built + 1
        if what == R.BUY:
            e["kind"] = kinds[e["pen"]] = rnd.randrange(P.KINDS)
        if what in (R.SELL, R.DIE):
            kinds[e["pen"]] = P.NO_KIND
        if what == R.ESCAPE:
            e.update(answer=rnd.randrange(4), hurt=rnd.randrange(4), out=rnd.randrange(1, 8))
        events.append(e)
    if full:                                    # there was no room for the rest, so the notes do not lead to how it ended
        built, kinds = rnd.randrange(1, P.PENS + 1), [rnd.randrange(P.KINDS + 1) for _ in range(P.PENS)]
    money = lambda: 10 * rnd.choice((0, rnd.randrange(100), rnd.randrange(700), rnd.randrange(630, 660), rnd.randrange(P.MONEY_MAX // 10 + 1)))    # noqa: E731
    debt = lambda: 10 * rnd.choice((0, rnd.randrange(700), rnd.randrange(2040)))        # noqa: E731
    years = []
    for _ in range((n + 3) // 4):
        looked = rnd.choice((0, rnd.randrange(1, 261), rnd.randrange(1, 261)))
        years.append([looked, rnd.randrange(looked // rnd.choice((1, 3, 9)) + 1), rnd.randrange(looked // rnd.choice((1, 3, 9)) + 1), rnd.randrange(53), rnd.randrange(53)])
    ends = [[money(), debt(), rnd.randrange(256)] for _ in range(n)]
    f = dict(level=rnd.randrange(3), over=over, seasons=n, takings=[money() if big else 10 * rnd.randrange(1200) for _ in range(n)], cash=money(),
             debt=10 * rnd.randrange(2300) if big else debt(), name=rnd.randrange(256), hurt=rnd.randrange(5), escapes=rnd.randrange(256 if big else 100),
             shorts=sorted(rnd.sample(range(n), rnd.randrange(n + 1))), ends=ends, years=years, events=events, full_up=full, kinds=kinds, built=built)
    park, book = [0] * 1024, [0] * 1024
    S = SYM
    park[S["V_EVENTS"]], park[S["V_FULL"]], park[S["V_SHORTS"]], park[S["V_FIRST"]] = len(events), int(full), len(f["shorts"]), f["shorts"][0] + 1 if f["shorts"] else 0

    def two(at, apart, value):
        park[at], park[at + apart] = value & 255, value >> 8
    for y, row in enumerate(years):
        for j in range(3):
            two(S["YSUM"] + y + 10 * j, 30, row[j])
        park[S["YSUM"] + 60 + y], park[S["YSUM"] + 70 + y] = row[3:]
    for s, t in enumerate(f["takings"]):
        two(256 + s, 40, t // 10)
    for s in range(3, n, 4):
        two(256 + S["BOOKS"] + s // 4, 10, ends[s][0] // 10)
        two(256 + S["BOOKS"] + 20 + s // 4, 10, ends[s][1] // 10)
        park[256 + S["BOOKS"] + 40 + s // 4] = ends[s][2]
    for i, e in enumerate(events):
        book[i], book[256 + i] = e["what"] * 8 + e["pen"], e["season"]
        book[512 + i] = e["kind"] if e["what"] == R.BUY else e["answer"] * 32 + e["hurt"] * 8 + e["out"] if e["what"] == R.ESCAPE else 0
    zp = [[S["Over"], over + 1], [S["Season"], n - 1], [S["Level"], f["level"]], [S["Name"], f["name"]], [S["Hurt"], f["hurt"]], [S["Escapes"], f["escapes"]], [S["Built"], built],
          [S["Cash"], f["cash"] // 10 & 255], [S["Cash"] + 1, f["cash"] // 10 >> 8], [S["Debt"], f["debt"] // 10 & 255], [S["Debt"] + 1, f["debt"] // 10 >> 8], [S["ESel"], 0]]
    zp += [[S["PKind"] + p, k] for p, k in enumerate(kinds)]
    return f, dict(zp=zp, ram=[[0, 0, park], [1, 0, book]])


def main():
    global SYM
    many, seed = int(sys.argv[1]) if len(sys.argv) > 1 else 24, int(sys.argv[2]) if len(sys.argv) > 2 else 1
    SYM = C.symbols()
    rnd = random.Random(seed)
    games = [made(rnd, k) for k in range(many)]
    rom = bytearray(open(os.path.join(C.BUILD, "park.bin"), "rb").read())
    for name, piece, v in (("TestMode", 1, 1), ("TestFlag3", 3, 1)):
        rom[piece * 0x800 + (SYM[name] & 0x7FF)] = v
    paths = [os.path.join(C.BUILD, f"strange-{seed}.{e}") for e in ("bin", "json", "out")]
    open(paths[0], "wb").write(rom)
    json.dump(dict(addr={n: SYM[n] for n in ("Over", "OverT", "QST", "PI", "curslice")},
                   pieces=[[n, SYM[s], SYM[n]] for n, (s, _, _) in C.PIECES.items()], cases=[c for _, c in games]), open(paths[1], "w"))
    res = subprocess.run(["node", os.path.join(HERE, "strange.mjs"), *paths], capture_output=True, text=True)
    if res.returncode:
        sys.exit("the emulator failed:\n" + res.stderr[-1500:])
    info = json.loads(res.stdout.strip().splitlines()[-1])
    data = open(paths[2], "rb").read()
    ways, bad = {}, []
    for k, (f, _) in enumerate(games):
        link, wrong = C.look(f, bytes(2048) + data[2048 * k:][:2048], info["took"][k])
        r = R.unpack(link)
        ways[r["left"]] = ways.get(r["left"], 0) + 1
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
    print("\n".join(bad[:4]) or f"{many} strange games, their reports right: {ways} by how much was left out; "
          f"the longest took {max(info['took'])} frames; the longest pieces {({n: v[0] for n, v in info['longest'].items()})}")
    sys.exit(bool(bad))


if __name__ == "__main__":
    main()
