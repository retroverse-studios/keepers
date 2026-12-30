# ARCADE
### Keepers, game 1 · Game Program Instructions · RetroVerse Studios · For the Atari 2600

![The arcade floor: three machines, a child at one of them and the attendant in the aisle](../../site/arcade/pictures/floor.png)

*Can you survive the crash of '83?*

---

## THE STORY

It is January 1981, and you have signed the lease on an empty room. You have a few thousand dollars, a loan of $3,000 and no machines.

The next two years are the best the business will ever see. Children come in with pockets full of quarters, and every few months a new machine comes out that they all want to play. Then, in 1983, they stop coming. Not all at once: a few less each month, until the room that was full in the summer of 1982 has three children in it on a Saturday.

Your job is to still be open on the last day of December 1983.

## GETTING STARTED

1. Put the cartridge in and switch on. On a flash cartridge or in an emulator, the file is `arcade.bin`. It is a 32K cartridge with memory of its own (type 3E) for NTSC consoles.
2. Plug a joystick into the left port.
3. On the title screen, push the stick **up or down** to choose a line and **left or right** to change it:
   - **LEVEL**: easy, normal or hard. SELECT also changes it.
   - **SOUND**: on or off.
4. Press the **fire button** to open the doors.

![The title screen](../../site/arcade/pictures/title.png)

## THE FLOOR

The room has three rows of six places for machines. Under each row is an aisle, and you are the attendant who walks it. The strip along the top shows the month, the year and the cash in the till.

| Stick | What you do |
| --- | --- |
| Left, right | Walk along the aisle |
| Up, down, at either end of an aisle | Go to the next aisle |
| Fire, under a machine | Empty its coin box into the till. If it is broken, fix it instead |
| Down, under a place | Open the shop, or maintenance if a machine stands there |

You can do one thing at a time. Walking takes time, emptying a box takes a moment, and a repair takes about a second and a half and cannot be stopped.

**Children** come in, look for a machine, walk to it and play. Each has three to seven quarters. A child with nowhere to play waits a few seconds and then leaves, and if it leaves with most of its money unspent, your arcade's name suffers.

**A machine that blinks** is broken and earns nothing. Walk under it and press fire. A repair costs $30.

**A machine that flashes a coin sign** has a full coin box. It holds 32 coins. No child will play it until you empty it, and the money counts for nothing until it is in the till.

**The troublemaker** comes in now and then and kicks a machine. It wears the machine badly and keeps players off it. Stand under that machine and he leaves.

## THE SHOP

Stand under an **empty place** and pull the stick down. The clock stops while the shop is open.

![The shop](../../site/arcade/pictures/shop.png)

The shop shows one machine from the catalogue: its picture, its name, what it costs, its **pull**, and how many of that kind you already own. Push the stick **left or right** to turn the pages. Only machines that have come out are in the catalogue.

| Line | What it does |
| --- | --- |
| BUY THIS ONE | Buys the machine for the place you are standing under |
| NEXT MACHINE | Turns the page |
| BORROW $500 | Adds $500 to the till and to the loan |
| SEE BOOKS | Opens the books |
| BACK TO WORK | Closes the shop |

**Pull** is the number that matters. It is how strongly a machine draws the crowd. A child choosing where to play picks by pull. And the strong machines, those with a pull above 3, are what bring children in at all.

## MAINTENANCE

Stand under **a machine** and pull the stick down.

![Maintenance](../../site/arcade/pictures/maintenance.png)

| It shows | What it means |
| --- | --- |
| COINS | The money in its coin box |
| PULL | Its pull this month |
| COND | Its condition, from 99 (new) down. The lower it is, the sooner it breaks |
| FIXES | How many times it has been repaired |

| Line | What it does |
| --- | --- |
| SELL | Sells the machine for the price shown. The coins in its box come with it |
| PLAY FOR 25C / 50C | Changes the price of a play |
| EMPTY BOX, or FIX IT $30 | The attendant does the job, in the same time as fire on the floor |
| SEE BOOKS | Opens the books |
| BACK TO WORK | Closes the screen |

You cannot sell a machine or change its price while a child is playing it or walking to it.

