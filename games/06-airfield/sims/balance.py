"""Run each kind of player over many games and print how they did."""
import sys
from bots import *

CAREFUL = dict(pause=(18, 35))           # builds nothing from the autumn of 1950 to the end of 1954
BOTS = {
    "does nothing": lambda: Keeper(fires=False, expand=False, orders=False),
    "fuels, never orders": lambda: Keeper(expand=False, orders=False),
    "builds nothing": lambda: Keeper(expand=False),
    "builds nothing, never mows": lambda: Keeper(expand=False, mows=False),
    "builds nothing, never mends": lambda: Keeper(expand=False, mends=False),
    "four places, no runway": lambda: Keeper(plan=["place", "place", "tank"], **CAREFUL),
    "careful (stops building in 1950)": lambda: Keeper(**CAREFUL),
    "careful, never paves": lambda: Keeper(plan=PLAN[:9] + PLAN[10:], **CAREFUL),
    "careful, never mows": lambda: Keeper(mows=False, **CAREFUL),
    "careful, never mends": lambda: Keeper(mends=False, **CAREFUL),
    "careful, no hand": lambda: Keeper(hand_from=99, **CAREFUL),
    "careful, lets the hand go in 1951": lambda: Keeper(lets_go=True, **CAREFUL),
    "runway first": lambda: Keeper(plan=["runway", "runway"] + PLAN, **CAREFUL),
    "hangars first": lambda: Keeper(plan=["hangar", "hangar"] + PLAN, **CAREFUL),
    "greedy (builds all the time)": lambda: Keeper(max_debt=11000),
    "timid (borrows nothing more)": lambda: Keeper(max_debt=0, **CAREFUL),
    "careful, sells in 1950": lambda: Keeper(sell_at=17, **CAREFUL),
}

games = int(sys.argv[1]) if len(sys.argv) > 1 and sys.argv[1].isdigit() else 20
level = int(sys.argv[2]) if len(sys.argv) > 2 and sys.argv[2].isdigit() else 1
if __name__ == "__main__":
    print(f"{games} games each, level {LEVEL_NAMES[level]}")
    for name, make in BOTS.items():
        res = [play(make(), s, level) for s in range(1, games + 1)]
        lived = [g for g in res if g.over != "closed"]
        died = sorted(g.season for g in res if g.over == "closed")
        line = f"{name:34} open {len(lived):3}/{games}"
        if lived:
            w = sorted(g.worth() for g in lived)
            line += f"  worth ${w[0]:>6} to ${w[-1]:>6}, middle ${w[len(w) // 2]:>6}  rank {sum(g.rank() for g in lived) / len(lived):.1f}"
        line += f"  served {sum(g.served for g in res) // games:4} lost {sum(g.lost for g in res) // games:3} away {sum(g.away for g in res) // games:3}"
        if died:
            s = died[len(died) // 2]
            line += f"  closed around {SEASON_NAMES[s % 4]} {FIRST_YEAR + s // 4}"
        print(line)
    if "-v" in sys.argv:
        g = play(Keeper(**CAREFUL), 1, level)
        print("\nseason    takings  costs   cash   debt  places hangars runway name")
        for s, t, c, cash, debt, p, h, r, name in g.log:
            print(f"{SEASON_NAMES[s % 4]} {FIRST_YEAR + s // 4}  {t:6}  {c:5}  {cash:6} {debt:6}  {p:5} {h:6} {r:6} {name:5}")
        print("rank:", (RANKS + ["BANK TOOK IT"])[g.rank()], " badges:", ", ".join(g.badges()) or "none")
