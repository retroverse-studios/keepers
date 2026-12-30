# Roadside: the rules

The rules of the fourth Keepers game, as they stand in `sims/road_model.py`. That file is the authority: where this page and the file differ, the file is right.

```
make test       twelve checks on the rules
make play       play it in a terminal
make balance    how sixteen kinds of code player get on
python3 sims/plans.py     sixty plans played against the rules, to look for one that beats the game
make run        the cartridge, in Stella
make compare    the cartridge beside the Python rules, tick by tick
make strange    the report's code, of games no one would play
make crowd      the time left over with the street at its busiest
```

**Status, 2026-12-30:** a whole game on a cartridge, `src/road.asm`, in an early build, held to this file's rules. The rules were written and tuned with code players only. Every number here is a starting point.

## The idea

It is spring 1950. You own a gas station on a two-lane highway, and a loan. People are driving further every year, and a car that turns off the road wants something: fuel, a meal, a bed, a repair, something to take home, something to do.

A car waits at the door for four seconds. You are one person with one pair of legs, on one side of the road at a time. So you build, and then you hire, and the wages have to be found every season.

The road gets busier until 1956. In 1955 the state announces a bypass, and in 1957 it opens and takes most of the traffic. A town that has paid for its sign on the new road keeps about half.

**The best town is a full street:** twelve lots, twelve buildings, and still open at the end of 1959.

Three things in the brief are settled here, and are open to change: the town is one screen wide and does not scroll; it is the American highway of the 1950s; and the bypass is the lean years, not the ending.

## Time

A tick is four frames, 15 ticks a second. A week is 64 ticks, a season is 13 weeks (about 55 seconds), and the game is 40 seasons, about 37 minutes. Time stops while a page is open.

## The town

Twelve lots: six on the far side of the road and six on the near side. The game starts with a gas station on the third near lot. A lot holds one building.

| Building | Out | Cost | A car pays | Stock | Restock, a car | A hand, a season | Upkeep, a season |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Gas station | 1950 | $1,500 | $40 | 12 | $10 | $150 | $100 |
| Diner | 1950 | $2,500 | $70 | 10 | $30 | $200 | $100 |
| Motel | 1950 | $3,500 | $100 | 8 | $50 | $250 | $150 |
| Garage | 1951 | $3,500 | $150 | 6 | $80 | $300 | $150 |
| Curios | 1951 | $2,000 | $50 | 12 | $20 | $150 | $100 |
| Drive-in | 1953 | $7,000 | $160 | 16 | $50 | $350 | $300 |

A building can be pulled down for half its cost, if no car is at its door and it is not the last one. A hand who has worked there this season is paid his wages out of that. The page shows the sum that is left.

## Cars

Each tick, a car may turn off the road. The chance is the road's traffic times the town's name.

What it wants is drawn by the season, in sixteenths:

| | Fuel | Meal | Bed | Repair | Curios | Drive-in |
| --- | --- | --- | --- | --- | --- | --- |
| Spring, autumn | 6 | 4 | 2 | 1 | 2 | 1 |
| Summer | 5 | 3 | 3 | 1 | 2 | 2 |
| Winter | 7 | 4 | 3 | 2 | 0 | 0 |

- If the town has no building of that kind, the car drives on. The town's name is not hurt: nobody blames a town for having no drive-in.
- If there is one with stock and nobody at its door, the car pulls in and waits 60 ticks (four seconds).
- If every one is sold out, the car drives on and the town's name falls by 1. If they are only busy, it drives on and no harm is done.
- A car that waits its 60 ticks and is not served drives off, and the town's name falls by 3.

**The second stop.** A car that has been served wants one thing more, half the time. It looks only next door and straight across the road. If what it wants is there, stocked and free, it goes there and waits again. This is why a diner beside a motel earns more than the same two at opposite ends of town, and why twelve gas stations are a poor town. A car makes one second stop at most.

## The keeper

| Stick | What he does |
| --- | --- |
| Left, right | Walks along his side of the road, a dot a tick. A lot is 8 dots wide |
| Up from the near side, down from the far side | Crosses the road (8 ticks) |
| Button, with a car at this lot's door | Serves it (6 ticks). It pays, and the lot's stock falls by one |
| Button, with no car there | Restocks the lot (12 ticks), paying for each car served since the last time |

