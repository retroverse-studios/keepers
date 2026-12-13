# Paddock, a brief

A management game for the Atari 2600. You run a park of living dinosaurs. Visitors pay to see them. The animals must be fed and kept in. "Paddock" is a working title.

**Status, 2026-12-12:** a whole game on a cartridge (`make run`), in an early build until other people have played it, with a [manual](MANUAL.md). The rules are in [`docs/01-spec.md`](docs/01-spec.md), and differ from this brief in places: the keeper walks to feed and mend, the park has one of each kind of animal, and the years are 1925 to 1934. The numbers were tuned with code players, and changed again after Michael played the game.

The series rules are in [`../../docs/decisions.md`](../../docs/decisions.md). What follows is the first proposal, kept as it was written.

Nothing comes from any film, book or published game: the park, its animals' names and its story are to be invented here. Real dinosaur species are free to use.

## The game

The park has five paddocks. Each holds one kind of animal. You start with one paddock, one plant-eater and a loan.

| The player does | What it costs or earns |
| --- | --- |
| Buys an animal for an empty paddock | Big, fierce animals cost most and draw most visitors |
| Sets how much each animal is fed | Feed costs money. A hungry animal tests its fence |
| Builds and mends fences | A stronger fence costs more. Every fence wears |
| Sets the ticket price | A higher price earns more per visitor and draws fewer |

Visitors come for variety and for the fierce animals. An animal that is sick, hungry or hidden pleases nobody.

The drama is the escape. A fence fails, the animal is loose, and the visitors run. The player must act at once: close the park, send the keeper. An escape costs money and the park's name, and a bad one ends the game.

Events: storms that damage fences, sickness, a birth, a newspaper story good or bad.

The game ends when the money runs out or the park is shut down, or after a fixed number of seasons with a score.

## The picture

Each paddock is one band of the screen, with its own colour and one animal drawn as a detailed sprite. The fence is the edge of the band, and it shows its wear. Visitors walk a path down one side. Bands with one large sprite each are what the 2600 draws best, so this may be the best-looking of the five.

## Memory

Five paddocks, each with an animal's kind, hunger, health and fence strength, plus visitors and accounts. This fits a Superchip with room to spare.

## Open questions

1. What the player does during an escape: a short action scene with the keeper, or a choice from a menu.
2. Whether animals in neighbouring paddocks affect each other.
3. How dark it gets. Visitors can be frightened away, or they can be eaten.
