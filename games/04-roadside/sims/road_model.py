"""Roadside: the rules, in whole numbers only so a 6507 can match them.

One tick is four frames, 15 ticks a second. Nothing here draws or reads keys.

The cartridge will be held to this file tick by tick, so the order things
happen in, and every call for a random number, is part of the rules. All
money is in whole tens of dollars.
"""

TICKS_PER_WEEK = 64
WEEKS = 13                   # in a season
SEASONS = 40                 # season 0 is spring 1950; the last is winter 1959
FIRST_YEAR = 1950
SEASON_NAMES = ["SPR", "SUM", "AUT", "WIN"]
SIDES, COLS = 2, 6           # the far side of the road and the near side; six lots a side
LOTS = SIDES * COLS          # a lot's number is side * 6 + its place along the road
FAR, NEAR_SIDE = 0, 1

# ---- what can stand on a lot. Each serves one need of the people passing.
#   name, year out (0 = 1950), cost to build, what a car pays, stock when full,
#   cost to restock for each car served, a hand's wages a season, upkeep a season
KINDS_TABLE = [
    ("GAS",      0, 1500,  40, 12, 10, 150, 100),
    ("DINER",    0, 2500,  70, 10, 30, 200, 100),
    ("MOTEL",    0, 3500, 100,  8, 50, 250, 150),
    ("GARAGE",   1, 3500, 150,  6, 80, 300, 150),
    ("CURIOS",   1, 2000,  50, 12, 20, 150, 100),
    ("DRIVE-IN", 3, 7000, 160, 16, 50, 350, 300),
]
KINDS = len(KINDS_TABLE)
NO_KIND = KINDS
GAS, DINER, MOTEL, GARAGE, CURIOS, DRIVE_IN = range(KINDS)

# What a car wants, in sixteenths, by season: fuel, a meal, a bed, a repair,
# something to take home, something to do. Families travel in summer and
# nobody stops for curios in winter.
NEEDS = [
    [6, 4, 2, 1, 2, 1],
    [5, 3, 3, 1, 2, 2],
    [6, 4, 2, 1, 2, 1],
    [7, 4, 3, 2, 0, 0],
]

PATIENCE = 60                # ticks a car waits to be served
HAND_TICKS = 10              # how long a hired hand takes to get to a car
CHAIN = 128                  # chance in 256 that a served car wants something more
LOST_NAME, SOLD_OUT_NAME = 3, 1  # the town's name falls: a car that gave up waiting, a car that found the thing sold out

# ---- the keeper
LENGTH = 48                  # dots along a side: eight to a lot
LOT_DOTS = 8
ROW_TICKS = 8                # to cross the road
SERVE_TICKS, RESTOCK_TICKS = 6, 12

# ---- the road
SEASON_ROAD = [16, 24, 16, 8]            # spring, summer, autumn, winter
START_NAME = 128
SIGNS_MAX, SIGN_COST, SIGN_UPKEEP, SIGN_SHIFT = 3, 1000, 200, 4    # each billboard: a sixteenth more cars
LONG_STREET, LONG_DRAW = 8, 2            # word gets round of a long street: each building after the eighth draws as two billboards do
EXIT_YEAR, EXIT_COST = 5, 4000           # the bypass is announced in 1955; an exit sign on it can be paid for
HOLIDAY = 12                             # chance in 256, each week, that the next is a holiday week

START_DEBT = 3000
# year: the road's traffic each year. The bypass opens in 1957 and takes most of it;
# exit: the same years for a town with its sign on the new road.
LEVELS = [
    dict(name="EASY", start_cash=2500, credit=12000,
         year=[10, 12, 14, 16, 18, 19, 20, 7, 6, 6], exit=[10, 12, 14, 16, 18, 19, 20, 12, 11, 11],
         rates=[450, 500, 600, 700, 850, 950, 950, 950, 950, 950]),
    dict(name="NORMAL", start_cash=1500, credit=12000,
         year=[10, 12, 14, 16, 18, 19, 20, 5, 4, 4], exit=[10, 12, 14, 16, 18, 19, 20, 10, 9, 9],
         rates=[450, 500, 600, 700, 850, 950, 950, 950, 950, 950]),
    dict(name="HARD", start_cash=1500, credit=10000,
         year=[9, 11, 13, 15, 16, 17, 18, 4, 4, 3], exit=[9, 11, 13, 15, 16, 17, 18, 8, 8, 7],
         rates=[450, 500, 600, 700, 850, 950, 950, 950, 950, 950]),
]
LEVEL_NAMES = [lv["name"] for lv in LEVELS]

