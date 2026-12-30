# JUNCTION
### Keepers, game 2 · Game Program Instructions · RetroVerse Studios · For the Atari 2600

![The junction: four tracks, an engine on each, the stationmaster on the second platform and a washout on the third track](../../site/junction/pictures/floor.png)

*Can your line outlast the slump of '93?*

---

<!-- The history section below was written from general knowledge, not from looked-up sources. -->

## THE STORY

It is the spring of 1890, and you are the stationmaster at a country junction. The company has one track, which runs out to the mine, one small tank engine, and a loan of $3,000.

Three more tracks are surveyed: to the farm, the forest and the port. Each costs money you do not have. The bank will lend it.

For two years trade is good and a growing line pays. Then, in 1893, prices fall, and they stay low for four years. The seasons' bills do not fall with them. A line that borrowed to grow just before the slump is the one that closes.

Your job is to still be running trains on the last day of 1899.

## GETTING STARTED

1. Put the cartridge in and switch on. On a flash cartridge or in an emulator, the file is `line.bin`. It is a 32K cartridge with memory of its own (type 3E) for NTSC consoles.
2. Plug a joystick into the left port.
3. On the title screen, push the stick **up or down** to choose a line and **left or right** to change it:
   - **LEVEL**: easy, normal or hard. SELECT also changes it.
   - **SOUND**: on or off.
4. Press the **fire button** to start.

![The title screen](../../site/junction/pictures/title.png)

## THE JUNCTION

The screen shows four tracks, one above the other. The junction, where you work, is at the left of each track. The far station is at the right. The town stands at the junction.

Along the top are the season, the year and the cash in the till.

| Track | Runs to | Which makes |
| --- | --- | --- |
| 1 | The mine | Coal |
| 2 | The farm | Grain |
| 3 | The forest | Timber |
| 4 | The port | Fish |

The town makes mail. A track you have not opened yet is drawn faintly.

**A train runs out and back by itself. Then it stops.** It stands at its platform, earning nothing, until you walk over and turn it round. That is the heart of the game: one pair of legs and up to four trains.

| Stick | What you do |
| --- | --- |
| Up or down, at the platform end | Walk to the next platform |
| Left or right | Walk along the track |
| Fire, at a platform with a train in | Turn the train round |
| Fire, next to a broken-down engine | Mend it |
| Fire, next to a washout | Mend the track |
| Left, at the platform end | Open the office for that track |

You do one job at a time and cannot stop one once it has begun. A long train takes longer to turn round than a short one.

## A TRAIN'S ROUND

1. You turn the train round. Its wagons are unloaded: each wagon is sold to the town, or kept in the yard if that good is marked KEEP.
2. It loads the good its track is set to send, as many wagons as it can pull, from the yard.
3. It runs out to the far station and sells the load there.
4. It loads what the station makes and comes back.

What a track sends, and what the yard keeps, are standing orders. You set them once in the office and the routine job is one press of the button.

## THE OFFICE

Stand at the left end of a platform and push the stick **left**. Time stops while the office is open. Push **up or down** to choose a line and press **fire** to do it.

![The office for the mine track](../../site/junction/pictures/track.png)

**A track with an engine** shows the engine, its condition, how often it has broken down, what it loads and what the far station pays for a wagon of that load today.

- **CHANGE LOAD** steps through the goods the track can send, and NONE.
- **SERVICE** costs $20 and a little time, and restores the engine's condition.
- **SELL** sells the engine for half its price. The train must be at its platform.
- **THE YARD** opens the yard.

**A track with no engine** shows an engine for sale, its price and how many wagons it pulls. **BUY** buys it. **NEXT** shows the next kind.

**A track not yet opened** shows what it costs to open. Tracks open in order.

### THE YARD

![The yard](../../site/junction/pictures/yard.png)

The yard lists the five goods, how many wagons of each are waiting, and whether what comes in is kept or sold. Choose a good and press fire to change it.

- **SELL**: wagons of this good are sold to the town as they come in.
- **KEEP**: they wait in the yard, up to 12, for a train to take them on to another station. Changing KEEP to SELL sells what is waiting.

The line below shows what the town pays today for the good you have chosen. Mail is always kept: it is the town's own.

### THE BOOKS

![The books](../../site/junction/pictures/books.png)

Cash, debt, the costs due at the season's end, takings this season and last, and what the line is worth. **BORROW** and **REPAY** move $500 at a time. The last line, **SELL LINE**, ends the game: you sell up and take the score card for the line as it stands. It must be chosen twice. The first press of fire turns the line orange, and the second sells. Move the bar away and it is forgotten.

## GOODS AND PRICES

A place buys every good except the one it makes. What a place pays for a wagon in an ordinary season of a good year:

