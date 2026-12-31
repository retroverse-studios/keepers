# ISLAND
### Keepers, game 5 · Game Program Instructions · RetroVerse Studios · For the Atari 2600

![The island: five rows of squares with farms, houses and boats, the governor on a path and a rain cloud crossing](../../site/island/pictures/island.png)

*Feed them, house them, and mend what the storm leaves.*

---

<!-- The history section below was written from general knowledge, not from looked-up sources. -->

## THE STORY

It is the spring of 1720. A trading company has put sixteen settlers ashore on a small island and made you their governor. You have a farm, a block of houses and a debt of $3,000 to the Company.

The settlers pay a tax, and the Company takes its due every season. More people will come if there is food and a roof for them, and more people pay more tax.

For six years the rain is kind. Then, from 1726 to 1728, the rain fails and the storms come one after another.

Your job is to still be governor on the last day of 1729.

## GETTING STARTED

1. Put the cartridge in and switch on. On a flash cartridge or in an emulator, the file is `island.bin`. It is a 32K cartridge with memory of its own (type 3E) for NTSC consoles.
2. Plug a joystick into the left port.
3. On the title screen, push the stick **up or down** to choose a line and **left or right** to change it:
   - **LEVEL**: easy, normal or hard. SELECT also changes it.
   - **SOUND**: on or off.
4. Press the **fire button** to start.

![The title screen](../../site/island/pictures/title.png)

## THE ISLAND

The island is five rows of six squares. The square at each end of a row is **shore**, drawn as waves when it is empty. The four between are **land**, drawn as grass.

Under each row is a path. You stand on the path just below the square you are at.

The top line shows the season, the year and the cash in the till. The bottom line shows the people, the food in the stores and the people's mood: `P16 F060 M60` is 16 people, 60 food and a mood of 60.

| Stick | What you do |
| --- | --- |
| Left, right, up or down | Walk to the next square |
| Fire, at something broken | Mend it |
| Fire, at a farm, boat or workshop that is ready | Gather what it has made |
| Fire, pressed afresh, where there is no work to do | Open the square's page |

You do one job at a time and cannot stop one once it has begun.

**That is the heart of the game.** What the island makes has to be gathered by hand, and it spoils if it waits. What a storm breaks stays broken until you walk there. You are one governor with one pair of legs.

## READING THE ISLAND

- **The white bar under a square** is what it has made so far: one dot to four. At four dots it is ready to gather.
- **A square that blinks** has been ready for a while and is about to spoil. If it does, what it made is lost and it starts again.
- **A small figure in a square's picture** means a hired hand works there.
- **A heap of rubble** is a building a storm has broken. It makes nothing and houses nobody until it is mended.
- **A cloud on a path** is weather crossing the row above it, from one shore to the other. A blue cloud is rain. A grey one that flickers is a storm.

## WHAT YOU CAN BUILD

| Building | On sale from | Costs | Where | What it does | A hand, a season | Upkeep, a season |
| --- | --- | --- | --- | --- | --- | --- |
| Farm | 1720 | $800 | Land | Makes 20 food | $50 | $50 |
| Boat | 1720 | $600 | Shore | Makes 10 food | $50 | $50 |
| Houses | 1720 | $1,000 | Land | Room for 12 people | | None |
| Workshop | 1721 | $2,500 | Land | Makes $120 | $50 | $100 |
| Sea wall | 1721 | $400 | Shore | Stops a storm | | None |
| Clinic | 1722 | $3,000 | Land | Lifts the mood every week | | $200 |

A farm, boat or workshop is ready about five weeks after it was last gathered, and spoils about two and a half weeks after that.

**Farms** grow nothing in winter, and half as fast in a dry year. Rain passing over a farm brings it on by a quarter of a crop.

**Boats** go out all year, whatever the rain does. A storm that passes over a boat always wrecks it.

## A SQUARE'S PAGE

Press fire afresh at a square with no work waiting, and its page opens. Time stops while a page is open. Up and down choose a line and fire does it.

