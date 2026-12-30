"""Code players for the island. They walk, gather, mend and use the pages."""
from island_model import *

# A sensible island: farms and houses in the middle, boats and walls on the shores.
PLAN = [(16, FARM), (17, BOAT), (13, HOUSES), (9, FARM), (12, BOAT), (8, HOUSES), (21, WORKSHOP),
        (20, FARM), (11, BOAT), (19, HOUSES), (10, WORKSHOP), (22, FARM), (7, HOUSES), (18, WALL),
        (14 + 9, BOAT), (3, FARM), (2, HOUSES), (15 + 12, CLINIC), (26, WORKSHOP), (6, WALL),
        (25, FARM), (1, HOUSES), (5, BOAT), (29, BOAT), (4, FARM), (28, HOUSES), (24, WALL),
        (0, WALL), (27 - 27 + 9 + 15, FARM)]
PLAN = [(s, k) for s, k in PLAN if (bool(KINDS_TABLE[k][3]) == is_shore(s))]


def dist(a, b):
    return abs(a // COLS - b // COLS) + abs(a % COLS - b % COLS)


class Governor:
    def __init__(self, walks=True, fires=True, expand=True, most=SQUARES, hands=True, mends=True,
                 tax=START_TAX, max_debt=6000, reserve=300, pause=None, plan=None, food_first=True,
                 resign_at=None, larder=30, tax_plan=None):
        self.walks, self.fires, self.expand, self.most = walks, fires, expand, most
        self.hands, self.mends, self.tax = hands, mends, tax
        self.max_debt, self.reserve, self.pause = max_debt, reserve, pause
        self.plan = list(plan if plan is not None else PLAN)
        self.fed_at = -99999
        self.food_first, self.resign_at, self.larder = food_first, resign_at, larder
        self.tax_plan = tax_plan

    def now(self, g):
        return (g.season * WEEKS + g.week) * TICKS_PER_WEEK + g.tick

    # what he wants to build next, if anything
    def wants(self, g):
        if not self.expand or sum(k != NO_KIND for k in g.kind) >= self.most:
            return None
        paused = self.pause and self.pause[0] <= g.season <= self.pause[1]
        for sq, kind in self.plan:
            if paused and kind not in (FARM, BOAT):
                continue                         # in the lean years, only what feeds people
            if g.kind[sq] != NO_KIND:
                continue
            if not g.on_sale(kind):
                continue
            if kind == HOUSES and g.people < g.room() - 4:
                continue                         # houses when the island is nearly full
            if kind in (FARM, BOAT) and (g.food > self.larder + g.people * (3 if g.season % 4 >= 2 else 1)
                                         or self.now(g) < self.fed_at + 8 * TICKS_PER_WEEK):
                continue                         # more food only when the stores are thin, and one at a time
            if self.food_first and kind in (WORKSHOP, CLINIC, WALL) and g.food < 60:
                continue
            return sq, kind
        return None

    def set_rate(self, g):
        """The tax he wants from the next season. A plan of "mood" taxes high while the people are
        content and low when they are not; "grow" taxes low until the island is full."""
        if self.tax_plan == "mood":
            if g.mood >= 80:
                self.tax = 3
            elif g.mood < 50:
                self.tax = 1
            elif self.tax == 1 and g.mood >= 65:
                self.tax = 2
        elif self.tax_plan == "grow":
            self.tax = 1 if g.season < 12 else 2

    def can_fund(self, g, cost):
        return g.cash + max(0, min(self.max_debt, g.L["credit"]) - g.debt) >= cost + self.reserve

    def page(self, g):
        """Everything he does on the pages, wherever he stands (pages stop time)."""
        self.set_rate(g)
        g.set_tax(self.tax)
        if self.resign_at is not None and g.season >= self.resign_at:
            g.resign()
            return
        if self.hands and g.mood >= RESTLESS:
            for sq in range(SQUARES):
                if g.kind[sq] != NO_KIND and KINDS_TABLE[g.kind[sq]][4] and not g.hand[sq]:
                    g.set_hand(sq, True)
        if g.cash > 2000 and g.debt and not self.wants(g):
            g.repay((g.cash - 1500) // 500 * 500)

    def act(self, g):
        """One tick: returns (stick, fire)."""
        if g.tick == 0 and g.week == 0 or g.tick == 32:
            self.page(g)
        if g.busy:
            return NONE, False
        # work where he stands
        if self.fires and g.work_here() == "gather":
            return NONE, True
        if self.fires and self.mends and g.work_here() == "mend":
            return NONE, True
        # build where he stands
        want = self.wants(g)
        if want and want[0] == g.sq and not isinstance(self, Walker):
            cost = KINDS_TABLE[want[1]][2]
            if self.can_fund(g, cost):
                if g.cash < cost:
                    g.borrow((cost - g.cash + 490) // 500 * 500)
                if g.build(*want) and want[1] in (FARM, BOAT):
                    self.fed_at = self.now(g)
                return NONE, False
        if not self.walks:
            return NONE, False
        # walk to the nearest work, then to the next square to build on
        targets = []
        for sq in range(SQUARES):
            k = g.kind[sq]
            if k == NO_KIND:
                continue
            if g.broken[sq]:
                if self.mends:
                    targets.append(sq)
            elif KINDS_TABLE[k][4] and g.grow[sq] >= READY and not (g.hand[sq] and g.mood >= RESTLESS):
                targets.append(sq)
        if targets:
            to = min(targets, key=lambda s: dist(g.sq, s))
        elif want and self.can_fund(g, KINDS_TABLE[want[1]][2]):
            to = want[0]
        else:
            return NONE, False
        r, c, tr, tc = g.sq // COLS, g.sq % COLS, to // COLS, to % COLS
        if c != tc:
            return (RIGHT if tc > c else LEFT), False
        if r != tr:
            return (DOWN if tr > r else UP), False
        return NONE, False


def play(bot, seed=1, level=1):
    g = Island(seed, level)
    while not g.over:
        g.step(*bot.act(g))
    return g


class Pages:
    """A square's page and the books, as the cartridge has them: which line
    the bar is on, and the buttons that move it. Each choice is made on the
    rules as it is pressed. `keys` is what was pressed: U, D, L, R and F for fire."""

    def __init__(self, g, sq):
        self.g, self.sq, self.keys = g, sq, ""
        self.sel, self.books = 0, False
        self.kind = self.next_kind(5)

    def next_kind(self, kind):
        """The next kind on sale that can stand here, and round."""
        for _ in range(6):
            kind = (kind + 1) % 6
            if self.g.on_sale(kind) and self.g.fits(self.sq, kind):
                return kind
        raise AssertionError

    def to(self, line):
        self.keys += ("D" if line > self.sel else "U") * abs(line - self.sel)
        self.sel = line

    def fire(self, line):
        self.to(line)
        self.keys += "F"

    def build(self, kind):
        assert not self.books and self.g.kind[self.sq] == NO_KIND
        while self.kind != kind:
            self.keys += "R"
            self.kind = self.next_kind(self.kind)
        self.fire(0)
        self.g.build(self.sq, kind)

    def hand(self):
        assert not self.books and self.g.kind[self.sq] != NO_KIND
        self.fire(0)
        self.g.set_hand(self.sq, not self.g.hand[self.sq])

    def pull_down(self):
        assert not self.books and self.g.kind[self.sq] != NO_KIND
        self.fire(1)
        self.g.pull_down(self.sq)

    def open_books(self):
        if not self.books:
            self.fire(2)
            self.books, self.sel = True, 0

    def close_books(self):
        if self.books:
            self.fire(3)
            self.books, self.sel = False, 0

    def borrow(self):
        self.open_books()
        self.fire(0)
        self.g.borrow(500)

    def repay(self):
        self.open_books()
        self.fire(1)
        self.g.repay(500)

    def tax(self):
        self.open_books()
        self.fire(2)
        self.g.set_tax((self.g.next_tax + 1) & 3)

    def resign(self):
        self.open_books()
        self.fire(4)
        self.keys += "F"                 # chosen twice
        self.g.resign()

    def leave(self):
        if self.g.over:
            return self.keys
        self.close_books()
        self.fire(3)
        return self.keys


class Walker(Governor):
    """A governor who does everything the way a player must: he walks to a
    square and opens its page. tools/compare.py plays the cartridge with him."""

    def __init__(self, pulls=False, **kw):
        super().__init__(**kw)
        self.pulls = pulls

    def page(self, g):
        pass

    def wants_hand(self, g, sq):
        k = g.kind[sq]
        return (self.hands and k != NO_KIND and KINDS_TABLE[k][4] and not g.hand[sq] and not g.broken[sq]
                and g.hands() < g.hands_allowed() and g.mood >= RESTLESS)

    def visit(self, g):
        """Called when a press of fire would open the page of the square he
        stands at. Returns the buttons pressed there, or "" to leave it shut."""
        p = Pages(g, g.sq)
        self.set_rate(g)
        if self.resign_at is not None and g.season >= self.resign_at:
            p.resign()
            return p.leave()
        want = self.wants(g)
        if want and want[0] == g.sq and self.can_fund(g, KINDS_TABLE[want[1]][2]):
            while g.cash < KINDS_TABLE[want[1]][2]:
                p.borrow()
            p.close_books()
            p.build(want[1])
        if self.wants_hand(g, g.sq):
            p.hand()
        if self.pulls and g.kind[g.sq] != NO_KIND and g.broken[g.sq] and g.season >= 24:
            p.pull_down()                # in the bad years he clears a wreck away
        if p.keys or g.next_tax != self.tax or (g.cash > 2000 and g.debt and not want):
            while g.next_tax != self.tax:
                p.tax()
            if not want:
                while g.cash > 2000 and g.debt:
                    p.repay()
        return p.leave() if p.keys else ""

    def act(self, g):
        stick, fire = super().act(g)
        if stick or fire or g.busy:
            return stick, fire
        # nothing to gather, mend or build: walk to a square that could have a hand
        for sq in sorted(range(SQUARES), key=lambda s: dist(g.sq, s)):
            if self.wants_hand(g, sq):
                if sq == g.sq:
                    break
                r, c, tr, tc = g.sq // COLS, g.sq % COLS, sq // COLS, sq % COLS
                if c != tc:
                    return (RIGHT if tc > c else LEFT), False
                return (DOWN if tr > r else UP), False
        return NONE, False
