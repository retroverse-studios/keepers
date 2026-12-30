"""Many plans played against the rules, to see whether one of them beats the game.

    python3 -B plans.py                       every plan on normal
    python3 -B plans.py -l 0,1,2 -n 12        on every level, twelve games each
    python3 -B plans.py -p "careful/all gas"  only these plans
    python3 -B plans.py -p pairs              each pair of kinds, and no others
    python3 -B plans.py hunt                  200 plans made up at random, the best played again on new games
    python3 -B plans.py hunt -from 0 -to 50 -o part.json      a part of the hunt, kept in a file
    python3 -B plans.py hunt -best "a.json,b.json"            the best of those parts, played again

Every game is refereed: a page opens only on a fresh push at the lot the keeper
stands at, with nothing in hand, and costs him a tick at rest; loans are $500 a
press. A plan that breaks this stops the program. The rules are not changed.
With -nocap, the till holds any sum, to tell apart plans that would all fill it.
"""
import json, random, statistics as st, sys, time
import road_model as R
from bots import *

ALL = tuple(range(KINDS))
if "-nocap" in sys.argv: R.MONEY_MAX = 10 ** 7


class Refereed(Town):
    """The rules, and a check that business is done only on an open page, at the lot it is open for."""
    open_at = None

    def page(self, lot=None):
        assert self.open_at is not None and not self.busy, "business with no page open"
        assert lot is None or lot == self.open_at == self.lot_here(), "business at a lot he is not at"

    def build(self, lot, kind): self.page(lot); return super().build(lot, kind)
    def pull_down(self, lot): self.page(lot); return super().pull_down(lot)
    def set_hand(self, lot, on): self.page(lot); return super().set_hand(lot, on)
    def buy_sign(self): self.page(); return super().buy_sign()
    def buy_exit(self): self.page(); return super().buy_exit()
    def borrow(self, n): self.page(); assert n == 500; super().borrow(n)
    def repay(self, n): self.page(); assert n == 500; super().repay(n)
    def sell_up(self): self.page(); super().sell_up()


