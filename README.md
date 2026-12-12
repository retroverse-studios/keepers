# Keepers

Five management games for the Atari 2600. In each one you keep something going: an arcade, a railway, a park, a town, a colony. You are a small figure who walks to whatever needs doing, month by month, and tries to keep the place open. Michael chose the series name on 2026-12-12. The game names are working titles.

**Status, 2026-12-12:** five briefs. The arcade, first to be built, has its rules written and playable in a terminal. No cartridge code yet.

| # | Folder | You run | Brief |
| --- | --- | --- | --- |
| 1 | `games/01-arcade` | A video arcade, 1981 to 1983 | [brief](games/01-arcade/BRIEF.md) |
| 2 | `games/02-branch-line` | A small railway | [brief](games/02-branch-line/BRIEF.md) |
| 3 | `games/03-paddock` | A dinosaur park | [brief](games/03-paddock/BRIEF.md) |
| 4 | `games/04-roadside` | A town along one highway | [brief](games/04-roadside/BRIEF.md) |
| 5 | `games/05-island` | An island colony | [brief](games/05-island/BRIEF.md) |

The series exists to show that the 2600 can run this kind of game. The five share code and a way of playing, and no story: each is a game on its own.

None of these is a remake. Each takes a kind of game (city builder, park builder, railway builder) and nothing from any one published game: no names, maps, art or rules.

## The rules for all five

The reasons are in [`docs/decisions.md`](docs/decisions.md).

- One cartridge each, 32K with a Superchip (type F4SC). No ARM chip.
- A small world drawn in horizontal bands, one colour to a band, in fine detail.
- A Python version of each game first. The cartridge is then checked against it.
- Shared code lives in [`shared/`](shared/README.md), and is moved there only once a second game needs it.

## Layout

```
docs/       decisions for the whole series
shared/     code that more than one game uses
games/      one folder per game, each with a BRIEF.md
```
