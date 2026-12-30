"""Paddock: the rules, in whole numbers only so a 6507 can match them.

One tick is four frames, 15 ticks a second. Nothing here draws or reads keys.

The cartridge will be held to this file tick by tick, so the order things
happen in, and every call for a random number, is part of the rules. All
money is in whole tens of dollars.
"""

TICKS_PER_WEEK = 64
WEEKS = 13                   # in a season
SEASONS = 40                 # season 0 is spring 1925; the last is winter 1934
FIRST_YEAR = 1925
SEASON_NAMES = ["SPR", "SUM", "AUT", "WIN"]
PENS = 5

# ---- the animals. One of each kind at most: visitors come for variety.
# The draws are set against the fair price, a dollar for each 64: three cheap
# animals fall just short of a $2 ticket, a fourth earns it, and a full park
# with the tyrannosaur earns $3. If the one left out is the stegosaur or the
# triceratops, it earns it even while one of the five is hungry.
#   name, year out (0 = 1925), price, draw, feed $, appetite a week, fence wear a week,
#   danger (chance in 256 that a visitor is hurt, each scare), ticks to a move when loose,
#   meat-eater, hands' wages a season
ANIMALS = [
    ("IGUANODON",   0, 1500, 28, 30, 16, 2,  6, 24, False, 200),
    ("STEGOSAUR",   0, 2500, 18, 50, 14, 2, 10, 28, False, 400),
    ("TRICERATOPS", 0, 3500, 17, 80, 18, 3, 20, 20, False, 600),
    ("BRACHIOSAUR", 1, 5000, 22, 200, 22, 3,  8, 32, False, 800),
    ("ALLOSAUR",    1, 7000, 28, 150, 18, 5, 48, 12, True,  1100),
    ("TYRANNOSAUR", 3, 12000, 44, 250, 20, 6, 72, 10, True, 2000),
]
KINDS = len(ANIMALS)
NO_KIND = KINDS
IGUANODON, STEGOSAUR, TRICERATOPS, BRACHIOSAUR, ALLOSAUR, TYRANNOSAUR = range(KINDS)

IN, LOOSE, DARTED = 0, 1, 2  # where a pen's animal is

HUNGRY = 128                 # at this hunger an animal sulks and pushes at its fence
STARVING = 208               # at this one it is likely to fall sick
FEED_AT = 32                 # no feeding an animal that is less hungry than this
SICK_MAX = 4                 # weeks sick, untreated, before it dies
SICK_CHANCE, STARVE_CHANCE = 2, 40       # of falling sick in a week, in 256
VET = 150

# ---- fences
#   name, strength when mended, cost to put up, cost to mend
FENCES = [("WIRE", 192, 0, 30), ("TIMBER", 224, 600, 50), ("STEEL", 255, 1500, 80)]
WEAK = 96                    # below this a fence may give way
CAUGHT_FENCE = 100           # a fence roped shut after an escape
PEN_COST = [0, 1000, 1500, 2000, 3000]   # to build each pen, in order
PEN_UPKEEP = 200             # a built pen, a season

# ---- the keeper
LENGTH = 48                  # dots from a pen's gate to the fence on the visitors' path
NEAR = 4
ROW_TICKS = 8                # to walk to the next pen, along the lane or the path
FEED_TICKS, MEND_TICKS, DART_TICKS = 12, 24, 8

# ---- an escape
STAY_OPEN, CLEAR_PATH, WARDENS = range(3)
WARDEN_FEE, WARDEN_TICKS = 400, 96
SCARE_EVERY = 16             # ticks
HURT_COST = 300
NAME_ESCAPE, NAME_SCARE, NAME_HURT, NAME_DEATH = 8, 2, 24, 16

# ---- visitors
SEASON_CROWD = [10, 16, 10, 4]           # spring, summer, autumn, winter
PRICE_MAX = 4                            # a ticket is $1 to $4
PRICE_CROWD = [0, 16, 10, 8, 6]          # sixteenths of the crowd that pay each price
START_NAME = 128
HIDES_SHIFT = 2                          # a hungry or sick animal hides: its draw less draw >> this (a quarter)
STALL_SHIFT = 4                          # the stalls: each animal worth seeing adds a visitor's dollar >> this
FAIR_SHIFT = 6                           # a dollar more is fair for each 2**this of draw

