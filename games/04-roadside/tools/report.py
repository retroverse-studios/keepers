"""The report of a finished game: what its link holds after the #.

    python3 tools/report.py LINK         read one back
    python3 tools/report.py check        have the rules changed since the edition they are known by?

The report page (site/roadside in the reports repo) reads the same letters. The
cartridge is to make them too: Recorded, below, is the Python version of the
game with the notes it will take.

The first letter is the game: R is Roadside. Then a string of bits, high bit
first, five to a letter, 0s to the end of the last letter. The letters are 0 to
9 and A to V, for 0 to 31.

  3      the edition of the rules (EDITION)
  2      the level: 0 easy, 1 normal, 2 hard
  2      how it ended: 0 closed, 1 still open, 2 sold
  6      the seasons it ran, n. The last is not a whole one if it was sold
  2      what was left out to make it fit: 0 nothing; 1 the books are of every second
         year; 2 the same, and the takings are of each year, not each season; 3 the same,
         only the last building on each lot is told of, and less about each
  14     the cash at the end, in tens of dollars
  12     the debt at the end, in tens of dollars
  7      the town's name at the end, 0 to 99 as the books show it
  1      was the till ever short? If so 6 bits how many seasons, and 6 the first of them, 1 to 40
  2      the billboards, and 6 bits for each: the season it was bought in, 0 to 39
  5      the season of the exit sign, less 19, or 0
  16     all that was taken, in tens of dollars
  15     all that restocking cost, in tens of dollars
  7      the times the keeper restocked a building, in 16s
  1      was there ever more money than the till holds? If so 16 bits, what was lost, in tens of dollars
  6 x 5  the cars that found none of a kind left in town, by kind, as "cars" below
  7, 7   the cars that found every one of a kind busy, and that wanted what the town had not got, in 40s
  1      was a building ever pulled down?
  12 x   for each lot, the far side first: a 1 for each building there has been, and what
         follows, then a 0. If none was ever pulled down there is no 0 after a building
           3   its kind
           6   the season it was built in, 0 to 39
           7   only if one was ever pulled down: a 0, or a 1 and 6 bits, the season it went
           9   the cars served, in fours
           6   those that were on a second stop, in eights
           1   did a car ever give up waiting here? If so 5 bits, how many: 0 to 15, and from 16
               up 16 more for each
           1   did a hand ever work here? If so
               1 bit, was he first paid for the season it was built in, and if not 6 bits, the season
               1 bit, was one paid for every whole season from then on, and if not 6 bits, how many
               1 bit, did the keeper ever serve here himself, and if so 5 bits, his part of the
               cars, in 32nds
         If what is left out is 3: the served are 8 bits in eights, the second stops 5 bits in
         16s, the cars that gave up have their 5 bits always, and for the hands there are 6 bits
         only, the seasons one was paid for
  35     only if what is left out is 3 and one was pulled down: 6 bits, the buildings not told
         of; 15 what they cost less what they fetched, and 14 their upkeep and hands, in tens of dollars
  n x 6  the takings of every season, 0 to 31 in $200s, and from 32 up $6,400 and $800 more
         for each. If they are of each year: 7 bits, in $800s
  then   as every year ended (every second, if so left out), but not the one the game ended in:
         6 bits the cash, 0 to 31 in $200s, and from 32 up $6,400 and $3,000 more for each;
         a 0 if nothing was owed, or a 1 and 5 bits, the debt in $400s;
         a 1 if the name was 99, or a 0 and 4 bits, the name in 7s
  5      a check: from 0, for every five bits before it, five times what it was and
         those bits, the low 5. One wrong letter always shows

Rounded to the nearest, except the 32nds, which are cut down but never to 0. At its longest
it is 851 bits with all that may be left out left out, so it always fits in the 910 there are.

The notes are sums, 14 bytes for each building and about 200 for the rest. Every one
is added to on the tick the thing happens, and nothing is looked back at. The interest is not sent:
it is what is left when all the rest is known.
"""
import hashlib
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "sims"))
import road_model as F          # noqa: E402

GAME, MOST = "R", 183
LETTERS = "0123456789ABCDEFGHIJKLMNOPQRSTUV"
ENDS = {"closed": 0, "survived": 1, "sold": 2}
EDITION = 1
EDITIONS = {1: "ec4d96c9e3352638"}


