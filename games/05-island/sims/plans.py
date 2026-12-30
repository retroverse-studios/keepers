"""Many plans played against the island's rules, to see whether one of them beats the game.

    python3 -B plans.py                         every plan, on normal
    python3 -B plans.py -l 0,1,2 -n 12          on every level, twelve games each
    python3 -B plans.py -p "intended/tax on the eve"        only these plans
    python3 -B plans.py hunt [-l 1] [-from 0] [-n 200]      plans made up at random, the best played again

    python3 -B plans.py -before ...              with the numbers up to 30 December 2026

Every player here works as a person must on the cartridge: he walks, does one job
at a time, opens a page only on a fresh press where no work is waiting, hires and
sells on the square itself, borrows and repays $500 at a time, and stops to think
now and then. Nothing here changes the rules. -from picks which of the made-up
plans to start at, so that a long hunt can be done in pieces.
"""
import random
import statistics as st
import sys
import time
from bots import *

BAD_YEARS = (22, 35)                            # autumn 1725 to the end of 1728
CENTRE = 15


class Plan(Walker):
    """script   the squares and order of bots.PLAN, instead of the settings that follow
    farms, boats, houses, shops, walls, clinics     the most of each he will have
    feed     he builds food while it makes less than this many times what is eaten
    first    "homes" or "shops": which he pays for first when both are wanted
    tax      0 to 3; "mood", as the manual says; "clinic": fair, and high while a clinic stands;
             or ("eve", week, before, after): asks for one rate until that week of each season, then another;
             or ("turns", rates): the rates by turns, a season each;
             or ("band", up, down, low): high at a mood of up or more, the low rate under down, fair between;
             or ("food", up, down, low): the same, and never high while the stores hold under six weeks' food;
             or ("from", season, 2, after): by the mood until that season, then one rate for good
    hire     hired hands or none.  mend: "all", "none", or "no houses"
    debt     he builds on credit up to this.  keep: what stays in the till.  repays: or never
    pause    builds only food in these seasons.  last: builds nothing after this season
    drop     from this many people he sells the houses.  resign: in this season
    sell_in  in this season he sells everything but the farms and boats
    letgo    from this week of each season he lets the hands go, and hires them again after pay day.  only: the kinds that get a hand
    without  kinds left out of the script.  gather: False, he leaves that to the hands.  stops: he puts his feet up in this season
    dawdle   the chance, each time his hands are free, that he stands still a while"""

    def __init__(self, seed=1, script=False, farms=20, boats=4, houses=7, shops=9, walls=0, clinics=0, feed=1.2,
                 first="homes", tax="mood", hire=True, mend="all", debt=6000, keep=300, repays=True, pause=BAD_YEARS,
                 last=36, drop=None, resign=None, sell_in=None, dawdle=.03, gather=True, without=(), stops=99,
                 letgo=None, only=(FARM, BOAT, WORKSHOP)):
        super().__init__(tax=tax if isinstance(tax, int) else 2, tax_plan="mood" if tax == "mood" else None,
                         hands=hire, max_debt=debt, reserve=keep, pause=pause, resign_at=resign,
                         plan=[(s, k) for s, k in PLAN if k not in without])
        self.stops, self.letgo, self.only = stops, letgo, only
        self.script, self.cap = script, [farms, boats, houses, shops, walls, clinics]
        self.feed, self.first, self.eve = feed, first, tax if isinstance(tax, tuple) else None
        self.mend, self.repays, self.last, self.drop, self.dropped = mend, repays, last, drop, False
        self.by_clinic = tax == "clinic"
        self.sell_in, self.dawdle, self.gather = sell_in, dawdle, gather
        self.rnd, self.rest, self.keys = random.Random(seed), 0, 0

    def set_rate(self, g):
        if self.eve and self.eve[0] == "from":
            _, season, before, after = self.eve
            if g.season >= season:
                self.tax = after
            else:
                self.tax_plan, self.tax = "mood", self.tax if self.tax_plan else before
                super().set_rate(g)
        elif self.eve and self.eve[0] == "turns":
            self.tax = self.eve[1][(g.season + 1) % len(self.eve[1])]
        elif self.eve and self.eve[0] == "band":
            _, up, down, low = self.eve
            self.tax = 3 if g.mood >= up else low if g.mood < down else 2
        elif self.eve and self.eve[0] == "food":
            _, up, down, low = self.eve
            weeks = g.food / max(1, g.people / 4)
            self.tax = 3 if g.mood >= up and weeks > 6 else low if g.mood < down or (weeks < 3 and g.mood < 75) else 2
        elif self.eve:
            _, week, before, after = self.eve
            self.tax = after if g.week >= week else before
        elif self.by_clinic:
            self.tax = 3 if g.count(CLINIC) and g.mood >= 40 else 2
        else:
            super().set_rate(g)

    def can_fund(self, g, cost):
        """With his own settings he leaves $1,000 of credit for a bad season, unless he is told to use it all."""
        spare = 0 if self.script or self.max_debt >= 12000 else 1000
        return g.cash + max(0, min(self.max_debt, g.L["credit"] - spare) - g.debt) >= cost + self.reserve

    # ---- what he wants
    def square(self, g, kind):
        free = [s for s in range(SQUARES) if g.kind[s] == NO_KIND and g.fits(s, kind)]
        return min(free, key=lambda s: (dist(s, CENTRE), s)) if free else None

    def wants(self, g):
        if g.season > self.last or (self.sell_in is not None and g.season >= self.sell_in):
            return None
        if self.script:
            return super().wants(g)
        have = [g.kind.count(k) for k in range(6)]
        ok = [have[k] < self.cap[k] and g.on_sale(k) and self.square(g, k) is not None for k in range(6)]
        order = []
        if 3 * have[FARM] + 2 * have[BOAT] < self.feed * (g.people + 6) / 4 and g.food < 300:
            order += [k for k in ((BOAT, FARM) if have[BOAT] * 2 < have[FARM] + 1 else (FARM, BOAT)) if ok[k]][:1]
        if not (self.pause and self.pause[0] <= g.season <= self.pause[1]):
            homes = [HOUSES] if ok[HOUSES] and g.people >= g.room() - 4 and not self.dropped else []
            shops = [WORKSHOP] if ok[WORKSHOP] else []
            extras = [k for k in (CLINIC, WALL) if ok[k]] if have[WORKSHOP] >= min(2, self.cap[WORKSHOP]) else []
            order += homes + extras + shops if self.first == "homes" else shops + homes + extras
        return (self.square(g, order[0]), order[0]) if order else None

    def sells(self, g, sq):
        k = g.kind[sq]
        if k == NO_KIND or g.broken[sq]:
            return False
        if self.drop and g.people >= self.drop:
            self.dropped = True
        return (self.dropped and k == HOUSES) or (self.sell_in is not None and g.season >= self.sell_in and k not in (FARM, BOAT))

    def lets_go(self, g, sq):
        return self.letgo is not None and g.week >= self.letgo and g.hand[sq]

    def wants_hand(self, g, sq):
        if (self.letgo is not None and g.week >= self.letgo) or g.kind[sq] not in self.only:
            return False
        return super().wants_hand(g, sq)

    def mends_it(self, g, sq):
        return self.mend == "all" or (self.mend == "no houses" and g.kind[sq] != HOUSES)

    # ---- the pages, at the square where he stands
    def books_due(self, g):
        self.set_rate(g)
        if g.next_tax != self.tax or (self.resign_at is not None and g.season >= self.resign_at):
            return True
        return self.repays and g.cash > 2000 and g.debt > 0 and not self.wants(g)

    def visit(self, g):
        p, sq = Pages(g, g.sq), g.sq
        if self.resign_at is not None and g.season >= self.resign_at:
            p.resign()
            return p.leave()
        if self.sells(g, sq):
            p.pull_down()
        want = self.wants(g)
        if want and want[0] == sq and self.can_fund(g, KINDS_TABLE[want[1]][2]):
            p.kind = p.next_kind(5)
            while g.cash < KINDS_TABLE[want[1]][2]:
                p.borrow()
            p.close_books()
            p.build(want[1])
            if want[1] in (FARM, BOAT):
                self.fed_at = self.now(g)
        if self.wants_hand(g, sq) or self.lets_go(g, sq):
            p.hand()
        if self.books_due(g):
            while g.next_tax != self.tax:
                p.tax()
            while self.repays and g.cash > 2000 and g.debt and not self.wants(g):
                p.repay()
        return p.leave() if p.keys else ""

    # ---- his legs
    def act(self, g):
        if g.season >= self.stops:
            return NONE, False
        if self.rest:
            self.rest -= 1
            return NONE, False
        if self.rnd.random() < self.dawdle:
            self.rest = self.rnd.randint(3, 20)
            return NONE, False
        what = g.work_here()
        if (what == "gather" and self.gather) or (what == "mend" and self.mends_it(g, g.sq)):
            return NONE, True
        work, errands = [], []
        want = self.wants(g)
        if want and self.can_fund(g, KINDS_TABLE[want[1]][2]):
            errands.append(want[0])
        for sq in range(SQUARES):
            k = g.kind[sq]
            if k == NO_KIND:
                continue
            if g.broken[sq]:
                if self.mends_it(g, sq):
                    work.append(sq)
            elif self.gather and KINDS_TABLE[k][4] and g.grow[sq] >= READY and not (g.hand[sq] and g.mood >= RESTLESS):
                work.append(sq)
            elif self.wants_hand(g, sq) or self.lets_go(g, sq) or self.sells(g, sq):
                errands.append(sq)
        go = work or errands
        if not go and self.books_due(g) and what:       # no page opens here: step to where one does
            go = [s for s in range(SQUARES) if g.kind[s] == NO_KIND]
        if not go:
            return NONE, False
        to = min(go, key=lambda s: dist(g.sq, s))
        r, c, tr, tc = *divmod(g.sq, COLS), *divmod(to, COLS)
        if c != tc:
            return (RIGHT if tc > c else LEFT), False
        return (NONE if r == tr else DOWN if tr > r else UP), False


