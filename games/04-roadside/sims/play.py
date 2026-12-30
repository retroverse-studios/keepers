"""Play Roadside in a terminal. Run: python3 play.py [seed] [level: 0 easy, 1 normal, 2 hard]

Arrows walk: left and right along your side of the road, up and down across it.
Space serves the car waiting at the lot you stand at, or restocks the lot if no car waits.
O opens the page for that lot. P pauses. Q quits.
"""
import curses
import sys
import time
from road_model import *

KEYS = {curses.KEY_LEFT: LEFT, curses.KEY_RIGHT: RIGHT, curses.KEY_UP: UP, curses.KEY_DOWN: DOWN}
X0, W = 4, 11                # the first lot's column, and a lot's width on the screen


def when(g):
    return f"{SEASON_NAMES[g.season % 4]} {FIRST_YEAR + g.season // 4}"


def draw(scr, g):
    scr.erase()
    scr.addstr(0, 0, f"{when(g)} week {g.week + 1:2}   cash ${g.cash:<6} debt ${g.debt:<6} name {g.name * 100 // 256}"
                     f"   road {g.traffic()}   signs {g.signs}{'  EXIT SIGN' if g.exit else ''}"
                     f"{'   HOLIDAY WEEK' if g.holiday else ''}")
    for side in range(SIDES):
        y = 2 if side == FAR else 12
        car = 5 if side == FAR else 10
        for c in range(COLS):
            lot = side * COLS + c
            x = X0 + c * W
            if g.kind[lot] == NO_KIND:
                scr.addstr(y, x, "(empty)", curses.A_DIM)
            else:
                k = KINDS_TABLE[g.kind[lot]]
                scr.addstr(y, x, k[0], curses.A_BOLD)
                scr.addstr(y + 1, x, f"{g.stock[lot]:2}/{k[4]}" + (" hand" if g.hand[lot] else ""),
                           curses.A_NORMAL if g.stock[lot] else curses.A_REVERSE)
            if g.wait[lot]:
                scr.addstr(car, x, f"[car {g.wait[lot]:2}]", curses.A_BOLD)
        if g.side == side:
            scr.addstr(car - 1 if side == FAR else car + 1, X0 + g.x * W // LOT_DOTS, "@*" if g.job else "@")
    scr.addstr(7, 0, "=" * (X0 + COLS * W))
    scr.addstr(8, 0, "=" * (X0 + COLS * W))
    scr.addstr(15, 0, "arrows walk   SPACE serve the car here, or restock   O this lot's page   P pause   Q quit")
    scr.refresh()


def page(scr, g):
    scr.nodelay(False)
    lot = g.lot_here()
    show = 0
    while True:
        scr.erase()
        rates, wages, upkeep, interest = g.costs()
        scr.addstr(0, 0, f"LOT {lot % COLS + 1}, {'far' if lot < COLS else 'near'} side, {when(g)}"
                         f"   cash ${g.cash}   debt ${g.debt} of ${g.L['credit']}")
        scr.addstr(1, 0, f"A season costs: rates ${rates}, wages ${wages}, upkeep ${upkeep}, interest ${interest}."
                         f"  Taken so far ${g.takings}.  Worth ${g.worth()}.")
        y = 3
        if g.kind[lot] == NO_KIND:
            k = KINDS_TABLE[show]
            out = "" if k[1] <= g.season // 4 else f"  (not until {FIRST_YEAR + k[1]})"
            scr.addstr(y, 0, f"Empty. To build: {k[0]}  ${k[2]}  a car pays ${k[3]}, restock ${k[5]} a car,"
                             f" upkeep ${k[7]}, a hand ${k[6]} a season{out}")
            scr.addstr(y + 1, 0, "B  build it     N  next kind")
        else:
            k = KINDS_TABLE[g.kind[lot]]
            scr.addstr(y, 0, f"{k[0]}: stock {g.stock[lot]} of {k[4]}, a car pays ${k[3]}, restock ${k[5]} a car,"
                             f" upkeep ${k[7]} a season")
            scr.addstr(y + 1, 0, (f"H  let the hand go (he is still paid ${k[6]} for this season)" if g.hand[lot] else f"H  hire a hand, ${k[6]} a season"
                                  + (" (this season's is owed already)" if g.let_go[lot] else ""))
                       + f"     D  pull it down for ${resale(g.kind[lot]) - g.wages(lot)}")
        exit_line = ("exit sign bought" if g.exit else f"E  exit sign on the bypass ${EXIT_COST}"
                     if g.season // 4 >= EXIT_YEAR else "(no bypass yet)")
        scr.addstr(y + 3, 0, f"S  billboard ${SIGN_COST}, ${SIGN_UPKEEP} a season ({g.signs} of {SIGNS_MAX})     {exit_line}")
        scr.addstr(y + 4, 0, "L  borrow $500     R  repay $500     X  sell the town     any other key: back to work")
        c = scr.getkey().lower()
        if c == "b":
            g.build(lot, show)
        elif c == "n":
            show = (show + 1) % KINDS
        elif c == "h":
            g.set_hand(lot, not g.hand[lot])
        elif c == "d":
            g.pull_down(lot)
        elif c == "s":
            g.buy_sign()
        elif c == "e":
            g.buy_exit()
        elif c == "l":
            g.borrow(500)
        elif c == "r":
            g.repay(500)
        elif c == "x":
            scr.addstr(y + 6, 0, "Sell the town and end the game? X again to sell.")
            if scr.getkey().lower() == "x":
                g.sell_up()
                break
        else:
            break
    scr.nodelay(True)


def main(scr):
    seed = int(sys.argv[1]) if len(sys.argv) > 1 else 1
    level = int(sys.argv[2]) if len(sys.argv) > 2 else 1
    g = Town(seed, level)
    curses.curs_set(0)
    scr.nodelay(True)
    scr.keypad(True)
    stick, held = NONE, 0
    while not g.over:
        t0 = time.time()
        fire = False
        while True:
            c = scr.getch()
            if c == -1:
                break
            if c in KEYS:
                stick, held = KEYS[c], 6
            elif c == ord(" "):
                fire = True
            elif c in (ord("o"), ord("O")):
                page(scr, g)
            elif c in (ord("p"), ord("P")):
                scr.nodelay(False)
                scr.getch()
                scr.nodelay(True)
            elif c in (ord("q"), ord("Q")):
                return g
        g.step(stick if held else NONE, fire)
        held = max(0, held - 1)
        draw(scr, g)
        time.sleep(max(0, 1 / 15 - (time.time() - t0)))
    return g


if __name__ == "__main__":
    g = curses.wrapper(main)
    print({"closed": "The bank closed the town", "sold": "You sold the town", "survived": "Still open",
           None: "You left"}[g.over], f"in {when(g)}. Worth ${g.worth()}.")
    if g.over:
        print("Rank:", RANKS[g.rank()] if g.rank() < 5 else f"GONE IN {FIRST_YEAR + g.rank() - 5}",
              "  Badges:", ", ".join(g.badges()) or "none")
