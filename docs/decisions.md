# Decisions for the series

Each row says what was chosen and what the choice is for. Michael made or agreed these on 2026-12-12 unless a row says otherwise.

| Decision | What it is for |
| --- | --- |
| Five games, one folder, one git repository, a subfolder per game | The games share code and rules. One repository keeps the shared code in one place, so a fix reaches all five. Deep Six is laid out the same way |
| The series is called Keepers | Michael's choice, over the first working title, Going Concern, which was accountant's jargon and fitted the island poorly. In each game the player keeps something: arcade, station, zoo, inn, island |
| Proposed, not agreed: in every game the player is a figure who walks to the work, as the arcade's attendant does | It would be what marks the series out from management games played with a pointer |
| What the series is for: to show that a 2600 can run the kind of management game people think needs a home computer | Michael's reason for starting it, 2026-12-12. Each game is its own game with its own ROM and page. They share no story or world, unlike Deep Six. The Keepers page makes the argument and links the five |
| Build the arcade first | Michael's choice. The other four stay as briefs until it plays |
| Superchip cartridge, 32K (type F4SC). No ARM chip, no 3E | Michael's choice. The Superchip is a part Atari sold in the 1980s. It adds 128 bytes of memory to the console's 128, which is enough for a small world and its accounts. An ARM chip would do the sums for the console, which he counts as cheating |
| A small world, about 18 to 30 places | 256 bytes cannot hold a big map, and a 2600 screen cannot show one clearly. A world the player can see whole needs no scrolling map and no second screen to find things |
| Horizontal bands, one colour each, drawn at high detail | The 2600 changes colour and shapes cheaply from one band of the screen to the next, and poorly within a line. Michael prefers fine one-colour pictures with dot shading to coarse colour |
| A Python version before the cartridge | The rules of a management game need tuning (prices, wages, how fast things wear out). That is quick in Python and slow in assembly. The cartridge is then tested against the Python version frame for frame, as Still Life is |
| Shared code is pulled out when the second game needs it, not designed ahead | Nobody knows yet which parts the games truly share. Writing the arcade first shows it |
| Free ROMs, no cartridges made. Each must run in Stella and on a Harmony cart | Michael's choice. It means the cartridge type is chosen for what suits the game, since nobody has to build the hardware |
| The Supercharger was weighed and turned down | Its 6K of memory has to hold the program as well as the game's data, where the Superchip cartridge has 32K for the program alone. If a later game needs more working memory, the next step is 3E, which Still Life already uses |
| Proposed, not agreed: NTSC first | Stella and most players default to it. PAL can follow |

## What the games are likely to share

The word "kernel" on the 2600 means only the code that draws the picture, line by line. The wider shared code is better called the engine.

