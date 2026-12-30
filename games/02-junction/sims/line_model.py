"""Junction: the rules, in whole numbers only so a 6507 can match them.

One tick is four frames, 15 ticks a second. Nothing here draws or reads keys.

The cartridge will be held to this file tick by tick, so the order things
happen in, and every call for a random number, is part of the rules. All
money is in whole tens of dollars.
"""

TICKS_PER_WEEK = 64
WEEKS = 13                   # in a season
SEASONS = 40                 # season 0 is spring 1890; the last is winter 1899
FIRST_YEAR = 1890
SEASON_NAMES = ["SPR", "SUM", "AUT", "WIN"]
TRACKS = 4

# Goods, and the place that makes each one. Place 0 is the town at the
# junction; place t + 1 is the station at the far end of track t.
MAIL, COAL, GRAIN, TIMBER, FISH, NO_LOAD = range(6)
GOODS = ["MAIL", "COAL", "GRAIN", "TIMBER", "FISH"]
PLACES = ["TOWN", "MINE", "FARM", "FOREST", "PORT"]
TOWN = 0

# What a place pays for a wagon of each good, in dollars, before the season,
# the year and the glut. A place does not buy what it makes.
BASE = [
    # MAIL COAL GRAIN TIMBER FISH
    [0, 80, 70, 70, 100],      # the town
    [80, 0, 100, 150, 90],     # the mine
    [80, 100, 0, 110, 80],     # the farm
    [90, 110, 130, 0, 100],    # the forest
    [100, 200, 170, 150, 0],   # the port
]
# The season's part of a price, in eighths: spring, summer, autumn, winter.
SEASON_MUL = [
    [8, 12, 8, 6],             # mail, and passengers: summer
    [8, 6, 8, 12],             # coal: winter
    [10, 8, 6, 10],            # grain: cheap at harvest
    [8, 10, 8, 6],             # timber: the building months
    [8, 8, 8, 10],             # fish
]
# Wagons a place makes, in eighths of a wagon a week, by season.
MAKES = [
    [8, 12, 8, 6],             # the town's mail
    [10, 8, 10, 12],           # coal
    [2, 6, 20, 2],             # grain: the harvest
    [8, 12, 8, 4],             # timber
    [8, 8, 10, 6],             # fish
]
STOCK_MAX = 12               # wagons a station holds; the yard, of each good
GLUT_MAX = 12                # a price falls a sixteenth for each wagon just sold
DWELL = 24                   # ticks a train stands at the far station

# The tracks: length in dots, what opening one costs, upkeep a season. A track
# counts at the end for all it cost, so money put into the junction is not lost.
LENGTH = [64, 96, 96, 128]
OPEN_COST = [0, 2000, 2700, 4000]
TRACK_UPKEEP = [120, 120, 120, 160]
# Where on a track a washout or a breakdown falls: base + (a random byte & mask).
SPOT_BASE = [8, 16, 16, 32]
SPOT_MASK = [31, 63, 63, 63]

# Engines: name, year it comes out, price, wagons, speed (256ths of a dot a
# tick), coal a trip, wear a leg.
TANK, GOODS_ENGINE, HEAVY = range(3)
ENGINES = [
    ("TANK", 0, 1500, 2, 176, 10, 8),
    ("GOODS", 0, 3000, 4, 144, 20, 6),
    ("HEAVY", 4, 5000, 6, 176, 40, 8),
]
WAGES = 240                  # an engine, a season
FIXED_CONDS = [224, 212, 200, 188]   # the condition a service or a repair restores
SERVICE_TICKS, SERVICE_COST = 16, 20
MEND_TICKS, MEND_COST = 32, 80       # a breakdown out on the line
WASH_TICKS, WASH_COST = 32, 50       # a washout
TURN_TICKS, WAGON_TICKS = 8, 4       # turning a train round, and each wagon unloaded
ROW_TICKS = 8                # walking from one platform to the next
NEAR = 4                     # dots: close enough to mend
START_DEBT = 3000

