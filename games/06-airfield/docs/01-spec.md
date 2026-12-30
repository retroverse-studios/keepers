# Airfield: the rules

**Status, 2026-12-30:** a whole game on a cartridge, `src/field.asm`, in an early build, held to this file's rules. The rules were written and tuned with code players only. Every number here is a starting point.

The rules are `sims/field_model.py`. That file is the authority: where this page and the file differ, the file is right. The cartridge is held to it step by step, as the other Keepers cartridges are held to theirs.

```
make test       nineteen checks on the rules
make balance    how seventeen kinds of code player get on
make run        the cartridge, in Stella
make compare    the cartridge beside the Python rules, tick by tick
```

## The game in one paragraph

It is the spring of 1946. You have taken the lease on a country airstrip: a grass runway, two parking places, a small fuel tank and a debt of $3,000. Planes land and park. You walk to each one, fuel it, and mend it if it came in with trouble. You walk out and mow the runway. With the money you add parking places, a bigger tank, a longer runway and hangars. Flying is busy until 1950. From 1951 it falls away, to about a third by 1953, and recovers only a little. The bills stay the same. Still hold the lease at the end of 1955.

Nobody gives orders to planes in the air. The work is on the ground.

## The field

One runway and an apron of up to six parking places in a row. You walk along the apron, and up to the runway and back.

| The stick | What it does |
| --- | --- |
| Left, right | Walk along |
| Up, down | Walk between the apron and the runway. It takes a second |
| Fire, at a plane that needs mending | Mend it: 40 ticks, one box of parts, and it pays |
| Fire, at a plane that wants fuel | Fuel it: 10 ticks |
| Fire, on the runway | Mow: 24 ticks |
| Fire, pressed afresh, with no work there | Open the shed, which leads to the list of things to build and to the books |

A tick is 4 frames. A week is 64 ticks, about 4 seconds. A season is 13 weeks and the game is 40 seasons, about 37 minutes.

## Planes

One plane at a time is in the circuit. It lands 16 ticks later, pays its landing fee, and parks at the first free place.

| Plane | Needs | Landing fee | Fuel it takes | A repair pays | Comes in with trouble | A hangar night |
| --- | --- | --- | --- | --- | --- | --- |
| Light | Any runway | $30 | 4 | $150 | about 1 in 6 | $50 |
| Twin | Long grass | $60 | 8 | $200 | about 1 in 5 | $80 |
| Liner | Paved | $120 | 12 | $350 | 1 in 8 | $140 |

Fuel sells at $30 a unit and costs $10.

**A plane stays two weeks.** Every plane wants fuel. One that came in with trouble must be mended first, then fuelled. A plane that has what it came for sits out the rest of its two weeks and then leaves. If its place has a hangar, it pays for that as it goes. A plane still wanting something when its two weeks are up leaves anyway, and the field's name falls by 4.

That is why the apron's size matters: a place is taken for two weeks whatever you do, so two places can serve one plane a week.

A plane that finds the apron full flies on. Nothing is lost but its money.

**How many come** depends on the season (summer is twice spring, winter a third), on the year, and on the field's name. The name runs from 0 to 255 and starts at 128. It rises by 1 in any week when a plane was seen to and none was let down.

**Which kind comes** depends on the runway. On the first runway all are light. On long grass, 6 in 16 are twins. On a paved runway, 6 in 16 are twins and 4 in 16 are liners.

## The runway

Grass grows every week: fastest in summer, not at all in winter. A storm adds more. Mowing takes off a little over two weeks' summer growth. **When the grass is too long, planes are turned away, and each one costs the name 2.** A paved runway never needs mowing.

Fog closes the field for a week: seldom in spring, never in summer, about one week in five in winter. In summer, about one week in thirteen is an air show, and twice as many planes come.

## The shed, the list and the books

Time stops on a page.