def game(settings, seed, level):
    """One game, with the buttons as tools/compare.py gives them to the cartridge."""
    g, bot, held, first = Island(seed, level), Plan(seed=seed, **settings), True, True
    while not g.over:
        if g.busy:
            held = False
            g.step()
            continue
        keys = "" if held or bot.rest or g.season >= bot.stops or g.work_here() is not None else bot.visit(g)
        if g.over:
            break
        stick, fire = (NONE, False) if keys or first else bot.act(g)
        held, first = bool(keys) or fire or first, False
        bot.keys += len(keys)
        g.step(stick, fire)
    g.bot = bot
    return g


EVE = ("eve", 12, 0, 3)
PLANS = {
    "intended": dict(script=True),                                      # bots.py's careful player, tax by the mood as in the manual
    "intended, fair tax": dict(script=True, tax=2),
    "intended, no hands": dict(script=True, hire=False),
    "intended, never mends": dict(script=True, mend="none"),
    "intended, leaves houses broken": dict(script=True, mend="no houses"),
    "intended, all the loan": dict(script=True, debt=99999),
    "intended, no loan": dict(script=True, debt=0),
    "intended, builds in bad years": dict(script=True, pause=None),
    "intended, resigns at 1725's end": dict(script=True, resign=23),
    "intended, slow": dict(script=True, dawdle=.25),
    "does nothing": dict(farms=0, boats=0, houses=0, shops=0, hire=False, gather=False, mend="none", repays=False),
    "builds nothing": dict(farms=0, boats=0, houses=0, shops=0),
    "tax on the eve": dict(script=True, tax=EVE),
    "tax from mid-season": dict(script=True, tax=("eve", 6, 0, 3)),
    "low, then high on the eve": dict(script=True, tax=("eve", 12, 1, 3)),
    "high tax for ever": dict(script=True, tax=3),
    "none and high by turns": dict(script=True, tax=("turns", (0, 3))),
    "low and high by turns": dict(script=True, tax=("turns", (1, 3))),
    "fair and high by turns": dict(script=True, tax=("turns", (2, 3))),
    "high two seasons in three": dict(script=True, tax=("turns", (3, 3, 0))),
    "high three seasons in four": dict(script=True, tax=("turns", (3, 3, 3, 0))),
    "high at a mood of 60": dict(script=True, tax=("band", 60, 35, 1)),
    "high at a mood of 90": dict(script=True, tax=("band", 90, 60, 1)),
    "high at 60, none at 35": dict(script=True, tax=("band", 60, 35, 0)),
    "by the mood and the stores": dict(script=True, tax=("food", 80, 50, 1)),
    "the same, no walls": dict(script=True, tax=("food", 80, 50, 1), without=(WALL,)),
    "the same, slow": dict(script=True, tax=("food", 80, 50, 1), dawdle=.25),
    "hands let go in week 10": dict(script=True, letgo=10),
    "hands let go in week 12": dict(script=True, letgo=12),
    "hands for the shops only": dict(script=True, only=(WORKSHOP,)),
    "shops first, hands let go": dict(first="shops", letgo=10),
    "all the loan on shops": dict(farms=4, boats=6, houses=8, shops=16, feed=.8, tax=("band", 60, 35, 1), debt=12000, keep=1000, last=30, drop=76, only=(FARM, BOAT)),
    "shops on credit, 36 people": dict(first="shops", farms=20, boats=2, houses=8, shops=16, feed=.8, debt=12000, keep=1000, last=30, drop=50, letgo=12, only=(FARM, BOAT)),
    "a clinic, then high tax": dict(tax="clinic", clinics=1),
    "no tax at all, shops first": dict(tax=0, first="shops"),
    "low tax for ever, shops first": dict(tax=1, first="shops"),
    "homes, food, shops": dict(),
    "shops first": dict(first="shops"),
    "shops first, boats for food": dict(first="shops", farms=2, boats=10, houses=7, shops=11),
    "homes first, boats for food": dict(farms=2, boats=10, houses=7, shops=11),
    "shops everywhere, few homes": dict(first="shops", houses=1, shops=20),
    "shops only, no food": dict(first="shops", farms=0, boats=0, houses=0, shops=20),
    "no shops": dict(shops=0, houses=9),
    "food only": dict(shops=0, houses=0, feed=9),
    "only farms": dict(boats=0),
    "only boats": dict(farms=0, boats=10),
    "a clinic": dict(clinics=1),
    "four walls": dict(walls=4),
    "ten walls, farms": dict(boats=0, walls=10),
    "sells the houses at 75": dict(drop=76, shops=20),
    "eve tax, sells houses at 75": dict(drop=76, shops=20, tax=EVE),
    "eve tax, no hands, all shops": dict(shops=20, tax=EVE, hire=False),
    "hands do it all, he only mends": dict(gather=False),
    "slow, no hands": dict(hire=False, dawdle=.25),
    "very slow": dict(dawdle=.6),
    "sells up in 1729": dict(sell_in=39),
    "intended, no walls": dict(script=True, without=(WALL,)),
    "intended, no clinic": dict(script=True, without=(CLINIC,)),
    "intended, no walls or clinic": dict(script=True, without=(WALL, CLINIC)),
    "intended, no boats": dict(script=True, without=(BOAT,)),
    "intended, no farms": dict(script=True, without=(FARM,)),
    "intended, no shops": dict(script=True, without=(WORKSHOP,)),
    "intended, stops work in 1728": dict(script=True, stops=32),
    "homes and boats, no tax from 1725": dict(farms=2, boats=10, houses=7, shops=11, tax=("from", 20, 2, 0)),
    "homes and boats, tax on the eve": dict(farms=2, boats=10, houses=7, shops=11, tax=EVE),
    "homes and boats, tax from mid-season": dict(farms=2, boats=10, houses=7, shops=11, tax=("eve", 6, 0, 3)),
    "homes and boats, eve, slow": dict(farms=2, boats=10, houses=7, shops=11, tax=EVE, dawdle=.25),
    "homes and boats, slow": dict(farms=2, boats=10, houses=7, shops=11, dawdle=.25),
}


