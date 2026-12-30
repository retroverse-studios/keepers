"""The report of a finished game: what its link holds after the #.

    python3 tools/report.py LINK         read one back
    python3 tools/report.py check        have the rules changed since the edition they are known by?

The report page (site/paddock in the reports repo) reads the same letters. The
cartridge is to make them too: Recorded, below, is the Python version of the
game with the notes it will take.

The first letter is the game: P is Paddock. Then a string of bits, high bit
first, five to a letter, 0s to the end of the last letter. The letters are 0
to 9 and A to V, for 0 to 31.

  3      the edition of the rules (EDITION)
  2      the level: 0 easy, 1 normal, 2 hard
  2      how it ended: 0 closed, 1 still open, 2 shut by the county, 3 sold
  6      the seasons it ran, n. The last is not a whole one if it was shut or sold
  2      what was left out to make it fit: 0 nothing, 1 the books are of every second
         year, 2 and the better fences are not told, 3 and the first seasons are not told
  14     the cash at the end, in tens of dollars
  11     the debt at the end, in tens of dollars, 2,047 of them at most
  8      the park's name at the end, 0 to 255
  3      visitors hurt
  7      escapes, 127 at most
  6, 6   how many seasons the till could not pay in full, and the first of them, 1 to 40, or 0
  n x 7  the takings of each season: 0 to 63 in $100s, and from 64 up $6,400 and $500 more for each
  then   as every year ended (every second, if so left out), but not the one the game
         ended in: 7 bits the cash, 0 to 63 in $100s, and from 64 up $6,400 and $1,500
         more for each; 5 bits the debt, in $400s; 5 bits the name, in eights
  then   for every year begun, from a look round as each week ends:
           4   the share of the animals that were hungry, in 32nds, 15 at most
           4   the share of the fences, of pens with an animal in, that might have given way, the same
           3   weeks the ticket was dearer than fair, in eights
           3   weeks it was cheaper than fair, in eights
  if 3   6 bits the season the telling starts at, s (0 is the first, n: nothing is told);
         3 bits the pens built by then; 3 bits for each of the five pens: its animal, or 6
  then   the telling, for each season from s: for each thing that happened a 1 and
           3   which thing, and what it was:
               0 the next pen built
               1 an animal bought:  3 the pen, 3 the animal
               2 an animal sold:    3 the pen
               3 an animal died:    3 the pen
               4 a better fence:    3 the pen          (not there if left out)
               5 an escape:         3 the pen, 2 the answer (0 stay open, 1 clear the path, 2 wardens,
                                    3 none was given), 2 visitors it hurt, 3 the weeks it was out, 7 at most
         then a 0 as the season ends
  5      a check: from 0, for every five bits before it, five times what it was and
         those bits, the low 5. One wrong letter always shows

There is room to note EVENTS things. If more happen nothing is told, and the
pens are given as they were at the end.

Rounded to the nearest, except the shares and the name of each year, which are cut down.
"""
import hashlib
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "sims"))
import park_model as P          # noqa: E402

GAME, MOST = "P", 183
EVENTS = 250                    # things there is room to note
LETTERS = "0123456789ABCDEFGHIJKLMNOPQRSTUV"
ENDS = {"closed": 0, "survived": 1, "shut": 2, "sold": 3}
PEN, BUY, SELL, DIE, FENCE, ESCAPE = range(6)
NO_ANSWER = 3
EDITION = 1
EDITIONS = {1: "b1adbd739f0e909d"}


def edition_data():
    """What the page needs of the rules."""
    return dict(animals=[[a[0].title(), *a[1:8], int(a[9]), a[10]] for a in P.ANIMALS], fences=[list(f) for f in P.FENCES], pens=P.PEN_COST, upkeep=P.PEN_UPKEEP,
                seasons=P.SEASON_CROWD, crowd=P.PRICE_CROWD, stalls=P.STALL_SHIFT, fair=P.FAIR_SHIFT, debt=P.START_DEBT, vet=P.VET, wardens=P.WARDEN_FEE, hurt=P.HURT_COST,
                levels=[dict(cash=lv["start_cash"], credit=lv["credit"], hurt=lv["hurt_max"], year=lv["year"], rates=lv["rates"]) for lv in P.LEVELS],
                worth=P.RANK_WORTH, ranks=[r.title().replace(" In ", " in ").replace(" The ", " the ") for r in P.RANKS])


def fingerprint(data):
    return hashlib.sha256(json.dumps(data, sort_keys=True).encode()).hexdigest()[:16]