| Part | Shared? |
| --- | --- |
| The frame: 262 lines, sync, reading the stick and switches | Yes. `shared/frame.inc` and `shared/pos.inc`, copied from Deep Six |
| Words and numbers in a 48-dot strip | Yes. Deep Six has one (`deep-six/shared/text48.inc`) to start from |
| Six different sprites in a row (`FLOOR_ROW` in the arcade's `src/floor.asm`) | Likely: Roadside's lots and Island's squares are the same job |
| Money: decimal sums, a monthly account, loans | Yes |
| The calendar: days, months, seasons, timed events | Yes |
| The scheduler, which cuts the sums into small jobs so no frame runs long | Yes |
| Menus, random numbers, sound effects | Yes |
| The picture kernel | Partly. All five draw bands, but what is inside a band differs, so expect a kernel per game built from common pieces |
| The rules of each world | No |

## Open

- Where the code is written: in this session, or by another model from a spec as Deep Six was.
- Whether a game can be saved. A SaveKey or a typed code are the two ways without an ARM chip.

## Published, 2026-12-12

The repository is `retroverse-studios/keepers` on GitHub. The site is `site/`, served by GitHub Pages at keepers.retroverse.studio: a series page and a page for each game that can be played, with the cartridge running in the browser. Games not yet built are cards marked coming soon. Extras for later are listed in `later.md`.

## No credits in the cartridge, 2026-12-12

Michael decided the cartridge carries no credit line for now. Two lines cannot name the people whose work came before, and a fair list is a bigger job than it looks. The acknowledgements are on the site and in `AI-USE.md`. The studio rule was changed the same day to match: the statement goes in the repo, on the landing page and in the manual, not in the cartridge.

## The arcade's sell decision, 2026-12-12

Michael asked for a ledger for each machine, to help decide when to sell one. The Superchip has no memory left for it (about 54 bytes wanted, 2 spare). What was agreed instead:

- A machine ages by its repairs: each one restores a little less. Two spare bits a machine hold the count.
- A machine's shop price falls with its pull, and it sells back for half of that month's price.
- Maintenance shows condition, repairs, pull and the sell price. The books show the whole arcade's money.
- Where a machine stands does not matter, beyond three children to an aisle. The manual is to say so.

A ledger for each machine would mean a move to the 3E cartridge type. Not planned.

## A sixth game, 2026-12-12

Michael asked for a sixth, and raised air traffic control. That is a different kind of game: orders given against the clock, with no money, nothing to build and no walking figure. Airfield takes its place: a country airstrip kept by a figure who walks out to the planes. The first table's "five games" is now six. Whether a 2600 air traffic control game already exists was not looked up.

## Junction's three choices, 2026-12-12

Michael agreed these before its rules were written.

| Choice | Why |
| --- | --- |
| The player is the stationmaster, and walks | The series' way of playing. It makes time the thing spent: a walk out to a breakdown leaves the other trains standing |
| Tracks are opened in a fixed order, not laid | Laying track freely needs a map the cartridge cannot hold or draw |
| Steam branch lines, 1890 to 1899, ten years at about a minute a season | A game of about 40 minutes, as the arcade is. A slump in the middle years gives it the arcade's shape: good years, lean years, and debt |

## One keeper, 2026-12-12

The walking figure is dressed the same in every game: brown cap, white shirt, blue trousers, dark shoes. Michael asked for this after seeing the stationmaster in plain white beside the arcade's attendant. The colours are the arcade attendant's. The size may differ: the attendant is 18 lines tall and the stationmaster 10, because a railway band also has to hold a track and an engine.

## Paddock's three choices, 2026-12-12

Michael chose these before its rules were written.

| Choice | Why |
| --- | --- |
| An escape is an alarm page, then a chase. The page stops time and offers three answers: stay open, clear the path, call the wardens. Unless the wardens are called, the keeper walks out and darts the animal | He liked a menu whose choices have consequences, and feared a third "walk to the broken thing" would repeat the first two games. The page is the decision and the walk is the action. The chase differs from a repair because the animal moves. Offering menu or walk as a setting was ruled out: two sets of rules to balance and check |
| Visitors are frightened and can be hurt, shown as a number. Nobody is eaten | The tone of the first two games. Enough visitors hurt and the county shuts the park |
| 1925 to 1934: an expedition brings animals back from a lost valley, and the crash of 1929 thins the crowds | Good years, lean years and debt, as in the first two games. Ten years at about a minute a season |

The picture, as described to him: five pens one above the other, one large animal in each, a fence that shows its wear, visitors on a path down one side and the keeper's lane down the other. No map and no pointer: he walks to a gate and pushes the stick in to open that pen's page.

Two smaller choices were made in the rules and are open to change: the park holds one of each kind of animal, and neighbouring pens do not affect each other.

## Roadside's first rules, 2026-12-13

Written before Michael had seen them, so each is a proposal until he agrees.

| Choice | Why |
| --- | --- |
| One screen of twelve lots, six on each side of the road. No scrolling | The series' rule of a small world seen whole. Six buildings in a row is what the arcade's kernel already draws, and scrolling a 48-dot strip was the brief's hard part |
| 1950 to 1959. The bypass is announced in 1955 and opens in 1957 | Good years, lean years and debt, as in the first three games. The two years' warning gives the player something to decide: stop building, and pay for an exit sign |
| The keeper serves the car at the door, and restocks. A hired hand serves but does not restock | A car that waits four seconds is the clock. It makes the walk matter, as the breakdowns, the trains and the fences do in the other games |
| A served car may make one second stop, next door or across the road | The brief's "a diner beside a motel does better". It makes where a thing is built a choice |
| Left out for now: night and day, houses, the rival town, the flood | A first cartridge with enough to do |

## Island walks, 2026-12-13

The brief described a game played in turns with a pointer. Michael chose, before the rules were written, that time runs on its own and the governor walks the island, as in the other four games.

The rest was written before he had seen it, so each is a proposal until he agrees.

| Choice | Why |
| --- | --- |
| Five rows of six squares, the two ends of each row shore. One player, one fixed island | The series' rule of a small world seen whole. Six things in a row is what the arcade's and Roadside's cartridges already draw |
| 1720 to 1729. Dry years and storms from 1726 to 1728 | Good years, lean years and debt, as in the other games |
| Farms, boats and workshops count up, are gathered by hand, and spoil if left | It makes the walk matter. A hired hand gathers, and only the governor mends |
| One cloud at a time, along one row. A sea wall stops a storm and is broken by it | A cloud the player can see coming, and one sprite to draw it with |
| Two ways to lose: debt, and the people's mood | The brief's "the governor is removed" |
| Left out for now: school, watchtower, raids, two players | A first cartridge with enough to do |

## Airfield's first rules, 2026-12-13

Michael asked for game 6 to be started. The brief's three open questions were answered as proposals: 1946 to 1955, one plane in the air at a time, and a hand who fuels and does nothing else.

One rule is not in the brief. A plane stays two weeks whatever is done for it. Without that, a keeper who fuels quickly never needs more than two parking places, and there is nothing to build towards.

The second draw of the random number that picks a plane's kind followed the first too closely, and no big plane ever came. The kind is now taken from the generator's other byte. The same fault could be in the other games wherever two draws are made in a row; it has not been looked for.

## Airfield's cartridge, 2026-12-13

Michael said Island needed a little tweak but would do as it was, and asked for game 6. He did not say what the tweak is.

The picture is three bands. The sky and the runway are one band, where one sprite is the plane coming in and the other is the keeper when he is out mowing. The runway is the background colour, changed line by line, and its colour shows how long the grass is. The apron is the row of six from the other games, with a bar under each plane for how much of its stay is left.

There is one way into the pages: a new press of the button where there is no work opens the shed. The shed leads to the list of things to build and to the books. The other games open a page for the thing the keeper stands at; here the field is built up as a whole, so there is nothing to stand at.

A plane that leaves is not shown taking off.

## Island's ranks and hard level, 2026-12-13

Michael said the tweak was to check the formulas for fairness and difficulty. Twenty games on each level by each code player showed two things, and he agreed to the changes.

| Found | Changed | Why |
| --- | --- | --- |
| Every plan that kept building reached the top rank, and a workshop island worth $15,000 more ranked the same as a farm island | TOWN needs $15,000 of worth and FREE PORT $30,000, as well as the people | So that how the money was handled shows in the rank |
| A careful player kept the hard island 20 times in 20 | Hard starts with $1,000, a credit limit of $6,000 and a due of $300 rising to $700 | A careful player who leaves the tax alone now keeps it 14 times in 20 |
| A high tax for ever ended every game in 1721, which looked like a trap | Nothing in the rules. A new code player taxes high while the mood is 80 or more and low under 50; it keeps the island and ends about $20,000 richer | The tax already worked as a store of goodwill. The first players only ever held one rate, so the table did not show it |

A low tax of $35 a head was tried and made the low rate safe on normal, but the cartridge keeps money in tens of dollars and an odd number of people at $35 does not come to a whole ten. The low rate stays at $30: it is for getting the mood back, and held for ever it runs out of money.

## Airfield: signs, a shed and the stores drawn, 2026-12-13

Michael played Airfield and could not tell what he was managing: what a plane wanted, what the blank part of the path did, or how much fuel and parts he had or had ordered. He asked for signs, a shed, and a bar or dots for each store, to cut the risk of running out and losing the field's name.

| Added | Why |
| --- | --- |
| A yellow sign over each parked plane: a drop for fuel, a spanner for mending | The want was shown only by a blinking bar, which did not say which want |
| The bar under a plane no longer blinks | The sign now says it; the bar means only the time left |
| A shed drawn at the left end of the path | So there is something on the field that the shed's page belongs to. The rules are unchanged: it still opens anywhere with no work |
| Parts as dots and fuel as a bar above the bottom line, with a thinner line under each for what is on order | The numbers were there but had to be read |
| A store flashes when it is low and nothing is on order | Fuel takes two weeks to come and parts three, so the warning has to come before the store is empty |

Only the picture changed. The rules and the Python version are as they were.

## Paddock: health dashes on each pen, 2026-12-13

Michael asked for a health sign on each pen: four dots or dashes at the top, green, turning red when the animal is sick, counting down the four weeks there are to call the vet.

| Added | Why |
| --- | --- |
| Four dashes at the gate end of each pen's top edge, green for a well animal | A sick animal only blinked, which said nothing about how long was left |
| Red when sick, with one fewer each week: four, three, two, one | The rules give four weeks before it dies, so each dash is a week |
| No dashes for an empty pen or an animal that is out | There is nothing in the pen to be well or sick |

Only the picture changed. The dashes are drawn with the background's second layer on two lines each pen already had, so the frame is no longer than before.

## Arcade: a report by QR code, and a plan that beats the game, 2026-12-30

Michael asked to start on Keepers with the QR reports he has in the studio's other games, Arcade first. The report's page is in the `reports` repo, at reports.retroverse.studio/arcade/, with simulated games. `games/01-arcade/tools/report.py` says what a link holds and what the cartridge would have to note. The cartridge does not make the code yet. It has no memory left for the notes, so it would have to move from the Superchip to 3E.

The report has the ledger for each machine that the Superchip had no room for. It showed a fault in the numbers, which had only been looked at one plan at a time before.

| Found | |
| --- | --- |
| An arcade of nothing but Silverballs, the cheapest machine, stays open 48 games in 48, sixteen on each level | Its middle game is worth $17,310 on easy, $10,830 on normal and $8,715 on hard, and ARCADE KING wants $8,000 |
| The player who buys the machine with the most pull stays open in 33 of the same 48 | Its middle game is worth $8,605 on easy, and less than nothing on normal and hard |
| A dearer Silverball, or one that fades sooner, does not mend it | Every other plan fills its floor with them, and all did worse when it was tried |

Michael said to retune it first. What was wrong, what changed and what it does are in `games/01-arcade/docs/02-balance.md`: a machine now brings in children by its pull above 3, a 50c price puts them off at the door as well, and machines and rent cost less. He had it put on the game's page the same day, and asked for the other five games to be searched for tricks in the same way.

## Paddock: the goal is to fill the park, 2026-12-30

A search for tricks in the other five games found that Paddock was best played with three cheap dinosaurs and wire fences. Every animal after that lost money. Michael said the goal should be to fill the park.

| Changed | Why |
| --- | --- |
| The triceratops draws less, the allosaur and the tyrannosaur more | A fourth animal earns a $2 ticket, and a full park with the tyrannosaur a $3 one |
| Half the crowd pays a $3 ticket, not 7 in 16 | It was hardly worth more than a $2 ticket |
| Lower wages for the four biggest animals, and lower prices for three of them | Their wages were more than they brought in |
| WORLD FAMOUS needs an animal in all five pens | The top rank should be for the goal |

The numbers before and after are in `games/03-paddock/docs/01-spec.md`. It went on the page the same day, when Michael had played it.

## Arcade: the cartridge makes its own report code, 2026-12-30

Michael said to fix all the cartridges and have the QR code working at the end of the game. Arcade is the first.

| Changed | Why |
| --- | --- |
| The cartridge is 32K of type 3E, not F4SC | The report needs a line for each machine bought, the takings of each month and more: about 1,000 bytes, and the QR code takes 1,300 while it is made. The Superchip adds 128. This goes back on the series' "no 3E" of the start. There is still no ARM chip: the console's own processor works the code out |
| The end screen has a menu: REPORT CODE and PLAY AGAIN | As in the studio's other games. Up and down choose and fire goes |
| Fire on the code goes back to the end screen | The code can be looked at again |
| A dark frame before the title and before a new game | The picture used to jump there |

The rules, the pictures and the sound are as they were, and `tools/compare.py` holds them to the Python version as before. It now goes on past the end of a game and checks the report's letters, message and squares too. `tools/strange.py` does that for made-up games that no one would play.

The code's screen and the code maker are in `shared/qr/`, for the other five games to use. Michael scanned the code and the report opened. The cartridge, the manual and *Eight Arcades*, the strategy guide, went on the game's page the same day.

## Airfield: the hand is paid on hiring, and the draws are fair, 2026-12-30

Michael said to fix all the cartridges. The search for tricks had found that the hand could be let go the day before pay day and hired again the day after.

| Changed | Why |
| --- | --- |
| The hand's $250 is paid on hiring, and then at each season's end for the next. Given notice, he works out his season | Nobody can have his work for nothing |
| The draws for mending, storms, fog and the air show are taken seven steps of the generator apart | One step only moves the bits along, so a plane's coming made it likelier to want mending: 25 in 100, not the 16 meant. Storms came in 12 weeks of 100, not 5 |
| A field that is sold ranks FLYING CLUB at best | AIR PARK and AIRPORT are for ten years served |

The best plan is now to build the field up, on every level. The numbers are in `games/06-airfield/docs/01-spec.md`.

**2026-12-30, Junction's tracks.** The plan hunt had found that one track with a Goods engine beat a full junction on normal and hard. Now a track costs less to open ($2,000, $2,700, $4,000), counts at the end for all it cost, and costs less to keep up. The ranks moved up to match. The best plan in the hunt has four tracks on every level. The slump is gentler on normal than it was. The figures are in `games/02-junction/docs/01-spec.md`. Michael played it and said it is fine, and it went on the page the same day.

**2026-12-30, Roadside's pay day and long street.** Two faults from the plan hunt: hands let go just before pay day worked for nothing, and eight buildings beat a full street of twelve. Now a hand is paid for any season he worked in, and pulling a building down gives back its half less his wages. One rule is new: each building after the eighth brings an eighth more cars. Changed prices alone did not make the last four lots pay. The drive-in earns more, and the motel and the garage less. A full street is now the best town the hunt has found, on every level. The figures are in `games/04-roadside/docs/01-spec.md`. Michael played it and said it is fine, and it went on the page the same day.

**2026-12-30, Island's tax and pay day.** Two tricks from the plan hunt: a high tax switched on only at pay day, and hands let go just before it. Now a new rate of tax starts with the next season, and a hand is paid a season's wage when hired. An island of nothing but workshops beat a varied one, so a workshop costs more and makes less. To give honest play back part of what that took, houses and sea walls have no upkeep, a sea wall costs $400, and hard has $8,000 of credit. A varied island with the tax set by the people's mood is now the best plan the hunt has found, on every level. The figures are in `games/05-island/docs/01-spec.md`. Michael played it and said it feels good, and it went on the page the same day.

**2026-12-30, Paddock's report.** The cartridge now makes the QR code of a finished game's report, as Arcade's does: type 3E, a menu of REPORT CODE and PLAY AGAIN after the end screen, and the rules as they were. Two edges of the report were settled on the way. An animal still loose when the game ends counts the weeks it had been out, and a debt over $20,470 is sent as $20,470. Michael scanned the code and the report opened. The cartridge, the manual and *Eight Parks*, the strategy guide, went on the game's page the same day.

**2026-12-30, Airfield's report.** The cartridge makes the QR code of a finished game's report: type 3E, the same menu after the end screen, and the rules as they were. Michael scanned the code and the report opened. The cartridge, the manual and *Eight Fields*, the strategy guide, went on the game's page the same day.

**2026-12-31, Island's storms.** No storm had ever crossed Island's last two rows: the draw for the row came one step after the draw that brought the cloud. The weather's draws are taken seven steps apart now, as Airfield's are, and every row is as likely. The chance of a storm in summer, autumn and winter was turned down a little, so that there are about as many as before. New settlers have a like fault, and that one stays: they come about once in six weeks, not the one in four its number says, and mending it would make every island about $15,000 richer. Michael played it and said it plays well, and it went on the page the same day.

**2026-12-31, Junction's report.** The cartridge makes the QR code of a finished game's report: type 3E, the same menu after the end screen, and the rules as they were. Michael scanned the code and the report opened. The cartridge, the manual with five tips put right, and *Eight Lines*, the strategy guide, went on the game's page the same day.

**2026-12-31, Roadside's report.** The cartridge makes the QR code of a finished game's report: type 3E, the same menu after the end screen, and the rules as they were. Michael scanned the code and the report opened. The cartridge, the manual with its advice put right, and *Eight Towns*, the strategy guide, went on the game's page the same day.

**2026-12-31, Island's report.** The cartridge makes the QR code of a finished game's report: type 3E, the same menu after the end screen, and the rules as they were. Michael scanned the code and the report opened. The cartridge, the manual and *Eight Islands*, the strategy guide, went on the game's page the same day. All six games now have a report, a guide and a code, and none is a Superchip cartridge any more.

## All six: "Open my report" in the browser player, 2026-12-31

Someone playing in the browser had to find a phone and scan their own screen. Now a button appears under the screen when the game is over, and opens the same report. Michael asked whether it could tell when that is: the page looks at the byte that says so twice a second.

- **The cartridge makes the letters, not the page.** The page takes the memory as the game ends and gives it to a second console, with no picture or sound, in a worker of its own. That one goes on to the end screen, presses fire on REPORT CODE and stops when the letters are there. It takes about a second, and the player's own game is not touched. So there is one packer for each game and not two.
- **A plain link.** It is shown when the letters are ready, so no browser takes it for a pop-up. It stays until the next game ends.
- **The addresses come from the build.** `make site` writes `report.json` from the cartridge's symbols, because they move whenever the cartridge changes.