def line(games):
    n = len(games)
    kept = [g for g in games if g.over in ("survived", "resigned")]
    out = f"{len(kept):2}/{n}"
    if kept:
        out += f" ${st.median(g.worth() for g in kept):7.0f} {st.median(g.people for g in kept):3.0f}p rank {sum(g.rank() for g in kept) / len(kept):.1f}"
        out += f" top {sum(g.rank() == 4 for g in kept):2} mood {st.median(g.mood for g in kept):2.0f}"
        out += "  has " + " ".join(f"{sum(g.kind.count(k) for g in kept) / len(kept):.0f}" for k in range(6))
    gone = [g for g in games if g not in kept]
    if gone:
        out += f"  gone {FIRST_YEAR + int(st.median(g.season for g in gone)) // 4} ({', '.join(sorted({g.over for g in gone}))})"
    return out


def made_up(i):
    """Plan number i of the hunt: always the same one for the same number."""
    r = random.Random(1720 + i)
    return dict(farms=r.choice([0, 2, 4, 6, 8, 12, 20]), boats=r.choice([0, 2, 4, 6, 10]), houses=r.choice([0, 1, 3, 5, 6, 7, 8, 9]),
                shops=r.choice([0, 3, 6, 9, 12, 20]), walls=r.choice([0, 0, 0, 2, 5]), clinics=r.choice([0, 0, 1, 2]),
                feed=r.choice([.6, .8, 1, 1.2, 1.5, 2]), first=r.choice(["homes", "shops"]),
                tax=r.choice([1, 2, 3, "mood", "mood", "mood", ("turns", (3, 0)), ("turns", (3, 3, 1)), ("band", 60, 35, 0)]), hire=r.random() < .7,
                mend=r.choice(["all", "all", "no houses"]), debt=r.choice([0, 3000, 6000, 9000, 12000]), keep=r.choice([0, 300, 1000]),
                repays=r.random() < .7, pause=r.choice([None, BAD_YEARS, (24, 31)]), last=r.choice([24, 30, 33, 36, 39]),
                drop=r.choice([None, None, None, 50, 76]), dawdle=.03)