| Line | What it does |
| --- | --- |
| Order fuel | Fills the tank, paid for now at $10 a unit. It comes in two weeks. One order at a time |
| Order parts | Four boxes for $200, in three weeks |
| Build | A parking place $1,500. A hangar over a place $2,000. A bigger tank $2,000, then $4,000 (24, 48, 96 units). A longer runway $4,000, then paved $9,000 |
| Hire | A hand, for $250 a season, paid ahead. He fuels any plane that needs only fuel, a second and a half after it parks. He does not mend or mow |
| Let hand go | Gives him notice. He works out the season he is paid for and leaves as it ends. Until then the line reads KEEP HAND ON, which costs nothing |
| Borrow, repay | $500 at a time, up to the credit limit |
| Give up the lease | Ends the game |

## Money

At the end of each season:

- the lease: $300 a season in 1946, rising by $100 a year to $800;
- upkeep: $100 a place, $200 a hangar, $100 for each size of tank above the first, $300 for long grass or $1,000 for a paved runway;
- the hand's $250 for the season to come, unless he is under notice or the game is over;
- interest of about 3% on the debt.

A hand is paid for the season he is hired in on the day he is hired, however late in it that is. The till must have the $250, as for anything else in the shed.

What the till cannot pay at the season's end goes on the debt. If the debt is then over the credit limit, the bank takes the field.

| Level | Cash | Credit | The lean years |
| --- | --- | --- | --- |
| Easy | $2,500 | $12,000 | Flying falls by about a half |
| Normal | $1,500 | $12,000 | Falls to about a third of 1950 |
| Hard | $1,500 | $10,000 | Less flying all through, and a deeper fall |

## The end

Worth is cash, less debt, plus half of what was built.

| Still holding the lease, and worth | Rank |
| --- | --- |
| less than nothing | IN THE RED |
| something | GETTING BY |
| $10,000 | FLYING CLUB |
| $18,000 | AIR PARK |
| $30,000 | AIRPORT |

A lease that was sold ranks FLYING CLUB at best, whatever the field is worth. AIR PARK and AIRPORT are for a field held to the end of 1955.

