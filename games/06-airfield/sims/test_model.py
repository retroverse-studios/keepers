"""Checks on the airfield's rules. Run: python3 test_model.py"""
from statistics import median

from bots import *
import plans


def land(g, kind=LIGHT, place=0, want=WANT_FUEL):
    g.plane[place], g.want[place], g.wait[place] = kind, want, STAY


def quiet(g):
    """No new planes and no weather, so a check sees only what it set up."""
    g.name = 0
    g._week_real = g._week


def run(g, n, stick=NONE, fire=False):
    for _ in range(n):
        g.step(stick, fire)


def test_fuel_pays():
    g = Field(); quiet(g); land(g)
    cash, fuel = g.cash, g.fuel
    g.step(NONE, True); run(g, FUEL_TICKS)
    assert g.fuel == fuel - 4 and g.cash == cash + 4 * FUEL_SELL and g.want[0] == 0
    assert g.plane[0] == LIGHT, "it stays for the rest of its visit"


def test_visit_ends():
    g = Field(); quiet(g); land(g)
    g.step(NONE, True); run(g, STAY + FUEL_TICKS + 2)      # its visit does not run down while it is being fuelled
    assert g.plane[0] == NO_PLANE and g.served == 1 and g.lost == 0


def test_unserved_costs_name():
    g = Field(); quiet(g); g.name = 100; g.closed = True; land(g, place=1)
    run(g, STAY + 1)
    assert g.plane[1] == NO_PLANE and g.lost == 1 and g.name == 100 - LOST_NAME


def test_mend_needs_parts_and_comes_first():
    g = Field(); quiet(g); land(g, want=WANT_FUEL | WANT_MEND)
    assert g.work_here() == "mend"
    g.parts = 0
    assert g.work_here() is None
    g.parts = 1
    cash = g.cash
    g.step(NONE, True); run(g, MEND_TICKS)
    assert g.parts == 0 and g.cash == cash + 150 and g.want[0] == WANT_FUEL


def test_empty_tank_sells_nothing():
    g = Field(); quiet(g); land(g); g.fuel = 3
    assert g.work_here() is None


def test_fuel_order_arrives():
    g = Field(); quiet(g); g.closed = True; g.fuel = 4
    cash = g.cash
    assert g.order_fuel() and g.cash == cash - 20 * FUEL_BUY and not g.order_fuel()
    run(g, TICKS_PER_WEEK * FUEL_WEEKS)
    assert g.fuel == TANKS[0]


def test_mowing():
    g = Field(); quiet(g); g.closed = True; g.rough = 100
    g.step(UP); run(g, ROW_TICKS)
    assert g.side == RUNWAY and g.work_here() == "mow"
    g.step(NONE, True); run(g, MOW_TICKS)
    assert g.rough == 100 - MOW


def test_long_grass_turns_planes_away():
    g = Field(3); g.rough = ROUGH_MAX; g.name = 255
    name = g.name
    run(g, 60)
    assert g.away > 0 and g.air == NO_PLANE and g.name < name


def test_full_apron_costs_no_name():
    g = Field(3); g.name = 200
    for i in range(g.places):
        land(g, place=i, want=0)
    run(g, 40)
    assert g.away > 0 and g.name == 200


def test_hangar_rent():
    g = Field(); quiet(g); g.closed = True; g.hangars = 1; land(g, want=0)
    cash = g.cash
    run(g, STAY)
    assert g.cash == cash + PLANES[LIGHT][6]


def test_hand_fuels_but_does_not_mend():
    g = Field(); quiet(g); g.closed = True; g.hand = True
    land(g, place=1); land(g, place=0, want=WANT_FUEL | WANT_MEND)
    run(g, HAND_TICKS + 1)
    assert g.want[1] == 0 and g.want[0] == WANT_FUEL | WANT_MEND


def season_end(g):
    """Run to the first tick of the next season, with no planes and no name to lose."""
    s = g.season
    while g.season == s and not g.over:
        g.closed = True
        g.step()


def test_the_hand_is_paid_ahead():
    g = Field(); quiet(g); g.debt = 0; g.cash = 5000
    assert g.set_hand(True) and g.hand == HIRED and g.cash == 5000 - HAND_WAGE, "a season's wage, on hiring"
    assert not g.set_hand(True) and g.cash == 5000 - HAND_WAGE
    for _ in range(5):                          # notice, and asked to stay after all
        assert g.set_hand(False) and g.hand == LEAVING and g.set_hand(True) and g.hand == HIRED
    assert g.cash == 5000 - HAND_WAGE, "which costs nothing"
    assert g.costs()[1] == HAND_WAGE, "and the next season's as this one ends"
    season_end(g)
    assert g.hand == HIRED and g.cash == 5000 - 2 * HAND_WAGE - 300 - 200
    g.set_hand(False)
    assert g.costs()[1] == 0 and g.hand == LEAVING
    land(g)
    run(g, HAND_TICKS + 1)
    assert g.want[0] == 0, "he works out the season he is paid for"
    cash = g.cash
    season_end(g)
    assert g.hand == NO_HAND and g.cash == cash - 300 - 200, "and then he goes, and nothing is owed"
    g.cash = HAND_WAGE - 10
    assert not g.set_hand(True) and g.hand == NO_HAND and g.cash == HAND_WAGE - 10, "the till must have it"
    g.season = SEASONS - 1; g.hand = HIRED
    assert g.costs()[1] == 0, "there is no season after the last"


