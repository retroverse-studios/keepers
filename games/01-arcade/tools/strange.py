"""The report's code of games no one would play.

    python3 tools/strange.py [HOW_MANY] [SEED]      (after make)

compare.py checks the report of the games it plays. Here made-up ones, with
far too many machines and sums off the scale, go straight into the
cartridge's memory on its end screen. Its letters, message and squares must be
those that report.py and shared/qr/send.py make, and every piece of the work
must keep to its time. They reach all the ways a report is cut to fit.
(All an arcade's machines take between them has to stay under $655,350: no real one comes near.)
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


def made(rnd, k):
    """The facts of a game, as report.facts gives them, and the memory that says the same."""
    sort = k % 6
    months = rnd.choice((1, 2, 3, 11, 12, 13, 24, 25, 35, 36, 36, 36, 36))
    big = sort == 5
    if sort == 1:
        months = 36                             # with some 20 machines: only the books have to be cut
    over = rnd.choice((1, 3)) if months < 36 else rnd.choice((1, 2, 3))
    lines = [rnd.randrange(0, 6), rnd.randrange(18, 26), rnd.randrange(20, 45), rnd.randrange(40, 70), R.LEDGER, rnd.randrange(0, R.LEDGER + 1)][sort]
    ledger = []
    for month in sorted(rnd.randrange(months) for _ in range(lines)):
        sold = rnd.randrange(month, months) if rnd.random() < (0.9 if sort == 4 else 0.6) else None
        ledger.append(dict(kind=rnd.randrange(8), month=month, sold=sold, took=10 * rnd.randrange(65000 // lines if big else 65000 // max(50, lines)),
                           fixes=rnd.randrange(256 if big else 30), dear=rnd.random() < .5))
    whole = months - (over == 3)
    cash = lambda: 10 * rnd.randrange(3270 if big else 900)     # noqa: E731
    years = []
    for _ in range((months + 11) // 12):
        days = rnd.randrange(0, 4700) if rnd.random() < .9 else 0
        years.append([days, rnd.randrange(days // rnd.choice((1, 4, 9)) + 1), rnd.randrange(days // rnd.choice((1, 4, 9)) + 1), rnd.randrange(256)])
    f = dict(level=rnd.randrange(3), over=over, months=months, takings=[10 * rnd.randrange(3000 if big else 700) for _ in range(months)],
             cash=10 * rnd.randrange(-90 if big else -5, 3000), debt=10 * rnd.randrange(600), worth=10 * rnd.randrange(-1700 if big else -900, 3200), rep=rnd.randrange(256),
             shorts=sorted(rnd.sample(range(months), rnd.randrange(min(4, months) + 1))), books=[[cash(), 10 * rnd.randrange(900)] for _ in range(whole)], years=years, ledger=ledger)
    floor, book = [0] * 1024, [0] * 1024

    def two(at, apart, value):
        floor[at], floor[at + apart] = value // 10 & 255, value // 10 >> 8 & 255
    floor[0:18] = [8] * 18
    floor[SYM["V_LINES"]], floor[SYM["V_SOLD"]] = lines, sum(m["sold"] is not None for m in ledger)
    floor[SYM["V_SHORTS"]], floor[SYM["V_FIRST"]] = len(f["shorts"]), f["shorts"][0] + 1 if f["shorts"] else 0
    two(SYM["V_WORTH"], 1, f["worth"])
    for y, row in enumerate(years):
        for j in range(3):
            two(SYM["YDAYS"] + y + 3 * j, 9, 10 * row[j])
        floor[SYM["YWENT"] + y] = row[3]
    for m, t in enumerate(f["takings"]):
        two(256 + m, 36, t)
    for q in range(whole // 3):
        two(256 + SYM["BCLO"] + q, 12, f["books"][3 * q + 2][0])
        two(256 + SYM["BCLO"] + 24 + q, 12, f["books"][3 * q + 2][1])
    for i, m in enumerate(ledger):
        for name, v in (("LKIND", m["kind"] + 16 * m["dear"]), ("LMON", m["month"]), ("LSOLD", 0 if m["sold"] is None else m["sold"] + 1),
                        ("LTLO", m["took"] // 10 & 255), ("LTHI", m["took"] // 10 >> 8), ("LFIX", m["fixes"])):
            book[(SYM[name] & 0x3FF) + i] = v
    zp = [[SYM["Over"], over], [SYM["Month"], months - 1], [SYM["Level"], f["level"]], [SYM["Rep"], f["rep"]],
          [SYM["Cash"], f["cash"] // 10 & 255], [SYM["Cash"] + 1, f["cash"] // 10 >> 8 & 255], [SYM["Debt"], f["debt"] // 10 & 255], [SYM["Debt"] + 1, f["debt"] // 10 >> 8],
          [SYM["ESel"], 0]]
    return f, dict(zp=zp, ram=[[0, 0, floor], [1, 0, book]])


def main():
    global SYM
    many, seed = int(sys.argv[1]) if len(sys.argv) > 1 else 24, int(sys.argv[2]) if len(sys.argv) > 2 else 1
    SYM = C.symbols()
    rnd = random.Random(seed)
    games = [made(rnd, k) for k in range(many)]
    rom = bytearray(open(os.path.join(C.BUILD, "arcade.bin"), "rb").read())
    for name, piece, v in (("TestMode", 1, 1), ("TestFlag2", 3, 1)):
        rom[piece * 0x800 + (SYM[name] & 0x7FF)] = v
    paths = [os.path.join(C.BUILD, f"strange-{seed}.{e}") for e in ("bin", "json", "out")]
    open(paths[0], "wb").write(rom)
    json.dump(dict(addr={n: SYM[n] for n in ("Over", "EFrames", "QST", "PI", "curslice")},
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
    if info["low"] < SYM["rp"] + 1:
        bad.append(f"the stack went down to ${info['low'] + 1:02X}")
    print("\n".join(bad[:4]) or f"{many} strange games, their reports right: {ways} by how much was left out; "
          f"the longest took {max(info['took'])} frames; the longest pieces {({n: v[0] for n, v in info['longest'].items()})}")
    sys.exit(bool(bad))


if __name__ == "__main__":
    main()