| | Mail | Coal | Grain | Timber | Fish |
| --- | --- | --- | --- | --- | --- |
| The town |  | $80 | $70 | $70 | $100 |
| The mine | $80 |  | $100 | $150 | $90 |
| The farm | $80 | $100 |  | $110 | $80 |
| The forest | $90 | $110 | $130 |  | $100 |
| The port | $100 | $200 | $170 | $150 |  |

Four things move a price.

- **The season.** Coal pays half as much again in winter and less in summer. Mail pays most in summer. Grain is cheap in autumn, when the harvest is in, and dear in spring and winter. Timber pays most in summer. Fish pays a little more in winter.
- **The year.** Every price falls in 1893, is lowest in 1895, and is back by 1899.
- **The glut.** Each wagon you sell to a place lowers its price for that good by a sixteenth. The price recovers a sixteenth a week. Six wagons of coal tipped at the port at once do not earn six times one wagon.
- **The level.** The slump is deeper on hard.

The stations make their goods through the year, and not evenly: most of the farm's grain comes in autumn. A station holds 12 wagons of its good. What is made beyond that is lost, so a station nobody calls at is money left in the field.

## ENGINES

| Engine | For sale from | Price | Wagons | Speed | Coal a trip |
| --- | --- | --- | --- | --- | --- |
| Tank | 1890 | $1,500 | 2 | Fast | $10 |
| Goods | 1890 | $3,000 | 4 | Slow | $20 |
| Heavy | 1894 | $5,000 | 6 | Fast | $40 |

A track holds one engine. Each engine's crew is paid $240 a season.

**Condition** falls with every trip. The office shows it as a number up to 99. Below 50 the engine may break down on the way, and the lower it is the more likely that becomes. A broken-down engine stops where it is. You must walk out along the track to it, and the mending costs $80. An engine that has broken down never comes back quite as good.

Service an engine before it reaches 50 and it will never break down.

## WASHOUTS

Rain can wash out a stretch of track, most often in spring and autumn. A train stops short of a washout and waits. Walk out to it and press fire. Mending it costs $50.

## MONEY

At the end of each season the costs come out of the till:

- the dues on the junction, which rise each year;
- the crews' wages;
- the upkeep of each open track, $120 to $160;
- interest of about 3% on the debt.

What the till cannot pay goes on the debt. **If the debt is then over the credit limit, the line closes.**

Coal, services and repairs are paid as they fall. Engines and tracks must be paid for from the till, so to buy on credit you borrow first.

| Level | Cash at the start | Credit limit | A washout |
| --- | --- | --- | --- |
| Easy | $2,000 | $12,000 | Seldom |
| Normal | $1,000 | $12,000 | Now and then |
| Hard | $1,000 | $10,000 | Often |

Opening the farm track costs $2,000, the forest track $2,700 and the port track $4,000.

## THE END

The game ends when the line closes, when you sell it, or when 1899 is out. The line is worth its cash, less its debt, plus each engine at its resale price and each track at what it cost to open.

| Still running, and worth | Rank |
| --- | --- |
| less than nothing | IN THE RED |
| $0 or more | GETTING BY |
| $10,000 or more | SOUND LINE |
| $25,000 or more | COUNTY PRIDE |
| $40,000 or more | RAILWAY KING |

A line you sold is ranked the same way, by what it was worth on the day, but it cannot be RAILWAY KING: that is kept for a line that ran the ten years.

A line that closed is ranked by its last year: GONE IN 1890 to GONE IN 1899.

| Badge | For |
| --- | --- |
| DEBT FREE | Nothing owed at the end |
| NEVER SHORT | The till paid every season's costs in full |
| FOUR TRACKS | All four tracks open |
| NO BREAKDOWN | No engine ever broke down |

Under them is a menu. Push the stick **up or down** to choose, and press **fire**:

| Line | What it does |
| --- | --- |
| REPORT CODE | Shows the report of your line as a square code |
| PLAY AGAIN | Back to the title screen |

## THE REPORT ON YOUR PHONE

Choose REPORT CODE and wait about four seconds while the code settles. Point your phone's camera at it and open the address it finds. Fire goes back to the end screen, and you can look at the code again.

![The code](../../site/junction/pictures/code.png)

The code above works. It is from a game a program played.

The report opens as the papers of a small railway company, with a map of your line under its name. It has:

- the engine on each track, season by season, over the takings and the bills;
- what was sold where, and what the glut took;
- what each track earned, and what its engine did with its time;
- where the money came from, and where it went;
- what is worth another look;
- a logbook of the ten years in words.

You can give the line a name, save the report, print it or keep it as a PDF. Saved lines can be sorted and compared.

The code holds the game and nothing about you. The cartridge packs the whole report into the address, after the #, and that part is never sent to the site. A report you save stays in your own browser.

After a long game with everything open, not everything fits. Then some of the detail is left out, and the report says what.