RANK_WORTH = [0, 15000, 40000, 75000]
RANKS = ["IN THE RED", "GETTING BY", "PROPER TOWN", "COUNTY SEAT", "BOOM TOWN"]
MONEY_MAX = 99990            # the till holds no more, and no page shows more: four digits of tens

NONE, LEFT, RIGHT, UP, DOWN = range(5)
START_LOT = NEAR_SIDE * COLS + 2         # the gas station the game begins with


def resale(kind):
    return KINDS_TABLE[kind][2] // 2


class Town:
    def __init__(self, seed=1, level=1):
        self.level = level
        self.L = LEVELS[level]
        self.rand = (seed & 0xFFFF) or 1
        self.tick_no = 0
        self.season, self.week, self.tick = 0, 0, 0
        self.cash, self.debt = self.L["start_cash"], START_DEBT
        self.kind = [NO_KIND] * LOTS
        self.stock = [0] * LOTS
        self.wait = [0] * LOTS           # not 0: a car is waiting, and this many ticks more
        self.second = [False] * LOTS     # the car waiting has been served once already, next door
        self.hand = [False] * LOTS       # a hired hand serves here
        self.let_go = [False] * LOTS     # one was let go here this season: he is still paid at its end
        self.kind[START_LOT], self.stock[START_LOT] = GAS, KINDS_TABLE[GAS][4]
        self.name = START_NAME           # the town's good name, 0 to 255
        self.signs = 0                   # billboards out on the highway
        self.exit = False                # the town's sign on the bypass
        self.holiday = False             # this week is a holiday week: twice the traffic
        self.side, self.x = NEAR_SIDE, START_LOT % COLS * LOT_DOTS + LOT_DOTS // 2    # the keeper
        self.busy, self.job = 0, None    # job: ("serve" | "restock", lot)
        self.over = None                 # None, "closed", "survived" or "sold"
        self.short = False
        self.takings = 0                 # this season
        self.served = self.lost = 0      # cars, ever
        self.week_served = self.week_lost = 0
        self.log = []

    # ---- random numbers: a 16-bit shift register the cartridge can copy
    def rand8(self):
        r = self.rand
        r = (r >> 1) ^ (0xB400 if r & 1 else 0)
        self.rand = r
        return (r ^ (r >> 8)) & 0xFF

    def _pay(self, amount):
        """Running costs come from the till, and go on the debt when it is empty."""
        self.cash -= amount
        if self.cash < 0:
            self.debt -= self.cash
            self.cash = 0

    def _lose_name(self, n):
        self.name = max(0, self.name - n)

    # ---- the road
    def traffic(self):
        """How busy the road is this week, 0 to 255."""
        year = (self.L["exit"] if self.exit else self.L["year"])[self.season // 4]
        t = SEASON_ROAD[self.season % 4] * year // 4
        long = max(0, LOTS - self.kind.count(NO_KIND) - LONG_STREET)
        t += (t >> SIGN_SHIFT) * (self.signs + LONG_DRAW * long)
        return min(255, t * 2) if self.holiday else t

    def stop_chance(self):
        """The chance in 256, each tick, that a car turns off the road."""
        return self.traffic() * self.name >> 8

    def open_for(self, lot, kind):
        """A car wanting `kind` can pull in at this lot."""
        return self.kind[lot] == kind and self.stock[lot] > 0 and not self.wait[lot]

    def _need(self):
        r, n = self.rand8() & 15, NEEDS[self.season % 4]
        for k in range(KINDS):
            r -= n[k]
            if r < 0:
                return k
        return GAS

    def _arrive(self):
        kind = self._need()
        start = self.rand8() & 15
        if kind not in self.kind:
            return                       # nothing here for it: it drives on, and thinks no worse of the town
        stocked = False
        for i in range(LOTS):
            lot = (start + i) % LOTS
            if self.open_for(lot, kind):
                self.wait[lot], self.second[lot] = PATIENCE, False
                return
            if self.kind[lot] == kind and self.stock[lot]:
                stocked = True
        if not stocked:                  # every one in town is sold out: that is talked about
            self._lose_name(SOLD_OUT_NAME)
            self.week_lost += 1
            self.lost += 1
        # if one is only busy, the car drives on and thinks no worse of the town

    def neighbours(self, lot):
        side, col = divmod(lot, COLS)
        out = [side * COLS + c for c in (col - 1, col + 1) if 0 <= c < COLS]
        return out + [(1 - side) * COLS + col]

    def _served(self, lot):
        """The car at this lot has what it came for. It pays, and may want
        one thing more if that is to be had next door or across the road."""
        pays = KINDS_TABLE[self.kind[lot]][3]
        self.cash = min(MONEY_MAX, self.cash + pays)
        self.takings += pays
        self.stock[lot] -= 1
        self.served += 1
        self.week_served += 1
        again = not self.second[lot]
        self.wait[lot] = 0
        if not again:
            return
        if self.rand8() >= CHAIN:
            return
        kind = self._need()
        if kind == self.kind[lot]:
            return
        for n in self.neighbours(lot):
            if self.open_for(n, kind):
                self.wait[n], self.second[n] = PATIENCE, True
                return

    # ---- a lot's page and the books
    def build(self, lot, kind):
        _, out, cost, *_ = KINDS_TABLE[kind]
        if self.kind[lot] != NO_KIND or out > self.season // 4 or self.cash < cost:
            return False
        self.cash -= cost
        self.kind[lot], self.stock[lot] = kind, KINDS_TABLE[kind][4]
        self.wait[lot], self.second[lot], self.hand[lot], self.let_go[lot] = 0, False, False, False
        return True

    def pull_down(self, lot):
        """Half the cost back, less a hand's wages for the season. Not with a car at the door, and not the last one."""
        if self.kind[lot] == NO_KIND or self.wait[lot] or sum(k != NO_KIND for k in self.kind) < 2:
            return False
        self.cash = min(MONEY_MAX, self.cash + resale(self.kind[lot]) - self.wages(lot))
        self.kind[lot], self.hand[lot], self.let_go[lot] = NO_KIND, False, False
        return True

    def set_hand(self, lot, on):
        """A hand is paid at the season's end for any season he worked in, all
        of it or a day. Let go and taken back in one season, he is paid once."""
        if self.kind[lot] == NO_KIND:
            return False
        if self.hand[lot] != on:
            self.hand[lot], self.let_go[lot] = on, not on
        return True

    def wages(self, lot):
        """What the hand at this lot has coming at the season's end, if there is or was one."""
        return KINDS_TABLE[self.kind[lot]][6] if self.hand[lot] or self.let_go[lot] else 0

    def buy_sign(self):
        if self.signs >= SIGNS_MAX or self.cash < SIGN_COST:
            return False
        self.cash -= SIGN_COST
        self.signs += 1
        return True

    def buy_exit(self):
        if self.exit or self.season // 4 < EXIT_YEAR or self.cash < EXIT_COST:
            return False
        self.cash -= EXIT_COST
        self.exit = True
        return True

    def borrow(self, n):
        n = max(0, min(n, self.L["credit"] - self.debt))
        self.debt += n
        self.cash += n

    def repay(self, n):
        n = max(0, min(n, self.debt, self.cash))
        self.debt -= n
        self.cash -= n

    def costs(self):
        """A season's costs: rates, the hands' wages, upkeep, interest."""
        wages = sum(self.wages(lot) for lot in range(LOTS))
        upkeep = sum(KINDS_TABLE[k][7] for k in self.kind if k != NO_KIND) + SIGN_UPKEEP * self.signs
        return (self.L["rates"][self.season // 4], wages, upkeep, (self.debt // 10 >> 5) * 10)

    def worth(self):
        return min(MONEY_MAX, self.cash - self.debt + sum(resale(k) for k in self.kind if k != NO_KIND)
                   + self.signs * SIGN_COST // 2 + (EXIT_COST // 2 if self.exit else 0))

    # ---- the end of the game: a rank and some badges
    def rank(self):
        """0-4 for a town still open, by what it is worth; 5 and up for one
        the bank closed, by the year."""
        if self.over == "closed":
            return 5 + self.season // 4
        r = sum(self.worth() >= w for w in RANK_WORTH)
        return min(r, len(RANKS) - 2) if self.over == "sold" else r     # the top rank is for ten years

    def sell_up(self):
        if not self.over:
            self.over = "sold"

    def badges(self):
        return [name for name, won in (("DEBT FREE", self.debt == 0), ("NEVER SHORT", not self.short),
                                       ("FULL STREET", all(k != NO_KIND for k in self.kind)),
                                       ("EVERY KIND", all(k in self.kind for k in range(KINDS)))) if won]

    # ---- the cartridge's memory, as it should stand after this tick
    def dump(self):
        d = {"Rand": self.rand & 0xFF, "Rand+1": self.rand >> 8,
             "Tick": self.tick, "Week": self.week, "Season": self.season,
             "Cash": (self.cash // 10) & 0xFF, "Cash+1": (self.cash // 10) >> 8,
             "Debt": (self.debt // 10) & 0xFF, "Debt+1": (self.debt // 10) >> 8,
             "Takings": (self.takings // 10) & 0xFF, "Takings+1": (self.takings // 10) >> 8,
             "Short": int(self.short), "Name": self.name, "Signs": self.signs, "Exit": int(self.exit),
             "Holiday": int(self.holiday), "Road": self.traffic(),
             "Over": {None: 0, "closed": 1, "survived": 2, "sold": 3}[self.over],
             "Side": self.side, "KX": self.x, "Busy": self.busy,
             "Job": {None: 0, "serve": 1, "restock": 2}[self.job[0] if self.job else None],
             "WkServed": int(self.week_served > 0), "WkLost": int(self.week_lost > 0)}
        if self.job:
            d["JobLot"] = self.job[1]
        for i in range(LOTS):
            d[f"LKIND+{i}"] = self.kind[i]
            d[f"LWAIT+{i}"] = self.wait[i]
            d[f"LHAND+{i}"] = 128 if self.hand[i] else int(self.let_go[i])
            if self.kind[i] != NO_KIND:
                d[f"LSTOCK+{i}"] = self.stock[i]
            if self.wait[i]:
                d[f"LSEC+{i}"] = int(self.second[i])
        return d

    def _gave_up(self, lot):
        """The car at this lot was not served in time and drove off."""
        self._lose_name(LOST_NAME)
        self.week_lost += 1
        self.lost += 1

    # ---- one tick
    def step(self, stick=NONE, fire=False):
        if self.over:
            return
        self._keeper(stick, fire)
        serving = self.job[1] if self.job and self.job[0] == "serve" else None
        for lot in range(LOTS):
            if not self.wait[lot] or lot == serving:
                continue
            self.wait[lot] -= 1
            if self.hand[lot] and self.wait[lot] <= PATIENCE - HAND_TICKS:
                self._served(lot)
            elif not self.wait[lot]:
                self._gave_up(lot)
        if self.rand8() < self.stop_chance():
            self._arrive()
        self.tick_no += 1
        self.tick += 1
        if self.tick == TICKS_PER_WEEK:
            self.tick = 0
            self._week()
            self.week += 1
            if self.week == WEEKS:
                self.week = 0
                self._season_end()

    # ---- the keeper
    def lot_here(self):
        return self.side * COLS + min(COLS - 1, self.x // LOT_DOTS)

    def _keeper(self, stick, fire):
        if self.busy:
            self.busy -= 1
            if not self.busy and self.job:
                job, lot = self.job
                self.job = None
                if job == "serve":
                    if self.wait[lot]:
                        self._served(lot)
                elif self.kind[lot] != NO_KIND:
                    full = KINDS_TABLE[self.kind[lot]][4]
                    self._pay(KINDS_TABLE[self.kind[lot]][5] * (full - self.stock[lot]))
                    self.stock[lot] = full
            return
        lot = self.lot_here()
        if fire and self.kind[lot] != NO_KIND:
            if self.wait[lot]:
                self.busy, self.job = SERVE_TICKS, ("serve", lot)
            elif self.stock[lot] < KINDS_TABLE[self.kind[lot]][4]:
                self.busy, self.job = RESTOCK_TICKS, ("restock", lot)
            if self.busy:
                return
        if stick == LEFT and self.x > 0:
            self.x -= 1
        elif stick == RIGHT and self.x < LENGTH - 1:
            self.x += 1
        elif (stick == DOWN and self.side == FAR) or (stick == UP and self.side == NEAR_SIDE):
            self.side, self.busy = 1 - self.side, ROW_TICKS      # across the road

    # ---- the week
    def _week(self):
        if self.week_lost:
            pass                                 # the name fell as each car was lost
        elif self.week_served and self.name < 255:
            self.name += 1
        self.week_served = self.week_lost = 0
        self.holiday = self.rand8() < HOLIDAY

    def _season_end(self):
        costs = sum(self.costs())
        self.cash -= costs
        if self.cash < 0:
            self.debt -= self.cash
            self.cash = 0
            self.short = True
        self.log.append((self.season, self.takings, costs, self.cash, self.debt,
                         sum(k != NO_KIND for k in self.kind), sum(self.hand), self.name))
        self.takings = 0
        self.let_go = [False] * LOTS
        if self.debt > self.L["credit"]:
            self.over = "closed"
            return
        self.season += 1
        if self.season == SEASONS:
            self.season = SEASONS - 1
            self.over = "survived"