# What the difficulty changes: 0 easy, 1 normal, 2 hard.
# year: the year's part of every price, in sixteenths. dues: the lease on the
# junction, a season, by year. wash: a washout's chance in 256, a week.
LEVEL_NAMES = ["EASY", "NORMAL", "HARD"]
LEVELS = [
    dict(start_cash=2000, credit=12000, wash=6,
         year=[16, 16, 17, 14, 12, 11, 12, 14, 16, 16],
         dues=[200, 250, 300, 350, 400, 450, 500, 550, 600, 650]),
    dict(start_cash=1000, credit=12000, wash=10,
         year=[16, 16, 17, 13, 11, 10, 11, 13, 15, 16],
         dues=[300, 350, 400, 450, 500, 550, 600, 650, 700, 750]),
    dict(start_cash=1000, credit=10000, wash=16,
         year=[16, 16, 17, 12, 10, 9, 10, 12, 14, 16],
         dues=[300, 350, 400, 450, 500, 550, 600, 650, 700, 750]),
]
WASH_SEASON = [2, 1, 2, 1]   # washouts come twice as often in spring and autumn
RANK_WORTH = [0, 10000, 25000, 40000]  # the least a line is worth for each rank above the lowest
RANKS = ["IN THE RED", "GETTING BY", "SOUND LINE", "COUNTY PRIDE", "RAILWAY KING"]

NONE, LEFT, RIGHT, UP, DOWN = range(5)
IN, OUT, AT, BACK = range(4)         # a train: in at the junction, going out, at the far station, coming back


