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
                 resign_at=None, larder=30):
        self.walks, self.fires, self.expand, self.most = walks, fires, expand, most
        self.hands, self.mends, self.tax = hands, mends, tax
        self.max_debt, self.reserve, self.pause = max_debt, reserve, pause
        self.plan = list(plan if plan is not None else PLAN)
        self.fed_at = -99999
        self.food_first, self.resign_at, self.larder = food_first, resign_at, larder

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

    def can_fund(self, g, cost):
        return g.cash + max(0, min(self.max_debt, g.L["credit"]) - g.debt) >= cost + self.reserve

    def page(self, g):
        """Everything he does on the pages, wherever he stands (pages stop time)."""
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
        if want and want[0] == g.sq:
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