You can look at [eight finished games](https://reports.retroverse.studio/junction/samples.html), and read [*Eight Lines*](https://keepers.retroverse.studio/junction/eight-lines.html), the strategy guide made from them.

## CONSOLE SWITCHES

- **RESET** goes back to the title screen.
- **SELECT**, on the title screen, changes the level.
- The difficulty and TV-type switches are not used.

## TIPS

1. One track with a Goods engine gets by, and no more. A junction with all four tracks open and running well is worth about three times as much. Borrow early and open the farm track while prices are good.
2. Watch the loan from the middle of 1892. A line that is near the bank's limit when prices fall is the one that closes.
3. The town pays least for coal, grain and timber. Mark them KEEP and send them on to another station. Sell fish in the town.
4. Coal to the port is the best run on the map: $200 a wagon, more in winter. It needs the mine track and the port track both working.
5. There is not enough mail for four trains. Give each track something different to carry.
6. Watch the glut. A big engine on a short track floods its market. Spread loads across stations.
7. Service at 60, not at 40. A service is $20 at the platform. A breakdown is $80, a long walk, and three other trains standing idle.
8. Go to the nearest job first, a train or a washout. Do not walk back to the platforms to turn a train before you mend what is beside you. Never leave a washout.
9. Send mail to the farm and the forest in summer. Keep the autumn's grain for winter and spring. Coal pays most in winter, but keep it all for the port.
10. Pay the loan down whenever the till can spare it, and stay $2,000 under the bank's limit. In the slump you may still buy what earns, if the loan has room.
11. The Heavy engine comes out in 1894, when prices are poor. On easy and normal, buy one for the forest and one for the port at once. On hard, you can wait a year. Leave Goods engines at the mine and the farm.

## THE SLUMP OF THE 1890s

The game's county is invented, and so is its line. The slump is not.

In 1893 a financial panic began in the United States and spread. Railways were at the centre of it: many had been built on borrowed money, ahead of the traffic that was meant to pay for them. When lenders took fright, large railway companies failed, hundreds of banks closed with them, and trade stayed poor for about four years. Farm prices, already low, fell further.

The companies that came through were, on the whole, the ones that owed least. That is the game's one lesson, and the reason the bank in it is so willing in 1891.

## A RAILWAY ON THE 2600

The Atari 2600 was built in 1977 to play bat-and-ball and tank games. It has 128 bytes of memory, no picture memory at all, and two sprites. A management game wants many moving things, pages of numbers and a lot of sums.

**Four trains and two sprites.** The console draws the picture a line at a time as the TV's beam crosses the screen, and the program can move a sprite between one line and the next. Each track is a band of the screen. The same two sprites are used again in each band: one is the engine, the other is the stationmaster or the washout, whichever is in that band.

**Stations that do not match.** The 2600's background is 20 blocks wide and the right half of the screen repeats or mirrors the left. The junction and the far station are different, so the program changes the background half-way across each line.

**Words and numbers.** The console has no letters. The office pages use a well-known method that draws the two sprites three times each, close together, and changes their shapes as the beam passes, to make a line of twelve characters.

**Memory.** This cartridge brings 4,096 bytes more. Its type, 3E, is one the 2600's own programmers worked out, many years after the console was new. The game itself needs 128 of them, for the trains, the yard, the stations' stock and the 25 gluts. The rest are for the report: the notes it takes as you play, and the code.

**Sums.** The 6507 processor cannot multiply. Every price in the game, for each place, good, season and year, was worked out when the cartridge was built and is looked up in a table. The rules are done a slice at a time in the gaps before and after each picture, so the picture never has to wait for them.

None of these methods is new. They were worked out and written up over many years by the people who program the 2600, then and now, and this cartridge leans on what they published.

## ABOUT THIS CARTRIDGE

Junction is the second of Keepers, six management games for the Atari 2600 from RetroVerse Studios. It is free: the cartridge file and the source are at <https://keepers.retroverse.studio/>.

### HOW THIS GAME WAS MADE

The series idea and the game idea are Michael Borck's. The rules, the code, the sound, the tests and this manual were made with the help of generative AI models, working under his direction. He decides what goes into the game and what is cut.

He is a long-time watcher of the 2600 scene who makes things with AI. He is not an expert programmer of the console; the scene's programmers are.

Michael plays every game in Stella, in the browser, and from a Harmony cartridge on a real Atari 2600, early in the build and again when it is finished. He checks the work by playing it. He does not review the code line by line; automated checks do that job. The rules are written twice, once in Python and once for the cartridge, and a program plays both side by side and stops at the first difference.

Mistakes may remain. If you find one, please [open an issue](https://github.com/retroverse-studios/keepers/issues) or send a pull request.

The full account is in [AI-USE.md](https://github.com/retroverse-studios/keepers/blob/main/AI-USE.md).

### THANKS

To the dasm assembler, the Stella emulator, and 6502.ts by Christian Speckner, which runs the cartridge in the browser. To everyone who has written down how the 2600 works.

Atari and Atari 2600 are trademarks of Atari Interactive, Inc. This is an independent project, not made or endorsed by Atari.
