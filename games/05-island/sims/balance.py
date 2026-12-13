"""Run each kind of player over many games and print how they did."""
import sys
from bots import *

CAREFUL = dict(pause=(22, 35))           # builds nothing from the autumn of 1725 to the end of 1728
BOTS = {
    "does nothing": lambda: Governor(fires=False, expand=False, hands=False),
    "stands at the farm": lambda: Governor(walks=False, expand=False, hands=False),
    "builds nothing, hires": lambda: Governor(expand=False),
    "four buildings, no hands": lambda: Governor(most=4, hands=False),
    "eight buildings, no hands": lambda: Governor(most=8, hands=False, **CAREFUL),
    "eight buildings, hands": lambda: Governor(most=8, **CAREFUL),
    "careful (stops building in 1725)": lambda: Governor(**CAREFUL),
    "careful, sixteen buildings": lambda: Governor(most=16, **CAREFUL),
    "careful, never mends": lambda: Governor(mends=False, **CAREFUL),
    "careful, no hands": lambda: Governor(hands=False, **CAREFUL),
    "careful, low tax": lambda: Governor(tax=1, **CAREFUL),
    "careful, high tax": lambda: Governor(tax=3, **CAREFUL),
    "careful, taxes by the mood": lambda: Governor(tax_plan="mood", **CAREFUL),
    "careful, low tax for three years": lambda: Governor(tax_plan="grow", **CAREFUL),
    "careful, no tax": lambda: Governor(tax=0, **CAREFUL),
    "workshops before food": lambda: Governor(food_first=False, plan=[(16, WORKSHOP), (9, WORKSHOP), (21, WORKSHOP)] + PLAN, **CAREFUL),
    "greedy (builds all the time)": lambda: Governor(max_debt=11500),
    "timid (borrows nothing more)": lambda: Governor(max_debt=0, **CAREFUL),
    "careful, resigns in 1725": lambda: Governor(resign_at=23, **CAREFUL),
}

games = int(sys.argv[1]) if len(sys.argv) > 1 and sys.argv[1].isdigit() else 20
level = int(sys.argv[2]) if len(sys.argv) > 2 and sys.argv[2].isdigit() else 1
if __name__ == "__main__":
    print(f"{games} games each, level {LEVEL_NAMES[level]}")
    for name, make in BOTS.items():
        res = [play(make(), s, level) for s in range(1, games + 1)]
        lived = [g for g in res if g.over in ("survived", "resigned")]
        died = sorted(g.season for g in res if g.over not in ("survived", "resigned"))
        line = f"{name:34} in place {len(lived):3}/{games}"
        if lived:
            n = len(lived)
            ppl = sorted(g.people for g in lived)
            line += f"  people {ppl[0]:2} to {ppl[-1]:2}, middle {ppl[n // 2]:2}"
            line += f"  mood {sum(g.mood for g in lived) // n:2}  worth ${sorted(g.worth() for g in lived)[n // 2]:>6}"
            line += f"  built {sum(sum(k != NO_KIND for k in g.kind) for g in lived) / n:4.1f}"
            line += f"  rank {sum(g.rank() for g in lived) / n:.1f}"
        line += f"  wrecks {sum(g.wrecks for g in res) // games:3}"
        line += f" spoiled {sum(g.spoiled for g in res) // games:3}"
        if died:
            s = died[len(died) // 2]
            why = [g.over for g in res if g.over not in ("survived", "resigned")]
            line += f"  gone around {SEASON_NAMES[s % 4]} {FIRST_YEAR + s // 4} ({max(set(why), key=why.count)})"
        print(line)

    if "-v" in sys.argv:
        g = play(Governor(**CAREFUL), 1, level)
        print("\nseason    takings  costs   cash   debt  built people food mood")
        for s, t, c, cash, debt, n, people, food, mood in g.log:
            print(f"{SEASON_NAMES[s % 4]} {FIRST_YEAR + s // 4}  {t:6}  {c:5}  {cash:6} {debt:6}  {n:4} {people:6} {food:4} {mood:4}")
        print("rank:", (RANKS + ["RECALLED", "SENT HOME"])[g.rank()], " badges:", ", ".join(g.badges()) or "none")