def edition_data():
    """What the page needs of the rules."""
    return dict(kinds=[[k[0].capitalize(), *k[1:]] for k in F.KINDS_TABLE], needs=F.NEEDS, season=F.SEASON_ROAD, debt=F.START_DEBT, start=F.START_LOT, sign=[F.SIGN_COST, F.SIGN_UPKEEP, F.SIGNS_MAX], exit=[F.EXIT_YEAR, F.EXIT_COST],
                long=F.LONG_STREET, levels=[dict(cash=lv["start_cash"], credit=lv["credit"], year=lv["year"], exit=lv["exit"], rates=lv["rates"]) for lv in F.LEVELS], till=F.MONEY_MAX, worth=F.RANK_WORTH, ranks=[r.capitalize() for r in F.RANKS])


def fingerprint(data):
    return hashlib.sha256(json.dumps(data, sort_keys=True).encode()).hexdigest()[:16]


class Building:
    """The notes on one building. A cartridge keeps them in rows, one byte or two a note."""
    __slots__ = ("lot", "kind", "built", "gone", "served", "own", "second", "gave_up", "hands")

    def __init__(self, lot, kind, season):
        self.lot, self.kind, self.built, self.gone = lot, kind, season, None
        self.served = self.own = self.second = self.gave_up = 0     # cars: all, by the keeper himself, on a second stop, and those that drove off
        self.hands = []                                             # the seasons a hand was paid for here


class Notes:
    """Kept apart from the game, so that no name in it can be taken for one of the game's."""

    def __init__(self):
        self.buildings, self.at = [], [None] * F.LOTS                # all there have been, and the one on each lot now
        self.boards, self.exit = [], None                            # the seasons they were bought in
        self.sold_out = [0] * F.KINDS                                # cars that found none of a kind left, by kind
        self.none_here = self.busy = 0                               # cars that wanted what the town has not got, or found it busy
        self.restock, self.rounds, self.full = 0, 0, 0               # dollars, times, and what the till had no room for
        self.shorts, self.ends = [], []
        self.want, self.keeper = 0, False


class Recorded(F.Town):
    """The game, taking the notes the report needs. The rules are not touched."""

    def __init__(self, *a, **k):
        self.notes = Notes()
        super().__init__(*a, **k)
        self._note(F.START_LOT, F.GAS)

    def _note(self, lot, kind):
        b = Building(lot, kind, self.season)
        self.notes.buildings.append(b)
        self.notes.at[lot] = b

    def build(self, lot, kind):
        ok = super().build(lot, kind)
        if ok:
            self._note(lot, kind)
        return ok

    def pull_down(self, lot):
        wages, was, kind = self.wages(lot), self.cash, self.kind[lot]
        ok = super().pull_down(lot)
        if ok:
            n, b = self.notes, self.notes.at[lot]
            b.gone = self.season
            if wages:
                b.hands.append(self.season)
            n.full += was + F.resale(kind) - wages - self.cash
            n.at[lot] = None
        return ok

    def buy_sign(self):
        ok = super().buy_sign()
        if ok:
            self.notes.boards.append(self.season)
        return ok

    def buy_exit(self):
        ok = super().buy_exit()
        if ok:
            self.notes.exit = self.season
        return ok

    def _pay(self, amount):                     # only restocking is paid for this way
        super()._pay(amount)
        self.notes.restock += amount
        self.notes.rounds += 1

    def _keeper(self, stick, fire):
        self.notes.keeper = True
        super()._keeper(stick, fire)
        self.notes.keeper = False

    def _served(self, lot):
        n, b, was = self.notes, self.notes.at[lot], self.cash
        b.served += 1
        b.own += n.keeper
        b.second += self.second[lot]
        super()._served(lot)
        n.full += was + F.KINDS_TABLE[b.kind][3] - self.cash

    def _gave_up(self, lot):
        super()._gave_up(lot)
        self.notes.at[lot].gave_up += 1

    def _need(self):
        self.notes.want = kind = super()._need()
        return kind

    def _arrive(self):
        n, lost, cars = self.notes, self.lost, sum(w > 0 for w in self.wait)
        super()._arrive()
        if self.lost > lost:
            n.sold_out[n.want] += 1
        elif sum(w > 0 for w in self.wait) == cars:
            if n.want in self.kind:
                n.busy += 1
            else:
                n.none_here += 1

    def _season_end(self):
        season, was, n = self.season, self.short, self.notes
        for lot, b in enumerate(n.at):
            if b and self.wages(lot):
                b.hands.append(season)
        self.short = False
        super()._season_end()
        if self.short:
            n.shorts.append(season)
        self.short = self.short or was
        n.ends.append([self.cash, self.debt, self.name])