def list_price(place, good, season, level=1):
    """What a place pays for a wagon before the glut, to the $10 below."""
    v = BASE[place][good] * SEASON_MUL[good][season % 4] * LEVELS[level]["year"][season // 4] // 128
    return max(10, v // 10 * 10) if BASE[place][good] else 0


def engine_resale(kind):
    return ENGINES[kind][2] // 20 * 10


class Train:
    def __init__(self, kind):
        self.kind = kind
        self.state, self.pos, self.acc = IN, 0, 0
        self.cond, self.fixes = 255, 0
        self.good, self.n = NO_LOAD, 0   # what it carries
        self.dwell = 0
        self.fail = 0                    # dots until it breaks down; 0: it will not
        self.broken = False

    @property
    def wagons(self):
        return ENGINES[self.kind][3]


class Line:
    def __init__(self, seed=1, level=1):
        self.level = level
        self.L = LEVELS[level]
        self.rand = (seed & 0xFFFF) or 1
        self.tick_no = 0
        self.season, self.week, self.tick = 0, 0, 0
        self.cash, self.debt = self.L["start_cash"], START_DEBT
        self.open = [True, False, False, False]
        self.trains = [Train(TANK), None, None, None]
        self.order = [MAIL] * TRACKS     # what each track's train loads at the junction
        self.keep = [False] * 5          # keep a good in the yard, or sell it to the town as it comes in
        self.yard = [2, 0, 0, 0, 0]      # wagons of each good at the junction
        self.stock = [0, 4, 0, 4, 4]     # wagons waiting at each far station, by place
        self.made = [0] * 5              # eighths of a wagon, by place
        self.glut = [[0] * 5 for _ in PLACES]
        self.wash = [0] * TRACKS         # where a track is washed out; 0: it is not
        self.row, self.x = 0, 0          # the stationmaster
        self.busy, self.job = 0, None    # job: ("turn" | "service" | "mend" | "track", track)
        self.over = None                 # None, "closed", "survived" or "sold"
        self.short = False               # a season's costs once went on the debt
        self.broke = False               # an engine once broke down on the line
        self.takings = self.last_takings = 0
        self.log = []                    # one line of accounts a season

    # ---- random numbers: a 16-bit shift register the cartridge can copy
    def rand8(self):
        r = self.rand
        r = (r >> 1) ^ (0xB400 if r & 1 else 0)
        self.rand = r
        return (r ^ (r >> 8)) & 0xFF

    # ---- prices and sales
    def price(self, place, good):
        """What a place pays for the next wagon of a good, now."""
        p = list_price(place, good, self.season, self.level) // 10
        return max(1, p * (16 - self.glut[place][good]) // 16) * 10 if p else 0

    def _sell(self, place, good, n):
        for _ in range(n):
            p = self.price(place, good)
            self.cash += p
            self.takings += p
            self.glut[place][good] = min(GLUT_MAX, self.glut[place][good] + 1)

    def _pay(self, amount):
        """A running cost. What the till cannot pay goes on the debt."""
        self.cash -= amount
        if self.cash < 0:
            self.debt -= self.cash
            self.cash = 0

    # ---- the office. Time stands still while a screen is open.
    def set_order(self, t, good):
        if good == NO_LOAD or (good != t + 1 and 0 <= good < 5):
            self.order[t] = good

    def set_keep(self, good, keep):
        """Keep a good in the yard to send on, or sell it to the town."""
        if good == MAIL:
            return
        self.keep[good] = keep
        if not keep:
            self._sell(TOWN, good, self.yard[good])
            self.yard[good] = 0

    def buy_engine(self, t, kind):
        _, out, price, *_ = ENGINES[kind]
        if self.open[t] and not self.trains[t] and out <= self.season // 4 and self.cash >= price:
            self.cash -= price
            self.trains[t] = Train(kind)
            return True
        return False

    def can_sell_engine(self, t):
        tr = self.trains[t]
        return bool(tr and tr.state == IN and not (self.job and self.job[1] == t))

    def sell_engine(self, t):
        if not self.can_sell_engine(t):
            return False
        tr = self.trains[t]
        self._unload(tr)
        self.cash += engine_resale(tr.kind)
        self.trains[t] = None
        return True

    def next_track(self):
        """The track that can be opened next, or None."""
        return self.open.index(False) if False in self.open else None

    def open_track(self):
        t = self.next_track()
        if t is None or self.cash < OPEN_COST[t]:
            return False
        self.cash -= OPEN_COST[t]
        self.open[t] = True
        return True

    def service(self, t):
        """The stationmaster services the engine standing at his platform."""
        tr = self.trains[t]
        if self.busy or self.row != t or self.x or not tr or tr.state != IN:
            return False
        self.busy, self.job = SERVICE_TICKS, ("service", t)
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
        """A season's costs: dues, wages, track, interest."""
        engines = sum(1 for tr in self.trains if tr)
        track = sum(TRACK_UPKEEP[t] for t in range(TRACKS) if self.open[t])
        return (self.L["dues"][self.season // 4], WAGES * engines, track, (self.debt // 10 >> 5) * 10)

    def worth(self):
        return (self.cash - self.debt + sum(engine_resale(tr.kind) for tr in self.trains if tr)
                + sum(OPEN_COST[t] for t in range(TRACKS) if self.open[t]))

    # ---- the end of the game: a rank and some badges
    def rank(self):
        """0-4 for a line still running, by what it is worth; 5 and up for
        one that closed, by the year."""
        if self.over == "closed":
            return 5 + self.season // 4
        r = sum(self.worth() >= w for w in RANK_WORTH)
        return min(r, len(RANKS) - 2) if self.over == "sold" else r     # the top rank is for the ten years

    def sell_up(self):
        """The owner sells the line: the game ends, ranked by what it is worth."""
        if not self.over:
            self.over = "sold"

    def badges(self):
        return [name for name, won in (("DEBT FREE", self.debt == 0), ("NEVER SHORT", not self.short),
                                       ("FOUR TRACKS", all(self.open)),
                                       ("NO BREAKDOWN", not self.broke)) if won]

    # ---- one tick
    def step(self, stick=NONE, fire=False):
        if self.over:
            return
        self._master(stick, fire)
        for t in range(TRACKS):
            self._train(t)
        self.tick_no += 1
        self.tick += 1
        if self.tick == TICKS_PER_WEEK:
            self.tick = 0
            self._week()
            self.week += 1
            if self.week == WEEKS:
                self.week = 0
                self._season_end()

    def _week(self):
        s = self.season % 4
        for place in range(5):
            self.made[place] += MAKES[place][s]
            while self.made[place] >= 8:
                self.made[place] -= 8
                if place == TOWN:
                    self.yard[MAIL] = min(STOCK_MAX, self.yard[MAIL] + 1)
                else:
                    self.stock[place] = min(STOCK_MAX, self.stock[place] + 1)
            for good in range(5):
                if self.glut[place][good]:
                    self.glut[place][good] -= 1
        if self.rand8() < self.L["wash"] * WASH_SEASON[s]:
            t = self.rand8() & 3
            spot = SPOT_BASE[t] + (self.rand8() & SPOT_MASK[t])
            tr = self.trains[t]
            if self.open[t] and not self.wash[t] and not (tr and abs(tr.pos - spot) <= NEAR):
                self.wash[t] = spot

    def _season_end(self):
        costs = sum(self.costs())
        self.cash -= costs
        if self.cash < 0:
            self.debt -= self.cash
            self.cash = 0
            self.short = True
        self.log.append((self.season, self.takings, costs, self.cash, self.debt,
                         sum(1 for tr in self.trains if tr), sum(self.open)))
        self.last_takings = self.takings
        self.takings = 0
        if self.debt > self.L["credit"]:
            self.over = "closed"
            return
        self.season += 1
        if self.season == SEASONS:
            self.season = SEASONS - 1
            self.over = "survived"

    # ---- the stationmaster
    def _master(self, stick, fire):
        if self.busy:
            self.busy -= 1
            if not self.busy and self.job:
                self._finish(*self.job)
                self.job = None
            return
        t = self.row
        tr = self.trains[t]
        if fire:
            if tr and tr.broken and abs(self.x - tr.pos) <= NEAR:
                self.busy, self.job = MEND_TICKS, ("mend", t)
            elif self.wash[t] and abs(self.x - self.wash[t]) <= NEAR:
                self.busy, self.job = WASH_TICKS, ("track", t)
            elif self.x == 0 and tr and tr.state == IN:
                self.busy, self.job = TURN_TICKS + WAGON_TICKS * tr.n, ("turn", t)
            if self.busy:
                return
        if stick == LEFT and self.x > 0:
            self.x -= 1
        elif stick == RIGHT and self.open[t] and self.x < LENGTH[t]:
            self.x += 1
        elif stick in (UP, DOWN) and self.x == 0:
            row = t + (1 if stick == DOWN else -1)
            if 0 <= row < TRACKS:
                self.row, self.busy = row, ROW_TICKS

    def _finish(self, job, t):
        tr = self.trains[t]
        if job == "track":
            self.wash[t] = 0
            self._pay(WASH_COST)
        elif job == "service":
            tr.cond = FIXED_CONDS[tr.fixes]
            self._pay(SERVICE_COST)
        elif job == "mend":
            tr.cond = FIXED_CONDS[tr.fixes]
            tr.fixes = min(3, tr.fixes + 1)
            tr.broken = False
            self._pay(MEND_COST)
        elif job == "turn":
            self._unload(tr)
            good = self.order[t]
            if good != NO_LOAD:
                tr.n = min(tr.wagons, self.yard[good])
                tr.good = good if tr.n else NO_LOAD
                self.yard[good] -= tr.n
            self._pay(ENGINES[tr.kind][5])
            tr.state = OUT
            self._start_leg(tr, t)

    def _unload(self, tr):
        """A train's load comes off at the junction: into the yard if the
        good is being kept and there is room, and to the town if not."""
        for _ in range(tr.n):
            if self.keep[tr.good] and self.yard[tr.good] < STOCK_MAX:
                self.yard[tr.good] += 1
            else:
                self._sell(TOWN, tr.good, 1)
        tr.good, tr.n = NO_LOAD, 0

    # ---- the trains
    def _start_leg(self, tr, t):
        tr.cond = max(0, tr.cond - ENGINES[tr.kind][6])
        tr.fail = 0
        if tr.cond < 128 and self.rand8() >= 2 * tr.cond:
            tr.fail = SPOT_BASE[t] + (self.rand8() & SPOT_MASK[t])

    def _train(self, t):
        tr = self.trains[t]
        if not tr or tr.broken or tr.state == IN:
            return
        if tr.state == AT:
            tr.dwell -= 1
            if not tr.dwell:
                place = t + 1
                tr.n = min(tr.wagons, self.stock[place])
                tr.good = place if tr.n else NO_LOAD
                self.stock[place] -= tr.n
                tr.state = BACK
                self._start_leg(tr, t)
            return
        nxt = tr.pos + (1 if tr.state == OUT else -1)
        if self.wash[t] and self.wash[t] == nxt:
            return                       # the track is out ahead: it waits
        tr.acc += ENGINES[tr.kind][4]
        if tr.acc < 256:
            return
        tr.acc -= 256
        tr.pos = nxt
        if tr.fail:
            tr.fail -= 1
            if not tr.fail:
                tr.broken = self.broke = True
                return
        if tr.state == OUT and tr.pos == LENGTH[t]:
            if tr.n:
                self._sell(t + 1, tr.good, tr.n)
            tr.good, tr.n = NO_LOAD, 0
            tr.state, tr.dwell = AT, DWELL
        elif tr.state == BACK and tr.pos == 0:
            tr.state = IN

    # ---- for tools/compare.py: this game as the cartridge's memory holds it
    def dump(self):
        d = {"Rand": self.rand & 0xFF, "Rand+1": self.rand >> 8,
             "Tick": self.tick, "Week": self.week, "Season": self.season,
             "Cash": (self.cash // 10) & 0xFF, "Cash+1": (self.cash // 10) >> 8,
             "Debt": (self.debt // 10) & 0xFF, "Debt+1": (self.debt // 10) >> 8,
             "Takings": (self.takings // 10) & 0xFF, "Takings+1": (self.takings // 10) >> 8,
             "LastTake": (self.last_takings // 10) & 0xFF, "LastTake+1": (self.last_takings // 10) >> 8,
             "Short": int(self.short), "Broke": int(self.broke),
             "Over": {None: 0, "closed": 1, "survived": 2, "sold": 3}[self.over],
             "Opened": sum(self.open), "Row": self.row, "MX": self.x, "Busy": self.busy,
             "Job": {None: 0, "turn": 1, "service": 2, "mend": 3, "track": 4}[self.job[0] if self.job else None]}
        if self.job:
            d["JobT"] = self.job[1]
        for t, tr in enumerate(self.trains):
            d[f"TKIND+{t}"] = tr.kind if tr else 0xFF
            d[f"TState+{t}"] = (tr.state | (0x80 if tr.broken else 0)) if tr else 0xFF
            d[f"ORDER+{t}"] = self.order[t]
            d[f"WASH+{t}"] = self.wash[t]
            if tr:
                d.update({f"TPos+{t}": tr.pos, f"TCond+{t}": tr.cond, f"TFIX+{t}": tr.fixes,
                          f"TACC+{t}": tr.acc, f"TGOOD+{t}": tr.good, f"TN+{t}": tr.n,
                          f"TDWELL+{t}": tr.dwell, f"TFAIL+{t}": tr.fail})
        for i in range(5):
            d[f"YARD+{i}"] = self.yard[i]
            d[f"MADE+{i}"] = self.made[i]
            d[f"KEEP+{i}"] = int(self.keep[i])
            if i:
                d[f"STOCK+{i}"] = self.stock[i]
            for good in range(5):
                d[f"GLUT+{i * 5 + good}"] = self.glut[i][good]
        return d
