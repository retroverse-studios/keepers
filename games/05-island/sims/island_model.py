"""Island: the rules, in Python. The cartridge will be held to this file.

A settlement on a small island, 1720 to 1729. The governor walks the island,
gathers what the farms, boats and workshops have made, and mends what the
storms break. The people are counted, not drawn.

Every number is kept to what a 6507 can do in a few instructions: bytes,
shifts, one small multiply. Money is in dollars here and in tens on the
cartridge, so every sum of money is a multiple of ten.
"""

TICKS_PER_WEEK = 64
WEEKS = 13
SEASONS = 40
FIRST_YEAR = 1720
SEASON_NAMES = ["SPR", "SUM", "AUT", "WIN"]

ROWS, COLS = 5, 6
SQUARES = ROWS * COLS
START_HOUSES, START_FARM = 14, 15        # the middle row: houses and a farm, side by side
START_AT = 15                            # the governor starts at the farm

NONE, LEFT, RIGHT, UP, DOWN = 0, 1, 2, 3, 4      # the stick, as the cartridge numbers it

# name, year on sale, cost, where (0 land, 1 shore), makes (0 nothing, 1 food, 2 money),
# how much, a hand's wage a season, upkeep a season
KINDS_TABLE = [
    ("FARM",     0,  800, 0, 1,  20,  50,  50),
    ("BOAT",     0,  600, 1, 1,  10,  50,  50),
    ("HOUSES",   0, 1000, 0, 0,   0,   0,   0),
    ("WORKSHOP", 1, 2500, 0, 2, 120,  50, 100),
    ("SEA WALL", 1,  400, 1, 0,   0,   0,   0),
    ("CLINIC",   2, 3000, 0, 0,   0,   0, 200),
]
FARM, BOAT, HOUSES, WORKSHOP, WALL, CLINIC = range(6)
NO_KIND = 6
KIND_NAMES = [k[0] for k in KINDS_TABLE]

READY = 64                  # a farm, boat or workshop is ready to gather at this
SPOIL = 96                  # left ungathered to this, it is lost and starts again
FARM_GROWS = [1, 1, 1, 0]   # what a farm adds on its row's turn, by season: nothing in winter
RAIN = 16                   # what a rain cloud adds to a farm it passes over
ROW_TICKS = 8               # the governor: ticks to walk one square
GATHER_TICKS = 6            # ticks to gather
MEND_TICKS = 24             # ticks to mend
CLOUD_TICKS = 16            # a cloud: ticks over each square
STORM_HIT = 96              # of 256: the chance a storm breaks what it passes over

HOUSE_ROOM = 12             # people a block of houses holds
CAMP_ROOM = 12              # people who can live with no houses at all
PEOPLE_MAX = 99
HAND_PEOPLE = 8             # one hand can be hired for every eight people
EATS_SHIFT = 2              # a week's food is the people divided by four
FOOD_MAX = 400
GROW_CHANCE = 64            # of 256: the chance of one more person in a good week
MOOD_MAX = 99
START_MOOD = 60
GROW_MOOD = 40              # nobody comes to an island in a worse mood than this
RESTLESS = 25               # under this the hands stop work
HUNGRY_MOOD = 4             # what a hungry week takes off the mood
TAX = [0, 30, 40, 50]       # dollars a head, a season
TAX_NAMES = ["NONE", "LOW", "FAIR", "HIGH"]
TAX_MOOD = [2, 1, 0, -2]    # what the tax does to the mood each week
START_TAX = 2

START_DEBT = 3000
MONEY_MAX = 99990
RANK_PEOPLE = [0, 30, 50, 75]       # still governor: the rank by the number of people...
RANK_WORTH = [0, 0, 15000, 30000]   # ...and by what the island is worth: a rank needs both
RANKS = ["IN THE RED", "OUTPOST", "VILLAGE", "TOWN", "FREE PORT"]
CONTENT = 75                # the mood for the CONTENT badge

FRESH = 7                   # steps of the generator to a draw that must owe nothing to the last

