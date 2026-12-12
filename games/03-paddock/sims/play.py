"""Play Paddock in a terminal. Run: python3 play.py [seed] [level: 0 easy, 1 normal, 2 hard]

Arrows walk: left and right along a pen, up and down at either end of one.
Space feeds at a gate (the left end), and mends or darts at the fence (the right end).
O opens the page for the pen you stand at. P pauses. Q quits.
"""
import curses
import sys
import time
from park_model import *

KEYS = {curses.KEY_LEFT: LEFT, curses.KEY_RIGHT: RIGHT, curses.KEY_UP: UP, curses.KEY_DOWN: DOWN}
X0 = 14                      # the column of the gates


def when(g):
    return f"{SEASON_NAMES[g.season % 4]} {FIRST_YEAR + g.season // 4}"


def draw(scr, g, note=""):
    scr.erase()
    scr.addstr(0, 0, f"{when(g)} week {g.week + 1:2}   cash ${g.cash:<6} debt ${g.debt:<6} ticket ${g.price}"
                     f"   name {g.name * 100 // 256}   visitors last week {g.crowd * 10}"
                     + ("   PATH CLEARED" if g.cleared else ""))
    for p in range(PENS):
        y = 2 + p * 3
        if not g.built[p]:
            scr.addstr(y, X0, f"(pen {p + 1}: not built, ${PEN_COST[p]})", curses.A_DIM)
        else:
            scr.addstr(y, X0, "|" + "." * (LENGTH - 1) + "#", curses.A_DIM)
            scr.addstr(y, X0 + LENGTH + 2, f"{FENCES[g.grade[p]][0].lower()} fence {g.fence[p] * 100 // 256}")
            if g.kind[p] != NO_KIND:
                k = ANIMALS[g.kind[p]]
                state = "SICK" if g.sick[p] else "hungry" if g.hunger[p] >= HUNGRY else ""
                scr.addstr(y, 0, f"{k[0][:11]:11}")
                scr.addstr(y + 1, 0, f"hunger {g.hunger[p] * 100 // 256:2} {state}")
                if g.state[p] == IN:
                    scr.addstr(y, X0 + LENGTH // 2, "<%s>" % k[0][0], curses.A_BOLD)
        for q in range(PENS):
            if g.kind[q] != NO_KIND and g.state[q] != IN and g.path_row[q] == p:
                scr.addstr(y, X0 + LENGTH + 22, "LOOSE: " + ANIMALS[g.kind[q]][0], curses.A_BOLD)
        if g.row == p:
            scr.addstr(y + 1, X0 + g.x, "@*" if g.busy and g.job else "@")
    scr.addstr(18, 0, "arrows walk   SPACE feed at the gate, mend or dart at the fence   O the pen's page   P pause   Q quit")
    scr.addstr(19, 0, note)
    scr.refresh()


def alarm_page(scr, g):
    scr.nodelay(False)
    names = ", ".join(ANIMALS[g.kind[p]][0] for p in g.loose())
    while True:
        scr.erase()
        scr.addstr(0, 0, f"ALARM! Loose: {names}")
        scr.addstr(2, 0, "1  STAY OPEN        keep the gate money; visitors may be hurt, and the park's name falls")
        scr.addstr(3, 0, "2  CLEAR THE PATH   visitors go to the shelters; no gate money until it is caught")
        scr.addstr(4, 0, f"3  CALL THE WARDENS ${WARDEN_FEE}; the path is cleared and they catch it in a week and a half")
        c = scr.getkey()
        if c in "123":
            g.alarm(int(c) - 1)
            break
    scr.nodelay(True)


def page(scr, g):
    scr.nodelay(False)
    p = g.row
    show = 0
    while True:
        scr.erase()
        rates, wages, upkeep, interest = g.costs()
        scr.addstr(0, 0, f"PEN {p + 1}, {when(g)}   cash ${g.cash}   debt ${g.debt} of ${g.L['credit']}")
        scr.addstr(1, 0, f"A season costs: rates ${rates}, wages ${wages}, pens ${upkeep}, interest ${interest}."
                         f"  Taken so far ${g.takings}, of it ${g.stalls} at the stalls.")
        scr.addstr(2, 0, f"Ticket ${g.price} (the visitors think ${g.fair_price()} fair).  Worth ${g.worth()}.")
        y = 4
        if not g.built[p]:
            n = g.next_pen()
            scr.addstr(y, 0, f"Not built. B  build pen {n + 1} for ${PEN_COST[n]}" if n is not None else "Not built.")
        elif g.kind[p] == NO_KIND:
            k = ANIMALS[show]
            out = "" if k[1] <= g.season // 4 else f"  (not until {FIRST_YEAR + k[1]})"
            own = "  (you have one)" if g.owned(show) else ""
            scr.addstr(y, 0, f"Empty. For sale: {k[0]}  ${k[2]}  draw {k[3]}  wages ${k[10]} a season{out}{own}")
            scr.addstr(y + 1, 0, "A  buy it     N  next animal")
        else:
            k = ANIMALS[g.kind[p]]
            scr.addstr(y, 0, f"{k[0]}: hunger {g.hunger[p] * 100 // 256}, {'SICK' if g.sick[p] else 'well'},"
                             f" a feed ${k[4]}, wages ${k[10]} a season")
            scr.addstr(y + 1, 0, f"S  sell for ${resale(g.kind[p])}     V  vet ${VET}")
        if g.built[p]:
            f = FENCES[g.grade[p]]
            up = f"F  {FENCES[g.grade[p] + 1][0].lower()} fence ${FENCES[g.grade[p] + 1][2]}" if g.grade[p] < 2 else ""
            scr.addstr(y + 3, 0, f"Fence: {f[0].lower()}, {g.fence[p] * 100 // 256} of {f[1] * 100 // 256}.  {up}")
        scr.addstr(y + 5, 0, "+ -  ticket price     L  borrow $500     R  repay $500     X  sell the park     any other key: back to work")
        c = scr.getkey().lower()
        if c == "b":
            g.build_pen()
        elif c == "a":
            g.buy_animal(p, show)
        elif c == "n":
            show = (show + 1) % KINDS
        elif c == "s":
            g.sell_animal(p)
        elif c == "v":
            g.vet(p)
        elif c == "f":
            g.better_fence(p)
        elif c in "+=":
            g.set_price(g.price + 1)
        elif c == "-":
            g.set_price(g.price - 1)
        elif c == "l":
            g.borrow(500)
        elif c == "r":
            g.repay(500)
        elif c == "x":
            scr.addstr(y + 6, 0, "Sell the park and end the game? X again to sell.")
            if scr.getkey().lower() == "x":
                g.sell_park()
                break
        else:
            break
    scr.nodelay(True)


def main(scr):
    seed = int(sys.argv[1]) if len(sys.argv) > 1 else 1
    level = int(sys.argv[2]) if len(sys.argv) > 2 else 1
    g = Park(seed, level)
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
        if g.pending:
            alarm_page(scr, g)
        g.step(stick if held else NONE, fire)
        held = max(0, held - 1)
        draw(scr, g)
        time.sleep(max(0, 1 / 15 - (time.time() - t0)))
    return g


if __name__ == "__main__":
    g = curses.wrapper(main)
    print({"closed": "The park closed", "shut": "The county shut the park", "survived": "Still open",
           None: "You left"}[g.over], f"in {when(g)}. Worth ${g.worth()}.")
    if g.over:
        print("Rank:", RANKS[g.rank()] if g.rank() < 5 else f"GONE IN {FIRST_YEAR + g.rank() - 5}",
              "  Badges:", ", ".join(g.badges()) or "none")
