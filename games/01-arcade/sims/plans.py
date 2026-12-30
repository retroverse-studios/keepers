"""Many plans played against the rules, to see whether one of them beats the game.

    python3 plans.py                       the rules now and the proposed ones, on normal
    python3 plans.py proposed -l 0,1,2     on every level
    python3 plans.py proposed -n 12 -p "only Silverball/all 50c"      more games, and only these plans

For each plan: how many of its games stayed open, what the middle one was worth,
and how many of each kind it bought. The rules proposed on 2026-12-30 are RULES
below and docs/02-balance.md. They are tried in memory: arcade_model.py is not changed.
"""
import sys, multiprocessing as mp, statistics as st, time
import arcade_model as A
from bots import Shopper, NONE
BASE = dict(kinds=list(A.KINDS), demand=list(A.DEMAND), levels=[dict(l) for l in A.LEVELS], draw=lambda p: p, per=4, power=20, dear=0)
class G(A.Arcade):
    def _day_start(self):                      # as the model, but a machine's pull goes through draw()
        R = self.R
        floor = sum(R["draw"](A.pull_of(m.kind, self.month) - (R["dear"] if m.price == 2 else 0)) for m in self.slots if m and not m.broken)
        attract = min(16, 2 + floor // R["per"])
        rate = A.DEMAND[self.month] * (2 if self.day % 7 >= 5 else 1)
        rate = rate * (self.rep + 128) >> 8
        self.rate = min(255, rate * attract >> 4)
        if self.pest_slot is None and self.rand8() < self.L["pest_chance"]:
            free = [i for i, m in enumerate(self.slots) if m and not m.broken and not m.user]
            if free:
                self.pest_slot = free[self.rand8() % len(free)]; self.pest_timer = A.PEST_TICKS; self.slots[self.pest_slot].user = "pest"
def use(rules):
    R = {**BASE, **rules}; A.KINDS[:] = R["kinds"]; A.DEMAND[:] = R["demand"]; A.LEVELS[:] = R["levels"]; A.POWER = R["power"]; G.R = R
class Plan(Shopper):
    """pick: how it chooses. enough: it stops buying when the floor draws that share of the full crowd (0 to 16) and holds `least` machines. swap: sells a weak machine for a stronger."""
    def __init__(self, pick="pull", only=None, enough=99, least=0, swap=False, price="smart", stop=21, debt=4500, box_at=16, dawdle=.03, seed=1):
        super().__init__(stop_buying=stop, max_debt=debt, box_at=box_at)
        import random
        self.pick, self.only, self.enough, self.least, self.swap, self.price, self.rnd, self.dawdle, self.rest = pick, only, enough, least, swap, price, random.Random(seed), dawdle, 0
    def key(self, g, k):
        p, c, d = A.pull_of(k, g.month), A.cost(k, g.month), g.R["draw"](A.pull_of(k, g.month))
        return {"pull": p, "draw per $": d / c + p / 1e6, "pull per $": p / c, "cheap": -c}[self.pick]
    def share(self, g): return 2 + sum(g.R["draw"](A.pull_of(m.kind, g.month)) for m in g.slots if m) // g.R["per"]
    def choose(self, g, extra=0):
        if g.month > self.stop_buying: return None
        can = g.cash + extra + max(0, self.max_debt - g.debt) // 500 * 500 - g.rent()
        out = [k for k in range(len(A.KINDS)) if A.KINDS[k][1] <= g.month and A.cost(k, g.month) <= can and (self.only is None or k in self.only)]
        return max(out, key=lambda k: self.key(g, k)) if out else None
    def wants(self, g):
        if all(g.slots) or (self.share(g) >= self.enough and sum(m is not None for m in g.slots) >= self.least): return None
        return self.choose(g)
    def weak(self, g):
        """a machine worth swapping, and for what"""
        if not self.swap or g.month > self.stop_buying or not all(g.slots) or self.share(g) >= min(16, self.enough): return None
        i = min((i for i, m in enumerate(g.slots) if not m.user and not m.broken), key=lambda i: A.pull_of(g.slots[i].kind, g.month), default=None)
        if i is None: return None
        k = self.choose(g, A.resale(g.slots[i].kind, g.month))
        return (i, k) if k is not None and A.pull_of(k, g.month) >= A.pull_of(g.slots[i].kind, g.month) + 3 else None
    def act(self, g):
        if self.rest: self.rest -= 1; return NONE, False
        if not g.busy and self.rnd.random() < self.dawdle: self.rest = self.rnd.randint(3, 20); return NONE, False
        a = super().act(g)
        if a == (NONE, False) and not g.busy and g.tick_no % 4 == 0:
            w = self.weak(g)
            if w: return self.walk(g, w[0])
        return a
    @staticmethod
    def walk(g, i):
        r, c = divmod(i, A.COLS)
        if (g.row, g.col) == (r, c): return NONE, False
        if g.row == r: return (A.LEFT if c < g.col else A.RIGHT), False
        if not 0 <= g.col < A.COLS: return (A.UP if r < g.row else A.DOWN), False
        k = min((-1, A.COLS), key=lambda k: abs(g.col - k) + abs(c - k))
        return (A.LEFT if k < g.col else A.RIGHT), False
    def ops(self, g):
        if g.busy or not 0 <= g.col < A.COLS: return []
        slot = g.row * A.COLS + g.col; m = g.slots[slot]
        if m and not m.user and self.swap and g.tick_no % 4 == 0:
            w = self.weak(g)
            if w and w[0] == slot:
                return [("sell",)] + [("borrow",)] * max(0, -(-(A.cost(w[1], g.month) + g.rent() // 2 - g.cash - A.resale(m.kind, g.month)) // 500)) + [("buy", w[1])]
        out = super().ops(g)
        if self.price != "smart":
            out = [o for o in out if o[0] != "price"]
            want = 0
            if m: want = 1 if self.price == 25 else 2 if self.price == 50 or A.pull_of(m.kind, g.month) >= self.price - 100 else 1
            if m and not m.user and m.price != want: out = [("price",)] + [o for o in out if o[0] != "work"]
        return out
PLANS = {
 "slow": dict(dawdle=.25, enough=16, least=10, swap=True), "slow, no swaps": dict(dawdle=.25), "never repays": dict(debt=7900), "few, strong": dict(enough=12, least=0, swap=True), "sells late": dict(stop=26, enough=16, least=10, swap=True),
 **{f'50c from {n}': dict(price=100 + n, enough=16, least=10, swap=True) for n in (6, 7, 8, 9, 10)},
 **{f"only {A.KINDS[k][0].title()}": dict(only=[k], enough=16, least=10, swap=True) for k in (1, 3, 4, 5)},
 "cheap two": dict(only=[0, 1]), "stop at 10": dict(enough=10, swap=True), "stop at 13": dict(enough=13, swap=True), "stop in 1981": dict(stop=11, enough=16, least=10, swap=True),
 "stop Jun 82": dict(stop=17, enough=16, least=10, swap=True), "all the loan": dict(debt=7500, enough=16, least=10, swap=True), "exactly 9": dict(enough=16, least=9, swap=True), "15 at least": dict(enough=16, least=15, swap=True),
 "hits, then fill": dict(pick="draw per $", least=12, enough=16, swap=True),
 "by pull": dict(), "by pull, swaps": dict(swap=True), "by pull, till enough": dict(enough=16, swap=True), "enough, 10 at least": dict(enough=16, least=10, swap=True),
 "draw per $": dict(pick="draw per $", enough=16, swap=True), "pull per $": dict(pick="pull per $"), "cheapest": dict(pick="cheap"),
 "only Silverball": dict(only=[0]), "only Maze Mouse": dict(only=[2]), "Silver+new hits": dict(only=[0, 2, 4, 6], swap=True),
 "no loan": dict(debt=0, enough=16, least=10, swap=True), "on into 1983": dict(stop=99, enough=16, least=10, swap=True), "all 25c": dict(price=25, enough=16, least=10, swap=True), "all 50c": dict(price=50, enough=16, least=10, swap=True), "lazy": dict(box_at=32, dawdle=.1, enough=16, least=10, swap=True)}
def play(rules, plan, seed, level):
    use(rules); g, p = G(seed, level=level), Plan(seed=seed, **plan); n = [0] * 8
    b = g.buy
    def buy(k, s):
        ok = b(k, s); n[k] += bool(ok); return ok
    g.buy = buy
    while not g.over:
        o = p.ops(g)
        if o: Shopper.do(g, o)
        if not g.over: g.step(*p.act(g))
    return g.over == "survived", g.worth(), len(g.log), n, sum(t[1] for t in g.log)

def catalogue(*new):                           # price new, pull new, months to fade; the months they come out and the wear stay
    return [(k[0], k[1], *v, k[5]) for k, v in zip(BASE["kinds"], new)]
def levels(*new):
    return [dict(l, rent=list(rent), start_cash=cash) for l, (cash, rent) in zip(BASE["levels"], new)]
RULES = {"now": {}, "proposed": dict(
    draw=lambda p: max(0, p - 3), per=2, dear=4,       # a machine brings in children by its pull above 3, and at 50c it counts as four weaker
    kinds=catalogue((600, 6, 120), (750, 7, 40), (1100, 9, 36), (1100, 9, 32), (1400, 10, 32), (1300, 9, 32), (1500, 10, 28), (2500, 12, 18)),
    levels=levels((4500, (300, 480, 680)), (3500, (300, 500, 720)), (3000, (350, 590, 840))))}
def job(a): r, p, s, l = a; return (r, p, l, *play(RULES[r], PLANS[p], s, l))
def main(names, levels=(1,), seeds=10, plans=None):
    t = time.time(); plans = plans or list(PLANS)
    with mp.get_context("fork").Pool(7) as pool: R = pool.map(job, [(r, p, s, l) for r in names for p in plans for l in levels for s in range(1, seeds + 1)], 2)
    for r in names:
        print(f"== {r}")
        for p in plans:
            line = f"{p:22}"
            for l in levels:
                x = [v for v in R if v[:3] == (r, p, l)]; n = [sum(c) / len(x) for c in zip(*(v[6] for v in x))]
                line += f" {A.LEVEL_NAMES[l][:4]} {sum(v[3] for v in x):2}/{len(x)} {st.median(v[4] for v in x):7.0f}"
            print(line, " bought", " ".join(f"{c:.0f}" for c in n))
    print(f"{time.time() - t:.0f}s")
if __name__ == "__main__":
    a = sys.argv[1:]; a = a if a and a[0] in RULES else ["now,proposed"] + a; g = lambda f, d: a[a.index(f) + 1] if f in a else d
    main([x for x in a[0].split(",")], tuple(int(c) for c in g("-l", "1")), int(g("-n", 6)), g("-p", None) and g("-p", None).split("/"))