# Rain and storms by season, as chances of 256 each week that the sky is clear.
RAIN_CHANCE = [112, 64, 96, 64]
STORM_CHANCE = [4, 7, 20, 14]
LEVELS = [
    #        cash   credit   the storms each year, in quarters      the rain, in quarters          the Company's due
    dict(name="EASY", cash=2500, credit=12000, storm=[3, 3, 4, 4, 4, 4, 8, 9, 8, 5],
         rain=[4, 4, 4, 4, 4, 4, 3, 2, 3, 4], due=[200, 300, 400, 500, 600, 600, 600, 600, 600, 600]),
    dict(name="NORMAL", cash=1500, credit=12000, storm=[4, 4, 4, 4, 4, 5, 10, 12, 10, 6],
         rain=[4, 4, 4, 4, 4, 4, 2, 2, 2, 4], due=[200, 300, 400, 500, 600, 600, 600, 600, 600, 600]),
    dict(name="HARD", cash=1000, credit=8000, storm=[4, 4, 5, 5, 5, 6, 12, 14, 12, 8],
         rain=[4, 4, 4, 4, 4, 3, 2, 1, 2, 3], due=[300, 400, 500, 600, 700, 700, 700, 700, 700, 700]),
]
LEVEL_NAMES = [l["name"] for l in LEVELS]


def is_shore(sq):
    return sq % COLS in (0, COLS - 1)


def resale(kind):
    return KINDS_TABLE[kind][2] // 2


def mend_cost(kind):
    return KINDS_TABLE[kind][2] // 40 * 10      # a quarter of the cost, in whole tens