A lot with no stock serves nobody. On the cartridge, a fresh push of the stick toward the buildings opens that lot's page; that is not part of these rules, because time stops on a page.

**Hands.** A hired hand serves the car at his own lot 10 ticks after it pulls in. He does not restock: that is still your walk.

His wages are paid at the season's end, cars or no cars, for any season he has worked in, even for a day. Letting him go does not save that season's wages: he comes off the books after they are paid. Let go and taken back in one season, he is paid once. The books show what is owed, under COSTS.

## The town's name

A number from 0 to 255, starting at 128. A week in which at least one car was served and none was lost raises it by 1. It falls as cars are lost (above). It is the chance that a passing car turns off at all, so a town that loses cars gets fewer of them.

## The road

Traffic is the season's share times the year's:

| | Spring | Summer | Autumn | Winter |
| --- | --- | --- | --- | --- |
| Season | 16 | 24 | 16 | 8 |

| Normal level | 1950 | 51 | 52 | 53 | 54 | 55 | 56 | 57 | 58 | 59 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| No exit sign | 10 | 12 | 14 | 16 | 18 | 19 | 20 | 5 | 4 | 4 |
| Exit sign | 10 | 12 | 14 | 16 | 18 | 19 | 20 | 10 | 9 | 9 |

- **Billboards.** Up to three, $1,000 each and $200 a season. Each adds a sixteenth to the traffic.
- **A long street.** Word gets round. Each building after the eighth adds an eighth to the traffic, so a full street has half as much again.
- **The exit sign.** $4,000, on sale from 1955 when the bypass is announced. It does nothing until 1957.
- **Holiday weeks.** About one week in twenty has twice the traffic.

## Money

You start with $1,500 and a debt of $3,000. The bank lends up to $12,000. Each season it takes its rates ($450 in 1950, rising to $950), the wages of the hands who worked in it, upkeep, and interest of about 3% of the debt. What the till cannot pay goes on the debt. If the debt is over the limit at the end of a season, the bank closes the town.

Restocking is paid as it is done, and goes on the debt if the till is empty.

## The end

The game ends when the bank closes the town, when 1959 ends, or when you sell the town from the books (chosen twice, as in the other games).

Worth is cash less debt, plus half the cost of every building, billboard and exit sign.

| Worth | Rank |
| --- | --- |
| Under $0 | In the red |
| $0 | Getting by |
| $15,000 | Proper town |
| $40,000 | County seat |
| $75,000 | Boom town (only for a town kept the ten years) |

Badges: debt free, never short, full street (all twelve lots), every kind.

Under them a menu has REPORT CODE and PLAY AGAIN. The first shows the finished game as a QR code, and `tools/report.py` says what it holds. The cartridge is 32K, type 3E, with 4K of memory, most of it for the report's notes and its code.

## Levels

| | Start cash | Credit | The road |
| --- | --- | --- | --- |
| Easy | $2,500 | $12,000 | The bypass leaves 7, 6, 6; with the sign 12, 11, 11 |
| Normal | $1,500 | $12,000 | As in the table under The road |
| Hard | $1,500 | $10,000 | A tenth quieter all through; the bypass leaves 4, 4, 3; with the sign 8, 8, 7 |

## How the code players do

`make balance` with 12 games each (`python3 balance.py 12`), normal level, with the numbers of 2026-12-30. Worth is the middle game's.

| Player | Still open in 1960 | Worth |
| --- | --- | --- |
| Does nothing | 0 of 12, gone by 1953 | |
| One gas station | 12 | $5,140 |
| Three buildings, no hands, but every sign | 12 | -$890 |
| Six buildings, no hands | 5 | -$2,520 |
| Six buildings, hands | 12 | $55,610 |
| Nine buildings, hands | 12 | $67,380 |
| All twelve, stops building in 1955 | 12 | $80,700 |
| The same, lets the hands go in 1957 | 12 | $43,740 |
| The same, no exit sign | 12 | $40,560 |
| The same, no billboards or exit sign | 12 | $44,530 |
| The same, restocks only when sold out | 12 | $29,820 |
| Never stops building | 0, gone in 1950 | |
| Borrows nothing more | 12 | $20,480 |
| All gas stations | 0, gone by 1952 | |

These players shop without walking to a lot. The players in `sims/plans.py` walk to every page, as a person must.

What this shows, and what it does not:

