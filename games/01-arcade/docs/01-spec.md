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
| Fire under a broken machine | Fix it, for $30. It comes back in good but not new condition | 24 ticks |
| Fire under a working machine | Empty its coin box into the till | 4 ticks |
| Down, under a place | Open the shop for that place | none |

Standing under a machine that a troublemaker is kicking sends him away.

The attendant can do one thing at a time. A fix cannot be stopped once begun.

## The shop

Pull the stick down while standing under a place, with nothing in hand, and the shop opens for that place. Time stops while it is open.

The screen shows the cash and the debt, then the machine and a menu. Up and down choose a line, fire does it.

| Under an empty place | Under a machine |
| --- | --- |
| The catalogue: a machine's name, cost and pull. Left and right turn its pages | The machine's name, the coins in its box, and its pull |
| BUY THIS ONE | SELL, with what it would fetch |
| NEXT MACHINE | PLAY FOR 25C or 50C: fire changes it |
| BORROW $500 | BORROW $500 |
| REPAY $500 | REPAY $500 |
| BACK TO WORK | BACK TO WORK |

- The catalogue opens at the newest machine and holds only machines that have come out.
- A machine sells for half its price when new, and less as its pull fades. A broken one sells for half that again. The coins in its box come with the sale.
- A machine that someone is playing, walking to or kicking cannot be sold or have its price changed.
- Borrowing stops at the credit limit. Repaying takes $500, or the whole debt, or all the cash, whichever is least.

## Machines

The names are invented and are working names.

| Machine | Comes out | Price | Pull when new | Months to fade | Wear a play |
| --- | --- | --- | --- | --- | --- |
| Silverball | before 1981 | $750 | 6 | 120 | 3 |
| Rock Storm | before 1981 | $1,500 | 7 | 40 | 2 |
| Maze Mouse | Jan 1981 | $2,200 | 9 | 36 | 2 |
| Dusk Rally | Jun 1981 | $2,500 | 8 | 36 | 2 |
| Girder Gus | Oct 1981 | $2,800 | 10 | 32 | 2 |
| Bug Garden | Mar 1982 | $2,800 | 9 | 32 | 2 |
| Star Picket | Sep 1982 | $3,000 | 10 | 28 | 2 |
| Laser Lanes | Jun 1983 | $5,000 | 12 | 18 | 6 |

**Pull** is how strongly a machine draws players. It falls in a straight line from the month the machine came out, whoever owns it, down to 1. This is the reason to keep buying: a floor bought in 1981 is dull by 1983.

**Condition** runs from 255 (new) to 0. Each play takes off the machine's wear. After each play the machine may break, and the chance rises as condition falls: none when new, about one play in eight at half condition. A broken machine earns nothing.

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
| Rent a month | $350 in 1981, $600 in 1982, $900 in 1983 |
| Power | $20 a machine a month |
| Interest | about 1.5% of the debt a month |
| Credit limit | $8,000 |

At each month's end the costs come out of the till. If the till cannot pay, the rest is added to the debt. If the debt passes the credit limit, the arcade closes.

## Levels

Chosen on the title screen. These are the only things the level changes.

| | Easy | Normal | Hard |
| --- | --- | --- | --- |
| Starting cash | $5,000 | $3,500 | $3,000 |
| Rent a month, 1981 / 1982 / 1983 | $300 / $500 / $750 | $350 / $600 / $900 | $380 / $630 / $930 |
| Chance of a troublemaker each day | 1 in 21 | 1 in 11 | 1 in 5 |

The careful code player survives 20 of 20 on easy (worth about $9,300), 20 of 20 on normal ($3,000) and 12 of 16 on hard (a little under nothing). Everything else in this page is the normal level.

## The cartridge's screens

**Title.** Up and down choose a line, left and right change it: the level, and sound on or off. A third line, CREDITS, shows who made the game and that it was made with AI; fire shows and hides it. The credit is kept off the title itself, at Michael's request. SELECT also changes the level. Fire starts. The time spent on the title is the seed for the game's random numbers, so no two games are alike.

**The floor.** The strip along the top shows the month, the year and the cash in the till, as `JAN81 $ 3500`. A broken machine blinks. A machine whose coin box is full flashes a coin sign. The attendant waves his arms while he fixes or empties. RESET goes back to the title.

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
- Of the cartridge's eight banks, four are in use: the floor's picture in bank 0, the rules in bank 1, the status strip and the shop's screen in bank 2, the title screen in bank 3.

## Not decided

1. Whether children are shown walking, or appear at the machine.
2. Saving a game.
3. What the bottom of the screen shows: the arcade's name as a bar, messages, or both.

## Not built

The score at the end, the door, a child seen walking, and a machine's screen changing while it is played. The picture rolls for two frames as a game starts from the title.
