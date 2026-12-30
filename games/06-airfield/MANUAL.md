# AIRFIELD
### Keepers, game 6 · Game Program Instructions · RetroVerse Studios · For the Atari 2600

![The field: a plane coming in over the runway, six parking places with planes and hangars, and the keeper on the path below](../../site/airfield/pictures/field.png)

*Fuel them, mend them, and keep the grass down.*

---

<!-- The history section below was written from general knowledge, not from looked-up sources. -->

## THE STORY

It is the spring of 1946. You have taken the lease on a country airstrip: a grass runway, two places to park a plane, a small fuel tank, a shed and a debt of $3,000.

Planes land and park. You walk to each one, fuel it, and mend it if it came in with trouble. Every few weeks you walk out and mow the runway. With the money you add parking places, a bigger tank, a longer runway and hangars.

Flying is busy until 1950. From 1951 it falls away: by 1953 about a third as many planes come, and the last two years are little better. The bills stay the same.

Your job is to still hold the lease on the last day of 1955.

Nobody gives orders to planes in the air. The work is on the ground.

## GETTING STARTED

1. Put the cartridge in and switch on. On a flash cartridge or in an emulator, the file is `field.bin`. It is a 32K cartridge with memory of its own (type 3E) for NTSC consoles.
2. Plug a joystick into the left port.
3. On the title screen, push the stick **up or down** to choose a line and **left or right** to change it:
   - **LEVEL**: easy, normal or hard. SELECT also changes it.
   - **SOUND**: on or off.
4. Press the **fire button** to start.

![The title screen](../../site/airfield/pictures/title.png)

## THE FIELD

From the top of the screen: the sky, the runway, the apron with its parking places, and the path where you walk.

The top line shows the season, the year and the cash in the till. The bottom line shows the boxes of parts in the shed, the field's name among pilots, and the fuel in the tank: `P02 N128 F24` is 2 boxes of parts, a name of 128 and 24 units of fuel.

**The stores, drawn.** Just above the bottom line the same two stores are drawn, so you can see them without reading. On the left, a grey dot for each box of parts. On the right, an orange bar for the fuel: a full bar is a full tank, whatever size the tank is. Under each, a thinner, darker line shows what is on order and has not come yet. **When a store is low and nothing is on order, it flashes:** the fuel at half a tank or less, the parts at one box or none. That is the time to open the shed.

The small building at the left end of the path is the shed. It is there to look at; you can open it from anywhere on the field.

| Stick | What you do |
| --- | --- |
| Left, right | Walk along |
| Up | Walk out to the runway |
| Down | Walk back to the apron |
| Fire, below a plane that came in with trouble | Mend it |
| Fire, below a plane that wants fuel | Fuel it |
| Fire, on the runway | Mow |
| Fire, pressed afresh, where there is no work to do | Open the shed |

You do one job at a time and cannot stop one once it has begun.

| Job | Takes | Uses | Pays |
| --- | --- | --- | --- |
| Fuel | Under a second | Fuel from the tank | $30 a unit |
| Mend | Nearly three seconds | One box of parts | See the planes' table |
| Mow | A second and a half | | |

## PLANES

One plane at a time comes in. It crosses the sky, lands, pays its landing fee and parks at a free place.

| Plane | Needs | Landing fee | Fuel it takes | A repair pays | A stay in a hangar |
| --- | --- | --- | --- | --- | --- |
| Light | Any runway | $30 | 4 | $150 | $50 |
| Twin | Long grass | $60 | 8 | $200 | $80 |
| Liner | Paved | $120 | 12 | $350 | $140 |

**Every plane wants fuel.** About one in six comes in with trouble, shown as smoke over its nose. That one must be mended first, then fuelled.

**A yellow sign over a plane shows what it still wants:** a drop for fuel, a spanner for mending. A plane with no sign has what it came for.

**A plane stays two weeks, about eight seconds, whatever you do.** The bar under it shows how much of its stay is left. A plane that has what it came for sits out its stay and leaves. If it stood in a hangar, it pays for that as it goes.

**A plane that leaves without what it came for costs the field's name 4**, and a low falling note sounds.

Because a place is taken for two weeks, two places can serve one plane a week. A plane that finds every place taken flies on, and you lose only its money.

**How many come** depends on the season, the year and the name. Summer has twice spring's flying and winter a third. The name runs from 0 to 255 and starts at 128. It rises by 1 in a week when a plane was seen to and none was let down.

**Which kind comes** depends on the runway. On the first runway all are light. On long grass, six in sixteen are twins. On a paved runway, six in sixteen are twins and four are liners.

## THE RUNWAY

The grass grows every week: fastest in summer, not at all in winter. A storm leaves it rougher still. The runway is drawn pale when it is mown, greener when it has grown, and **dark and blinking when it is too long**. Then planes are turned away, and each one costs the name 2.

One mowing takes off about two weeks of summer growth. A paved runway never needs mowing.

**Fog** closes the field for a week, and the sky turns grey. It comes seldom in spring, never in summer, now and then in autumn, and about one week in five in winter.

