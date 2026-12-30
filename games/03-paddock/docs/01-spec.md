# Paddock: the rules

The rules of the third Keepers game, as they stand in `sims/park_model.py`. That file is the authority: where this page and the file differ, the file is right. The cartridge, `src/park.asm`, is held to it.

```
make test       eleven checks on the rules
make play       play it in a terminal
make balance    how fourteen kinds of code player get on
make run        the cartridge, in Stella
make compare    the cartridge beside the Python rules, tick by tick
```

**Status, 2026-12-30:** a whole game on a cartridge, in an early build. The rules were written and tuned with code players only. Every number here is a starting point.

## The idea

**The goal is to fill the park:** five pens, five animals, and still open at the end of 1934.

It is spring 1925. An expedition has come back from a lost valley with living dinosaurs, and you keep the park that shows them. You start with one pen, one iguanodon and a loan.

Animals must be fed at their gates and their fences mended at the far end, and you are one keeper with one pair of legs. A fence left too long gives way, and then there is an animal loose among the visitors.

The crowds grow until 1929. Then they fall, to well under half, and stay low until the game ends with 1934. The animals eat as much as ever and their hands are paid the same.

Three things were chosen before the rules were written (see `../../docs/decisions.md`): an escape is an alarm page and then a chase; visitors can be frightened and hurt, never eaten; and the park runs from 1925 to 1934.

## Time

A tick is four frames, 15 ticks a second. A week is 64 ticks, a season is 13 weeks (about 55 seconds), and the game is 40 seasons, about 37 minutes. Time stops while a page is open.

## The park

Five pens, one above the other. Each pen is 48 dots from its gate, on the keeper's lane at the left, to its fence, on the visitors' path at the right. A pen holds one animal. The park has one of each kind at most.

Pens are built in order: the first is there at the start, then $1,000, $1,500, $2,000, $3,000. A built pen costs $200 a season to keep up, with an animal in it or not.

## The keeper

| Stick | What he does |
| --- | --- |
| Left, right | Walks along the pen, a dot a tick |
| Up, down, at either end of a pen | Walks to the next pen (8 ticks), along the lane or along the path |
| Fire, at a gate | Feeds the animal (12 ticks, and the price of a feed) |
| Fire, within 4 dots of the fence | Darts a loose animal on the path beside him; if there is none, mends the fence (24 ticks) |
| Left, pushed afresh at a gate | Opens the pen's page (on the cartridge; the terminal version uses the O key). A stick held left from the walk does not open it |

He does one job at a time and cannot stop one once begun. A fence is a walk of 48 dots from the gate and 48 back: about a week and a half in which nothing is fed.

## The animals

| Animal | For sale from | Price | Draw | A feed | Weeks to hungry | Fence wear a week | Danger, each scare | Eats | Hands' wages a season |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Iguanodon | 1925 | $1,500 | 28 | $30 | 8 | 2 | 6 in 256 | Plants | $200 |
| Stegosaur | 1925 | $2,500 | 18 | $50 | 10 | 2 | 10 in 256 | Plants | $400 |
| Triceratops | 1925 | $3,500 | 17 | $80 | 8 | 3 | 20 in 256 | Plants | $600 |
| Brachiosaur | 1926 | $5,000 | 22 | $200 | 6 | 3 | 8 in 256 | Plants | $800 |
| Allosaur | 1926 | $7,000 | 28 | $150 | 8 | 5 | 48 in 256 | Meat | $1,100 |
| Tyrannosaur | 1928 | $12,000 | 44 | $250 | 7 | 6 | 72 in 256 | Meat | $2,000 |

The iguanodon draws more than its price suggests: it is the park's first animal, and one pen must earn a little by itself.

An animal sells for half its price, and only while it is in its pen and well.

**Hunger** runs from 0 to 255 and rises each week. Feeding sets it to 0; an animal below 32 will not eat. At 128 the animal is hungry: it hides, so it counts for a quarter less than its draw, and it wears its fence at twice the rate. At 208 it is likely to fall sick.

