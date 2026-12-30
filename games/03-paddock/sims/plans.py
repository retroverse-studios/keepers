"""Many plans played against the rules, to see whether one of them beats the game.

    python3 -B plans.py                         every plan, twelve games each, on normal
    python3 -B plans.py -l 0,1,2 -n 24          every level, more games
    python3 -B plans.py -p "careful/only plants"        only these plans
    python3 -B plans.py -r "lower wages"        with one of the changes in RULES below
    python3 -B plans.py hunt -l 1               200 plans made up at random; the best few replayed on fresh seeds

For each plan: how many of its games stayed open to the end (or were sold), the worth of the
middle game, closed ones counted, how many games got each rank, and escapes and hurts a game.
Everything is done by a player's own means: he walks, he opens a page only at a gate, on a
fresh push left, and each thing on it is a choice of the bar in bots.Pages.
"""
import random, statistics as st, sys, time
from collections import Counter
import park_model as M
from park_model import *
from bots import Hand, Pages

I, S, T, B, A, X = range(KINDS)                 # the six animals, X the tyrannosaur
ALL = (I, S, T, B, A, X)
GOOD, LATE = (0, 15), (31, 39)                  # spring 1925 to winter 1928; winter 1932 to the end


class Plan(Hand):
    """want: the animals he will own. pick: "dear" or "cheap" first, or "listed", in the order of want.
    buy: the spans of seasons he buys in. when: the quarters of a year he buys in.
    sell: (season, keep): from then on he sells what is not in keep, until a later span of buy.
    price: "fair", 1 to 4, or (rest, summer). top: the season from which the ticket is $4.
    fence: the best grade he puts up, and spare: the cash he must have left after it.
    bail: from winter 1929 sells his dearest when the till will not cover the season.
    last: week of the last winter from which he sells every animal. leave: sells the park then.
    swap: once every pen has an animal, sells the stegosaur to make room for the tyrannosaur.
    dawdle: the chance each tick that he stands about for a second or two."""

    def __init__(self, want=ALL, pick="dear", buy=(GOOD, LATE), when=(0, 1, 2, 3), debt=6000, reserve=500,
                 sell=None, price="fair", top=99, fence=2, spare=4000, bail=False, last=99, leave=99,
                 repay=3000, feed=96, mend=120, alarm=CLEAR_PATH, vets=True, dawdle=0, seed=1, swap=False):
        super().__init__(feed_at=feed, mend_at=mend, vets=vets, max_debt=debt, reserve=reserve)
        self.want, self.pick, self.spans, self.when, self.sell, self.price, self.top = want, pick, buy, when, sell, price, top
        self.fence, self.spare, self.bail, self.last, self.leave, self.pay_at = fence, spare, bail, last, leave, repay
        self.swap = swap
        self.answer, self.dawdle, self.rnd, self.rest, self.pushed = alarm, dawdle, random.Random(seed), 0, NONE

    # ---- what he wants
    def buying(self, g):
        return (any(a <= g.season <= b for a, b in self.spans) and g.season % 4 in self.when
                and not (g.season == SEASONS - 1 and g.week >= self.last))

    def options(self, g):
        out = [k for k in self.want if not g.owned(k) and ANIMALS[k][1] <= g.season // 4]
        if self.swap: out = [k for k in out if k != (S if g.season >= 12 else X)]
        return out if self.pick == "listed" else sorted(out, reverse=self.pick == "dear")

    def best(self, g):
        return next((k for k in self.options(g) if self.room(g) >= ANIMALS[k][2]), None)

    def cheapest(self, g):
        return min((ANIMALS[k][2] for k in self.options(g)), default=None)

    def unwanted(self, g):
        """The pens whose animal he means to sell."""
        pens = [p for p in range(PENS) if g.on_show(p) and not g.sick[p]]
        if g.season == SEASONS - 1 and g.week >= self.last:
            return pens
        if self.sell and g.season >= self.sell[0] and not (self.buying(g) and g.season > self.sell[0]):
            return [p for p in pens if g.kind[p] not in self.sell[1]]
        if (self.swap and g.season >= 12 and self.buying(g) and g.owned(S) and not g.owned(X) and g.full()
                and g.kind.index(S) in pens and self.room(g) + resale(S) >= ANIMALS[X][2]):
            return [g.kind.index(S)]
        if self.bail and g.season >= 19 and g.week >= 9 and g.cash < sum(g.costs()) and len(pens) > 1:
            return [max(pens, key=lambda q: g.kind[q])]
        return []

    def ticket(self, g):
        if g.season >= self.top: return PRICE_MAX
        if self.price == "fair": return g.fair_price()
        now = self.price if isinstance(self.price, int) else self.price[g.season % 4 == 1]
        return g.fair_price() if now == "fair" else now

    def wants_row(self, g):
        for p in range(PENS):
            if self.vets and g.kind[p] != NO_KIND and g.sick[p]: return p
        for p in self.unwanted(g): return p
        if g.season >= self.leave: return g.row
        if self.buying(g):
            for p in range(PENS):
                if g.built[p] and g.kind[p] == NO_KIND and self.best(g) is not None: return p
            p, cheap = g.next_pen(), self.cheapest(g)
            if (p is not None and cheap is not None and all(k != NO_KIND for k in g.kind[:p])
                    and self.room(g) >= PEN_COST[p] + cheap): return p
        if g.price != self.ticket(g) and (self.price != "fair" or g.season >= self.top): return g.row
        return None

    # ---- the stick
    def act(self, g):
        if self.rest:
            self.rest -= 1
            return NONE, False
        if self.dawdle and not g.busy and self.rnd.random() < self.dawdle:
            self.rest = self.rnd.randint(5, 30)
            return NONE, False
        return super().act(g)

    # ---- a page: worked key by key
    def visit(self, g):
        if g.busy or g.x != 0 or self.pushed == LEFT: return None
        o, p = Pages(g), g.row
        if g.season >= self.leave:
            o.books(); o.choose(4); o.press("F")
            return o.keys
        if o.var() == 2:
            if self.vets and g.sick[p]: o.choose(0)
            if g.grade[p] < self.fence and g.cash >= FENCES[g.grade[p] + 1][2] + self.spare and g.season < 38: o.choose(1)
            if p in self.unwanted(g): o.choose(2)
        if o.var() == 0 and p == g.next_pen() and self.buying(g):
            cheap = self.cheapest(g)
            if (cheap is not None and all(k != NO_KIND for k in g.kind[:p]) and self.room(g) >= PEN_COST[p] + cheap
                    and self.raise_cash(o, PEN_COST[p])): o.choose(0)
        if o.var() == 1 and self.buying(g):
            k = self.best(g)
            if k is not None and self.raise_cash(o, ANIMALS[k][2]):
                while o.kind != k: o.choose(1)
                o.choose(0)
        if g.price != self.ticket(g):
            o.books()
            while g.price != self.ticket(g): o.choose(0)
        if g.debt and g.cash > self.pay_at:
            o.books()
            while g.debt and g.cash >= self.pay_at - 500: o.choose(2)
        if o.keys: o.close()
        return o.keys or None

    def loose_answer(self, g):
        if self.answer != "smart": return self.answer
        return CLEAR_PATH if any(ANIMALS[g.kind[p]][9] for p in g.loose()) else STAY_OPEN


CAREFUL = {}                                    # the spec's careful player, shopping on foot
THREE = dict(want=(I, S, T), pick="cheap")
PLANS = {
    "careful": CAREFUL, "careful, slower": dict(feed=140, mend=110, dawdle=.03),
    "careful, stands about": dict(dawdle=.03),
    "one pen": dict(want=(I,), fence=0),
    "two cheapest": dict(want=(I, S)), "three cheapest": THREE,
    "three, slower": dict(THREE, feed=140, mend=110, dawdle=.03), "three, no new loan": dict(THREE, debt=0),
    "three, wire only": dict(THREE, fence=0), "three, sells at the end": dict(THREE, last=11),
    "three, park sold 1929": dict(THREE, leave=18), "three, $4 all 1934": dict(THREE, top=36),
    "three, $1 always": dict(THREE, price=1), "three, $2 always": dict(THREE, price=2),
    "three, $4 in summer": dict(THREE, price=("fair", 4)), "three, slower, wire": dict(THREE, feed=140, mend=110, dawdle=.03, fence=0),
    "three, buys in spring": dict(THREE, when=(0,)), "three, loan to the limit": dict(THREE, debt=12000),
    "three and brachiosaur": dict(want=(I, S, T, B), pick="cheap"), "three and allosaur": dict(want=(I, S, T, A), pick="cheap"),
    "three and tyrannosaur": dict(want=(I, S, T, X), pick="cheap"),
    "five, back to 3 in 1929": dict(pick="cheap", sell=(18, (I, S, T)), buy=(GOOD,)),
    "five, sells when short": dict(pick="cheap", bail=True, buy=(GOOD,)),
    **{f"three, mends late, {n}": dict(THREE, mend=70, alarm=a) for n, a in (("open", STAY_OPEN), ("clears", CLEAR_PATH), ("wardens", WARDENS))},
    "five, slower": dict(pick="cheap", buy=(GOOD,), feed=140, mend=110, dawdle=.03),
    "five, slower, wire": dict(pick="cheap", buy=(GOOD,), feed=140, mend=110, dawdle=.03, fence=0),
    "five, wire only": dict(pick="cheap", fence=0, buy=(GOOD,)),
    "five, 3 in 1929, wire": dict(pick="cheap", fence=0, sell=(18, (I, S, T)), buy=(GOOD,)),
    "no tyrannosaur": dict(want=(I, S, T, B, A)), "no stegosaur": dict(want=(I, T, B, A, X)),
    "cheap first": dict(pick="cheap"), "fills the park": dict(pick="cheap", swap=True),
    "fills the park, wire": dict(pick="cheap", swap=True, fence=0),
    "fills the park, slower": dict(pick="cheap", swap=True, feed=140, mend=110, dawdle=.03), "spring and summer": dict(when=(0, 1)),
    "loan to the limit": dict(debt=12000), "no new loan": dict(debt=0), "never repays": dict(repay=99999),
    "never stops buying": dict(buy=((0, 39),)), "stops for good 1929": dict(buy=(GOOD,)),
    "sells up to 3 in 1929": dict(sell=(18, (I, S, T))), "sells up to 1 in 1929": dict(sell=(18, (I,))),
    "sells to 3, no rebuying": dict(sell=(18, (I, S, T)), buy=(GOOD,)),
    "sells when short": dict(bail=True), "sells all, last weeks": dict(last=11),
    "sells park, summer 1929": dict(leave=18), "sells park, end of 1928": dict(leave=16),
    "$1 always": dict(price=1), "$2 always": dict(price=2), "$3 always": dict(price=3), "$4 always": dict(price=4),
    "$4 in summer": dict(price=("fair", 4)), "$4 all 1934": dict(top=36),
    "wire only": dict(fence=0), "steel early": dict(spare=0), "never feeds": dict(feed=999), "feeds at hungry": dict(feed=128),
    "never mends": dict(mend=0), "never mends, wardens": dict(mend=0, alarm=WARDENS), "no vet": dict(vets=False),
    "stays open": dict(alarm=STAY_OPEN), "calls wardens": dict(alarm=WARDENS), "open for plants": dict(alarm="smart"),
}


# Changes to try. Each is made in memory; park_model.py is not touched.
def animals(*new):
    """The animals with other prices, draws and wages."""
    return [a[:2] + (price, draw) + a[4:10] + (wage,) for a, (price, draw, wage) in zip(BASE, new)]


BASE = list(ANIMALS)
RULES = {"now": BASE,                           # and the numbers up to 30 December 2026, when three animals beat five
         "before": animals((1500, 28, 200), (2500, 18, 400), (4000, 20, 800), (6000, 22, 1400), (8000, 26, 1800), (12000, 30, 2600))}


def use(rules):
    ANIMALS[:] = RULES[rules]


def play(plan, seed, level):
    g, b = Park(seed, level), Plan(seed=seed, **plan)
    while not g.over:
        if g.pending:
            o = Pages(g, alarm=True); o.choose(b.loose_answer(g))
            b.pushed = NONE
        else:
            if b.visit(g):
                b.pushed = NONE
                if not g.over: g.step(NONE, False)
                continue
        stick, fire = b.act(g)
        g.step(stick, fire); b.pushed = stick
    return g


def line(name, games, wide=26):
    r = Counter(min(g.rank(), 5) for g in games)
    return (f"{name:{wide}} {sum(g.over in ('survived', 'sold') for g in games):2}/{len(games)}"
            f" {st.median(g.worth() for g in games):7.0f}  " + " ".join(f"{r[i]:2}" for i in (5, 0, 1, 2, 3, 4))
            + f"  esc {st.mean(g.escapes for g in games):4.1f} hurt {st.mean(g.hurt for g in games):3.1f}")


HEAD = "open, middle worth, then games: gone, red, getting by, fine, pride, famous"


def made_up(r):
    """A plan at random."""
    want = tuple(r.sample(ALL, r.randint(1, 6)))
    want = want if I in want else (I,) + want      # he starts with one
    end = r.randint(6, 39)
    spans = ((0, end),) if r.random() < .5 else ((0, end), (min(39, end + r.randint(4, 20)), 39))
    return dict(want=want, pick=r.choice(["dear", "cheap", "listed"]), buy=spans,
                when=r.choice([(0, 1, 2, 3), (0, 1), (0,), (0, 1, 3)]), debt=r.choice([0, 3000, 4500, 6000, 8000, 10000, 12000]),
                reserve=r.choice([0, 500, 1000, 2000]), sell=r.choice([None, (r.randint(12, 30), tuple(r.sample(want, r.randint(0, len(want)))))]),
                price=r.choice(["fair"] * 6 + [1, 2, 4, ("fair", 4), (1, 4)]), top=r.choice([99, 32, 36, 37, 38, 39]),
                fence=r.randint(0, 2), spare=r.choice([0, 1000, 4000]), bail=r.random() < .5, last=r.choice([99, 99, 5, 9, 11]),
                leave=r.choice([99] * 7 + [r.randint(10, 24)]), repay=r.choice([1500, 3000, 6000, 99999]),
                feed=r.choice([32, 64, 96, 96, 128, 150]), mend=r.choice([0, 100, 120, 120, 140, 160]),
                alarm=r.choice([STAY_OPEN, CLEAR_PATH, WARDENS, "smart"]), vets=r.random() < .93)


def hunt(level, n=200, first=4, again=24, keep=8):
    r = random.Random(1925)
    found = [made_up(r) for _ in range(n)]
    found.sort(key=lambda p: -st.median((g.rank() < 5) * 1e6 + g.worth() for g in [play(p, s, level) for s in range(1, first + 1)]))
    print(f"== {LEVEL_NAMES[level]}: the best {keep} of {n}, on {again} fresh seeds. {HEAD}")
    for i, p in enumerate(found[:keep]):
        print(line(f"made up {i + 1}", [play(p, s, level) for s in range(1001, 1001 + again)]))
        print("    ", " ".join(f"{k}={''.join('ISTBAX'[c] for c in v) if k == 'want' else v}" for k, v in p.items()))
    print(line("careful", [play(CAREFUL, s, level) for s in range(1001, 1001 + again)]))


def main():
    a = sys.argv[1:]
    get = lambda f, d: a[a.index(f) + 1] if f in a else d
    use(get("-r", "now"))
    t, levels = time.time(), [int(c) for c in get("-l", "1").split(",")]
    if a and a[0] == "hunt":
        for l in levels: hunt(l, int(get("-n", 200)))
    else:
        for l in levels:
            print(f"== {LEVEL_NAMES[l]}. {HEAD}")
            for name in (get("-p", None) or "/".join(PLANS)).split("/"):
                print(line(name, [play(PLANS[name], s, l) for s in range(1, int(get("-n", 12)) + 1)]), flush=True)
    print(f"{time.time() - t:.0f}s")


if __name__ == "__main__":
    main()