START_DEBT = 3000
LEVELS = [
    dict(name="EASY", start_cash=2500, credit=12000, hurt_max=4, storm=6,
         year=[12, 14, 16, 17, 18, 14, 11, 9, 10, 12],
         rates=[200, 250, 350, 450, 600, 750, 750, 750, 750, 750]),
    dict(name="NORMAL", start_cash=1500, credit=12000, hurt_max=3, storm=10,
         year=[12, 14, 16, 17, 18, 13, 9, 7, 8, 10],
         rates=[300, 400, 500, 650, 800, 1000, 1000, 1000, 1000, 1000]),
    dict(name="HARD", start_cash=1500, credit=10000, hurt_max=2, storm=16,
         year=[12, 14, 16, 17, 18, 12, 8, 6, 7, 9],
         rates=[300, 400, 500, 650, 800, 1000, 1000, 1000, 1000, 1000]),
]
LEVEL_NAMES = [lv["name"] for lv in LEVELS]
STORM_SEASON = [2, 1, 2, 1]              # storms come in spring and autumn

RANK_WORTH = [0, 10000, 30000, 60000]
RANKS = ["IN THE RED", "GETTING BY", "FINE PARK", "COUNTY PRIDE", "WORLD FAMOUS"]
MONEY_MAX = 99990            # the till holds no more, and no page shows more: four digits of tens

NONE, LEFT, RIGHT, UP, DOWN = range(5)


def resale(kind):
    return ANIMALS[kind][2] // 2


