"""The time left over in the busiest frames: see crowd.mjs.

    python3 tools/crowd.py [FRAMES] [SEED]      (after make)
"""
import json
import os
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import compare as C             # noqa: E402

frames, seed = (sys.argv[1:] + ["4000", "1"][len(sys.argv) - 1:])[:2]
sym = C.symbols()
rom = bytearray(open(os.path.join(C.BUILD, "island.bin"), "rb").read())
for name, piece, v in (("TestMode", sym["SL_RULES"], 1), ("TestFlag2", sym["SL_TITLE"], 1)):
    rom[piece * 0x800 + (sym[name] & 0x7FF)] = v
paths = [os.path.join(C.BUILD, f"crowd-{seed}.{e}") for e in ("bin", "json")]
open(paths[0], "wb").write(rom)
json.dump(sym, open(paths[1], "w"))
res = subprocess.run(["node", os.path.join(HERE, "crowd.mjs"), *paths, frames, seed], capture_output=True, text=True)
if res.returncode:
    sys.exit(res.stderr[-1500:])
info = json.loads(res.stdout)
print(f"seed {seed}: {frames} frames of the busiest island. Time left over, in ticks of 64 cycles: "
      + ", ".join(f"{k} {v}" for k, v in sorted(info["left"].items())) + f". Stack down to ${info['low'] + 1:02X}")
if info["oddCount"] or min(info["left"].values()) < 0 or info["low"] + 1 < sym["RamEnd"]:
    sys.exit(f"TOO LONG: {info['oddCount']} frames not of 262 lines: {info['odd']} (frame, lines, quarter, tick)")
