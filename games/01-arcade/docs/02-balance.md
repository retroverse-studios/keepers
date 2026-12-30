# Arcade, new numbers

2026-12-30. Michael agreed to try them the same day. They are in `sims/arcade_model.py` and in a test cartridge, `make`. The cartridge on the game's page has the numbers before them until he has played this one. `make plans` plays both sets of rules.

## What was wrong

An arcade of nothing but Silverballs, the cheapest machine, beat every other plan on every level. The crowd came for the total of the machines' pull, and four old Silverballs add up to more than one new hit, at half the price for each point. The manual even advised it: "Buy cheap pull first."

Mending that uncovered a second fault. At 50c for every machine an arcade was worth $22,900, because the price put off children who were already inside and not the ones deciding whether to come.

## What would change

Two rules:

1. **A machine brings in children by its pull above 3.** One at 9 counts 6, one at 4 counts 1, and one at 3 or less brings nobody, though children who are there will still play it. A floor that adds up to 28 this way brings the full crowd, where 56 of plain pull did.
2. **At 50c a machine counts as four weaker at the door as well as inside.**

And the numbers. Machines cost about half as much, because a player has to keep buying them.

| Machine | Price when new, now | Proposed | Pull and months to fade |
| --- | --- | --- | --- |
| Silverball | $750 | $600 | the same |
| Rock Storm | $1,500 | $750 | the same |
| Maze Mouse | $2,200 | $1,100 | the same |
| Dusk Rally | $2,500 | $1,100 | pull 9, was 8, and 32 months, was 36 |
| Girder Gus | $2,800 | $1,400 | the same |
| Bug Garden | $2,800 | $1,300 | the same |
| Star Picket | $3,000 | $1,500 | the same |
| Laser Lanes | $5,000 | $2,500 | the same |

| | Easy | Normal | Hard |
| --- | --- | --- | --- |
| Starting cash | $4,500, was $5,000 | $3,500 | $3,000 |
| Rent, 1981 / 1982 / 1983 | $300 / $480 / $680 | $300 / $500 / $720 | $350 / $590 / $840 |
| It was | $350 / $600 / $850 | $420 / $700 / $1,000 | $430 / $720 / $1,020 |

## What it does

Normal level, twelve games each with the proposed numbers.

| Plan | Still open | Middle game worth |
| --- | --- | --- |
| Buys the strongest it can until the crowd is full, swaps weak machines for strong, 50c at pull 9 and over, stops in late 1982 | 12 of 12 | $6,185 |
| The same, 25c for everything | 12 of 12 | $3,990 |
| The same, no loan beyond the first | 12 of 12 | $3,085 |
| The same, still buying in 1983 | 12 of 12 | $2,235 |
| The same, empties only full boxes and stands about | 11 of 12 | -$1,415 |
| Buys the strongest it can and never swaps one | 12 of 12 | -$320 |
| Only Silverballs | 8 of 12 | -$2,825 |
| Only the two cheapest kinds | 0 of 12 | -$4,675 |
| 50c for everything | 0 of 12 | -$6,135 |

The first plan ends worth about $8,300 on easy, $6,400 on normal and $300 less than nothing on hard. It buys seven of the eight kinds. The eighth, Laser Lanes, is meant to be a trap.

Then 220 plans made up at random were played, to look for one nobody had thought of. None came to $8,000, which is what ARCADE KING wants. The best were worth about $6,400 when they were played again, and they bought from the whole catalogue.

These are code players. They never tire, and only play by a person will say whether it is a better game.

## Still to do if he keeps them

The manual's prices, rents and tips, the game's page and its cartridge file (`make site`), and edition 1 of the report's link written again, which is safe while no cartridge makes one. Until then `tools/report.py check` says that the rules are not those of its edition.
