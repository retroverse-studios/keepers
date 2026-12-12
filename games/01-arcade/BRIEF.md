# The Arcade, a brief

A management game for the Atari 2600. You own a video arcade from January 1981 to December 1983. You buy machines, set the price of a play, keep the machines working, and pay the rent. The boom of 1981 and 1982 makes it easy. 1983 does not. "The Arcade" is a working title.

**Status, 2026-12-12:** the rules are written (`docs/01-spec.md`) and play in a terminal (`make play`). The numbers have been tried only by code players; nobody has played it by hand. No cartridge code yet. Where this brief and the spec differ, the spec is newer.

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

```
 score strip:  MAR 1982        $ 1,240
 ------------------------------------
 row 1:   six machines, one colour
 aisle:   children walking and playing
 row 2:   six machines
 aisle:   children
 row 3:   six machines
 aisle:   children, and the door
 ------------------------------------
 message strip:  NEW MACHINE OUT
```

A row of machines is drawn with the 48-dot method that most 2600 games use for a six-digit score: six shapes side by side, 8 dots wide each, sharp, in one colour. That method uses both of the console's sprites, so nothing else can move on those lines. The children therefore live in the aisles between the rows, where the sprites are free. A child standing under a machine is playing it, and the machine's screen flickers while it is played.

This layout is not proven. The first job of the spec is to count the cycles and draw it in Stella.

## Memory

The Superchip gives 128 bytes and the console 128. Eighteen machines at four bytes each (kind, pull, condition, coin box) is 72 bytes. The rest holds the money, the calendar, the children on screen and the stack. It fits, with not much spare.

## Open questions

1. Whether time runs on while the player shops in the catalogue.
2. Whether there is a difficulty switch, and what it changes.
3. Whether a game can be saved, or is always one sitting.

## Next

1. Michael plays the terminal version and says what feels wrong.
2. A test cartridge that draws the floor, to prove the picture.