**Sickness.** A well animal falls sick with a chance of 2 in 256 a week, or 40 in 256 if it is starving. A sick animal counts for a quarter less than its draw and cannot be sold. The vet, called from the pen's page, costs $150 and cures it at once. Left sick for more than 4 weeks, it dies.

## Fences

| Fence | Strength when mended | To put up | To mend |
| --- | --- | --- | --- |
| Wire | 192 | comes with the pen | $30 |
| Timber | 224 | $600 | $50 |
| Steel | 255 | $1,500 | $80 |

A fence loses its animal's wear each week. Below 96 it may give way: the chance each week is (96 less its strength) in 256. A sick animal does not try its fence.

**Storms.** Each week there may be a storm: the chance depends on the level, and doubles in spring and autumn. It takes 24 to 55 off every fence in the park.

## An escape

The animal is loose on the visitors' path, at its own pen. The park's name falls by 8. Time stops and the alarm page asks:

| Choice | What follows |
| --- | --- |
| STAY OPEN | The gate goes on taking money. Every 16 ticks, each loose animal costs the park's name 2 and may hurt a visitor |
| CLEAR THE PATH | Visitors go to the shelters. No one can be hurt, and no money is taken until every animal is back |
| CALL THE WARDENS | The path is cleared, $400 is paid, and after 96 ticks (a week and a half) every loose animal is back |

Unless the wardens are coming, the keeper must catch it. A loose animal moves along the path from pen to pen: the plant-eaters slowly and at random, the meat-eaters quickly and away from the keeper when he is on the path. The keeper is quicker than any of them, and the path has two ends. He darts it by pressing fire beside it (8 ticks).

A caught animal is back in its pen behind a fence roped shut, at strength 100. That fence needs mending at once.

**A visitor hurt** costs $300 and 24 off the park's name. When the count reaches the level's limit, the county shuts the park and the game is over.

## Visitors

Each week the gate takes money for the week's visitors:

1. The season: spring 10, summer 16, autumn 10, winter 4.
2. Times the year, in sixteenths (below).
3. Times the park's draw: the sum of its animals' draws, with a hungry or sick animal at a quarter less and a loose one at nothing.
4. Times the park's name, 0 to 255, in 256ths.
5. Times the share who will pay the ticket price: $1: 16/16, $2: 10/16, $3: 8/16, $4: 6/16.

and only for the part of the week the path was open.

**The stalls.** The shows, rides and stalls are assumed, and are not run by the player. Each visitor who came spends a sixteenth of a dollar there for each animal worth seeing: in its pen, not hungry and not sick. The books show the stalls' part of the season's takings.

| | 1925 | 1926 | 1927 | 1928 | 1929 | 1930 | 1931 | 1932 | 1933 | 1934 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Easy | 12 | 14 | 16 | 17 | 18 | 14 | 11 | 9 | 10 | 12 |
| Normal | 12 | 14 | 16 | 17 | 18 | 13 | 9 | 7 | 8 | 10 |
| Hard | 12 | 14 | 16 | 17 | 18 | 12 | 8 | 6 | 7 | 9 |

**The ticket** is $1 to $4. The visitors think a price fair by what there is to see: $1, and a dollar more for each 64 of draw. A higher ticket earns more that week.

**The park's name** starts at 128. Each week it falls by 2 if the ticket is above the fair price; if not, it falls by 1 if any animal is loose, sick or starving; if not, it stays where it is if any animal is hungry; if not, it rises by 1. An escape, a scare, a visitor hurt and a death (16) take it down at once.

## Money

At the end of each season the costs come out of the till: the rates, the hands' wages for each animal, the pens' upkeep, and interest of about 3% on the debt. What the till cannot pay goes on the debt. If the debt is then over the credit limit, the park closes.

Feed, mending, the vet, the wardens and compensation are paid as they fall, and go on the debt if the till is empty. Animals, pens and fences must be paid for from the till. The loan is borrowed and repaid $500 at a time. Every game starts with a debt of $3,000.