def test_no_gain_on_pay_day():
    """Until 30 December 2026 a hand let go before each season ended, and hired again after, worked for nothing."""
    def wages(trick):
        g = Field(); quiet(g); g.cash = MONEY_MAX; g.debt = 0
        for _ in range(8):
            g.set_hand(True)
            while g.week < WEEKS - 1:
                g.closed = True
                g.step()
            if trick:
                g.set_hand(False)
            season_end(g)
        return g.cash + (HAND_WAGE if g.hand == HIRED else 0)      # paid already for the season to come
    assert wages(True) == wages(False)
    plan = plans.PLANS["places, tank, long grass"]
    fair, trick = ([plans.game(dict(plan, dodge=d), n, 1).worth() for n in range(1, 13)] for d in (False, True))
    assert median(trick) < median(fair) * 1.1, (median(trick), median(fair))


class Counted(Field):
    """A field that counts the weather, and the planes that land wanting mending."""
    seen = {}

    def _count(self, what, happened, chance):
        n, hits, meant = self.seen.get(what, (0, 0, 0))
        self.seen[what] = n + 1, hits + bool(happened), meant + chance / 256

    def _sky(self):
        kind, before = self.air, list(self.plane)
        super()._sky()
        if kind != NO_PLANE and self.air == NO_PLANE:
            i = next(i for i in range(PLACES) if before[i] != self.plane[i])
            self._count("mending", self.want[i] & WANT_MEND, PLANES[kind][5])

    def _week(self):
        s, rough, runway = self.season % 4, self.rough, self.runway
        super()._week()
        if runway < 2 and rough + GRASS[s] < 255:
            self._count("storm", self.rough > rough + GRASS[s], STORM)
        if FOG[s]:
            self._count("fog", self.closed, FOG[s])
        if s == 1:
            self._count("show", self.show, SHOW)


def test_chances_are_what_they_say():
    """They were not: the generator's numbers follow one another. Mending came to 26% of planes, storms to 12% of weeks."""
    for build in (plans.GRASS6 + ["runway"], plans.GRASS6 + ["runway"] * 2, []):
        Counted.seen = {}
        for n in range(1, 25):
            bot, g = plans.Plan(build=build, debt=11000, seed=n), Counted(plans.seed_of(n), 1)
            while not g.over:
                g.step(*bot.act(g))
        for what, (n, hits, meant) in Counted.seen.items():
            slack = {"mending": .015, "storm": .01, "fog": .02, "show": .03}[what]
            assert abs(hits - meant) / n < slack, (what, len(build), hits / n, meant / n)


def test_a_sold_field_is_no_airport():
    for how, best in (("sold", 2), ("survived", 4)):
        g = Field(); g.cash = MONEY_MAX; g.over = how
        assert g.rank() == best == (SOLD_RANK if how == "sold" else len(RANKS) - 1)
    g = Field(); g.sell_up()
    assert g.rank() == 0, "sold on the first day, it owes more than it has"


def test_big_planes_need_the_runway():
    for rw, top in ((0, LIGHT), (1, TWIN), (2, LINER)):
        g = Field(5); g.runway = rw; g.name = 255; g.places = PLACES
        seen = set()
        for _ in range(4000):
            a = g.air
            g.step()
            g.rough = 0
            if g.air != NO_PLANE:
                seen.add(g.air)
        assert max(seen) == top, (rw, seen)


def test_closed_over_credit():
    g = Field(); g.debt = g.L["credit"]; g.cash = 0; g.closed = True; g.name = 0
    run(g, TICKS_PER_WEEK * WEEKS)
    assert g.over == "closed" and g.rank() == 5


def test_players():
    assert play(Keeper(fires=False, expand=False, orders=False)).over == "closed"
    g = play(Keeper(pause=(18, 35)))
    assert g.over == "survived" and g.worth() > 0


def test_building_up_is_best():
    def middle(**plan):
        games = [plans.game(plan, n, 1) for n in range(1, 13)]
        assert sum(g.over == "survived" for g in games) >= 11
        return median(g.worth() for g in games)
    whole = middle(build=plans.GRASS6 + ["runway", "runway"], fuel_at=.9, debt=11000)
    some = middle(build=plans.GRASS6)
    none = middle(build=[])
    slow = middle(slow=.1)
    assert whole > some * 1.2 and some > none * 2 and slow > none * 2, (whole, some, none, slow)


if __name__ == "__main__":
    tests = [v for k, v in sorted(globals().items()) if k.startswith("test_")]
    for t in tests:
        t()
    print(len(tests), "checks pass")
