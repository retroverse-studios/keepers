"""Run each kind of player over many games and print how they did."""
import sys
from bots import *

BOTS = {
    "does nothing": lambda: Master(fires=False),
    "stays at the first platform": lambda: Master(walks=False, expand=False),
    "one track, walks": lambda: Master(expand=False),
    "careful (buys nothing mid 1892 to 1895)": lambda: Master(pause=(10, 24)),
    "greedy (buys all the time)": lambda: Master(max_debt=10500),
    "timid (borrows nothing more)": lambda: Master(max_debt=0, pause=(10, 24)),
    "never services an engine": lambda: Master(service_at=0, pause=(10, 24)),
    "sells everything in town": lambda: Master(routes=False, pause=(10, 24)),
}

games = int(sys.argv[1]) if len(sys.argv) > 1 and sys.argv[1].isdigit() else 20
level = int(sys.argv[2]) if len(sys.argv) > 2 and sys.argv[2].isdigit() else 1
print(f"{games} games each, level {LEVEL_NAMES[level]}")
for name, make in BOTS.items():
    res = [play(make(), s, level) for s in range(1, games + 1)]
    lived = [g for g in res if g.over == "survived"]
    worth = sorted(g.worth() for g in lived)
    died = sorted(g.season for g in res if g.over == "closed")
    line = f"{name:36} ran {len(lived):3}/{games}"
    if worth:
        line += f"  worth ${worth[0]:>6} to ${worth[-1]:>6}, middle ${worth[len(worth)//2]:>6}"
        line += f"  tracks {sum(sum(g.open) for g in lived) / len(lived):.1f}"
    if died:
        s = died[len(died) // 2]
        line += f"  closed around {SEASON_NAMES[s % 4]} {FIRST_YEAR + s // 4}"
    print(line)

if "-v" in sys.argv:
    g = play(Master(pause=(10, 24)), 1, level)
    print("\nseason    takings  costs   cash   debt engines tracks")
    for s, t, c, cash, debt, n, tracks in g.log:
        print(f"{SEASON_NAMES[s % 4]} {FIRST_YEAR + s // 4}  {t:6}  {c:5}  {cash:6} {debt:6}  {n:3} {tracks:5}")
    print("rank:", RANKS[g.rank()] if g.rank() < 5 else "GONE", " badges:", ", ".join(g.badges()) or "none")
