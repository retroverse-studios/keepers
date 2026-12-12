"""Players made of code, to find out whether the numbers make a game."""
from arcade_model import *


def dist(r, c, r2, c2):
    if r == r2:
        return abs(c - c2) * STEP_TICKS
    return min((abs(c - k) + abs(c2 - k)) * STEP_TICKS for k in (-1, COLS)) + AISLE_TICKS * abs(r - r2)


class Keeper:
    """Walks to whatever needs doing. Shops once a day.

    stop_buying: the month after which it buys no more machines.
    walks: False gives an owner who shops but never leaves the door.
    """

    def __init__(self, stop_buying=24, walks=True, box_at=16, max_debt=4500, shops=True):
        self.stop_buying, self.walks, self.box_at, self.max_debt = stop_buying, walks, box_at, max_debt
        self.shops = shops

    def shop(self, g):
        rent = g.rent()
        for i, m in enumerate(g.slots):
            if m:
                p = pull_of(m.kind, g.month)
                g.set_price(i, 2 if p >= 9 else 1)
                if p <= 2 and not m.user:
                    g.sell(i)
        empty = [i for i, m in enumerate(g.slots) if not m]
        if g.month <= self.stop_buying and empty:
            # borrow up to the debt it will carry, and keep a month's rent back
            can = g.cash - rent + max(0, self.max_debt - g.debt)
            out = [k for k in range(len(KINDS)) if KINDS[k][1] <= g.month and KINDS[k][2] <= can]
            if out:
                best = max(out, key=lambda k: pull_of(k, g.month))
                short = KINDS[best][2] + rent - g.cash
                if short > 0:
                    g.borrow(short)
                # nearest the door: bottom row, left
                g.buy(best, max(empty, key=lambda i: (i // COLS, -(i % COLS))))
        if g.month <= self.stop_buying and not empty:
            # a full floor: swap the weakest machine for a much better new one
            worst = min((i for i, m in enumerate(g.slots) if not m.user and not m.broken),
                        key=lambda i: pull_of(g.slots[i].kind, g.month), default=None)
            if worst is not None:
                wp = pull_of(g.slots[worst].kind, g.month)
                can = g.cash - rent + resale(g.slots[worst].kind, g.month)
                out = [k for k in range(len(KINDS)) if KINDS[k][1] <= g.month
                       and KINDS[k][2] <= can and pull_of(k, g.month) >= wp + 4]
                if out:
                    g.sell(worst)
                    g.buy(max(out, key=lambda k: pull_of(k, g.month)), worst)
        if g.cash > 3 * rent and g.debt:
            g.repay(g.cash - 2 * rent)

    def act(self, g):
        if g.tick == 0 and self.shops:
            self.shop(g)
        if not self.walks or g.busy:
            return NONE, False
        jobs = []
        for i, m in enumerate(g.slots):
            if not m:
                continue
            d = dist(g.row, g.col, i // COLS, i % COLS)
            if m.user == "pest":
                jobs.append((0, d, i))
            elif m.broken:
                jobs.append((1, d, i))
            elif m.box >= self.box_at:
                jobs.append((2, d - m.box, i))
        if not jobs:
            return NONE, False
        _, _, i = min(jobs)
        r, c = i // COLS, i % COLS
        if (g.row, g.col) == (r, c):
            return NONE, True
        if g.row == r:
            return (LEFT if c < g.col else RIGHT), False
        if not 0 <= g.col < COLS:
            return (UP if r < g.row else DOWN), False
        k = min((-1, COLS), key=lambda k: abs(g.col - k) + abs(c - k))
        return (LEFT if k < g.col else RIGHT), False


def play(bot, seed, level=1):
    g = Arcade(seed, level=level)
    g.buy(1, 12)
    g.buy(0, 13)
    while not g.over:
        g.step(*bot.act(g))
    return g
