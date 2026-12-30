"""Checks on the rules. Run: python3 test_model.py"""
from bots import *

CAREFUL = dict(pause=(22, 39))


def run(g, ticks, stick=NONE, fire=False):
    for _ in range(ticks):
        g.step(stick, fire)


def quiet(g):
    """A town no car turns off for, so a check can place its own."""
    g.name = 0
    return g


def test_same_seed_same_game():
    a, b = play(Owner(**CAREFUL), 7), play(Owner(**CAREFUL), 7)
    assert a.log == b.log and a.rand == b.rand
    assert play(Owner(**CAREFUL), 8).log != a.log


def test_pages():
    g = Town(1)
    assert not g.build(START_LOT, DINER), "the lot is taken"
    assert not g.build(0, MOTEL), "not enough money"
    g.cash = 20000
    assert not g.build(0, GARAGE), "not out until 1951"
    assert g.build(0, DINER) and g.cash == 17500 and g.stock[0] == 10
    assert g.set_hand(0, True) and not g.set_hand(1, True), "a hand needs a building"
    assert g.buy_sign() and g.buy_sign() and g.buy_sign() and not g.buy_sign(), "three billboards"
    assert not g.buy_exit(), "no bypass to put a sign on until 1955"
    g.season = EXIT_YEAR * 4
    assert g.buy_exit() and not g.buy_exit()
    assert g.pull_down(0) and g.kind[0] == NO_KIND and not g.hand[0]
    assert not g.pull_down(START_LOT), "not the last building"
    g.cash, g.debt = 0, 0
    g.borrow(99999)
    assert g.debt == g.L["credit"]
    g.repay(99999)
    assert g.debt == 0


def test_serving():
    g = quiet(Town(1))
    g.wait[START_LOT] = PATIENCE
    cash = g.cash
    g.step(NONE, True)                       # he stands at the gas station
    assert g.busy == SERVE_TICKS and g.job == ("serve", START_LOT)
    run(g, SERVE_TICKS)
    assert g.cash == cash + 40 and g.stock[START_LOT] == 11 and g.served == 1 and not g.wait[START_LOT]
    g.step(NONE, True)                       # no car now: he restocks
    assert g.job == ("restock", START_LOT)
    run(g, RESTOCK_TICKS)
    assert g.stock[START_LOT] == 12 and g.cash == cash + 40 - 10, "restocking is paid for by the car served"


def test_a_car_gives_up():
    g = Town(1)
    g.name = 2                               # too little known for another car to turn off
    g.wait[START_LOT] = 3
    run(g, 3)
    assert not g.wait[START_LOT] and g.lost == 1 and g.served == 0 and g.name == 0, "its name falls"


def test_a_hand_serves():
    g = quiet(Town(1))
    g.set_hand(START_LOT, True)
    g.wait[START_LOT] = PATIENCE
    run(g, HAND_TICKS - 1)
    assert g.wait[START_LOT] and g.served == 0
    g.step()
    assert g.served == 1 and not g.wait[START_LOT]
    g.stock[START_LOT] = 0
    assert not g.open_for(START_LOT, GAS), "a hand serves, and does not restock"


def test_wages_are_owed_for_any_season_he_worked():
    """Letting a hand go before the season's end, and taking him back after it, saves nothing."""
    wage = KINDS_TABLE[GAS][6]
    def season(*turns):
        """Hire (True) and let go (False) in turn, then see what the season's end takes."""
        g = quiet(Town(1))
        g.cash, plain = 20000, sum(g.costs())
        for on in turns:
            assert g.set_hand(START_LOT, on)
        assert g.hand[START_LOT] == turns[-1]
        cash = g.cash
        run(g, WEEKS * TICKS_PER_WEEK)
        return g, cash - g.cash - plain
    for turns in ([True], [True, False], [True, False, True], [True, False] * 9):
        g, paid = season(*turns)
        assert paid == wage, "he is paid once, however often he came and went"
        assert sum(g.wages(lot) for lot in range(LOTS)) == (wage if turns[-1] else 0), "and off the books once let go and paid"
    g, paid = season(False)
    assert paid == 0, "nobody was hired"
    g = quiet(Town(1))
    g.cash = 20000
    g.build(0, DINER)
    g.set_hand(0, True)
    g.set_hand(0, False)
    cash = g.cash
    assert g.pull_down(0) and g.cash == cash + resale(DINER) - KINDS_TABLE[DINER][6], "pulling the place down pays him too"
    assert g.build(0, DINER) and g.wages(0) == 0


