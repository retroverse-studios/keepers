"""Many plans played against the rules, to see whether one of them beats the game.

    python3 -B plans.py                            every plan, on normal
    python3 -B plans.py -l 0,1,2 -n 12             on every level, twelve games each
    python3 -B plans.py -p "careful/mine only"     only these plans
    python3 -B plans.py -c "none/town coal 60"     with a change to the rules, made in memory: see CHANGES
    python3 -B plans.py hunt                       200 plans made up at random, the best played again on fresh seeds
    python3 -B plans.py growers                    the same, with sensible plans of two tracks or more
    python3 -B plans.py hunt -r 0,100              only these of the 200 (add -b 8 to replay the best 8)

For each plan: how many of its games were still open at the end of 1899, the
median worth with a closed line counted as closed (-), the lowest and highest,
the ranks, the badges, and the tracks, engines and debt it had. One process
only. line_model.py is not touched.

Every player here works on Cart, which is the model with a referee: the office
opens only at a platform end with nothing in hand, costs a tick, borrows and
repays by the $500, and buys, sells, services, loads and opens only for the
track he stands at. A player that breaks one of those stops the program.
"""
import random, statistics as st, sys, time
from bots import Master
from line_model import *


class Cart(Line):
    """The rules, and a referee for what the cartridge lets a person do."""

    def __init__(self, seed, level):
        super().__init__(seed, level)
        self.visited, self.visits, self.bought, self.n_broke, self.turns, self.idle = False, 0, [0] * 3, 0, 0, 0
        self.lent = 0                    # the most ever owed
        self.sales = {}

    def worth(self):
        return super().worth() - (sum(OPEN_COST[t] // 2 for t in range(TRACKS) if self.open[t]) if HALF[0] else 0)

    def office(self, t=None):
        assert not self.busy and self.x == 0, "the office is at the platform end, with nothing in hand"
        assert t is None or t == self.row, "that is another track's office"
        self.visited = True

    def set_order(self, t, good): self.office(t); super().set_order(t, good)
    def set_keep(self, good, keep): self.office(); super().set_keep(good, keep)
    def sell_engine(self, t): self.office(t); return super().sell_engine(t)
    def service(self, t): self.office(t); return super().service(t)
    def open_track(self): self.office(self.next_track()); return super().open_track()
    def sell_up(self): self.office(); super().sell_up()

    def buy_engine(self, t, kind):
        self.office(t)
        ok = super().buy_engine(t, kind)
        self.bought[kind] += bool(ok)
        return ok

    def borrow(self, n):
        assert n == 500
        self.office(); super().borrow(n)

    def repay(self, n):
        assert n == 500
        self.office(); super().repay(n)

    def _sell(self, place, good, n):
        was = self.takings
        super()._sell(place, good, n)
        c = self.sales.setdefault((place, good), [0, 0])
        c[0] += n; c[1] += self.takings - was

    def step(self, stick=NONE, fire=False):
        if self.over:
            return
        if self.visited:
            assert stick == NONE and not fire, "the tick after the office has the stick at rest"
            self.visits += 1
            self.visited = False
        was = self.busy
        super().step(stick, fire)
        self.turns += bool(not was and self.busy and self.job and self.job[0] == "turn")
        self.idle += not was and not self.busy and stick == NONE
        self.lent = max(self.lent, self.debt)


class Plan(Master):
    """A stationmaster with settings.

    tracks: opens no more than this. first, best: the engine he buys at first
    and the one he changes up to (0 tank, 1 goods, 2 heavy). upgrade_from: the
    season he starts changing up. heavies: the tracks that may have a heavy.
    buys: seasons (from, to) in which he buys. debt: borrows no further.
    reserve: cash he keeps back. margin: keeps a good if a station pays this
    much more than the town; 999 never, -999 always. loads: "best", "sum"
    (counts the glut), "mail", "none", or a fixed load for each track.
    unmanned: tracks he opens and buys no engine for. service_at: as Master.
    wait: turns a train only with this many wagons waiting at the far station,
    or a full load to send. wash, mend: whether he sees to those. walks: False stays put.
    lay_up: seasons (from, to) in which he sells engines that come in and buys none;
    lay_kept is how many he keeps. thrift: repays all he can just before a season ends.
    hoard: never repays. cash_in: sells every engine that comes in during the last week. sell_at: sells
    the line in this season. renew: sells an engine after this many breakdowns.
    dawdle: the chance, each free tick, that he stands about for a while.
    """

    def __init__(self, tracks=4, first=1, best=2, upgrade_from=2, heavies=(1, 2, 3), buys=((0, 10), (24, 40)), debt=7000,
                 reserve=600, margin=30, loads="best", unmanned=(), service_at=150, wait=0, wash=True, mend=True,
                 walks=True, lay_up=(99, 99), lay_kept=1, thrift=False, cash_in=False, sell_at=None, renew=9,
                 dawdle=.02, hoard=False, seed=1):
        super().__init__(walks=walks, service_at=service_at)
        self.tracks, self.first, self.best, self.upgrade_from, self.heavies = tracks, first, best, upgrade_from, heavies
        self.buys, self.debt, self.reserve, self.margin, self.loads, self.unmanned = buys, debt, reserve, margin, loads, unmanned
        self.wait, self.wash, self.mend, self.lay_up, self.lay_kept = wait, wash, mend, lay_up, lay_kept
        self.thrift, self.cash_in, self.sell_at, self.renew, self.dawdle = thrift, cash_in, sell_at, renew, dawdle
        self.hoard = hoard
        self.rnd, self.rest = random.Random(seed * 7919), 0

    # ---- what he wants
    def buying(self, g):
        return any(a <= g.season < b for a, b in self.buys) and not self.laying(g) and not self.last_week(g)

    def laying(self, g): return self.lay_up[0] <= g.season < self.lay_up[1]
    def last_week(self, g): return self.cash_in and g.season == SEASONS - 1 and g.week == WEEKS - 1

    def room(self, g):
        """What he could lay his hands on, leaving the reserve."""
        return g.cash - self.reserve + max(0, min(self.debt, g.L["credit"]) - g.debt) // 500 * 500

    def kind_for(self, g, t, extra=0):
        """The best engine he will buy for a track now, or None."""
        want = min(self.best, GOODS_ENGINE) if t not in self.heavies else self.best
        if g.season < self.upgrade_from: want = min(want, self.first)
        for k in range(want, -1, -1):
            if ENGINES[k][1] <= g.season // 4 and ENGINES[k][2] <= self.room(g) + extra: return k
        return None

    def wants_track(self, g):
        n = g.next_track()
        if n is None or n >= self.tracks or not self.buying(g): return False
        if any(not g.trains[u] for u in range(n) if u not in self.unmanned): return False
        return self.room(g) >= OPEN_COST[n] + (0 if n in self.unmanned else ENGINES[self.first][2])

    def fund(self, g, amount):
        while g.cash < amount + self.reserve and g.debt + 500 <= min(self.debt, g.L["credit"]): g.borrow(500)
        return g.cash >= amount

    def comes_in(self, g, good): return good == MAIL or bool(g.trains[good - 1])

    def load(self, g, t, tr):
        if isinstance(self.loads, (tuple, list)):    # standing orders; mail until the load's own track runs
            return self.loads[t] if self.comes_in(g, self.loads[t]) else MAIL
        if self.loads in ("mail", "none"): return MAIL if self.loads == "mail" else NO_LOAD
        best, load = 0, NO_LOAD
        for good in range(5):
            n = min(tr.wagons, g.yard[good])
            if good == t + 1 or not n: continue
            v = g.price(t + 1, good) * n
            if self.loads == "sum": v = v * (32 - n) // 32
            if v >= best: best, load = v, good
        return load

    # ---- the office: everything he does in one visit, which costs one tick
    def visit(self, g):
        t, tr = g.row, g.trains[g.row]
        if self.sell_at is not None and g.season >= self.sell_at: g.sell_up(); return
        for good in range(1, 5):
            if isinstance(self.loads, (tuple, list)):
                keep = self.comes_in(g, good) and any(g.trains[u] and self.loads[u] == good for u in range(TRACKS))
            elif self.margin in (999, -999): keep = self.margin < 0
            else:
                far = max((g.price(u + 1, good) for u in range(TRACKS) if g.trains[u] and u + 1 != good), default=0)
                keep = far >= g.price(TOWN, good) + self.margin
            if keep != g.keep[good]: g.set_keep(good, keep)
        if tr and tr.state == IN:
            engines = sum(1 for x in g.trains if x)
            if (self.laying(g) and engines > self.lay_kept) or self.last_week(g): g.sell_engine(t)
            else:
                want = self.load(g, t, tr)
                if want != g.order[t]: g.set_order(t, want)
                if self.buying(g):
                    k = self.kind_for(g, t, engine_resale(tr.kind))
                    if k is not None and (k > tr.kind or (k == tr.kind and tr.fixes >= self.renew)):
                        g.sell_engine(t)
        if self.buying(g) and g.open[t] and not g.trains[t] and t not in self.unmanned:
            k = self.kind_for(g, t)
            if k is not None and self.fund(g, ENGINES[k][2]): g.buy_engine(t, k)
        if g.next_track() == t and self.wants_track(g) and self.fund(g, OPEN_COST[t]):
            g.open_track()
        if not self.hoard:
            end = self.thrift and g.week == WEEKS - 1 and g.tick >= 40
            while g.debt and g.cash >= (500 if end else self.reserve + 1200): g.repay(500)
        tr = g.trains[t]
        if tr and tr.state == IN and self.service_at and tr.cond < self.service_at: g.service(t)

    # ---- the platform and the line
    def ready(self, g, t):
        tr = g.trains[t]
        return tr and tr.state == IN and (not self.wait or g.stock[t + 1] >= min(self.wait, tr.wagons)
                                          or max(g.yard[k] for k in range(5) if k != t + 1) >= tr.wagons)

    def jobs(self, g):
        spots = []
        for t in range(TRACKS):
            tr = g.trains[t]
            if tr and tr.broken and self.mend: spots.append((t, tr.pos))
            if tr and g.wash[t] and self.wash: spots.append((t, g.wash[t]))
            if self.ready(g, t): spots.append((t, 0))
            if g.open[t] and not tr and t not in self.unmanned and self.buying(g) and self.kind_for(g, t) is not None:
                spots.append((t, 0))
        if self.wants_track(g): spots.append((g.next_track(), 0))
        return [(abs(g.x - s) if t == g.row else g.x + abs(t - g.row) * ROW_TICKS + s, t, s) for t, s in spots]

    def act(self, g):
        if g.busy: return NONE, False
        if self.rest:
            self.rest -= 1
            return NONE, False
        if self.rnd.random() < self.dawdle:
            self.rest = self.rnd.randint(3, 20)
            return NONE, False
        if g.x == 0:
            self.visit(g)
            if g.visited or g.over: return NONE, False
        if not self.walks: return NONE, self.ready(g, g.row)
        jobs = self.jobs(g)
        if not jobs:
            back = [(tr.pos if tr.state == BACK else 999, t) for t, tr in enumerate(g.trains) if tr]
            jobs = [(0, min(back)[1] if back else 0, 0)]
        _, t, spot = min(jobs)
        if t != g.row: return (LEFT if g.x else (DOWN if t > g.row else UP)), False
        if abs(g.x - spot) > (NEAR - 1 if spot else 0): return (LEFT if g.x > spot else RIGHT), False
        return NONE, bool(spot or self.ready(g, t))


ALWAYS = ((0, 40),)
# Changes to try with -c: made in memory only. (place, good): the new price; open: what tracks cost;
# half: tracks count at the end for half of what they cost.
CHANGES = {
    "none": {},
    "before": dict(open=[0, 3000, 4000, 6000], upkeep=[120, 200, 200, 280], half=True),   # the rules up to 2026-12-30
    "town coal 70": {(TOWN, COAL): 70},
    "town coal 60": {(TOWN, COAL): 60},
    "mine mail 70": {(1, MAIL): 70},
    "mine mail 60": {(1, MAIL): 60},
    "both 70": {(TOWN, COAL): 70, (1, MAIL): 70},
    "both 60": {(TOWN, COAL): 60, (1, MAIL): 60},
    "half price": dict(open=[0, 1500, 2000, 3000]),
    "upkeep as before": dict(upkeep=[120, 200, 200, 280]),
}
OLD_BASE, OLD_OPEN, OLD_UPKEEP, HALF = [list(x) for x in BASE], list(OPEN_COST), list(TRACK_UPKEEP), [False]


def change(c):
    for p in range(5): BASE[p][:] = [c.get((p, k), OLD_BASE[p][k]) for k in range(5)]
    OPEN_COST[:] = c.get("open", OLD_OPEN)
    TRACK_UPKEEP[:] = c.get("upkeep", OLD_UPKEEP)
    HALF[0] = c.get("half", False)


PLANS = {
    "careful": dict(),
    "does nothing": dict(tracks=1, best=0, first=0, walks=False, wait=99, service_at=0),
    "stays at platform 1": dict(tracks=1, walks=False),
    "mine only": dict(tracks=1),
    "mine only, goods at once": dict(tracks=1, upgrade_from=0),
    "mine only, heavy later": dict(tracks=1, heavies=(0,)),
    "mine only, very slow": dict(tracks=1, dawdle=.25),
    "mine only, never services": dict(tracks=1, service_at=0),
    "mine only, leaves washouts": dict(tracks=1, wash=False),
    "mine only, tank, no debt": dict(tracks=1, first=0, best=0, debt=0),
    "two tracks": dict(tracks=2),
    "three tracks": dict(tracks=3),
    "three tracks, well run": dict(tracks=3, best=1, buys=((0, 10), (20, 40)), margin=10, loads=(TIMBER, MAIL, GRAIN, COAL), thrift=True, cash_in=True),
    "four tracks, well run": dict(best=1, buys=((0, 10), (20, 40)), margin=10, loads=(TIMBER, MAIL, GRAIN, COAL), thrift=True, cash_in=True),
    "the same, port heavy": dict(heavies=(3,), buys=((0, 10), (20, 40)), margin=10, loads=(TIMBER, MAIL, GRAIN, COAL), thrift=True, cash_in=True),
    "borrows nothing more": dict(debt=3000),
    "borrows to the limit": dict(debt=12000),
    "borrows $9,000": dict(debt=9000),
    "borrows $5,000": dict(debt=5000),
    "buys all through": dict(buys=ALWAYS),
    "buys all through, to limit": dict(buys=ALWAYS, debt=12000),
    "buys nothing after mid 92": dict(buys=((0, 10),)),
    "buys nothing till 1896": dict(buys=((24, 40),)),
    "only tanks": dict(first=0, best=0),
    "tanks first, goods later": dict(first=0),
    "no heavies": dict(best=1),
    "heavy on every track": dict(heavies=(0, 1, 2, 3)),
    "sells all in town": dict(margin=999, loads="mail"),
    "keeps everything": dict(margin=-999),
    "sends out empty": dict(margin=999, loads="none"),
    "one set of orders": dict(loads=(TIMBER, MAIL, GRAIN, COAL)),
    "mail and port coal only": dict(loads=(MAIL, MAIL, MAIL, COAL)),
    "coal road (no farm, forest)": dict(unmanned=(1, 2), loads=(MAIL, MAIL, MAIL, COAL)),
    "never services": dict(service_at=0),
    "services every trip": dict(service_at=218),
    "leaves washouts": dict(wash=False),
    "leaves breakdowns": dict(mend=False, service_at=0),
    "never mends, services": dict(mend=False, wash=False),
    "waits for full loads": dict(wait=4),
    "lays engines up in slump": dict(lay_up=(12, 24), lay_kept=1),
    "keeps no cash back": dict(reserve=0, thrift=True),
    "no cash back, sells engines last": dict(reserve=0, thrift=True, cash_in=True),
    "keeps $2,000 back": dict(reserve=2000),
    "never repays": dict(hoard=True),
    "sells up end of 1892": dict(sell_at=11),
    "sells up at once": dict(sell_at=0),
    "slow (stands about)": dict(dawdle=.10),
    "slow, mine only": dict(tracks=1, dawdle=.10),
    "slow, two tracks": dict(tracks=2, dawdle=.10),
    "slow, three tracks": dict(tracks=3, dawdle=.10),
    "very slow": dict(dawdle=.25),
    "very slow, two tracks": dict(tracks=2, dawdle=.25),
    "very slow, borrows $5,000": dict(debt=5000, dawdle=.25),
}


def play(plan, seed, level):
    g, p = Cart(seed, level), Plan(seed=seed, **plan)
    while not g.over: g.step(*p.act(g))
    return g


def score(res):
    """The median worth, a closed line counted lowest."""
    return st.median_low([g.worth() if g.over != "closed" else -99999 for g in res])


def show(name, res):
    alive = [g for g in res if g.over != "closed"]
    w = sorted(g.worth() for g in alive)
    mid = score(res)
    died = sorted(g.season for g in res if g.over == "closed")
    ranks = "".join(str(sum(g.rank() == r for g in alive)).rjust(3) for r in range(5))
    n = len(res)
    b = [sum(x in g.badges() for g in alive) for x in ("DEBT FREE", "NEVER SHORT", "FOUR TRACKS", "NO BREAKDOWN")]
    print(f"{name:33}{len(alive):3}/{n:<3}{mid if mid > -99999 else '-':>7} {w[0] if w else '-':>7} {w[-1] if w else '-':>7}  ranks{ranks}"
          f"  badges {' '.join(f'{x:2}' for x in b)}  tracks {sum(sum(g.open) for g in res) / n:.1f}"
          f" bought {'/'.join(f'{sum(g.bought[k] for g in res) / n:.1f}' for k in range(3))}"
          f" owed {st.median(g.lent for g in res):5.0f} idle {100 * sum(g.idle for g in res) // sum(g.tick_no or 1 for g in res):2}%"
          + (f" closed {SEASON_NAMES[died[len(died) // 2] % 4]} {FIRST_YEAR + died[len(died) // 2] // 4}" if died else ""), flush=True)


def made_up(i):
    r = random.Random(1000 + i)
    c = r.choice
    a = c([4, 6, 8, 10, 12, 14, 40])
    return dict(tracks=c([1, 2, 2, 3, 3, 4, 4, 4, 4]), first=c([0, 1, 1]), best=c([0, 1, 2, 2]), upgrade_from=c([0, 2, 4, 8]),
                heavies=c([(3,), (1, 2, 3), (0, 1, 2, 3)]), buys=((0, a), (c([12, 16, 20, 24, 28, 40]), 40)),
                debt=c([3000, 5000, 6000, 7000, 8000, 9000, 10500, 12000]), reserve=c([0, 300, 600, 1200]),
                margin=c([-999, -10, 0, 10, 20, 30, 50, 999]), loads=c(["best", "best", "sum", "mail", "none", (TIMBER, MAIL, GRAIN, COAL), (TIMBER, COAL, MAIL, COAL)]),
                unmanned=c([(), (), (), (1,), (2,), (1, 2)]), service_at=c([0, 100, 130, 150, 180, 220]), wait=c([0, 0, 2, 4, 6]),
                wash=r.random() < .85, mend=r.random() < .9, lay_up=c([(99, 99)] * 4 + [(10, 24), (12, 20), (16, 24)]), lay_kept=c([0, 1, 2, 3]),
                thrift=c([False, True]), cash_in=c([False, True]), renew=c([9, 3, 1]), dawdle=.02)


def grower(i):
    """Made up too, but always sensible, and always with two tracks or more: how good can growing be?"""
    r = random.Random(5000 + i)
    c = r.choice
    return dict(tracks=c([2, 3, 3, 4, 4]), best=c([1, 2]), upgrade_from=c([0, 2]), heavies=c([(3,), (1, 2), (1, 2, 3)]),
                buys=c([((0, a), (b, 40)) for a in (6, 8, 10, 12) for b in (14, 18, 20, 22, 24, 28, 32)] + [ALWAYS]),
                debt=c([4000, 5000, 6000, 7000, 8000, 9000]), reserve=c([0, 0, 300, 600]), margin=c([-10, 0, 10, 20, 30, 40]),
                loads=c(["best", "sum", (TIMBER, MAIL, GRAIN, COAL), (TIMBER, COAL, MAIL, COAL), (GRAIN, TIMBER, MAIL, COAL), (TIMBER, MAIL, COAL, GRAIN)]),
                service_at=c([130, 140, 150, 170]), wait=c([0, 0, 0, 2, 3]), thrift=True, cash_in=True)


def main(a):
    get = lambda f, d: a[a.index(f) + 1] if f in a else d
    levels, t0 = [int(c) for c in get("-l", "1").split(",")], time.time()
    if a and a[0] in ("hunt", "growers"):
        made = made_up if a[0] == "hunt" else grower
        lo, hi = (int(c) for c in get("-r", "0,200").split(","))
        n, best = int(get("-n", 3)), int(get("-b", 6))
        for l in levels:
            found = sorted(((score([play(made(i), s, l) for s in range(1, n + 1)]), i) for i in range(lo, hi)), reverse=True)
            print(f"== {LEVEL_NAMES[l]}: {a[0]}, made-up plans {lo} to {hi - 1}, {n} games each; the best {best} again on seeds 101 to 112")
            print("   first scores:", " ".join(f"{i}:{v}" for v, i in found[:20]))
            for v, i in found[:best]:
                show(f"made up {i} (was {v})", [play(made(i), s, l) for s in range(101, 113)])
                print("     ", ", ".join(f"{k}={x}" for k, x in made(i).items()))
    else:
        names, n, s0 = get("-p", "/".join(PLANS)).split("/"), int(get("-n", 6)), int(get("-s", 1))
        for l, c in [(l, c) for l in levels for c in get("-c", "none").split("/")]:
            change(CHANGES[c])
            print(f"== {LEVEL_NAMES[l]}, rules changed: {c}, {n} games each: still open, middle worth, lowest, highest")
            for name in names: show(name, [play(PLANS[name], s, l) for s in range(s0, s0 + n)])
    print(f"{time.time() - t0:.0f}s")


if __name__ == "__main__":
    main(sys.argv[1:])
