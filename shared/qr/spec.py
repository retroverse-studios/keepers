"""Where a cartridge keeps its report, for the "Open my report" button beside the browser player.

    python3 shared/qr/spec.py build/GAME.sym src/gen/qrtab.inc OUT.json

The addresses move whenever a cartridge changes, so this is made from the
cartridge's own symbols each time it goes on the site (`make site`).
site/player-src/report.js says what each is for.
"""
import json
import re
import sys

LETTERS = "0123456789ABCDEFGHIJKLMNOPQRSTUV"


def main(sym, tables, out):
    at = {m[1]: int(m[2], 16) for m in re.finditer(r"^(\w+)\s+([0-9a-f]{4})\b", open(sym).read(), re.M)}
    game = int(re.search(r"^PK_GAME = (\d+)", open(tables).read(), re.M)[1])
    spec = dict(game=LETTERS[game], over=at["Over"], qst=at["QST"], len=at["PKLEN"], bank=at["RAM_QR"], at=at["SP_LET"] - 0xF000, slice=at["SL_CODE"])
    assert all(0x80 <= spec[k] <= 0xFF for k in ("over", "qst", "len")) and 0 <= spec["at"] < 0x400
    with open(out, "w") as f:
        f.write(json.dumps(spec) + "\n")


if __name__ == "__main__":
    main(*sys.argv[1:])
