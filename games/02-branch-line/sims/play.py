"""Play Branch Line in a terminal. Run: python3 play.py [seed] [level: 0 easy, 1 normal, 2 hard]

Arrows walk: up and down along the platforms, left and right along a track.
Space turns a train round, or mends what you are standing at.
O opens the office for the platform you stand at. P pauses. Q quits.
"""
import curses
import sys
import time
from line_model import *

KEYS = {curses.KEY_LEFT: LEFT, curses.KEY_RIGHT: RIGHT, curses.KEY_UP: UP, curses.KEY_DOWN: DOWN}
X0, SCALE = 10, 2            # the column of the platform, and dots to a column


def when(g):
    return f"{SEASON_NAMES[g.season % 4]} {FIRST_YEAR + g.season // 4}"


def draw(scr, g, note=""):
    scr.erase()
    scr.addstr(0, 0, f"{when(g)} week {g.week + 1:2}   cash ${g.cash:<6} debt ${g.debt:<6} worth ${g.worth()}")
    for t in range(TRACKS):
        y = 2 + t * 3
        if not g.open[t]:
            scr.addstr(y, X0, f"(track {t + 1}, to the {PLACES[t + 1].lower()}: not open, ${OPEN_COST[t]})", curses.A_DIM)
            continue
        end = X0 + LENGTH[t] // SCALE
        scr.addstr(y, X0, "=" * (LENGTH[t] // SCALE + 1), curses.A_DIM)
        scr.addstr(y, end + 2, f"{PLACES[t + 1]} {GOODS[t + 1].lower()} {g.stock[t + 1]}")
        if g.wash[t]:
            scr.addstr(y, X0 + g.wash[t] // SCALE, "~", curses.A_BOLD)
        tr = g.trains[t]
        if tr:
            load = f"{GOODS[tr.good][0]}{tr.n}" if tr.n else "--"
            mark = "XX" if tr.broken else {IN: "[]", OUT: "]>", AT: "[]", BACK: "<["}[tr.state]
            scr.addstr(y, X0 + tr.pos // SCALE, mark, curses.A_BOLD)
            scr.addstr(y, 0, f"{ENGINES[tr.kind][0][:5]:5}{load:>3}")
            scr.addstr(y + 1, 0, f"cond {tr.cond * 100 // 256:2}")
        if g.row == t:
            scr.addstr(y + 1, X0 + g.x // SCALE, "@*" if g.busy and g.job else "@")
    scr.addstr(14, 0, "yard: " + "  ".join(f"{GOODS[i].lower()} {g.yard[i]}{'*' if g.keep[i] else ''}" for i in range(5))
               + "   (* kept to send on)")
    scr.addstr(15, 0, "arrows walk   SPACE turn a train round, mend   O office   P pause   Q quit")
    scr.addstr(16, 0, note)
    scr.refresh()


def office(scr, g):
    scr.nodelay(False)
    t = g.row
    while True:
        scr.erase()
        tr = g.trains[t]
        dues, wages, track, interest = g.costs()
        scr.addstr(0, 0, f"THE OFFICE, platform {t + 1}, {when(g)}   cash ${g.cash}   debt ${g.debt} of ${g.L['credit']}")
        scr.addstr(1, 0, f"A season costs: dues ${dues}, wages ${wages}, track ${track}, interest ${interest}."
                         f"  Taken so far ${g.takings}, last season ${g.last_takings}.")
        scr.addstr(3, 0, "What each place pays for a wagon now:")
        scr.addstr(4, 10, "".join(f"{n:>8}" for n in GOODS))
        for place in range(5):
            if place == 0 or g.open[place - 1]:
                scr.addstr(5 + place, 0, f"{PLACES[place]:10}" + "".join(
                    f"{'-' if not BASE[place][good] else '$' + str(g.price(place, good)):>8}" for good in range(5)))
        scr.addstr(10, 0, f"{'in the yard':10}" + "".join(f"{str(g.yard[i]) + ('*' if g.keep[i] else ''):>8}" for i in range(5)))
        y = 12
        if tr:
            name = ENGINES[tr.kind][0]
            order = "nothing" if g.order[t] == NO_LOAD else GOODS[g.order[t]].lower()
            scr.addstr(y, 0, f"This track: {name} engine, {tr.wagons} wagons, condition {tr.cond * 100 // 256}, "
                             f"repairs {tr.fixes}. It loads {order}.")
            scr.addstr(y + 1, 0, "L change the load   S service the engine, $20"
                       + (f"   X sell the engine for ${engine_resale(tr.kind)}" if g.can_sell_engine(t) else ""))
        elif g.open[t]:
            scr.addstr(y, 0, "No engine on this track. Buy one:  " + "   ".join(
                f"{k + 1} {e[0]} ${e[2]}, {e[3]} wagons" for k, e in enumerate(ENGINES) if e[1] <= g.season // 4))
        nxt = g.next_track()
        scr.addstr(y + 3, 0, "K then a good's first letter: keep it in the yard, or sell it to the town")
        scr.addstr(y + 4, 0, "B borrow $500   R repay $500"
                   + (f"   T open track {nxt + 1}, to the {PLACES[nxt + 1].lower()}, ${OPEN_COST[nxt]}" if nxt else ""))
        scr.addstr(y + 5, 0, "Any other key: back to work")
        ch = chr(scr.getch() & 255).lower()
        if ch == "b":
            g.borrow(500)
        elif ch == "r":
            g.repay(500)
        elif ch == "t":
            g.open_track()
        elif ch == "k":
            first = chr(scr.getch() & 255).upper()
            for good in range(1, 5):
                if GOODS[good][0] == first:
                    g.set_keep(good, not g.keep[good])
        elif tr and ch == "l":
            good = g.order[t]
            while True:
                good = (good + 1) % 6
                if good != t + 1:
                    break
            g.set_order(t, good)
        elif tr and ch == "s":
            g.service(t)
            break
        elif tr and ch == "x":
            g.sell_engine(t)
        elif not tr and ch in "123":
            g.buy_engine(t, int(ch) - 1)
        else:
            break
    scr.nodelay(True)


def main(scr, seed, level):
    curses.curs_set(0)
    scr.nodelay(True)
    g = Line(seed, level=level)
    paused, note = False, "A train is in at platform 1. Press SPACE to load the mail and send it out."
    while not g.over:
        t0 = time.time()
        stick, fire, ch = NONE, False, scr.getch()
        while ch != -1:
            if ch in KEYS:
                stick = KEYS[ch]
            elif ch == ord(" "):
                fire = True
            elif ch in (ord("o"), ord("O")):
                if g.x == 0 and not g.busy:
                    office(scr, g)
                    note = ""
                else:
                    note = "The office is at the platform end of the track."
            elif ch in (ord("p"), ord("P")):
                paused = not paused
            elif ch in (ord("q"), ord("Q")):
                return g
            ch = scr.getch()
        if not paused:
            g.step(stick, fire)
        draw(scr, g, "PAUSED" if paused else note)
        time.sleep(max(0, 1 / 15 - (time.time() - t0)))
    return g


if __name__ == "__main__":
    level = int(sys.argv[2]) if len(sys.argv) > 2 else 1        # 0 easy, 1 normal, 2 hard
    g = curses.wrapper(main, int(sys.argv[1]) if len(sys.argv) > 1 else int(time.time()) & 0xFFFF, level)
    end = {"closed": "The line closed", "survived": "Still running at the end of 1899", None: "Stopped"}[g.over]
    rank = RANKS[g.rank()] if g.rank() < 5 else f"GONE IN {FIRST_YEAR + g.rank() - 5}"
    print(f"{end}, {when(g)}. Worth ${g.worth()}. {rank}. " + ", ".join(g.badges()))
