# Junction, a brief

A management game for the Atari 2600. You run a small railway: buy engines, choose what each train carries and where, and keep the line paying. It was called "Branch Line" until 2026-12-12.

**Status, 2026-12-12:** a whole game on a cartridge, in an early build (`make run`), with a [manual](MANUAL.md). The rules are in [`docs/01-spec.md`](docs/01-spec.md), and differ from this brief in places: one station a track, all tracks meeting at a junction, and a stationmaster who walks. The numbers have been tuned with code players only.

The series rules are in [`../../docs/decisions.md`](../../docs/decisions.md). What follows is the first proposal, kept as it was written.

## The game

The screen shows four tracks, one above the other, each running between two or three stations. A station makes some goods and wants others: a mine has coal and wants timber, a port wants coal and has mail, a town wants everything and has passengers.

You start with one track, one engine and a loan.

| The player does | What it costs or earns |
| --- | --- |
| Buys an engine and puts it on a track | Money down, then coal and upkeep every month |
| Sets what a train loads at each station | A full train to a station that wants the load pays best |
| Opens the next track | A large sum, and a new pair of stations |
| Repairs engines and track | Skipped repairs lead to breakdowns that block a track |

Prices move. A station sent the same goods again and again pays less for them each time, so one good route does not win the game. Seasons matter: harvest in autumn, coal in winter, passengers in summer.

Events: a washout closes a track, a mine runs dry, a strike, a new factory.

The game ends when the money and credit run out, or after a fixed number of years with a score for what the railway is worth.

## The picture

Each track is one band of the screen. A train is a sprite running along its band, and the stations are fixed shapes at the ends and middle. The 2600 can reuse its two sprites in every band, so four tracks can each show a train without flicker. Two trains on one track is the hard case and may be ruled out.

A track could be longer than the screen and scroll. That is not decided.

## Memory

Four tracks, up to twelve stations with stock levels and prices, and four to six trains. This fits a Superchip.

## Open questions

1. Whether the player lays track on a map, or only opens tracks that are already planned. Laying track freely needs a map the cartridge cannot hold or show.
2. Whether tracks join, so goods can change trains.
3. What period it is set in.
