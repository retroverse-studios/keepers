# Keepers

Six management games for the Atari 2600. In each one you keep something going: an arcade, a railway, a park, a town, a colony, an airfield. You are a small figure who walks to whatever needs doing, month by month, and tries to keep the place open. Michael chose the series name on 2026-12-12. The game names are working titles.

**[The site](https://keepers.retroverse.studio/)** has a page for each game, and **[Arcade](https://keepers.retroverse.studio/arcade/)**, **[Junction](https://keepers.retroverse.studio/junction/)**, **[Paddock](https://keepers.retroverse.studio/paddock/)**, **[Roadside](https://keepers.retroverse.studio/roadside/)**, **[Island](https://keepers.retroverse.studio/island/)** and **[Airfield](https://keepers.retroverse.studio/airfield/)** can be played there in the browser.

**Status, 2026-12-13:** all six are whole games on a cartridge, in early builds, each with a title, its pages, rules and sound. They stay early builds until other people have played them.

- Arcade's numbers were tuned again on 2026-12-30, after a program found that buying only the cheapest machine beat every other plan ([what changed](games/01-arcade/docs/02-balance.md)).
- Paddock's numbers were tuned by code players, changed after Michael played it, and changed again on 2026-12-30 so that a full park is the best one ([what changed](games/03-paddock/docs/01-spec.md)).
- Airfield's rules were mended on 2026-12-30, after code players found that a hired hand could be had for nothing ([what changed](games/06-airfield/docs/01-spec.md)). Junction's and Roadside's numbers were changed the same day, so that a full junction and a full street are the best ones ([Junction](games/02-junction/docs/01-spec.md), [Roadside](games/04-roadside/docs/01-spec.md)). Island's have been tuned by code players only.
- Roadside, Island and Airfield have first-draft pictures.

| # | Folder | You run | Brief |
| --- | --- | --- | --- |
| 1 | `games/01-arcade` | A video arcade, 1981 to 1983 | [brief](games/01-arcade/BRIEF.md), [rules](games/01-arcade/docs/01-spec.md), [manual](games/01-arcade/MANUAL.md) |
| 2 | `games/02-junction` | A country railway, 1890 to 1899 | [brief](games/02-junction/BRIEF.md), [rules](games/02-junction/docs/01-spec.md), [manual](games/02-junction/MANUAL.md) |
| 3 | `games/03-paddock` | A dinosaur park, 1925 to 1934 | [brief](games/03-paddock/BRIEF.md), [rules](games/03-paddock/docs/01-spec.md), [manual](games/03-paddock/MANUAL.md) |
| 4 | `games/04-roadside` | A highway town, 1950 to 1959 | [brief](games/04-roadside/BRIEF.md), [rules](games/04-roadside/docs/01-spec.md), [manual](games/04-roadside/MANUAL.md) |
| 5 | `games/05-island` | An island colony, 1720 to 1729 | [brief](games/05-island/BRIEF.md), [rules](games/05-island/docs/01-spec.md), [manual](games/05-island/MANUAL.md) |
| 6 | `games/06-airfield` | A country airstrip, 1946 to 1955 | [brief](games/06-airfield/BRIEF.md), [rules](games/06-airfield/docs/01-spec.md), [manual](games/06-airfield/MANUAL.md) |

The series exists to show that the 2600 can run this kind of game. The six share code and a way of playing, and no story: each is a game on its own.

None of these is a remake. Each takes a kind of game (city builder, park builder, railway builder) and nothing from any one published game: no names, maps, art or rules.

## The rules for all six

The reasons are in [`docs/decisions.md`](docs/decisions.md).

- One cartridge each, 32K, type 3E, with 4K of memory. No ARM chip. They began with a Superchip (type F4SC) and 128 bytes, and moved when they began to make a report of the finished game.
- A small world drawn in horizontal bands, one colour to a band, in fine detail.
- A Python version of each game first. The cartridge is then checked against it.
- Shared code lives in [`shared/`](shared/README.md), and is moved there only once a second game needs it.

## The report of a finished game

Every game ends with a QR code that opens a report of the game on a phone, at [reports.retroverse.studio/arcade](https://reports.retroverse.studio/arcade/), [/junction](https://reports.retroverse.studio/junction/), [/paddock](https://reports.retroverse.studio/paddock/), [/roadside](https://reports.retroverse.studio/roadside/), [/island](https://reports.retroverse.studio/island/) and [/airfield](https://reports.retroverse.studio/airfield/). `tools/report.py` in each game's folder says what the code holds. The pages, and the strategy guides made from eight simulated games each, [*Eight Arcades*](https://keepers.retroverse.studio/arcade/eight-arcades.html), [*Eight Lines*](https://keepers.retroverse.studio/junction/eight-lines.html), [*Eight Parks*](https://keepers.retroverse.studio/paddock/eight-parks.html), [*Eight Towns*](https://keepers.retroverse.studio/roadside/eight-towns.html), [*Eight Islands*](https://keepers.retroverse.studio/island/eight-islands.html) and [*Eight Fields*](https://keepers.retroverse.studio/airfield/eight-fields.html), are made in the [`reports`](https://github.com/retroverse-studios/reports) repo; do not edit the guides' files in `site/` here.

In the browser player no phone is needed. When a game is over, an "Open my report" button appears under the screen. The page takes the console's memory at that moment and lets a second, hidden console go on from there and make the code's letters, so the link is the cartridge's own (`site/player-src/report.js`). `site/<game>/report.json` says where things are in the memory. `make site` makes it anew from the cartridge's symbols. `node test.mjs ../../games/01-arcade 21`, in `site/player-src`, checks the button against a whole game that `tools/compare.py` played.

## Who made this, and how

The series idea and the game ideas are Michael Borck's. The specs, the code, the sound, the tests and the site are made with the help of generative AI models, working under his direction. He reviewed, edited and approved the work. [`AI-USE.md`](AI-USE.md) has the full account, with how the work is checked.

More 2600 games and the tools are at [2600.retroverse.studio](https://2600.retroverse.studio/). The book about working this way is [*Design the Game, Direct the AI*](https://michael-borck.github.io/design-the-game-direct-ai/).

## Layout

```
docs/       decisions for the whole series, and later.md, the list of extras
shared/     code that more than one game uses
art/        the site's painting, with how it was made
games/      one folder per game, each with a BRIEF.md
site/       the web site: the series page and a page per game with a browser player
```

`site/player` is the 6502.ts emulator, built from `site/player-src` with `npm install && npm run build`. In each game's folder, `make site` copies the cartridge file to its page and builds the manual pages from each game's `MANUAL.md`. The site is static: `site/` is served as it is, at keepers.retroverse.studio.

Code is under the MIT licence (`LICENSE`). The written text is CC BY-NC 4.0 (`LICENSE-DOCS`).
