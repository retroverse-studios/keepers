"""The report of a finished game: what its link holds after the #.

    python3 tools/report.py LINK         read one back
    python3 tools/report.py check        have the rules changed since the edition they are known by?

The report page (site/junction in the reports repo) reads the same letters. The
cartridge is to make them too: Recorded, below, is the Python version of the
game with the notes it will take.

The first letter is the game: J is Junction. Then a string of bits, high bit
first, five to a letter, 0s to the end of the last letter. The letters are 0 to
9 and A to V, for 0 to 31.

  3      the edition of the rules (EDITION)
  2      the level: 0 easy, 1 normal, 2 hard
  2      how it ended: 0 closed, 1 still running, 2 sold
  6      the seasons it ran, n. The last is not a whole one if it was sold
  2      what was left out to make it fit: 0 nothing; 1 the books are of every second
         year, and the standing of each year is not there; 2 the same, and the engines
         are of each year's end
  1      did an engine ever break down out on the line?
  14     the cash at the end, in tens of dollars
  11     the debt at the end, in tens of dollars
  6, 6   how many seasons the till could not pay in full, and the first of them, 1 to 40, or 0
  3 x 6  the season tracks 2, 3 and 4 were opened in, 1 to 40, or 0
  3 x 5  the engines bought: tank, goods, heavy. 31 at most
  3 x 5  the engines sold, the same
  15     all that was taken, in tens of dollars
  5 x 8  the wagons sold of each good, in fours
  11     the coal the engines burned, in tens of dollars
  9, 6, 6  the services, the breakdowns mended and the washouts mended
  4 x 8  the trips each track's train was sent on
  4 x 7  the weeks its engine stood at the platform, in fours
  4 x 6  the weeks it stood out on the line, broken down or at a washout, in twos
  5 x 7  what the glut took off the price at each place, in $200s
  x 20   what was sold where, the town first and mail first at each, leaving out the good
         a place makes: a 0 if it was under $50, or a 1 and 8 bits, 0 to 127 in $100s,
         and from 128 up $12,800 and $300 more for each
  n x    for every season: 6 bits the takings, 0 to 31 in $100s, and from 32 up $3,200 and
         $250 more for each; then 1 bit, are the engines not those of the season before, and
         if so two bits for each open track (0 none, 1 tank, 2 goods, 3 heavy) as it ended.
         A game begins with a tank engine on the first track. If so left out, the engines
         come only with the last season of each year and the last of the game
  then   for every year begun: 2 bits the breakdowns and 2 the washouts mended, 3 at most;
         and if nothing is left out 5 bits, the weeks engines stood at the platforms, in eights
  then   as every year ended (every second, if so left out), but not the one the game ended
         in: 6 bits the cash, 0 to 31 in $200s, and from 32 up $6,400 and $1,800 more for
         each; 5 bits the debt, in $400s
  if the engines are of each year's end: 8 bits, the season's wages paid, one for each engine
  5      a check: from 0, for every five bits before it, five times what it was and
         those bits, the low 5. One wrong letter always shows

Rounded to the nearest, except where it says at most, and the weeks, which are cut down.
At its longest it is 909 bits with all that may be left out left out, so it always fits
in the 910 there are.

The notes are sums. A wagon sold is added to four of them, on the tick it is sold, and
nothing is looked back at. A week is counted when an engine has stood for 64 ticks, not
always together, so each track has a small counter for each of the two kinds of standing.
"""
import hashlib
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "sims"))
import line_model as F          # noqa: E402

GAME, MOST = "J", 183
LETTERS = "0123456789ABCDEFGHIJKLMNOPQRSTUV"
ENDS = {"closed": 0, "survived": 1, "sold": 2}
CELLS = [(p, g) for p in range(5) for g in range(5) if F.BASE[p][g]]        # what can be sold where
EDITION = 1
EDITIONS = {1: "255965a5c665993c"}


def edition_data():
    """What the page needs of the rules."""
    return dict(goods=[g.capitalize() for g in F.GOODS], places=[p.capitalize() for p in F.PLACES], base=F.BASE, season=F.SEASON_MUL, length=F.LENGTH, open=F.OPEN_COST, upkeep=F.TRACK_UPKEEP,
                engines=[[e[0].capitalize(), *e[1:]] for e in F.ENGINES], wages=F.WAGES, service=F.SERVICE_COST, mend=F.MEND_COST, wash=F.WASH_COST, debt=F.START_DEBT, glut=F.GLUT_MAX,
                levels=[dict(cash=lv["start_cash"], credit=lv["credit"], year=lv["year"], dues=lv["dues"]) for lv in F.LEVELS], worth=F.RANK_WORTH, ranks=[r.capitalize() for r in F.RANKS])


