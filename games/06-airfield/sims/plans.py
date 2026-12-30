"""Many plans played against the airfield's rules, to see whether one of them beats the game.

    python3 -B plans.py                          every plan, on normal
    python3 -B plans.py -l 0,1,2 -n 12           on every level, twelve games each
    python3 -B plans.py -p "careful/no hand"     only these plans
    python3 -B plans.py hunt [-l 1] [-n 200]     plans made up at random; the best ten are
                                                 played again on seeds they were not picked from

For each plan: how many games stayed open, what the middle and the worst of those were
worth, the middle rank (0 IN THE RED to 4 AIRPORT), and what was built. The rules in
field_model.py are only used, never changed. One process, about a tenth of a second a game.

The player here is stricter than the one in bots.py. He can open the shed only as the
cartridge lets him: on a new press of the button, with no job in hand and no work where he
stands, and it costs him the tick. Everything he does there is one of the cartridge's lines.
"""
import random, statistics as st, sys, time
from bots import *

P, H, T, R = "place", "hangar", "tank", "runway"
P4 = [P] * 4


class Plan(Keeper):
    """build: what to build, in order. stop, resume: no building from the one season to the other.
    debt: borrows for building up to this. keep: seasons of bills held in the till before building.
    hand: hires him at this many places. months: only in these seasons of the year. dodge: gives him
    notice in the last days of each season, before wages are paid, and hires him again after. fuel_at, parts_at: orders when the tank is at this
    share, or the boxes at this number. sell_at, sell_worth: gives up the lease then. shuffle: pays
    the bank all he can just before the season ends and borrows it back after. rest: from this season
    he only stands there. slow: how often he stops to think."""

    def __init__(self, build=PLAN, stop=18, resume=99, debt=6000, keep=1.0, hand=3, dodge=False, hand_until=99,
                 fuel_at=.5, parts_at=1, mow_at=80, mows=True, mends=True, orders=True, sell_at=None,
                 sell_worth=None, shuffle=False, repays=True, rest=99, slow=0.0, months=(0, 1, 2, 3), flicker=False, seed=1):
        super().__init__(mows=mows, mends=mends, orders=orders, plan=build, mow_at=mow_at)
        self.stop, self.resume, self.debt, self.keep, self.hand, self.dodge = stop, resume, debt, keep, hand, dodge
        self.hand_until, self.fuel_at, self.parts_at, self.sell_when, self.sell_worth = hand_until, fuel_at, parts_at, sell_at, sell_worth
        self.shuffle, self.repays, self.rest, self.slow, self.months, self.flicker = shuffle, repays, rest, slow, months, flicker
        self.rnd, self.wait, self.visited, self.pressed, self.back = random.Random(seed), 0, None, False, 0

    # ---- the shed
    def ending(self, g):                        # the last half-week of the season
        return g.week == WEEKS - 1 and g.tick >= 24

    def when(self, g):
        """The visit that is due: one every two weeks, and one just before the season ends if he has a trick to do then."""
        if (self.dodge or self.shuffle) and g.week == WEEKS - 1:
            return (g.season, "end") if g.tick >= 24 else self.visited
        return (g.season, g.week // 2) if g.tick >= 5 or g.week == 0 else self.visited

    def wants_hand(self, g, season):
        return g.places >= self.hand and season < self.hand_until and season % 4 in self.months

    def raise_cash(self, g, need, limit):
        while g.cash < need and g.debt + 500 <= min(limit, g.L["credit"]):
            g.borrow(500)

    def books(self, g):
        if (self.sell_when is not None and g.season >= self.sell_when) or (
                self.sell_worth is not None and g.worth() >= self.sell_worth):
            return g.sell_up()
        if self.ending(g) and (self.dodge or self.shuffle):
            if self.dodge:
                g.set_hand(False)
            if self.shuffle:
                before = g.debt
                while g.debt and g.cash >= 500 + sum(g.costs()):
                    g.repay(500)
                self.back = before - g.debt
            return
        if self.back:                           # borrow back what was lent to the bank for a night
            for _ in range(-(-self.back // 500)):
                g.borrow(500)
            self.back = 0
        left = (SEASONS - 1 - g.season) * WEEKS + WEEKS - g.week
        if self.orders and left > 3:
            if g.fuel <= TANKS[g.tank] * self.fuel_at and not g.fuel_due:
                self.raise_cash(g, (TANKS[g.tank] - g.fuel) * FUEL_BUY, 99999)
                g.order_fuel()
            if self.mends and g.parts <= self.parts_at and not g.parts_due and g.cash >= PARTS_COST + 100:
                g.order_parts()
        if self.wants_hand(g, g.season) and g.hand == NO_HAND:
            self.raise_cash(g, HAND_WAGE, 99999)
            g.set_hand(True)
        if self.flicker:
            for _ in range(3):                  # must cost nothing and gain nothing
                g.set_hand(False)
                g.set_hand(True)
        if g.hand != NO_HAND:                   # notice in good time: his wage for the next season goes out as this one ends
            g.set_hand(self.wants_hand(g, g.season + 1))
        building = not self.stop <= g.season < self.resume
        while building and self.plan:
            what = self.plan[0]
            if self.can(g, what):
                cost = self.COST[what](g)
                need = cost + self.keep * sum(g.costs()) + TANKS[g.tank] * FUEL_BUY
                if g.cash + max(0, min(self.debt, g.L["credit"]) - g.debt) // 500 * 500 < need:
                    break
                self.raise_cash(g, cost, self.debt)
                if g.cash < cost:
                    break
                self.DO[what](g)
            self.plan.pop(0)
        while self.repays and g.debt and g.cash > 1500 + sum(g.costs()) and not (building and self.plan):
            g.repay(500)

    # ---- the field
    def act(self, g):
        if g.season >= self.rest:
            return NONE, False
        due = self.when(g)
        if due != self.visited and not g.busy and not self.pressed and not g.work_here():
            self.visited = due
            self.pressed = True
            self.books(g)
            return NONE, False                  # the press that opened the page; the stick is at rest
        self.pressed = False
        if self.wait:
            self.wait -= 1
            return NONE, False
        if self.slow and not g.busy and self.rnd.random() < self.slow:
            self.wait = self.rnd.randint(3, 20)
            return NONE, False
        a = self.move(g)
        self.pressed = a[1]
        return a


GRASS6 = P4 + [T]                               # six places and a middling tank on the first runway
PLANS = {
    # what the manual advises, and the same with one thing left out or done otherwise
    "careful": dict(),
    "careful, slow": dict(slow=.1),
    "careful, very slow": dict(slow=.25),
    "never mows": dict(mows=False),
    "never mends": dict(mends=False),
    "no hand": dict(hand=99),
    "hand let go in 1951": dict(hand_until=20),
    "one box of parts at most": dict(parts_at=0),
    "stops building in 1948": dict(stop=11),
    "builds in the lean years": dict(stop=99),
    "stands idle from 1951": dict(rest=20),
    # one thing and nothing else
    "builds nothing": dict(build=[]),
    "only places": dict(build=P4),
    "only two places": dict(build=[P, P]),
    "only hangars": dict(build=[H, H]),
    "only tanks": dict(build=[T, T]),
    "only the runway": dict(build=[R, R]),
    # orders of building
    "places, tank": dict(build=GRASS6),
    "places, tank, long grass": dict(build=GRASS6 + [R]),
    "places, both tanks, long grass": dict(build=GRASS6 + [R, T]),
    "places, tank, hangars, no runway": dict(build=GRASS6 + [H] * 6),
    "places, long grass, 2 hangars": dict(build=GRASS6 + [R, H, H]),
    "places, long grass, no tank": dict(build=P4 + [R], fuel_at=.9),
    "places, tank, long grass, tops up": dict(build=GRASS6 + [R], fuel_at=.9),
    "the same, then paved": dict(build=GRASS6 + [R, R], fuel_at=.9, debt=11000),
    # money
    "no new loan": dict(debt=0),
    "all the loan at once": dict(debt=11500, keep=0),
    "never repays": dict(repays=False),
    "sells at the end of 1950": dict(sell_at=19),
    "sells at $18,000": dict(sell_worth=18000),
    # loopholes
    "hand sent off on pay day": dict(dodge=True),
    "places, tank, long grass, pay day": dict(build=GRASS6 + [R], dodge=True),
    "the same, sold at $18,000": dict(build=GRASS6 + [R], dodge=True, fuel_at=.9, sell_worth=18000),
    "two more places, pay day": dict(build=[P, P], dodge=True, fuel_at=.9),
    "paved, pay day": dict(build=GRASS6 + [R, R], fuel_at=.9, debt=11000, dodge=True),
    "hand on and off all season": dict(build=GRASS6 + [R], fuel_at=.9, flicker=True),
    "hand not in winter": dict(build=GRASS6 + [R], fuel_at=.9, months=(0, 1, 2)),
    "hand in summer only": dict(build=GRASS6 + [R], fuel_at=.9, months=(1,)),
    "repays for one night": dict(shuffle=True, repays=False),
}
MENU = dict(                                    # what the hunt picks from
    stop=[7, 11, 14, 16, 18, 20, 24, 99], resume=[28, 32, 99, 99, 99], debt=[0, 3000, 4500, 6000, 8000, 10000, 11500],
    keep=[0, .5, 1, 1.5, 2], hand=[2, 3, 4, 5, 6, 99], dodge=[False, False, True], months=[(0, 1, 2, 3)] * 3 + [(0, 1, 2), (1, 2), (1,)], hand_until=[20, 24, 99, 99, 99],
    fuel_at=[.25, .5, .75, .9], parts_at=[0, 1, 2, 4], mow_at=[40, 60, 80, 110, 140],
    shuffle=[False, False, True], repays=[True, True, True, False], sell_at=[None] * 9 + [19])


def made_up(rnd):
    p = {k: rnd.choice(v) for k, v in MENU.items()}
    b = [P] * rnd.randint(0, 4) + [H] * rnd.choice([0, 0, 1, 2, 4, 6]) + [T] * rnd.randint(0, 2) + [R] * rnd.choice([0, 1, 1, 2])
    rnd.shuffle(b)
    if rnd.random() < .6:                       # most of them put places first
        b.sort(key=lambda x: x != P)
    return dict(p, build=b)


def seed_of(n):
    """Seeds spread over the generator's round. 1, 2, 4, 8... are the same numbers a step apart."""
    return (n * 40503 + 12345) & 0xFFFF or 1


def game(plan, n, level):
    p, g = Plan(**dict(plan, seed=n)), Field(seed_of(n), level)
    while not g.over:
        g.step(*p.act(g))
    return g


def summary(games):
    lived = [g for g in games if g.over != "closed"]
    if not lived:
        d = sorted(g.season for g in games)
        return f"open  0/{len(games)}  closed about {FIRST_YEAR + d[len(d) // 2] // 4}"
    w = [g.worth() for g in lived]
    m = lambda f: sum(map(f, games)) / len(games)
    return (f"open {len(lived):2}/{len(games)} worth {st.median(w):6.0f} (worst {min(w):6}, best {max(w):6}) rank {st.median(g.rank() for g in lived):3.1f}"
            f"  served {m(lambda g: g.served):4.0f} lost {m(lambda g: g.lost):3.0f} name {m(lambda g: g.name):3.0f}"
            f"  P{m(lambda g: g.places):.1f} H{m(lambda g: g.hangars):.1f} T{m(lambda g: g.tank):.1f} R{m(lambda g: g.runway):.1f}")


def score(games):                               # a closed field counts as the whole credit limit lost
    return st.median(-g.L["credit"] if g.over == "closed" else g.worth() for g in games)


def hunt(level, many, start=1):
    rnd = random.Random(start)
    plans = [made_up(rnd) for _ in range(many)]
    first = sorted(plans, key=lambda p: -score([game(p, n, level) for n in range(101, 104)]))
    print(f"hunt, {LEVEL_NAMES[level]}: {many} made-up plans, 3 games each; the best ten again, 12 new games")
    for p in first[:10]:
        print(summary([game(p, n, level) for n in range(201, 213)]))
        print("     ", "".join(x[0].upper() for x in p["build"]) or "builds nothing", {k: v for k, v in p.items() if k != "build"}, flush=True)


if __name__ == "__main__":
    a = sys.argv[1:]
    opt = lambda f, d: a[a.index(f) + 1] if f in a else d
    levels = [int(x) for x in opt("-l", "1").split(",")]
    t = time.time()
    if a[:1] == ["hunt"]:
        for l in levels:
            hunt(l, int(opt("-n", 200)), int(opt("-s", 1)))
    else:
        for l in levels:
            print("==", LEVEL_NAMES[l])
            for name in opt("-p", None).split("/") if "-p" in a else PLANS:
                print(f"{name:34}", summary([game(PLANS[name], n, l) for n in range(1, int(opt("-n", 12)) + 1)]), flush=True)
    print(f"{time.time() - t:.0f}s")
