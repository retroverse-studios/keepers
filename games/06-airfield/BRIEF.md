# Airfield, a brief

A management game for the Atari 2600. You keep a small country airstrip: planes land, you walk out to fuel and mend them, and the fees pay for a better field. "Airfield" is a working title.

**Status, 2026-12-13:** a whole game on a cartridge, in an early build. The rules are in Python and tuned with code players ([`docs/01-spec.md`](docs/01-spec.md)), and the [manual](MANUAL.md) says how it plays. The rules differ from this brief in places: a plane stays two weeks whatever is done for it, which is what makes the apron's size matter, and the events are not written. Sixth in the series, added at Michael's request.

The series rules are in [`../../docs/decisions.md`](../../docs/decisions.md). Everything here is a proposal.

This is not an air traffic control game. Nobody gives orders to planes in the air. The work is on the ground.

## The game

The field has one grass runway, an apron with a few parking places, and a shed. You are the keeper, and you walk.

A plane appears in the circuit, lands if the runway is clear and long enough for it, and taxis to a parking place. It wants things: fuel, a repair, a night in a hangar. You walk to it and do each job. When it has what it wants it pays and leaves. A plane kept waiting leaves unhappy, and word gets round.

You start with the runway, two parking places, one small fuel tank and a loan.

| The player does | What it costs or earns |
| --- | --- |
| Fuels a plane | Fuel from the tank, sold at a profit. An empty tank sells nothing until the tanker comes |
| Mends a plane | Time, and parts from the shed. It pays well |
| Orders fuel and parts | Money down. They arrive some days later |
| Builds a hangar, a bigger tank, more parking | A large sum. Hangars earn rent by the night |
| Lengthens or surfaces the runway | The largest sum. Bigger planes can land, and they pay more |
| Mows the runway and clears it after a storm | Time. A runway left rough turns planes away |

Weather matters. Fog and storms close the field for a day. A hard winter means few visitors and a soft runway. Summer brings the flying club, the crop sprayers and an air show weekend that fills every parking place at once.

Events: a plane lands with engine trouble and must be mended before it can leave, the fuel price jumps, the council threatens to close the field, a mail contract is offered if the runway is long enough.

The game runs for a fixed number of years. It ends early if the money and credit run out.

## The picture

Three bands. The sky, with a plane in the circuit as a sprite. The runway, one band with a plane landing or taking off along it. The apron, drawn like the arcade's row of machines: parking places side by side, each with a plane or empty, and the keeper walking below them.

The apron can reuse the arcade's row of six. The plane on the runway is one sprite that grows as it comes nearer, or does not: to be decided when it is drawn.

## Memory

Six to eight parking places, each with a plane's kind, what it wants and how long it has waited. Tanks, parts, the runway's state, weather, and the accounts. This fits a Superchip.

## Open questions

1. What period it is set in. The 1930s and the 1950s both suit a grass strip.
2. Whether more than one plane can be in the air at once. One is simple and may be enough.
3. Whether the keeper can hire a hand, as proposed for the arcade.
