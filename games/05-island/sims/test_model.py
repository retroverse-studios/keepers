"""Checks on the rules. Run: python3 test_model.py"""
from bots import *

CAREFUL = dict(pause=(22, 35))


def run(g, ticks, stick=NONE, fire=False):
    for _ in range(ticks):
        g.step(stick, fire)


def clear(g):
    """No weather, so a check can make its own."""
    g._weather = lambda: None
    return g


def test_same_seed_same_game():
    a, b = play(Governor(**CAREFUL), 7), play(Governor(**CAREFUL), 7)
    assert a.log == b.log and a.rand == b.rand
    assert play(Governor(**CAREFUL), 8).log != a.log


def test_pages():
    g = Island(1)
    assert not g.build(START_FARM, FARM), "the square is taken"
    assert not g.build(16, CLINIC), "not enough money"
    g.cash = 20000
    assert not g.build(16, WORKSHOP), "not on sale until 1721"
    assert not g.build(16, BOAT) and not g.build(12, FARM), "boats on the shore, farms inland"
    assert g.build(16, FARM) and g.cash == 19200
    assert g.build(12, BOAT)
    assert g.set_hand(16, True) and g.set_hand(12, True), "sixteen people, two hands"
    assert not g.set_hand(START_FARM, True), "no third hand"
    assert not g.set_hand(START_HOUSES, True), "nothing to gather at the houses"
    assert g.pull_down(16) and g.kind[16] == NO_KIND and not g.hand[16] and g.cash == 18900, "two hands' wages, a farm sold"
    g.cash, g.debt = 0, 0
    g.borrow(99999)
    assert g.debt == g.L["credit"]
    g.repay(500)
    assert g.debt == g.L["credit"] - 500
    g.set_tax(9)
    assert g.next_tax == 3 and g.tax == START_TAX, "a new rate waits for the next season"


def test_gather_and_spoil():
    g = clear(Island(1))
    run(g, 5 * 63)
    assert g.grow[START_FARM] == 63 and g.work_here() is None
    assert g.step(NONE, True) is False, "nothing to do yet: fire would open the page"
    run(g, 4)
    assert g.grow[START_FARM] == READY and g.work_here() == "gather"
    food = g.food
    run(g, 1, fire=True)
    run(g, GATHER_TICKS)
    assert g.food > food and g.grow[START_FARM] < 3
    g = clear(Island(1))
    g.grow[START_FARM] = READY
    run(g, 5 * (SPOIL - READY))
    assert g.grow[START_FARM] == 0 and g.spoiled == 1, "left too long, it is lost"
    g = clear(Island(1))
    g.set_hand(START_FARM, True)
    g.grow[START_FARM] = READY
    food = g.food
    run(g, 5)
    assert g.food == food + 20, "a hand gathers it"
    g.mood, g.grow[START_FARM] = RESTLESS - 1, READY
    run(g, 5)
    assert g.grow[START_FARM] == READY + 1, "restless hands do not work"


def test_winter_and_dry_years():
    g = clear(Island(1))
    g.season = 3
    run(g, 60)
    assert g.grow[START_FARM] == 0, "no farming in winter"
    g.cash = 5000
    g.build(12, BOAT)
    run(g, 60)
    assert g.grow[12] == 12, "the boats go out all year"
    wet, dry = clear(Island(1)), clear(Island(1))
    dry.L = dict(dry.L, rain=[2] * 10)
    wet.L = dict(wet.L, rain=[4] * 10)
    run(wet, 200)
    run(dry, 200)
    assert dry.grow[START_FARM] * 2 == wet.grow[START_FARM], "a dry year halves the farms"