## THE BOOKS

![The books](../../site/arcade/pictures/books.png)

| Line | What it means |
| --- | --- |
| CASH | The money in the till |
| DEBT | What you owe |
| RENT | This month's rent |
| TAKEN | The takings so far this month |
| LAST | The takings last month |
| WORTH | The cash, less the debt, plus every machine at its second-hand price |

BORROW $500 and REPAY $500 are here. You can borrow up to a limit of $8,000.

The last line, **SELL ARCADE**, ends the game: you sell up and take the score card for the place as it stands. It must be chosen twice. The first press of fire turns the line orange, and the second sells. Move the bar away and it is forgotten.

## MONEY

At the end of every month the costs come out of the till:

- **Rent.** It goes up every January.
- **Power.** $20 for each machine on the floor.
- **Interest.** About 1.5% of the loan.

If the till cannot pay, the rest is added to the loan. **If the loan passes $8,000, the bank closes you.**

| | Easy | Normal | Hard |
| --- | --- | --- | --- |
| Cash at the start | $4,500 | $3,500 | $3,000 |
| Rent in 1981 | $300 | $300 | $350 |
| Rent in 1982 | $480 | $500 | $590 |
| Rent in 1983 | $680 | $720 | $840 |
| Troublemakers | few | some | many |

Every game starts with a loan of $3,000.

## THE MACHINES

Each machine is shown with its pull and its price in the shop, when it comes out (January 1981 for the two that are older) and later on.

| Machine | Comes out | When it comes out | Jan 1982 | Jan 1983 | Dec 1983 | Wears |
| --- | --- | --- | --- | --- | --- | --- |
| Silverball | before 1981 | 4 / $400 | 4 / $400 | 3 / $300 | 3 / $300 | a little faster |
| Rock Storm | before 1981 | 5 / $520 | 3 / $320 | 1 / $100 | 1 / $100 | normal |
| Maze Mouse | Jan 1981 | 9 / $1,100 | 6 / $720 | 3 / $360 | 1 / $120 | normal |
| Dusk Rally | Jun 1981 | 9 / $1,100 | 7 / $840 | 3 / $360 | 1 / $120 | normal |
| Girder Gus | Oct 1981 | 10 / $1,400 | 9 / $1,260 | 5 / $700 | 1 / $140 | normal |
| Bug Garden | Mar 1982 | 9 / $1,300 | not out | 6 / $860 | 3 / $420 | normal |
| Star Picket | Sep 1982 | 10 / $1,500 | not out | 8 / $1,200 | 4 / $600 | normal |
| Laser Lanes | Jun 1983 | 12 / $2,500 | not out | not out | 8 / $1,660 | fast |

**Pull fades.** From the month a machine comes out, its pull falls in a straight line, whoever owns it. A machine bought late is no fresher than one bought on the first day.

**Price follows pull.** A machine at half its first pull costs half its first price. It sells back for half of what it would cost to buy that month, and a broken one for half of that.

**Repairs age a machine.** Each of the first three repairs brings it back a little worse than the one before. A machine on its third repair breaks about twice as often as one on its first.

**Where a machine stands does not matter.** A machine by the door draws no more than one in the corner, and two of the same kind draw the same as two different ones. The one thing that does matter: an aisle holds three children. Six machines in one row can never all be busy.

**25c or 50c.** At 50c a machine takes twice the money a play, but children count it as weaker by 4 pull, both when they choose where to play and when they decide whether to come in. A child with one quarter left cannot play it.

## THE CROWD

How many children come in depends on four things:

- **The month.** The crowd grows through 1981, is at its height in the middle of 1982, and falls all through 1983 to about a tenth of what it was.
- **The day.** Twice as many come at weekends.
- **Your name.** It rises when children leave with their money spent and falls when they leave with it unspent, or when a troublemaker is left alone. A good name brings half as many again; a bad one, half as many.
- **Your floor.** Take each working machine's pull above 3, less 4 if it is at 50c, and add them up. A machine at pull 9 counts 6, and one at 3 or less counts nothing. A total of 28 brings the full crowd, about five new machines, and more than that brings no more.

## THE END

