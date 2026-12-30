# Junction: the rules

The rules of the second Keepers game, as they stand in `sims/line_model.py`. That file is the authority: where this page and the file differ, the file is right. The cartridge follows it.

```
make test       eleven checks on the rules
make play       play it in a terminal
make balance    how eight kinds of code player get on
make            build the cartridge (make run opens it in Stella)
make compare    play the cartridge beside the Python version
make strange    the report's code, of games no one would play
make crowd      the time left over at the busiest
```

**Status, 2026-12-30:** a whole game on a cartridge, in an early build. The rules were written and tuned with code players only. Every number here is a starting point.

## The idea

It is spring 1890. You are the stationmaster of a junction with one track, one small engine and a loan. Trains run out to a station and back, but a train that comes in stands at its platform until you walk over and turn it round. Ten years later, at the end of 1899, the line is scored on what it is worth.

Prices fall hard in the middle years, 1893 to 1896, and come back by 1899. A line that borrowed to grow just before the fall is the one that closes.

Three things were chosen before the rules were written (see `../../docs/decisions.md`): you are a figure who walks, tracks are opened and not laid, and the game is ten years at about a minute a season.

## Time

A tick is four frames, 15 ticks a second. A week is 64 ticks, a season is 13 weeks (about 55 seconds), and the game is 40 seasons, about 37 minutes. Time stops while the office is open.

## The line

Four tracks leave the junction, one above the other. Each runs to one far station. The town stands at the junction.

| Track | Runs to | Which makes | Length, dots | To open | Upkeep a season |
| --- | --- | --- | --- | --- | --- |
| 1 | The mine | Coal | 64 | open at the start | $120 |
| 2 | The farm | Grain | 96 | $2,000 | $120 |
| 3 | The forest | Timber | 96 | $2,700 | $120 |
| 4 | The port | Fish | 128 | $4,000 | $160 |

Tracks open in order. A track holds one engine.

## The stationmaster

| Stick | What he does |
| --- | --- |
| Up, down, at the platform end | Walks to the next platform (8 ticks) |
| Left, right | Walks along the track, a dot a tick |
| Left, at the platform end | Opens the office for that track (on the cartridge; the terminal version uses the O key) |
| Fire, at a platform with a train in | Turns the train round |
| Fire, within 4 dots of a broken-down engine | Mends it |
| Fire, within 4 dots of a washout | Mends the track |

He does one job at a time and cannot stop one once begun. This is the game's pressure: while he walks out along one track to a breakdown, the trains at the other platforms stand and earn nothing.

## A train's round

1. **In.** It stands at its platform until the stationmaster turns it round. That takes 8 ticks and 4 more for each loaded wagon.
2. **Unloading.** Each wagon of the far station's good goes into the yard if that good is marked KEEP and the yard has room, and is sold to the town if not.
3. **Loading.** It takes as many wagons as it can pull of the good its track is set to load, from the yard. The coal for the trip is paid for.
4. **Out.** It runs to the far station and sells its load there.
5. **At the station** for 24 ticks. It loads as much of the station's good as is waiting and it can pull.
6. **Back** to the junction.

The load a track sends and the goods the yard keeps are standing orders, set in the office. The routine job is one press of the button.

## Goods and prices

Five goods. The town makes mail (and passengers); each far station makes one good. A place buys everything except what it makes. The yard and each station hold up to 12 wagons of a good; what is made beyond that is lost.

What a place pays for a wagon, before the season, the year and the glut:

| | Mail | Coal | Grain | Timber | Fish |
| --- | --- | --- | --- | --- | --- |
| The town |  | $80 | $70 | $70 | $100 |
| The mine | $80 |  | $100 | $150 | $90 |
| The farm | $80 | $100 |  | $110 | $80 |
| The forest | $90 | $110 | $130 |  | $100 |
| The port | $100 | $200 | $170 | $150 |  |

The town pays least, so a good is worth more sent on to another station than sold where it arrives. Coal to the port is the best run on the map. Mail is the only load a one-track line can send out, and there is not enough of it for four tracks.

**The season** changes a price. Spring, summer, autumn, winter:

| | Spring | Summer | Autumn | Winter |
| --- | --- | --- | --- | --- |
| Mail | 8/8 | 12/8 | 8/8 | 6/8 |
| Coal | 8/8 | 6/8 | 8/8 | 12/8 |
| Grain | 10/8 | 8/8 | 6/8 | 10/8 |
| Timber | 8/8 | 10/8 | 8/8 | 6/8 |
| Fish | 8/8 | 8/8 | 8/8 | 10/8 |

**The year** changes every price, in sixteenths:

| | 1890 | 1891 | 1892 | 1893 | 1894 | 1895 | 1896 | 1897 | 1898 | 1899 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Normal | 16 | 16 | 17 | 13 | 11 | 10 | 11 | 13 | 15 | 16 |

