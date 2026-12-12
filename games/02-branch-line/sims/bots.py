"""Players made of code, for balancing and for tests."""
from line_model import *


class Master:
    """A stationmaster who goes to whatever is nearest that needs him:
    a train to turn round, a breakdown, a washout.

    walks: False stands at the first platform for ever.
    fires: False never does any work at all.
    service_at: services an engine in worse condition than this; 0 never.
    routes: keeps goods in the yard to send on where they pay more.
    expand: opens tracks and buys engines. pause: the seasons, from and to,
    in which it buys nothing. max_debt: borrows no further than this.
    """

    def __init__(self, walks=True, fires=True, service_at=150, routes=True, expand=True,
                 pause=(99, 99), max_debt=7000, reserve=600, office=True):
        self.walks, self.fires, self.service_at, self.routes = walks, fires, service_at, routes
        self.expand, self.pause, self.max_debt, self.reserve = expand, pause, max_debt, reserve
        self.uses_office = office      # False: never opens the office, for a test

    # ---- the office
    def can_spend(self, g, amount):
        """True, with the money borrowed, if the till and the bank can find it."""
        need = amount + self.reserve - g.cash
        if need > 0:
            room = min(self.max_debt, g.L["credit"]) - g.debt
            if need > room:
                return False
            g.borrow((need + 499) // 500 * 500)
        return g.cash >= amount

    def best_engine(self, g, t):
        kinds = [k for k, e in enumerate(ENGINES) if e[1] <= g.season // 4]
        want = HEAVY if HEAVY in kinds and LENGTH[t] > 64 else GOODS_ENGINE
        return [want, GOODS_ENGINE, TANK]

    def office(self, g):
        t = g.row
        buying = self.expand and not self.pause[0] <= g.season < self.pause[1]
        if self.routes:
            for good in range(1, 5):
                far = max((g.price(u + 1, good) for u in range(TRACKS)
                           if g.trains[u] and u + 1 != good), default=0)
                keep = far >= g.price(TOWN, good) + 30
                if keep != g.keep[good]:
                    g.set_keep(good, keep)
        tr = g.trains[t]
        if tr and tr.state == IN:
            loads = [(g.price(t + 1, good) * min(tr.wagons, g.yard[good]), good)
                     for good in range(5) if good != t + 1 and g.yard[good]]
            g.set_order(t, max(loads)[1] if loads else NO_LOAD)
            if buying and tr.kind == TANK and g.season >= 2 and g.can_sell_engine(t):
                price = ENGINES[GOODS_ENGINE][2] - engine_resale(TANK)
                if self.can_spend(g, price):
                    g.sell_engine(t)
                    g.buy_engine(t, GOODS_ENGINE)
        if buying and g.open[t] and not g.trains[t]:
            for kind in self.best_engine(g, t):
                if self.can_spend(g, ENGINES[kind][2]) and g.buy_engine(t, kind):
                    break
        nxt = g.next_track()
        if buying and nxt is not None and all(g.trains[u] for u in range(nxt)):
            if self.can_spend(g, OPEN_COST[nxt] + ENGINES[GOODS_ENGINE][2]):
                g.open_track()
        if g.debt and g.cash > self.reserve * 3:
            g.repay((g.cash - self.reserve * 2) // 500 * 500)

    # ---- the platform and the line
    def jobs(self, g):
        """(ticks to walk there, track, dot) for everything that needs doing."""
        out = []
        for t in range(TRACKS):
            tr = g.trains[t]
            spots = []
            if tr and tr.broken:
                spots.append(tr.pos)
            if g.wash[t] and tr:
                spots.append(g.wash[t])
            if tr and tr.state == IN:
                spots.append(0)
            if g.open[t] and not tr and self.expand and self.uses_office:
                spots.append(0)              # go and see about an engine
            for spot in spots:
                walk = abs(g.x - spot) if t == g.row else g.x + abs(t - g.row) * ROW_TICKS + spot
                out.append((walk, t, spot))
        return out

    def act(self, g):
        if g.busy or not self.fires:
            return NONE, False
        if g.x == 0 and self.uses_office:
            self.office(g)
        if not self.walks:
            tr = g.trains[g.row]
            return NONE, bool(tr and tr.state == IN)
        jobs = self.jobs(g)
        if not jobs:
            back = [(tr.pos if tr.state == BACK else 999, t) for t, tr in enumerate(g.trains) if tr]
            jobs = [(0, min(back)[1] if back else 0, 0)]
        _, t, spot = min(jobs)
        if t != g.row:
            return (LEFT if g.x else (DOWN if t > g.row else UP)), False
        if abs(g.x - spot) > (NEAR - 1 if spot else 0):
            return (LEFT if g.x > spot else RIGHT), False
        tr = g.trains[t]
        if spot == 0:
            if not (tr and tr.state == IN):
                return NONE, False
            if self.uses_office and self.service_at and tr.cond < self.service_at and g.service(t):
                return NONE, False
        return NONE, True


def play(bot, seed, level=1):
    g = Line(seed, level=level)
    while not g.over:
        g.step(*bot.act(g))
    return g