class Park:
    def __init__(self, seed=1, level=1):
        self.level = level
        self.L = LEVELS[level]
        self.rand = (seed & 0xFFFF) or 1
        self.tick_no = 0
        self.season, self.week, self.tick = 0, 0, 0
        self.cash, self.debt = self.L["start_cash"], START_DEBT
        self.built = [True, False, False, False, False]
        self.kind = [IGUANODON] + [NO_KIND] * 4
        self.state = [IN] * PENS
        self.hunger = [0] * PENS
        self.sick = [0] * PENS           # weeks sick; 0: well
        self.fence = [FENCES[0][1]] + [0] * 4
        self.grade = [0] * PENS
        self.path_row = [0] * PENS       # where a loose animal is on the visitors' path
        self.move_t = [0] * PENS
        self.price = 1                   # of a ticket, in dollars
        self.name = START_NAME           # the park's good name, 0 to 255
        self.hurt = 0                    # visitors hurt, ever
        self.escapes = 0
        self.cleared = False             # the visitors are in the shelters
        self.warden_t = 0
        self.pending = False             # an animal has just broken out: the alarm page is up
        self.open_ticks = 0              # ticks this week with visitors on the path
        self.crowd = 0                   # last week's visitors, in tens
        self.row, self.x = 0, 0          # the keeper
        self.busy, self.job = 0, None    # job: ("feed" | "mend" | "dart", pen)
        self.over = None                 # None, "closed", "shut", "survived" or "sold"
        self.short = False
        self.takings = self.stalls = 0   # this season: all the money in, and the stalls' part of it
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

    # ---- what the visitors see
    def on_show(self, p):
        return self.kind[p] != NO_KIND and self.state[p] == IN

    def draw(self):
        """How strongly the park pulls a crowd. A hungry or sick animal hides
        and counts for a quarter less."""
        d = 0
        for p in range(PENS):
            if self.on_show(p):
                k = ANIMALS[self.kind[p]][3]
                d += k - (k >> HIDES_SHIFT) if self.hunger[p] >= HUNGRY or self.sick[p] else k
        return d

    def fair_price(self):
        """The ticket price the visitors think fair for what there is to see."""
        return min(PRICE_MAX, 1 + (self.draw() >> FAIR_SHIFT))

    def crowd_now(self):
        """Tens of visitors in a whole week, as things stand."""
        a = SEASON_CROWD[self.season % 4] * self.L["year"][self.season // 4] // 4
        c = a * self.draw() // 64
        c = c * self.name >> 8
        return c * PRICE_CROWD[self.price] >> 4

    def loose(self):
        return [p for p in range(PENS) if self.kind[p] != NO_KIND and self.state[p] != IN]

    # ---- the pen's page and the books
    def owned(self, kind):
        return kind in self.kind

    def next_pen(self):
        return self.built.index(False) if False in self.built else None

    def build_pen(self):
        p = self.next_pen()
        if p is None or self.cash < PEN_COST[p]:
            return False
        self.cash -= PEN_COST[p]
        self.built[p] = True
        self.fence[p], self.grade[p] = FENCES[0][1], 0
        return True

    def buy_animal(self, p, kind):
        _, out, price, *_ = ANIMALS[kind]
        if (not self.built[p] or self.kind[p] != NO_KIND or self.owned(kind)
                or out > self.season // 4 or self.cash < price):
            return False
        self.cash -= price
        self.kind[p], self.state[p], self.hunger[p], self.sick[p] = kind, IN, 0, 0
        return True

    def sell_animal(self, p):
        """Half price, and only an animal that is in its pen and well."""
        if not self.on_show(p) or self.sick[p]:
            return False
        self.cash = min(MONEY_MAX, self.cash + resale(self.kind[p]))
        self.kind[p] = NO_KIND
        return True

    def better_fence(self, p):
        g = self.grade[p] + 1
        if not self.built[p] or g >= len(FENCES) or self.cash < FENCES[g][2]:
            return False
        self.cash -= FENCES[g][2]
        self.grade[p], self.fence[p] = g, FENCES[g][1]
        return True

    def vet(self, p):
        if self.kind[p] == NO_KIND or not self.sick[p]:
            return False
        self._pay(VET)
        self.sick[p] = 0
        return True

    def set_price(self, price):
        if 1 <= price <= PRICE_MAX:
            self.price = price

    def borrow(self, n):
        n = max(0, min(n, self.L["credit"] - self.debt))
        self.debt += n
        self.cash += n

    def repay(self, n):
        n = max(0, min(n, self.debt, self.cash))
        self.debt -= n
        self.cash -= n

    def alarm(self, choice):
        """The answer to the alarm page."""
        if not self.pending:
            return
        self.pending = False
        if choice != STAY_OPEN:
            self.cleared = True
        if choice == WARDENS and not self.warden_t:
            self._pay(WARDEN_FEE)
            self.warden_t = WARDEN_TICKS

    def costs(self):
        """A season's costs: rates, the hands' wages, the pens' upkeep, interest."""
        wages = sum(ANIMALS[k][10] for k in self.kind if k != NO_KIND)
        return (self.L["rates"][self.season // 4], wages, PEN_UPKEEP * sum(self.built),
                (self.debt // 10 >> 5) * 10)

    def worth(self):
        return min(MONEY_MAX, self.cash - self.debt + sum(resale(k) for k in self.kind if k != NO_KIND)
                   + sum(PEN_COST[p] // 2 for p in range(PENS) if self.built[p]))

    # ---- the end of the game: a rank and some badges
    def rank(self):
        """0-4 for a park still open, by what it is worth; 5 and up for one
        that closed or was shut, by the year."""
        if self.over in ("closed", "shut"):
            return 5 + self.season // 4
        r = sum(self.worth() >= w for w in RANK_WORTH)
        top = self.over != "sold" and self.full()     # the top rank is for ten years and a full park
        return r if top else min(r, len(RANKS) - 2)

    def full(self):
        return all(k != NO_KIND for k in self.kind)

    def sell_park(self):
        """The owner sells up: the game ends, and the park is ranked by what it is worth."""
        if not self.over:
            self.over = "sold"

    def badges(self):
        return [name for name, won in (("DEBT FREE", self.debt == 0), ("NEVER SHORT", not self.short),
                                       ("FULL PARK", self.full()),
                                       ("NO ESCAPE", not self.escapes)) if won]

    # ---- one tick
    def step(self, stick=NONE, fire=False):
        if self.over:
            return
        if self.pending:
            self.alarm(STAY_OPEN)        # fire on the alarm page's first line
        self._keeper(stick, fire)
        for p in range(PENS):
            self._roam(p)
        self._wardens()
        if not self.cleared:
            self.open_ticks += 1
            if self.tick % SCARE_EVERY == 0:
                self._scare()
                if self.over:
                    return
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
    def _keeper(self, stick, fire):
        if self.busy:
            self.busy -= 1
            if not self.busy and self.job:
                self._finish(*self.job)
                self.job = None
            return
        p = self.row
        if fire:
            if self.x >= LENGTH - NEAR:
                caught = [q for q in range(PENS) if self.kind[q] != NO_KIND and self.state[q] == LOOSE
                          and self.path_row[q] == p]
                if caught:
                    self.state[caught[0]] = DARTED
                    self.busy, self.job = DART_TICKS, ("dart", caught[0])
                elif self.built[p] and self.fence[p] < FENCES[self.grade[p]][1]:
                    self.busy, self.job = MEND_TICKS, ("mend", p)
            elif self.x == 0 and self.on_show(p) and self.hunger[p] >= FEED_AT:
                self.busy, self.job = FEED_TICKS, ("feed", p)
            if self.busy:
                return
        if stick == LEFT and self.x > 0:
            self.x -= 1
        elif stick == RIGHT and self.x < LENGTH:
            self.x += 1
        elif stick in (UP, DOWN) and self.x in (0, LENGTH):
            row = p + (1 if stick == DOWN else -1)
            if 0 <= row < PENS:
                self.row, self.busy = row, ROW_TICKS

    def _finish(self, job, p):
        if job == "feed":
            if self.on_show(p):
                self._pay(ANIMALS[self.kind[p]][4])
                self.hunger[p] = 0
        elif job == "mend":
            self._pay(FENCES[self.grade[p]][3])
            self.fence[p] = FENCES[self.grade[p]][1]
        elif job == "dart":
            self._home(p)

    def _home(self, p):
        """A loose animal is back in its pen, behind a fence roped shut."""
        self.state[p] = IN
        self.fence[p] = CAUGHT_FENCE
        if not self.loose():
            self.cleared = False
            self.warden_t = 0

    # ---- a loose animal, on the visitors' path
    def _roam(self, p):
        if self.kind[p] == NO_KIND or self.state[p] != LOOSE:
            return
        self.move_t[p] -= 1
        if self.move_t[p]:
            return
        kind = ANIMALS[self.kind[p]]
        self.move_t[p] = kind[8]
        row = self.path_row[p]
        if kind[9] and self.x >= LENGTH - NEAR and self.row != row:
            step = 1 if row > self.row else -1       # a meat-eater keeps away from the keeper
        else:
            step = 1 if self.rand8() & 1 else -1
        if not 0 <= row + step < PENS:
            step = -step
        self.path_row[p] = row + step

    def _wardens(self):
        if not self.warden_t:
            return
        self.warden_t -= 1
        if not self.warden_t:
            for p in self.loose():
                self._home(p)

    def _scare(self):
        """Visitors on the path with an animal loose among them."""
        for p in range(PENS):
            if self.kind[p] == NO_KIND or self.state[p] != LOOSE:
                continue
            self._lose_name(NAME_SCARE)
            if self.rand8() < ANIMALS[self.kind[p]][7]:
                self.hurt += 1
                self._lose_name(NAME_HURT)
                self._pay(HURT_COST)
                if self.hurt >= self.L["hurt_max"]:
                    self.over = "shut"
                    return

    # ---- the week
    def _week(self):
        # the gate: last week's visitors, for the ticks the path was open
        self.crowd = self.crowd_now()
        came = self.crowd * self.open_ticks >> 6
        # the stalls, shows and rides: the more animals worth seeing, the
        # longer a visitor stays and the more he spends
        seen = sum(1 for p in range(PENS)
                   if self.on_show(p) and self.hunger[p] < HUNGRY and not self.sick[p])
        stalls = (came * seen >> STALL_SHIFT) * 10
        take = came * self.price * 10 + stalls
        self.cash = min(MONEY_MAX, self.cash + take)
        self.takings += take
        self.stalls += stalls
        self.open_ticks = 0
        # the park's name
        trouble = bool(self.loose())
        hungry = False
        for p in range(PENS):
            if self.on_show(p):
                if self.sick[p] or self.hunger[p] >= STARVING:
                    trouble = True
                elif self.hunger[p] >= HUNGRY:
                    hungry = True
        if self.price > self.fair_price():
            self._lose_name(2)
        elif trouble:
            self._lose_name(1)
        elif hungry:
            pass
        elif self.name < 255:
            self.name += 1
        # the animals
        for p in range(PENS):
            if not self.on_show(p):
                continue
            kind = ANIMALS[self.kind[p]]
            self.hunger[p] = min(255, self.hunger[p] + kind[5])
            hungry = self.hunger[p] >= HUNGRY
            if self.sick[p]:
                self.sick[p] += 1
                if self.sick[p] > SICK_MAX:
                    self._dies(p)
                    continue
            elif self.rand8() < (STARVE_CHANCE if self.hunger[p] >= STARVING else SICK_CHANCE):
                self.sick[p] = 1
            self.fence[p] = max(0, self.fence[p] - kind[6] * (2 if hungry else 1))
            if self.fence[p] < WEAK and not self.sick[p]:
                if self.rand8() < WEAK - self.fence[p]:
                    self._escape(p)
        # a storm
        if self.rand8() < self.L["storm"] * STORM_SEASON[self.season % 4]:
            blow = 24 + (self.rand8() & 31)
            for p in range(PENS):
                if self.built[p]:
                    self.fence[p] = max(0, self.fence[p] - blow)

    def _dies(self, p):
        self.kind[p] = NO_KIND
        self._lose_name(NAME_DEATH)

    def _escape(self, p):
        self.state[p] = LOOSE
        self.path_row[p] = p
        self.move_t[p] = ANIMALS[self.kind[p]][8]
        self.escapes += 1
        self._lose_name(NAME_ESCAPE)
        self.pending = True

    def _season_end(self):
        costs = sum(self.costs())
        self.cash -= costs
        if self.cash < 0:
            self.debt -= self.cash
            self.cash = 0
            self.short = True
        self.log.append((self.season, self.takings, costs, self.cash, self.debt,
                         sum(k != NO_KIND for k in self.kind), sum(self.built), self.name))
        self.takings = self.stalls = 0
        if self.debt > self.L["credit"]:
            self.over = "closed"
            return
        self.season += 1
        if self.season == SEASONS:
            self.season = SEASONS - 1
            self.over = "survived"

    # ---- for tools/compare.py: the cartridge's memory, by its names
    def dump(self):
        d = {"Rand": self.rand & 0xFF, "Rand+1": self.rand >> 8,
             "Tick": self.tick, "Week": self.week, "Season": self.season,
             "Cash": (self.cash // 10) & 0xFF, "Cash+1": (self.cash // 10) >> 8,
             "Debt": (self.debt // 10) & 0xFF, "Debt+1": (self.debt // 10) >> 8,
             "Takings": (self.takings // 10) & 0xFF, "Takings+1": (self.takings // 10) >> 8,
             "Stalls": (self.stalls // 10) & 0xFF, "Stalls+1": (self.stalls // 10) >> 8,
             "Short": int(self.short), "Escapes": min(255, self.escapes),
             "Over": {None: 0, "closed": 1, "survived": 2, "shut": 3, "sold": 4}[self.over],
             "Built": sum(self.built), "Row": self.row, "MX": self.x, "Busy": self.busy,
             "Job": {None: 0, "feed": 1, "mend": 2, "dart": 3}[self.job[0] if self.job else None],
             "Price": self.price, "Name": self.name, "Hurt": self.hurt, "Cleared": int(self.cleared),
             "WardenT": self.warden_t, "Pending": int(self.pending), "OpenTicks": self.open_ticks,
             "Crowd": self.crowd}
        if self.job:
            d["JobT"] = self.job[1]
        for p in range(PENS):
            d[f"PKind+{p}"] = self.kind[p]
            if self.built[p]:
                d[f"PFence+{p}"] = self.fence[p]
                d[f"PGRADE+{p}"] = self.grade[p]
            if self.kind[p] != NO_KIND:
                d.update({f"PState+{p}": self.state[p], f"PHunger+{p}": self.hunger[p],
                          f"PSICK+{p}": self.sick[p]})
                if self.state[p] == LOOSE:
                    d.update({f"PPATH+{p}": self.path_row[p], f"PMOVE+{p}": self.move_t[p]})
        return d