def test_weather():
    g = clear(Island(1))
    g.cloud, g.cloud_row, g.cloud_col, g.cloud_dir, g.cloud_ticks = 1, 2, 1, 1, 1
    g.step()
    assert g.cloud_col == 2 and g.grow[START_FARM] <= 1
    run(g, CLOUD_TICKS)
    assert g.cloud_col == 3 and g.grow[START_FARM] >= RAIN, "rain brings a farm on"
    run(g, 3 * CLOUD_TICKS)
    assert g.cloud == 0, "and it passes"
    # a storm from the west: the wall stops it and is broken
    g = clear(Island(1))
    g.cash = 9000
    g.season = 4
    assert g.build(12, WALL) and g.build(17, BOAT)
    g.cloud, g.cloud_row, g.cloud_col, g.cloud_dir, g.cloud_ticks = 2, 2, -1, 1, 1
    g.step()
    assert g.broken[12] and g.cloud == 0 and not g.broken[START_FARM]
    # a storm from the east: the boat is lost
    g.cloud, g.cloud_row, g.cloud_col, g.cloud_dir, g.cloud_ticks = 2, 2, 6, -1, 1
    g.step()
    assert g.broken[17] and g.cloud == 2
    assert g.count(BOAT) == 0


def test_storms_go_everywhere():
    """Clouds of both kinds cross every row, from both sides, as often as each other, and as often as they are meant to."""
    g, seen, hits = Island(1), {}, [0, 0]
    g.season, weeks = 6, 40000                                  # an autumn on the normal level
    for _ in range(weeks):
        g.kind = [NO_KIND] * SQUARES
        g.cloud = 0
        g._weather()
        if g.cloud:
            at = g.cloud, g.cloud_row, g.cloud_dir
            seen[at] = seen.get(at, 0) + 1
        if g.cloud == 2:                                        # a farm on every square of land, and no walls
            g.kind, g.broken = [FARM] * SQUARES, [False] * SQUARES
            while g.cloud:
                g._cloud()
            row = g.broken[at[1] * COLS:at[1] * COLS + COLS]
            hits = [hits[0] + sum(row), hits[1] + COLS - 1]     # the first square was bare when it came
    for cloud, chance in ((1, RAIN_CHANCE[2]), (2, STORM_CHANCE[2])):
        n = sum(v for k, v in seen.items() if k[0] == cloud)
        assert abs(n / weeks * 256 / chance - 1) < .05, "as often as the table says"
        for row in range(ROWS):
            assert abs(sum(seen[cloud, row, d] for d in (1, -1)) / n - 1 / ROWS) < .03, "every row alike"
        assert abs(sum(seen[cloud, row, 1] for row in range(ROWS)) / n - .5) < .03, "both sides alike"
    assert abs(hits[0] / hits[1] - STORM_HIT / 256) < .02, "and three things in eight are broken"


def test_mend():
    g = clear(Island(1))
    g.broken[START_FARM] = True
    g.cash = 0
    debt = g.debt
    assert g.work_here() == "mend"
    run(g, 1, fire=True)
    assert g.debt == debt + mend_cost(FARM), "mending goes on the debt when the till is empty"
    run(g, MEND_TICKS)
    assert not g.broken[START_FARM]


def test_people():
    g = clear(Island(1))
    g.food = 0
    people = g.people
    run(g, TICKS_PER_WEEK)
    assert g.people == people - 1 and g.mood == START_MOOD - HUNGRY_MOOD and g.hungry
    g = clear(Island(1))
    g.food = 400
    g.broken[START_HOUSES] = True
    run(g, TICKS_PER_WEEK)
    assert g.people == 16 and g.mood == START_MOOD - 1, "crowded: sixteen people and room for twelve"
    g = clear(Island(1))
    g.food, g.mood = 0, 3
    run(g, TICKS_PER_WEEK)
    assert g.over == "sent home"


def test_season_end():
    g = clear(Island(1))
    g.food = 400
    cash, debt = g.cash, g.debt
    run(g, TICKS_PER_WEEK * WEEKS)
    assert g.season == 1
    row = g.log[0]
    assert g.cash - cash == row[1] - row[2] or g.debt > debt
    g = clear(Island(1))
    g.food, g.debt, g.cash = 400, g.L["credit"], 0
    g.tax = 0
    run(g, TICKS_PER_WEEK * WEEKS)
    assert g.over == "recalled" and g.rank() == 5


