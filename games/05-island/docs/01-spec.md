# Island: the rules

**Status, 2026-12-13:** a whole game on a cartridge, `src/island.asm`, in an early build, held to this file's rules. The rules were written and tuned with code players only. Every number here is a starting point.

The rules are `sims/island_model.py`. That file is the authority: where this page and the file differ, the file is right. The cartridge is held to it step by step, as the other Keepers cartridges are held to theirs.

```
make test       ten checks on the rules
make balance    how seventeen kinds of code player get on
make run        the cartridge, in Stella
make compare    the cartridge beside the Python rules, tick by tick
```

## The game in one paragraph

It is the spring of 1720. A trading company has put sixteen settlers on a small island and made you their governor, with a farm, a block of houses and a debt of $3,000. You walk the island. You gather what the farms, boats and workshops have made, mend what the storms break, and build on the empty squares. The people pay a tax each season, and the Company takes its due. From 1726 to 1728 the rain fails and the storms come. The game ends when the Company recalls you for debt, when the people send you home, when you resign, or when 1729 is out.

## The island

Five rows of six squares. The two end squares of each row are shore; the four between are land. A square holds one thing.

| Building | On sale from | Costs | Where | Makes | A hand, a season | Upkeep, a season |
| --- | --- | --- | --- | --- | --- | --- |
| Farm | 1720 | $800 | Land | 20 food | $50 | $50 |
| Boat | 1720 | $600 | Shore | 10 food | $50 | $50 |
| Houses | 1720 | $1,000 | Land | Room for 12 people | | $50 |
| Workshop | 1721 | $2,000 | Land | $250 | $100 | $100 |
| Sea wall | 1721 | $1,200 | Shore | Stops a storm | | $100 |
| Clinic | 1722 | $3,000 | Land | A better mood | | $200 |

Pulling a building down gives back half its cost, or nothing if it is broken.

## Time

A tick is the unit of the rules: four frames on the cartridge, fifteen ticks a second. A week is 64 ticks, a season 13 weeks, a year four seasons, the game ten years. A season is about 55 seconds and a whole game about 37 minutes.

Each tick one row of the island has its turn, so every square is seen to once in five ticks.

## Making and gathering

A farm, boat or workshop counts up by one on each of its row's turns. At 64 it is ready, about five weeks after it was last gathered.

- **A farm** does not count in winter. In a dry year it counts on only some of its turns: half of them from 1726 to 1728 on the normal level.
- **Ready and not gathered**, it goes on counting. At 96, about two and a half weeks later, what it made is lost and it starts again.
- **The governor gathers** by pressing fire at the square. It takes 6 ticks. Food goes to the stores, which hold 400. Money goes to the till.
- **A hired hand** gathers the moment the building is ready. One hand can be hired for every eight people. Hands stop work when the mood is under 25.

The governor walks one square in 8 ticks, in any of four directions. He does one job at a time.

On the cartridge, fire does the work that is waiting at the square, mending first. Where no work is waiting, a fresh press of fire opens the square's page. That is not part of these rules, because time stops on a page.

## Weather

One cloud at a time. Each week, if the sky is clear, a cloud may come. It crosses one row from one shore to the other, from either side, 16 ticks over each square.

| | Spring | Summer | Autumn | Winter |
| --- | --- | --- | --- | --- |
| Chance of rain in a week, of 256 | 112 | 64 | 96 | 64 |
| Chance of a storm in a week, of 256 | 4 | 8 | 24 | 16 |

Both chances are multiplied by the year's figure for the level, in quarters. On the normal level the storms are 4, 4, 4, 4, 4, 5, 10, 12, 10, 6 for the ten years, and the rain is 4, 4, 4, 4, 4, 4, 2, 2, 2, 4.

- **Rain** adds 16 to a farm it passes over, a quarter of a crop.
- **A storm** breaks what it passes over: a boat always, anything else 3 times in 8. A broken building makes nothing, holds nobody and loses what it had made.
- **A sea wall** on the shore where the storm comes in stops it. The wall is broken, and must be mended before it stops another.

Mending is the governor's walk: fire at the square, 24 ticks, a quarter of the building's cost. If the till is empty it goes on the debt. A hand does not mend.

## The people

Once a week:

1. The people eat a quarter of their number in food. If the stores are short, the stores are emptied, the mood falls by 4 and one person leaves.
2. If there are more people than room, the mood falls by 1. There is room for 12 in the camp and 12 more in each block of houses, to 99.
3. The mood rises by 1 in a week when the people are fed and housed, by 1 more if there is a clinic, and moves with the tax.
4. If the people are fed, there is room, and the mood is 40 or more, one more person may come: a chance of 1 in 4.

