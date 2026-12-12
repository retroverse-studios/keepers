"""Run each kind of player over many games and print how they did."""
import sys
from bots import *

CAREFUL = dict(pause=(22, 39))           # builds nothing once the bypass is announced: from the autumn of 1955
BOTS = {
    "does nothing": lambda: Owner(fires=False, expand=False),
    "stays at the gas station": lambda: Owner(walks=False, expand=False),
    "one gas station, walks": lambda: Owner(expand=False),
    "three buildings, no hands": lambda: Owner(most=3, hands_from=99, **CAREFUL),
    "six buildings, no hands": lambda: Owner(most=6, hands_from=99, **CAREFUL),
    "six buildings, hands": lambda: Owner(most=6, **CAREFUL),
    "careful (stops building in 1955)": lambda: Owner(**CAREFUL),
    "careful, lets the hands go in 1957": lambda: Owner(lets_go=True, **CAREFUL),
    "careful, no exit sign": lambda: Owner(exit=False, **CAREFUL),
    "careful, no signs at all": lambda: Owner(exit=False, signs=False, **CAREFUL),
    "careful, restocks late": lambda: Owner(restock_at=0, **CAREFUL),
    "nine buildings, hands": lambda: Owner(most=9, **CAREFUL),
    "hires a hand for everything at once": lambda: Owner(hands_from=1, **CAREFUL),
    "greedy (builds all the time)": lambda: Owner(max_debt=10500),
    "timid (borrows nothing more)": lambda: Owner(max_debt=0, **CAREFUL),
    "all gas stations": lambda: Owner(plan=[GAS] * LOTS, **CAREFUL),
}

games = int(sys.argv[1]) if len(sys.argv) > 1 and sys.argv[1].isdigit() else 20
level = int(sys.argv[2]) if len(sys.argv) > 2 and sys.argv[2].isdigit() else 1
if __name__ == "__main__":
    print(f"{games} games each, level {LEVEL_NAMES[level]}")
    for name, make in BOTS.items():
        res = [play(make(), s, level) for s in range(1, games + 1)]
        lived = [g for g in res if g.over == "survived"]
        worth = sorted(g.worth() for g in lived)
        died = sorted(g.season for g in res if g.over != "survived")
        line = f"{name:36} open {len(lived):3}/{games}"
        if worth:
            line += f"  worth ${worth[0]:>6} to ${worth[-1]:>6}, middle ${worth[len(worth)//2]:>6}"
            line += f"  buildings {sum(sum(k != NO_KIND for k in g.kind) for g in lived) / len(lived):.1f}"
        line += f"  served {sum(g.served for g in res) // games:5} lost {sum(g.lost for g in res) // games:4}"
        if died:
            s = died[len(died) // 2]
            line += f"  gone around {SEASON_NAMES[s % 4]} {FIRST_YEAR + s // 4}"
        print(line)

    if "-v" in sys.argv:
        g = play(Owner(**CAREFUL), 1, level)
        print("\nseason    takings  costs   cash   debt  lots hands name")
        for s, t, c, cash, debt, n, hands, name in g.log:
            print(f"{SEASON_NAMES[s % 4]} {FIRST_YEAR + s // 4}  {t:6}  {c:5}  {cash:6} {debt:6}  {n:3} {hands:5} {name:4}")
        print("rank:", RANKS[g.rank()] if g.rank() < 5 else "GONE", " badges:", ", ".join(g.badges()) or "none")
