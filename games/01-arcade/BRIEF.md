# The Arcade, a brief

A management game for the Atari 2600. You own a video arcade from January 1981 to December 1983. You buy machines, set the price of a play, keep the machines working, and pay the rent. The boom of 1981 and 1982 makes it easy. 1983 does not. "The Arcade" is a working title.

**Status, 2026-12-12:** the whole game is on the cartridge (`make run`): a title screen with three levels and sound on or off, an empty floor to furnish from the shop, maintenance and books screens, an end screen with a rank and badges, the rules, the date and money, and sounds. It is checked against the Python version tick by tick, shopping included (`make compare`). The Python version plays in a terminal (`make play`). The manual is `MANUAL.md`. Where this brief and the spec differ, the spec is newer.

The series rules are in [`../../docs/decisions.md`](../../docs/decisions.md).

## What is settled

| Choice | Reason |
| --- | --- |
| The setting is a video arcade, 1981 to 1983 | Michael's choice, 2026-12-12. It is the 2600's own era, and the trade's fall in 1983 gives the game an ending to survive |
| 32K cartridge with a Superchip, no ARM chip | The series rule |
| Built first | Michael's choice |
| The player is the attendant, a person who walks the floor to empty coin boxes, fix machines and see off troublemakers | Michael's choice, 2026-12-12. It gives the joystick work to do, and a busy floor becomes a pressure the player feels |
| Released as a free ROM, with no cartridge made. It must run in Stella and on a Harmony cart | Michael's choice, 2026-12-12 |

Everything below is a proposal for Michael to change.

## The game

The floor holds 18 machines, in three rows of six. You start with a small loan, an empty room and enough money for two or three machines.

A game lasts 36 months. A month takes about a minute of play, so a whole game is 30 to 40 minutes. The B/W switch pauses.

**Machines.** A catalogue offers machines by kind: shooter, maze, driving, climbing, pinball and so on. The kinds and names are invented; no real game is named. Each machine has:

| Property | What it does |
| --- | --- |
| Price to buy | New kinds cost more. Old ones get cheaper, and can be sold second-hand |
| Pull | How many players it draws. It is high when the machine is new and fades month by month, so the floor must keep changing |
| Condition | Falls with every play. A broken machine earns nothing until it is fixed, and fixing costs money |
| Coin box | Fills as it is played. A full box takes no more coins until it is emptied |

**Customers.** Children arrive through the door. More come on weekends and in school holidays, and more come when the floor has new machines. Each one walks to a machine, plays while their coins last, and leaves. A child who finds every wanted machine busy or broken leaves early, and the arcade's name suffers.

**Money.** Income is coins. Each month the game takes rent, power for each machine, and the loan payment, then shows the account. The price of a play is yours to set: a higher price earns more per play and draws fewer players.

**Events.** A hit machine comes out and everyone wants it. A machine is vandalised. The landlord raises the rent. A rival arcade opens. From early 1983 the crowds thin, month after month.

**Ending.** Run out of money and credit and the arcade closes. Reach December 1983 still open and the score is what the business is worth: cash plus machines less debt.

## The picture

![The title](docs/title.png) ![The floor](docs/floor-test.png)

This is the cartridge, `src/arcade.asm`, 2026-12-12. Each row is six different machines, 8 dots wide and 24 lines tall, one colour to a row. The attendant and the children stand in the aisle under the row and have a colour to each line.

How it is drawn:

- **Machines.** The 2600 has two sprites. Each is told to appear three times across the line, and is handed a new picture between appearances. That gives six different machines, 16 dots apart, with no flicker. The timing is exact: the code for one line takes the same 76 cycles the television takes to draw it.
- **Aisles.** The attendant is one sprite. The other draws the children, using the console's own way of repeating a sprite two or three times. In the two aisles the attendant is not in, both sprites draw children.
- **Flicker.** Repeats come only 16, 32 or 64 dots apart. Of the 42 ways to stand up to three children at six machines, one sprite can draw 24. The other 18 flicker, and only in the aisle the attendant is in. Elsewhere nothing flickers.

It keeps 262 lines a frame. It has been run in one emulator without a window, and not yet in Stella or on a console.

The drawings of the machines are placeholders.

## Memory

The Superchip gives 128 bytes and the console 128. Eighteen machines at four bytes each (kind, pull, condition, coin box) is 72 bytes. The rest holds the money, the calendar, the children on screen and the stack. It fits, with not much spare.

## Open questions

1. Whether time runs on while the player shops in the catalogue.
2. Whether there is a difficulty switch, and what it changes.
3. Whether a game can be saved, or is always one sitting.

## Next

1. Michael plays both versions and says what feels wrong.
2. A hired hand who empties full coin boxes for a wage (an idea, not agreed).
3. Better drawings of the machines; a child seen walking.
