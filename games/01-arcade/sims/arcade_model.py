"""Arcade: the rules, in whole numbers only so a 6507 can match them.

One tick is four frames, 15 ticks a second. Nothing here draws or reads keys.

The cartridge is held to this file tick by tick (tools/compare.py), so the
order things happen in, and every call for a random number, is part of the
rules. All money is in whole tens of dollars.
"""

TICKS_PER_DAY = 32
DAYS_PER_MONTH = 28          # four weeks; days 5 and 6 of a week are the weekend
MONTHS = 36                  # month 0 is January 1981
ROWS, COLS = 3, 6
SLOTS = ROWS * COLS
MONTH_NAMES = "JAN FEB MAR APR MAY JUN JUL AUG SEP OCT NOV DEC".split()

# name, month it comes out, price new, pull when new, months to fade, wear a play
KINDS = [
    ("SILVERBALL", -24, 600, 6, 120, 3),
    ("ROCK STORM", -10, 750, 7, 40, 2),
    ("MAZE MOUSE", 0, 1100, 9, 36, 2),
    ("DUSK RALLY", 5, 1100, 9, 32, 2),
    ("GIRDER GUS", 9, 1400, 10, 32, 2),
    ("BUG GARDEN", 14, 1300, 9, 32, 2),
    ("STAR PICKET", 20, 1500, 10, 28, 2),
    ("LASER LANES", 29, 2500, 12, 18, 6),
]

# Children arriving, as a chance in 256 each tick, before the other factors.
DEMAND = [16, 17, 18, 18, 19, 20, 21, 21, 22, 23, 24, 24,     # 1981
          25, 26, 27, 28, 30, 32, 32, 31, 30, 29, 28, 27,     # 1982
          24, 21, 18, 15, 12, 10, 8, 7, 6, 5, 4, 3]         # 1983
DRAW_OVER = 3                # children come for a machine's pull above this
DRAW_PER = 2                 # so much of it for each sixteenth of the crowd; two come anyway
DEAR = 4                     # at 50c a machine counts as this much weaker
POWER = 20                   # a machine, a month
START_DEBT = 3000

# What the difficulty changes: 0 easy, 1 normal, 2 hard. Chosen on the title screen.
LEVEL_NAMES = ["EASY", "NORMAL", "HARD"]
LEVELS = [
    dict(start_cash=4500, credit=8000, rent=[300, 480, 680], pest_chance=12),
    dict(start_cash=3500, credit=8000, rent=[300, 500, 720], pest_chance=24),
    dict(start_cash=3000, credit=8000, rent=[350, 590, 840], pest_chance=48),
]
assert all(v % 10 == 0 for lv in LEVELS for v in [lv["start_cash"], lv["credit"], *lv["rent"]]), \
    "the cartridge counts money in tens of dollars"
# The normal level's numbers, under their old names.
RENT, START_CASH, CREDIT = LEVELS[1]["rent"], LEVELS[1]["start_cash"], LEVELS[1]["credit"]
COIN = 10                    # dollars a quarter on screen stands for
BOX_MAX = 32                 # quarters a coin box holds
PLAY_TICKS = 14
FIX_TICKS, FIX_COST = 24, 30
RANK_WORTH = [0, 2500, 5000, 8000]  # the least an arcade is worth for each rank above the lowest
RANKS = ["IN THE RED", "GETTING BY", "SOLID TRADE", "LOCAL LEGEND", "ARCADE KING",
         "GONE IN 1981", "GONE IN 1982", "GONE IN 1983"]
GOOD_NAME = 250              # the name a GOOD NAME badge wants; it starts at 128
FIXED_CONDS = [224, 212, 200, 188]   # the condition a repair restores: less each time
EMPTY_TICKS = 4
STEP_TICKS, AISLE_TICKS = 2, 4
MAX_KIDS, AISLE_KIDS = 9, 3
PATIENCE = 48
PEST_TICKS, PEST_HARM = 40, 2
PEST_CHANCE = LEVELS[1]["pest_chance"]

NONE, LEFT, RIGHT, UP, DOWN = range(5)


