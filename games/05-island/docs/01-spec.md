# Island: the rules

**Status, 2026-12-30:** a whole game on a cartridge, `src/island.asm`, in an early build, held to this file's rules. The rules were written and tuned with code players only, and changed on 2026-12-30 to take out two tricks ([below](#two-tricks-taken-out-2026-12-30)) and to let the storms reach every row ([below](#storms-that-missed-two-rows-2026-12-30)). The storms' new cartridge is a test, and the game's page has the one before it. Every number here is a starting point.

The rules are `sims/island_model.py`. That file is the authority: where this page and the file differ, the file is right. The cartridge is held to it step by step, as the other Keepers cartridges are held to theirs.

```
make test       thirteen checks on the rules
make balance    how nineteen kinds of code player get on
make run        the cartridge, in Stella
make compare    the cartridge beside the Python rules, tick by tick
make strange    the report's code, of games no one would play
make crowd      the time left over with the island as busy as it can be
```

## The game in one paragraph

It is the spring of 1720. A trading company has put sixteen settlers on a small island and made you their governor, with a farm, a block of houses and a debt of $3,000. You walk the island. You gather what the farms, boats and workshops have made, mend what the storms break, and build on the empty squares. The people pay a tax each season, and the Company takes its due. From 1726 to 1728 the rain fails and the storms come. The game ends when the Company recalls you for debt, when the people send you home, when you resign, or when 1729 is out.

## The island

Five rows of six squares. The two end squares of each row are shore; the four between are land. A square holds one thing.

| Building | On sale from | Costs | Where | Makes | A hand, a season | Upkeep, a season |
| --- | --- | --- | --- | --- | --- | --- |
| Farm | 1720 | $800 | Land | 20 food | $50 | $50 |
| Boat | 1720 | $600 | Shore | 10 food | $50 | $50 |
| Houses | 1720 | $1,000 | Land | Room for 12 people | | $0 |
| Workshop | 1721 | $2,500 | Land | $120 | $50 | $100 |
| Sea wall | 1721 | $400 | Shore | Stops a storm | | $0 |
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
- **A hired hand** gathers the moment the building is ready. One hand can be hired for every eight people. He is paid a season's wage when he is hired, on the debt if the till is empty, and another at the end of each season he is kept. Hands stop work when the mood is under 25.

The governor walks one square in 8 ticks, in any of four directions. He does one job at a time.

On the cartridge, fire does the work that is waiting at the square, mending first. Where no work is waiting, a fresh press of fire opens the square's page. That is not part of these rules, because time stops on a page.

## Weather

One cloud at a time. Each week, if the sky is clear, a cloud may come. It crosses one row from one shore to the other, 16 ticks over each square. Any of the five rows is as likely as another, and so is either side.

