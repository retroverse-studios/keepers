"""Checks on the rules. Run: python3 test_model.py"""
from bots import *


def test_same_seed_same_game():
    a, b = play(Keeper(), 7), play(Keeper(), 7)
    assert a.log == b.log and a.worth() == b.worth()
    assert play(Keeper(), 8).log != a.log


def test_shop():
    g = Arcade()
    assert not g.buy(7, 0), "a machine cannot be bought before it comes out"
    assert g.buy(1, 0) and g.cash == START_CASH - cost(1, 0)
    assert not g.buy(0, 0), "the slot is taken"
    assert g.buy(2, 1)
    cash, g.cash = g.cash, cost(2, 0) - 10
    assert not g.buy(2, 2), "not enough cash for a second"
    g.cash = cash
    g.sell(1)
    g.sell(0)
    assert g.slots[0] is None and g.cash == START_CASH - cost(1, 0) + resale(1, 0) - cost(2, 0) + resale(2, 0)
    g.borrow(99999)
    assert g.debt == CREDIT
    g.repay(99999)
    assert g.cash == 0 or g.debt == 0


def test_month_end_and_closing():
    g = Arcade()
    for _ in range(TICKS_PER_DAY * DAYS_PER_MONTH):
        g.step()
    assert g.month == 1
    assert g.cash == START_CASH - RENT[0] - (START_DEBT // 10 >> 6) * 10
    while not g.over:
        g.step()
    assert g.over == "closed" and g.debt > CREDIT, "an empty arcade must close"


def test_what_brings_children():
    assert [draw(p, False) for p in (1, 3, 4, 9)] == [0, 0, 1, 6] and [draw(p, True) for p in (4, 7, 9)] == [0, 0, 2]


def test_one_cheap_machine_is_no_plan():
    """plans.py found it: a floor of Silverballs once beat every other plan, and so would 50c for everything."""
    import statistics
    import plans
    worth = {p: statistics.median(plans.play({}, plans.PLANS[p], s, 1)[1] for s in range(1, 7)) for p in ("enough, 10 at least", "only Silverball", "all 50c")}
    assert worth["enough, 10 at least"] > 3000 and worth["only Silverball"] < 0 and worth["all 50c"] < 0, worth


def test_pull_fades():
    for k in range(len(KINDS)):
        pulls = [pull_of(k, m) for m in range(max(0, KINDS[k][1]), MONTHS)]
        assert pulls == sorted(pulls, reverse=True) and pulls[-1] >= 1
        assert 0 < resale(k, MONTHS - 1) <= KINDS[k][2] // 2


def test_attendant_empties_and_fixes():
    g = Arcade()
    g.buy(1, 12)                      # bottom row, first column
    m = g.slots[12]
    m.box, m.broken = 5, True
    g.step(RIGHT)
    g.step()
    assert (g.row, g.col) == (2, 0)
    cash = g.cash
    g.step(fire=True)
    for _ in range(FIX_TICKS):
        g.step()
    assert not m.broken and g.cash == cash - FIX_COST
    g.step(fire=True)
    for _ in range(EMPTY_TICKS):
        g.step()
    assert m.box == 0 and g.cash >= cash - FIX_COST + 5 * COIN


def test_limits_hold():
    g = Arcade(3)
    bot = Keeper()
    g.buy(1, 12)
    g.buy(0, 13)
    while not g.over:
        g.step(*bot.act(g))
        assert len(g.kids) <= MAX_KIDS and 0 <= g.rep <= 255
        assert all(m.box <= BOX_MAX and 0 <= m.cond <= 255 for m in g.slots if m)
        for r in range(ROWS):
            assert sum(1 for k in g.kids if k.slot is not None and k.slot // COLS == r) <= AISLE_KIDS


def test_the_numbers_make_a_game():
    seeds = range(1, 21)
    assert all(play(Keeper(walks=False), s).over == "closed" for s in seeds), "doing nothing must fail"
    careful = [play(Keeper(stop_buying=23), s) for s in seeds]
    assert sum(g.over == "survived" for g in careful) >= 18, "a careful owner should nearly always last"
    last = [g.log[-1] for g in careful if g.over == "survived"]
    assert sum(t < c for _, t, c, *_ in last) >= len(last) * 3 // 4, "December 1983 should lose money"


def test_selling_the_arcade():
    g = Arcade(1)
    g.cash = 30000
    assert g.rank() == 4
    g.sell_up()
    assert g.over == "sold" and g.rank() == 3, "the top rank is for an arcade that stayed open"


if __name__ == "__main__":
    tests = [f for n, f in sorted(globals().items()) if n.startswith("test_")]
    for t in tests:
        t()
        print("ok  ", t.__name__)
    print(len(tests), "checks passed")
