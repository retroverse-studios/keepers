# How generative AI is used in Keepers

Keepers is made with the help of generative AI models. This page says what they did, what the author did, and how the work is checked.

## What the AI models did

Working under Michael Borck's direction, generative AI models helped with:

- **The briefs and specs.** The six game briefs and the rules of the arcade, the railway, the dinosaur park, the highway town, the island and the airfield, drafted from his ideas and revised with him.
- **The code.** The 6502 assembly of the six cartridges, and the Python versions of their rules.
- **The tests.** The code players, the balance runs, and the tool that runs the cartridge beside the Python version.
- **The art.** The arcade's machines, attendant and children, the railway's engines, stations and stationmaster, the park's six dinosaurs, keeper and visitors, the town's six buildings and cars, the island's buildings, governor and clouds, the airfield's planes, hangars, shed and signs, and the lettering, drawn as small grids in the build tools. The painting at the top of the site was made with a generative image model run on his own machine; `art/README.md` has the prompt and the seed. There is no box art yet.
- **The sound.** The six cartridges' sound effects.
- **The reports and the strategy guides of the six games.** What the QR code holds, the code that makes it on the cartridge, the page it opens, and *Eight Arcades*, *Eight Lines*, *Eight Parks*, *Eight Towns*, *Eight Islands* and *Eight Fields*: the simulated games, the programs that measure them, and the words. Also the "Open my report" button in the browser player.
- **The text and the site.** This file, the README, the manuals and the web pages.

## What Michael did

The series idea and the six game ideas are his. He chose the hardware (a 32K Superchip cartridge and no ARM chip; all six have since moved to a cartridge with more memory, for their reports), chose that the player is a figure who walks the floor, named the series, and decides what goes in and what is cut. The reports by QR code and a strategy guide for each game are his idea. He scanned each game's code with his phone before they were published. He reviewed, edited and approved the briefs, the decisions and the pages.

He is a long-time watcher of the 2600 scene who makes things with AI. He is not an expert programmer of the console.

## The songs

