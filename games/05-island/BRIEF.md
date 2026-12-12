# Island, a brief

A management game for the Atari 2600. You govern a colony on a small island, a season at a time: plant, build, feed the people and get through the storms. "Island" is a working title.

**Status, 2026-12-13:** a whole game on a cartridge, in an early build. The rules are in Python and tuned with code players ([`docs/01-spec.md`](docs/01-spec.md)), and the [manual](MANUAL.md) says how it plays. The rules differ from this brief: time runs on its own and the governor walks the island, as in the other Keepers games.

The series rules are in [`../../docs/decisions.md`](../../docs/decisions.md). Everything here is a proposal.

Island games of this kind were made for consoles of the 2600's time. This one takes nothing from any of them: the island, its rules and its events are to be invented here.

## The game

The island is a grid of 30 squares, six across and five down. Each square is land or shore, and can hold one thing.

Play goes in turns. A turn is one season. In a turn the player spends what the colony has, then the season happens and the results are shown.

| The player builds | What it does |
| --- | --- |
| Farm | Feeds people. The harvest depends on the season and the rain |
| Fishing boat | Feeds people from shore squares, and can be lost in a storm |
| Houses | Hold people. Crowded people are unhappy |
| School, clinic | Raise what people can do and how long they live |
| Workshop | Earns money from trade |
| Sea wall, watchtower | Lessen the harm of storms and raids |

The people are counted, not drawn one by one. They grow in number when fed and housed, and grow restless when hungry, crowded or taxed too hard. Restless people stop work, and at worst the governor is removed, which ends the game.

Weather crosses the island as the season plays out: rain helps the farms it touches, a storm wrecks what it passes over.

The game lasts a fixed number of years, with a score for the people's number and wellbeing.

## The picture

Five rows of six squares, each row drawn with the 48-dot method, sharp and in one colour per row. Rain and storm clouds are sprites that drift across between rows. The 48-dot method uses both sprites, so a cloud cannot be drawn on the same line as a row of squares without flicker. This is the hardest picture of the five and the reason this game is last.

## Memory

30 squares at one or two bytes each, plus the people and the stores. This fits a Superchip.

## Open questions

1. Turns, as above, or time that runs on its own.
2. One player, or two islands side by side with two governors.
3. Whether the island's shape is fixed or made new each game.
