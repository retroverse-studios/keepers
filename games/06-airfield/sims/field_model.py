"""Airfield: the rules, in Python. The cartridge will be held to this file.

A country airstrip, 1946 to 1955. Planes land and park on the apron. The
keeper walks to each, fuels it and mends it, and walks out to mow the runway.
Nobody gives orders to planes in the air.

Every number is kept to what a 6507 can do in a few instructions. Money is in
dollars here and in tens on the cartridge, so every sum is a multiple of ten.
"""

TICKS_PER_WEEK = 64
WEEKS = 13
SEASONS = 40
FIRST_YEAR = 1946
SEASON_NAMES = ["SPR", "SUM", "AUT", "WIN"]

NONE, LEFT, RIGHT, UP, DOWN = 0, 1, 2, 3, 4      # the stick, as the cartridge numbers it
RUNWAY, APRON = 0, 1                             # where the keeper is

NO_HAND, HIRED, LEAVING = 0, 1, 2                # the hand: leaving, he works out the season he is paid for

PLACES = 6
PLACE_DOTS = 8
LENGTH = PLACES * PLACE_DOTS
START_PLACES = 2

# name, the runway it needs, landing fee, fuel it takes, what a repair pays,
# chance of 256 that it lands with trouble, a night's hangar rent
PLANES = [
    ("LIGHT", 0, 30, 4, 150, 40, 50),
    ("TWIN", 1, 60, 8, 200, 48, 80),
    ("LINER", 2, 120, 12, 350, 32, 140),
]
LIGHT, TWIN, LINER = range(3)
NO_PLANE = 3
WANT_FUEL, WANT_MEND = 1, 2
MIX = [[16, 0, 0], [10, 6, 0], [6, 6, 4]]        # by runway: of 16 planes overhead, how many of each kind come

FUEL_SELL, FUEL_BUY = 30, 10        # dollars a unit
PARTS_LOT, PARTS_COST = 4, 200      # a box of parts
FUEL_WEEKS, PARTS_WEEKS = 2, 3      # how long an order takes
TANKS = [24, 48, 96]                # what the tank holds
TANK_COST = [0, 2000, 4000]
RUNWAYS = ["GRASS", "LONG GRASS", "PAVED"]
RUNWAY_COST = [0, 4000, 9000]
RUNWAY_UPKEEP = [0, 300, 1000]
PLACE_COST, PLACE_UPKEEP = 1500, 100
HANGAR_COST, HANGAR_UPKEEP = 2000, 200
HAND_WAGE = 250                     # a season, paid ahead: on hiring, then as each season ends for the next
TANK_UPKEEP = 100                   # for each size above the first

STAY = 128                          # ticks a plane stays: two weeks. It must be seen to in that time
HAND_TICKS = 24                     # the hand fuels a plane this long after it parks
APPROACH = 16                       # ticks from the circuit to the apron
ROW_TICKS = 8                       # ticks to walk between the apron and the runway
FUEL_TICKS = 10
MEND_TICKS = 40
MOW_TICKS = 24
MOW = 80                            # what one mowing takes off the grass
ROUGH_MAX = 160                     # a runway rougher than this turns planes away
GRASS = [28, 36, 14, 0]             # how much the grass grows in a week, by season
STORM = 12                          # of 256: a storm in the week, which leaves the runway rough
STORM_ROUGH = 60
FOG = [10, 0, 24, 48]               # of 256: the field is closed for the week, by season
SHOW = 20                           # of 256: an air show week in summer, with twice the planes
START_NAME = 128
LOST_NAME = 4                       # a plane that waited and left
FRESH = 7                           # steps of the generator before a draw that must owe nothing to the last
AWAY_NAME = 2                       # a plane turned away by long grass
SEASON_AIR = [8, 13, 8, 3]        # how busy the sky is, by season

START_DEBT = 3000
MONEY_MAX = 99990
RANK_WORTH = [0, 10000, 18000, 30000]
SOLD_RANK = 2                       # the best a lease given up can be: FLYING CLUB
RANKS = ["IN THE RED", "GETTING BY", "FLYING CLUB", "AIR PARK", "AIRPORT"]

LEVELS = [
    dict(name="EASY", cash=2500, credit=12000, year=[8, 10, 12, 13, 14, 9, 7, 6, 7, 8]),
    dict(name="NORMAL", cash=1500, credit=12000, year=[8, 10, 12, 13, 14, 8, 6, 5, 6, 7]),
    dict(name="HARD", cash=1500, credit=10000, year=[7, 9, 11, 12, 13, 7, 5, 4, 5, 6]),
]
LEASE = [300, 400, 500, 600, 700, 800, 800, 800, 800, 800]
LEVEL_NAMES = [l["name"] for l in LEVELS]