| Level | Cash at the start | Credit limit | Rates a season | Crowds at the worst | Visitors hurt before the park is shut | A storm, a week |
| --- | --- | --- | --- | --- | --- | --- |
| Easy | $2,500 | $12,000 | $200 to $750 | 9/16 | 4 | 6 in 256 |
| Normal | $1,500 | $12,000 | $300 to $1,000 | 7/16 | 3 | 10 in 256 |
| Hard | $1,500 | $10,000 | $300 to $1,000 | 6/16 | 2 | 16 in 256 |

## The end

The game ends when the bank closes the park, when the county shuts it, when 1934 is out, or when the player sells it (the last line of the books, chosen twice). A park that was sold is ranked by its worth like one still open, but no higher than COUNTY PRIDE: otherwise the best play would be to build fast and sell before the slump. Michael asked for a way to leave early, 2026-12-12.

The park is worth its cash, less its debt, plus each animal at its resale price and each built pen at half what it cost. The till holds no more than $99,990, and the park is counted as worth no more than that.

| Still open, and worth | Rank |
| --- | --- |
| less than nothing | IN THE RED |
| $0 or more | GETTING BY |
| $10,000 or more | FINE PARK |
| $30,000 or more | COUNTY PRIDE |
| $60,000 or more, with an animal in all five pens | WORLD FAMOUS |

A park that closed or was shut is ranked by the year: GONE IN 1925 to GONE IN 1934.

| Badge | For |
| --- | --- |
| DEBT FREE | Nothing owed at the end |
| NEVER SHORT | The till paid every season's costs in full |
| FULL PARK | An animal in all five pens at the end |
| NO ESCAPE | No animal ever got out |

## How the code players get on

`make balance`, 12 games each, normal level, with the numbers of 2026-12-30:

| Player | Still open | Worth, middle game | Escapes a game |
| --- | --- | --- | --- |
| Does nothing | 0 of 12 | | 0.2 |
| Stays at the first gate | 0 | | 1.0 |
| One pen, walks | 12 | $8,680 | 0.0 |
| Careful: buys nothing from 1929 to autumn 1932 | 12 | $69,410 | 0.7 |
| Careful, but slow to feed and mend | 12 | $59,590 | 2.1 |
| Careful, but very slow | 12 | $10,890 | 3.5 |
| Greedy: buys whenever the bank allows | 7 | $73,230 | 0.7 |
| Timid: borrows nothing more | 12 | $36,690 | 0.7 |
| Never mends a fence | 0 | | 28.9 |
| Mends very late, stays open in an escape | 0 (7 shut down) | | 15.8 |
| Mends very late, always calls the wardens | 3 | $3,110 | 29.2 |
| Feeds very late | 3 | -$5,880 | 0.5 |
| Charges the top price always | 0 | | 0.1 |

These players shop without walking to a gate. The players in `sims/plans.py` walk to every page, as a person must.

**The goal is a full park, 2026-12-30.** `plans.py` was written to look for a plan that beats the game, and found one: keep the three cheapest animals behind wire fences and buy no more. The big animals' wages were more than they brought in. Michael said the goal should be to fill the park. The middle game in 12, for players who walk:

| Animals kept | Easy, before | Easy, now | Normal, before | Normal, now | Hard, before | Hard, now |
| --- | --- | --- | --- | --- | --- | --- |
| Three cheapest | $85,180 | $61,355 | $57,000 | $36,615 | $46,430 | $28,300 |
| Five cheapest, bought cheapest first | $80,035 | over $99,000 | $34,030 | $68,950 | $10,550 | $45,630 |
| The same, then the stegosaur sold for the tyrannosaur | | over $99,000 | | $84,050 | | $67,825 |

What changed:

- The triceratops draws 17, not 20. Three cheap animals then draw 63, one short of a $2 ticket. The fourth animal earns it.
- The tyrannosaur draws 44, not 30, and the allosaur 28, not 26. A full park with the tyrannosaur in it earns a $3 ticket. If the animal left out is the stegosaur or the triceratops, it earns it even while one of the five is hungry.
- At $3, half the crowd pays, not 7 in 16, so a $3 ticket is worth having.
- The four biggest animals' hands cost less: $600, $800, $1,100 and $2,000 a season, not $800, $1,400, $1,800 and $2,600. The triceratops, the brachiosaur and the allosaur are $500 to $1,000 cheaper to buy.
- WORLD FAMOUS is only for a full park.