**An air show** comes about one summer week in thirteen, and brings twice the planes.

## THE SHED

Press fire afresh where there is no work, and the shed opens. Time stops while a page is open. Up and down choose a line and fire does it.

![The shed](../../site/airfield/pictures/shed.png)

| Line | What it does |
| --- | --- |
| FILL | Orders enough fuel to fill the tank, at $10 a unit, paid for now. The tanker comes in two weeks. The line then reads FUEL ON WAY |
| PARTS $200 | Orders four boxes of parts. They come in three weeks |
| HIRE $250 | Hires a hand. You pay for this season now, and for the next one as each season ends. He fuels any plane that needs only fuel, a second and a half after it parks. He does not mend or mow. The line becomes LET HAND GO |
| LET HAND GO | He works to the end of the season he is paid for, and then leaves. Until then the line reads KEEP HAND ON, which costs nothing |
| BUILD | The list of things to build |
| SEE BOOKS | The books |
| BACK TO WORK | Closes the page |

## BUILDING

![The list of things to build](../../site/airfield/pictures/build.png)

The page shows one thing at a time, what it costs and how much of it you have. Left and right, or NEXT KIND, turn to the next.

| Thing | Costs | What it does | Upkeep, a season |
| --- | --- | --- | --- |
| New place | $1,500 | One more parking place, up to six | $100 |
| Hangar | $2,000 | Goes over the next place from the left. A plane parked there pays for its stay | $200 |
| Bigger tank | $2,000, then $4,000 | The tank holds 24 units, then 48, then 96 | $100 a size |
| Long runway | $4,000 | Twins can land | $300 |
| Paved runway | $9,000 | Liners can land, and no more mowing | $1,000 |

Things must be paid for from the till, so to build on credit you borrow first.

## THE BOOKS

![The books](../../site/airfield/pictures/books.png)

The books show the cash, the debt, what this season will cost, what has been taken this season, and what the field is worth.

| Line | What it does |
| --- | --- |
| BORROW $500 | Up to the credit limit |
| REPAY $500 | |
| GO BACK | Back to the shed |
| SELL LEASE | Gives up the field and ends the game. Choose it twice: the first time the line turns orange |

## MONEY

At the end of each season the costs go out:

- the lease, $300 a season in 1946, rising by $100 a year to $800;
- the upkeep of everything built;
- the hand's wages for the season to come, if you are keeping him;
- interest of about 3% on the debt.

What the till cannot pay goes on the debt. **If the debt is then over the credit limit, the bank takes the field.**

| Level | Cash at the start | Credit limit | The lean years |
| --- | --- | --- | --- |
| Easy | $2,500 | $12,000 | Flying falls by about a half |
| Normal | $1,500 | $12,000 | Flying falls to about a third |
| Hard | $1,500 | $10,000 | Less flying all through, and a deeper fall |

## THE END

The game ends when the bank takes the field, when you sell the lease, or when 1955 is out.

![The end screen](../../site/airfield/pictures/end.png)

The field's worth is the cash, less the debt, plus half of what was spent on building.

| Still holding the lease, and worth | Rank |
| --- | --- |
| less than nothing | IN THE RED |
| something | GETTING BY |
| $10,000 | FLYING CLUB |
| $18,000 | AIR PARK |
| $30,000 | AIRPORT |

A keeper who sold the lease is ranked the same way, on the day, but no higher than FLYING CLUB. AIR PARK and AIRPORT are kept for ten years served.

| Badge | For |
| --- | --- |
| DEBT FREE | Nothing owed at the end |
| NEVER SHORT | The till always paid the season's costs |
| FULL APRON | Six parking places |
| PAVED | A paved runway |

Under them is a menu. Push the stick **up or down** to choose, and press **fire**:

| Line | What it does |
| --- | --- |
| REPORT CODE | Shows the report of your field as a square code |
| PLAY AGAIN | Back to the title screen |

## THE REPORT ON YOUR PHONE

Choose REPORT CODE and wait about four seconds while the code settles. Point your phone's camera at it and open the address it finds. Fire goes back to the end screen, and you can look at the code again.

![The code](../../site/airfield/pictures/code.png)

The code above works. It is from a game a program played.

The report opens as your field seen from the air. It has:

- what you built, season by season, over the takings and the costs;
- the planes that landed, and the ones that flew on;
- where the money came from, and where it went;
- what each parking place, each hangar, the runway and the hand brought in;
- what is worth another look;
- a logbook of the ten years in words.

You can give the field a name, save the report, print it or keep it as a PDF. Saved fields can be sorted and compared.

The code holds the game and nothing about you. The cartridge packs the whole report into the address, after the #, and that part is never sent to the site. A report you save stays in your own browser.

After a long game with everything built, not everything fits. Then the till and the loan are shown for every second year, and the report says so.