class Field:
    def __init__(self, seed=1, level=1):
        self.L = LEVELS[level]
        self.level = level
        self.rand = seed & 0xFFFF or 1
        self.tick = self.week = self.season = 0
        self.places = START_PLACES
        self.plane = [NO_PLANE] * PLACES
        self.want = [0] * PLACES
        self.wait = [0] * PLACES
        self.hangars = 0                        # the first so many places have a hangar
        self.runway = 0
        self.rough = 0
        self.tank = 0
        self.fuel = TANKS[0]
        self.parts = 2
        self.fuel_due = self.parts_due = 0      # weeks until an order comes; 0 none
        self.hand = NO_HAND
        self.air = NO_PLANE                     # the plane in the circuit
        self.air_ticks = 0
        self.closed = False                     # fog this week
        self.show = False                       # an air show this week
        self.cash = self.L["cash"]
        self.debt = START_DEBT
        self.name = START_NAME
        self.side, self.x = APRON, PLACE_DOTS // 2
        self.busy = 0
        self.job = None                         # ("fuel" | "mend", place) or ("mow", 0)
        self.week_served = self.week_lost = 0
        self.short = False
        self.over = None                        # "closed", "survived", "sold"
        self.takings = 0
        self.served = self.lost = self.away = 0
        self.log = []

    def rand8(self):
        r = self.rand
        r = (r >> 1) ^ (0xB400 if r & 1 else 0)
        self.rand = r
        return (r ^ (r >> 8)) & 0xFF

    def fresh8(self):
        """A number that owes nothing to the one before it. One step only moves the bits along, so after
        a low number (a plane has come) the next is likely to be low too (and it wants mending)."""
        for _ in range(FRESH - 1):
            self.rand8()
        return self.rand8()

    def _earn(self, n):
        self.cash = min(MONEY_MAX, self.cash + n)
        self.takings = min(MONEY_MAX, self.takings + n)

    def _lose_name(self, n):
        self.name = max(0, self.name - n)
        self.week_lost = 1

    # ---- the sky
    def traffic(self):
        t = SEASON_AIR[self.season % 4] * self.L["year"][self.season // 4] // 4
        return min(255, t * 2) if self.show else t

    def place_here(self):
        return self.x // PLACE_DOTS

    # ---- what the books do. Time stands still on the page.
    def _buy(self, cost):
        if self.cash < cost:
            return False
        self.cash -= cost
        return True

    def order_fuel(self):
        """Fill the tank: paid for now, here in two weeks."""
        need = TANKS[self.tank] - self.fuel
        if self.fuel_due or need <= 0 or not self._buy(need * FUEL_BUY):
            return False
        self.fuel_due = FUEL_WEEKS
        self.fuel_coming = need
        return True

    def order_parts(self):
        if self.parts_due or self.parts + PARTS_LOT > 99 or not self._buy(PARTS_COST):
            return False
        self.parts_due = PARTS_WEEKS
        return True

    def build_place(self):
        if self.places >= PLACES or not self._buy(PLACE_COST):
            return False
        self.places += 1
        return True

    def build_hangar(self):
        if self.hangars >= self.places or not self._buy(HANGAR_COST):
            return False
        self.hangars += 1
        return True

    def build_tank(self):
        if self.tank >= 2 or not self._buy(TANK_COST[self.tank + 1]):
            return False
        self.tank += 1
        return True

    def build_runway(self):
        if self.runway >= 2 or not self._buy(RUNWAY_COST[self.runway + 1]):
            return False
        self.runway += 1
        if self.runway == 2:
            self.rough = 0
        return True

    def set_hand(self, on):
        """Hire the hand, or give him notice. A season's wage is paid on hiring, whenever in the season
        that is. Given notice, he works out the season he is paid for, and until it ends he can be asked
        to stay for nothing more."""
        if on and self.hand == LEAVING:
            self.hand = HIRED
        elif on and self.hand == NO_HAND and self._buy(HAND_WAGE):
            self.hand = HIRED
        elif not on and self.hand == HIRED:
            self.hand = LEAVING
        else:
            return False
        return True

    def borrow(self, n):
        n = max(0, min(n, self.L["credit"] - self.debt))
        self.debt += n
        self.cash += n

    def repay(self, n):
        n = max(0, min(n, self.debt, self.cash))
        self.debt -= n
        self.cash -= n

    def sell_up(self):
        self.over = "sold"

    # ---- the accounts
    def costs(self):
        upkeep = (self.places * PLACE_UPKEEP + self.hangars * HANGAR_UPKEEP + self.tank * TANK_UPKEEP
                  + RUNWAY_UPKEEP[self.runway])
        wage = HAND_WAGE if self.hand == HIRED and self.season < SEASONS - 1 else 0    # for the season to come
        return (LEASE[self.season // 4], wage, upkeep, (self.debt // 10 >> 5) * 10)

    def worth(self):
        built = ((self.places - START_PLACES) * PLACE_COST + self.hangars * HANGAR_COST
                 + sum(TANK_COST[:self.tank + 1]) + sum(RUNWAY_COST[:self.runway + 1]))
        return min(MONEY_MAX, self.cash - self.debt + built // 2)

    def rank(self):
        if self.over == "closed":
            return 5
        w = self.worth()
        if w < 0:
            return 0
        r = sum(1 for mark in RANK_WORTH if w >= mark)
        return min(r, SOLD_RANK) if self.over == "sold" else r

    def badges(self):
        b = []
        if self.debt == 0:
            b.append("DEBT FREE")
        if not self.short:
            b.append("NEVER SHORT")
        if self.places == PLACES:
            b.append("FULL APRON")
        if self.runway == 2:
            b.append("PAVED")
        return b

    def dump(self):
        d = {"Rand": self.rand & 0xFF, "Rand+1": self.rand >> 8,
             "Tick": self.tick, "Week": self.week, "Season": self.season,
             "Cash": (self.cash // 10) & 0xFF, "Cash+1": (self.cash // 10) >> 8,
             "Debt": (self.debt // 10) & 0xFF, "Debt+1": (self.debt // 10) >> 8,
             "Takings": (self.takings // 10) & 0xFF, "Takings+1": (self.takings // 10) >> 8,
             "Short": int(self.short), "Name": self.name, "Places": self.places, "Hangars": self.hangars,
             "Runway": self.runway, "Rough": self.rough, "Tank": self.tank, "Fuel": self.fuel,
             "Parts": self.parts, "FuelDue": self.fuel_due, "PartsDue": self.parts_due,
             "Hand": self.hand, "Air": self.air, "Closed": int(self.closed), "Show": int(self.show),
             "Over": {None: 0, "closed": 1, "survived": 2, "sold": 3}[self.over],
             "Side": self.side, "KX": self.x, "Busy": self.busy,
             "Job": {None: 0, "fuel": 1, "mend": 2, "mow": 3}[self.job[0] if self.job else None],
             "WkServed": int(self.week_served > 0), "WkLost": int(self.week_lost > 0)}
        if self.job:
            d["JobAt"] = self.job[1]
        if self.air != NO_PLANE:
            d["AirTicks"] = self.air_ticks
        if self.fuel_due:
            d["FuelComing"] = self.fuel_coming
        for i in range(PLACES):
            d[f"PPLANE+{i}"] = self.plane[i]
            d[f"PWANT+{i}"] = self.want[i]
            d[f"PWAIT+{i}"] = self.wait[i]
        return d

    # ---- one tick
    def step(self, stick=NONE, fire=False):
        if self.over:
            return
        self._keeper(stick, fire)
        for i in range(PLACES):
            self._parked(i)
        self._sky()
        self.tick += 1
        if self.tick == TICKS_PER_WEEK:
            self.tick = 0
            self._week()

    def work_here(self):
        """What fire would do where the keeper stands: "mow", "mend", "fuel" or None."""
        if self.side == RUNWAY:
            return "mow" if self.runway < 2 and self.rough else None
        i = self.place_here()
        if self.plane[i] == NO_PLANE:
            return None
        if self.want[i] & WANT_MEND:
            return "mend" if self.parts else None
        if self.want[i] & WANT_FUEL and self.fuel >= PLANES[self.plane[i]][3]:
            return "fuel"
        return None

    def _keeper(self, stick, fire):
        if self.busy:
            self.busy -= 1
            if self.busy == 0 and self.job:
                what, i = self.job
                self.job = None
                if what == "mow":
                    self.rough = max(0, self.rough - MOW)
                elif self.plane[i] != NO_PLANE:
                    self._done(i, what)
            return
        if fire:
            what = self.work_here()
            if what:
                self.job = (what, 0 if what == "mow" else self.place_here())
                self.busy = {"mow": MOW_TICKS, "mend": MEND_TICKS, "fuel": FUEL_TICKS}[what]
            return
        if stick == LEFT and self.x > 0:
            self.x -= 1
        elif stick == RIGHT and self.x < LENGTH - 1:
            self.x += 1
        elif (stick == UP and self.side == APRON) or (stick == DOWN and self.side == RUNWAY):
            self.side ^= 1
            self.busy = ROW_TICKS

    def _done(self, i, what):
        """A job on the plane at place i is finished."""
        _, _, _, takes, repair, _, rent = PLANES[self.plane[i]]
        if what == "mend":
            if not self.want[i] & WANT_MEND or not self.parts:
                return
            self.parts -= 1
            self._earn(repair)
            self.want[i] &= ~WANT_MEND
        else:
            if not self.want[i] & WANT_FUEL or self.fuel < takes:
                return
            self.fuel -= takes
            self._earn(takes * FUEL_SELL)
            self.want[i] &= ~WANT_FUEL
        if self.want[i] == 0:
            self.week_served = 1

    def _parked(self, i):
        if self.plane[i] == NO_PLANE:
            return
        if self.job and self.job[0] != "mow" and self.job[1] == i:
            return                              # the keeper is at work on it
        self.wait[i] -= 1
        if (self.hand and self.want[i] == WANT_FUEL and self.wait[i] <= STAY - HAND_TICKS
                and self.fuel >= PLANES[self.plane[i]][3]):
            self._done(i, "fuel")               # the hand fuels it; he does not mend
        if self.wait[i] == 0:                   # its visit is over
            if self.want[i]:
                self.lost += 1                  # it leaves without what it came for
                self._lose_name(LOST_NAME)
            else:
                self.served += 1
                if i < self.hangars:
                    self._earn(PLANES[self.plane[i]][6])    # it was under cover: it pays for that
            self.plane[i] = NO_PLANE
            self.want[i] = 0

    def _sky(self):
        if self.air != NO_PLANE:
            self.air_ticks -= 1
            if self.air_ticks == 0:
                i = self.plane.index(NO_PLANE)  # a place was free when it joined the circuit
                kind, self.air = self.air, NO_PLANE
                self.plane[i] = kind
                self.wait[i] = STAY
                self.want[i] = WANT_FUEL | (WANT_MEND if self.fresh8() < PLANES[kind][5] else 0)
                self._earn(PLANES[kind][2])
            return
        if self.closed or self.rand8() >= self.traffic() * self.name >> 8:
            return
        r = (self.rand >> 8) & 15               # the generator's high byte: a second draw would follow the first too closely
        mix = MIX[self.runway]
        kind = LIGHT if r < mix[0] else TWIN if r < mix[0] + mix[1] else LINER
        if self.runway < 2 and self.rough >= ROUGH_MAX:
            self.away += 1
            self._lose_name(AWAY_NAME)          # the grass is too long: it flies on
            return
        if NO_PLANE not in self.plane[:self.places]:
            self.away += 1                      # nowhere to park: it flies on, and no harm is done
            return
        self.air, self.air_ticks = kind, APPROACH

    def _week(self):
        if not self.week_lost and self.week_served and self.name < 255:
            self.name += 1
        self.week_lost = self.week_served = 0
        if self.fuel_due:
            self.fuel_due -= 1
            if self.fuel_due == 0:
                self.fuel = min(TANKS[self.tank], self.fuel + self.fuel_coming)
        if self.parts_due:
            self.parts_due -= 1
            if self.parts_due == 0:
                self.parts += PARTS_LOT
        s = self.season % 4
        if self.runway < 2:
            self.rough = min(255, self.rough + GRASS[s] + (STORM_ROUGH if self.fresh8() < STORM else 0))
        self.closed = self.fresh8() < FOG[s]
        self.show = s == 1 and self.fresh8() < SHOW
        self.week += 1
        if self.week == WEEKS:
            self.week = 0
            self._season_end()

    def _season_end(self):
        costs = sum(self.costs())
        self.cash -= costs
        if self.cash < 0:
            self.debt -= self.cash
            self.cash = 0
            self.short = True
        if self.hand == LEAVING:
            self.hand = NO_HAND
        self.log.append((self.season, self.takings, costs, self.cash, self.debt, self.places, self.hangars,
                         self.runway, self.name))
        self.takings = 0
        if self.debt > self.L["credit"]:
            self.over = "closed"
            return
        self.season += 1
        if self.season == SEASONS:
            self.season = SEASONS - 1
            self.over = "survived"
