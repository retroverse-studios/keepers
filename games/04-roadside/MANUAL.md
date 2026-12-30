# ROADSIDE
### Keepers, game 4 · Game Program Instructions · RetroVerse Studios · For the Atari 2600

![The town: buildings on both sides of the highway, cars pulled in on the roadside and the keeper beside one](../../site/roadside/pictures/street.png)

*Serve the car at the door before it drives on.*

---

<!-- The history section below was written from general knowledge, not from looked-up sources. -->

## THE STORY

It is the spring of 1950. You own a gas station on a two-lane highway, and you owe the bank $3,000. There are eleven empty lots along the road, six across from you and five beside you.

People are driving further every year. A car that turns off the road wants something: fuel, a meal, a bed, a repair, something to take home, something to do. If your town has it, the car pulls in and waits. It does not wait long.

For seven years the road gets busier. In 1955 the state announces a bypass. In 1957 it opens, and most of the traffic goes with it.

Your job is to still be open on the last day of 1959.

## GETTING STARTED

1. Put the cartridge in and switch on. On a flash cartridge or in an emulator, the file is `road.bin`. It is a 32K cartridge with memory of its own (type 3E) for NTSC consoles.
2. Plug a joystick into the left port.
3. On the title screen, push the stick **up or down** to choose a line and **left or right** to change it:
   - **LEVEL**: easy, normal or hard. SELECT also changes it.
   - **SOUND**: on or off.
4. Press the **fire button** to start.

![The title screen](../../site/roadside/pictures/title.png)

## THE TOWN

The highway runs across the middle of the screen. There are six lots on the far side of it, at the top, and six on the near side, at the bottom. Between the lots and the road, on each side, is the roadside: where you walk, and where cars pull in.

Along the top are the season, the year and the cash in the till.

| Stick | What you do |
| --- | --- |
| Left or right | Walk along the roadside |
| Up, on the near side | Cross the road to the far side |
| Down, on the far side | Cross back |
| Fire, with a car beside you | Serve it. It pays, and drives on |
| Fire, with no car there | Restock the building you stand at |
| Toward the buildings, pushed afresh | Open the page of the lot you stand at. That is down on the near side and up on the far side. A stick held from crossing the road does not open it: let go and push again |

You do one job at a time and cannot stop one once it has begun.

**That is the heart of the game.** A car waits four seconds. You are one person, on one side of the road at a time, and crossing takes half a second. Every building you add is another door to get to.

## READING THE TOWN

- **A car on the roadside** is waiting at the building behind it. When it has about a second and a half left it starts to blink.
- **The green bar** beside a building is its stock: four dots when it is full, fewer as it sells. Every car served takes one from the stock.
- **A building that blinks** has sold out. No car will stop there until you restock it.
- **A white dot** beside a building means a hired hand works there.
- **The cars on the road** are passing through. They are there for show.

A short low note sounds when a car pulls in, and a falling one when a car gives up and leaves.

## THE BUILDINGS

| Building | On sale from | Costs | A car pays | Holds | Restocking, for each car served | A hand, a season | Upkeep, a season |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Gas station | 1950 | $1,500 | $40 | 12 | $10 | $150 | $100 |
| Diner | 1950 | $2,500 | $70 | 10 | $30 | $200 | $100 |
| Motel | 1950 | $3,500 | $100 | 8 | $50 | $250 | $150 |
| Garage | 1951 | $3,500 | $150 | 6 | $80 | $300 | $150 |
| Curios | 1951 | $2,000 | $50 | 12 | $20 | $150 | $100 |
| Drive-in | 1953 | $7,000 | $160 | 16 | $50 | $350 | $300 |

Most cars want fuel, then a meal, then a bed. Families travel in summer, and more of them want a bed and a film. In winter nobody stops for curios or the drive-in, and more cars need a garage.

A car that wants something your town does not have drives on, and thinks no worse of you. A car that finds the one building it wanted sold out drives on and tells people.

**The second stop.** About half the cars you serve want one thing more. They look next door, on either side, and straight across the road. If what they want is there, they pull in there and wait again. So a diner beside a motel earns more than the same two at opposite ends of town, and a street of gas stations earns little.

## A LOT'S PAGE

Push the stick toward the buildings, afresh, and the page of the lot you stand at opens. Time stops while a page is open. Up and down choose a line and fire does it.

**At an empty lot** the page shows a building you could put there: what it costs, what a car pays and what a hand's wages are. Left and right, or NEXT KIND, turn to the next building on sale.

