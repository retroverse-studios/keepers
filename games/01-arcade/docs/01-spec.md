# The Arcade, the rules

First pass, 2026-12-12. The Python version in `sims/arcade_model.py` is the authority: where this page and the code differ, the code is right and this page needs fixing. Every number here is a first guess that has been tried only by code players, not by a person.

```
make play       play the Python version in a terminal
make test       the checks on the Python version
make balance    how five kinds of code player get on
make            build the cartridge, build/arcade.bin
make run        the cartridge in Stella
make compare    hold the cartridge to the Python version, tick by tick
```

## Time

| Unit | Length |
| --- | --- |
| Tick | 4 frames, so 15 a second. The rules move once a tick |
| Day | 32 ticks, about 2 seconds |
| Week | 7 days. Days 6 and 7 are the weekend |
| Month | 28 days, about a minute |
| Game | 36 months, January 1981 to December 1983, about 36 minutes |

Time stops while the shop is open. The floor cannot be seen from the shop, so letting it run would only punish the player for reading.

## The floor

Three rows of six places. Under each row is an aisle. At each end of the aisles is a side passage, the only place to change aisle. The door is at the bottom left.

The side passages make the walk between aisles cost time. That is what turns a busy floor into a choice about where to stand.

## The attendant

| Stick | What happens | Time |
| --- | --- | --- |
| Left, right | One place along the aisle | 2 ticks |
| Up, down, in a side passage | The next aisle | 4 ticks |
| Fire under a broken machine | Fix it, for $30. It comes back in good but not new condition, and a little worse with each repair | 24 ticks |
| Fire under a working machine | Empty its coin box into the till | 4 ticks |
| Down, under a place | Open the shop for that place | none |

Standing under a machine that a troublemaker is kicking sends him away.

The attendant can do one thing at a time. A fix cannot be stopped once begun.

## The shop, maintenance and the books

Pull the stick down while standing under a place, with nothing in hand, and a screen opens for that place. Time stops while it is open. Up and down choose a line, fire does it.

**The shop** (green) opens under an empty place. It shows the cash, then one machine from the catalogue: its picture, name, cost, pull, and how many of that kind are on the floor. Left and right turn the catalogue's pages. It opens at the newest machine and holds only machines that have come out.

| Line | What it does |
| --- | --- |
| BUY THIS ONE | Buys it for this place. The screen becomes maintenance |
| NEXT MACHINE | The next page, as the stick right |
| BORROW $500 | As on the books, to save a step |
| SEE BOOKS | The books |
| BACK TO WORK | Closes the screen |

**Maintenance** (brown) opens under a machine. It shows the machine's picture and name, the coins in its box, its pull this month, its condition from 0 to 99, and how many times it has been repaired.

| Line | What it does |
| --- | --- |
| SELL, with a price | Sells it. The coins in its box come with the sale. The screen becomes the shop |
| PLAY FOR 25C or 50C | Fire changes the price of a play |
| EMPTY BOX, or FIX IT $30 if it is broken | Closes the screen and the attendant does the job, in the same time as fire on the floor |
| SEE BOOKS | The books |
| BACK TO WORK | Closes the screen |

A machine that someone is playing, walking to or kicking cannot be sold or have its price changed.

**The books** (purple) show the cash, the debt, this month's rent, the takings this month and last month, and what the arcade is worth: the cash, less the debt, plus every machine at its second-hand price with the coins in its box.

| Line | What it does |
| --- | --- |
| BORROW $500 | Stops at the credit limit |
| REPAY $500 | Takes $500, or the whole debt, or all the cash, whichever is least |
| GO BACK | To the shop or maintenance |
| SELL ARCADE | Chosen twice, ends the game with the arcade sold |

## Machines

The names are invented and are working names.

| Machine | Comes out | Price when new | Pull when new | Months to fade | Wear a play |
| --- | --- | --- | --- | --- | --- |
| Silverball | before 1981 | $740 | 6 | 120 | 3 |
| Rock Storm | before 1981 | $1,500 | 7 | 40 | 2 |
| Maze Mouse | Jan 1981 | $2,200 | 9 | 36 | 2 |
| Dusk Rally | Jun 1981 | $2,500 | 8 | 36 | 2 |
| Girder Gus | Oct 1981 | $2,800 | 10 | 32 | 2 |
| Bug Garden | Mar 1982 | $2,800 | 9 | 32 | 2 |
| Star Picket | Sep 1982 | $3,000 | 10 | 28 | 2 |
| Laser Lanes | Jun 1983 | $5,000 | 12 | 18 | 6 |

