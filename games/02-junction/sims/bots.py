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


class Office:
    """The cartridge's office screens, worked key by key on the Python game.
    U and D move the bar, F chooses. `keys` is everything pressed."""
    MENU = {"track": 5, "yard": 6, "books": 4}

    def __init__(self, g):
        self.g, self.page, self.sel, self.kind, self.open, self.keys = g, "track", 0, 0, True, ""
        self.armed = False               # the books' last line, sell the line, must be chosen twice

    def var(self):
        """The track screen has three forms: 0 no track yet, 1 no engine, 2 an engine."""
        t = self.g.row
        return 0 if not self.g.open[t] else 2 if self.g.trains[t] else 1

    def press(self, k):
        self.keys += k
        n = self.MENU[self.page]
        if k == "U":
            self.sel, self.armed = (self.sel - 1) % n, False
        elif k == "D":
            self.sel, self.armed = (self.sel + 1) % n, False
        else:
            self.fire()

    def choose(self, line):
        n = self.MENU[self.page]
        down = (line - self.sel) % n
        for _ in range(min(down, n - down)):
            self.press("D" if down <= n - down else "U")
        self.press("F")

    def goto(self, page):
        if self.page == page:
            return
        if self.page != "track":
            self.choose(5 if self.page == "yard" else 2)  # GO BACK
        if page != "track":
            self.choose(3)                               # THE YARD
            if page == "books":
                self.choose(4)

    def borrow(self):
        if self.page == "track" and self.var() < 2:
            self.choose(1 if self.var() == 0 else 2)
        else:
            self.goto("books")
            self.choose(0)

    def fire(self):
        g, t, s = self.g, self.g.row, self.sel
        if self.page == "yard":
            if s < 4:
                g.set_keep(s + 1, not g.keep[s + 1])
            else:
                self.page, self.sel = ("books" if s == 4 else "track"), 0
        elif self.page == "books":
            if s == 0:
                g.borrow(500)
            elif s == 1:
                g.repay(500)
            elif s == 2:
                self.page, self.sel = "track", 0
            elif self.armed:
                g.sell_up()
                self.open = False
            else:
                self.armed = True
        elif s == 3:
            self.page, self.sel = "yard", 0
        elif s == 4:
            self.open = False
        elif self.var() == 0:
            if s == 0 and t == g.next_track():
                g.open_track()
            elif s == 1:
                g.borrow(500)
            elif s == 2:
                self.page, self.sel = "books", 0
        elif self.var() == 1:
            if s == 0:
                g.buy_engine(t, self.kind)
            elif s == 1:
                while True:
                    self.kind = (self.kind + 1) % len(ENGINES)
                    if ENGINES[self.kind][1] <= g.season // 4:
                        break
            else:
                g.borrow(500)
        elif s == 0:
            good = g.order[t]
            while True:
                good = (good + 1) % 6
                if good != t + 1:
                    break
            g.set_order(t, good)
        elif s == 1:
            if g.service(t):
                self.open = False
        else:
            g.sell_engine(t)


class Clerk(Master):
    """A stationmaster who does his office work through the cartridge's
    screens, for tools/compare.py. visit() returns the keys pressed, or
    None if there was nothing to do there."""

    def __init__(self, **kw):
        super().__init__(**kw)
        self.uses_office = False
        self.sell_at = None              # the season to sell the line in, for tools/compare.py

    def fund(self, o, amount):
        g = o.g
        need = amount + self.reserve - g.cash
        if need > 0:
            if need > min(self.max_debt, g.L["credit"]) - g.debt:
                return False
            for _ in range((need + 499) // 500):
                o.borrow()
        return g.cash >= amount

    def wants_row(self, g):
        """A platform worth walking to for its office: a track to open or an engine to buy."""
        if not self.expand or self.pause[0] <= g.season < self.pause[1]:
            return None
        room = min(self.max_debt, g.L["credit"]) - g.debt + g.cash - self.reserve
        for t in range(TRACKS):
            if g.open[t] and not g.trains[t] and room >= ENGINES[TANK][2]:
                return t
        nxt = g.next_track()
        if nxt is not None and room >= OPEN_COST[nxt] + ENGINES[GOODS_ENGINE][2]:
            return nxt
        return None

    def jobs(self, g):
        out = super().jobs(g)
        t = self.wants_row(g)
        if t is not None:
            out.append((g.x + abs(t - g.row) * ROW_TICKS, t, -1))
        return out

    def act(self, g):
        if g.busy:
            return NONE, False
        jobs = self.jobs(g)
        if jobs and min(jobs)[2] == -1:              # an errand to an office
            _, t, _ = min(jobs)
            if t != g.row:
                return (LEFT if g.x else (DOWN if t > g.row else UP)), False
            return (LEFT if g.x else NONE), False
        return super().act(g)

    def visit(self, g):
        if g.busy or g.x:
            return None
        o, t = Office(g), g.row
        if self.sell_at is not None and g.season >= self.sell_at:
            o.goto("books")
            o.choose(3)
            o.press("F")
            return o.keys
        buying = self.expand and not self.pause[0] <= g.season < self.pause[1]
        if self.routes:
            for good in range(1, 5):
                far = max((g.price(u + 1, good) for u in range(TRACKS)
                           if g.trains[u] and u + 1 != good), default=0)
                if (far >= g.price(TOWN, good) + 30) != g.keep[good]:
                    o.goto("yard")
                    o.choose(good - 1)
        tr = g.trains[t]
        if tr and tr.state == IN:
            loads = [(g.price(t + 1, good) * min(tr.wagons, g.yard[good]), good)
                     for good in range(5) if good != t + 1 and g.yard[good]]
            want = max(loads)[1] if loads else NO_LOAD
            while g.order[t] != want:
                o.goto("track")
                o.choose(0)
            if buying and tr.kind == TANK and g.season >= 2 and \
                    self.fund(o, ENGINES[GOODS_ENGINE][2] - engine_resale(TANK)):
                o.goto("track")
                o.choose(2)                          # sell it; the next lines buy the new one
        if buying and g.open[t] and not g.trains[t]:
            for kind in self.best_engine(g, t):
                if self.fund(o, ENGINES[kind][2]):
                    o.goto("track")
                    while o.kind != kind:
                        o.choose(1)
                    o.choose(0)
                    break
        if buying and g.next_track() == t and self.fund(o, OPEN_COST[t] + ENGINES[GOODS_ENGINE][2]):
            o.goto("track")
            o.choose(0)
        while g.debt and g.cash > self.reserve * 3:
            o.goto("books")
            o.choose(1)
        tr = g.trains[t]
        if tr and tr.state == IN and self.service_at and tr.cond < self.service_at:
            o.goto("track")
            o.choose(1)
        if not o.keys:
            return None
        if o.open:
            o.goto("track")
            o.choose(4)
        return o.keys