![An empty lot's page](../../site/roadside/pictures/build.png)

| Line | What it does |
| --- | --- |
| BUILD THIS | Builds it, if the till has the money. It opens fully stocked |
| NEXT KIND | The next building on sale |
| SEE BOOKS | The books |
| BACK TO WORK | Closes the page |

**At a building** the page shows its stock, what a car pays there and a hand's wages.

![A building's page](../../site/roadside/pictures/lot.png)

| Line | What it does |
| --- | --- |
| HIRE A HAND | A hand serves every car at this building, about two-thirds of a second after it pulls in. He is paid at the end of every season he has worked in, busy or not, even if you have let him go by then. He does not restock: that is still your walk. The line becomes LET HAND GO |
| SELL | Pulls the building down for half what it cost, less the wages of a hand who worked there this season. Not while a car is at its door, and not your last building |
| SEE BOOKS | The books |
| BACK TO WORK | Closes the page |

## THE BOOKS

![The books](../../site/roadside/pictures/books.png)

The books show the cash, the debt, what this season will cost, what has been taken so far this season, the town's name and what the town is worth.

| Line | What it does |
| --- | --- |
| BORROW $500 | Up to the credit limit |
| REPAY $500 | |
| SIGN | A billboard out on the highway: $1,000, and $200 a season. Each brings about a sixteenth more cars. Three at most |
| EXIT | The town's sign on the bypass, $4,000. On sale from 1955. It does nothing until the bypass opens in 1957. From then on the road is about twice as busy as it would be without it |
| GO BACK | Back to the lot's page |
| SELL TOWN | Sells up and ends the game. Choose it twice: the first time the line turns orange |

## THE TOWN'S NAME

The town has a name, from 0 to 99, shown in the books. It starts at 50. It is the chance that a passing car turns off at all, so it matters as much as the traffic.

- A week in which you served at least one car and lost none raises it a little.
- A car that waits and is not served takes it down.
- A car that finds what it wanted sold out takes it down, by less.

## THE ROAD

Summer is the busy season: half as busy again as spring and autumn, and three times as busy as winter. Now and then there is a holiday week with twice the traffic.

The road gets busier each year to 1956, when it carries twice what it did in 1950. When the bypass opens in 1957 it drops to a quarter of that, and stays there. With the exit sign it drops to a half.

A long street is worth turning off for. Each building after the eighth brings an eighth more cars, so a full street of twelve brings half as many again.

## MONEY

At the end of each season the costs come out of the till:

- the rates on the town, which rise for the first five years;
- the wages of each hand who worked that season;
- the upkeep of each building and billboard;
- interest of about 3% on the debt.

What the till cannot pay goes on the debt. **If the debt is then over the credit limit, the bank closes the town.**

Restocking is paid for as you do it. Buildings and signs must be paid for from the till, so to buy on credit you borrow first.

| Level | Cash at the start | Credit limit | The road after the bypass |
| --- | --- | --- | --- |
| Easy | $2,500 | $12,000 | A third; with the sign, over a half |
| Normal | $1,500 | $12,000 | A quarter; with the sign, a half |
| Hard | $1,500 | $10,000 | A fifth, on a road a tenth quieter all through; with the sign, under a half |

## THE END

The game ends when the bank closes the town, when you sell it, or when 1959 is out. The town is worth its cash, less its debt, plus half the cost of every building, billboard and exit sign.

![The end screen](../../site/roadside/pictures/end.png)

| Still open, and worth | Rank |
| --- | --- |
| less than nothing | IN THE RED |
| $0 or more | GETTING BY |
| $15,000 or more | PROPER TOWN |
| $40,000 or more | COUNTY SEAT |
| $75,000 or more | BOOM TOWN |

A town the bank closed gets one rank: BANK TOOK IT.

| Badge | For |
| --- | --- |
| DEBT FREE | Nothing owed at the end |
| NEVER SHORT | The till paid every season's costs in full |
| FULL STREET | A building on all twelve lots |
| EVERY KIND | At least one of each of the six buildings |

A town you sold is ranked the same way, by what it was worth on the day, but it cannot be BOOM TOWN: that is kept for a town kept the ten years. Selling in 1956, before the bypass, is right if you cannot buy the exit sign. With the sign, staying is worth more.

Under them is a menu. Push the stick **up or down** to choose, and press **fire**:

| Line | What it does |
| --- | --- |
| REPORT CODE | Shows the report of your town as a square code |
| PLAY AGAIN | Back to the title screen |

## THE REPORT ON YOUR PHONE

Choose REPORT CODE and wait about four seconds while the code settles. Point your phone's camera at it and open the address it finds. Fire goes back to the end screen, and you can look at the code again.

![The code](../../site/roadside/pictures/code.png)

The code above works. It is from a game a program played.

The report opens as a postcard from your town, with the buildings on your lots under its name. It has:

- the street lot by lot, when each building went up and when it had a hand;
- the takings, season by season, and the bills;
- what each building and its hand earned;
- the cars, and what became of them;
- the road, the signs and the town's name;
- what is worth another look;
- a logbook of the ten years in words.

You can give the town a name, save the report, print it or keep it as a PDF. Saved towns can be sorted and compared.

The code holds the game and nothing about you. The cartridge packs the whole report into the address, after the #, and that part is never sent to the site. A report you save stays in your own browser.

After a long game with a full street, not everything fits. Then the till, the loan and the name are given for every second year, and the report says so.

You can look at [eight finished games](https://reports.retroverse.studio/roadside/samples.html), and read [*Eight Towns*](https://keepers.retroverse.studio/roadside/eight-towns.html), the strategy guide made from them.

## CONSOLE SWITCHES

- **RESET** goes back to the title screen.
- **SELECT**, on the title screen, changes the level.
- The difficulty and TV-type switches are not used.

## TIPS

1. One gas station gets by and no more. Borrow early and build a diner next door.
2. Fill the street. Twelve buildings make the best town, and the last four bring more cars for all the others. Gas stations, diners and motels are what most cars want: have two or three of each.
3. Build unlike things side by side and face to face. The second stop is money for no extra traffic.
4. Restock when you are passing and no car is waiting. A sold-out building costs the town's name.
5. Three buildings are about as many as one pair of legs can serve. After that, hire.
6. From the fourth building, put a hand at every door, the garage and the curios shop too. A door without one keeps you from the shelves.
7. Stay on the side of the road where the cars without a hand are. Crossing is the slowest thing you do.
8. Build as soon as you can pay for it and still have about $1,500 in the till. Waiting for spring gains nothing, and waiting for summer loses.
9. Have the street full and the loan paid before 1957. Whatever you still owe then, you pay back from half the trade, or a quarter without the sign.
10. Buy the exit sign. It is the dearest thing in the books and the best.
11. After the bypass, keep your hands if you have the exit sign and a full street. Without the sign, on normal and hard, let the hands go at the garage, the curios shops and the drive-in.

## THE HIGHWAY AND THE BYPASS

The town is invented. The road it stands on is not.

After the war Americans bought cars in great numbers and took to the road in them. The old two-lane highways ran through the middle of every town on the way, and the towns grew a new kind of main street to meet them: gas stations, diners, motor courts, souvenir stands shaped like whatever would make a driver slow down, and from the late 1940s the drive-in cinema.

In 1956 the United States began building its Interstate Highways: wide, fast roads with no cross traffic, which went round towns and not through them. A town that was bypassed could lose most of its passing trade in a season. Some had an exit and a sign and kept a part of it. Many did not, and the buildings stood empty by the old road for years.

The game's bypass opens in 1957. The lesson is the one in Junction and Paddock: the towns that came through owed least when the traffic stopped.

## A TOWN ON THE 2600

The Atari 2600 was built in 1977 to play bat-and-ball and tank games. It has 128 bytes of memory, no picture memory at all, and two sprites. A management game wants many things on screen, pages of numbers and a lot of sums.

**Twelve buildings and two sprites.** The console draws the picture a line at a time as the TV's beam crosses the screen. A row of six buildings is made from the two sprites, each set to be drawn three times across the line, and each given a new shape in the moment after the beam has drawn one copy and before it reaches the next. The same is done again lower down the screen for the other side of the road.

**The roadside.** The keeper is one sprite. The waiting cars share the other: the console can draw a sprite two or three times at set distances, which covers most ways cars can be parked. When it cannot, the cars take turns, a frame each.

**Stock and hands.** The marks beside the buildings are drawn with the background, which is 40 blocks wide. A lot is four blocks, so a stock gauge has four steps. The console repeats the left half of the background on the right, so the program changes it half-way across each line.

**Words and numbers.** The console has no letters. The pages use a well-known method that draws the two sprites three times each, close together, and changes their shapes as the beam passes, to make a line of twelve characters.

**Memory.** This cartridge brings 4,096 bytes more. Its type, 3E, is one the 2600's own programmers worked out, many years after the console was new. The game itself needs 128 of them, for the twelve lots. The rest are for the report: the notes it takes as you play, and the code.

**Sums.** The rules are done a slice at a time in the gaps before and after each picture: the keeper, then one side of the road, then the other, then the road and the calendar. The picture never has to wait for them.

None of these methods is new. They were worked out and written up over many years by the people who program the 2600, then and now, and this cartridge leans on what they published.

## ABOUT THIS CARTRIDGE

Roadside is the fourth of the Keepers games, six management games for the Atari 2600. In each you keep something going. The series is at [keepers.retroverse.studio](https://keepers.retroverse.studio/).

The series idea and the game ideas are Michael Borck's. The rules, the code, the pictures, the sound, the test tools and this manual were developed with the help of generative AI models, working under his direction. The full account is in [AI-USE.md](https://github.com/retroverse-studios/keepers/blob/main/AI-USE.md).

This is an early build. The numbers were tuned with code players, and will change with play.

The people who know the 2600 are the ones who have programmed it for decades and written down how. Michael is a long-time watcher of that scene who makes things with AI. More of his 2600 work is at [2600.retroverse.studio](https://2600.retroverse.studio/) and [worlds.retroverse.studio](https://worlds.retroverse.studio/), and the method is described in the book [*Design the Game, Direct the AI*](https://michael-borck.github.io/design-the-game-direct-ai/).

Code under the MIT licence. Text © Michael Borck, CC BY-NC 4.0. Atari and Atari 2600 are trademarks of Atari Interactive, Inc. This is an independent project, not made or endorsed by Atari.