**The glut.** Each wagon sold to a place lowers that place's price for that good by a sixteenth, down to a quarter of the full price. The price comes back a sixteenth a week. This is what stops one good route from winning the game: a big engine on a short track floods its market.

A price is worked out to the $10 below, and is never less than $10.

**What is made,** in wagons a season:

| | Spring | Summer | Autumn | Winter |
| --- | --- | --- | --- | --- |
| The town's mail | 13 | 19.5 | 13 | 9.75 |
| The mine's coal | 16.25 | 13 | 16.25 | 19.5 |
| The farm's grain | 3.25 | 9.75 | 32.5 | 3.25 |
| The forest's timber | 13 | 19.5 | 13 | 6.5 |
| The port's fish | 13 | 13 | 16.25 | 9.75 |

## Engines

| Engine | Out in | Price | Wagons | Speed, dots a second | Coal a trip | Wear a leg |
| --- | --- | --- | --- | --- | --- | --- |
| Tank | 1890 | $1,500 | 2 | 10 | $10 | 8 |
| Goods | 1890 | $3,000 | 4 | 8 | $20 | 6 |
| Heavy | 1894 | $5,000 | 6 | 10 | $40 | 8 |

An engine sells for half its price, and only while it stands at its platform. Wages are $240 an engine a season.

**Condition** runs from 255 down. Each leg of a trip takes off the engine's wear. Below 128, the engine may break down on the leg it is starting: the chance is (256 less twice its condition) in 256, and the place is random.

- **A service** at the platform costs $20 and 16 ticks and restores the condition.
- **A breakdown** stops the train where it is. Mending it costs $80, 32 ticks and the walk. Each of the first three breakdowns ages the engine: a service or a repair restores it to 224, 212, 200, 188 for an engine with 0, 1, 2, 3 breakdowns behind it.

A stationmaster who services his engines in time never has a breakdown, and there is a badge for that.

## Washouts

Each week there may be a washout: the chance depends on the level, and doubles in spring and autumn. It falls on one of the four tracks at random and is ignored if that track is not open, is already washed out, or has a train within 4 dots of the place. A train stops one dot short of a washout and waits. Mending it costs $50, 32 ticks and the walk.

## Money

At the end of each season the costs come out of the till: the dues on the junction, wages, track upkeep, and interest of about 3% on the debt. What the till cannot pay goes on the debt. If the debt is then over the credit limit, the line closes.

Running costs (coal, services, repairs) are paid as they fall, and go on the debt if the till is empty. Engines and tracks must be paid for from the till. The loan is borrowed and repaid $500 at a time. Every game starts with a debt of $3,000.

| Level | Cash at the start | Credit limit | Dues a season, 1890 to 1899 | Prices at the worst | A washout, a week |
| --- | --- | --- | --- | --- | --- |
| Easy | $2,000 | $12,000 | $200 to $650 | 11/16 | 6 in 256 |
| Normal | $1,000 | $12,000 | $300 to $750 | 10/16 | 10 in 256 |
| Hard | $1,000 | $10,000 | $300 to $750 | 9/16 | 16 in 256 |

## The end

The line is worth its cash, less its debt, plus each engine at its resale price and each opened track at what it cost.

| Still running, and worth | Rank |
| --- | --- |
| less than nothing | IN THE RED |
| $0 or more | GETTING BY |
| $10,000 or more | SOUND LINE |
| $25,000 or more | COUNTY PRIDE |
| $40,000 or more | RAILWAY KING |

