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


def play(bot, seed=1, level=1, seasons=SEASONS):
    g = Town(seed, level)
    while not g.over and g.season < seasons:
        if not g.busy and g.tick % 16 == 0:
            bot.shop(g)
        g.step(*bot.act(g))
    return g