def fingerprint(data):
    return hashlib.sha256(json.dumps(data, sort_keys=True).encode()).hexdigest()[:16]


class Recorded(F.Line):
    """The game, taking the notes the report needs. The rules are not touched."""

    def __init__(self, *a, **k):
        self.sold = [[0] * 5 for _ in F.PLACES]             # dollars, by place and good
        self.wagons, self.coal = [0] * 5, 0
        self.dear = [0] * 5                                 # what the glut took off, by place
        self.opened = [0, None, None, None]                 # the season
        self.new, self.parted = [0] * 3, [0] * 3              # engines bought and sold, by kind
        self.serviced = self.mended = self.cleared = 0
        self.trips = [0] * F.TRACKS
        self.waits, self.stuck = [0] * F.TRACKS, [0] * F.TRACKS             # weeks
        self.part = [[0, 0] for _ in range(F.TRACKS)]                       # and the ticks of the next one
        self.years = [[0, 0, 0] for _ in range(10)]         # breakdowns, washouts mended, weeks stood at the platforms
        self.fleet, self.shorts, self.ends = [], [], []
        super().__init__(*a, **k)

    def _sell(self, place, good, n):
        for _ in range(n):
            full, was = F.list_price(place, good, self.season, self.level), self.takings
            super()._sell(place, good, 1)
            paid = self.takings - was
            self.sold[place][good] += paid
            self.dear[place] += full - paid
            self.wagons[good] += 1

    def buy_engine(self, t, kind):
        ok = super().buy_engine(t, kind)
        self.new[kind] += bool(ok)
        return ok

    def sell_engine(self, t):
        kind = self.trains[t].kind if self.trains[t] else 0
        ok = super().sell_engine(t)
        self.parted[kind] += bool(ok)
        return ok

    def open_track(self):
        t, ok = self.next_track(), super().open_track()
        if ok:
            self.opened[t] = self.season
        return ok

    def _finish(self, job, t):
        super()._finish(job, t)
        if job == "turn":
            self.trips[t] += 1
            self.coal += F.ENGINES[self.trains[t].kind][5]
        elif job == "service":
            self.serviced += 1
        elif job == "mend":
            self.mended += 1
        else:
            self.cleared += 1
            self.years[self.season // 4][1] += 1

    def _train(self, t):
        tr = self.trains[t]
        fit = tr and not tr.broken
        super()._train(t)
        if not tr:
            return
        if tr.broken and fit:
            self.years[self.season // 4][0] += 1
        step = {F.OUT: 1, F.BACK: -1}.get(tr.state, 0)
        for k, on, weeks in ((0, tr.state == F.IN, self.waits), (1, tr.broken or (step and self.wash[t] and self.wash[t] == tr.pos + step), self.stuck)):
            if on:
                self.part[t][k] += 1
                if self.part[t][k] == F.TICKS_PER_WEEK:
                    self.part[t][k] = 0
                    weeks[t] += 1
                    if not k:
                        self.years[self.season // 4][2] += 1

    def engines(self):
        return [tr.kind + 1 if tr else 0 for tr in self.trains]

    def _season_end(self):
        season, was = self.season, self.short
        self.fleet.append(self.engines())
        self.short = False
        super()._season_end()
        if self.short:
            self.shorts.append(season)
        self.short = self.short or was
        self.ends.append([self.cash, self.debt])


def facts(g):
    """The notes of a finished game, exact."""
    sold = g.over == "sold"
    takings = [t[1] for t in g.log] + ([g.takings] if sold else [])
    n = len(takings)
    return dict(level=g.level, over=ENDS[g.over], seasons=n, takings=takings, total=sum(takings), cash=g.cash, debt=g.debt, worth=g.worth(), broke=int(g.broke), shorts=g.shorts, ends=g.ends,
                bills=[t[2] for t in g.log], opened=g.opened, bought=g.new, parted=g.parted, wagons=g.wagons, coal=g.coal, serviced=g.serviced, mended=g.mended,
                cleared=g.cleared, trips=g.trips, waits=g.waits, stuck=g.stuck, dear=g.dear, sold=g.sold, fleet=g.fleet + ([g.engines()] if sold else []), years=g.years[:(n + 3) // 4],
                rank=g.rank(), badges=g.badges())


def near(v, unit, most):
    return min(most, (v + unit // 2) // unit)


def stepped(v, unit, step, half):
    """0 to half - 1 in units; from half up, half units and so much more for each."""
    top = unit * half
    return near(v, unit, 2 * half - 1) if v < top - unit // 2 else min(2 * half - 1, half + max(0, v - top + step // 2) // step)


def unstepped(v, unit, step, half):
    return v * unit if v < half else half * unit + (v - half) * step


TOOK, CASH, CELL = (100, 250, 32), (200, 1800, 32), (100, 300, 128)


def check(fives):
    c = 0
    for v in fives:
        c = (5 * c + v) & 31
    return c


def last_of_year(season, n):
    return season % 4 == 3 or season == n - 1


def write(f, left):
    out, n = [], f["seasons"]

    def put(v, k):
        assert 0 <= v < 1 << k, (v, k)
        out.append(f"{v:0{k}b}")

    def most(v, k):
        put(min(v, (1 << k) - 1), k)
    for v, k in ((EDITION, 3), (f["level"], 2), (f["over"], 2), (n, 6), (left, 2), (f["broke"], 1), (f["cash"] // 10, 14), (f["debt"] // 10, 11), (len(f["shorts"]), 6),
                 (f["shorts"][0] + 1 if f["shorts"] else 0, 6), *((0 if v is None else v + 1, 6) for v in f["opened"][1:])):
        put(v, k)
    for v, k in (*((v, 5) for v in f["bought"] + f["parted"]), (f["total"] // 10, 15), *((near(v, 4, 255), 8) for v in f["wagons"]), (f["coal"] // 10, 11), (f["serviced"], 9), (f["mended"], 6), (f["cleared"], 6),
                 *((v, 8) for v in f["trips"]), *((v // 4, 7) for v in f["waits"]), *((v // 2, 6) for v in f["stuck"]), *((near(v, 200, 127), 7) for v in f["dear"])):
        most(v, k)
    for p, g in CELLS:
        v = stepped(f["sold"][p][g], *CELL)
        out.append(f"1{v:08b}" if v else "0")
    was = [1, 0, 0, 0]
    for season, took in enumerate(f["takings"]):
        put(stepped(took, *TOOK), 6)
        now = f["fleet"][season]
        if left == 2 and not last_of_year(season, n):
            continue
        put(int(now != was), 1)
        if now != was:
            for t, at in enumerate(f["opened"]):
                if at is not None and at <= season:
                    put(now[t], 2)
        was = now
    for y in f["years"]:
        for v in y[:2]:
            most(v, 2)
        if not left:
            put(y[2] // 8, 5)
    step = 8 if left else 4
    for k in range(step, n, step):
        cash, debt = f["ends"][k - 1]
        put(stepped(cash, *CASH), 6)
        put(near(debt, 400, 31), 5)
    if left == 2:
        put(sum(bool(k) for e in f["fleet"][:len(f["bills"])] for k in e), 8)
    bits = "".join(out)
    bits += "0" * (-len(bits) % 5)
    fives = [int(bits[i:i + 5], 2) for i in range(0, len(bits), 5)]
    return fives + [check(fives)]


def pack(f):
    """The link's letters, with as little left out as will fit."""
    for left in range(3):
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
    r = dict(level=n(2), over=n(2), seasons=n(6), left=n(2), broke=n(1), cash=n(14) * 10, debt=n(11) * 10, short=n(6), first=n(6), opened=[0] + [(n(6) or 0) - 1 for _ in range(3)])
    r["opened"] = [None if v < 0 else v for v in r["opened"]]
    r.update(bought=[n(5) for _ in range(3)], parted=[n(5) for _ in range(3)], total=n(15) * 10, wagons=[n(8) * 4 for _ in range(5)], coal=n(11) * 10, serviced=n(9), mended=n(6), cleared=n(6), trips=[n(8) for _ in range(4)],
             waits=[n(7) * 4 for _ in range(4)], stuck=[n(6) * 2 for _ in range(4)], dear=[n(7) * 200 for _ in range(5)], sold=[[0] * 5 for _ in range(5)], takings=[], fleet=[])
    for p, g in CELLS:
        r["sold"][p][g] = unstepped(n(8), *CELL) if n(1) else 0
    was = [1, 0, 0, 0]
    for season in range(r["seasons"]):
        r["takings"].append(unstepped(n(6), *TOOK))
        if r["left"] < 2 or last_of_year(season, r["seasons"]):
            if n(1):
                was = [n(2) if at is not None and at <= season else 0 for at in r["opened"]]
            r["fleet"].append(was)
    r["years"] = [[n(2), n(2)] + ([] if r["left"] else [n(5) * 8]) for _ in range((r["seasons"] + 3) // 4)]
    step = 8 if r["left"] else 4
    r["books"] = [[k, unstepped(n(6), *CASH), n(5) * 400] for k in range(step, r["seasons"], step)]
    if r["left"] == 2:
        r["paid"] = n(8)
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
