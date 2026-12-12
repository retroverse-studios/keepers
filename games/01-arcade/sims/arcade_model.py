"""The Arcade: the rules, in whole numbers only so a 6507 can match them.

One tick is four frames, 15 ticks a second. Nothing here draws or reads keys.
"""

TICKS_PER_DAY = 32
DAYS_PER_MONTH = 28          # four weeks; days 5 and 6 of a week are the weekend
MONTHS = 36                  # month 0 is January 1981
ROWS, COLS = 3, 6
SLOTS = ROWS * COLS
MONTH_NAMES = "JAN FEB MAR APR MAY JUN JUL AUG SEP OCT NOV DEC".split()

# name, month it comes out, price new, pull when new, months to fade, wear a play
KINDS = [
    ("SILVERBALL", -24, 750, 6, 120, 3),
    ("ROCK STORM", -10, 1500, 7, 40, 2),
    ("MAZE MOUSE", 0, 2200, 9, 36, 2),
    ("DUSK RALLY", 5, 2500, 8, 36, 2),
    ("GIRDER GUS", 9, 2800, 10, 32, 2),
    ("BUG GARDEN", 14, 2800, 9, 32, 2),
    ("STAR PICKET", 20, 3000, 10, 28, 2),
    ("LASER LANES", 29, 5000, 12, 18, 6),
]

# Children arriving, as a chance in 256 each tick, before the other factors.
DEMAND = [16, 17, 18, 18, 19, 20, 21, 21, 22, 23, 24, 24,     # 1981
          25, 26, 27, 28, 30, 32, 32, 31, 30, 29, 28, 27,     # 1982
          24, 21, 18, 15, 12, 10, 8, 7, 6, 5, 4, 3]         # 1983
RENT = [350, 600, 900]       # a month, by year
POWER = 20                   # a machine, a month
START_CASH, START_DEBT, CREDIT = 3500, 3000, 8000
COIN = 10                    # dollars a quarter on screen stands for
BOX_MAX = 32                 # quarters a coin box holds
PLAY_TICKS = 16
FIX_TICKS, FIX_COST, FIXED_COND = 24, 30, 224
EMPTY_TICKS = 4
STEP_TICKS, AISLE_TICKS = 2, 4
MAX_KIDS, AISLE_KIDS = 9, 3
PATIENCE = 32
PEST_CHANCE, PEST_TICKS, PEST_HARM = 24, 40, 2

NONE, LEFT, RIGHT, UP, DOWN = range(5)


def pull_of(kind, month):
    """How strongly a kind of machine draws players in a given month."""
    _, out, _, base, fade, _ = KINDS[kind]
    age = max(0, month - out)
    return max(1, base * (fade - age) // fade) if age < fade else 1


def resale(kind, month):
    """What a machine sells for second-hand."""
    return KINDS[kind][2] * pull_of(kind, month) // (KINDS[kind][3] * 2)


class Machine:
    def __init__(self, kind):
        self.kind, self.cond, self.box = kind, 255, 0
        self.price = 1               # quarters a play
        self.broken = False
        self.user = None             # a Kid, "pest", or None


class Kid:
    def __init__(self, coins):
        self.coins, self.start = coins, coins
        self.state, self.timer, self.slot = "wait", PATIENCE, None


class Arcade:
    def __init__(self, seed=1):
        self.rand = (seed & 0xFFFF) or 1
        self.tick_no = 0
        self.month, self.day, self.tick = 0, 0, 0
        self.cash, self.debt = START_CASH, START_DEBT
        self.rep = 128
        self.slots = [None] * SLOTS
        self.kids = []
        self.row, self.col = 2, -1       # the attendant; cols -1 and 6 are the side passages
        self.busy, self.job = 0, None    # job: ("fix"|"empty", slot)
        self.pest_slot, self.pest_timer = None, 0
        self.rate = 0
        self.over = None                 # None, "closed" or "survived"
        self.log = []                    # one line of accounts a month
        self.takings = 0
        self._day_start()

    # ---- random numbers: a 16-bit shift register the cartridge can copy
    def rand8(self):
        r = self.rand
        r = (r >> 1) ^ (0xB400 if r & 1 else 0)
        self.rand = r
        return (r ^ (r >> 8)) & 0xFF

    # ---- the shop. Time stands still while it is open.
    def buy(self, kind, slot):
        price = KINDS[kind][2]
        if self.slots[slot] or KINDS[kind][1] > self.month or self.cash < price:
            return False
        self.cash -= price
        self.slots[slot] = Machine(kind)
        return True

    def sell(self, slot):
        m = self.slots[slot]
        if not m or m.user:
            return False
        self.cash += resale(m.kind, self.month) // (2 if m.broken else 1) + m.box * COIN
        self.slots[slot] = None
        return True

    def set_price(self, slot, quarters):
        if self.slots[slot] and quarters in (1, 2):
            self.slots[slot].price = quarters

    def borrow(self, n):
        n = min(n, CREDIT - self.debt)
        self.debt += n
        self.cash += n

    def repay(self, n):
        n = min(n, self.debt, self.cash)
        self.debt -= n
        self.cash -= n

    def worth(self):
        return (self.cash - self.debt + sum(resale(m.kind, self.month) + m.box * COIN
                                            for m in self.slots if m))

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
        floor = sum(pull_of(m.kind, self.month) for m in self.slots if m and not m.broken)
        attract = min(16, 2 + floor // 4)
        rate = DEMAND[self.month] * (2 if self.day % 7 >= 5 else 1)
        rate = rate * (self.rep + 128) >> 8
        self.rate = min(255, rate * attract >> 4)
        if self.pest_slot is None and self.rand8() < PEST_CHANCE:
            free = [i for i, m in enumerate(self.slots) if m and not m.broken and not m.user]
            if free:
                self.pest_slot = free[self.rand8() % len(free)]
                self.pest_timer = PEST_TICKS
                self.slots[self.pest_slot].user = "pest"

    def _month_end(self):
        n = sum(1 for m in self.slots if m)
        rent, power, interest = RENT[self.month // 12], POWER * n, self.debt >> 6
        self.cash -= rent + power + interest
        if self.cash < 0:
            self.debt -= self.cash
            self.cash = 0
        self.log.append((self.month, self.takings, rent + power + interest,
                         self.cash, self.debt, self.rep, n))
        self.takings = 0
        if self.debt > CREDIT:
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
                    m.broken, m.cond = False, FIXED_COND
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
        if stick == LEFT and self.col > -1:
            self.col -= 1
            self.busy = STEP_TICKS - 1
        elif stick == RIGHT and self.col < COLS:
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
                w = pull_of(m.kind, self.month) - (4 if m.price == 2 else 0)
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
            self.kids.append(Kid(3 + (self.rand8() & 3) + (self.rand8() & 1)))
        for kid in list(self.kids):
            if kid.state == "wait":
                slot = self._choose(kid)
                if slot is not None:
                    kid.slot, kid.state = slot, "walk"
                    kid.timer = 4 + 2 * (slot % COLS) + 4 * (ROWS - 1 - slot // COLS)
                    self.slots[slot].user = kid
                else:
                    kid.timer -= 1
                    if kid.timer == 0:
                        self._leave(kid)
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
                        self._leave(kid)

    def _leave(self, kid):
        if kid.coins * 2 >= kid.start:
            self._rep(-2)
        elif self.rand8() < 64:
            self._rep(1)
        self.kids.remove(kid)
