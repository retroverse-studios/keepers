# To do when Michael has played a test cartridge and says yes

The rules of these games have changed in `games/`, and their pages still have the old cartridges and manuals. For each: change MANUAL.md as listed, run `make site` in the game's folder, take the page's pictures again, and check the page's own words. `site/build.py` makes every game's manual page, so change a MANUAL.md only when its cartridge goes up.

Paddock, Roadside, Junction, Island and Airfield went up on 2026-12-30.

## Junction, when its report code has been scanned

Publish *Eight Lines* with it. Michael has said yes to the guide: `python3 -B tools/eightlines.py publish` in the reports repo. These tips in MANUAL.md are wrong by the simulations. New words:

- **3:** "The town pays least for coal, grain and timber. Mark them KEEP and send them on to another station. Sell fish in the town."
- **8:** "Go to the nearest job first, a train or a washout. Do not walk back to the platforms to turn a train before you mend what is beside you. Never leave a washout."
- **9:** "Send mail to the farm and the forest in summer. Keep the autumn's grain for winter and spring. Coal pays most in winter, but keep it all for the port."
- **10:** "Pay the loan down whenever the till can spare it, and stay $2,000 under the bank's limit. In the slump you may still buy what earns, if the loan has room."
- **11:** "The Heavy engine comes out in 1894, when prices are poor. On easy and normal, buy one for the forest and one for the port at once. On hard, you can wait a year. Leave Goods engines at the mine and the farm."

## Roadside, when its guide and report code are ready

The guide is *Eight Towns*: `python3 -B tools/eighttowns.py publish` in the reports repo. These parts of MANUAL.md are wrong by the simulations. New words:

- **EXIT in the table of THE BOOKS:** "The town's sign on the bypass, $4,000. On sale from 1955. It does nothing until the bypass opens in 1957. From then on the road is about twice as busy as it would be without it."
- **2:** "Fill the street. Twelve buildings make the best town, and the last four bring more cars for all the others. Gas stations, diners and motels are what most cars want: have two or three of each."
- **6:** "From the fourth building, put a hand at every door, the garage and the curios shop too. A door without one keeps you from the shelves."
- **8:** "Build as soon as you can pay for it and still have about $1,500 in the till. Waiting for spring gains nothing, and waiting for summer loses."
- **9:** "Have the street full and the loan paid before 1957. Whatever you still owe then, you pay back from half the trade, or a quarter without the sign."
- **11:** "After the bypass, keep your hands if you have the exit sign and a full street. Without the sign, on normal and hard, let the hands go at the garage, the curios shops and the drive-in."
- **"Selling in 1956" under THE END:** "Selling in 1956, before the bypass, is right if you cannot buy the exit sign. With the sign, staying is worth more."

## Island, when the mended storms are approved

The test cartridge is `games/05-island/build/island-storms-test.bin`. `make site` there puts it on the page, and the reports repo's edition 2 of Island goes up with it. New words for MANUAL.md:

- **WEATHER, after "crosses one row":** "Any row is as likely as another."
- **6:** "A boat will be wrecked sooner or later, whichever shore it is on. A wall at the other end of its row protects it from one side only."
- **7:** "Hire hands only for squares more than two steps from the middle, and gather the near ones yourself."
- **9:** "Ask for the high tax whenever the mood is 80 or more." It is worth about $1,500 more than waiting for six weeks' food as well, and loses 2 or 3 games in 100 on normal and hard.
- **11, add:** "It costs about what it brings in."