class Plan(Walker):
    """plan: the kinds he wants, in order; one not on sale yet is passed over until it is.
    drop: kinds he pulls down once he has two other buildings. hand_kinds: only these get hands.
    hands_from: he hires once he has this many buildings. boards: how many billboards.
    stop: the season he stops building. shrink: from 1957 he pulls down to this many.
    dodge: lets every hand go just before each season's wages are paid and takes them on again after,
    setting out `early` ticks before he need (15 are a second): the screen shows no week.
    strip: in the last weeks of 1959 he lets the hands go and pulls the town down, to save the last bill.
    serves, restocks: whether he does that chore at all. dawdle: the chance, each tick, that he stands about."""

    def __init__(self, plan=PLAN, most=LOTS, drop=(), hand_kinds=ALL, hands_from=4, boards=3, exit=True, stop=22,
                 shrink=None, dodge=False, strip=False, serves=True, restocks=True, restock_at=3, max_debt=6000,
                 reserve=500, repays=True, lets_go=False, sell_at=None, dawdle=0., winter=False, early=0, seed=1, order=ORDER):
        super().__init__(sell_at=sell_at, restock_at=restock_at, hands_from=hands_from, most=most, max_debt=max_debt,
                         reserve=reserve, exit=exit, lets_go=lets_go, plan=plan)
        self.drop, self.hand_kinds, self.boards, self.stop, self.shrink = drop, hand_kinds, boards, stop, shrink
        self.dodge, self.strip, self.serves, self.restocks, self.repays = dodge, strip, serves, restocks, repays
        self.early, self.dawdle, self.winter, self.order, self.rnd, self.rest = early, dawdle, winter, order, random.Random(seed), 0
        self.tour, self.phase = [], None

    # ---- what he wants
    def built(self, g): return sum(k != NO_KIND for k in g.kind)

    def next_kind(self, g):
        have = [g.kind.count(k) for k in ALL]
        for k in self.plan[:self.most]:
            if have[k]: have[k] -= 1
            elif KINDS_TABLE[k][1] <= g.season // 4: return k
        return None

    def wants(self, g):
        if g.season >= self.stop or self.phase or NO_KIND not in g.kind: return None
        if self.built(g) >= self.most + (GAS in self.drop and GAS in g.kind): return None
        kind = self.next_kind(g)
        if kind is None: return None
        loans = self.loan_for(g, KINDS_TABLE[kind][2])
        return None if loans is None else (next(l for l in self.order if g.kind[l] == NO_KIND), kind, loans)

    def unwanted(self, g):
        """A building he means to pull down, or None."""
        n = self.built(g)
        if self.drop and n >= 3:
            for l in range(LOTS):
                if g.kind[l] in self.drop: return l
        if self.shrink and g.season >= 28 and n > self.shrink:
            def value(l):
                k = g.kind[l]
                return sum(s[k] for s in NEEDS) * (KINDS_TABLE[k][3] - KINDS_TABLE[k][5]) / g.kind.count(k)
            return min((l for l in range(LOTS) if g.kind[l] != NO_KIND), key=value)
        return None

    def hand_wanted(self, g, lot):
        k = g.kind[lot]
        return (self.phase != "off" and self.built(g) >= self.hands_from and k in self.hand_kinds
                and not (self.lets_go and g.season // 4 >= 7)
                and not (self.winter and g.season % 4 == 3 and k in (CURIOS, DRIVE_IN)))

    # ---- the round he makes to dodge the wages
    def rounds(self, g):
        left = (WEEKS - g.week) * TICKS_PER_WEEK - g.tick
        last = g.season == SEASONS - 1
        if self.phase is None and (self.dodge or (self.strip and last)):
            hands = [l for l in range(LOTS) if g.kind[l] != NO_KIND and (last and self.strip or g.hand[l])]
            if hands:
                side, col = divmod(g.lot_here(), COLS)
                a, b = [l for l in hands if l // COLS == side], [l for l in hands if l // COLS != side]
                if a and abs(a[0] % COLS - col) > abs(a[-1] % COLS - col): a.reverse()
                end = (a[-1] if a else g.lot_here()) % COLS
                if b and abs(b[0] % COLS - end) > abs(b[-1] % COLS - end): b.reverse()
                tour, x, s, need = a + b, col, side, 0
                for l in tour:
                    need += abs(l % COLS - x) * LOT_DOTS + (ROW_TICKS + 1 if l // COLS != s else 0) + 2
                    x, s = l % COLS, l // COLS
                if left <= need + LOT_DOTS + 14 + self.early and left > need // 2: self.tour, self.back, self.phase = tour, tour[::-1], "off"
        elif self.phase == "off" and left > WEEKS * TICKS_PER_WEEK // 2: self.tour, self.phase = self.back, "on"
        if self.phase == "off": self.tour = [l for l in self.tour if g.hand[l] or (last and self.strip and g.kind[l] != NO_KIND and self.built(g) > 1)]
        elif self.phase == "on":
            self.tour = [l for l in self.tour if g.kind[l] != NO_KIND and not g.hand[l] and self.hand_wanted(g, l)]
            if not self.tour: self.phase = None

    # ---- the page of the lot he stands at
    def visit(self, g):
        self.rounds(g)
        here, p = g.lot_here(), Pages(g, g.lot_here())
        if self.sell_at is not None and g.season >= self.sell_at: p.sell(); return p.keys
        if g.kind[here] != NO_KIND:
            if g.hand[here] != self.hand_wanted(g, here): p.hand()
            if not g.wait[here] and self.built(g) > 1 and (here == self.unwanted(g) or
                    (self.phase == "off" and self.strip and g.season == SEASONS - 1)): p.pull_down()
        if self.repays and g.debt and g.cash > 3000:
            for _ in range(min((g.cash - 2000) // 500, -(-g.debt // 500))): p.repay()
        if self.exit and not g.exit and EXIT_YEAR <= g.season // 4 < 9:
            loans = self.loan_for(g, R.EXIT_COST)
            if loans is not None:
                for _ in range(loans): p.borrow()
                p.exit_sign()
        w = self.wants(g)
        if w and w[0] == here:
            for _ in range(w[2]): p.borrow()
            p.close_books(); p.build(w[1])
            if self.hand_wanted(g, here): p.hand()
        elif not w and g.signs < self.boards and g.season < 34 and self.built(g) >= min(3, self.most) and g.cash > SIGN_COST + 2500: p.sign()
        if not p.keys: return ""
        p.leave()
        return p.keys

    # ---- the stick
    def act(self, g):
        if g.busy: return NONE, False
        if self.rest: self.rest -= 1; return NONE, False
        if self.dawdle and self.rnd.random() < self.dawdle: self.rest = self.rnd.randint(3, 20); return NONE, False
        here = g.lot_here()
        if self.tour:
            if self.serves and self.phase == "off" and g.wait[here] and not g.hand[here]: return NONE, True
            return self.goto(g, self.tour[0]), False
        jobs = []
        for lot in range(LOTS):
            if g.kind[lot] == NO_KIND: continue
            if g.wait[lot]:
                if self.serves and not g.hand[lot] and self.cost(g, lot) + 2 < g.wait[lot]: jobs.append((1000 - g.wait[lot], lot, True))
            elif self.restocks and g.stock[lot] <= self.restock_at: jobs.append((500 - g.stock[lot] * 20 - self.cost(g, lot), lot, True))
            if g.hand[lot] != self.hand_wanted(g, lot): jobs.append((700 - self.cost(g, lot), lot, False))
        w, u = self.wants(g), self.unwanted(g)
        if w: jobs.append((440 - self.cost(g, w[0]), w[0], False))
        if u is not None: jobs.append((440 - self.cost(g, u), u, False))
        if not jobs: return NONE, False
        _, lot, fire = max(jobs)
        return (NONE, fire) if lot == here else (self.goto(g, lot), False)


def play(bot, seed, level):
    """One game as the cartridge would have it: a page needs a fresh push, and the tick after it has the stick at rest."""
    g, prev = Refereed(seed, level), NONE
    while not g.over:
        toward = UP if g.side == FAR else DOWN
        keys = ""
        if not g.busy and prev != toward:
            g.open_at = g.lot_here()
            keys = bot.visit(g)
            g.open_at = None
        if keys: stick, fire, prev = NONE, False, toward
        else: stick, fire = bot.act(g); prev = stick
        g.step(stick, fire)
    return g


def mix(*kinds): return (list(kinds) * LOTS)[:LOTS]
def only(*kinds, **kw): return dict(plan=mix(*kinds), drop=() if GAS in kinds else (GAS,), **kw)


EIGHT = [GAS, DINER, MOTEL, GARAGE, CURIOS, GAS, DINER, GAS]
FULL = [GAS, DINER, MOTEL, GARAGE, CURIOS, GAS, DINER, MOTEL, DRIVE_IN, GAS, GARAGE, DINER]
def full(**kw): return dict(dict(plan=FULL, hands_from=1, restock_at=5, max_debt=6000, stop=26), **kw)
def without(k): return full(plan=([x for x in FULL if x != k] + [GAS, DINER, CURIOS, MOTEL, DINER])[:LOTS])
def eight(n=8, **kw): return dict(dict(plan=EIGHT, most=n, hands_from=1, restock_at=5, max_debt=8000, boards=0), **kw)


PLANS = {
    "careful": {}, "careful, slow": dict(dawdle=.04), "nine buildings": dict(most=9), "six buildings": dict(most=6),
    "careful, stops in 1952": dict(stop=12), "one of each, then stops": dict(plan=[GAS, DINER, MOTEL, GARAGE, CURIOS, DRIVE_IN], most=6),
    "full street": full(), "full, slow": full(dawdle=.04), "full, very slow": full(dawdle=.12), "full, loan of $8000": full(max_debt=8000),
    "full, no billboards": full(boards=0), "full, no exit": full(exit=False), "full, dodges wages": full(dodge=True), "ten": full(most=10),
    "full, strips at the end": full(strip=True), "full, shrinks to eight": full(shrink=8), "full, hands go in 1957": full(lets_go=True),
    **{f"full, no {KINDS_TABLE[k][0].lower()}": without(k) for k in ALL if k != GAS}, "eight, then gas": full(plan=EIGHT + [GAS] * 4),
    "eight, then curios": full(plan=EIGHT + [CURIOS] * 4), "one of each, then gas": full(plan=[GAS, DINER, MOTEL, GARAGE, CURIOS] + [GAS] * 7),
    "eight": eight(), "eight, slow": eight(dawdle=.04), "eight, very slow": eight(dawdle=.12), "eight, 3 billboards": eight(boards=3),
    "eight, no exit": eight(exit=False), "eight, sells end of 1956": eight(sell_at=27, exit=False), "eight, shrinks to five": eight(shrink=5),
    "eight, never serves": eight(serves=False), "eight, strips at the end": eight(strip=True), "five": eight(5),
    "eight, no hands": eight(hands_from=99), "eight, no loan": eight(max_debt=0), "eight, hands go in 1957": eight(lets_go=True),
    "eight, dodges wages": eight(dodge=True), "eight, dodges, slow": eight(dodge=True, dawdle=.04), "eight, dodges, very slow": eight(dodge=True, dawdle=.12),
    "eight, dodges 5s early": eight(dodge=True, dawdle=.04, early=75), "eight, dodges 10s early": eight(dodge=True, dawdle=.04, early=150),
    "five, dodges wages": eight(5, dodge=True), "five, dodges, slow": eight(5, dodge=True, dawdle=.04), "careful, dodges wages": dict(dodge=True),
    "five, dodges 10s early": eight(5, dodge=True, dawdle=.04, early=150), "eight, owes $6000 at most": eight(max_debt=6000),
    "three, no hands or signs": dict(most=3, hands_from=99, boards=0, exit=False),
    "eight, serves curios, garage": eight(hand_kinds=(GAS, DINER, MOTEL)),
    "three, no hands": dict(most=3, hands_from=99), "never restocks": dict(restocks=False), "builds nothing": dict(most=1, hands_from=99, boards=0, exit=False),
    "borrows to the limit": dict(max_debt=10000), "never repays": eight(repays=False), "no gas": only(DINER, MOTEL, GARAGE, DRIVE_IN),
    **{f"all {KINDS_TABLE[k][0].lower()}": only(k) for k in ALL},
}
PAIRS = {f"{KINDS_TABLE[a][0]}+{KINDS_TABLE[b][0]}".lower(): only(a, b, hands_from=1, most=6) for a in ALL for b in ALL if a < b}


def result(settings, seed, level):
    g = play(Plan(seed=seed, **settings), seed, level)
    return dict(over=g.over, worth=g.worth(), season=g.season, rank=g.rank(), served=g.served, lost=g.lost, name=g.name,
                n=sum(k != NO_KIND for k in g.kind))


def line(name, xs):
    up = [x for x in xs if x["over"] != "closed"]
    s = f"{name:28} open {len(up):2}/{len(xs)}"
    if up:
        w = sorted(x["worth"] for x in up)
        s += f"  worth {w[0]:6} {int(st.median(w)):6} {w[-1]:6}  boom {sum(x['rank'] == 4 for x in up):2}"
    else: s += f"  gone about {FIRST_YEAR + int(st.median(x['season'] for x in xs)) // 4}{'':25}"
    return s + f"  bldgs {st.mean(x['n'] for x in xs):4.1f} served {st.mean(x['served'] for x in xs):5.0f} lost {st.mean(x['lost'] for x in xs):4.0f} name {st.mean(x['name'] for x in xs):3.0f}"


def made_up(i):
    r = random.Random(9000 + i)
    kinds = r.sample(ALL, r.randint(1, 6))
    kw = dict(plan=[r.choice(kinds) for _ in range(LOTS)] if r.random() < .5 else mix(*kinds), most=r.randint(2, 12),
              hands_from=r.choice([1, 2, 3, 4, 6, 99]), boards=r.choice([0, 0, 1, 3, 3]), exit=r.random() < .75,
              stop=r.choice([8, 12, 16, 20, 22, 26, 30, 36]), restock_at=r.randint(0, 7), max_debt=r.choice([0, 3000, 6000, 8000, 10000]),
              reserve=r.choice([0, 500, 1000, 2000]), repays=r.random() < .8, lets_go=r.random() < .15,
              shrink=r.choice([None, None, None, 3, 5, 7, 9]), dodge=r.random() < .3, strip=r.random() < .3, winter=r.random() < .3)
    if r.random() < .3: kw["hand_kinds"] = tuple(sorted(r.sample(ALL, r.randint(1, 5))))
    if GAS not in kw["plan"][:kw["most"]] and kw["most"] > 1: kw["drop"] = (GAS,)
    return kw


def show(kw): return " ".join(f"{k}={'-'.join(KINDS_TABLE[x][0][:3] for x in v) if k in ('plan', 'hand_kinds', 'drop') else v}" for k, v in kw.items())


def main(a):
    arg = lambda f, d: a[a.index(f) + 1] if f in a else d
    levels, t = [int(c) for c in arg("-l", "1").split(",")], time.time()
    if a and a[0] == "hunt":
        lv, out = levels[0], {}
        if "-best" in a:
            for f in arg("-best", "").split(","): out.update(json.load(open(f)))
        else:
            for i in range(int(arg("-from", 0)), int(arg("-to", 200))): out[str(i)] = [result(made_up(i), s, lv) for s in (101, 102, 103)]
            if "-o" in a: json.dump(out, open(arg("-o", ""), "w")); print(f"{len(out)} plans, {time.time() - t:.0f}s"); return
        score = lambda xs: st.mean(x["worth"] if x["over"] != "closed" else -20000 for x in xs)
        top = sorted(out, key=lambda i: -score(out[i]))[:int(arg("-top", 8))]
        ms = sorted(score(x) for x in out.values())
        print(f"{len(out)} plans: {sum(all(x['over'] != 'closed' for x in xs) for xs in out.values())} always stayed open; middle {ms[len(ms) // 2]:.0f}, best {ms[-1]:.0f}")
        for i in top:
            print(line(f"hunt {i} (was {score(out[i]):.0f})", [result(made_up(int(i)), s, lv) for s in range(501, 501 + int(arg('-n', 12)))]))
            print("    ", show(made_up(int(i))), flush=True)
    else:
        for l in levels:
            print(f"== {LEVEL_NAMES[l]}")
            names = arg("-p", "/".join(PLANS))
            for name in PAIRS if names == "pairs" else names.split("/"):
                print(line(name, [result({**PLANS, **PAIRS}[name], s, l) for s in range(1, int(arg("-n", 6)) + 1)]), flush=True)
    print(f"{time.time() - t:.0f}s")


if __name__ == "__main__":
    main(sys.argv[1:])