def upkeep(b, whole):
    return F.KINDS_TABLE[b["kind"]][7] * max(0, (whole if b["gone"] is None else b["gone"]) - b["built"])


def last_paid(b, whole):
    """One more than the last season a hand could be paid for here. One is paid off as his building comes down."""
    return whole if b["gone"] is None else b["gone"] + 1


def facts(g):
    """The notes of a finished game, exact."""
    n, sold = g.notes, g.over == "sold"
    takings = [t[1] for t in g.log] + ([g.takings] if sold else [])
    return dict(level=g.level, over=ENDS[g.over], seasons=len(takings), takings=takings, total=sum(takings), cash=g.cash, debt=g.debt, worth=g.worth(), name=g.name * 100 >> 8, shorts=n.shorts, bills=[t[2] for t in g.log],
                ends=[[c, d, v * 100 >> 8] for c, d, v in n.ends], boards=n.boards, exit=n.exit, restock=n.restock, rounds=n.rounds, full=n.full, soldOut=n.sold_out, busy=n.busy, noneHere=n.none_here, served=g.served, lost=g.lost,
                buildings=[{k: getattr(b, k) for k in Building.__slots__} for b in n.buildings], stands=g.kind, rank=g.rank(), badges=g.badges())


def near(v, unit, most):
    return min(most, (v + unit // 2) // unit)


def stepped(v, unit, step, half):
    """0 to half - 1 in units; from half up, half units and so much more for each."""
    top = unit * half
    return near(v, unit, 2 * half - 1) if v < top - unit // 2 else min(2 * half - 1, half + max(0, v - top + step // 2) // step)


def unstepped(v, unit, step, half):
    return v * unit if v < half else half * unit + (v - half) * step


TOOK, CASH, CARS = (200, 800, 32), (200, 3000, 32), (1, 16, 16)


def check(fives):
    c = 0
    for v in fives:
        c = (5 * c + v) & 31
    return c


def write(f, left):
    out, n = [], f["seasons"]
    whole = n - (f["over"] == ENDS["sold"])                 # the seasons that were paid for

    def put(v, k):
        assert 0 <= v < 1 << k, (v, k)
        out.append(f"{v:0{k}b}")
    for v, k in ((EDITION, 3), (f["level"], 2), (f["over"], 2), (n, 6), (left, 2), (f["cash"] // 10, 14), (min(4095, f["debt"] // 10), 12), (f["name"], 7), (int(bool(f["shorts"])), 1)):
        put(v, k)
    if f["shorts"]:
        put(len(f["shorts"]), 6)
        put(f["shorts"][0] + 1, 6)
    put(len(f["boards"]), 2)
    for v in f["boards"]:
        put(v, 6)
    put(0 if f["exit"] is None else f["exit"] - 19, 5)
    put(min(65535, f["total"] // 10), 16)
    put(min(32767, f["restock"] // 10), 15)
    put(near(f["rounds"], 16, 127), 7)
    put(int(f["full"] > 0), 1)
    if f["full"]:
        put(min(65535, f["full"] // 10), 16)
    for v in f["soldOut"]:
        put(stepped(v, *CARS), 5)
    put(near(f["busy"], 40, 127), 7)
    put(near(f["noneHere"], 40, 127), 7)
    parted = any(b["gone"] is not None for b in f["buildings"])
    put(int(parted), 1)
    untold = []
    for lot in range(F.LOTS):
        here = [b for b in f["buildings"] if b["lot"] == lot]
        if left == 3:
            untold += here[:-1]
            here = here[-1:]
        for b in here:
            put(1, 1)
            put(b["kind"], 3)
            put(b["built"], 6)
            if parted:
                put(int(b["gone"] is not None), 1)
                if b["gone"] is not None:
                    put(b["gone"], 6)
            put(near(b["served"], 8, 255) if left == 3 else near(b["served"], 4, 511), 8 if left == 3 else 9)
            put(near(b["second"], 16, 31) if left == 3 else near(b["second"], 8, 63), 5 if left == 3 else 6)
            if left < 3:
                put(int(b["gave_up"] > 0), 1)
            if left == 3 or b["gave_up"]:
                put(stepped(b["gave_up"], *CARS), 5)
            paid = b["hands"]
            if left == 3:
                put(len(paid), 6)
                continue
            worked = bool(paid) or b["own"] < b["served"]     # one may work, and the town be sold before he is paid
            put(int(worked), 1)
            if not worked:
                continue
            first = paid[0] if paid else n - 1
            every = max(0, last_paid(b, whole) - first)
            put(int(first == b["built"]), 1)
            if first != b["built"]:
                put(first, 6)
            put(int(len(paid) == every), 1)
            if len(paid) != every:
                put(len(paid), 6)
            put(int(b["own"] > 0), 1)
            if b["own"]:
                put(max(1, min(31, b["own"] * 32 // b["served"])), 5)
        if not here or parted and left < 3:
            put(0, 1)
    if left == 3 and parted:
        cost = sum(F.KINDS_TABLE[b["kind"]][2] - F.resale(b["kind"]) for b in untold)
        ran = sum(upkeep(b, whole) + len(b["hands"]) * F.KINDS_TABLE[b["kind"]][6] for b in untold)
        for v, k in ((len(untold), 6), (cost // 10, 15), (ran // 10, 14)):
            put(min(v, (1 << k) - 1), k)
    if left < 2:
        for v in f["takings"]:
            put(stepped(v, *TOOK), 6)
    else:
        for k in range(0, n, 4):
            put(near(sum(f["takings"][k:k + 4]), 800, 127), 7)
    step = 8 if left else 4
    for k in range(step, n, step):
        cash, debt, name = f["ends"][k - 1]
        put(stepped(cash, *CASH), 6)
        put(int(debt > 0), 1)
        if debt:
            put(near(debt, 400, 31), 5)
        put(int(name == 99), 1)
        if name != 99:
            put(near(name, 7, 15), 4)
    bits = "".join(out)
    bits += "0" * (-len(bits) % 5)
    fives = [int(bits[i:i + 5], 2) for i in range(0, len(bits), 5)]
    return fives + [check(fives)]


def pack(f):
    """The link's letters, with as little left out as will fit."""
    for left in range(4):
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
    r = dict(level=n(2), over=n(2), seasons=n(6), left=n(2), cash=n(14) * 10, debt=n(12) * 10, name=n(7), short=0, first=0)
    left, whole = r["left"], r["seasons"] - (r["over"] == ENDS["sold"])
    if n(1):
        r.update(short=n(6), first=n(6))
    r["boards"] = [n(6) for _ in range(n(2))]
    v = n(5)
    r.update(exit=v + 19 if v else None, total=n(16) * 10, restock=n(15) * 10, rounds=n(7) * 16, full=n(16) * 10 if n(1) else 0, soldOut=[unstepped(n(5), *CARS) for _ in range(F.KINDS)], busy=n(7) * 40, noneHere=n(7) * 40)
    parted, r["buildings"] = n(1), []
    for lot in range(F.LOTS):
        while n(1):
            b = dict(lot=lot, kind=n(3), built=n(6), gone=None)
            if parted and n(1):
                b["gone"] = n(6)
            b.update(served=n(8) * 8 if left == 3 else n(9) * 4, second=n(5) * 16 if left == 3 else n(6) * 8, gave_up=unstepped(n(5), *CARS) if left == 3 or n(1) else 0, first=None, paid=0, own=None)
            r["buildings"].append(b)
            if left == 3:
                b["paid"] = n(6)
                break
            if n(1):
                b["first"] = b["built"] if n(1) else n(6)
                b["paid"] = max(0, last_paid(b, whole) - b["first"]) if n(1) else n(6)
                b["own"] = n(5) / 32 if n(1) else 0
            if not parted:
                break
    if left == 3 and parted:
        r["untold"] = dict(number=n(6), cost=n(15) * 10, ran=n(14) * 10)
    if left < 2:
        r["takings"] = [unstepped(n(6), *TOOK) for _ in range(r["seasons"])]
    else:
        r["years"] = [n(7) * 800 for _ in range(0, r["seasons"], 4)]
    step = 8 if left else 4
    r["books"] = [[k, unstepped(n(6), *CASH), n(5) * 400 if n(1) else 0, 99 if n(1) else n(4) * 7] for k in range(step, r["seasons"], step)]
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