Badges: DEBT FREE, NEVER SHORT (the till always paid the season's bill), FULL APRON (six places), PAVED.

## What the code players found

`make balance`, twelve games each on normal, with the rules of 2026-12-30. "Careful" builds as money allows, keeps a season's bills in the till, and builds nothing from late 1950 to 1954.

| Player | Still open | Worth at the end, middle game |
| --- | --- | --- |
| Does nothing | 0 of 12 | |
| Fuels planes, never orders fuel | 0 of 12 | |
| Builds nothing | 12 of 12 | $4,720 |
| Builds nothing, never mows | 0 of 12 | |
| Builds nothing, never mends | 10 of 12 | -$9,630 |
| Four places, no runway work | 12 of 12 | $13,400 |
| Careful | 12 of 12 | $19,030 |
| Careful, never paves | 12 of 12 | $18,920 |
| Careful, never mows | 0 of 12 | |
| Careful, never mends | 0 of 12 | |
| Careful, no hand | 12 of 12 | $10,110 |
| Runway before parking places | 12 of 12 | $3,240 |
| Hangars before parking places | 12 of 12 | $4,230 |
| Greedy: borrows to the limit | 12 of 12 | $33,970 |
| Timid: borrows nothing more | 12 of 12 | $17,560 |

On easy the greedy player does best too, at $43,630. On hard the bank closes it 12 times in 12.

## What changed on 2026-12-30

`sims/plans.py` was written to look for a plan that beats the game. That search, and a count of what the random numbers really gave, found three faults.

**The hand worked for nothing.** His wage went out as each season ended, so a player who let him go on the last day and hired him again the next morning never paid it. On normal that took the manual's plan from $28,225 to $38,990. Now a season's wage is paid when he is hired, and the next season's as each season ends. Let go, he works out the season he is paid for, and can be asked to stay until it ends. Hiring and letting go over and over costs nothing and gains nothing.

**Planes came in with trouble too often.** The cartridge's random numbers come from a shift register, and one number after another is mostly the same bits moved along. A plane comes when the number is low, so the next number, which says whether it needs mending, was likely to be low too. The weather was drawn in the same way. Now the register is stepped seven times before each of these numbers. Forty games on normal, with a field that is paved in the end:

| | Meant | Before | Now |
| --- | --- | --- | --- |
| Planes that need mending | 16 in 100 | 25 | 16 |
| Weeks with a storm, until the runway is paved | 4.7 in 100 | 11.6 | 4.6 |
| Fog in spring | 3.9 in 100 | 9.4 | 3.7 |
| Fog in autumn | 9.4 in 100 | 12.6 | 8.9 |
| Fog in winter | 18.8 in 100 | 21.6 | 19.0 |

**A field sold early could be an AIR PARK.** A field worth $18,000 in 1950 could be sold for the second rank from the top. A sold lease now ranks FLYING CLUB at best.

No prices or marks were changed. Fewer planes to mend is less money, and fewer storms is less mowing and fewer planes turned away; for most plans the two nearly cancel. The middle game in 12, from `plans.py`. Every plan here stayed open in all 12 games but the ones marked:

| Plan | Easy, before | Easy, now | Normal, before | Normal, now | Hard, before | Hard, now |
| --- | --- | --- | --- | --- | --- | --- |
| Builds nothing | $8,970 | $6,635 | $7,000 | $4,680 | $5,190 | $2,760 |
| Six places and a tank | $24,440 | $24,910 | $21,660 | $19,275 | $13,620 | $13,475 |
| The manual's plan | $35,085 | $32,575 | $28,225 | $25,540 | $19,910 | $15,500 |
| The same, by a slow player | $23,295 | $29,635 | $20,260 | $23,175 | $13,375 | $14,210 |
| The same, by a very slow player | $3,585 (8) | $16,885 | $2,550 (9) | $12,795 | -$900 (9) | $4,840 (11) |
| The same, hand let go on pay day | $44,375 | $31,880 | $38,990 | $23,905 | $27,650 | $15,535 |
| Six places, a tank and long grass | $39,860 | $40,215 | $30,610 | $31,930 | $23,640 | $22,660 |
| The same, then paved | $46,690 | $47,715 | $37,445 | $35,330 | $21,470 (7) | $23,350 (7) |
| The same, hand let go on pay day | $60,650 | $47,420 | $49,715 | $33,025 | $36,190 (11) | $19,650 (10) |

A number in brackets is how many of the 12 games stayed open, when it was not all of them.

Then 1,440 plans made up at random were tried, 420 on easy, 420 on hard and 600 on normal. The best on every level was the same one: six places, a tank, long grass, then paved, bought without a new loan, with no hand in winter. With two hangars at the end it does better still: $56,520 on easy, $43,745 on normal and $31,200 on hard, the middle of 24 games.

What this says, and what is still open:

- Building the field up is the best plan on every level. Standing still is safe, and ranks low.
- Order matters. Parking places first, then the runway. A long runway with two places to park earns little.
- AIRPORT, at $30,000, is reached on normal by the best plans in nearly every game, by a slow player with the best plan in about half, and by the manual's plan in 2 of 24.
- On normal the bank's money is less of a danger than it was. A player who borrows to the limit but keeps the bills in the till now always lasts. One who spends the whole loan at once is closed in the first year on every level.
- A player who pays the bank off the day before the season ends, and borrows it back the day after, saves the interest. It is worth under $1,000 a game to the best plan and about $1,600 to the manual's, and was left alone.
- The first two or three hangars pay for themselves on a paved field. All six do not.

## Not written yet

- Events from the brief: a jump in the fuel price, the council's threat, a mail contract.
- A soft runway in winter.
- Finished pictures. The planes, the runway and the keeper are first drafts. A plane that leaves is not seen taking off.

## Choices made here

The brief left three questions open. These answers are proposals.

1. **The years.** 1946 to 1955: war-surplus light planes and a short boom in private flying, then a fall. The fall is steeper in the game than it was.
2. **One plane in the air at a time.**
3. **A hand can be hired.** He fuels. He does not mend or mow.