A slow player on hard is still better off without the tyrannosaur: 5 games in 12 stayed open with it, and 11 with the five cheaper animals. Borrowing to the bank's limit still closes nearly every park.

**The first retune, 2026-12-12.** Michael played the first cartridge and found it too tight: one pen never paid off its loan, and the park seemed always in debt. The code players agreed once a slower one was added: a player who fed and mended a little late closed every time. What changed:

- A hungry animal no longer costs the park's name; it only stops it rising. Starving, sickness and escapes still do.
- A hungry or sick animal hides a quarter of its draw, not half.
- Fences start stronger (wire 192, timber 224) and a weak one is half as likely to give way in a week.
- The iguanodon draws 28, so one pen earns about $8,700 over the ten years. The bigger animals draw less and their hands are paid less, so a full park earns about $28,000, not $54,000.
- The stalls were added the same day, at Michael's suggestion, to give the feel of a park: income that grows with the number of animals worth seeing. The animals' draws came down again to make room for it.

What this shows, and does not:

- A player who is a little slow now lasts on normal. One who is very slow lasts on easy. Neglect still closes the park: no feeding, no mending and overcharging all fail.
- The greedy player still closes within a few years. Borrowing to the limit leaves nothing for a thin winter.
- Several code players closed rich parks by buying the dearest animal in autumn, with winter's thin gate ahead. A person may do the same. The lesson is in the manual's tips.
- The code players do not show whether it is fun.

## The cartridge

`src/park.asm`, 32K with a Superchip. `make compare` holds it to the Python version: a code player works the park and the pages in Python, the same stick pushes and button presses go to the cartridge in an emulator, and the cartridge's memory is compared with the Python version after every tick.

- **The picture.** Each pen is a band of 28 lines. A band draws the pen's animal with one sprite, twice as wide as it is stored, and the keeper or an animal on the path with the other; when both are in one band they take turns, a frame each. The background is written twice a line, so the gate post and the fence can differ. The fence shows its state twice: by its colour, and by its rails, four when sound and fewer as it wears. The gate post is a missile, in the animal's colour, and a gauge of hunger: eight dots wide for a full animal, then four, two and one. A hungry animal is drawn grey, a starving one dark grey, and a sick one blinks.
- **Where an animal stands.** A fed animal walks up and down its pen, a hungry one waits at the gate, one whose fence may give way pushes at the fence, and a sick one stands still. This is for show: the rules do not know where an animal stands, and an escape is still a roll of the dice each week the fence is weak.
- **The queue.** Below the pens, one to six visitors stand at the gate, by last week's crowd. There are none when the path is cleared. This is for show: the rules do not use it.
- **The rules** run in slices over the four frames of a tick, one before the picture and one after it in each frame: the keeper; the path, scares and the week's gate money; the week's other sums; the loose animals and the wardens; the clock and the season's account; the money for the top line; and the stick.
- **The pages.** A new push left at a gate opens that pen's page (Michael found that a held stick opened it by accident, 2026-12-12); the books are reached from it. An escape opens the alarm page by itself. Time stops while a page is open.
- **Memory.** The pens' state and the accounts are in the console's own memory. The Superchip holds each band's plan for the picture, the fences' grades, sickness, and where a loose animal is.
- **Banks:** 0 the park's picture, 1 the rules, 2 the top line, 3 the title and the end screen, 5 the pages. Banks 4, 6 and 7 are empty.

Rough edges: there is no music; the badges on the end screen are worked out by the cartridge alone and are outside the comparison; one frame is a line too long when the end screen is left.

## Not decided

1. Whether animals in neighbouring pens affect each other. In this draft they do not.
2. Events beyond storms and sickness: a birth, a newspaper story.
3. Whether the keeper can hire a hand to feed.
4. Names. "Paddock" is a working title.
