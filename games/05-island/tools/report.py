"""The report of a finished game: what its link holds after the #.

    python3 tools/report.py LINK         read one back
    python3 tools/report.py check        have the rules changed since the edition they are known by?

The report page (site/island in the reports repo) reads the same letters. The
cartridge makes them too: Recorded, below, is the Python version of the
game with the notes it takes.

The first letter is the game: I is Island. Then a string of bits, high bit
first, five to a letter, 0s to the end of the last letter. The letters are 0 to
9 and A to V, for 0 to 31.

  3      the edition of the rules (EDITION)
  2      the level: 0 easy, 1 normal, 2 hard
  2      how it ended: 0 recalled, 1 ten years served, 2 resigned, 3 sent home
  6      the seasons it ran, n. The last is not a whole one if he resigned or was sent home
  3      what was left out to make it fit: 0 nothing; 1 the food is of every second season
         and the books are of every second year; 2 the same, the mood is of every second
         season, the people are of every year, and what spoiled is not told square by square;
         3 the same, and what broke is not told square by square; 4 the same, only the last
         building on each square is told of, and of its hand only the wages; 5 the same, only
         what stood at the end is told of, no hand's wages, and the mood and food are of every year
  14     the cash at the end, in tens of dollars
  12     the debt at the end, in tens of dollars
  7      the people at the end
  9      the food at the end
  7      the mood at the end
  1      was the till ever short? If so 6 bits how many seasons, and 6 the first of them, 1 to 40
  1      did they ever go hungry? If so 9 bits how many weeks, and 6 the first season, 1 to 40
  6      the weeks with too few roofs, in eights
  1      did the hands ever stop work, for the mood? If so 6 bits how many weeks, in eights and never 0
  7      the weeks buildings lay broken, added up, in eights
  1      was food ever lost because the stores were full? If so 9 bits how much, in 20s
  1      was there ever more money than the till holds? If so 16 bits, what was lost, in tens of dollars
  12     all that mending cost, in tens of dollars
  7      the storms
  6      those that a sea wall stopped
  7      the buildings storms broke, sea walls not counted
  11     the times what was made was left to spoil
  6 x 11 the times gathered: by hands from farms, boats and workshops, then by the governor
  1      was a building ever pulled down?
  1      was anything broken at the end?
  30 x   for each square, row by row: a 1 for each building there has been, and what
         follows, then a 0. If none was ever pulled down there is no 0 after a building
           1   on the shore: a boat or a sea wall. On land 2 bits: a farm, houses, a workshop, a clinic
           6   the season it was built in, 0 to 39
           8   only if one was ever pulled down: a 0, or a 1, 6 bits the season it went and 1
               bit, was it broken then
           1   only if anything was broken at the end, and this was not pulled down: was this?
           For a farm, a boat or a workshop:
           1   did a hand ever work here? If so
               1 bit, was he first hired in the season it was built, and if not 6 bits, the season
               1 bit, was he kept on from then on, and if not 7 bits, the wages paid
           5   was anything left to spoil here? If so 4 bits, how often: 1 to 8, then 9 to
               16, 17 to 24 and so on. Only if what is left out is 0 or 1
           For any, if what is left out is 0, 1 or 2:
           1   did a storm ever break it? 0 for never, 1 and 0 for once, 1, 1 and 0 for twice; or
               1, 1, 1 and 2 bits, 3 to 6 times, and 6 is 6 or more
         If what is left out is 4 there is for the hand only a 0, or a 1 and 7 bits, the wages
         paid. If it is 5 there is nothing for the hand, and no 8 bits for what was pulled down
  36     only if what is left out is 4 or 5 and one was pulled down: 7 bits, the buildings not told
         of; 15 what they cost less what they fetched, and 14 their upkeep and hands, in tens of dollars
  14     only if what is left out is 5: the wages of the hands where buildings stood at the end, in tens
  15     only if what is left out is 2 or more: all the taxes, in tens of dollars
  then   for each season but the first, the rate of tax: a 0 if it is the one before, or a 1
         and 2 bits. If what is left out is 5, always the 2 bits and nothing else
  then   as every season ended but the one the game ended in, the people: 3 bits, one lost to
         five more as 0 to 6, or 7 and 5 bits, the change and 16. If they are of every year
         it is 7 bits, the people
  then   as every season ended (every second, or year), the mood: a 0 if it is what the tax alone would have made of it,
         fed and housed; 1 and 0 if it is as it was; or 1, 1 and 4 bits, the mood in 7s.
         It is never more than 3 out
  then   as every season ended (every second, or year), the food, 4 bits in 27s
  then   as every year ended (every second), but not the one the game ended in: 6 bits the
         cash, 0 to 31 in $200s, and from 32 up $6,400 and $3,000 more for each; a 0 if
         nothing was owed, or a 1 and 5 bits, the debt in $400s
  5      a check: from 0, for every five bits before it, five times what it was and
         those bits, the low 5. One wrong letter always shows

Rounded to the nearest, unless it says otherwise. What does not fit in its bits is the most they hold.

The notes are sums. Every one is added to on the tick the thing happens, and nothing is looked
back at. The interest is not sent: it is what is left when all the rest is known.
"""
import hashlib
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "sims"))
import island_model as F        # noqa: E402

