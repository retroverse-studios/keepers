"""The report of a finished game: what its link holds after the #.

    python3 tools/report.py LINK         read one back
    python3 tools/report.py check        have the rules changed since the edition they are known by?

The report page (site/arcade in the reports repo) reads the same letters. The
cartridge makes them too (src/notes.inc and src/pack.inc): Recorded, below, is
the Python version of the game with the notes the cartridge takes.

The first letter is the game: G is Arcade. Then a string of bits, high bit
first, five to a letter, 0s to the end of the last letter. The letters are 0
to 9 and A to V, for 0 to 31.

  3      the edition of the rules (EDITION)
  2      the level: 0 easy, 1 normal, 2 hard
  2      how it ended: 1 closed, 2 still open, 3 sold
  6      the months it ran, n. The last is not a whole one if it was sold
  2      what was left out to make it fit: 0 nothing, 1 the money is by half
         years, 2 and no repairs or prices either, 3 and the first machines
         sold are only counted
  1      was the till ever over $9,300 as a month here ended? Then it is in $600s
  11     the cash at the end, in tens of dollars, and 100 added: a repair is paid
         for even with an empty till, so it can be under 0
  11     the debt at the end, in tens of dollars
  12     what it was worth, in tens of dollars, and 1500 added
  8      the arcade's name, 0 to 255
  6, 6   how many months the till could not pay in full, and the first of
         them, 1 to 36, or 0
  n x 6  the takings of each month, in $100s
  then   the cash and the debt as every third month ended (sixth, if so left
         out), 5 bits each, in $300s (or the cash in $600s)
  then   for every year begun: 5 bits the machine-days lost to breakdowns, 5
         bits the machine-days lost to full boxes, both in 64ths of all the
         days its machines stood there, 31 at most; 6 bits the children who
         left with half their money or more, in twos, 63 at most
  if 3   6 bits how many machines are only counted, 8 bits what they took, in $200s
  then   for each month, a 1 and a machine for every one bought, then a 0:
           3   which kind
           1   sold? and if so 6 more: the month, 0 to 35
           7   what it took, in $100s
           4   its repairs, in fours, 60 at most    (not there if left out)
           1   50c a play when last seen?    (not there if left out)
  5      a check: from 0, for every five bits before it, five times what it was and
         those bits, the low 5. One wrong letter always shows

The first 88 machines bought are noted, and none after them. So no more than
63 of them are ever only counted.

Rounded to the nearest (a repair or two shows as none), except the shares, which are cut down.
"""
import hashlib
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "sims"))
import arcade_model as A        # noqa: E402

GAME, MOST = "G", 183
LEDGER = 88                     # machines there is room to note
LETTERS = "0123456789ABCDEFGHIJKLMNOPQRSTUV"
ENDS = {"closed": 1, "survived": 2, "sold": 3}
EDITION = 1
EDITIONS = {1: "b26cfefff6861e84"}


def edition_data():
    """What the page needs of the rules."""
    return dict(kinds=[list(k) for k in A.KINDS], demand=A.DEMAND, power=A.POWER, over=A.DRAW_OVER, per=A.DRAW_PER, dear=A.DEAR, debt=A.START_DEBT, fix=A.FIX_COST,
                levels=[[lv["start_cash"], lv["credit"], *lv["rent"]] for lv in A.LEVELS], worth=A.RANK_WORTH,
                ranks=[r.title().replace(" In ", " in ") for r in A.RANKS], good=A.GOOD_NAME)


def fingerprint(data):
    return hashlib.sha256(json.dumps(data, sort_keys=True).encode()).hexdigest()[:16]


