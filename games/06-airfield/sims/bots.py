"""Code players for the airfield. They walk, fuel, mend, mow and use the books."""
import random
from field_model import *

PLAN = ["place", "place", "tank", "runway", "place", "place", "hangar", "hangar", "tank", "runway",
        "hangar", "hangar", "hangar", "hangar"]


class Keeper:
    def __init__(self, walks=True, fires=True, mows=True, mends=True, orders=True, expand=True, hand_from=3,
                 max_debt=6000, reserve=500, pause=None, plan=None, mow_at=80, sell_at=None, lets_go=False):
        self.walks, self.fires, self.mows, self.mends, self.orders = walks, fires, mows, mends, orders
        self.expand, self.hand_from, self.max_debt, self.reserve, self.pause = expand, hand_from, max_debt, reserve, pause
        self.plan = list(plan if plan is not None else PLAN)
        self.mow_at, self.sell_at, self.lets_go = mow_at, sell_at, lets_go

    COST = {"place": lambda g: PLACE_COST, "hangar": lambda g: HANGAR_COST,
            "tank": lambda g: TANK_COST[min(2, g.tank + 1)], "runway": lambda g: RUNWAY_COST[min(2, g.runway + 1)]}
    DO = {"place": lambda g: g.build_place(), "hangar": lambda g: g.build_hangar(), "tank": lambda g: g.build_tank(),
          "runway": lambda g: g.build_runway()}         # through g, so that a field that takes notes sees them

    def can(self, g, what):
        return {"place": g.places < PLACES, "hangar": g.hangars < g.places, "tank": g.tank < 2,
                "runway": g.runway < 2}[what]

    def books(self, g):
        """Everything he does in the books. Returns the list of things done, for the walker."""
        done = []
        if self.sell_at is not None and g.season >= self.sell_at:
            g.sell_up()
            return ["sell"]
        if self.orders:
            if g.fuel * 2 <= TANKS[g.tank] and not g.fuel_due:
                need = (TANKS[g.tank] - g.fuel) * FUEL_BUY
                while g.cash < need and g.debt + 500 <= g.L["credit"]:
                    g.borrow(500)
                    done.append("borrow")
                if g.order_fuel():
                    done.append("fuel")
            if self.mends and g.parts <= 1 and not g.parts_due and g.cash >= PARTS_COST + 100:
                if g.order_parts():
                    done.append("parts")
        want_hand = g.places >= self.hand_from and not (self.lets_go and g.season >= 20)
        if want_hand != (g.hand == HIRED) and g.set_hand(want_hand):
            done.append("hand")
        paused = self.pause and self.pause[0] <= g.season <= self.pause[1]
        while self.expand and not paused and self.plan:
            what = self.plan[0]
            if not self.can(g, what):
                self.plan.pop(0)
                continue
            cost = self.COST[what](g)
            keep = self.reserve + sum(g.costs()) + TANKS[g.tank] * FUEL_BUY      # the season's bill and a tank of fuel
            if g.cash + max(0, min(self.max_debt, g.L["credit"]) - g.debt) < cost + keep:
                break
            while g.cash < cost and g.debt + 500 <= g.L["credit"]:
                g.borrow(500)
                done.append("borrow")
            if g.cash < cost:                   # the bank will lend no more
                break
            self.DO[what](g)
            done.append(what)
            self.plan.pop(0)
        while g.cash > 2500 and g.debt and (paused or not self.plan or not self.expand):
            g.repay(500)
            done.append("repay")
        return done

    def target(self, g):
        """The place he should walk to, or None."""
        best = None
        for i in range(g.places):
            if g.plane[i] == NO_PLANE:
                continue
            w = g.want[i]
            can = (w & WANT_MEND and self.mends and g.parts) or (
                not w & WANT_MEND and w & WANT_FUEL and g.fuel >= PLANES[g.plane[i]][3]
                and not (g.hand and g.wait[i] > STAY - HAND_TICKS - 8))
            if can and (best is None or g.wait[i] < g.wait[best]):
                best = i
        return best

    def act(self, g):
        if g.tick == 5 and g.week % 2 == 0:
            self.books(g)
        return self.move(g)

    def move(self, g):
        if g.busy or not self.fires:
            return NONE, False
        t = self.target(g)
        if g.side == RUNWAY:
            if g.work_here() == "mow" and (t is None or g.rough >= ROUGH_MAX - 30) and g.rough >= MOW // 2:
                return NONE, True
            return DOWN, False
        if t is None:
            if self.mows and self.walks and g.runway < 2 and g.rough >= self.mow_at:
                return UP, False
            return NONE, False
        if g.place_here() == t:
            return (NONE, True) if g.work_here() else (NONE, False)
        if not self.walks:
            return NONE, False
        return (RIGHT if t > g.place_here() else LEFT), False