| Tax | A head, a season | Mood each week |
| --- | --- | --- |
| None | $0 | +2 |
| Low | $30 | +1 |
| Fair | $40 | 0 |
| High | $50 | −2 |

The mood runs from 0 to 99 and starts at 60. **At 0 the people send the governor home.**

## Money

At the end of each season the tax comes in, and then the costs go out:

- the Company's due: $200 a season in 1720, rising by $100 a year to $600 (hard: $300 rising to $700);
- the hands' wages;
- upkeep on every building, broken or not;
- interest of about 3% on the debt.

What the till cannot pay goes on the debt. **If the debt is then over the credit limit, the Company recalls the governor.** The books lend and take back $500 at a time.

| Level | Cash at the start | Credit limit | Dry years | Storms |
| --- | --- | --- | --- | --- |
| Easy | $2,500 | $12,000 | Farms at three-quarters, then half for 1727 | Twice as many in the bad years |
| Normal | $1,500 | $12,000 | Farms at half, 1726 to 1728 | Two and a half to three times |
| Hard | $1,000 | $6,000 | Three-quarters from 1725, a quarter in 1727 | Three to three and a half times |

## The end

| Still governor, and | Rank |
| --- | --- |
| owing more than the till holds | IN THE RED |
| fewer than 30 people | OUTPOST |
| 30 or more | VILLAGE |
| 50 or more, and worth $15,000 | TOWN |
| 75 or more, and worth $30,000 | FREE PORT |

A rank needs both marks. Worth is the cash, less the debt, plus half the cost of each unbroken building.

A governor who resigned is ranked the same way but cannot be FREE PORT. One the Company recalled is RECALLED, and one the people removed is SENT HOME.

Badges: DEBT FREE; NEVER HUNGRY (the stores never ran short); CONTENT (mood 75 or more at the end); EVERY KIND (one of each of the six buildings, unbroken).

## What the code players found

Twenty games each. "In place" means still governor at the end of 1729. The rank is the average of the games that lasted, from 0 (IN THE RED) to 4 (FREE PORT).

| Player | Easy | Normal | Hard |
| --- | --- | --- | --- |
| Does nothing | 0 | 0 | 0 |
| Stands at the farm and gathers | 13 | 8 | 0 |
| Builds nothing, hires hands | 20 | 9 | 0 |
| Four buildings, no hands | 20, rank 1.1 | 15, rank 1.2 | 6, rank 0.0 |
| Eight buildings, hands | 19, rank 1.9 | 16, rank 1.6 | 14, rank 1.4 |
| Careful: builds as money allows, only food from 1725 | 20, rank 4.0 | 20, rank 3.6 | 14, rank 2.1 |
| Careful, stops at sixteen buildings | 20, rank 2.3 | 20, rank 2.2 | 12, rank 2.4 |
| Careful, never mends | 12 | 6 | 0 |
| Careful, no hands | 20, rank 3.8 | 20, rank 3.7 | 17, rank 3.4 |
| Careful, low tax all through | 19, rank 2.0 | 10, rank 0.0 | 0 |
| Careful, high tax all through | 0, sent home | 0, sent home | 0, sent home |
| Careful, high tax while the mood is 80 or more, low under 50 | 20, rank 4.0 | 20, rank 4.0 | 19, rank 3.8 |
| Careful, no tax | 0 | 0 | 0 |
| Workshops before food | 20, rank 4.0 | 20, rank 3.9 | 6, rank 3.5 |
| Greedy: borrows to the limit | 20, rank 4.0 | 18, rank 3.5 | 4, rank 2.0 |
| Timid: borrows nothing more | 20, rank 3.5 | 20, rank 3.0 | 1 |

What this says, and what is still wrong:

- Doing nothing loses and care wins. An island that never grows past its first farm is a coin toss in the dry years.
- The tax is a store of goodwill. A high tax for ever ends the game and a low one for ever runs out of money, but a governor who taxes high while the people are content and eases off when they are not ends about $20,000 richer than one who leaves it at fair. On the hard level that is the difference between 14 games in 20 and 19.
- The top rank needs worth as well as people, so borrowing to the limit or never borrowing both cost a rank on the normal level.
- The hard level starts with less, lends half as much and asks a higher due. A careful governor who leaves the tax alone loses about one game in three.
- A code player with no hands does as well as one with them, because it never tires of walking. A person will not keep thirty squares gathered.
- On the easy level nearly every plan that builds reaches the top rank.

## Left out for now

- The school, the watchtower and raids, from the brief.
- Two governors on two islands.
- An island whose shape changes from game to game.
- Finished pictures. The squares, the governor and the clouds are first drafts, and the sea is not drawn.
