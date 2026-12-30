# To do when Michael has played a test cartridge and says yes

The rules of these games have changed in `games/`, and their pages still have the old cartridges and manuals. For each: change MANUAL.md as listed, run `make site` in the game's folder, take the page's pictures again, and check the page's own words. `site/build.py` makes every game's manual page, so change a MANUAL.md only when its cartridge goes up.

## Airfield, when its report code has been scanned

Publish *Eight Fields* with it: `python3 -B tools/eightfields.py publish` in the reports repo. Michael has said yes to the guide.

Paddock, Junction, Roadside and Island went up on 2026-12-30, and Airfield with its new rules but not yet the report code.

## Junction, when its report code has been scanned

Publish *Eight Lines* with it, once Michael has said yes to the guide: `python3 -B tools/eightlines.py publish` in the reports repo. These tips in MANUAL.md are wrong by the simulations. New words:

- **3:** "The town pays least for coal, grain and timber. Mark them KEEP and send them on to another station. Sell fish in the town."
- **8:** "Go to the nearest job first, a train or a washout. Do not walk back to the platforms to turn a train before you mend what is beside you. Never leave a washout."
- **9:** "Send mail to the farm and the forest in summer. Keep the autumn's grain for winter and spring. Coal pays most in winter, but keep it all for the port."
- **10:** "Pay the loan down whenever the till can spare it, and stay $2,000 under the bank's limit. In the slump you may still buy what earns, if the loan has room."
- **11:** "The Heavy engine comes out in 1894, when prices are poor. On easy and normal, buy one for the forest and one for the port at once. On hard, you can wait a year. Leave Goods engines at the mine and the farm."

## Roadside, when its guide and report code are ready

Wrong in MANUAL.md by the simulations: tip 2 (diners and motels count, the garage and the curios hardly matter), tip 8 (spring is no better than building as soon as you can pay), tip 11 (with a full street and the exit sign, keep the hands after the bypass), and the exit sign in the table of THE BOOKS (it keeps about a third of the traffic that would be lost, not half). The figures are in the reports repo's JOURNAL.md.
