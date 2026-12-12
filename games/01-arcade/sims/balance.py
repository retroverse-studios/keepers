"""Run each kind of player over many games and print how they did."""
import sys
from bots import *

BOTS = {
    "stays at the door": lambda: Keeper(walks=False),
    "careful (stops buying Dec 1982)": lambda: Keeper(stop_buying=23),
    "greedy (never stops buying)": lambda: Keeper(stop_buying=99),
    "timid (borrows nothing more)": lambda: Keeper(stop_buying=23, max_debt=0),
    "lazy (empties only full boxes)": lambda: Keeper(stop_buying=23, box_at=BOX_MAX),
}

games = int(sys.argv[1]) if len(sys.argv) > 1 else 30
for name, make in BOTS.items():
    res = [play(make(), s) for s in range(1, games + 1)]
    lived = [g for g in res if g.over == "survived"]
    worth = sorted(g.worth() for g in lived)
    died = sorted(g.month for g in res if g.over == "closed")
    line = f"{name:34} survived {len(lived):3}/{games}"
    if worth:
        line += f"  worth ${worth[0]:>6} to ${worth[-1]:>6}, middle ${worth[len(worth)//2]:>6}"
    if died:
        m = died[len(died) // 2]
        line += f"  closed around {MONTH_NAMES[m % 12]} {1981 + m // 12}"
    print(line)

if "-v" in sys.argv:
    g = play(Keeper(stop_buying=23), 1)
    print("\nmonth     takings  costs   cash   debt  name machines")
    for m, t, c, cash, debt, rep, n in g.log:
        print(f"{MONTH_NAMES[m % 12]} {1981 + m // 12}  {t:6}  {c:5}  {cash:6} {debt:6}  {rep:4} {n:3}")
