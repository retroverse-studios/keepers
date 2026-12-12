# Roadside, a brief

A management game for the Atari 2600. You build a town along one highway: a gas station, a diner, a motel, a drive-in. Passing cars stop if the town gives them a reason. "Roadside" is a working title.

**Status, 2026-12-13:** a whole game on a cartridge, in an early build. The rules are in Python and tuned with code players ([`docs/01-spec.md`](docs/01-spec.md)), and the [manual](MANUAL.md) says how it plays. Where this brief and the rules differ, the rules are the later word: the town is one screen of twelve lots and does not scroll, it is 1950 to 1959, and the bypass opens in 1957 and is the lean years, not the ending.

The series rules are in [`../../docs/decisions.md`](../../docs/decisions.md). Everything here is a proposal.

## The game

It is a city builder with the city laid out in a line. The highway runs across the screen. There are lots on both sides of it, about 24 in all, and the view scrolls left and right along the road.

You start with one gas station and a loan.

| The player does | What it costs or earns |
| --- | --- |
| Buys a lot and builds on it | Money down, then upkeep each month |
| Chooses what to build: fuel, food, beds, fun, houses, a sign | Each serves a different need of the people passing |
| Pulls down or improves a building | A better diner holds more customers |

Cars drive through all day. Each has needs: fuel, a meal, a bed at night, something to do. A car stops where its need is met, and stops longer if the next need is met close by. A diner beside a motel does better than either alone. Houses supply the workers that businesses need, and residents become customers too.

Traffic changes with the hour and the season. Trucks at night, families in summer.

Events: a bypass is planned and must be fought or survived, a flood, a famous visitor, a rival town down the road.

The game ends when the money runs out, or after a fixed number of years with a score for the town's size and wealth.

## The picture

Three bands: the lots on the far side, the road with its cars, and the lots on the near side. Buildings are drawn six to a band with the 48-dot method, sharp and in one colour per band. Cars are sprites on the road band. At night the colours change and the signs light.

Scrolling a 48-dot strip smoothly is the hard part. It may have to move a whole lot at a time.

## Memory

24 lots at two or three bytes each, plus cars and accounts. This fits a Superchip.

## Open questions

1. Whether the road scrolls or the town is only as wide as one screen.
2. What period it is set in. The American highway of the 1950s is the obvious one.
3. Whether the bypass is the ending, as the 1983 crash is for the arcade.