def score(games):                               # worth, but only as far as the people and the lasting go with it
    return (sum(g.rank() if g.rank() < 5 else -1 for g in games) / len(games), st.median(g.worth() for g in games))


# The numbers up to 30 December 2026, for `-before`. The tax and the wages keep their new rules.
def before():
    KINDS_TABLE[HOUSES] = ("HOUSES", 0, 1000, 0, 0, 0, 0, 50)
    KINDS_TABLE[WORKSHOP] = ("WORKSHOP", 1, 2000, 0, 2, 250, 100, 100)
    KINDS_TABLE[WALL] = ("SEA WALL", 1, 1200, 1, 0, 0, 0, 100)
    LEVELS[2]["credit"] = 6000


if __name__ == "__main__":
    a = sys.argv[1:]
    if "-before" in a:
        before()
    opt = lambda f, d: a[a.index(f) + 1] if f in a else d
    levels, t = [int(c) for c in opt("-l", "1").split(",")], time.time()
    if a and a[0] == "hunt":
        start, n = int(opt("-from", 0)), int(opt("-n", 200))
        for l in levels:
            tried = sorted(((score([game(made_up(i), s, l) for s in (1, 2)]), i) for i in range(start, start + n)), reverse=True)
            print(f"{LEVEL_NAMES[l]}: plans {start} to {start + n - 1}, two games each. The best, on 12 seeds they were not picked on:")
            for (rank, worth), i in tried[:4]:
                print(f"#{i:3} (picked on rank {rank:.1f}, ${worth:.0f})  {line([game(made_up(i), s, l) for s in range(101, 113)])}")
                print("     ", ", ".join(f"{k}={v}" for k, v in made_up(i).items() if k != "dawdle"))
    else:
        names, n = [p for p in opt("-p", "/".join(PLANS)).split("/")], int(opt("-n", 6))
        print("still in place, median worth, median people, average rank (4 is FREE PORT), and what stands at the end: farms boats houses shops walls clinics")
        for l in levels:
            print(f"== {LEVEL_NAMES[l]}")
            for p in names:
                print(f"{p:32} {line([game(PLANS[p], s, l) for s in range(1, n + 1)])}", flush=True)
    print(f"{time.time() - t:.0f}s")