- Doing nothing loses. One gas station gets by and no more.
- One person cannot work six lots: the hands are what make a town.
- The exit sign is worth about $40,000 to a full town.
- Billboards hardly pay for themselves, and a town of three buildings loses by them.
- A longer street is worth more, up to all twelve lots.

## Hands paid, and a street worth filling, 2026-12-30

`plans.py` was written to look for a plan that beats the game, and found one. Wages were charged only for the hands on the books when the season ended. A player who let every hand go just before that, and hired them again just after, had them for nothing, and reached the $99,990 the till can hold.

Two other things were wrong. The drive-in was never worth building. And lots nine to twelve lost money: eight buildings made about $85,000 and twelve about $50,000.

What changed:

- A hand is paid for any season he has worked in, whether or not he is still there at the end of it (see Hands, above). Pulling his building down pays him too.
- Each building after the eighth brings an eighth more cars.
- A car pays $160 at the drive-in, not $100.
- A car pays $150 at the garage, not $180, and $100 at the motel, not $120. Without this a full street would fill the till. The motel costs $3,500 to build, not $4,000, so that the first years are no harder.

The ranks are as they were. BOOM TOWN, at $75,000, now takes a long street: eight buildings do not reach it on normal.

The middle worth in 12 games, for players who walk:

| Player | Easy, before | Easy, now | Normal, before | Normal, now | Hard, before | Hard, now |
| --- | --- | --- | --- | --- | --- | --- |
| Eight, lets the hands go before each pay day | $99,990 | $46,220 | $99,990 | $38,570 | $99,990 | $27,985 (6) |
| One gas station | $6,090 | $6,090 | $3,820 | $3,820 | $600 | $600 |
| Five buildings | $74,005 | $50,440 | $67,465 | $43,895 | $53,840 (7) | $34,450 (5) |
| Eight buildings | $96,235 | $69,765 | $85,170 | $62,500 | $64,110 (3) | $44,440 (1) |
| Eight, owes $6,000 at most | $93,670 | $69,995 | $79,755 | $59,295 | $60,865 | $41,000 |
| Eight, slow | $92,485 | $66,700 (11) | $81,550 | $59,005 | $61,660 (4) | $41,340 (1) |
| Eight, very slow | $83,795 | $60,340 | $72,525 | $53,020 | $56,470 (5) | $36,170 (2) |
| Ten buildings | $85,280 | $99,810 | $63,455 | $71,210 | $43,500 | $50,675 |
| Full street | $71,090 | $99,990 | $49,790 | $80,295 | $27,735 | $51,655 |
| Full street, no drive-in | $76,660 | $98,650 | $59,955 | $77,130 | $34,740 (11) | $50,185 (10) |
| Full street, slow | $61,150 | $82,200 | $42,610 | $58,645 | $22,980 (11) | $40,925 (10) |
| Full street, very slow | $41,800 | $42,955 | $25,740 | $29,190 | $14,310 (4) | $19,180 (11) |
| Full street, in another order | $65,875 | $99,990 | $49,645 | $83,675 | $27,800 (8) | $56,060 |
| The same, slow | $57,430 | $78,745 | $42,290 | $58,225 | $21,555 (8) | $40,960 |

A number in brackets is how many games stayed open, where it was not all 12. "Slow" stands about for a third of the time, and "very slow" for more than half of it.

A search that changes a plan a little at a time, some 300 times over, and keeps what does better, was then run on the new rules. On normal its best full street was worth about $105,000 before the till's limit, its best ten buildings $90,000, its best eight $69,000 and its best six $65,000. On easy its best full street was worth about $122,000 and its best eight $74,000; on hard, $72,000 and $47,000. The best full street had all six kinds in it, and was worth less with any one of them swapped for another. The same plan played by a slow player was worth $84,000.

What is still open:

- On normal, a plan found by that search and played without a pause reaches the till's limit of $99,990. On easy a good full street reaches it too.
- A very slow player still does better with eight buildings than with twelve.
- Pulling the town down in its last weeks saves the last season's upkeep, about $1,500. It costs the FULL STREET and EVERY KIND badges.
- On hard, a loan of $8,000 in the first year closes nearly every town.

## What is not here yet

- Night and day, houses and residents, the rival town, the flood and the famous visitor from the brief. The first cartridge has enough to do.
- The keeper walking across the road: on the cartridge he is on one side and then the other.
- Finished pictures. The buildings are first drafts.
