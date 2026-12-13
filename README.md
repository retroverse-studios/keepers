# Keepers

Six management games for the Atari 2600. In each one you keep something going: an arcade, a railway, a park, a town, a colony, an airfield. You are a small figure who walks to whatever needs doing, month by month, and tries to keep the place open. Michael chose the series name on 2026-12-12. The game names are working titles.

**[The site](https://keepers.retroverse.studio/)** has a page for each game, and **[Arcade](https://keepers.retroverse.studio/arcade/)**, **[Junction](https://keepers.retroverse.studio/junction/)**, **[Paddock](https://keepers.retroverse.studio/paddock/)**, **[Roadside](https://keepers.retroverse.studio/roadside/)**, **[Island](https://keepers.retroverse.studio/island/)** and **[Airfield](https://keepers.retroverse.studio/airfield/)** can be played there in the browser.

**Status, 2026-12-13:** six briefs. The arcade, first to be built, is a whole game on a cartridge, in an early build: title, shop, rules and sound. The railway, second, is also a whole game on a cartridge, in an early build: title, office, rules and sound. The dinosaur park, third, is a whole game too, and also an early build until other people have played it: title, pages, rules and sound, with numbers tuned by code players and then changed after Michael played it. The railway's numbers have been tuned with code players only. The highway town, fourth, is a whole game on a cartridge, in an early build: title, pages, rules and sound, with numbers tuned by code players only and first-draft pictures. The island, fifth, is a whole game on a cartridge, in an early build: title, pages, rules and sound, with numbers tuned by code players only and first-draft pictures. The airfield, sixth, is a whole game on a cartridge, in an early build: title, pages, rules and sound, with numbers tuned by code players only and first-draft pictures.

| # | Folder | You run | Brief |
| --- | --- | --- | --- |
| 1 | `games/01-arcade` | A video arcade, 1981 to 1983 | [brief](games/01-arcade/BRIEF.md) |
| 2 | `games/02-junction` | A country railway, 1890 to 1899 | [brief](games/02-junction/BRIEF.md), [rules](games/02-junction/docs/01-spec.md), [manual](games/02-junction/MANUAL.md) |
| 3 | `games/03-paddock` | A dinosaur park, 1925 to 1934 | [brief](games/03-paddock/BRIEF.md), [rules](games/03-paddock/docs/01-spec.md), [manual](games/03-paddock/MANUAL.md) |
| 4 | `games/04-roadside` | A highway town, 1950 to 1959 | [brief](games/04-roadside/BRIEF.md), [rules](games/04-roadside/docs/01-spec.md), [manual](games/04-roadside/MANUAL.md) |
| 5 | `games/05-island` | An island colony, 1720 to 1729 | [brief](games/05-island/BRIEF.md), [rules](games/05-island/docs/01-spec.md), [manual](games/05-island/MANUAL.md) |
| 6 | `games/06-airfield` | A country airstrip | [brief](games/06-airfield/BRIEF.md), [rules](games/06-airfield/docs/01-spec.md), [manual](games/06-airfield/MANUAL.md) |

The series exists to show that the 2600 can run this kind of game. The six share code and a way of playing, and no story: each is a game on its own.

None of these is a remake. Each takes a kind of game (city builder, park builder, railway builder) and nothing from any one published game: no names, maps, art or rules.

## The rules for all six

The reasons are in [`docs/decisions.md`](docs/decisions.md).

- One cartridge each, 32K with a Superchip (type F4SC). No ARM chip.
- A small world drawn in horizontal bands, one colour to a band, in fine detail.
- A Python version of each game first. The cartridge is then checked against it.
- Shared code lives in [`shared/`](shared/README.md), and is moved there only once a second game needs it.

## Who made this, and how

The series idea and the game ideas are Michael Borck's. The specs, the code, the sound, the tests and the site are made with the help of generative AI models, working under his direction. He reviewed, edited and approved the work. [`AI-USE.md`](AI-USE.md) has the full account, with how the work is checked.

## Layout

```
docs/       decisions for the whole series, and later.md, the list of extras
shared/     code that more than one game uses
art/        the site's painting, with how it was made
games/      one folder per game, each with a BRIEF.md
site/       the web site: the series page and a page per game with a browser player
```

`site/player` is the 6502.ts emulator, built from `site/player-src` with `npm install && npm run build`. In `games/01-arcade`, `make site` copies the cartridge file to its page and builds the manual's page from [`MANUAL.md`](games/01-arcade/MANUAL.md). The site is static: `site/` is served as it is, at keepers.retroverse.studio.

Code is under the MIT licence (`LICENSE`). The written text is CC BY-NC 4.0 (`LICENSE-DOCS`).