**Pull** is how strongly a machine draws players. It falls in a straight line from the month the machine came out, whoever owns it, down to 1. This is the reason to keep buying: a floor bought in 1981 is dull by 1983.

**Price.** A machine's price in the shop falls in step with its pull: at half its first pull it costs half its first price, to the nearest $20 below. A machine sells back for half of what it would cost to buy that month. A broken one sells for half that again.

**Where a machine stands** does not change how many play it. Two machines of the same kind draw the same as two different ones. The one thing that matters is that an aisle holds three children, so a row of more than three machines can never be full.

**Condition** runs from 255 (new) to 0. Each play takes off the machine's wear. After each play the machine may break, and the chance rises as condition falls: none when new, about one play in eight at half condition. A broken machine earns nothing.

**Repairs age a machine.** The first repair brings it back to 224, the second to 212, the third to 200, and every one after that to 188. A machine repaired three times breaks about twice as often as one repaired once. This is the reason to replace a machine that still has pull. Maintenance shows the condition and the count.

**The coin box** holds 32 quarters. A full box takes no more, so the machine stands idle until it is emptied. Money counts only once it is in the till.

One quarter on screen stands for $10 of takings. A child on screen stands for a crowd; without this, a two-second day could not pay a month's rent.

Laser Lanes is the trap of 1983: the strongest pull, the highest price, and it wears three times as fast.

## Children

A child arrives with 3 to 7 quarters, and picks a machine by pull among those that are working, free and not full. A 50c machine counts as 4 less pull, so only a strong machine can charge it. The child walks there, plays for 14 ticks, and picks again.

A waiting child looks for a machine one tick in nine, each child on its own tick. This rule is for the cartridge: choosing a machine is the longest sum in the game, and this way the console never has to do two in one tick.

A child with nowhere to play waits 48 ticks, then leaves. Leaving with half their money unspent lowers the arcade's name by 2. Leaving with it all spent raises the name by 1, one time in four.

At most 9 children are inside, and at most 3 in one aisle. The limit comes from what the 2600 can draw.

**How many come.** Each tick a child arrives with a chance set by:

- the month: rising through 1981, highest in mid 1982, falling all through 1983 to a tenth of the peak;
- the day: doubled at weekends;
- the arcade's name: from half as many to half as many again;
- the floor: the pull of all working machines added up. About seven good machines bring the full crowd.

**The troublemaker.** About one day in eleven, one comes in and kicks a machine for 40 ticks, wearing it badly and keeping players off it. If nobody sees him off, the name drops by 2.

## Money

| | |
| --- | --- |
| Start | $3,500 cash, $3,000 owed |
| Rent a month | $420 in 1981, $700 in 1982, $1,000 in 1983 |
| Power | $20 a machine a month |
| Interest | about 1.5% of the debt a month |
| Credit limit | $8,000 |

At each month's end the costs come out of the till. If the till cannot pay, the rest is added to the debt. If the debt passes the credit limit, the arcade closes.

## Levels

Chosen on the title screen. These are the only things the level changes.

| | Easy | Normal | Hard |
| --- | --- | --- | --- |
| Starting cash | $5,000 | $3,500 | $3,000 |
| Rent a month, 1981 / 1982 / 1983 | $350 / $600 / $850 | $420 / $700 / $1,000 | $430 / $720 / $1,020 |
| Chance of a troublemaker each day | 1 in 21 | 1 in 11 | 1 in 5 |

The careful code player survives 16 of 16 on easy (worth about $7,000), 15 of 16 on normal ($3,100) and 9 of 16 on hard (under nothing). The code players never replace a worn machine, so a person who does should beat them. Everything else in this page is the normal level.

## The cartridge's screens

**Title.** Under the name, a row of machines with the attendant walking the aisle below them. Up and down choose a line, left and right change it: the level, and sound on or off. SELECT also changes the level. Fire starts. The time spent on the title is the seed for the game's random numbers, so no two games are alike.

**The floor.** The strip along the top shows the month, the year and the cash in the till, as `JAN 81 $3500`. A broken machine blinks. A machine whose coin box is full flashes a coin sign. The attendant waves his arms while he fixes or empties. RESET goes back to the title.