class Recorded(P.Park):
    """The game, taking the notes the report needs. The rules are not touched."""

    def __init__(self, *a, **k):
        self.events, self.full_up, self.shorts = [], False, []
        self.years = [[0, 0, 0, 0, 0] for _ in range(10)]       # animal-weeks, hungry, fence weak; weeks dearer than fair, cheaper
        self.ends = []                                          # season by season: cash, debt, name
        self.out = [None] * P.PENS                              # each loose animal's escape
        super().__init__(*a, **k)

    def note(self, what, pen, **more):
        e = dict(season=self.season, what=what, pen=pen, **more)
        if len(self.events) < EVENTS:
            self.events.append(e)
        else:
            self.full_up = True
        return e

    def weeks(self):
        return self.season * P.WEEKS + self.week

    def build_pen(self):
        p, ok = self.next_pen(), super().build_pen()
        if ok:
            self.note(PEN, p)
        return ok

    def buy_animal(self, p, kind):
        ok = super().buy_animal(p, kind)
        if ok:
            self.note(BUY, p, kind=kind)
        return ok

    def sell_animal(self, p):
        ok = super().sell_animal(p)
        if ok:
            self.note(SELL, p)
        return ok

    def better_fence(self, p):
        ok = super().better_fence(p)
        if ok:
            self.note(FENCE, p)
        return ok

    def _dies(self, p):
        super()._dies(p)
        self.note(DIE, p)

    def _escape(self, p):
        super()._escape(p)
        self.out[p] = self.note(ESCAPE, p, answer=NO_ANSWER, hurt=0, out=0, since=self.weeks())

    def alarm(self, choice):
        if self.pending:
            for e in self.out:
                if e and e["answer"] == NO_ANSWER:
                    e["answer"] = choice
        super().alarm(choice)

    def _home(self, p):
        super()._home(p)
        e, self.out[p] = self.out[p], None
        if e:                                                   # the wardens may bring it home while the keeper is darting it: home twice
            e["out"] = min(7, self.weeks() - e["since"])

    def _scare(self):
        """The same as the game's, one animal at a time, so that a hurt visitor goes down against the one that did it."""
        was, state = self.hurt, list(self.state)
        for p in range(P.PENS):
            if state[p] != P.LOOSE or self.kind[p] == P.NO_KIND:
                continue
            self.state = [s if q == p else P.IN for q, s in enumerate(state)]
            super()._scare()
            if self.hurt > was:
                self.out[p]["hurt"], was = min(3, self.out[p]["hurt"] + self.hurt - was), self.hurt
            if self.over:
                break
        self.state = state

    def _week(self):
        y = self.years[self.season // 4]                        # a look round as each week ends
        for p in range(P.PENS):
            if self.on_show(p):
                y[0] += 1
                y[1] += self.hunger[p] >= P.HUNGRY
                y[2] += self.fence[p] < P.WEAK
        y[3] += self.price > self.fair_price()
        y[4] += self.price < self.fair_price()
        super()._week()

    def _season_end(self):
        season, debt, was = self.season, self.debt, self.short
        self.short = False
        super()._season_end()
        if self.short:
            self.shorts.append(season)
        self.short = self.short or was
        self.ends.append([self.cash, self.debt, self.name])


def facts(g):
    """The notes of a finished game, exact."""
    cut = g.over in ("shut", "sold")
    takings = [t[1] for t in g.log] + ([g.takings] if cut else [])
    n = len(takings)
    ended = g.weeks() + (0 if cut else P.WEEKS)                 # closed, or open to the end: the season's last week is over, and the season has not moved on
    for e in g.out:
        if e:
            e["out"] = min(7, ended - e["since"])
    events = [{k: v for k, v in e.items() if k != "since"} for e in g.events]
    return dict(level=g.level, over=ENDS[g.over], seasons=n, takings=takings, cash=g.cash, debt=g.debt, worth=g.worth(), name=g.name, hurt=g.hurt, escapes=g.escapes,
                shorts=g.shorts, ends=g.ends, bills=[t[2] for t in g.log], years=g.years[:(n + 3) // 4], events=events, full_up=g.full_up,
                kinds=list(g.kind), built=sum(g.built), grades=list(g.grade), rank=g.rank(), badges=g.badges())


def near(v, unit, most):
    return min(most, (v + unit // 2) // unit)


def stepped(v, step):
    """0 to 63 in $100s; from 64 up, $6,400 and so much more for each."""
    return near(v, 100, 127) if v < 6350 else min(127, 64 + max(0, v - 6400 + step // 2) // step)


def unstepped(v, step):
    return v * 100 if v < 64 else 6400 + (v - 64) * step


def check(fives):
    c = 0
    for v in fives:
        c = (5 * c + v) & 31
    return c


def telling(f, start, fences):
    """The bits of the seasons from start."""
    out = []
    for season in range(start, f["seasons"]):
        for e in f["events"]:
            if e["season"] != season or (e["what"] == FENCE and not fences):
                continue
            s = f"1{e['what']:03b}"
            if e["what"] != PEN:
                s += f"{e['pen']:03b}"
            if e["what"] == BUY:
                s += f"{e['kind']:03b}"
            if e["what"] == ESCAPE:
                s += f"{e['answer']:02b}{e['hurt']:02b}{e['out']:03b}"
            out.append(s)
        out.append("0")
    return "".join(out)


def pens_at(f, start):
    """The pens built, and the animal in each, as season start began. n: at the end."""
    if start == f["seasons"]:
        return f["built"], f["kinds"]
    built, kinds = 1, [P.IGUANODON] + [P.NO_KIND] * (P.PENS - 1)
    for e in f["events"]:
        if e["season"] < start:
            if e["what"] == PEN:
                built += 1
            elif e["what"] == BUY:
                kinds[e["pen"]] = e["kind"]
            elif e["what"] in (SELL, DIE):
                kinds[e["pen"]] = P.NO_KIND
    return built, kinds


def write(f, left, start):
    out = []

    def put(v, k):
        assert 0 <= v < 1 << k, (v, k)
        out.append(f"{v:0{k}b}")
    for v, k in ((EDITION, 3), (f["level"], 2), (f["over"], 2), (f["seasons"], 6), (left, 2), (f["cash"] // 10, 14), (min(2047, f["debt"] // 10), 11), (f["name"], 8), (f["hurt"], 3),
                 (min(127, f["escapes"]), 7), (len(f["shorts"]), 6), (f["shorts"][0] + 1 if f["shorts"] else 0, 6)):
        put(v, k)
    for t in f["takings"]:
        put(stepped(t, 500), 7)
    step = 8 if left else 4
    for k in range(step, f["seasons"], step):
        cash, debt, name = f["ends"][k - 1]
        put(stepped(cash, 1500), 7)
        put(near(debt, 400, 31), 5)
        put(name >> 3, 5)
    for animals, hungry, weak, dear, cheap in f["years"]:
        put(min(15, hungry * 32 // max(1, animals)), 4)
        put(min(15, weak * 32 // max(1, animals)), 4)
        put(near(dear, 8, 7), 3)
        put(near(cheap, 8, 7), 3)
    if left == 3:
        put(start, 6)
        built, kinds = pens_at(f, start)
        put(built, 3)
        for k in kinds:
            put(k, 3)
    bits = "".join(out) + telling(f, start, left < 2)
    bits += "0" * (-len(bits) % 5)
    fives = [int(bits[i:i + 5], 2) for i in range(0, len(bits), 5)]
    return fives + [check(fives)]


def pack(f):
    """The link's letters, with as little left out as will fit."""
    n = f["seasons"]
    for left, start in [(3, n)] if f["full_up"] else [(0, 0), (1, 0), (2, 0)] + [(3, s) for s in range(1, n + 1)]:
        fives = write(f, left, start)
        if len(fives) <= MOST:
            return GAME + "".join(LETTERS[v] for v in fives)
    raise ValueError("no room, whatever is left out")


def unpack(link):
    fives = [LETTERS.index(c) for c in link[1:]]
    if link[0] != GAME or check(fives[:-1]) != fives[-1]:
        raise ValueError("not a whole link")
    bits, at = "".join(f"{v:05b}" for v in fives[:-1]), 0

    def n(k):
        nonlocal at
        if at + k > len(bits):
            raise ValueError("the link stops before the game does")
        at += k
        return int(bits[at - k:at], 2)
    if n(3) != EDITION:
        raise ValueError("another edition")
    r = dict(level=n(2), over=n(2), seasons=n(6), left=n(2), cash=n(14) * 10, debt=n(11) * 10, name=n(8), hurt=n(3), escapes=n(7), short=n(6), first=n(6))
    r["takings"] = [unstepped(n(7), 500) for _ in range(r["seasons"])]
    step = 8 if r["left"] else 4
    r["books"] = [[k, unstepped(n(7), 1500), n(5) * 400, n(5) * 8] for k in range(step, r["seasons"], step)]
    r["years"] = [[n(4), n(4), n(3) * 8, n(3) * 8] for _ in range((r["seasons"] + 3) // 4)]
    r["start"], r["built"], r["kinds"] = (n(6), n(3), [n(3) for _ in range(P.PENS)]) if r["left"] == 3 else (0, 1, [P.IGUANODON] + [P.NO_KIND] * (P.PENS - 1))
    r["events"] = []
    for season in range(r["start"], r["seasons"]):
        while n(1):
            e = dict(season=season, what=n(3))
            if e["what"] != PEN:
                e["pen"] = n(3)
            if e["what"] == BUY:
                e["kind"] = n(3)
            if e["what"] == ESCAPE:
                e.update(answer=n(2), hurt=n(2), out=n(3))
            r["events"].append(e)
    return r


def main():
    if sys.argv[1:] == ["check"]:
        now = fingerprint(edition_data())
        if now != EDITIONS[EDITION]:
            sys.exit(f"The rules are not those of edition {EDITION} ({now}). See the top of this file.")
        print(f"the rules are those of edition {EDITION}")
    elif len(sys.argv) == 2 and sys.argv[1][:1] == GAME:
        print(json.dumps(unpack(sys.argv[1]), indent=1))
    else:
        sys.exit(__doc__)


if __name__ == "__main__":
    main()