GAME, MOST = "I", 183
LETTERS = "0123456789ABCDEFGHIJKLMNOPQRSTUV"
ENDS = {"recalled": 0, "survived": 1, "resigned": 2, "sent home": 3}
EDITION = 2             # 2 since 30 December 2026: storms cross every row, and their chances are a little less
EDITIONS = {1: "26714dda2de65cb0", 2: "dec01755d07fe35e"}
MAKERS = (F.FARM, F.BOAT, F.WORKSHOP)
PAID_MOST = 255         # the wages one building's note has room for: it takes a hand hired and let go hundreds of times
LAND, SHORE = (F.FARM, F.HOUSES, F.WORKSHOP, F.CLINIC), (F.BOAT, F.WALL)


def edition_data():
    """What the page needs of the rules."""
    return dict(kinds=[[k[0].capitalize(), *k[1:]] for k in F.KINDS_TABLE], tax=F.TAX, taxMood=F.TAX_MOOD, rate=F.START_TAX, debt=F.START_DEBT, given=[[F.START_HOUSES, F.HOUSES], [F.START_FARM, F.FARM]], people=16, food=60, mood=F.START_MOOD,
                room=[F.CAMP_ROOM, F.HOUSE_ROOM, F.PEOPLE_MAX], eats=4, perHand=F.HAND_PEOPLE, stores=F.FOOD_MAX, grow=F.GROW_MOOD, restless=F.RESTLESS, content=F.CONTENT, till=F.MONEY_MAX, stormy=F.STORM_CHANCE, rainy=F.RAIN_CHANCE,
                levels=[dict(cash=lv["cash"], credit=lv["credit"], storm=lv["storm"], rain=lv["rain"], due=lv["due"]) for lv in F.LEVELS], rankPeople=F.RANK_PEOPLE, rankWorth=F.RANK_WORTH, ranks=[r.capitalize() for r in F.RANKS])


def fingerprint(data):
    return hashlib.sha256(json.dumps(data, sort_keys=True).encode()).hexdigest()[:16]


class Building:
    """The notes on one building. A cartridge keeps them in rows, one byte a note."""
    __slots__ = ("sq", "kind", "built", "gone", "ruin", "first", "hires", "paid", "broke", "spoiled", "wreck")

    def __init__(self, sq, kind, season):
        self.sq, self.kind, self.built = sq, kind, season
        self.gone, self.ruin = None, False                  # the season it was pulled down, and was it broken then
        self.first, self.hires, self.paid = None, 0, 0      # the season a hand was first hired here, how many times one was, and the wages paid
        self.broke = self.spoiled = 0                       # times a storm broke it, and times what it made was left to spoil
        self.wreck = False                                  # broken when the game ended