**At an empty square** the page shows a building you could put there, what it costs, what it makes and what a hand's wages are. Left and right, or NEXT KIND, turn to the next building that is on sale and can stand on that square.

![An empty square's page](../../site/island/pictures/build.png)

| Line | What it does |
| --- | --- |
| BUILD THIS | Builds it, if the till has the money |
| NEXT KIND | The next building for this square |
| SEE BOOKS | The books |
| BACK TO WORK | Closes the page |

**At a building** the page shows how near it is to ready, out of a hundred, what it makes and a hand's wages.

![A building's page](../../site/island/pictures/square.png)

| Line | What it does |
| --- | --- |
| HIRE A HAND | A hand gathers the moment the building is ready, so nothing spoils there. He is paid a season's wage when you hire him, on the debt if the till is empty, and another at the end of each season you keep him. He does not mend: that is still your walk. You can hire one hand for every eight people. The line becomes LET HAND GO. At houses, a wall or a clinic it reads NO HANDS |
| SELL | Pulls the building down for half what it cost, or for nothing if it is broken |
| SEE BOOKS | The books |
| BACK TO WORK | Closes the page |

## THE BOOKS

![The books](../../site/island/pictures/books.png)

The books show the cash, the debt, what this season will cost, the tax that will come in at the season's end, the hands you could still hire, and what the island is worth.

Under the menu is the rate of tax you have chosen. **A new rate starts with the next season**, so a line under it says when: TAX HIGH $50, FROM SUMMER. If there is no such line, the rate is the one the people live under now.

| Line | What it does |
| --- | --- |
| BORROW $500 | Up to the credit limit |
| REPAY $500 | |
| TAX | Each press moves to the next rate: none, low, fair, high, and round again. You can change your mind until the season ends |
| GO BACK | Back to the square's page |
| RESIGN | Gives up the post and ends the game. Choose it twice: the first time the line turns orange |

## WEATHER

There is one cloud at a time. It comes in from either shore and crosses one row, a square at a time. Any row is as likely as another. A short note sounds when one arrives.

- **Rain** helps the farms it passes over and does nothing else.
- **A storm** breaks what it passes over: a boat always, anything else about three times in eight. A broken farm, boat or workshop also loses what it had made.
- **A sea wall** on the shore where the storm comes in stops it there, and saves the row. The wall is broken, and stops nothing more until you mend it. A wall at one end of a row does nothing about a storm from the other end.

Mending takes a second and a half and costs a quarter of what the building cost. If the till is empty it goes on the debt.

Storms are most likely in autumn and winter. In the bad years there are two to three times as many.

## THE PEOPLE

Once a week:

- The people eat a quarter of their number in food: 16 people eat 4. The stores hold 400.
- If the stores run short, the mood falls by 4 and one person leaves the island. A low falling note sounds.
- If there are more people than room, the mood falls. There is room for 12 in the camp, and 12 more in each block of houses that is standing.
- When the people are fed and there is room, another may arrive, as long as the mood is 40 or more.

**The mood** runs from 0 to 99 and starts at 60. It rises by 1 in a week when all are fed and housed, and by 1 more if the island has a clinic. The tax moves it too, every week of the season it is charged in:

| Tax | A head, a season | Mood each week |
| --- | --- | --- |
| None | $0 | +2 |
| Low | $30 | +1 |
| Fair | $40 | 0 |
| High | $50 | −2 |

Under a mood of 25 the hired hands stop work. **At 0 the people send you home, and the game is over.**

## MONEY

At the end of each season the tax comes in, at the rate the people have lived under since the season began, and then the costs go out:

- the Company's due, $200 a season in 1720, rising to $600 by 1724 (on the hard level, $300 rising to $700);
- the wages of each hand (his first was paid when you hired him);
- the upkeep of each building that has any, broken or not;
- interest of about 3% on the debt.

What the till cannot pay goes on the debt. **If the debt is then over the credit limit, the Company recalls you.**

Buildings must be paid for from the till, so to build on credit you borrow first.

| Level | Cash at the start | Credit limit | The bad years |
| --- | --- | --- | --- |
| Easy | $2,500 | $12,000 | Farms at three-quarters for two years and half for one; twice the storms |
| Normal | $1,500 | $12,000 | Farms at half for three years; two and a half to three times the storms |
| Hard | $1,000 | $8,000 | Farms slow from 1725, and at a quarter in 1727; three times the storms and more |

## THE END

The game ends when the Company recalls you, when the people send you home, when you resign, or when 1729 is out.

![The end screen](../../site/island/pictures/end.png)

| Still governor, and | Rank |
| --- | --- |
| owing more than the till holds | IN THE RED |
| fewer than 30 people | OUTPOST |
| 30 people or more | VILLAGE |
| 50 people or more, and an island worth $15,000 | TOWN |
| 75 people or more, and an island worth $30,000 | FREE PORT |

A rank needs both the people and the worth. Eighty people on an island worth $10,000 is a VILLAGE. What the island is worth is on the books: the cash, less the debt, plus half the cost of every building that is not broken.

A governor the Company recalled is ranked RECALLED, and one the people removed SENT HOME.

| Badge | For |
| --- | --- |
| DEBT FREE | Nothing owed at the end |
| NEVER HUNGRY | The stores never ran short |
| CONTENT | A mood of 75 or more at the end |
| EVERY KIND | One of each of the six buildings, standing |

A governor who resigned is ranked the same way, on the day, but cannot be FREE PORT: that is kept for ten years served.

Under them is a menu. Push the stick **up or down** to choose, and press **fire**:

| Line | What it does |
| --- | --- |
| REPORT CODE | Shows the report of your island as a square code |
| PLAY AGAIN | Back to the title screen |

## THE REPORT ON YOUR PHONE

Choose REPORT CODE and wait while the code settles: about four seconds after a short game, and up to ten after a long one. Point your phone's camera at it and open the address it finds. Fire goes back to the end screen, and you can look at the code again.

![The code](../../site/island/pictures/code.png)

The code above works. It is from a game a program played.

The report opens as an engraved chart of your island, as it stood on the last day. It has:

- the settlement at the end of each year;
- the people, the food, the mood and the tax, season by season;
- what was gathered, and whether you or the hired hands did it;
- what the storms broke, and what each kind of building gave;
- where the money came from, and where it went;
- what is worth another look;
- the governor's log of the ten years in words.

You can give the island a name, save the report, print it or keep it as a PDF. Saved islands can be sorted and compared.

The code holds the game and nothing about you. The cartridge packs the whole report into the address, after the #, and that part is never sent to the site. A report you save stays in your own browser.

After a long game on a full island, not everything fits. Then some of the detail is left out, and the report says so.

You can look at [eight finished games](https://reports.retroverse.studio/island/samples.html), and read [*Eight Islands*](https://keepers.retroverse.studio/island/eight-islands.html), the strategy guide made from them.

## CONSOLE SWITCHES

- **RESET** goes back to the title screen.
- **SELECT**, on the title screen, changes the level.
- The difficulty and TV-type switches are not used.

## TIPS

1. One farm does not quite feed sixteen people. Build a boat or a second farm in the first season.
2. People are the income. When the bottom line shows as many people as there is room for, build houses.
3. Each block of houses needs about one more farm to feed it.
4. Fill the stores in autumn. The farms give nothing all winter, and the people eat the same.
5. Boats do not care about the rain. Have some before 1726.
6. A boat will be wrecked sooner or later, whichever shore it is on. A wall at the other end of its row protects it from one side only.
7. Hire hands only for squares more than two steps from the middle, and gather the near ones yourself.
8. After a storm, walk its row. Broken houses crowd the people, and a broken farm feeds nobody.
9. Ask for the high tax whenever the mood is 80 or more. If you are slow on your feet, look in the stores first. Without a clinic, a season of it takes 13 to 26 points off the mood, and you cannot stop it before the season ends. Go back to fair, or low, before the mood is under 50.
10. The mood falls fast when people are hungry, and the game ends at 0. A lower tax does not help until the next season. Food does, so gather, and build boats.
11. A clinic lifts the mood by 1 every week. With one, and everybody fed and housed, the high tax takes nothing off the mood. The clinic costs about what it brings in.
12. Go on building in the lean years. It pays, even then.
13. A FREE PORT needs 75 people. Five blocks of houses and the camp hold 72, so build a sixth.

## COMPANIES AND ISLANDS

The island, the Company and the settlers are invented. The arrangement is not.

In the seventeenth and eighteenth centuries a good many small settlements were planted by chartered trading companies: businesses with a licence from a king or a parliament to trade in some part of the world, and often to govern what they held there. The company paid for the ships and the first stores and expected its money back, with more. The governor was its servant. He answered to shareholders at home and lived among settlers who had their own ideas, and he could be dismissed by either.

Such places lived close to the edge. A poor harvest or a ship that did not come could empty the stores in a season, and the hurricane months took boats and roofs in an afternoon.

The game's bad years are 1726 to 1728. The lesson is the one in the other four games: the islands that came through owed least, and had the most put by, when the weather turned.

## AN ISLAND ON THE 2600

The Atari 2600 was built in 1977 to play bat-and-ball and tank games. It has 128 bytes of memory, no picture memory at all, and two sprites. A management game wants many things on screen, pages of numbers and a lot of sums.

**Thirty squares and two sprites.** The console draws the picture a line at a time as the TV's beam crosses the screen. A row of six squares is made from the two sprites, each set to be drawn three times across the line, and each given a new shape in the moment after the beam has drawn one copy and before it reaches the next. That is done five times down the screen.

**The paths.** While a row of squares is being drawn both sprites are busy, so the governor and the cloud cannot be drawn on those lines. They are drawn on the path below, where the same two sprites are free again: one is the governor, the other the cloud.

**The gauges.** The bars under the squares are drawn with the background, which is 40 blocks wide. A square is four blocks, so a gauge has four steps. The console repeats the left half of the background on the right, so the program changes it half-way across each line.

**Words and numbers.** The console has no letters. The two status lines and the pages use a well-known method that draws the two sprites three times each, close together, and changes their shapes as the beam passes, to make a line of twelve characters.

**Memory.** This cartridge brings 4,096 bytes more. Its type, 3E, is one the 2600's own programmers worked out, many years after the console was new. The game itself needs 120 of them, for the thirty squares. The rest are for the report: the notes it takes as you play, and the code.

**Sums.** The rules are done a slice at a time in the gaps before and after each picture: the governor, then one row of the island, then the weather and the week, then the season's account. Each row has its turn once in five steps. The picture never has to wait.

None of these methods is new. They were worked out and written up over many years by the people who program the 2600, then and now, and this cartridge leans on what they published.

## ABOUT THIS CARTRIDGE

Island is the fifth of the Keepers games, six management games for the Atari 2600. In each you keep something going. The series is at [keepers.retroverse.studio](https://keepers.retroverse.studio/).

The series idea and the game ideas are Michael Borck's. The rules, the code, the pictures, the sound, the test tools and this manual were developed with the help of generative AI models, working under his direction. The full account is in [AI-USE.md](https://github.com/retroverse-studios/keepers/blob/main/AI-USE.md).

This is an early build. The numbers were tuned with code players, and will change with play.

The people who know the 2600 are the ones who have programmed it for decades and written down how. Michael is a long-time watcher of that scene who makes things with AI. More of his 2600 work is at [2600.retroverse.studio](https://2600.retroverse.studio/) and [worlds.retroverse.studio](https://worlds.retroverse.studio/), and the method is described in the book [*Design the Game, Direct the AI*](https://michael-borck.github.io/design-the-game-direct-ai/).

Code under the MIT licence. Text © Michael Borck, CC BY-NC 4.0. Atari and Atari 2600 are trademarks of Atari Interactive, Inc. This is an independent project, not made or endorsed by Atari.