**Sounds.** A tick as a child pays, a rising chirp as a box is emptied, a longer one as a fix is finished, a buzz as a machine breaks, a warble as a troublemaker comes in, a falling note at the month's end.

**The end.** When the arcade closes, or lasts to the end of 1983, the strip shows `CLOSED` or `STILL OPEN`, turn about with the date and money. The score is not shown yet.

## Ending

Closed, or still open after December 1983. The score is what the business is worth: cash, plus what the machines would sell for, plus coins still in the boxes, less debt.

## What the code players show

Forty games each, `make balance`:

| Player | Survived | Worth at the end, middle game |
| --- | --- | --- |
| Buys machines, never leaves the door | 0 of 40, closes in late 1981 | |
| Careful: stops buying in December 1982 | 40 of 40 | $3,200 |
| Greedy: keeps buying through 1983 | 39 of 40 | $2,800 |
| Timid: borrows no more than the starting loan | 24 of 40 | $1,200 |
| Lazy: empties boxes only when full | 29 of 40 | $1,500 |

So walking the floor is needed, borrowing to grow pays, and buying into 1983 costs. The careful player loses money in every one of the last three months, which is the ending the brief asked for.

The code players never tire and always walk the shortest way. A person will do worse, so these numbers may be too hard. Only play will tell.

## The cartridge

`src/arcade.asm` runs these rules, shop and all, from an empty floor. `tools/compare.py` plays the Python version with a code player that shops as a person would, feeds the same stick pushes and the same presses on the shop's menu to the cartridge in an emulator, and after every tick checks the cartridge's memory against the Python version: every machine, every child, the money, the date and the random number. It also checks that every frame is 262 lines.

- Whole numbers only, and money in tens of dollars. Everything that looks like a sum over months (pull, arrivals, rent) is a table in ROM, made from the Python version by `tools/make_tables.py`.
- Random numbers come from one 16-bit shift register, drawn in the same order by both.
- A tick's work is cut into eight parts over four frames, so no frame runs long. The list is at the top of `src/arcade.asm`.
- Memory: 126 of the Superchip's 128 bytes (machines 72, children 36, scratch 18) and about 100 of the console's 128.
- Of the cartridge's eight banks, seven are in use: the floor's picture in bank 0, the rules in bank 1, the status strip in bank 2, the title screen in bank 3, the shop's and the end's sums in bank 4, the shop's three screens in bank 5 and the end screen in bank 6.

## Not decided

1. Whether children are shown walking, or appear at the machine.
2. Saving a game.
3. What the bottom of the screen shows: the arcade's name as a bar, messages, or both.

## The end

The game ends when the debt passes the credit limit, or at the end of December 1983. The floor stays on screen for two and a half seconds with CLOSED or STILL OPEN in the strip. Then the end screen, red for closed and green for still open, shows how many months the arcade lasted, what it is worth, a rank, and a badge for each thing done well. Fire goes to the title.

| Still open, and worth | Rank |
| --- | --- |
| less than nothing | IN THE RED |
| $0 or more | GETTING BY |
| $2,500 or more | SOLID TRADE |
| $5,000 or more | LOCAL LEGEND |
| $8,000 or more | ARCADE KING |

An arcade that was sold (the books' last line; Michael asked for a way to leave early, 2026-12-12) is ranked by its worth like one still open, but no higher than LOCAL LEGEND. The strip says SOLD and the end screen ARCADE SOLD.

An arcade that closed is ranked by the year: GONE IN 1981, 1982 or 1983.

| Badge | For |
| --- | --- |
| DEBT FREE | Nothing owed at the end |
| NEVER SHORT | The till paid every month's costs in full |
| GOOD NAME | The arcade's name at 250 or more of 255 |
| EVERY KIND | Having bought each of the eight kinds of machine at least once |

On normal the careful code player mostly ends at GETTING BY or SOLID TRADE, with GOOD NAME. It never earns NEVER SHORT.

## Not built

A ledger for each machine (what it cost and has earned: the Superchip has no memory left for it), the door, a child seen walking, and a machine's screen changing while it is played. The picture rolls for a frame or two as a game starts from the title and as the end screen comes and goes. The end screen's rank is worked out on the cartridge only, and is checked by looking, not by `tools/compare.py`.
