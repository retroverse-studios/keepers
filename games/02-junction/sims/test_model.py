"""Checks on the rules. Run: python3 test_model.py"""
from bots import *


def run(g, ticks, stick=NONE, fire=False):
    for _ in range(ticks):
        g.step(stick, fire)


def test_same_seed_same_game():
    a, b = play(Master(), 7), play(Master(), 7)
    assert a.log == b.log and a.rand == b.rand
    assert play(Master(), 8).log != a.log


def test_office():
    g = Line(1)
    assert not g.buy_engine(0, TANK), "a track holds one engine"
    assert not g.buy_engine(1, TANK), "the second track is not open"
    g.cash = 1990
    assert not g.open_track(), "not enough money"
    g.cash = 8000
    worth = g.worth()
    assert g.open_track() and g.open[1] and g.cash == 6000 and g.next_track() == 2
    assert g.worth() == worth, "a track counts for all it cost"
    assert not g.buy_engine(1, HEAVY), "the heavy engine is not out until 1894"
    assert g.buy_engine(1, GOODS_ENGINE) and g.cash == 3000
    assert g.sell_engine(1) and g.cash == 4500 and not g.trains[1]
    g.set_order(0, COAL)
    assert g.order[0] == MAIL, "the mine is not sent coal"
    g.set_order(0, GRAIN)
    assert g.order[0] == GRAIN
    g.borrow(99999)
    assert g.debt == g.L["credit"]
    g.repay(99999)
    assert g.cash == 0 or g.debt == 0


def test_a_round_trip_earns():
    g = Line(1)
    cash = g.cash
    g.step(NONE, True)                       # turn the first train round
    run(g, TURN_TICKS)
    tr = g.trains[0]
    assert tr.state == OUT and (tr.good, tr.n) == (MAIL, 2) and g.yard[MAIL] == 0
    assert g.cash == cash - ENGINES[TANK][5], "coal for the trip"
    while tr.state != IN:
        g.step()
    assert (tr.good, tr.n) == (COAL, 2), "it came back with the mine's coal"
    mail = g.cash
    assert mail > cash, "the mine paid for the mail"
    g.step(NONE, True)
    run(g, TURN_TICKS + 2 * WAGON_TICKS)
    assert g.cash > mail and tr.state == OUT, "the town paid for the coal"


def test_keeping_and_sending_on():
    g = Line(1)
    g.set_keep(COAL, True)
    tr = g.trains[0]
    tr.good, tr.n = COAL, 2
    g.step(NONE, True)
    run(g, TURN_TICKS + 2 * WAGON_TICKS)
    assert g.yard[COAL] == 2, "kept in the yard, not sold"
    cash = g.cash
    g.set_keep(COAL, False)
    assert g.yard[COAL] == 0 and g.cash > cash, "sold to the town when no longer kept"


def test_glut():
    g = Line(1)
    full = g.price(TOWN, COAL)
    g._sell(TOWN, COAL, 4)
    low = g.price(TOWN, COAL)
    assert low < full
    g._sell(TOWN, COAL, 40)
    assert g.glut[TOWN][COAL] == GLUT_MAX and g.price(TOWN, COAL) >= 10
    run(g, TICKS_PER_WEEK * GLUT_MAX)
    assert g.season == 0 and g.price(TOWN, COAL) == full, "the price comes back a step a week"


def test_washout_and_breakdown():
    g = Line(1)
    g.L = dict(g.L, wash=0)
    g.wash[0] = 30
    g.step(NONE, True)
    run(g, 400)
    tr = g.trains[0]
    assert tr.state == OUT and tr.pos == 29, "the train waits at the washout"
    while g.x < 30:
        g.step(RIGHT)
    cash = g.cash
    g.step(NONE, True)
    run(g, WASH_TICKS)
    assert g.wash[0] == 0 and g.cash == cash - WASH_COST
    run(g, 12)
    assert tr.pos > 29
    tr.fail = 1
    while not tr.broken:
        g.step()
    assert g.broke and "NO BREAKDOWN" not in g.badges()
    while abs(g.x - tr.pos) > NEAR:
        g.step(RIGHT if g.x < tr.pos else LEFT)
    g.step(NONE, True)
    run(g, MEND_TICKS)
    assert not tr.broken and tr.fixes == 1 and tr.cond == FIXED_CONDS[0]


def test_season_end_and_closing():
    g = Line(1)
    run(g, TICKS_PER_WEEK * WEEKS)
    assert g.season == 1 and len(g.log) == 1 and g.cash == g.L["start_cash"] - sum(Line(1).costs())
    run(g, TICKS_PER_WEEK * WEEKS)
    assert g.short and g.cash == 0, "nothing was earned, so the second season's costs went on the debt"
    g = play(Master(fires=False), 1)
    assert g.over == "closed" and g.rank() >= 5


def test_limits_hold():
    g = Line(3)
    bot = Master()
    while not g.over:
        g.step(*bot.act(g))
        assert g.cash >= 0 and g.cash % 10 == 0 and g.debt % 10 == 0
        assert all(0 <= n <= STOCK_MAX for n in g.yard + g.stock)
        assert all(0 <= v <= GLUT_MAX for row in g.glut for v in row)
        for t, tr in enumerate(g.trains):
            assert not tr or (0 <= tr.pos <= LENGTH[t] and 0 <= tr.cond <= 255 and tr.n <= tr.wagons)
        assert 0 <= g.x <= LENGTH[g.row]


def test_the_numbers_make_a_game():
    seeds = range(1, 9)
    assert all(play(Master(fires=False), s).over == "closed" for s in seeds), "doing nothing must fail"
    careful = [play(Master(pause=(10, 24)), s) for s in seeds]
    assert sum(g.over == "survived" for g in careful) >= 7, "a careful stationmaster should nearly always last"
    small = [play(Master(expand=False), s) for s in seeds]
    assert all(g.over == "survived" and g.rank() == 0 for g in small), "one track for ten years ends in the red"
    slump = [t - c for g in careful for s, t, c, *_ in g.log if 16 <= s < 24]
    boom = [t - c for g in careful for s, t, c, *_ in g.log if 4 <= s < 12]
    assert sum(slump) / len(slump) < sum(boom) / len(boom) / 2, "1894 and 1895 should be lean"


def test_building_the_junction_pays():
    """The best way to play one track, against the careful player with four."""
    from plans import PLANS, play as play_plan, score
    for level in range(3):
        one, two, four = (score([play_plan(PLANS[name], s, level) for s in range(1, 6)])
                          for name in ("mine only, goods at once", "two tracks", "careful"))
        assert one < two < four, f"{LEVEL_NAMES[level]}: one track {one}, two {two}, four {four}"
        assert four > one * 3 // 2, f"{LEVEL_NAMES[level]}: one track {one}, four {four}"


def test_selling_the_line():
    g = Line(1)
    g.cash = 60000
    assert g.rank() == 4
    g.sell_up()
    assert g.over == "sold" and g.rank() == 3, "the top rank is for a line that ran the ten years"


if __name__ == "__main__":
    tests = [f for n, f in sorted(globals().items()) if n.startswith("test_")]
    for t in tests:
        t()
        print("ok  ", t.__name__)
    print(len(tests), "checks passed")