def pull_of(kind, month):
    """How strongly a kind of machine draws players in a given month."""
    _, out, _, base, fade, _ = KINDS[kind]
    age = max(0, month - out)
    return max(1, base * (fade - age) // fade) if age < fade else 1


def draw(pull, dear):
    """How much a machine adds to the crowd that comes in."""
    return max(0, pull - (DEAR if dear else 0) - DRAW_OVER)


def cost(kind, month):
    """What a machine costs in the shop: its list price when it comes out,
    then less in step with its pull. To the nearest $20 below."""
    return KINDS[kind][2] * pull_of(kind, month) // KINDS[kind][3] // 20 * 20


def resale(kind, month):
    """What a machine sells for second-hand: half of what it costs that month."""
    return cost(kind, month) // 2


class Machine:
    def __init__(self, kind, price=1):
        self.kind, self.cond, self.box = kind, 255, 0
        self.fixes = 0               # times repaired, 3 at most: each repair restores less
        self.price = price           # quarters a play
        self.broken = False
        self.user = None             # a Kid, "pest", or None


class Kid:
    def __init__(self, coins):
        self.coins, self.start = coins, coins
        self.state, self.timer, self.slot = "wait", PATIENCE, None


class Arcade:
    def __init__(self, seed=1, floor=None, level=1):
        """floor: for tests, 18 entries of None or (kind, price) already in place."""
        self.level = level
        self.L = LEVELS[level]
        self.rand = (seed & 0xFFFF) or 1
        self.tick_no = 0
        self.month, self.day, self.tick = 0, 0, 0
        self.cash, self.debt = self.L["start_cash"], START_DEBT
        self.rep = 128
        self.slots = [None] * SLOTS
        if floor:
            self.slots = [Machine(*f) if f else None for f in floor]
        self.places = [None] * MAX_KIDS  # the children inside, by place in the list
        self.row, self.col = 2, -1       # the attendant; cols -1 and 6 are the side passages
        self.busy, self.job = 0, None    # job: ("fix"|"empty", slot)
        self.pest_slot, self.pest_timer = None, 0
        self.rate = 0
        self.over = None                 # None, "closed", "survived" or "sold"
        self.log = []                    # one line of accounts a month
        self.last_takings = 0
        self.short = False           # a month's costs once went on the debt
        self.kinds = 0               # one bit for each kind of machine ever bought
        self.takings = 0
        self._day_start()

    @property
    def kids(self):
        return [k for k in self.places if k]

    # ---- random numbers: a 16-bit shift register the cartridge can copy
    def rand8(self):
        r = self.rand
        r = (r >> 1) ^ (0xB400 if r & 1 else 0)
        self.rand = r
        return (r ^ (r >> 8)) & 0xFF

    # ---- the shop. Time stands still while it is open.
    def buy(self, kind, slot):
        price = cost(kind, self.month)
        if self.slots[slot] or KINDS[kind][1] > self.month or self.cash < price:
            return False
        self.cash -= price
        self.slots[slot] = Machine(kind)
        self.kinds |= 1 << kind
        return True

    def sell(self, slot):
        m = self.slots[slot]
        if not m or m.user:
            return False
        self.cash += resale(m.kind, self.month) // (2 if m.broken else 1) // 10 * 10 + m.box * COIN
        self.slots[slot] = None
        return True

    def set_price(self, slot, quarters):
        m = self.slots[slot]
        if m and not m.user and quarters in (1, 2):
            m.price = quarters

    def borrow(self, n):
        n = min(n, self.L["credit"] - self.debt)
        self.debt += n
        self.cash += n

    def repay(self, n):
        n = max(0, min(n, self.debt, self.cash))
        self.debt -= n
        self.cash -= n

    def rent(self):
        return self.L["rent"][self.month // 12]

    def worth(self):
        return (self.cash - self.debt + sum(resale(m.kind, self.month) + m.box * COIN
                                            for m in self.slots if m))

    # ---- the end of the game: a rank and some badges
    def rank(self):
        """0-4 for an arcade still open, by what it is worth; 5-7 for one
        that closed, by the year."""
        if self.over == "closed":
            return 5 + self.month // 12
        r = sum(self.worth() >= w for w in RANK_WORTH)
        return min(r, 3) if self.over == "sold" else r      # the top rank is for the three years

    def sell_up(self):
        """The owner sells the arcade: the game ends, ranked by what it is worth."""
        if not self.over:
            self.over = "sold"

    def badges(self):
        return [name for name, won in (("DEBT FREE", self.debt == 0), ("NEVER SHORT", not self.short),
                                       ("GOOD NAME", self.rep >= GOOD_NAME),
                                       ("EVERY KIND", self.kinds == (1 << len(KINDS)) - 1)) if won]

    # ---- one tick
    def step(self, stick=NONE, fire=False):
        if self.over:
            return
        self._attendant(stick, fire)
        self._pest()
        self._kids()
        self.tick_no += 1
        self.tick += 1
        if self.tick == TICKS_PER_DAY:
            self.tick = 0
            self.day += 1
            if self.day == DAYS_PER_MONTH:
                self.day = 0
                self._month_end()
            if not self.over:
                self._day_start()

    def _day_start(self):
        floor = sum(draw(pull_of(m.kind, self.month), m.price == 2) for m in self.slots if m and not m.broken)
        attract = min(16, 2 + floor // DRAW_PER)
        rate = DEMAND[self.month] * (2 if self.day % 7 >= 5 else 1)
        rate = rate * (self.rep + 128) >> 8
        self.rate = min(255, rate * attract >> 4)
        if self.pest_slot is None and self.rand8() < self.L["pest_chance"]:
            free = [i for i, m in enumerate(self.slots) if m and not m.broken and not m.user]
            if free:
                self.pest_slot = free[self.rand8() % len(free)]
                self.pest_timer = PEST_TICKS
                self.slots[self.pest_slot].user = "pest"

    def _month_end(self):
        n = sum(1 for m in self.slots if m)
        rent, power, interest = self.rent(), POWER * n, (self.debt // 10 >> 6) * 10
        self.cash -= rent + power + interest
        if self.cash < 0:
            self.debt -= self.cash
            self.cash = 0
            self.short = True
        self.log.append((self.month, self.takings, rent + power + interest,
                         self.cash, self.debt, self.rep, n))
        self.last_takings = self.takings
        self.takings = 0
        if self.debt > self.L["credit"]:
            self.over = "closed"
            return
        self.month += 1
        if self.month == MONTHS:
            self.month = MONTHS - 1
            self.over = "survived"

    def _attendant(self, stick, fire):
        if self.busy:
            self.busy -= 1
            if self.busy == 0 and self.job:
                what, slot = self.job
                m = self.slots[slot]
                if m and what == "fix":
                    m.broken, m.cond = False, FIXED_CONDS[m.fixes]
                    m.fixes = min(m.fixes + 1, len(FIXED_CONDS) - 1)
                    self.cash -= FIX_COST
                elif m and what == "empty":
                    self.cash += m.box * COIN
                    self.takings += m.box * COIN
                    m.box = 0
                self.job = None
            return
        on_floor = 0 <= self.col < COLS
        if fire and on_floor:
            slot = self.row * COLS + self.col
            m = self.slots[slot]
            if m and m.broken:
                self.busy, self.job = FIX_TICKS, ("fix", slot)
            elif m and m.box:
                self.busy, self.job = EMPTY_TICKS, ("empty", slot)
            return
        if stick == LEFT:
            if self.col > -1:
                self.col -= 1
                self.busy = STEP_TICKS - 1
        elif stick == RIGHT:
            if self.col < COLS:
                self.col += 1
                self.busy = STEP_TICKS - 1
        elif stick in (UP, DOWN) and not on_floor:
            row = self.row + (-1 if stick == UP else 1)
            if 0 <= row < ROWS:
                self.row = row
                self.busy = AISLE_TICKS - 1

    def _pest(self):
        s = self.pest_slot
        if s is None:
            return
        m = self.slots[s]
        caught = self.row * COLS + self.col == s and 0 <= self.col < COLS
        self.pest_timer -= 1
        if not caught:
            m.cond = max(0, m.cond - PEST_HARM)
            if m.cond == 0:
                m.broken = True
        if caught or self.pest_timer == 0 or m.broken:
            if not caught:
                self._rep(-2)
            m.user = None
            self.pest_slot = None

    def _rep(self, d):
        self.rep = max(0, min(255, self.rep + d))

    def _choose(self, kid):
        """Pick a machine for a child: by pull, less for a dear one."""
        in_aisle = [0] * ROWS
        for k in self.kids:
            if k.slot is not None:
                in_aisle[k.slot // COLS] += 1
        weights, total = [], 0
        for i, m in enumerate(self.slots):
            w = 0
            if (m and not m.broken and not m.user and m.price <= kid.coins
                    and m.box + m.price <= BOX_MAX and in_aisle[i // COLS] < AISLE_KIDS):
                w = pull_of(m.kind, self.month) - (DEAR if m.price == 2 else 0)
                w = max(0, w)
            weights.append(w)
            total += w
        if not total:
            return None
        r = self.rand8()
        while r >= total:
            r -= total
        for i, w in enumerate(weights):
            if r < w:
                return i
            r -= w

    def _kids(self):
        if len(self.kids) < MAX_KIDS and self.rand8() < self.rate:
            coins = 3 + (self.rand8() & 3)
            coins += self.rand8() & 1
            self.places[self.places.index(None)] = Kid(coins)
        # A waiting child looks for a machine one tick in nine, each child on
        # its own tick. It bounds the work the cartridge does in a tick.
        looker = self.tick_no % MAX_KIDS
        for i, kid in enumerate(self.places):
            if not kid:
                continue
            if kid.state == "wait":
                slot = self._choose(kid) if i == looker else None
                if slot is not None:
                    kid.slot, kid.state = slot, "walk"
                    kid.timer = 4 + 2 * (slot % COLS) + 4 * (ROWS - 1 - slot // COLS)
                    self.slots[slot].user = kid
                else:
                    kid.timer -= 1
                    if kid.timer == 0:
                        self._leave(i)
            elif kid.state == "walk":
                kid.timer -= 1
                if kid.timer == 0:
                    m = self.slots[kid.slot]
                    kid.coins -= m.price
                    m.box += m.price
                    kid.state, kid.timer = "play", PLAY_TICKS
            else:
                kid.timer -= 1
                if kid.timer == 0:
                    m = self.slots[kid.slot]
                    m.cond = max(0, m.cond - KINDS[m.kind][5])
                    if self.rand8() < (255 - m.cond) >> 2:
                        m.broken = True
                    m.user = None
                    kid.slot = None
                    if kid.coins:
                        kid.state, kid.timer = "wait", PATIENCE
                    else:
                        self._leave(i)

    def _leave(self, i):
        kid = self.places[i]
        if kid.coins * 2 >= kid.start:
            self._rep(-2)
        elif self.rand8() < 64:
            self._rep(1)
        self.places[i] = None

    # ---- the same state as the cartridge keeps it, for tools/compare.py
    def dump(self):
        d = {"Rand": self.rand & 0xFF, "Rand+1": self.rand >> 8,
             "Tick": self.tick, "Day": self.day, "Month": self.month,
             "Cash": (self.cash // 10) & 0xFF, "Cash+1": (self.cash // 10) >> 8 & 0xFF,
             "Debt": (self.debt // 10) & 0xFF, "Debt+1": (self.debt // 10) >> 8,
             "Takings": (self.takings // 10) & 0xFF, "Takings+1": (self.takings // 10) >> 8,
             "Short": int(self.short), "Kinds": self.kinds,
             "LastTake": (self.last_takings // 10) & 0xFF, "LastTake+1": (self.last_takings // 10) >> 8,
             "Rep": self.rep, "Rate": self.rate,
             "Over": {None: 0, "closed": 1, "survived": 2, "sold": 3}[self.over],
             "ACol": self.col + 1, "AttRow": self.row, "ABusy": self.busy,
             "AJob": {None: 0, "fix": 1, "empty": 2}[self.job[0] if self.job else None],
             "PestSlot": 0xFF if self.pest_slot is None else self.pest_slot}
        if self.job:
            d["AJobSlot"] = self.job[1]
        if self.pest_slot is not None:
            d["PestTimer"] = self.pest_timer
        for i, m in enumerate(self.slots):
            if not m:
                d[f"MKIND+{i}"] = len(KINDS)
                continue
            d[f"MKIND+{i}"] = m.kind | (16 if m.price == 2 else 0) | m.fixes << 5 | (128 if m.broken else 0)
            d[f"MCOND+{i}"] = m.cond
            d[f"MBOX+{i}"] = m.box
            d[f"MUSER+{i}"] = (0 if m.user is None else 0x80 if m.user == "pest"
                               else self.places.index(m.user) + 1)
        for i, k in enumerate(self.places):
            d[f"KSTATE+{i}"] = 0 if not k else {"wait": 1, "walk": 2, "play": 3}[k.state]
            if k:
                d[f"KTIMER+{i}"] = k.timer
                d[f"KCOINS+{i}"] = k.start << 4 | k.coins
                if k.slot is not None:
                    d[f"KSLOT+{i}"] = k.slot
        return d
