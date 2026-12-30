"""The report's code of games no one would play.

    python3 tools/strange.py [HOW_MANY] [SEED]      (after make)

compare.py checks the report of the games it plays. Here made-up ones, with
sums off the scale and engines that change every season, go straight into the
cartridge's memory on its end screen. Its letters, message and squares must be
those that report.py and shared/qr/send.py make, and every piece of the work
must keep to its time. They reach every way a report is cut to fit, and the
longest link there can be.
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
    sort = k % 6                # 0 quiet, 1 and 2 busier, 3 as long as can be, 4 any, 5 off the scale
    n = rnd.choice((1, 2, 3, 4, 5, 8, 9, 13, 16, 17, 24, 33, 39, 40, 40, 40)) if sort in (0, 4, 5) else 40
    over = rnd.choice((0, 2)) if n < 40 else rnd.choice((0, 1, 2))
    big, change = sort == 5, (.02, .15, .4, 1, rnd.random(), .5)[sort]

    def upto(usual, most):
        return rnd.randrange(most + 1) if big else rnd.randrange(usual + 1)
    if sort == 3:
        opened = [0, 0, 0, 0]
    else:
        opened, at = [0], 0
        for _ in range(3):
            at = rnd.randrange(at, n + 6)
            opened.append(at if at < n and opened[-1] is not None else None)
    fleet, now = [], [1, 0, 0, 0]
    for s in range(n):
        if rnd.random() < change:
            was = now
            while now == was:
                now = [rnd.randrange(4) if t is not None and t <= s else 0 for t in opened]
        fleet.append(now)
    edges = (0, 1, 4, 5, 313, 314, 315, 316, 319, 320, 332, 333, 1082, 1083)
    takings = [10 * rnd.choice((rnd.choice(edges), rnd.randrange(900), upto(300, 20000))) for _ in range(n)]
    cells = (0, 4, 5, 14, 15, 1274, 1275, 1279, 1280, 1294, 1295, 5074, 5075, 5090)
    sold = [[10 * (rnd.choice((0 if sort < 3 else 5, rnd.choice(cells), rnd.randrange(1500), upto(600, 65535))) if sort != 3 else rnd.randrange(5, 1500)) if F.BASE[p][g] else 0 for g in range(5)] for p in range(5)]
    cash = (0, 9, 10, 628, 629, 630, 631, 639, 640, 729, 730, 16383)
    ends = [[10 * rnd.choice((rnd.choice(cash), rnd.randrange(700), rnd.randrange(6000))), 10 * rnd.choice((0, 19, 20, 1219, 1220, rnd.randrange(1300), rnd.randrange(2048)))] for _ in range(n)]
    years = (n + 3) // 4
    f = dict(level=rnd.randrange(3), over=over, seasons=n, takings=takings, total=sum(takings), cash=10 * rnd.randrange(16384 if big else 6000), debt=10 * rnd.randrange(2048), broke=rnd.randrange(2),
             shorts=sorted(rnd.sample(range(n), rnd.randrange(n + 1))), ends=ends, bills=[0] * (n - (over == 2)), opened=opened, bought=[upto(33, 255) for _ in range(3)], parted=[upto(33, 255) for _ in range(3)],
             wagons=[rnd.choice((0, 1, 2, 5, 6, 1017, 1018, 1021, 1022, upto(1100, 65000))) for _ in range(5)], coal=10 * rnd.choice((2046, 2047, 2048, upto(1500, 60000))), serviced=rnd.choice((0, 255, 256, 511, 512, upto(300, 9000))),
             mended=upto(70, 255), cleared=upto(70, 255), trips=[upto(200, 255) for _ in range(4)], waits=[rnd.choice((0, 3, 4, 255, 256, 507, 508, 520, upto(520, 520))) for _ in range(4)],
             stuck=[rnd.choice((0, 1, 2, 125, 126, 127, upto(130, 255))) for _ in range(4)], dear=[10 * rnd.choice((9, 10, 29, 30, 2529, 2530, 2549, 2550, upto(900, 60000))) for _ in range(5)], sold=sold, fleet=fleet,
             years=[[rnd.choice((0, 1, 2, 3, 4, upto(9, 255))), rnd.choice((0, 1, 2, 3, 4, upto(9, 255))), rnd.randrange(209)] for _ in range(years)])
    S, line = SYM, [0] * 1024

    def two(at, apart, value):
        line[at], line[at + apart] = value & 255, value >> 8
    for p in range(5):
        for g in range(5):
            two(S["N_SOLD"] + p * 5 + g, 25, sold[p][g] // 10)
        two(S["N_DEAR"] + p, 5, f["dear"][p] // 10)
        two(S["N_WAG"] + p, 5, f["wagons"][p])
    two(S["N_COAL"], 1, f["coal"] // 10)
    two(S["N_SERV"], 1, f["serviced"])
    line[S["N_MEND"]], line[S["N_CLEAR"]] = f["mended"], f["cleared"]
    line[S["V_SHORTS"]], line[S["V_FIRST"]] = len(f["shorts"]), f["shorts"][0] + 1 if f["shorts"] else 0
    for i in range(3):
        line[S["N_NEW"] + i], line[S["N_PART"] + i] = f["bought"][i], f["parted"][i]
    for t in range(4):
        line[S["N_OPEN"] + t] = 0 if opened[t] is None else opened[t] + 1
        line[S["N_TRIPS"] + t], line[S["N_STUCK"] + t] = f["trips"][t], f["stuck"][t]
        two(S["N_WAIT"] + t, 4, f["waits"][t])
        line[S["TKIND"] + t] = fleet[-1][t] - 1 & 255       # a sold line's last season is noted from these
    for y, row in enumerate(f["years"]):
        for name, v in zip(("N_YB", "N_YW", "N_YS"), row):
            line[S[name] + y] = v
    for s, t in enumerate(takings):
        two(256 + S["TAKES"] + s, 40, t // 10)
        line[256 + S["FLEET"] + s] = sum(v << 2 * t for t, v in enumerate(fleet[s]))
    for s in range(3, n, 4):
        two(256 + S["BOOKS"] + s // 4, 10, ends[s][0] // 10)
        two(256 + S["BOOKS"] + 20 + s // 4, 10, ends[s][1] // 10)

    def pair(name, v):
        return [[S[name], v & 255], [S[name] + 1, v >> 8]]
    zp = [[S["Over"], over + 1], [S["Season"], n - 1], [S["Level"], f["level"]], [S["Broke"], f["broke"]], [S["Opened"], sum(t is not None for t in opened)], [S["ESel"], 0]]
    zp += pair("Cash", f["cash"] // 10) + pair("Debt", f["debt"] // 10) + pair("Takings", takings[-1] // 10)
    return f, dict(zp=zp, ram=[[0, 0, line]])


def main():
    global SYM
    many, seed = int(sys.argv[1]) if len(sys.argv) > 1 else 24, int(sys.argv[2]) if len(sys.argv) > 2 else 1
    SYM = C.symbols()
    rnd = random.Random(seed)
    games = [made(rnd, k) for k in range(many)]
    rom = bytearray(open(os.path.join(C.BUILD, "line.bin"), "rb").read())
    for name, piece, v in (("TestMode", "SL_SUMS", 1), ("TestFlag3", "SL_TITLE", 1)):
        rom[SYM[piece] * 0x800 + (SYM[name] & 0x7FF)] = v
    paths = [os.path.join(C.BUILD, f"strange-{seed}.{e}") for e in ("bin", "json", "out")]
    open(paths[0], "wb").write(rom)
    json.dump(dict(addr={n: SYM[n] for n in ("Over", "OverT", "QST", "PI", "curslice")},
                   pieces=[[n, SYM[s], SYM[n]] for n, (s, _, _) in C.PIECES.items()], cases=[c for _, c in games]), open(paths[1], "w"))
    res = subprocess.run(["node", os.path.join(HERE, "strange.mjs"), *paths], capture_output=True, text=True)
    if res.returncode:
        sys.exit("the emulator failed:\n" + res.stderr[-1500:])
    info = json.loads(res.stdout.strip().splitlines()[-1])
    data = open(paths[2], "rb").read()
    ways, bad, longest = {}, [], 0
    for k, (f, _) in enumerate(games):
        link, wrong = C.look(f, bytes(1024) + data[2048 * k:][:2048], info["took"][k])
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
    print("\n".join(bad[:4]) or f"{many} strange games, their reports right: {ways} by how much was left out, the longest {longest} letters; "
          f"the longest took {max(info['took'])} frames; the longest pieces {({n: v[0] for n, v in info['longest'].items()})}; stack down to ${info['low'] + 1:02X}")
    sys.exit(bool(bad))


if __name__ == "__main__":
    main()
