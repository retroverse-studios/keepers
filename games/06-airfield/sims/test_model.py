"""Checks on the airfield's rules. Run: python3 test_model.py"""
from bots import *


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


if __name__ == "__main__":
    tests = [v for k, v in sorted(globals().items()) if k.startswith("test_")]
    for t in tests:
        t()
    print(len(tests), "checks pass")
