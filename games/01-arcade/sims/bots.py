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
            out = [k for k in range(len(KINDS)) if KINDS[k][1] <= g.month and cost(k, g.month) <= can]
            if out:
                best = max(out, key=lambda k: pull_of(k, g.month))
                short = cost(best, g.month) + rent - g.cash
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
                       and cost(k, g.month) <= can and pull_of(k, g.month) >= wp + 4]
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


class Shopper(Keeper):
    """A keeper who shops the way the cartridge lets a player shop: only for
    the place stood under, and loans $500 at a time.

    ops(g) gives what to do in the shop before this tick, or nothing. The
    caller does it with do(), which also gives the buttons a player would
    press on the cartridge's shop screen: U D L R and F for fire.
    """

    def __init__(self, **kw):
        Keeper.__init__(self, **kw)
        self.shops = False              # none of Keeper's shopping from anywhere on the floor
        self.sell_at = None             # the month to sell the arcade in, for tools/compare.py

    def wants(self, g):
        """The kind to buy now, or None."""
        if g.month > self.stop_buying or all(g.slots):
            return None
        room = max(0, self.max_debt - g.debt) // 500 * 500
        can = g.cash + room - g.rent()
        out = [k for k in range(len(KINDS)) if KINDS[k][1] <= g.month and cost(k, g.month) <= can]
        return max(out, key=lambda k: pull_of(k, g.month)) if out else None

    def act(self, g):
        if not self.walks or g.busy:
            return NONE, False
        stick, fire = Keeper.act(self, g) if any(g.slots) else (NONE, False)
        if (stick, fire) != (NONE, False):
            return stick, fire
        if self.wants(g) is None:
            return NONE, False
        # nothing else to do: walk to the empty place nearest the door
        i = max((i for i, m in enumerate(g.slots) if not m), key=lambda i: (i // COLS, -(i % COLS)))
        r, c = i // COLS, i % COLS
        if (g.row, g.col) == (r, c):
            return NONE, False
        if g.row == r:
            return (LEFT if c < g.col else RIGHT), False
        if not 0 <= g.col < COLS:
            return (UP if r < g.row else DOWN), False
        k = min((-1, COLS), key=lambda k: abs(g.col - k) + abs(c - k))
        return (LEFT if k < g.col else RIGHT), False

    def ops(self, g):
        if g.busy or not 0 <= g.col < COLS:
            return []
        slot = g.row * COLS + g.col
        m, out = g.slots[slot], []
        if self.sell_at is not None and g.month >= self.sell_at:
            return [("sellup",)]
        if m is None:
            kind = self.wants(g)
            if kind is not None:
                short = cost(kind, g.month) + g.rent() // 2 - g.cash
                out += [("borrow",)] * max(0, -(-short // 500))
                out.append(("buy", kind))
        elif g.tick == 0 and not m.user:
            p = pull_of(m.kind, g.month)
            if m.price != (2 if p >= 9 else 1):
                out.append(("price",))
            if p <= 2:
                out.append(("sell",))
            if g.cash > 3 * g.rent() + 500 and g.debt >= 500:
                out.append(("repay",))
        if m and not out and (m.broken or m.box >= 8) and g.tick_no % 3 == 0:
            out.append(("work",))           # empty or fix it from the maintenance screen
        return out

    @staticmethod
    def do(g, ops):
        """Do the ops in the Python version; return the buttons for the cartridge.

        The cartridge has three menus. The shop, under an empty place: buy,
        next machine, borrow, see the books, back to work. Maintenance, under a
        machine: sell, price, empty or fix, see the books, back to work. The
        books: borrow, repay, go back, sell the arcade.
        """
        slot = g.row * COLS + g.col
        newest = max(k for k in range(len(KINDS)) if KINDS[k][1] <= g.month)
        keys, row, page, books = [], 0, newest, False

        def to(n):
            nonlocal row
            keys.append(("D" if n > row else "U") * abs(n - row))
            row = n

        def fire(n):
            to(n)
            keys.append("F")

        def turn(to_books):
            nonlocal books, row
            if books != to_books:
                fire(2 if books else 3)
                books, row = to_books, 0

        for op in ops:
            if op[0] == "sellup":           # the books' last line, chosen twice
                turn(True)
                fire(3)
                keys.append("F")
                g.sell_up()
                return "".join(keys)
            if op[0] == "borrow" and not books and not g.slots[slot] and g.tick_no % 2:
                fire(2)                     # the shop's own borrow line, some of the time
                g.borrow(500)
                continue
            if op[0] in ("borrow", "repay"):
                turn(True)
                fire(0 if op[0] == "borrow" else 1)
                (g.borrow if op[0] == "borrow" else g.repay)(500)
                continue
            turn(False)
            if op[0] == "buy":
                keys.append(("R" if op[1] > page else "L") * abs(op[1] - page))
                page = op[1]
                fire(0)
                g.buy(op[1], slot)
            elif op[0] == "sell":
                fire(0)
                g.sell(slot)
            elif op[0] == "price":
                fire(1)
                g.set_price(slot, 3 - g.slots[slot].price)
            elif op[0] == "work":           # the last op: it closes the screen
                fire(2)
                return "".join(keys)
        turn(False)
        fire(4)
        return "".join(keys)