def play(bot, seed=1, level=1):
    g = Field(seed, level)
    while not g.over:
        g.step(*bot.act(g))
    return g


class Pages:
    """The shed's page, the list of things to build and the books, as the
    cartridge has them: which line the bar is on, and the buttons that move it.
    `keys` is what was pressed: U, D, L, R and F for fire."""
    KINDS = ["place", "hangar", "tank", "runway"]

    def __init__(self):
        self.keys, self.menu, self.sel, self.kind = "", "shed", 0, 0

    def fire(self, line):
        self.keys += ("D" if line > self.sel else "U") * abs(line - self.sel) + "F"
        self.sel = line

    def shed(self):
        if self.menu != "shed":
            self.fire(2)                    # go back, on the list and in the books
            self.menu, self.sel = "shed", 0

    def do(self, op):
        if op in ("fuel", "parts", "hand"):
            self.shed()
            self.fire(("fuel", "parts", "hand").index(op))
        elif op in self.KINDS:
            if self.menu != "list":
                self.shed()
                self.fire(3)
                self.menu, self.sel, self.kind = "list", 0, 0
            while self.KINDS[self.kind] != op:
                self.keys += "R"
                self.kind = (self.kind + 1) % 4
            self.fire(0)
        else:
            if self.menu != "books":
                self.shed()
                self.fire(4)
                self.menu, self.sel = "books", 0
            if op == "sell":
                self.fire(3)
                self.keys += "F"            # chosen twice; the page then shuts itself
            else:
                self.fire(("borrow", "repay").index(op))

    def close(self):
        self.shed()
        self.fire(5)
        return self.keys


class Walker(Keeper):
    """A keeper for the cartridge: he does the books on the shed's page, which
    opens on a new press of the button where there is no work."""

    def __init__(self, **kw):
        super().__init__(**kw)
        self.due = False

    def act(self, g):
        if g.tick == 5 and g.week % 2 == 0:
            self.due = True
        return self.move(g)

    def visit(self, g):
        """Called when the page can open. Does the books on the rules and
        returns the buttons pressed, or "" if there was nothing to do."""
        if not self.due:
            return ""
        self.due = False
        done = self.books(g)
        if not done:
            return ""
        p = Pages()
        for op in done:
            p.do(op)
        return p.keys if g.over else p.close()


class Fidget(Walker):
    """A walker who also hires the hand, gives him notice and asks him back, over and over, and
    sometimes pays the bank until the till cannot hire him. For holding the cartridge to the wage."""

    def __init__(self, seed=1, **kw):
        super().__init__(**kw)
        self.rnd, self.hired, self.refused, self.notices, self.kept = random.Random(seed), 0, 0, 0, 0

    def books(self, g):
        hand, self.hand_from = self.hand_from, 99 if g.hand != HIRED else 0      # leave the hand to the lines below
        done = super().books(g)
        self.hand_from = hand
        if g.over:
            return done
        if self.rnd.random() < .15 and g.debt:
            while g.cash >= HAND_WAGE and g.debt:
                g.repay(500)
                done.append("repay")
        for _ in range(self.rnd.choice((0, 0, 1, 1, 2, 3))):
            was = g.hand
            if g.set_hand(was != HIRED):
                self.hired += was == NO_HAND
                self.notices += was == HIRED
                self.kept += was == LEAVING
            else:
                self.refused += 1
            done.append("hand")                 # he presses, whether or not the till can pay
        return done
