# Roadside: the rules

The rules of the fourth Keepers game, as they stand in `sims/road_model.py`. That file is the authority: where this page and the file differ, the file is right.

```
make test       ten checks on the rules
make play       play it in a terminal
make balance    how sixteen kinds of code player get on
make run        the cartridge, in Stella
make compare    the cartridge beside the Python rules, tick by tick
```

**Status, 2026-12-13:** a whole game on a cartridge, `src/road.asm`, in an early build, held to this file's rules. The rules were written and tuned with code players only. Every number here is a starting point.

## The idea

It is spring 1950. You own a gas station on a two-lane highway, and a loan. People are driving further every year, and a car that turns off the road wants something: fuel, a meal, a bed, a repair, something to take home, something to do.

A car waits at the door for four seconds. You are one person with one pair of legs, on one side of the road at a time. So you build, and then you hire, and the wages have to be found every season.

The road gets busier until 1956. In 1955 the state announces a bypass, and in 1957 it opens and takes most of the traffic. A town that has paid for its sign on the new road keeps about half.

Three things in the brief are settled here, and are open to change: the town is one screen wide and does not scroll; it is the American highway of the 1950s; and the bypass is the lean years, not the ending.

## Time

A tick is four frames, 15 ticks a second. A week is 64 ticks, a season is 13 weeks (about 55 seconds), and the game is 40 seasons, about 37 minutes. Time stops while a page is open.

## The town

Twelve lots: six on the far side of the road and six on the near side. The game starts with a gas station on the third near lot. A lot holds one building.

| Building | Out | Cost | A car pays | Stock | Restock, a car | A hand, a season | Upkeep, a season |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Gas station | 1950 | $1,500 | $40 | 12 | $10 | $150 | $100 |
| Diner | 1950 | $2,500 | $70 | 10 | $30 | $200 | $100 |
| Motel | 1950 | $4,000 | $120 | 8 | $50 | $250 | $150 |
| Garage | 1951 | $3,500 | $180 | 6 | $80 | $300 | $150 |
| Curios | 1951 | $2,000 | $50 | 12 | $20 | $150 | $100 |
| Drive-in | 1953 | $7,000 | $100 | 16 | $50 | $350 | $300 |

A building can be pulled down for half its cost, if no car is at its door and it is not the last one.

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

**Hands.** A hired hand serves the car at his own lot 10 ticks after it pulls in. He does not restock: that is still your walk. His wages are paid every season, cars or no cars.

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
- **The exit sign.** $4,000, on sale from 1955 when the bypass is announced. It does nothing until 1957.
- **Holiday weeks.** About one week in twenty has twice the traffic.

## Money

You start with $1,500 and a debt of $3,000. The bank lends up to $12,000. Each season it takes its rates ($450 in 1950, rising to $950), the hands' wages, upkeep, and interest of about 3% of the debt. What the till cannot pay goes on the debt. If the debt is over the limit at the end of a season, the bank closes the town.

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

## Levels

| | Start cash | Credit | The road |
| --- | --- | --- | --- |
| Easy | $2,500 | $12,000 | The bypass leaves 7, 6, 6; with the sign 12, 11, 11 |
| Normal | $1,500 | $12,000 | As in the table under The road |
| Hard | $1,500 | $10,000 | A tenth quieter all through; the bypass leaves 4, 4, 3; with the sign 8, 8, 7 |

## How the code players do

`make balance`, 8 games each, normal level, 2026-12-13. Worth is the middle game's.

| Player | Still open in 1960 | Worth |
| --- | --- | --- |
| Does nothing | 0 of 8, gone by 1953 | |
| One gas station | 8 | $5,540 |
| Three buildings, no hands | 8 | $8,800 |
| Six buildings, no hands | 7 | $7,420 |
| Six buildings, hands | 8 | $77,030 |
| Nine buildings, hands | 8 | $82,240 |
| All twelve, stops building in 1955 | 8 | $63,610 |
| The same, lets the hands go in 1957 | 8 | $42,280 |
| The same, no exit sign | 8 | $29,740 |
| The same, no billboards or exit sign | 8 | $29,520 |
| Never stops building | 0, gone in 1950 | |
| Borrows nothing more | 8 | $28,440 |
| All gas stations | 0, gone by 1952 | |

What this shows, and what it does not:

- Doing nothing loses. One gas station gets by and no more.
- One person cannot work six lots: the hands are what make a town.
- The exit sign is worth about $34,000 to a full town.
- Nine buildings do better than twelve. That may be right (a town can be overbuilt) or it may be the code player's fixed building order. It needs a person's play to tell.
- With an exit sign, a full town about breaks even after the bypass. Without one it loses money each season but is not closed on the normal level. The lean years may be too kind.
- The careful player never loses on the normal level. A person will be slower than the code, so this is left alone until someone plays.

## What is not here yet

- Night and day, houses and residents, the rival town, the flood and the famous visitor from the brief. The first cartridge has enough to do.
- The keeper walking across the road: on the cartridge he is on one side and then the other.
- Finished pictures. The buildings are first drafts.
