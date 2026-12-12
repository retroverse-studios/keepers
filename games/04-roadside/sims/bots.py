"""Code players for Roadside. They see what a player sees and press what a
player can press: a stick, a button, and the choices on the pages."""
from road_model import *

# What goes well beside what: a served car's second want is looked for next
# door and across the road, so unlike things are built together.
PLAN = [GAS, DINER, MOTEL, CURIOS, GARAGE, DRIVE_IN, GAS, DINER, MOTEL, CURIOS, GARAGE, DINER]
# where each new building goes: out from the first gas station, both sides of the road
ORDER = [START_LOT, START_LOT - COLS, START_LOT + 1, START_LOT - COLS + 1, START_LOT - 1, START_LOT - COLS - 1,
         START_LOT + 2, START_LOT - COLS + 2, START_LOT - 2, START_LOT - COLS - 2, START_LOT + 3, START_LOT - COLS + 3]


class Owner:
    """Walks, serves, restocks; builds, hires and buys signs when idle.

    restock_at: how low a stock before he goes to fill it.
    hands_from: he hires a hand for every lot once he has this many buildings.
    most: the most buildings he will put up.
    pause: (first, last) seasons in which he builds nothing.
    """

    def __init__(self, walks=True, fires=True, restock_at=3, hands_from=4, most=LOTS, expand=True, pause=None,
                 max_debt=6000, reserve=500, signs=True, exit=True, lets_go=False, plan=PLAN):
        self.walks, self.fires, self.restock_at = walks, fires, restock_at
        self.hands_from, self.most, self.expand, self.pause = hands_from, most, expand, pause
        self.max_debt, self.reserve, self.signs, self.exit, self.lets_go = max_debt, reserve, signs, exit, lets_go
        self.plan = plan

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
        built = [lot for lot in range(LOTS) if g.kind[lot] != NO_KIND]
        want_hands = len(built) >= self.hands_from
        if self.lets_go and g.season // 4 >= 7:
            want_hands = False                       # after the bypass he serves the few cars himself
        for lot in built:
            if g.hand[lot] != want_hands:
                g.set_hand(lot, want_hands)
        if g.debt and g.cash > 3000:
            g.repay((g.cash - 2000) // 500 * 500)
        if self.exit and not g.exit and g.season // 4 >= EXIT_YEAR and self.fund(g, EXIT_COST):
            g.buy_exit()
        if not self.expand or (self.pause and self.pause[0] <= g.season <= self.pause[1]):
            return
        if len(built) < self.most:
            n = len(built)
            kind = self.plan[n]
            year = g.season // 4
            if KINDS_TABLE[kind][1] > year:
                kind = min((k for k in range(KINDS) if KINDS_TABLE[k][1] <= year),
                           key=lambda k: g.kind.count(k) * 100 + k)
            lot = next(l for l in ORDER if g.kind[l] == NO_KIND)
            if self.fund(g, KINDS_TABLE[kind][2]):
                g.build(lot, kind)
                return
        if self.signs and g.signs < SIGNS_MAX and len(built) >= 3 and g.cash > SIGN_COST + 2500:
            g.buy_sign()

    # ---- the stick
    def goto(self, g, lot):
        side, col = divmod(lot, COLS)
        if g.side != side:
            return DOWN if g.side == FAR else UP
        x = col * LOT_DOTS + LOT_DOTS // 2
        if g.x // LOT_DOTS == col:
            return NONE
        return RIGHT if g.x < x else LEFT

    def cost(self, g, lot):
        """Ticks to reach a lot from where he stands."""
        side, col = divmod(lot, COLS)
        return abs(g.x - (col * LOT_DOTS + LOT_DOTS // 2)) + (ROW_TICKS if side != g.side else 0)

    def act(self, g):
        if g.busy or not self.fires:
            return NONE, False
        here = g.lot_here()
        jobs = []
        for lot in range(LOTS):
            if g.kind[lot] == NO_KIND:
                continue
            if g.wait[lot] and not g.hand[lot] and g.stock[lot]:
                if self.cost(g, lot) + 2 < g.wait[lot]:          # he can get there in time
                    jobs.append((1000 - g.wait[lot], lot))
            elif not g.wait[lot] and g.stock[lot] <= self.restock_at:
                jobs.append((500 - g.stock[lot] * 20 - self.cost(g, lot), lot))
        if not self.walks:
            jobs = [j for j in jobs if j[1] == here]
        if not jobs:
            return NONE, False
        _, lot = max(jobs)
        if lot == here:
            return NONE, True
        return self.goto(g, lot), False


class Pages:
    """A lot's page and the books, as the cartridge has them: which line the
    bar is on, and the buttons that move it. Each choice is made on the rules
    as it is pressed. `keys` is what was pressed: U, D, L, R and F for fire."""
    BOOKS_FROM = {0: 2, 1: 2}            # the SEE BOOKS line: at an empty lot, at a building
    BACK = {0: 3, 1: 3}                  # and BACK TO WORK

    def __init__(self, g, lot):
        self.g, self.lot, self.keys = g, lot, ""
        self.sel, self.kind, self.books = 0, 0, False

    def menu(self):
        return 2 if self.books else int(self.g.kind[self.lot] != NO_KIND)

    def to(self, line):
        self.keys += ("D" if line > self.sel else "U") * abs(line - self.sel)
        self.sel = line

    def fire(self, line):
        self.to(line)
        self.keys += "F"

    def build(self, kind):
        assert self.menu() == 0
        while self.kind != kind:         # right: the next kind that is out
            self.keys += "R"
            nxt = self.kind + 1
            self.kind = nxt if nxt < KINDS and KINDS_TABLE[nxt][1] <= self.g.season // 4 else 0
        self.fire(0)
        self.g.build(self.lot, kind)

    def hand(self):
        assert self.menu() == 1
        self.fire(0)
        self.g.set_hand(self.lot, not self.g.hand[self.lot])

    def pull_down(self):
        assert self.menu() == 1
        self.fire(1)
        self.g.pull_down(self.lot)

    def open_books(self):
        if not self.books:
            self.fire(self.BOOKS_FROM[self.menu()])
            self.books, self.sel = True, 0

    def close_books(self):
        if self.books:
            self.fire(4)
            self.books, self.sel = False, 0

    def borrow(self):
        self.open_books()
        self.fire(0)
        self.g.borrow(500)

    def repay(self):
        self.open_books()
        self.fire(1)
        self.g.repay(500)

    def sign(self):
        self.open_books()
        self.fire(2)
        self.g.buy_sign()

    def exit_sign(self):
        self.open_books()
        self.fire(3)
        self.g.buy_exit()

    def sell(self):
        self.open_books()
        self.fire(5)
        self.keys += "F"                 # chosen twice
        self.g.sell_up()

    def leave(self):
        self.close_books()
        self.fire(self.BACK[self.menu()])


class Walker(Owner):
    """An Owner who does his business as a player must: on the page of the
    lot he stands at. He walks to the lot he means to build on."""

    def __init__(self, sell_at=None, **kw):
        super().__init__(**kw)
        self.sell_at = sell_at           # sell the town in this season, or after

    def loan_for(self, g, price):
        """How many $500 loans he needs to pay `price` and keep his reserve, or None if that is too many."""
        need = price + self.reserve - g.cash
        if need <= 0:
            return 0
        n = -(-need // 500)
        return n if n * 500 <= min(self.max_debt, g.L["credit"]) - g.debt else None

    def wants(self, g):
        """(lot, kind, loans) for the next building, if he means to build one and can pay for it."""
        built = sum(k != NO_KIND for k in g.kind)
        if not self.expand or built >= self.most or (self.pause and self.pause[0] <= g.season <= self.pause[1]):
            return None
        kind, year = self.plan[built], g.season // 4
        if KINDS_TABLE[kind][1] > year:
            kind = min((k for k in range(KINDS) if KINDS_TABLE[k][1] <= year), key=lambda k: g.kind.count(k) * 100 + k)
        loans = self.loan_for(g, KINDS_TABLE[kind][2])
        if loans is None:
            return None
        return next(l for l in ORDER if g.kind[l] == NO_KIND), kind, loans

    def visit(self, g):
        """His business at the lot he stands at: the buttons pressed on its
        page, with each choice made on the rules. '' if he has none."""
        here = g.lot_here()
        p = Pages(g, here)
        built = sum(k != NO_KIND for k in g.kind)
        if g.kind[here] != NO_KIND:
            want = built >= self.hands_from and not (self.lets_go and g.season // 4 >= 7)
            if g.hand[here] != want:
                p.hand()
        if self.sell_at is not None and g.season >= self.sell_at:
            p.sell()
            return p.keys
        if g.debt and g.cash > 3000:
            for _ in range((g.cash - 2000) // 500):
                p.repay()
        if self.exit and not g.exit and g.season // 4 >= EXIT_YEAR:
            loans = self.loan_for(g, EXIT_COST)
            if loans is not None:
                for _ in range(loans):
                    p.borrow()
                p.exit_sign()
        w = self.wants(g)
        if w and w[0] == here:
            for _ in range(w[2]):
                p.borrow()
            p.close_books()
            p.build(w[1])
        elif not w and self.signs and g.signs < SIGNS_MAX and built >= 3 and g.cash > SIGN_COST + 2500:
            p.sign()
        if not p.keys:
            return ""
        p.leave()
        return p.keys

    def act(self, g):
        stick, fire = super().act(g)
        if stick == NONE and not fire and not g.busy:
            w = self.wants(g)
            if w and w[0] != g.lot_here():
                return self.goto(g, w[0]), False
        return stick, fire


def play(bot, seed=1, level=1, seasons=SEASONS):
    g = Town(seed, level)
    while not g.over and g.season < seasons:
        if not g.busy and g.tick % 16 == 0:
            bot.shop(g)
        g.step(*bot.act(g))
    return g