def test_no_tax_trick():
    """The rate the people live under all season is the rate they pay at the end of it."""
    def season(eve):
        g = clear(Island(1))
        g.food, g.tax, g.next_tax = 400, 0, 0
        run(g, TICKS_PER_WEEK * WEEKS - 1)
        if eve:
            g.set_tax(2)
            g.set_tax(0)                         # the last choice is the one that counts
            g.set_tax(3)
        run(g, 1)
        return g
    plain, eve = season(False), season(True)
    assert eve.log == plain.log and eve.log[0][1] == 0, "a high tax on the eve of pay day brings in nothing"
    assert eve.mood == plain.mood and (plain.tax, eve.tax) == (0, 3), "it starts with the next season"
    people, mood = eve.people, eve.mood
    run(eve, TICKS_PER_WEEK)
    assert eve.mood == mood - 1, "and so does what the people think of it"
    eve.set_tax(0)
    run(eve, TICKS_PER_WEEK * (WEEKS - 1))
    assert eve.log[1][1] == eve.people * 50 >= people * 50 and eve.tax == 0, "a high season pays in full"


def test_no_pay_day_trick():
    """A hand let go before pay day and hired again after it costs the same as one who is kept."""
    def seasons(dodge):
        g = clear(Island(1))
        g.food, g.cash = 400, 5000
        assert g.set_hand(START_FARM, True) and g.cash == 4950, "his first wage is paid on hiring"
        run(g, TICKS_PER_WEEK * WEEKS - 1)
        if dodge:
            g.set_hand(START_FARM, False)
        run(g, 1)
        if dodge:
            g.set_hand(START_FARM, True)
        return g
    assert seasons(True).cash == seasons(False).cash
    g = Island(1)
    g.cash = 20
    g.set_hand(START_FARM, True)
    assert g.cash == 0 and g.debt == START_DEBT + 30, "on the debt, if the till is empty"


def test_ranks():
    g = Island(1)
    g.over, g.debt, g.cash, g.people = "survived", 0, 100, 80
    assert g.rank() == 2, "many people on a poor island: a rank needs worth as well"
    g.cash = 30000
    assert g.rank() == 4 and "DEBT FREE" in g.badges()
    g.people = 40
    assert g.rank() == 2, "a rich island with few people"
    g.people = 80
    g.over = "resigned"
    assert g.rank() == 3, "FREE PORT is kept for ten years served"
    g.debt = g.cash + 500
    assert g.rank() == 0


def test_balance():
    """The numbers make a game that can be won and lost."""
    seeds = range(1, 7)
    idle = [play(Governor(fires=False, expand=False, hands=False), s) for s in seeds]
    assert all(g.over in ("recalled", "sent home") for g in idle), "doing nothing must fail"
    careful = [play(Governor(**CAREFUL), s) for s in seeds]
    assert sum(g.over == "survived" for g in careful) >= 5, "care must pay"
    assert all(play(Governor(tax=3, **CAREFUL), s).over == "sent home" for s in seeds), "a high tax for ever must fail"
    moody = [play(Governor(tax_plan="mood", **CAREFUL), s) for s in seeds]
    assert all(g.over == "survived" for g in moody), "a high tax while the people are content must be safe"
    assert sum(g.worth() for g in moody) > sum(g.worth() for g in careful), "and it must pay"
    hard = [play(Governor(**CAREFUL), s, 2) for s in seeds]
    easy = [play(Governor(**CAREFUL), s, 0) for s in seeds]
    assert sum(g.people for g in easy) > sum(g.people for g in hard)


if __name__ == "__main__":
    tests = [(n, f) for n, f in sorted(globals().items()) if n.startswith("test_")]
    for name, fn in tests:
        fn()
        print("ok  ", name)
    print(len(tests), "checks pass")