| | Spring | Summer | Autumn | Winter |
| --- | --- | --- | --- | --- |
| Chance of rain in a week, of 256 | 112 | 64 | 96 | 64 |
| Chance of a storm in a week, of 256 | 4 | 7 | 20 | 14 |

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
4. If the people are fed, there is room, and the mood is 40 or more, one more person may come: a chance of about 1 in 6. (`GROW_CHANCE` says 1 in 4. [Why it is less](#storms-that-missed-two-rows-2026-12-30).)

| Tax | A head, a season | Mood each week |
| --- | --- | --- |
| None | $0 | +2 |
| Low | $30 | +1 |
| Fair | $40 | 0 |
| High | $50 | −2 |

**A new rate of tax starts with the next season.** The rate chosen last before the season ends is the one that counts. The books show the rate chosen and, if it is not the rate now, the season it starts in: TAX HIGH $50, FROM SUMMER.

The mood runs from 0 to 99 and starts at 60. **At 0 the people send the governor home.**

## Money

At the end of each season the tax comes in, at the rate the people have lived under since the season began, and then the costs go out:

- the Company's due: $200 a season in 1720, rising by $100 a year to $600 (hard: $300 rising to $700);
- the hands' wages;
- upkeep on every building that has any, broken or not;
- interest of about 3% on the debt.

What the till cannot pay goes on the debt. **If the debt is then over the credit limit, the Company recalls the governor.** The books lend and take back $500 at a time.

| Level | Cash at the start | Credit limit | Dry years | Storms |
| --- | --- | --- | --- | --- |
| Easy | $2,500 | $12,000 | Farms at three-quarters, then half for 1727 | Twice as many in the bad years |
| Normal | $1,500 | $12,000 | Farms at half, 1726 to 1728 | Two and a half to three times |
| Hard | $1,000 | $8,000 | Three-quarters from 1725, a quarter in 1727 | Three to three and a half times |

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

Under them a menu has REPORT CODE and PLAY AGAIN. The first shows the finished game as a QR code, and `tools/report.py` says what it holds. The cartridge is 32K, type 3E, with 4K of memory, most of it for the report's notes and its code.

## What the code players found

Twenty games each. "In place" means still governor at the end of 1729. The rank is the average of the games that lasted, from 0 (IN THE RED) to 4 (FREE PORT).

| Player | Easy | Normal | Hard |
| --- | --- | --- | --- |
| Does nothing | 0 | 0 | 0 |
| Stands at the farm and gathers | 17, rank 0.4 | 17, rank 0.0 | 0 |
| Builds nothing, hires hands | 20, rank 0.0 | 20, rank 0.0 | 0 |
| Four buildings, no hands | 18, rank 1.2 | 9, rank 1.3 | 14, rank 0.8 |
| Eight buildings, hands | 20, rank 1.9 | 15, rank 1.9 | 7, rank 1.7 |
| Careful: builds as money allows, only food from 1725, fair tax | 20, rank 3.4 | 20, rank 3.1 | 19, rank 1.3 |
| Careful, stops at sixteen buildings | 20, rank 2.9 | 20, rank 2.6 | 16, rank 2.1 |
| Careful, never mends | 6, rank 1.5 | 3, rank 0.0 | 0 |
| Careful, no hands | 20, rank 3.8 | 20, rank 3.7 | 20, rank 2.7 |
| Careful, low tax all through | 20, rank 0.1 | 18, rank 0.0 | 0 |
| Careful, high tax all through | 0 | 0 | 0 |
| Careful, asks for a high tax at a mood of 80, low under 50 | 20, rank 4.0 | 19, rank 3.9 | 19, rank 3.4 |
| Careful, no tax | 0 | 0 | 0 |
| Workshops before food | 20, rank 3.6 | 20, rank 3.4 | 19, rank 1.2 |
| Greedy: borrows nearly to $12,000 | 20, rank 3.8 | 19, rank 3.4 | 9, rank 2.3 |
| Timid: borrows nothing more | 20, rank 3.6 | 20, rank 3.2 | 15, rank 0.3 |

What this says:

- Doing nothing loses and care wins. An island that never grows past its first farm often fails in the dry years.
- The tax is a store of goodwill. A high tax for ever ends the game and a low one for ever brings in too little. A governor who asks for a high tax while the people are content, and eases off when they are not, ends about $20,000 richer than one who leaves it at fair.
- The top rank needs worth as well as people. Fair tax all through usually makes a TOWN on the normal level, and sometimes a FREE PORT.
- The hard level starts with less, lends less and asks a higher due. A governor who borrows as if it were the normal level is usually recalled.
- A code player with no hands does as well as one with them, because it never tires of walking. A person will not keep thirty squares gathered.
- On the easy level nearly every plan that builds a good many houses reaches the top rank.

## Two tricks taken out, 2026-12-30

`plans.py` was written to look for a plan that beats the game, and found two that did, and two buildings with the wrong numbers.

- **The tax.** The people's mood moved with the tax every week, but the tax was collected once a season. A governor could charge nothing for twelve weeks, change to high in the thirteenth, and change back. The mood stayed at 99 and he was paid in full. With many workshops that reached the $99,990 the till can hold, on every level.
- **The hands.** Their wages were charged only for the hands on the books when the season ended. Letting them go from week 10 and hiring them again after pay day was worth about $12,000 a game on the normal level, and $9,000 on hard.
- **Workshops** made too much. Thirteen people and eighteen workshops reached the till's limit on the normal level.
- **Sea walls** cost much more than they saved. The same island was worth about $18,000 more without its four walls.

What changed:

| | Before | Now |
| --- | --- | --- |
| A new rate of tax starts | At once | With the next season |
| A hand is paid | At the end of each season | When he is hired, and at the end of each season |
| A workshop costs | $2,000 | $2,500 |
| A workshop makes | $250 | $120 |
| A workshop's hand, a season | $100 | $50 |
| Upkeep on houses, a season | $50 | Nothing |
| A sea wall costs | $1,200, and $100 a season | $400, and nothing after |
| The credit limit on hard | $6,000 | $8,000 |

The hand's first wage goes on the debt if the till is empty, as mending does. The houses and the hard level's loan are there to give back some of what the workshops lost, so that an honest player keeps most of what they had before. The ranks are as they were.

The middle worth of the games kept, and how many of twelve were kept, for players in `plans.py`. These are from before the storms were mended ([the next section](#storms-that-missed-two-rows-2026-12-30)). They walk to every page, as a person must:

| Player | Easy, before | Easy, now | Normal, before | Normal, now | Hard, before | Hard, now |
| --- | --- | --- | --- | --- | --- | --- |
| A varied island, tax by the mood | $62,900 (12) | $55,590 (12) | $53,925 (12) | $46,995 (12) | $42,885 (12) | $32,240 (12) |
| The same, slow | $63,775 (12) | $55,845 (12) | $50,730 (12) | $50,920 (11) | $38,790 (11) | $28,335 (12) |
| Farms, houses and workshops, very slow | $39,180 (12) | $22,880 (12) | $29,420 (12) | $10,490 (9) | $5,345 (10) | $4,200 (9) |
| Varied, fair tax all through | $41,810 (12) | $35,905 (12) | $32,700 (12) | $26,415 (12) | $18,930 (8) | $17,040 (12) |
| Varied, no hands | $69,345 (12) | $62,015 (12) | $58,035 (12) | $52,485 (12) | $42,390 (11) | $39,390 (12) |
| Varied, no tax, then high just before pay day | $65,970 (12) | none left | $57,555 (12) | none left | $50,215 (10) | none left |
| Boats, houses and workshops, the same tax trick | $99,990 (12) | none left | $99,990 (12) | none left | $99,990 (11) | none left |
| Workshops first, nine of them | $99,990 (12) | $29,875 (12) | $99,990 (12) | $21,875 (12) | $77,765 (10) | $7,990 (12) |
| Workshops everywhere, few houses | $99,990 (12) | $11,505 (12) | $99,990 (12) | $6,260 (12) | $34,590 (4) | -$2,750 (5) |
| Houses, boats and eleven workshops | $99,990 (12) | $48,875 (12) | $99,990 (12) | $39,055 (12) | $29,450 (10) | $18,975 (12) |
| Varied, but no workshops | $12,160 (12) | $41,665 (12) | $10,310 (11) | $34,985 (12) | $12,190 (3) | $25,640 (12) |
| Varied, but one farm | $45,390 (12) | $37,170 (12) | $33,865 (12) | $30,500 (12) | $23,425 (10) | $17,820 (11) |
| Varied, but no boats | $66,155 (12) | $56,470 (11) | $48,150 (12) | $41,000 (12) | $29,350 (10) | $21,855 (10) |
| Varied, but no sea walls | $83,175 (12) | $56,720 (12) | $72,250 (12) | $48,645 (12) | $55,145 (12) | $33,800 (11) |
| Varied, but no clinic | $58,820 (12) | $52,935 (12) | $50,905 (12) | $43,625 (12) | $37,820 (9) | $30,075 (12) |

"Slow" stands about for a good part of the time, and "very slow" for most of it.

A varied island is now the best way to play: farms, boats, houses, a few workshops and a clinic. Leaving out the farms, the boats or the workshops costs money on every level, except the boats on easy, where it makes little difference. Three workshops are worth having. A dozen make a poorer island with too few people for the top ranks.

300 made-up plans on normal, 300 on hard and 200 on easy, and a search that changes one plan a little at a time and keeps what does better, found nothing that beat the varied island by more than chance and no plan that reached the till's limit. The nearest was a mixed island with ten workshops on nearly $12,000 of credit, worth $47,720 on normal. It has fewer people and a lower rank.

What is still open:

- (Before the storms were mended. See the next section for walls now.) Four sea walls built in 1724 or 1725 pay for themselves on normal, and cost about $1,000 more than they save on hard. Built in 1721, when money is short, they are a loss of $3,000 to $7,000. They stop about one wreck in five.
- A clinic is worth a few thousand dollars at most.
- A very slow player lost 3 games in 12 on normal, where none were lost before. With a high tax set and the stores empty, the mood can fall from 80 to 0 inside a season, and the tax cannot be cut until the next. A very slow player who never asks for a high tax with less than six weeks' food in the stores kept all of 40 games on normal, against 34 of 40 for one who looks only at the mood.
- Pulling buildings down in the last weeks saves the last season's upkeep, a thousand dollars or so, and costs the EVERY KIND badge.

## Storms that missed two rows, 2026-12-30

Found while the game's report page was being made: in 600 games no storm crossed the fourth row or the fifth, and hardly any rain did. A sea wall there never met a storm, and a boat there was safe.

The random numbers come from a shift register, and a number drawn straight after another is mostly the same bits moved along by one. A cloud comes when the number is low, so the next number, which says which row it crosses, was low too. *Airfield* had the same fault. The cure is the same: `fresh8` steps the register seven times before each of the weather's three numbers, which are whether a cloud comes, its row and side, and whether it breaks what it is over.

What the draws gave in a hundred games a level, with a governor who builds every kind:

| | Meant | Before | Now |
| --- | --- | --- | --- |
| Storms along each of the five rows, normal | 20 in 100 | 51, 21, 28, 0, 0 | 21, 20, 20, 22, 17 |
| Rain along each of the five rows, normal | 20 in 100 | 39, 49, 12, 0, 0 | 20, 21, 19, 20, 20 |
| Clouds from the west | 50 in 100 | 51 | 50 |
| Broken when a storm passes over, not boats | 37.5 in 100 | 34 | 37 |
| The same, on the first and the third square of land it comes to, normal | 37.5 in 100 | 43 and 23 | 39 and 38 |
| Storms a game: easy, normal, hard | as the table says | 22, 28, 35, where the table meant 26, 32, 38 | 23, 27, 33, as the table says |

**The storms' chances were turned down a little to match**, from 4, 8, 24 and 16 to 4, 7, 20 and 14 of 256. With the old chances and the fault mended there were between a tenth and a fifth more storms than in the game that had been played, and every island ended $2,000 to $4,500 poorer. The table had always asked for that many, and the fault had kept some of them away. Now there are about as many as there were. No other number was changed.

**One draw was left as it is.** Whether somebody comes to live on the island is also drawn one step after the last number. In a week with a clear sky the last number was high, so this one is likely to be. `GROW_CHANCE` says 1 in 4, and it comes out at 17.5 in 100, about 1 in 6. Mended, there are about 80 people on the island after five years and not 62, and it ends worth $14,000 to $17,000 more on every level. That is another game. To tidy it without changing the game, draw it with `fresh8` and make `GROW_CHANCE` 45.

The middle worth in a hundred games of each plan, and how many of the hundred were kept. The games are the same hundred seeds on every row, and the plans are those of `plans.py`:

| Plan | Easy, before | Easy, now | Normal, before | Normal, now | Hard, before | Hard, now |
| --- | --- | --- | --- | --- | --- | --- |
| A varied island, tax by the mood | $52,020 (100) | $53,300 (100) | $44,380 (96) | $46,720 (98) | $30,180 (93) | $31,320 (97) |
| The same, and never a high tax with under six weeks' food | $52,340 (100) | $52,200 (100) | $44,160 (100) | $45,860 (100) | $27,300 (100) | $32,480 (100) |
| Varied, slow | $51,550 (100) | $52,770 (99) | $41,970 (95) | $45,020 (97) | $23,390 (93) | $25,080 (92) |
| Varied, fair tax all through | $31,040 (100) | $32,960 (100) | $24,320 (100) | $26,700 (100) | $10,910 (86) | $12,960 (88) |
| Varied, no hands | $59,160 (100) | $60,140 (100) | $51,660 (96) | $52,860 (96) | $33,820 (96) | $35,930 (90) |
| Number 72 of the hunt | $55,980 (100) | $58,220 (99) | $42,160 (98) | $48,000 (98) | $27,840 (90) | $32,360 (98) |
| Number 143 of the hunt | $50,350 (91) | $54,200 (93) | $38,580 (94) | $42,460 (93) | $25,120 (80) | $30,300 (82) |
| Varied, no sea walls | $53,920 (100) | $52,760 (100) | $44,250 (97) | $44,700 (99) | $29,520 (95) | $28,910 (96) |
| Farms, houses, boats and workshops, and four walls | $55,500 (100) | $59,240 (99) | $41,020 (97) | $44,490 (99) | $16,440 (88) | $21,310 (95) |
| Farms, houses and workshops, and ten walls | $57,420 (100) | $58,760 (100) | $41,000 (97) | $44,320 (93) | $18,240 (83) | $21,620 (85) |
| Varied, no boats | $53,360 (85) | $52,420 (88) | $41,640 (77) | $44,120 (88) | $19,850 (93) | $21,480 (80) |
| Houses and workshops, boats for food | $44,460 (100) | $46,760 (99) | $34,090 (97) | $38,280 (98) | $16,330 (97) | $21,620 (98) |
| Houses and workshops, farms for food | $52,590 (96) | $55,430 (91) | $37,260 (99) | $41,440 (93) | $15,800 (85) | $18,250 (81) |
| Ten boats, houses and eleven workshops | $47,240 (99) | $51,980 (100) | $37,580 (98) | $42,940 (99) | $20,100 (98) | $25,330 (99) |
| Varied, but one farm | $39,190 (99) | $40,900 (98) | $31,820 (99) | $33,020 (100) | $17,290 (99) | $21,400 (96) |
| Varied, no workshops | $40,890 (100) | $43,160 (100) | $34,090 (99) | $36,000 (96) | $21,400 (97) | $26,550 (99) |
| Varied, no clinic | $49,540 (100) | $50,260 (100) | $41,090 (98) | $44,000 (99) | $28,420 (96) | $30,410 (98) |
| Workshops first, nine of them | $32,440 (100) | $33,580 (100) | $24,410 (100) | $25,350 (100) | $9,080 (96) | $10,620 (99) |
| Varied, mood and stores, never mends | $20,960 (81) | $8,810 (77) | $10,800 (65) | $2,400 (45) | $2,540 (17) | $1,840 (6) |

What this says:

- **The game is worth what it was.** Five hundred games a level of the plan in the second row came to $53,840, $45,545 and $29,900 before, and to $52,240, $44,960 and $31,225 now. Buildings broken went from 29, 37 and 52 a game to 27, 35 and 43.
- **A varied island is still the best way to play.** Of 200 made-up plans on each level, played twice, the best four were played on twelve new games, and the best two of those on the hundred games above. Number 72 is a varied island too: seven farms, six boats, six blocks of houses, six workshops, two walls and a clinic. It has no hands, and belongs beside the varied island without hands.
- **Farms, boats, houses, a few workshops and a clinic** is still the shape of the best island with hands. On easy three simpler plans are worth $2,000 to $6,000 more than the first row: the ones with four walls, with ten walls, and with farms only for food. They were before, too. On normal and hard none of them is.
- **Sea walls pay a little now.** Four of them cost $1,600 and stopped nothing in the two lower rows before. Left out of the good governor's island, in sixty games a level with the same weather, that came to $470 more on easy, $120 less on normal and $2,900 less on hard. Before it was $440 more, $1,060 more and $430 less.
- **Boats still have their use.** Without them the varied island is worth about the same on easy, $2,600 to $3,500 less on normal and about $10,000 less on hard. A boat is no longer safe on any shore.
- **Leaving things broken costs more than it did**, because every row is hit now. The varied governor who never mends lasted in 65 games of a hundred on normal, and now in 45.

## Left out for now

- The school, the watchtower and raids, from the brief.
- Two governors on two islands.
- An island whose shape changes from game to game.
- Finished pictures. The squares, the governor and the clouds are first drafts, and the sea is not drawn.