def test_a_long_street_draws_cars():
    """Each building after the eighth brings an eighth more cars, as two billboards would."""
    g = Town(1)
    seen = []
    for lot in ORDER[1:]:
        seen.append(g.traffic())
        g.kind[lot] = DINER
    seen.append(g.traffic())
    assert len(set(seen[:LONG_STREET])) == 1 and seen[LONG_STREET:] == [seen[0] + (seen[0] >> SIGN_SHIFT) * 2 * n for n in range(1, 5)]
    for level in range(3):
        g = Town(1, level)
        g.kind, g.signs, g.exit = [GAS] * LOTS, SIGNS_MAX, True
        for g.season in range(SEASONS):
            assert g.traffic() < 256


def test_the_second_stop():
    """A served car may want one thing more, and only next door or across the road."""
    g = Town(1)
    assert sorted(g.neighbours(START_LOT)) == [START_LOT - COLS, START_LOT - 1, START_LOT + 1]
    assert sorted(g.neighbours(0)) == [1, COLS]
    seconds = 0
    for seed in range(1, 200):
        g = quiet(Town(seed))
        g.cash = 30000
        for lot, kind in ((START_LOT + 1, DINER), (START_LOT - COLS, MOTEL)):
            g.build(lot, kind)
        g.build(0, DINER)                    # far down the road: never a second stop
        g.wait[START_LOT] = PATIENCE
        g._served(START_LOT)
        assert not g.wait[0]
        for lot in (START_LOT + 1, START_LOT - COLS):
            if g.wait[lot]:
                assert g.second[lot]
                seconds += 1
                g._served(lot)               # and it wants nothing after that
                assert not any(g.wait)
    assert 30 < seconds < 120


def test_crossing_the_road():
    g = quiet(Town(1))
    g.step(UP)
    assert g.side == FAR and g.busy == ROW_TICKS
    run(g, ROW_TICKS)
    x = g.x
    g.step(LEFT)
    assert g.x == x - 1
    g.step(UP)
    assert g.side == FAR and not g.busy, "there is nothing beyond the far lots"
    g.step(DOWN)
    assert g.side == NEAR_SIDE


def test_the_bypass():
    a, b = Town(1), Town(1)
    a.season = b.season = 7 * 4 + 1          # summer 1957
    b.exit = True
    before = Town(1)
    before.season = 6 * 4 + 1
    assert a.traffic() < before.traffic() // 2, "the bypass takes most of the road"
    assert b.traffic() > a.traffic() * 3 // 2, "an exit sign keeps a good part of it"
    plain = a.traffic()
    a.signs = 3
    assert a.traffic() > plain, "billboards bring more cars"


def test_how_the_players_do():
    def games(**kw):
        return [play(Owner(**kw), s) for s in range(1, 5)]
    assert all(g.over == "closed" for g in games(fires=False, expand=False)), "doing nothing closes the town"
    assert all(g.over == "closed" for g in games(max_debt=10500)), "building without stopping closes it"
    one = games(expand=False)
    assert all(g.over == "survived" and g.rank() == 1 for g in one), "one gas station gets by"
    careful, no_exit = games(**CAREFUL), games(exit=False, **CAREFUL)
    assert all(g.over == "survived" for g in careful)
    assert min(g.worth() for g in careful) > max(g.worth() for g in no_exit), "the exit sign pays"
    no_hands = games(most=6, hands_from=99, **CAREFUL)
    six = games(most=6, **CAREFUL)
    full = sorted(g.worth() for g in careful)
    assert full[1] > max(g.worth() for g in six), "a full street is worth more than half of one"
    assert min(g.worth() for g in six) > max(g.worth() for g in no_hands), "six lots are too many for one pair of legs"


def test_selling_the_town():
    g = play(Owner(**CAREFUL), 1, seasons=24)
    worth = g.worth()
    g.sell_up()
    assert g.over == "sold" and g.worth() == worth and g.rank() <= len(RANKS) - 2
    g.step(LEFT)
    assert g.over == "sold"


if __name__ == "__main__":
    tests = [(n, f) for n, f in sorted(globals().items()) if n.startswith("test_")]
    for name, f in tests:
        f()
        print("ok  ", name)
    print(len(tests), "checks pass")
