"""The report of a finished game: what its link holds after the #.

    python3 tools/report.py LINK         read one back
    python3 tools/report.py check        have the rules changed since the edition they are known by?

The report page (site/airfield in the reports repo) reads the same letters. The
cartridge is to make them too: Recorded, below, is the Python version of the
game with the notes it will take.

The first letter is the game: L is Airfield, for landing. F was taken. Then a
string of bits, high bit first, five to a letter, 0s to the end of the last
letter. The letters are 0 to 9 and A to V, for 0 to 31.

  3      the edition of the rules (EDITION)
  2      the level: 0 easy, 1 normal, 2 hard
  2      how it ended: 0 closed, 1 still open, 2 sold
  6      the seasons it ran, n. The last is not a whole one if it was sold
  1      what was left out to make it fit: 0 nothing, 1 the books are of every second year
  14     the cash at the end, in tens of dollars
  11     the debt at the end, in tens of dollars
  8      the field's name at the end, 0 to 255
  6, 6   how many seasons the till could not pay in full, and the first of them, 1 to 40, or 0
  3 x 10 the planes that landed: lights, twins, liners. The fees follow from them
  11     the fuel sold, in fours of units
  11     how much of that the hand sold, the same
  11     the fuel ordered, the same
  10     what repairs paid, in fifties of dollars
  6      the boxes of parts ordered, in lots of four
  12     what the hangars took, in tens of dollars
  3 x 6  the planes that left without what they came for: no parts in the shed, no fuel
         in the tank, or nobody came in time. 63 at most
  11     the planes that flew on because every place was taken
  7      and because the grass was too long, 127 at most
  5 x 9  what the planes at the second to the sixth parking place paid, in $100s. The first took the rest
  n x    for every season: 6 bits the takings, 0 to 31 in $100s, and from 32 up $3,200 and
         $300 more for each; 1 bit, did a hand work in it; and for each thing built in it
         a 1 and two bits (0 a place, 1 a hangar, 2 a tank, 3 a runway), then a 0
  then   for every year begun:
           7   the planes that landed, 127 at most
           5   those that flew on because every place was taken: 0 to 7, and from 8 up 8 and
               8 more for each
           3   and because of the grass: 0, or how many bits the number has, 7 at most. So 1,
               then 2 or 3, 4 to 7, and on to 64 or more
           4   those that left without what they came for: 0 to 9, and from 10 up 10 and 4 more
  then   as every year ended (every second, if so left out), but not the one the game
         ended in: 6 bits the cash, 0 to 31 in $200s, and from 32 up $6,400 and $1,300
         more for each; 5 bits the debt, in $400s
  then   for each hangar there is at the end, from the left: 8 bits what it took, in $100s
  5      a check: from 0, for every five bits before it, five times what it was and
         those bits, the low 5. One wrong letter always shows

Rounded to the nearest, except the planes of each year in steps, which are cut down.
With everything built and forty seasons run it is 875 bits with the books of every
second year, so it always fits in the 910 there are.

The notes are sums. A payment is added to three of them at most, on the tick it is
made, and nothing is looked back at.
"""
import hashlib
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "sims"))
import field_model as F         # noqa: E402

GAME, MOST = "L", 183
LETTERS = "0123456789ABCDEFGHIJKLMNOPQRSTUV"
ENDS = {"closed": 0, "survived": 1, "sold": 2}
PLACE, HANGAR, TANK, RUNWAY = range(4)
NO_PARTS, NO_FUEL, NOBODY = range(3)
LANDED, FULL, GRASS, LOST = range(4)        # what is counted year by year
EDITION = 1
EDITIONS = {1: "15708e3d4e6361c1"}


def edition_data():
    """What the page needs of the rules."""
    return dict(planes=[[p[0].title(), *p[2:]] for p in F.PLANES], sell=F.FUEL_SELL, buy=F.FUEL_BUY, lot=F.PARTS_LOT, parts=F.PARTS_COST, tanks=F.TANKS, tank=F.TANK_COST, mix=F.MIX,
                runways=[r.capitalize() for r in F.RUNWAYS], runway=F.RUNWAY_COST, pave=F.RUNWAY_UPKEEP, place=[F.PLACE_COST, F.PLACE_UPKEEP], hangar=[F.HANGAR_COST, F.HANGAR_UPKEEP],
                tanked=F.TANK_UPKEEP, wage=F.HAND_WAGE, places=[F.START_PLACES, F.PLACES], air=F.SEASON_AIR, debt=F.START_DEBT, lease=F.LEASE,
                levels=[dict(cash=lv["cash"], credit=lv["credit"], year=lv["year"]) for lv in F.LEVELS], worth=F.RANK_WORTH, sold=F.SOLD_RANK, ranks=[r.capitalize() for r in F.RANKS])