You can look at [eight finished games](https://reports.retroverse.studio/airfield/samples.html), and read [*Eight Fields*](https://keepers.retroverse.studio/airfield/eight-fields.html), the strategy guide made from them.

## CONSOLE SWITCHES

- **RESET** goes back to the title screen.
- **SELECT**, on the title screen, changes the level.
- The difficulty and TV-type switches are not used.

## TIPS

1. Order fuel when a quarter of the tank is gone. It takes two weeks to come, and a plane only stays two. The bar flashes at half a tank, and on a busy field that is late.
2. Keep a box of parts in the shed. A plane with trouble that cannot be mended leaves unhappy, and takes its fuel money with it.
3. Mend first. A mended plane still has to be fuelled before its stay runs out.
4. Mow when no plane is waiting. In summer that means every two or three weeks.
5. Build parking places before anything else. A long runway with two places to park earns little.
6. Hire the hand when you have four places or more. You cannot reach six planes and the runway on your own. Hire early in a season, because you pay for all of it. Let him go every autumn and hire him again in spring.
7. Hangars pay only when planes park in them, and planes park from the left. Build two or three, after everything else. Six do not earn back what they cost.
8. Keep a season's costs in the till before you build. The costs come whether planes do or not.
9. Have the field finished by the end of 1950, and then pay the debt down. The lean years are at their worst in 1953, and the flying never comes all the way back.
10. A paved runway costs $1,000 a season to keep. It pays on every level once the places and the bigger tank are there. Do not pave with the last of the loan: keep the season's costs in the till.

## SMALL FIELDS AFTER THE WAR

The field, its keeper and its pilots are invented. The years are not.

When the Second World War ended, a great many people had learned to fly, and the factories that had built trainers by the thousand turned to small planes for private owners. War-surplus aircraft were sold off cheaply. For a year or two it looked as if a plane might become something a family owned, as it owned a car, and small grass fields opened to serve them: a strip, a fuel pump, a shed, and someone who could mend an engine.

It did not last. Flying cost more and took more skill than the advertisements said, and the sales of light planes fell away within a few years of the peak. Many small fields closed or went back to farmland. The ones that lasted had a flying club, a crop-spraying business, a mechanic with a good name, or a lease they could afford.

The game puts the lean years from 1951, later than the real fall. The lesson is the one in the other five games: the fields that came through owed least when the flying fell off.

## A FIELD ON THE 2600

The Atari 2600 was built in 1977 to play bat-and-ball and tank games. It has 128 bytes of memory, no picture memory at all, and two sprites. A management game wants many things on screen, pages of numbers and a lot of sums.

**The sky and the runway.** The console draws the picture a line at a time as the TV's beam crosses the screen. In the top part of the picture one sprite is the plane coming in and the other is the keeper, when he is out on the runway. The runway itself is only the background colour, changed from line to line, so it costs nothing to draw and can show how long the grass is.

**Six planes from two sprites.** Lower down, the same two sprites become the six parking places. Each is set to be drawn three times across the line, and each is given a new shape in the moment after the beam has drawn one copy and before it reaches the next.

**The bars.** The bars under the planes are drawn with the background's second layer, which is 40 blocks wide. A parking place is four blocks, so a bar has four steps. The console repeats the left half of that layer on the right, so the program changes it half-way across each line. The dots and the bar for the stores are drawn the same way. There the console is also told to colour the left half of that layer like one player and the right half like the other, which is how parts and fuel get a colour each on the same line.

**Words and numbers.** The console has no letters. The two status lines and the pages use a well-known method that draws the two sprites three times each, close together, and changes their shapes as the beam passes, to make a line of twelve characters.

**Memory.** This cartridge brings 4,096 bytes more. Its type, 3E, is one the 2600's own programmers worked out, many years after the console was new. The game itself needs 128 of them. The rest are for the report: the notes it takes as you play, and the code.

**Sums.** The rules are done a slice at a time in the gaps before and after each picture: the keeper, then the six parking places, then the sky and the week, then the season's account. The picture never has to wait.

None of these methods is new. They were worked out and written up over many years by the people who program the 2600, then and now, and this cartridge leans on what they published.

## ABOUT THIS CARTRIDGE

Airfield is the sixth and last of the Keepers games, six management games for the Atari 2600. In each you keep something going. The series is at [keepers.retroverse.studio](https://keepers.retroverse.studio/).

The series idea and the game ideas are Michael Borck's. The rules, the code, the pictures, the sound, the test tools and this manual were developed with the help of generative AI models, working under his direction. The full account is in [AI-USE.md](https://github.com/retroverse-studios/keepers/blob/main/AI-USE.md).

This is an early build. The numbers were tuned with code players, and will change with play.

The people who know the 2600 are the ones who have programmed it for decades and written down how. Michael is a long-time watcher of that scene who makes things with AI. More of his 2600 work is at [2600.retroverse.studio](https://2600.retroverse.studio/) and [worlds.retroverse.studio](https://worlds.retroverse.studio/), and the method is described in the book [*Design the Game, Direct the AI*](https://michael-borck.github.io/design-the-game-direct-ai/).

Code under the MIT licence. Text © Michael Borck, CC BY-NC 4.0. Atari and Atari 2600 are trademarks of Atari Interactive, Inc. This is an independent project, not made or endorsed by Atari.