The game ends when the bank closes you, when you sell the arcade, or on the last day of December 1983. The end screen shows how many months you lasted, what the place is worth, and a rank.

| Still open, and worth | Rank |
| --- | --- |
| Less than nothing | IN THE RED |
| $0 or more | GETTING BY |
| $2,500 or more | SOLID TRADE |
| $5,000 or more | LOCAL LEGEND |
| $8,000 or more | ARCADE KING |

An arcade you sold is ranked the same way, by what it was worth on the day, but it cannot be ARCADE KING: that is kept for one that stayed open the three years.

An arcade that closed is GONE IN 1981, 1982 or 1983.

There are four badges:

| Badge | For |
| --- | --- |
| DEBT FREE | Owing nothing at the end |
| NEVER SHORT | Paying every month's costs from the till, in full |
| GOOD NAME | Ending with the best name in town |
| EVERY KIND | Having bought all eight kinds of machine at least once |

Under them is a menu. Push the stick **up or down** to choose, and press **fire**:

| Line | What it does |
| --- | --- |
| REPORT CODE | Shows the report of your arcade as a square code |
| PLAY AGAIN | Back to the title screen |

## THE REPORT ON YOUR PHONE

![The end screen, with its menu](../../site/arcade/pictures/end.png)

Choose REPORT CODE and wait about four seconds while the code settles. Point your phone's camera at it and open the address it finds. Fire goes back to the end screen, and you can look at the code again.

![The code](../../site/arcade/pictures/code.png)

The code above works. It is from a game a program played.

The report is laid out as a trade paper for arcade owners. It has:

- the takings of every month, against the rent, the power and the interest;
- the crowd, and how much of it your machines could draw;
- the till and the loan;
- every machine you bought, with what it cost, what it took and what it made;
- what is worth another look.

You can give the arcade a name, save the report, print it or keep it as a PDF. Saved arcades can be sorted and compared.

The code holds the game and nothing about you. The cartridge packs the whole report into the address, after the #, and that part is never sent to the site. A report you save stays in your own browser.

After a long game with many machines, not everything fits. Then the till and the loan are shown twice a year, and repairs and prices are left out. If it is still too much, the first machines you sold are only added up. The report says so when that happens.

