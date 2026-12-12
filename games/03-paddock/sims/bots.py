"""Code players for Paddock. They see what a player sees and press what a
player can press: a stick, a button, and the choices on the pages."""
from park_model import *


class Keeper:
    """Walks, feeds, mends, chases; shops and sets the price when it is idle.

    feed_at, mend_at: how hungry an animal, how weak a fence, before he goes.
    alarm: what he answers on the alarm page.
    pause: (first, last) seasons in which he buys nothing.
    """

    def __init__(self, walks=True, fires=True, feed_at=96, mend_at=120, alarm=CLEAR_PATH, expand=True,
                 pause=None, max_debt=6000, reserve=500, fences=True, fair=True, vets=True, sells=False,
                 prudent=False):
        self.walks, self.fires = walks, fires
        self.feed_at, self.mend_at, self.alarm = feed_at, mend_at, alarm
        self.expand, self.pause, self.max_debt, self.reserve = expand, pause, max_debt, reserve
        self.fences, self.fair, self.vets, self.sells = fences, fair, vets, sells
        self.prudent = prudent          # buys only in spring and summer, with the crowds ahead of him

    # ---- the pages
    def fund(self, g, price):
        """Borrow, within his limit, to have `price` and a reserve in the till."""
        need = price + self.reserve - g.cash
        if need > 0:
            room = min(self.max_debt, g.L["credit"]) - g.debt
            n = -(-need // 500) * 500
            if n > room:
                return False
            g.borrow(n)
        return True

    def shop(self, g):
        if self.fair and g.price != g.fair_price():
            g.set_price(g.fair_price())
        if self.vets:
            for p in range(PENS):
                if g.kind[p] != NO_KIND and g.sick[p]:
                    g.vet(p)
        if g.debt and g.cash > 3000:
            g.repay((g.cash - 2000) // 500 * 500)
        if self.sells and g.season >= 20 and g.week >= 10 and g.cash < sum(g.costs()):
            # the till will not cover the season: sell the dearest animal rather than go short
            pens = [p for p in range(PENS) if g.on_show(p) and not g.sick[p]]
            if len(pens) > 1:
                g.sell_animal(max(pens, key=lambda q: g.kind[q]))
        if not self.expand or (self.pause and self.pause[0] <= g.season <= self.pause[1]):
            return
        if self.prudent and g.season % 4 >= 2:
            return
        year = g.season // 4
        for p in range(PENS):                    # an empty pen: the best animal he can pay for
            if g.built[p] and g.kind[p] == NO_KIND:
                for k in reversed(range(KINDS)):
                    if not g.owned(k) and ANIMALS[k][1] <= year and self.fund(g, ANIMALS[k][2]):
                        g.buy_animal(p, k)
                        return
                return
        p = g.next_pen()
        if p is not None:
            cheapest = min((ANIMALS[k][2] for k in range(KINDS) if not g.owned(k) and ANIMALS[k][1] <= year),
                           default=None)
            if cheapest is None:
                return
            if self.fund(g, PEN_COST[p] + cheapest):
                g.build_pen()
            return
        if self.fences:
            for p in range(PENS):
                if g.kind[p] != NO_KIND and g.grade[p] < 2 and g.cash > FENCES[g.grade[p] + 1][2] + 4000:
                    g.better_fence(p)
                    return

    # ---- the stick
    def goto(self, g, row, x):
        """The stick push that takes him towards (row, x). He changes pens at
        either end of one."""
        if g.row != row:
            if g.x in (0, LENGTH):
                return DOWN if row > g.row else UP
            if x == LENGTH or (x != 0 and g.x > LENGTH // 2):
                return RIGHT
            return LEFT if x == 0 or g.x <= LENGTH // 2 else RIGHT
        if g.x < x:
            return RIGHT
        if g.x > x:
            return LEFT
        return NONE

    def act(self, g):
        if g.busy:
            return NONE, False
        if not self.fires:
            return NONE, False
        loose = [p for p in range(PENS) if g.kind[p] != NO_KIND and g.state[p] == LOOSE]
        if loose and not g.warden_t and self.walks:
            p = min(loose, key=lambda q: abs(g.path_row[q] - g.row))
            if g.row == g.path_row[p] and g.x >= LENGTH - NEAR:
                return NONE, True
            if g.x < LENGTH - NEAR and g.x > 0 and g.row != g.path_row[p]:
                return RIGHT, False                     # get to the path first
            return self.goto(g, g.path_row[p], LENGTH), False
        jobs = []
        for p in range(PENS):
            if g.on_show(p) and g.hunger[p] >= self.feed_at:
                jobs.append((g.hunger[p] + 64, p, 0))
            at_path = g.x >= LENGTH - NEAR         # while he is out there, he mends what is near due
            if g.built[p] and g.kind[p] != NO_KIND and g.fence[p] < self.mend_at + (24 if at_path and self.mend_at else 0):
                jobs.append((255 - g.fence[p] + 64 + (64 if at_path else 0), p, LENGTH))
        if not self.walks:
            jobs = [j for j in jobs if j[1] == g.row and j[2] == 0]
        if not jobs:
            return NONE, False
        _, p, x = max(jobs)
        if g.row == p and (g.x == 0 if x == 0 else g.x >= LENGTH - NEAR):
            return NONE, True
        return self.goto(g, p, x), False


def play(bot, seed=1, level=1, seasons=SEASONS):
    g = Park(seed, level)
    while not g.over and g.season < seasons:
        if g.pending:
            g.alarm(bot.alarm)
        if not g.busy and g.tick % 16 == 0:
            bot.shop(g)
        g.step(*bot.act(g))
    return g


class Pages:
    """The cartridge's pages, worked key by key on the Python game.
    U and D move the bar, F chooses. `keys` is everything pressed."""
    LEN = [4, 5, 5, 5, 3]            # a pen not built, no animal, an animal; the books; the alarm

    def __init__(self, g, alarm=False):
        self.g, self.page, self.sel, self.kind, self.open, self.keys = g, "alarm" if alarm else "pen", 0, 0, True, ""
        self.armed = False               # the books' last line, sell the park, must be chosen twice

    def var(self):
        p = self.g.row
        return 0 if not self.g.built[p] else 2 if self.g.kind[p] != NO_KIND else 1

    def menu(self):
        return self.var() if self.page == "pen" else 3 if self.page == "books" else 4

    def press(self, k):
        self.keys += k
        n = self.LEN[self.menu()]
        if k == "U":
            self.sel, self.armed = (self.sel - 1) % n, False
        elif k == "D":
            self.sel, self.armed = (self.sel + 1) % n, False
        else:
            self.fire()

    def choose(self, line):
        n = self.LEN[self.menu()]
        down = (line - self.sel) % n
        for _ in range(min(down, n - down)):
            self.press("D" if down <= n - down else "U")
        self.press("F")

    def books(self):
        if self.page == "pen":
            self.choose(2 if self.var() == 0 else 3)

    def pen(self):
        if self.page == "books":
            self.choose(3)

    def borrow(self):
        if self.page == "pen" and self.var() < 2:
            self.choose(1 if self.var() == 0 else 2)
        else:
            self.books()
            self.choose(1)

    def close(self):
        self.pen()
        self.choose(3 if self.var() == 0 else 4)

    def fire(self):
        g, p, s, m = self.g, self.g.row, self.sel, self.menu()
        if m == 4:
            g.alarm(s)
            self.open = False
        elif m == 3:
            if s == 0:
                g.set_price(g.price % PRICE_MAX + 1)
            elif s == 1:
                g.borrow(500)
            elif s == 2:
                g.repay(500)
            elif s == 3:
                self.page, self.sel = "pen", 0
            elif self.armed:
                g.sell_park()
                self.open = False
            else:
                self.armed = True
        elif s == self.LEN[m] - 1:
            self.open = False
        elif s == self.LEN[m] - 2:
            self.page, self.sel = "books", 0
        elif m == 0:
            if s == 0 and p == g.next_pen():
                g.build_pen()
            elif s == 1:
                g.borrow(500)
        elif m == 1:
            if s == 0:
                g.buy_animal(p, self.kind)
            elif s == 1:
                while True:
                    self.kind = (self.kind + 1) % KINDS
                    if ANIMALS[self.kind][1] <= g.season // 4:
                        break
            else:
                g.borrow(500)
        elif s == 0:
            g.vet(p)
        elif s == 1:
            g.better_fence(p)
        else:
            g.sell_animal(p)


class Hand(Keeper):
    """A keeper who does his shopping through the cartridge's pages, for
    tools/compare.py. visit() returns the keys pressed, or None if there
    was nothing to do there."""

    def buying(self, g):
        return self.expand and not (self.pause and self.pause[0] <= g.season <= self.pause[1])

    def room(self, g):
        return min(self.max_debt, g.L["credit"]) - g.debt + g.cash - self.reserve

    def best(self, g):
        """The dearest animal he can pay for, or None."""
        for k in reversed(range(KINDS)):
            if not g.owned(k) and ANIMALS[k][1] <= g.season // 4 and self.room(g) >= ANIMALS[k][2]:
                return k
        return None

    def cheapest(self, g):
        return min((ANIMALS[k][2] for k in range(KINDS) if not g.owned(k) and ANIMALS[k][1] <= g.season // 4),
                   default=None)

    def raise_cash(self, o, amount):
        g = o.g
        while g.cash < amount and g.debt + 500 <= g.L["credit"]:
            o.borrow()
        o.pen()
        return g.cash >= amount

    def sell_row(self, g):
        """The till will not cover the season: the pen of the dearest animal, to sell it."""
        if not (self.sells and g.season >= 20 and g.week >= 10 and g.cash < sum(g.costs())):
            return None
        pens = [p for p in range(PENS) if g.on_show(p) and not g.sick[p]]
        return max(pens, key=lambda q: g.kind[q]) if len(pens) > 1 else None

    def wants_row(self, g):
        """A gate worth walking to for its page."""
        for p in range(PENS):
            if self.vets and g.kind[p] != NO_KIND and g.sick[p]:
                return p
        if self.sell_row(g) is not None:
            return self.sell_row(g)
        if not self.buying(g):
            return None
        for p in range(PENS):
            if g.built[p] and g.kind[p] == NO_KIND and self.best(g) is not None:
                return p
        p = g.next_pen()
        cheap = self.cheapest(g)
        if p is not None and cheap is not None and self.room(g) >= PEN_COST[p] + cheap:
            return p
        return None

    def act(self, g):
        stick, fire = super().act(g)
        if stick == NONE and not fire and not g.busy and self.fires and self.walks:
            p = self.wants_row(g)
            if p is not None and not (g.row == p and g.x == 0):
                return self.goto(g, p, 0), False
        return stick, fire

    def visit(self, g):
        if g.busy or g.x != 0 or not self.fires:
            return None
        o, p = Pages(g), g.row
        if getattr(self, "sell_park_at", None) is not None and g.season >= self.sell_park_at:
            o.books()
            o.choose(4)
            o.press("F")
            return o.keys
        v = o.var()
        if v == 2:
            if self.vets and g.sick[p]:
                o.choose(0)
            if (self.fences and g.grade[p] < 2 and g.cash > FENCES[g.grade[p] + 1][2] + 4000):
                o.choose(1)
            if self.sell_row(g) == p:
                o.choose(2)
        elif v == 1 and self.buying(g):
            k = self.best(g)
            if k is not None and self.raise_cash(o, ANIMALS[k][2]):
                while o.kind != k:
                    o.choose(1)
                o.choose(0)
        elif v == 0 and p == g.next_pen() and self.buying(g):
            cheap = self.cheapest(g)
            if cheap is not None and self.room(g) >= PEN_COST[p] + cheap and self.raise_cash(o, PEN_COST[p]):
                o.choose(0)
        if self.fair and g.price != g.fair_price():
            o.books()
            while g.price != g.fair_price():
                o.choose(0)
        if g.debt and g.cash > 3000:
            o.books()
            while g.debt and g.cash >= 2500:
                o.choose(2)
        if not o.keys:
            return None
        o.close()
        return o.keys