class Recorded(A.Arcade):
    """The game, taking the notes the report needs. The rules are not touched."""

    def __init__(self, *a, **k):
        self.ledger, self.shorts, self.years = [], [], [[0, 0, 0, 0] for _ in range(3)]
        super().__init__(*a, **k)

    def buy(self, kind, slot):
        ok = super().buy(kind, slot)
        if ok:
            m = self.slots[slot]
            m.line = dict(kind=kind, month=self.month, cost=A.cost(kind, self.month), sold=None, got=0, took=0, fixes=0, dear=False)
            if len(self.ledger) < LEDGER:
                self.ledger.append(m.line)
        return ok

    def sell(self, slot):
        m, cash = self.slots[slot], self.cash
        ok = super().sell(slot)
        if ok:
            m.line.update(sold=self.month, dear=m.price == 2, took=m.line["took"] + m.box * A.COIN, got=self.cash - cash - m.box * A.COIN)
        return ok

    def _attendant(self, stick, fire):
        job, till = self.job, self.takings
        super()._attendant(stick, fire)
        if job and not self.job and self.slots[job[1]]:
            line = self.slots[job[1]].line
            line["took"] += self.takings - till
            line["fixes"] += job[0] == "fix"

    def _leave(self, i):
        kid = self.places[i]
        self.years[self.month // 12][3] += kid.coins * 2 >= kid.start
        super()._leave(i)

    def _day_start(self):                       # a look round as each day begins
        y = self.years[self.month // 12]
        for m in self.slots:
            if m:
                y[0] += 1
                y[1] += m.broken
                y[2] += not m.broken and m.box + m.price > A.BOX_MAX
        super()._day_start()

    def _month_end(self):
        month, debt, was = self.month, self.debt, self.short
        self.short = False
        super()._month_end()
        if self.short:
            self.shorts.append(month)
        self.short = self.short or was


def facts(g):
    """The notes of a finished game, exact."""
    for m in g.slots:
        if m:                                   # the coins still in the boxes are the arcade's too
            m.line.update(took=m.line["took"] + m.box * A.COIN, dear=m.price == 2)
    takings = [t[1] for t in g.log] + ([g.takings] if g.over == "sold" else [])
    return dict(level=g.level, over=ENDS[g.over], months=len(takings), takings=takings, cash=g.cash, debt=g.debt, worth=g.worth(), rep=g.rep,
                shorts=g.shorts, books=[[t[3], t[4]] for t in g.log], bills=[t[2] for t in g.log], floor=[t[6] for t in g.log],
                years=g.years[:(len(takings) + 11) // 12], ledger=g.ledger,
                rank=g.rank(), badges=g.badges())


def near(v, unit, most):
    return min(most, (v + unit // 2) // unit)


def check(fives):
    c = 0
    for v in fives:
        c = (5 * c + v) & 31
    return c


def write(f, left, drop):
    out = []

    def put(v, k):
        assert 0 <= v < 1 << k, (v, k)
        out.append(f"{v:0{k}b}")
    step = 6 if left else 3
    books = f["books"][step - 1::step]
    wide = any(cash > 9300 for cash, _ in books)
    for v, k in ((EDITION, 3), (f["level"], 2), (f["over"], 2), (f["months"], 6), (left, 2), (int(wide), 1), (max(0, min(2047, f["cash"] // 10 + 100)), 11), (f["debt"] // 10, 11),
                 (max(0, min(4095, f["worth"] // 10 + 1500)), 12), (f["rep"], 8), (len(f["shorts"]), 6), (f["shorts"][0] + 1 if f["shorts"] else 0, 6)):
        put(v, k)
    for t in f["takings"]:
        put(near(t, 100, 63), 6)
    for cash, debt in books:
        put(near(cash, 600 if wide else 300, 31), 5)
        put(near(debt, 300, 31), 5)
    for days, broken, full, went in f["years"]:
        put(min(31, broken * 64 // max(1, days)), 5)
        put(min(31, full * 64 // max(1, days)), 5)
        put(near(went, 2, 63), 6)
    gone = [m for m in f["ledger"] if m["sold"] is not None][:drop]
    if left == 3:
        put(len(gone), 6)
        put(near(sum(m["took"] for m in gone), 200, 255), 8)
    for month in range(f["months"]):
        for m in f["ledger"]:
            if m["month"] == month and not any(m is d for d in gone):
                put(1, 1)
                put(m["kind"], 3)
                put(int(m["sold"] is not None), 1)
                if m["sold"] is not None:
                    put(m["sold"], 6)
                put(near(m["took"], 100, 127), 7)
                if left < 2:
                    put(near(m["fixes"], 4, 15), 4)
                    put(int(m["dear"]), 1)
        put(0, 1)
    bits = "".join(out)
    bits += "0" * (-len(bits) % 5)
    fives = [int(bits[i:i + 5], 2) for i in range(0, len(bits), 5)]
    return fives + [check(fives)]


def pack(f):
    """The link's letters, with as little left out as will fit."""
    sold = sum(m["sold"] is not None for m in f["ledger"])
    for left, drop in [(0, 0), (1, 0), (2, 0)] + [(3, d) for d in range(1, sold + 1)]:
        fives = write(f, left, drop)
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
    r = dict(level=n(2), over=n(2), months=n(6), left=n(2), wide=n(1), cash=(n(11) - 100) * 10, debt=n(11) * 10, worth=(n(12) - 1500) * 10, rep=n(8), short=n(6), first=n(6))
    r["takings"] = [n(6) * 100 for _ in range(r["months"])]
    whole, step = r["months"] - (r["over"] == 3), 6 if r["left"] else 3
    r["books"] = [[(k + 1) * step, n(5) * (600 if r["wide"] else 300), n(5) * 300] for k in range(whole // step)]
    r["years"] = [[n(5), n(5), n(6) * 2] for _ in range((r["months"] + 11) // 12)]
    r["gone"] = [n(6), n(8) * 200] if r["left"] == 3 else [0, 0]
    r["ledger"] = []
    for month in range(r["months"]):
        while n(1):
            kind = n(3)
            sold = n(6) if n(1) else None
            r["ledger"].append(dict(kind=kind, month=month, sold=sold, took=n(7) * 100, fixes=n(4) * 4 if r["left"] < 2 else None, dear=bool(n(1)) if r["left"] < 2 else None))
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