You can look at [eight finished games](https://reports.retroverse.studio/arcade/samples.html), and read [*Eight Arcades*](https://keepers.retroverse.studio/arcade/eight-arcades.html), the strategy guide made from them.

## CONSOLE SWITCHES

| Switch | What it does |
| --- | --- |
| GAME RESET | Back to the title screen, at any time on the floor |
| GAME SELECT | On the title screen, changes the level |
| Difficulty, TV type | Not used |

## TIPS

- **Borrow early.** A machine earns far more than the 1.5% a month its loan costs. An empty room earns nothing and the rent is due anyway.
- **Buy a hit first.** In January 1981 a Maze Mouse brings in six times as many children as a Silverball, for less than three times the price.
- **Then fill up with old ones.** A Silverball brings hardly anyone in, but children who are there will play it, and that keeps them from leaving. Nine children can be inside at once, so have at least ten machines.
- **Swap weak for strong.** When a new kind comes out, sell the weakest machine and put the new one in its place. A machine that has dropped to pull 3 brings nobody, so that is the time to let it go.
- **Spread your machines over the rows.** Three to a row is the most that can be busy at once.
- **Empty boxes before they fill,** and before the weekend more than after it. A full box on a Saturday is the dearest mistake in the game.
- **Fix it first.** A broken machine earns nothing, and a child who finds nowhere to play takes your good name out of the door.
- **Save 50c for your strongest machines.** At pull 9 or more a machine will stand it. A weak one will stand empty.
- **Go on repairing.** A machine that has been repaired breaks more often, but a repair costs $30 and a new machine many times that. Sell a machine for its pull, not for its repairs.
- **Sell on the way down.** A machine's price falls with its pull, so sell it while somebody would still want it.
- **Keep cash for January.** The rent jumps at the start of 1982 and again in 1983.
- **Do not buy late in 1983.** The newest machine has the strongest pull and the highest price, and it wears three times as fast. By the time it comes out, there is hardly a crowd left to pay for it.
- **Pay the loan down in 1982,** while the till is full. Interest is small, but in 1983 the bank's limit is what closes you.

---

## THE CRASH OF '83

The game's three years are real ones.

At the start of the 1980s, coin-operated video games were everywhere in North America: in arcades, and also in cafes, shops and laundrettes. Takings grew year on year and are usually said to have peaked around 1982. Then they fell, fast. Too many arcades had opened, too many machines were alike, and the novelty that had filled the rooms wore off. Many arcades closed over the next two years.

The home side of the business fell at the same time, and that part is the one most often called "the video game crash of 1983". Shops were flooded with consoles and with more cartridges than anyone could sell, many of them poor, and prices collapsed. Atari, the company that made the console this game runs on, lost a great deal of money and was split up and sold in 1984.

This game is not a history. The machines and their names are invented, the numbers are tuned to make a game, and nobody's real arcade is in it. What it takes from history is the shape of those years: a boom, a peak and a slide, with the rent still due.

## A MANAGEMENT GAME ON THE 2600

The Atari 2600 came out in 1977. It was designed to play games like the ones in the arcades of the mid 1970s: two bats and a ball, two tanks and their shells.

- **It has 128 bytes of memory.** That is 128 numbers from 0 to 255, for everything the game must remember. This cartridge brings 4,096 more. Its type, 3E, is one the 2600's own programmers worked out, many years after the console was new. The game itself needs 128 of them. The rest are for the report: the notes it takes as you play, and the code.
- **It has no screen memory.** The program does not draw a picture and leave it there. It tells the video chip what to show on each line of the television, as the line is being drawn, sixty times a second.
- **It can show two sprites,** two shots and a ball on a line, and a blocky background. Anything more is a trick of timing.

Games where you run something, such as a city, a park or a railway, became popular on home computers later in the 1980s. Those computers had hundreds of times the memory and a screen they could draw on and leave.

So this cartridge has to cheat a little, the way 2600 games always have:

- **The six machines in a row** are two sprites, each shown three times, each given a new picture between its copies as the line is drawn.
- **The children** are copies of one sprite, which is why at most three can stand in an aisle.
- **When too many things share an aisle,** they are drawn on alternate frames, and flicker.
- **The code at the end** is worked out by the console itself, a piece at a time, in the gaps between pictures. That is why it takes a few seconds.
- **The rules are spread over four frames.** The console is too busy drawing the picture to run all the rules at once, so it does a quarter of them in each gap between pictures.
- **A whole machine is four numbers:** what it is, its condition, its coins, and who is using it. The 18 machines and 9 children take 108 numbers between them.

None of these methods is new. They were worked out and written up over many years by the people who program the 2600, then and now, and this cartridge leans on what they published.

## ABOUT THIS CARTRIDGE

Arcade is the first of Keepers, six management games for the Atari 2600 from RetroVerse Studios. It is free: the cartridge file and the source are at <https://keepers.retroverse.studio/>.

### HOW THIS GAME WAS MADE

The series idea and the game idea are Michael Borck's. The rules, the code, the sound, the tests and this manual were made with the help of generative AI models, working under his direction. He decides what goes into the game and what is cut.

He is a long-time watcher of the 2600 scene who makes things with AI. He is not an expert programmer of the console; the scene's programmers are.

Michael plays every game in Stella, in the browser, and from a Harmony cartridge on a real Atari 2600, early in the build and again when it is finished. He checks the work by playing it. He does not review the code line by line; automated checks do that job. The rules are written twice, once in Python and once for the cartridge, and a program plays both side by side and stops at the first difference.

Mistakes may remain. If you find one, please [open an issue](https://github.com/retroverse-studios/keepers/issues) or send a pull request.

The full account is in [AI-USE.md](https://github.com/retroverse-studios/keepers/blob/main/AI-USE.md).

### THANKS

To the dasm assembler, the Stella emulator, and 6502.ts by Christian Speckner, which runs the cartridge in the browser. To everyone who has written down how the 2600 works.

Atari and Atari 2600 are trademarks of Atari Interactive, Inc. This is an independent project, not made or endorsed by Atari.
