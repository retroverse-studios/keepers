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
                 pause=None, max_debt=6000, reserve=500, fences=True, fair=True, vets=True, sells=False):
        self.walks, self.fires = walks, fires
        self.feed_at, self.mend_at, self.alarm = feed_at, mend_at, alarm
        self.expand, self.pause, self.max_debt, self.reserve = expand, pause, max_debt, reserve
        self.fences, self.fair, self.vets, self.sells = fences, fair, vets, sells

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
