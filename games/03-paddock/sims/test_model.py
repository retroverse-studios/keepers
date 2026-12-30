"""Checks on the rules. Run: python3 test_model.py"""
from bots import *

CAREFUL = dict(pause=(16, 30))


def run(g, ticks, stick=NONE, fire=False):
    for _ in range(ticks):
        g.step(stick, fire)


def test_same_seed_same_game():
    a, b = play(Keeper(), 7), play(Keeper(), 7)
    assert a.log == b.log and a.rand == b.rand
    assert play(Keeper(), 8).log != a.log


def test_pages():
    g = Park(1)
    assert not g.buy_animal(0, STEGOSAUR), "a pen holds one animal"
    assert not g.buy_animal(1, STEGOSAUR), "the second pen is not built"
    g.cash = 500
    assert not g.build_pen(), "not enough money"
    g.cash = 20000
    assert g.build_pen() and g.built[1] and g.cash == 19000 and g.next_pen() == 2
    assert not g.buy_animal(1, IGUANODON), "one of each kind"
    assert not g.buy_animal(1, TYRANNOSAUR), "not out until 1928"
    assert g.buy_animal(1, TRICERATOPS) and g.cash == 15500
    assert g.better_fence(1) and g.grade[1] == 1 and g.fence[1] == FENCES[1][1] and g.cash == 14900
    assert g.sell_animal(1) and g.cash == 16650 and g.kind[1] == NO_KIND
    g.set_price(9)
    assert g.price == 1
    g.set_price(3)
    assert g.price == 3
    g.borrow(99999)
    assert g.debt == g.L["credit"]
    g.repay(99999)
    assert g.debt == 0


def test_feeding():
    g = Park(1)
    run(g, TICKS_PER_WEEK * 3)
    assert g.hunger[0] == 48
    cash = g.cash
    g.step(NONE, True)
    assert g.job == ("feed", 0)
    run(g, FEED_TICKS)
    assert g.hunger[0] == 0 and g.cash == cash - 30
    g.step(NONE, True)
    assert not g.busy, "it is not hungry enough to feed again"


def test_a_week_at_the_gate():
    g = Park(1)
    run(g, TICKS_PER_WEEK)
    first = g.takings
    assert first > 0 and g.crowd > 0
    g.cleared = True                     # nobody on the path for a week
    run(g, TICKS_PER_WEEK)
    assert g.takings == first


def test_the_fence_and_the_escape():
    g = Park(3)
    g.fence[0] = 10
    while not g.pending:
        before = g.name
        g.step()
    assert g.state[0] == LOOSE and g.escapes == 1 and g.name < before
    g.alarm(CLEAR_PATH)
    assert g.cleared and not g.warden_t
    bot = Keeper()
    for _ in range(600):
        g.step(*bot.act(g))
        if g.state[0] == IN:
            break
    assert g.state[0] == IN and not g.cleared and g.fence[0] == CAUGHT_FENCE and g.hurt == 0


def test_the_wardens():
    g = Park(3)
    g.fence[0] = 10
    while not g.pending:
        g.step()
    debt, cash = g.debt, g.cash
    g.alarm(WARDENS)
    assert (cash - g.cash) + (g.debt - debt) == WARDEN_FEE and g.cleared
    run(g, WARDEN_TICKS)
    assert g.state[0] == IN and not g.cleared


def test_staying_open_can_shut_the_park():
    shut = 0
    for seed in range(1, 30):
        g = Park(seed)
        g.kind[0] = TYRANNOSAUR
        g.fence[0] = 0
        while not g.over and g.season < 2:
            g.step()                     # nobody chases it, and the path stays open
        shut += g.over == "shut"
    assert shut >= 25, shut


def test_sickness():
    g = Park(1)
    g.sick[0] = 1
    cash = g.cash
    assert g.vet(0) and g.sick[0] == 0 and g.cash == cash - VET
    g.sick[0] = 1
    run(g, TICKS_PER_WEEK * SICK_MAX)
    assert g.kind[0] == NO_KIND, "an animal left sick dies"


def test_selling_the_park():
    g = Park(1)
    g.sell_park()
    assert g.over == "sold" and g.rank() <= 1, "a park sold at once is near the bottom"
    g = Park(1)
    g.cash = MONEY_MAX
    assert g.rank() == 3, "the top rank is for a full park"
    g.kind = list(range(PENS))
    assert g.rank() == 4 and "FULL PARK" in g.badges()
    g.sell_park()
    assert g.rank() == 3, "and for one that lasted the ten years"
    cash = g.cash
    run(g, 10)
    assert g.cash == cash, "the game has stopped"


def test_a_full_park_earns_its_ticket():
    g = Park(1)
    def fair(*kinds):
        g.kind = list(kinds) + [NO_KIND] * (PENS - len(kinds))
        return g.fair_price()
    assert fair(IGUANODON, STEGOSAUR, TRICERATOPS) == 1
    assert fair(IGUANODON, STEGOSAUR, TRICERATOPS, BRACHIOSAUR) == 2
    for out in range(KINDS):
        five = [k for k in range(KINDS) if k != out]
        want = 2 if out == TYRANNOSAUR else 3
        assert fair(*five) == want, "a full park with the tyrannosaur is worth $3"
        for p in range(PENS):
            g.hunger[p] = HUNGRY
            assert fair(*five) == want or out not in (STEGOSAUR, TRICERATOPS), "even with one of the five hungry"
            g.hunger[p] = 0


def test_the_numbers_make_a_game():
    lazy = [play(Keeper(fires=False, expand=False, fair=False, vets=False), s) for s in range(1, 9)]
    assert all(g.over != "survived" for g in lazy), "a keeper who does nothing must not last"
    good = [play(Keeper(**CAREFUL), s) for s in range(1, 9)]
    assert sum(g.over == "survived" for g in good) >= 6, "a careful keeper usually lasts"
    greedy = [play(Keeper(max_debt=10500), s) for s in range(1, 9)]
    assert sum(g.over == "survived" for g in greedy) <= 6, "buying all the time, near the bank's limit, must be a risk"
    for g in lazy + good + greedy:
        assert 0 <= g.cash <= MONEY_MAX and 0 <= g.debt < 65536 * 10 and 0 <= g.name <= 255


if __name__ == "__main__":
    tests = [v for k, v in sorted(globals().items()) if k.startswith("test_")]
    for t in tests:
        t()
        print("ok  ", t.__name__)
    print(len(tests), "checks passed")
