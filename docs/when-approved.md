# To do when Michael has played a test cartridge and says yes

The rules of these games have changed in `games/`, and their pages still have the old cartridges and manuals. For each: change MANUAL.md as listed, run `make site` in the game's folder, take the page's pictures again, and check the page's own words. `site/build.py` makes every game's manual page, so change a MANUAL.md only when its cartridge goes up.

Paddock, Roadside, Junction, Island and Airfield went up on 2026-12-30.

## Roadside, when its guide and report code are ready

The guide is *Eight Towns*: `python3 -B tools/eighttowns.py publish` in the reports repo. These parts of MANUAL.md are wrong by the simulations. New words:

- **EXIT in the table of THE BOOKS:** "The town's sign on the bypass, $4,000. On sale from 1955. It does nothing until the bypass opens in 1957. From then on the road is about twice as busy as it would be without it."
- **2:** "Fill the street. Twelve buildings make the best town, and the last four bring more cars for all the others. Gas stations, diners and motels are what most cars want: have two or three of each."
- **6:** "From the fourth building, put a hand at every door, the garage and the curios shop too. A door without one keeps you from the shelves."
- **8:** "Build as soon as you can pay for it and still have about $1,500 in the till. Waiting for spring gains nothing, and waiting for summer loses."
- **9:** "Have the street full and the loan paid before 1957. Whatever you still owe then, you pay back from half the trade, or a quarter without the sign."
- **11:** "After the bypass, keep your hands if you have the exit sign and a full street. Without the sign, on normal and hard, let the hands go at the garage, the curios shops and the drive-in."
- **"Selling in 1956" under THE END:** "Selling in 1956, before the bypass, is right if you cannot buy the exit sign. With the sign, staying is worth more."
