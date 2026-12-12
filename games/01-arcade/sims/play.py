"""Play The Arcade in a terminal. Run: python3 play.py [seed] [level: 0 easy, 1 normal, 2 hard]

Arrows walk. Space empties a coin box or fixes a broken machine.
S opens the shop for the place you stand under. P pauses. Q quits.
"""
import curses
import sys
import time
from arcade_model import *

KEYS = {curses.KEY_LEFT: LEFT, curses.KEY_RIGHT: RIGHT, curses.KEY_UP: UP, curses.KEY_DOWN: DOWN}


def draw(scr, g, note=""):
    scr.erase()
    scr.addstr(0, 0, f"{MONTH_NAMES[g.month % 12]} {1981 + g.month // 12}  day {g.day + 1:2}"
                     f"   cash ${g.cash:<6} debt ${g.debt:<6} name {g.rep:3}   worth ${g.worth()}")
    for r in range(ROWS):
        y = 2 + r * 4
        for c in range(COLS):
            x = 6 + c * 11
            m = g.slots[r * COLS + c]
            if not m:
                scr.addstr(y, x, "  .....  ")
                continue
            scr.addstr(y, x, KINDS[m.kind][0][:9].ljust(9), curses.A_DIM if m.broken else curses.A_BOLD)
            state = "BROKEN" if m.broken else f"{'#' * (m.box * 6 // BOX_MAX):6}"
            scr.addstr(y + 1, x, f"{state}{m.price * 25:2}c")
            who = "!!" if m.user == "pest" else "o" if isinstance(m.user, Kid) and m.user.state == "play" else ""
            scr.addstr(y + 2, x + 6, who)
        if g.row == r:
            scr.addstr(y + 2, 6 + g.col * 11 + 3 if 0 <= g.col < COLS else (1 if g.col < 0 else 73),
                       "@*" if g.busy and g.job else "@")
    waiting = sum(1 for k in g.kids if k.state == "wait")
    scr.addstr(14, 0, f"children in: {len(g.kids)}   waiting: {waiting}")
    scr.addstr(15, 0, "arrows walk (change aisle at either end)  SPACE empty/fix  S shop  P pause  Q quit")
    scr.addstr(16, 0, note)
    scr.refresh()


def shop(scr, g):
    scr.nodelay(False)
    slot = g.row * COLS + g.col if 0 <= g.col < COLS else None
    while True:
        scr.erase()
        scr.addstr(0, 0, f"THE SHOP   cash ${g.cash}   debt ${g.debt} of ${g.L['credit']}")
        m = g.slots[slot] if slot is not None else None
        if slot is None:
            scr.addstr(2, 0, "Stand under a place on the floor to buy or sell.")
        elif m:
            scr.addstr(2, 0, f"Here: {KINDS[m.kind][0]}, pull {pull_of(m.kind, g.month)}, "
                             f"{m.price * 25}c a play.  X sell for ${resale(m.kind, g.month)}   C change price")
        else:
            scr.addstr(2, 0, "This place is empty. Press a number to buy:")
            for k, (name, out, price, *_r) in enumerate(KINDS):
                if out <= g.month:
                    scr.addstr(4 + k, 2, f"{k + 1}  {name:12} ${price:5}   pull {pull_of(k, g.month)}")
        scr.addstr(13, 0, "B borrow $500   R repay $500   any other key: back to the floor")
        ch = scr.getch()
        if ch in (ord("b"), ord("B")):
            g.borrow(500)
        elif ch in (ord("r"), ord("R")):
            g.repay(500)
        elif m and ch in (ord("x"), ord("X")):
            g.sell(slot)
        elif m and ch in (ord("c"), ord("C")):
            g.set_price(slot, 3 - m.price)
        elif slot is not None and not m and ord("1") <= ch <= ord("8"):
            g.buy(ch - ord("1"), slot)
        else:
            break
    scr.nodelay(True)


def main(scr, seed, level):
    curses.curs_set(0)
    scr.nodelay(True)
    g = Arcade(seed, level=level)
    paused, note = False, "Walk under an empty place and press S to buy your first machine."
    while not g.over:
        t0 = time.time()
        stick, fire, ch = NONE, False, scr.getch()
        while ch != -1:
            if ch in KEYS:
                stick = KEYS[ch]
            elif ch == ord(" "):
                fire = True
            elif ch in (ord("s"), ord("S")):
                shop(scr, g)
                note = ""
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
    end = {"closed": "The arcade closed", "survived": "Still open at the end of 1983", None: "Stopped"}[g.over]
    print(f"{end}, {MONTH_NAMES[g.month % 12]} {1981 + g.month // 12}. Worth ${g.worth()}.")