def fingerprint(data):
    return hashlib.sha256(json.dumps(data, sort_keys=True).encode()).hexdigest()[:16]


class Recorded(F.Field):
    """The game, taking the notes the report needs. The rules are not touched."""

    def __init__(self, *a, **k):
        self.kinds = [0, 0, 0]                              # planes landed
        self.sold = self.hand_sold = self.bought = 0        # fuel, in units
        self.repairs = self.lots = 0
        self.sheds = [0] * F.PLACES                         # what the hangar over each place took
        self.spots = [0] * F.PLACES                         # and all that the planes at each place paid
        self.why = [0, 0, 0]
        self.years = [[0, 0, 0, 0] for _ in range(10)]
        self.built = []                                     # (season, what)
        self.helped = [0] * F.SEASONS
        self.shorts, self.ends, self.by_hand = [], [], False
        super().__init__(*a, **k)

    def count(self, what):
        self.years[self.season // 4][what] += 1

    def _build(self, what, ok):
        if ok:
            self.built.append((self.season, what))
        return ok

    def build_place(self):
        return self._build(PLACE, super().build_place())

    def build_hangar(self):
        return self._build(HANGAR, super().build_hangar())

    def build_tank(self):
        return self._build(TANK, super().build_tank())

    def build_runway(self):
        return self._build(RUNWAY, super().build_runway())

    def order_fuel(self):
        ok = super().order_fuel()
        if ok:
            self.bought += self.fuel_coming
        return ok

    def order_parts(self):
        ok = super().order_parts()
        self.lots += ok
        return ok

    def set_hand(self, on):
        ok = super().set_hand(on)
        if self.hand:
            self.helped[self.season] = 1
        return ok

    def _done(self, i, what):
        was, kind = self.want[i], self.plane[i]
        super()._done(i, what)
        if self.want[i] == was:
            return
        if what == "mend":
            paid = F.PLANES[kind][4]
            self.repairs += paid
        else:
            takes = F.PLANES[kind][3]
            paid = takes * F.FUEL_SELL
            self.sold += takes
            if self.by_hand:
                self.hand_sold += takes
        self.spots[i] += paid

    def _parked(self, i):
        kind, want, lost = self.plane[i], self.want[i], self.lost
        self.by_hand = True
        super()._parked(i)
        self.by_hand = False
        if kind == F.NO_PLANE or self.plane[i] != F.NO_PLANE:
            return
        if self.lost > lost:                                # it has gone without what it came for
            self.count(LOST)
            mend = want & F.WANT_MEND
            self.why[NO_PARTS if mend and not self.parts else NO_FUEL if not mend and self.fuel < F.PLANES[kind][3] else NOBODY] += 1
        elif i < self.hangars:
            self.sheds[i] += F.PLANES[kind][6]
            self.spots[i] += F.PLANES[kind][6]

    def _sky(self):
        kind, parked, away = self.air, list(self.plane), self.away
        super()._sky()
        if kind != F.NO_PLANE and self.air == F.NO_PLANE:   # it is down
            i = next(i for i in range(F.PLACES) if self.plane[i] != parked[i])
            self.kinds[kind] += 1
            self.spots[i] += F.PLANES[kind][2]
            self.count(LANDED)
        elif self.away > away:
            self.count(GRASS if self.runway < 2 and self.rough >= F.ROUGH_MAX else FULL)

    def _season_end(self):
        season, was = self.season, self.short
        self.short = False
        super()._season_end()
        if self.short:
            self.shorts.append(season)
        self.short = self.short or was
        self.ends.append([self.cash, self.debt, self.name])
        if self.hand and not self.over:
            self.helped[self.season] = 1


def facts(g):
    """The notes of a finished game, exact."""
    takings = [t[1] for t in g.log] + ([g.takings] if g.over == "sold" else [])
    n = len(takings)
    years = g.years[:(n + 3) // 4]
    return dict(level=g.level, over=ENDS[g.over], seasons=n, takings=takings, cash=g.cash, debt=g.debt, worth=g.worth(), name=g.name, shorts=g.shorts, ends=g.ends, bills=[t[2] for t in g.log],
                kinds=g.kinds, sold=g.sold, hand=g.hand_sold, bought=g.bought, repairs=g.repairs, lots=g.lots, sheds=g.sheds[:g.hangars], hangars=sum(g.sheds), why=g.why,
                full=sum(y[FULL] for y in years), grass=sum(y[GRASS] for y in years), spots=g.spots, helped=g.helped[:n], built=g.built, years=years,
                end=[g.places, g.hangars, g.tank, g.runway], rank=g.rank(), badges=g.badges(), served=g.served, lost=g.lost, away=g.away)


def near(v, unit, most):
    return min(most, (v + unit // 2) // unit)


def stepped(v, unit, step, half):
    """0 to half - 1 in units; from half up, half units and so much more for each."""
    top = unit * half
    return near(v, unit, 2 * half - 1) if v < top - unit // 2 else min(2 * half - 1, half + max(0, v - top + step // 2) // step)


def unstepped(v, unit, step, half):
    return v * unit if v < half else half * unit + (v - half) * step


def coarse(v, exact, step, most):
    """Cut down: itself below exact, then exact and so many more for each."""
    return v if v < exact else min(most, exact + (v - exact) // step)


def uncoarse(v, exact, step):
    return v if v < exact else exact + (v - exact) * step


def doubled(v):
    return min(7, v.bit_length())


def undoubled(v):
    return 1 << v - 1 if v else 0


TOOK, CASH = (100, 300, 32), (200, 1300, 32)
YEARS = [(7, 127, 1), (5, 8, 8), (3, 0, 0), (4, 10, 4)]     # bits, exact below, step. The grass goes by doubling


def check(fives):
    c = 0
    for v in fives:
        c = (5 * c + v) & 31
    return c


def write(f, left):
    out = []

    def put(v, k):
        assert 0 <= v < 1 << k, (v, k)
        out.append(f"{v:0{k}b}")
    for v, k in ((EDITION, 3), (f["level"], 2), (f["over"], 2), (f["seasons"], 6), (left, 1), (f["cash"] // 10, 14), (f["debt"] // 10, 11), (f["name"], 8), (len(f["shorts"]), 6),
                 (f["shorts"][0] + 1 if f["shorts"] else 0, 6), *((v, 10) for v in f["kinds"]), (f["sold"] // 4, 11), (f["hand"] // 4, 11), (f["bought"] // 4, 11), (f["repairs"] // 50, 10),
                 (f["lots"], 6), (f["hangars"] // 10, 12), *((min(63, v), 6) for v in f["why"]), (f["full"], 11), (min(127, f["grass"]), 7), *((near(v, 100, 511), 9) for v in f["spots"][1:])):
        put(v, k)
    for season, took in enumerate(f["takings"]):
        put(stepped(took, *TOOK), 6)
        put(f["helped"][season], 1)
        out.extend(f"1{what:02b}" for when, what in f["built"] if when == season)
        out.append("0")
    for y in f["years"]:
        for v, (k, exact, step) in zip(y, YEARS):
            put(coarse(v, exact, step, (1 << k) - 1) if step else doubled(v), k)
    step = 8 if left else 4
    for k in range(step, f["seasons"], step):
        cash, debt, _ = f["ends"][k - 1]
        put(stepped(cash, *CASH), 6)
        put(near(debt, 400, 31), 5)
    for v in f["sheds"]:
        put(near(v, 100, 255), 8)
    bits = "".join(out)
    bits += "0" * (-len(bits) % 5)
    fives = [int(bits[i:i + 5], 2) for i in range(0, len(bits), 5)]
    return fives + [check(fives)]


def pack(f):
    """The link's letters, with the books of every year if they fit."""
    for left in (0, 1):
        fives = write(f, left)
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
    r = dict(level=n(2), over=n(2), seasons=n(6), left=n(1), cash=n(14) * 10, debt=n(11) * 10, name=n(8), short=n(6), first=n(6), kinds=[n(10) for _ in range(3)], sold=n(11) * 4,
             hand=n(11) * 4, bought=n(11) * 4, repairs=n(10) * 50, lots=n(6), hangars=n(12) * 10, why=[n(6) for _ in range(3)], full=n(11), grass=n(7), spots=[n(9) * 100 for _ in range(F.PLACES - 1)])
    r["spots"].insert(0, sum(n * p[2] for n, p in zip(r["kinds"], F.PLANES)) + r["sold"] * F.FUEL_SELL + r["repairs"] + r["hangars"] - sum(r["spots"]))
    r["takings"], r["helped"], r["built"], sheds = [], [], [], 0
    for season in range(r["seasons"]):
        r["takings"].append(unstepped(n(6), *TOOK))
        r["helped"].append(n(1))
        while n(1):
            r["built"].append((season, n(2)))
            sheds += r["built"][-1][1] == HANGAR
    r["years"] = [[uncoarse(n(k), exact, step) if step else undoubled(n(k)) for k, exact, step in YEARS] for _ in range((r["seasons"] + 3) // 4)]
    step = 8 if r["left"] else 4
    r["books"] = [[k, unstepped(n(6), *CASH), n(5) * 400] for k in range(step, r["seasons"], step)]
    r["sheds"] = [n(8) * 100 for _ in range(sheds)]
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