class Island:
    def __init__(self, seed=1, level=1):
        self.L = LEVELS[level]
        self.level = level
        self.rand = seed & 0xFFFF or 1
        self.tick = self.week = self.season = 0
        self.turn = 0                           # whose row's turn it is
        self.kind = [NO_KIND] * SQUARES
        self.grow = [0] * SQUARES
        self.hand = [False] * SQUARES
        self.broken = [False] * SQUARES
        self.kind[START_HOUSES] = HOUSES
        self.kind[START_FARM] = FARM
        self.cash = self.L["cash"]
        self.debt = START_DEBT
        self.people = 16
        self.food = 60
        self.mood = START_MOOD
        self.tax = START_TAX                    # this season's rate...
        self.next_tax = START_TAX               # ...and the one that starts with the next
        self.sq = START_AT                      # where the governor stands
        self.busy = 0
        self.job = None                         # ("gather" or "mend", square)
        self.cloud = 0                          # 0 none, 1 rain, 2 storm
        self.cloud_row = self.cloud_col = self.cloud_dir = self.cloud_ticks = 0
        self.hungry = False                     # ever went hungry
        self.short = False                      # ever failed to pay a season in full
        self.over = None                        # "recalled", "sent home", "survived", "resigned"
        self.takings = 0
        self.gathered = self.wrecks = self.spoiled = 0
        self.log = []

    # ---- small things
    def rand8(self):
        r = self.rand
        r = (r >> 1) ^ (0xB400 if r & 1 else 0)
        self.rand = r
        return (r ^ (r >> 8)) & 0xFF

    def fresh8(self):
        """A number that owes nothing to the one before it. One step only moves the bits along, so after a low
        number (a storm is coming) the next is low too: with single steps no storm ever crossed the last two rows."""
        for _ in range(FRESH - 1):
            self.rand8()
        return self.rand8()

    def _pay(self, amount):
        """Running costs come from the till, and go on the debt when it is empty."""
        self.cash -= amount
        if self.cash < 0:
            self.debt -= self.cash
            self.cash = 0

    def _mood(self, n):
        self.mood = max(0, min(MOOD_MAX, self.mood + n))

    def works(self, sq):
        return self.kind[sq] != NO_KIND and not self.broken[sq]

    def count(self, kind):
        return sum(1 for s in range(SQUARES) if self.kind[s] == kind and not self.broken[s])

    def room(self):
        return min(PEOPLE_MAX, CAMP_ROOM + HOUSE_ROOM * self.count(HOUSES))

    def hands(self):
        return sum(self.hand)

    def hands_allowed(self):
        return self.people // HAND_PEOPLE

    def on_sale(self, kind):
        return self.season // 4 >= KINDS_TABLE[kind][1]

    def fits(self, sq, kind):
        return bool(KINDS_TABLE[kind][3]) == is_shore(sq)

    # ---- what the pages do. Time stands still on a page.
    def build(self, sq, kind):
        cost = KINDS_TABLE[kind][2]
        if (self.kind[sq] != NO_KIND or not self.on_sale(kind) or not self.fits(sq, kind)
                or self.cash < cost):
            return False
        self.cash -= cost
        self.kind[sq] = kind
        self.grow[sq] = 0
        self.hand[sq] = self.broken[sq] = False
        return True

    def pull_down(self, sq):
        if self.kind[sq] == NO_KIND or (self.job and self.job[1] == sq):
            return False
        self.cash = min(MONEY_MAX, self.cash + (0 if self.broken[sq] else resale(self.kind[sq])))
        self.kind[sq] = NO_KIND
        self.grow[sq] = 0
        self.hand[sq] = self.broken[sq] = False
        return True

    def set_hand(self, sq, on):
        if self.kind[sq] == NO_KIND or not KINDS_TABLE[self.kind[sq]][4]:
            return False
        if on and (self.hand[sq] or self.hands() >= self.hands_allowed()):
            return False
        if on:
            self._pay(KINDS_TABLE[self.kind[sq]][6])    # a season's wage on hiring, on the debt if the till is empty
        self.hand[sq] = bool(on)
        return True

    def set_tax(self, rate):
        """A new rate starts with the next season. This season's stands."""
        self.next_tax = max(0, min(len(TAX) - 1, rate))

    def borrow(self, n):
        n = max(0, min(n, self.L["credit"] - self.debt))
        self.debt += n
        self.cash += n

    def repay(self, n):
        n = max(0, min(n, self.debt, self.cash))
        self.debt -= n
        self.cash -= n

    def resign(self):
        self.over = "resigned"

    # ---- the accounts
    def costs(self):
        """A season's costs: the Company's due, the hands' wages, upkeep, interest."""
        wages = sum(KINDS_TABLE[k][6] for k, h in zip(self.kind, self.hand) if k != NO_KIND and h)
        upkeep = sum(KINDS_TABLE[k][7] for k in self.kind if k != NO_KIND)
        return (self.L["due"][self.season // 4], wages, upkeep, (self.debt // 10 >> 5) * 10)

    def taxes(self):
        return self.people * TAX[self.tax]

    def worth(self):
        return min(MONEY_MAX, self.cash - self.debt
                   + sum(resale(k) for k, b in zip(self.kind, self.broken) if k != NO_KIND and not b))

    def rank(self):
        """0-4 for a governor still in place; 5 recalled by the Company, 6 sent home by the people."""
        if self.over == "recalled":
            return 5
        if self.over == "sent home":
            return 6
        if self.debt > self.cash:
            return 0
        r = sum(1 for p, w in zip(RANK_PEOPLE, RANK_WORTH) if self.people >= p and self.worth() >= w)
        if self.over == "resigned":
            r = min(r, 3)                       # FREE PORT is kept for ten years served
        return r

    def badges(self):
        b = []
        if self.debt == 0:
            b.append("DEBT FREE")
        if not self.hungry:
            b.append("NEVER HUNGRY")
        if self.mood >= CONTENT:
            b.append("CONTENT")
        if all(self.count(k) for k in range(6)):
            b.append("EVERY KIND")
        return b

    def dump(self):
        d = {"Rand": self.rand & 0xFF, "Rand+1": self.rand >> 8,
             "Tick": self.tick, "Week": self.week, "Season": self.season, "Turn": self.turn,
             "Cash": (self.cash // 10) & 0xFF, "Cash+1": (self.cash // 10) >> 8,
             "Debt": (self.debt // 10) & 0xFF, "Debt+1": (self.debt // 10) >> 8,
             "Takings": (self.takings // 10) & 0xFF, "Takings+1": (self.takings // 10) >> 8,
             "Food": self.food & 0xFF, "Food+1": self.food >> 8,
             "People": self.people, "Mood": self.mood, "Tax": self.tax, "NextTax": self.next_tax,
             "Short": int(self.short), "Hungry": int(self.hungry),
             "Over": {None: 0, "recalled": 1, "survived": 2, "resigned": 3, "sent home": 4}[self.over],
             "Sq": self.sq, "Busy": self.busy,
             "Job": {None: 0, "gather": 1, "mend": 2}[self.job[0] if self.job else None],
             "Cloud": self.cloud}
        if self.job:
            d["JobSq"] = self.job[1]
        if self.cloud:
            d.update({"CloudRow": self.cloud_row, "CloudCol": self.cloud_col,
                      "CloudDir": self.cloud_dir & 0xFF, "CloudTicks": self.cloud_ticks})
        for i in range(SQUARES):
            d[f"SKIND+{i}"] = self.kind[i]
            d[f"SGROW+{i}"] = self.grow[i]
            d[f"SFLAG+{i}"] = int(self.hand[i]) | int(self.broken[i]) << 1
        return d

    # ---- one tick
    def step(self, stick=NONE, fire=False):
        """One tick. Returns True if the governor has work to do here and fire did it,
        or False if a fresh press of fire here would open the square's page."""
        if self.over:
            return True
        worked = self._governor(stick, fire)
        self._row()
        self._cloud()
        self.tick += 1
        if self.tick == TICKS_PER_WEEK:
            self.tick = 0
            self._week()
        return worked

    def work_here(self):
        """What fire would do where the governor stands: "mend", "gather" or None."""
        sq = self.sq
        if self.kind[sq] == NO_KIND:
            return None
        if self.broken[sq]:
            return "mend"
        if KINDS_TABLE[self.kind[sq]][4] and self.grow[sq] >= READY:
            return "gather"
        return None

    def _governor(self, stick, fire):
        if self.busy:
            self.busy -= 1
            if self.busy == 0 and self.job:
                what, sq = self.job
                self.job = None
                if what == "gather":
                    self._gather(sq)
                elif self.broken[sq]:
                    self.broken[sq] = False
            return True
        if fire:
            what = self.work_here()
            if what == "mend":
                self._pay(mend_cost(self.kind[self.sq]))    # on the debt, if the till is empty
                self.job, self.busy = ("mend", self.sq), MEND_TICKS
                return True
            if what == "gather":
                self.job, self.busy = ("gather", self.sq), GATHER_TICKS
                return True
            return False
        r, c = divmod(self.sq, COLS)
        if stick == UP and r > 0:
            r -= 1
        elif stick == DOWN and r < ROWS - 1:
            r += 1
        elif stick == LEFT and c > 0:
            c -= 1
        elif stick == RIGHT and c < COLS - 1:
            c += 1
        if r * COLS + c != self.sq:
            self.sq = r * COLS + c
            self.busy = ROW_TICKS
        return True

    def _gather(self, sq):
        """Take in what a farm, boat or workshop has made."""
        if self.kind[sq] == NO_KIND or self.broken[sq] or self.grow[sq] < READY:
            return                               # a storm got there first
        _, _, _, _, makes, much, _, _ = KINDS_TABLE[self.kind[sq]]
        self.grow[sq] = 0
        self.gathered += 1
        if makes == 1:
            self.food = min(FOOD_MAX, self.food + much)
        else:
            self.cash = min(MONEY_MAX, self.cash + much)
            self.takings = min(MONEY_MAX, self.takings + much)

    def _grows(self, kind):
        """What a farm, boat or workshop adds on its row's turn. A farm stands
        still in winter, and in a dry year on some of its turns."""
        if kind != FARM:
            return 1
        if (self.tick & 3) >= self.L["rain"][self.season // 4]:
            return 0
        return FARM_GROWS[self.season % 4]

    def _row(self):
        """One row has its turn each tick: its farms, boats and workshops get on
        with it, and a hand gathers what is ready."""
        base = self.turn * COLS
        self.turn = (self.turn + 1) % ROWS
        for sq in range(base, base + COLS):
            k = self.kind[sq]
            if k == NO_KIND or self.broken[sq] or not KINDS_TABLE[k][4]:
                continue
            if self.grow[sq] < READY:
                self.grow[sq] += self._grows(k)
            elif self.job and self.job[1] == sq:
                pass                             # the governor is gathering it
            elif self.hand[sq] and self.mood >= RESTLESS:
                self._gather(sq)
            else:
                self.grow[sq] += 1               # it waits, and spoils
                if self.grow[sq] == SPOIL:
                    self.grow[sq] = 0
                    self.spoiled += 1

    # ---- the weather: one cloud at a time, along one row, a square at a time
    def _cloud(self):
        if not self.cloud:
            return
        self.cloud_ticks -= 1
        if self.cloud_ticks:
            return
        self.cloud_col += self.cloud_dir
        if not 0 <= self.cloud_col < COLS:
            self.cloud = 0
            return
        self.cloud_ticks = CLOUD_TICKS
        self._under()

    def _under(self):
        """What the cloud does to the square it has just come over."""
        sq = self.cloud_row * COLS + self.cloud_col
        k = self.kind[sq]
        if self.cloud == 1:
            if k == FARM and not self.broken[sq]:
                self.grow[sq] = min(READY, self.grow[sq] + RAIN)
            return
        if k == NO_KIND or self.broken[sq]:
            return
        if k == WALL:                           # a sea wall stops the storm, and is broken by it
            self.broken[sq] = True
            self.cloud = 0
            return
        if k == BOAT or self.fresh8() < STORM_HIT:    # a boat is always lost to it
            self.broken[sq] = True
            self.grow[sq] = 0
            self.wrecks += 1

    def _weather(self):
        """Once a week, under a clear sky: perhaps a new cloud."""
        if self.cloud:
            return
        year, s = self.season // 4, self.season % 4
        storm = min(255, STORM_CHANCE[s] * self.L["storm"][year] // 4)
        rain = RAIN_CHANCE[s] * self.L["rain"][year] // 4
        r = self.fresh8()
        if r < storm:
            self.cloud = 2
        elif r < storm + rain:
            self.cloud = 1
        else:
            return
        r = self.fresh8()
        self.cloud_row = (r & 0x7F) * ROWS >> 7
        self.cloud_dir = 1 if r & 0x80 else -1
        self.cloud_col = 0 if self.cloud_dir == 1 else COLS - 1
        self.cloud_ticks = CLOUD_TICKS
        self._under()

    # ---- the week and the season
    def _week(self):
        need = self.people >> EATS_SHIFT
        fed = self.food >= need
        if fed:
            self.food -= need
        else:
            self.food = 0
            self.hungry = True
            self._mood(-HUNGRY_MOOD)
            if self.people > 1:
                self.people -= 1
        crowded = self.people > self.room()
        if crowded:
            self._mood(-1)
        self._mood(TAX_MOOD[self.tax] + (1 if fed and not crowded else 0)
                   + (1 if self.count(CLINIC) else 0))
        if fed and self.people < self.room() and self.mood >= GROW_MOOD:
            # Not a fresh number, so the chance is not GROW_CHANCE's 1 in 4 but about 1 in 6: after a week with no
            # cloud the last number was high, and this one is likely to be. The game was tuned and played with it so.
            if self.rand8() < GROW_CHANCE:
                self.people += 1
        if self.mood == 0:
            self.over = "sent home"
            return
        self._weather()
        self.week += 1
        if self.week == WEEKS:
            self.week = 0
            self._season_end()

    def _season_end(self):
        taxes = self.taxes()
        self.cash = min(MONEY_MAX, self.cash + taxes)
        self.takings = min(MONEY_MAX, self.takings + taxes)
        costs = sum(self.costs())
        self.cash -= costs
        if self.cash < 0:
            self.debt -= self.cash
            self.cash = 0
            self.short = True
        self.log.append((self.season, self.takings, costs, self.cash, self.debt,
                         sum(k != NO_KIND for k in self.kind), self.people, self.food, self.mood))
        self.takings = 0
        if self.debt > self.L["credit"]:
            self.over = "recalled"
            return
        self.tax = self.next_tax                # the rate chosen since the last pay day starts now
        self.season += 1
        if self.season == SEASONS:
            self.season = SEASONS - 1
            self.over = "survived"