class Notes:
    """Kept apart from the game, so that no name in it can be taken for one of the game's."""

    def __init__(self):
        self.buildings, self.at = [], [None] * F.SQUARES    # all there have been, and the one on each square now
        self.by_hand, self.by_self = [0, 0, 0], [0, 0, 0]   # times gathered, by farm, boat and workshop
        self.wasted, self.full = 0, 0                       # food the stores and money the till had no room for
        self.mends, self.mending = 0, 0                     # times, and dollars
        self.storms, self.stopped, self.lay = 0, 0, 0       # storms, those a wall stopped, and weeks buildings lay broken, added up
        self.broke = [0] * 10                               # buildings broken in each year, sea walls not counted
        self.hungry, self.crowded, self.idle = [], 0, 0     # the seasons of the hungry weeks; weeks with too few roofs; weeks the hands would not work
        self.shorts, self.ends, self.rates = [], [], []
        self.hiring = self.governor = False


class Recorded(F.Island):
    """The game, taking the notes the report needs. The rules are not touched."""

    def __init__(self, *a, **k):
        self.notes = Notes()
        super().__init__(*a, **k)
        for sq in (F.START_HOUSES, F.START_FARM):
            self._note(sq)

    def _note(self, sq):
        b = Building(sq, self.kind[sq], self.season)
        self.notes.buildings.append(b)
        self.notes.at[sq] = b

    def build(self, sq, kind):
        ok = super().build(sq, kind)
        if ok:
            self._note(sq)
        return ok

    def pull_down(self, sq):
        n, b, was, broken = self.notes, self.notes.at[sq], self.cash, self.broken[sq]
        ok = super().pull_down(sq)
        if ok:
            b.gone, b.ruin = self.season, broken
            n.full += was + (0 if broken else F.resale(b.kind)) - self.cash
            n.at[sq] = None
        return ok

    def set_hand(self, sq, on):
        n = self.notes
        n.hiring = True
        ok = super().set_hand(sq, on)
        n.hiring = False
        if ok and on:
            b = n.at[sq]
            b.hires += 1
            b.paid = min(PAID_MOST, b.paid + 1)
            if b.first is None:
                b.first = self.season
        return ok

    def _pay(self, amount):                     # mending and a new hand's first wage are paid this way
        super()._pay(amount)
        if not self.notes.hiring:
            self.notes.mending += amount
            self.notes.mends += 1

    def _governor(self, stick, fire):
        self.notes.governor = True
        worked = super()._governor(stick, fire)
        self.notes.governor = False
        return worked

    def _gather(self, sq):
        n, food, cash, times = self.notes, self.food, self.cash, self.gathered
        super()._gather(sq)
        if self.gathered == times:
            return
        kind = self.kind[sq]
        (n.by_self if n.governor else n.by_hand)[MAKERS.index(kind)] += 1
        much = F.KINDS_TABLE[kind][5]
        if kind == F.WORKSHOP:
            n.full += cash + much - self.cash
        else:
            n.wasted += food + much - self.food

    def _row(self):
        base, spoiled = self.turn * F.COLS, self.spoiled
        old = [sq for sq in range(base, base + F.COLS) if self.grow[sq] == F.SPOIL - 1]
        super()._row()
        if self.spoiled != spoiled:
            for sq in old:
                b = self.notes.at[sq]
                if self.grow[sq] == 0 and not (self.hand[sq] and self.mood >= F.RESTLESS):
                    b.spoiled += 1

    def _under(self):
        n, sq, storm = self.notes, self.cloud_row * F.COLS + self.cloud_col, self.cloud == 2
        n.storms += storm and self.cloud_col == (0 if self.cloud_dir == 1 else F.COLS - 1)
        was = self.broken[sq]
        super()._under()
        if self.broken[sq] and not was:
            n.at[sq].broke += 1
            if self.kind[sq] == F.WALL:
                n.stopped += 1
            else:
                n.broke[self.season // 4] += 1

    def _week(self):
        n, need = self.notes, self.people >> F.EATS_SHIFT
        if self.food < need:
            n.hungry.append(self.season)
        people = self.people - (self.food < need and self.people > 1)
        n.crowded += people > self.room()
        n.lay += sum(self.broken)
        n.idle += self.mood < F.RESTLESS and any(self.hand)
        super()._week()

    def _season_end(self):
        n, was, season = self.notes, self.short, self.season
        n.full += max(0, self.cash + self.taxes() - F.MONEY_MAX)
        for sq, b in enumerate(n.at):
            if b and self.hand[sq]:
                b.paid = min(PAID_MOST, b.paid + 1)
        n.rates.append(self.tax)
        self.short = False
        super()._season_end()
        if self.short:
            n.shorts.append(season)
        self.short = self.short or was
        n.ends.append([self.people, self.food, self.mood, self.cash, self.debt])


def facts(g):
    """The notes of a finished game, exact."""
    n, part = g.notes, g.over in ("resigned", "sent home")
    for sq, b in enumerate(n.at):
        if b:
            b.wreck = g.broken[sq]
    shops = n.by_hand[2] + n.by_self[2]
    return dict(level=g.level, over=ENDS[g.over], seasons=len(n.ends) + part, cash=g.cash, debt=g.debt, people=g.people, food=g.food, mood=g.mood, worth=g.worth(), rank=g.rank(), badges=g.badges(),
                rates=n.rates + ([g.tax] if part else []), ends=n.ends, bills=[t[2] for t in g.log], takings=[t[1] for t in g.log] + ([g.takings] if part else []), shops=shops * F.KINDS_TABLE[F.WORKSHOP][5], hungry=n.hungry, crowded=n.crowded, idle=n.idle, shorts=n.shorts,
                byHand=n.by_hand, bySelf=n.by_self, wasted=n.wasted, full=n.full, mends=n.mends, mending=n.mending, storms=n.storms, stopped=n.stopped, lay=n.lay, broke=n.broke, spoiled=g.spoiled, wrecks=g.wrecks,
                buildings=[{k: getattr(b, k) for k in Building.__slots__} for b in n.buildings], stands=g.kind)


def upkeep(b, whole):
    return F.KINDS_TABLE[b["kind"]][7] * max(0, (whole if b["gone"] is None else b["gone"]) - b["built"])


def always(b, whole):
    """The wages paid for a hand who was hired once and kept on: one as he starts, and one as each season ends."""
    return 1 + max(0, (whole if b["gone"] is None else b["gone"]) - b["first"])


def near(v, unit, most):
    return min(most, (v + unit // 2) // unit)


def stepped(v, unit, step, half):
    """0 to half - 1 in units; from half up, half units and so much more for each."""
    top = unit * half
    return near(v, unit, 2 * half - 1) if v < top - unit // 2 else min(2 * half - 1, half + max(0, v - top + step // 2) // step)


def unstepped(v, unit, step, half):
    return v * unit if v < half else half * unit + (v - half) * step


CASH = (200, 3000, 32)


def expected(mood, rates):
    """The mood after these seasons, if everybody is fed and housed and there is no clinic."""
    for rate in rates:
        mood = max(0, min(F.MOOD_MAX, mood + F.WEEKS * (F.TAX_MOOD[rate] + 1)))
    return mood


def check(fives):
    c = 0
    for v in fives:
        c = (5 * c + v) & 31
    return c


def write(f, left):
    out, n = [], f["seasons"]
    part = f["over"] in (ENDS["resigned"], ENDS["sent home"])
    whole = n - part                                        # the seasons that were paid for

    def put(v, k):
        assert 0 <= v < 1 << k, (v, k)
        out.append(f"{v:0{k}b}")

    def upto(v, k):
        put(min(v, (1 << k) - 1), k)

    def told(v, k, unit=1):                                 # was there any? And if so, how much
        put(int(v > 0), 1)
        if v:
            put(max(1, near(v, unit, (1 << k) - 1)), k)
    for v, k in ((EDITION, 3), (f["level"], 2), (f["over"], 2), (n, 6), (left, 3), (f["cash"] // 10, 14), (min(4095, f["debt"] // 10), 12), (f["people"], 7), (f["food"], 9), (f["mood"], 7)):
        put(v, k)
    told(len(f["shorts"]), 6)
    if f["shorts"]:
        put(f["shorts"][0] + 1, 6)
    told(len(f["hungry"]), 9)
    if f["hungry"]:
        put(f["hungry"][0] + 1, 6)
    put(near(f["crowded"], 8, 63), 6)
    told(f["idle"], 6, 8)
    put(near(f["lay"], 8, 127), 7)
    told(f["wasted"], 9, 20)
    told(f["full"] // 10, 16)
    for v, k in ((f["mending"] // 10, 12), (f["storms"], 7), (f["stopped"], 6), (f["wrecks"], 7), (f["spoiled"], 11)):
        upto(v, k)
    for v in f["byHand"] + f["bySelf"]:
        upto(v, 11)
    parted, wreck = any(b["gone"] is not None for b in f["buildings"]), any(b["wreck"] for b in f["buildings"])
    put(int(parted), 1)
    put(int(wreck), 1)
    untold = []
    for sq in range(F.SQUARES):
        here = [b for b in f["buildings"] if b["sq"] == sq]
        if left > 3:
            keep = [b for b in here[-1:] if left == 4 or b["gone"] is None]
            untold += here[:len(here) - len(keep)]
            here = keep
        for b in here:
            put(1, 1)
            put(*((SHORE.index(b["kind"]), 1) if F.is_shore(sq) else (LAND.index(b["kind"]), 2)))
            put(b["built"], 6)
            if parted and left < 5:
                put(int(b["gone"] is not None), 1)
                if b["gone"] is not None:
                    put(b["gone"], 6)
                    put(int(b["ruin"]), 1)
            if wreck and b["gone"] is None:
                put(int(b["wreck"]), 1)
            if b["kind"] in MAKERS:
                if left == 4:
                    told(b["paid"], 7)
                elif left < 4:
                    put(int(b["paid"] > 0), 1)
                    if b["paid"]:
                        put(int(b["first"] == b["built"]), 1)
                        if b["first"] != b["built"]:
                            put(b["first"], 6)
                        every = b["paid"] == always(b, whole)
                        put(int(every), 1)
                        if not every:
                            upto(b["paid"], 7)
                if left < 2:
                    put(int(b["spoiled"] > 0), 1)
                    if b["spoiled"]:
                        put(b["spoiled"] - 1 if b["spoiled"] < 9 else min(15, 7 + (b["spoiled"] - 1) // 8), 4)
            if left < 3:
                v = b["broke"]
                put(*((0, 1), (2, 2), (6, 3))[v] if v < 3 else (28 + min(3, v - 3), 5))
        if not here or parted and left < 4:
            put(0, 1)
    if left > 3 and parted:
        upto(len(untold), 7)
        upto(sum(F.KINDS_TABLE[b["kind"]][2] - (0 if b["ruin"] else F.resale(b["kind"])) for b in untold) // 10, 15)
        upto(sum(upkeep(b, whole) + b["paid"] * F.KINDS_TABLE[b["kind"]][6] for b in untold) // 10, 14)
    if left == 5:
        upto(sum(b["paid"] * F.KINDS_TABLE[b["kind"]][6] for b in f["buildings"] if b["gone"] is None) // 10, 14)
    if left > 1:
        put(sum(e[0] * F.TAX[r] for e, r in zip(f["ends"], f["rates"])) // 10, 15)
    rates = f["rates"]
    for k in range(1, n):
        if left < 5:
            put(int(rates[k] != rates[k - 1]), 1)
        if left == 5 or rates[k] != rates[k - 1]:
            put(rates[k], 2)
    was = 16
    for k in range(1, n) if left < 2 else ():
        now = f["ends"][k - 1][0]
        put(now - was + 1 if -1 <= now - was <= 5 else 7, 3)
        if not -1 <= now - was <= 5:
            put(now - was + 16, 5)
        was = now
    for k in range(4, n, 4) if left > 1 else ():
        put(f["ends"][k - 1][0], 7)
    was, step = F.START_MOOD, (1, 1, 2, 2, 2, 4)[left]
    for k in range(step, n, step):
        now, tax = f["ends"][k - 1][2], expected(was, rates[k - step:k])
        if abs(now - tax) <= 3:
            put(0, 1)
            was = tax
        elif abs(now - was) <= 3:
            put(2, 2)
        else:
            put(3, 2)
            put(near(now, 7, 14), 4)
            was = near(now, 7, 14) * 7
    step = (1, 2, 2, 2, 2, 4)[left]
    for k in range(step, n, step):
        put(near(f["ends"][k - 1][1], 27, 15), 4)
    step = 8 if left else 4
    for k in range(step, n, step):
        cash, debt = f["ends"][k - 1][3:]
        put(stepped(cash, *CASH), 6)
        told(debt, 5, 400)
    bits = "".join(out)
    bits += "0" * (-len(bits) % 5)
    fives = [int(bits[i:i + 5], 2) for i in range(0, len(bits), 5)]
    return fives + [check(fives)]


def pack(f):
    """The link's letters, with as little left out as will fit."""
    for left in range(6):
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

    def told(k, unit=1):
        return n(k) * unit if n(1) else 0
    if n(3) != EDITION:
        raise ValueError("another edition")
    r = dict(level=n(2), over=n(2), seasons=n(6), left=n(3), cash=n(14) * 10, debt=n(12) * 10, people=n(7), food=n(9), mood=n(7), short=0, shortFirst=0, hungry=0, hungryFirst=0)
    left, whole = r["left"], r["seasons"] - (r["over"] in (ENDS["resigned"], ENDS["sent home"]))
    for k, many in (("short", 6), ("hungry", 9)):
        if n(1):
            r[k], r[k + "First"] = n(many), n(6)
    r.update(crowded=n(6) * 8, idle=told(6, 8), lay=n(7) * 8, wasted=told(9, 20), full=told(16, 10), mending=n(12) * 10, storms=n(7), stopped=n(6), wrecks=n(7), spoiled=n(11), byHand=[n(11) for _ in range(3)], bySelf=[n(11) for _ in range(3)])
    parted, wreck, r["buildings"] = n(1), n(1), []
    for sq in range(F.SQUARES):
        while n(1):
            b = dict(sq=sq, kind=SHORE[n(1)] if F.is_shore(sq) else LAND[n(2)], built=n(6), gone=None, ruin=False, wreck=False, first=None, paid=0, spoiled=None, broke=None)
            if parted and left < 5 and n(1):
                b.update(gone=n(6), ruin=bool(n(1)))
            if wreck and b["gone"] is None:
                b["wreck"] = bool(n(1))
            if b["kind"] in MAKERS:
                if left == 4:
                    b["paid"] = told(7)
                elif left < 4 and n(1):
                    b["first"] = b["built"] if n(1) else n(6)
                    b["paid"] = always(b, whole) if n(1) else n(7)
                if left < 2:
                    v = n(4) + 1 if n(1) else 0
                    b["spoiled"] = v if v < 9 else 8 * (v - 8) + 4
            if left < 3:
                b["broke"] = 0
                while b["broke"] < 3 and n(1):
                    b["broke"] += 1
                if b["broke"] == 3:
                    b["broke"] += n(2)
            r["buildings"].append(b)
            if not parted or left > 3:
                break
    if left > 3 and parted:
        r["untold"] = dict(number=n(7), cost=n(15) * 10, ran=n(14) * 10)
    if left == 5:
        r["wages"] = n(14) * 10
    if left > 1:
        r["taxes"] = n(15) * 10
    r["rates"] = rates = [F.START_TAX]
    for _ in range(1, r["seasons"]):
        rates.append(n(2) if left == 5 or n(1) else rates[-1])
    was, step, r["peoples"], r["moods"] = 16, 4 if left > 1 else 1, [], []
    for k in range(step, r["seasons"], step):
        if step == 1:
            v = n(3)
            was += v - 1 if v < 7 else n(5) - 16
        else:
            was = n(7)
        r["peoples"].append([k, was])
    was, step = F.START_MOOD, (1, 1, 2, 2, 2, 4)[left]
    for k in range(step, r["seasons"], step):
        if not n(1):
            was = expected(was, rates[k - step:k])
        elif n(1):
            was = n(4) * 7
        r["moods"].append([k, was])
    step = (1, 2, 2, 2, 2, 4)[left]
    r["foods"] = [[k, n(4) * 27] for k in range(step, r["seasons"], step)]
    step = 8 if left else 4
    r["books"] = [[k, unstepped(n(6), *CASH), told(5, 400)] for k in range(step, r["seasons"], step)]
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
