# Airfield: the rules

**Status, 2026-12-13:** a whole game on a cartridge, `src/field.asm`, in an early build, held to this file's rules. The rules were written and tuned with code players only. Every number here is a starting point.

The rules are `sims/field_model.py`. That file is the authority: where this page and the file differ, the file is right. The cartridge is held to it step by step, as the other Keepers cartridges are held to theirs.

```
make test       fourteen checks on the rules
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
| Hire a hand | $250 a season. He fuels any plane that needs only fuel, a second and a half after it parks. He does not mend or mow |
| Borrow, repay | $500 at a time, up to the credit limit |
| Give up the lease | Ends the game |

## Money

At the end of each season:

- the lease: $300 a season in 1946, rising by $100 a year to $800;
- upkeep: $100 a place, $200 a hangar, $100 for each size of tank above the first, $300 for long grass or $1,000 for a paved runway;
- the hand's $250;
- interest of about 3% on the debt.

What the till cannot pay goes on the debt. If the debt is then over the credit limit, the bank takes the field.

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

Badges: DEBT FREE, NEVER SHORT (the till always paid the season's bill), FULL APRON (six places), PAVED.

## What the code players found

Eight games each on normal. "Careful" builds as money allows, keeps a season's bills in the till, and builds nothing from late 1950 to 1954.

| Player | Still open | Worth at the end, middle game |
| --- | --- | --- |
| Does nothing | 0 of 8 | |
| Fuels planes, never orders fuel | 0 of 8 | |
| Builds nothing | 8 of 8 | $6,400 |
| Builds nothing, never mows | 0 of 8 | |
| Builds nothing, never mends | 0 of 8 | |
| Four places, no runway work | 8 of 8 | $14,600 |
| Careful | 8 of 8 | $17,800 |
| Careful, never paves | 8 of 8 | $19,100 |
| Careful, never mows | 0 of 8 | |
| Careful, never mends | 0 of 8 | |
| Careful, no hand | 3 of 8 | $3,900 |
| Runway before parking places | 8 of 8 | $3,600 |
| Hangars before parking places | 8 of 8 | $5,400 |
| Greedy: borrows to the limit | 7 of 8 | $14,500 |
| Timid: borrows nothing more | 8 of 8 | $19,600 |

On easy the greedy player does best. On hard it closes 7 times in 8.

What this says, and what is still wrong:

- Neglect loses. A field that is never mown is shut by 1949, and one that never mends loses its name.
- Order matters. Parking places first, then the runway. A long runway with two places to park earns little.
- A field that builds nothing always survives, with a low rank. The other games make standing still a risk; this one does not yet.
- Paving does not pay on normal: the player who stops at long grass ends a little richer. It should be a real choice, not a trap.
- Without the hand a six-place field cannot be kept up. That may be too strong a push to hire him.
- Nobody has reached AIRPORT.

## Not written yet

- Events from the brief: a jump in the fuel price, the council's threat, a mail contract.
- A soft runway in winter.
- Finished pictures. The planes, the runway and the keeper are first drafts. A plane that leaves is not seen taking off.

## Choices made here

The brief left three questions open. These answers are proposals.

1. **The years.** 1946 to 1955: war-surplus light planes and a short boom in private flying, then a fall. The fall is steeper in the game than it was.
2. **One plane in the air at a time.**
3. **A hand can be hired.** He fuels. He does not mend or mow.