A line that was sold (the books' last line, SELL LINE, chosen twice; Michael asked for a way to leave early, 2026-12-12) is ranked by its worth like one still running, but no higher than COUNTY PRIDE. The strip and the end screen say LINE SOLD.

A line that closed is ranked by the year: GONE IN 1890 to GONE IN 1899.

| Badge | For |
| --- | --- |
| DEBT FREE | Nothing owed at the end |
| NEVER SHORT | The till paid every season's costs in full |
| FOUR TRACKS | All four tracks open |
| NO BREAKDOWN | No engine ever broke down on the line |

## How the code players get on

`make balance`, 16 games each, normal level, with the numbers of 2026-12-30:

| Player | Still running | Worth, middle game |
| --- | --- | --- |
| Does nothing | 0 of 16 | |
| Stays at the first platform | 0 of 16 | |
| One track with the small engine, walks | 16 | -$2,810 |
| Careful: buys nothing from mid 1892 to the end of 1895 | 16 | $40,760 |
| Greedy: buys whenever the bank allows, up to a debt of $10,500 | 13 | $40,430 |
| Timid: borrows nothing more | 16 | -$2,810 |
| Never services an engine | 16 | $30,090 |
| Sells everything in the town | 13 | $11,180 |

On easy the careful player always lasts, at about $57,700. On hard it always lasts, at about $26,100, and the greedy player always closes.

These players choose engines and tracks without walking to that platform's office. The players in `sims/plans.py` walk to every page, as a person must.

**Building the junction is the best way to play, 2026-12-30.** `plans.py` was written to look for a plan that beats the game, and found one: sell the small engine on the first day, buy the Goods engine, and never open a second track. A track cost $3,000 to $6,000, took $200 to $280 a season to keep up, and counted for only half its price at the end. On hard, every plan in `plans.py` that opened a track did worse than this. The worth in the middle game of 12, for players who walk:

| Plan | Easy, before | Easy, now | Normal, before | Normal, now | Hard, before | Hard, now |
| --- | --- | --- | --- | --- | --- | --- |
| One track, with the Goods engine | $24,730 | $24,730 | $14,990 | $14,990 | $12,740 | $12,740 |
| Two tracks | $24,430 | $28,810 | $12,810 | $17,440 | $8,010 | $13,570 |
| Three tracks, well run | $33,490 | $44,950 | $20,030 | $30,560 | $11,660 | $24,450 |
| Four tracks, careful | $43,910 | $60,320 | $12,870 | $41,010 | $6,270 | $24,430 |
| Four tracks, well run, a Heavy engine to the port | $47,700 | $66,010 | $18,620 | $46,370 | $5,950 | $35,800 |
| Four tracks, slow | $36,940 | $55,080 | $7,310 | $27,670 | $2,630 | $12,450 |

What changed:

- The farm, forest and port tracks cost $2,000, $2,700 and $4,000 to open, not $3,000, $4,000 and $6,000.
- A track counts at the end for all it cost, not half.
- Those three tracks' upkeep is $120, $120 and $160 a season, not $200, $200 and $280. Without this a line with two tracks still did worse than a line with one on normal and hard.
- The ranks start higher: $10,000, $25,000 and $40,000, not $4,000, $10,000 and $18,000. One track is a SOUND LINE at best on normal and hard. RAILWAY KING on normal needs four tracks, run well: the careful player reached it in 8 games of 12.

After the change every plan was played again, with 400 made-up plans on each level. The best on each level had four tracks.

A very slow player on hard is still better off with one track: 3 games in 12 stayed open with four, 11 with two and all 12 with one.

What this shows, and does not:

- The slump is gentler than it was. On normal, before, 2 greedy games in 16 lasted; now 13 do. Borrowing to the bank's limit still closes nearly every line on every level.
- RAILWAY KING is easy to reach on easy, and rare on hard: the best plans there reach it in 2 games of 12 at most.
- Opening a track costs nothing in the end, so a line with money to spare can open its last tracks in 1899 for the FOUR TRACKS badge.
- The timid player never opens a second track on normal: a line with the small engine cannot save enough to grow without borrowing.
- The code players do not show whether it is fun, or whether four trains are too many for one pair of legs.

## The cartridge

`src/line.asm`, 32K, type 3E, with 4K of memory. `make compare` holds it to the Python version: a code player works the junction and the office in Python, the same stick pushes and button presses go to the cartridge in an emulator, and the cartridge's memory is compared with the Python version after every tick.

- **The picture.** Each track is a band of 36 lines. A band draws the engine with one sprite and the stationmaster or the washout with the other. The second sprite's colour changes line by line, so the stationmaster wears the arcade attendant's clothes. The background is written twice a line, so the junction and the far station can differ.
- **The rules** run in eight slices over the four frames of a tick, one before the picture and one after it in each frame: the stationmaster, the four trains, the clock, the money for the top line, and the stick.
- **Prices.** The list price for each level, place, good and season is in a table, and so is the price after each step of glut. Nothing is multiplied while a train unloads.
- **Memory.** The trains' slower-changing state, the yard, the stations' stock and the 25 gluts are in the cartridge's own memory, and so are the notes for the report.
- **The report.** After the end screen a menu has REPORT CODE and PLAY AGAIN. `tools/report.py` says what the code holds.
- **Slices of 2K:** 0 the junction's picture, 1 the rules, 2 the top line, 3 the title, 4 to 6 the office, the end screen and their words, 7 and 8 the prices, 9 the sums, 10 to 12 the report's code, 15 the one that is always there. 13 and 14 are empty.

Rough edges: an engine is one small drawing and pulls no wagons you can see; there is no music; the rank and badges on the end screen are worked out by the cartridge alone and are outside the comparison (the ranks were checked another way on 2026-12-30: the ends of 66 games were written into the emulated console's memory, and the worth and rank it showed were the Python version's).

## Not decided

1. Whether a train's turn-round should need the stationmaster at all once a second hand can be hired.
2. Events beyond washouts: a strike at the mine, a bumper harvest, a new factory.
3. Whether a track can be closed to save its upkeep in the lean years.
4. Names. It was called "Branch Line" until 2026-12-12. The engines are only TANK, GOODS and HEAVY.
