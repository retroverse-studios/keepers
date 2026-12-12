"""Run each kind of player over many games and print how they did."""
import sys
from bots import *

CAREFUL = dict(pause=(16, 30))           # buys nothing from 1929 to the autumn of 1932
BOTS = {
    "does nothing": lambda: Keeper(fires=False, expand=False, fair=False, vets=False),
    "stays at the first gate": lambda: Keeper(walks=False, expand=False),
    "one pen, walks": lambda: Keeper(expand=False),
    "careful (buys nothing 1929 to 1932)": lambda: Keeper(**CAREFUL),
    "careful, but slow to feed and mend": lambda: Keeper(feed_at=140, mend_at=110, **CAREFUL),
    "careful, but very slow": lambda: Keeper(feed_at=170, mend_at=100, **CAREFUL),
    "greedy (buys all the time)": lambda: Keeper(max_debt=10500),
    "timid (borrows nothing more)": lambda: Keeper(max_debt=0, **CAREFUL),
    "timid, and sells in the slump": lambda: Keeper(max_debt=0, sells=True, **CAREFUL),
    "never mends a fence": lambda: Keeper(mend_at=0, **CAREFUL),
    "mends late, stays open": lambda: Keeper(mend_at=60, alarm=STAY_OPEN, **CAREFUL),
    "always calls the wardens": lambda: Keeper(mend_at=60, alarm=WARDENS, **CAREFUL),
    "feeds late": lambda: Keeper(feed_at=200, **CAREFUL),
    "charges the top price": lambda: Keeper(fair=False, **CAREFUL),
}

games = int(sys.argv[1]) if len(sys.argv) > 1 and sys.argv[1].isdigit() else 20
level = int(sys.argv[2]) if len(sys.argv) > 2 and sys.argv[2].isdigit() else 1
print(f"{games} games each, level {LEVEL_NAMES[level]}")
for name, make in BOTS.items():
    res = []
    for s in range(1, games + 1):
        bot = make()
        g = Park(s, level)
        if name == "charges the top price":
            g.set_price(PRICE_MAX)
        while not g.over:
            if g.pending:
                g.alarm(bot.alarm)
            if not g.busy and g.tick % 16 == 0:
                bot.shop(g)
            g.step(*bot.act(g))
        res.append(g)
    lived = [g for g in res if g.over == "survived"]
    worth = sorted(g.worth() for g in lived)
    died = sorted(g.season for g in res if g.over != "survived")
    shut = sum(g.over == "shut" for g in res)
    line = f"{name:36} open {len(lived):3}/{games}"
    if worth:
        line += f"  worth ${worth[0]:>6} to ${worth[-1]:>6}, middle ${worth[len(worth)//2]:>6}"
        line += f"  animals {sum(sum(k != NO_KIND for k in g.kind) for g in lived) / len(lived):.1f}"
    line += f"  escapes {sum(g.escapes for g in res) / games:.1f}"
    if died:
        s = died[len(died) // 2]
        line += f"  gone around {SEASON_NAMES[s % 4]} {FIRST_YEAR + s // 4}"
    if shut:
        line += f" ({shut} shut down)"
    print(line)

if "-v" in sys.argv:
    g = play(Keeper(**CAREFUL), 1, level)
    print("\nseason    takings  costs   cash   debt animals pens name")
    for s, t, c, cash, debt, n, pens, name in g.log:
        print(f"{SEASON_NAMES[s % 4]} {FIRST_YEAR + s // 4}  {t:6}  {c:5}  {cash:6} {debt:6}  {n:3} {pens:5} {name:4}")
    print("rank:", RANKS[g.rank()] if g.rank() < 5 else "GONE", " badges:", ", ".join(g.badges()) or "none")