The songs on the games' pages, *Three on a Saturday* for Keepers: Arcade, *Turn Her Round* for Keepers: Junction, *Feed 'Em and Fence 'Em* for Keepers: Paddock, *Four Seconds* for Keepers: Roadside, *Shore to Shore* for Keepers: Island and *Keep the Grass Down* for Keepers: Airfield, are not in the cartridges. Generative AI models wrote their words, each from its game's own documents, and made their music and singing. Michael Borck picked each one by ear from three takes. [How the songs were made](https://third-voice.retroverse.studio/making-of.html) is told in the Third Voice project, which keeps a song for each game.

## The trailers

The trailers at the top of the games' pages, and the one for the whole series on the front page, were made with [Trailerwright](https://github.com/retroverse-studios/trailerwright). The gameplay in them is recorded from the cartridges, played by a program. Generative AI models wrote the narration and made the paintings, the music and the voice. Michael Borck chose the style, watched the first versions of the studio's trailers and asked for changes. He watched the series trailer before it went on the site. [How the trailers are made](https://trailerwright.retroverse.studio/making-trailers.html).

## What AI did not make

- The tools: the dasm assembler, the Stella emulator, and 6502.ts by Christian Speckner, which runs the cartridge in the browser and in the tests.
- The methods. Drawing six sprites in a row, the 48-pixel text line, bank switching and the Superchip were worked out and published by the 2600 scene's programmers over many years. Those people are the experts, and this project leans on what they wrote.
- `shared/frame.inc`, `shared/pos.inc` and `shared/text48.inc` come from The Deep Six, an earlier RetroVerse series made the same way.

## How the work is checked

Michael plays every game in Stella, in the browser, and from a Harmony cartridge on a real Atari 2600, early in the build and again when it is finished. He also has an UnoCart and a Wi-Fi cartridge and will test on those next. He checks the work by playing it. He does not review the code line by line; the automated checks below do that job.

The programs, which each of the six games has in its own folder:

1. `make test` checks the Python rules: ten checks for the arcade and ten each for the railway, the park, the highway town and the island, and fourteen for the airfield, among them that the same seed gives the same game and that the numbers make a game that can be won and lost.
2. `make balance` plays whole games with each of several code players, careful to lazy, and reports how many stay open.
3. `make check` runs the cartridge in an emulator and counts the lines of every frame. An NTSC frame must be 262 lines.
4. `make compare` plays the Python version with a code player that walks, does the jobs and uses the menus. It feeds the same stick pushes and button presses to the cartridge in an emulator, and compares the cartridge's memory with the Python version after every step of the rules. Any difference fails.
5. `site/player-src/test.mjs` plays recorded games again and checks that the browser's "Open my report" button stays away until the game is over, and then gives the same letters as the cartridge's QR code.

The arcade's cartridge has been compared with its Python version over whole games of three years, on all three levels, with about 500 to 650 choices made in the shop in a game and every frame 262 lines. After each game its report was compared too: the letters, the code's message and its squares. `make strange` does the same for made-up games that no one would play, and `make crowd` measures the time left over on the busiest floor there can be.

The railway's cartridge has been compared with its Python version over a whole game of ten years, with about 1,700 choices made in the office, and over the first four years on the easy and hard levels. Its prices, costs and ranks were tuned with code players. On 2026-12-30 they were changed, so that all four tracks are worth opening. Michael played that build and said it is fine. The rank and badges on the railway's end screen are worked out by the cartridge alone and are not part of the comparison; they were checked by eye on two short test games.

The dinosaur park's cartridge has been compared with its Python version over whole games played to their end on its current build, on all three levels and with each of the three answers to the alarm: games of ten years, games the bank closed, and games where the park was sold early, with several hundred choices made on the pages in a game. Its numbers were first tuned with code players only. Michael then played it and found it too tight, and they were retuned with code players. He played it again as it changed, and the later changes were his ideas or answers to what he found: the stalls, the walking animals, the new push for the pen's page, selling the park. Its end screen's rank and badges are worked out by the cartridge alone and are not part of the comparison; the end screens were checked by eye on test copies. Health dashes were later added to each pen's picture at his request, and two whole games and a shorter one were compared again on that build. In all three games the books can sell the place and end the game early; a sale is part of each game's comparison.

The highway town's cartridge has been compared with its Python version over whole games played to their end: ten years on each of the three levels, a game the bank closed, and a town sold early, with about 60 visits to a page in a long game and every frame 262 lines. Its numbers were tuned with code players. On 2026-12-30 its wages and prices were changed, so that a full street is the best town. Michael played that build and said it is fine. Its end screen's rank and badges are worked out by the cartridge alone and are not part of the comparison; one end screen was checked by eye on a test copy.

The island's cartridge has been compared with its Python version over whole games played to their end: ten years on each of the three levels, a game the Company ended for debt, a game the people ended, and a resignation, with about 50 visits to a page in a long game and every frame 262 lines. The pictures and colours were changed after those runs. Its numbers have been tuned with code players only, so expect them to change with play. The hard level and the ranks were then changed, after Michael asked for the formulas to be checked for fairness, and four more whole games were compared: two on the hard level and two where the tax is changed many times, with a shorter comparison on the final build. Its end screen's rank and badges are worked out by the cartridge alone and are not part of the comparison; the new rank rule was checked by eye on two test copies, one each side of a mark.

The airfield's cartridge has been compared with its Python version over whole games played to their end: ten years on each of the three levels, a game the bank closed, and a lease sold early, with about 120 visits to a page in a long game and every frame 262 lines. A small fault on the end screen was fixed after the long runs. Michael then played it and could not tell what a plane wanted or what was in the stores, so signs, a shed and bars for the stores were added to the picture; a whole game and the closed game were compared again on that build. Its numbers have been tuned with code players only, so expect them to change with play. Its end screen's rank and badges are worked out by the cartridge alone and are not part of the comparison; one end screen was checked by eye on a test copy.

These checks show the cartridge follows its rules and keeps time. They cannot show the game is fun. That judgement is the author's.

Mistakes may remain. If you find one, please [open an issue](https://github.com/retroverse-studios/keepers/issues) or send a pull request.

## The project history

Every commit so far was made with AI help and carries a `Co-Authored-By` line. A later commit without one may still have had AI help.

## More

Other RetroVerse 2600 games are at <https://2600.retroverse.studio/> and <https://worlds.retroverse.studio/>. The book *Design the Game, Direct the AI*, at <https://michael-borck.github.io/design-the-game-direct-ai/>, describes this way of working.
