// Put made-up games into the cartridge's memory on its end screen, and have it make the
// report's code of each. For tools/strange.py.
//
//   node strange.mjs rom.bin cases.json out.bin
//
// cases.json: {addr: {name: address}, pieces: [[name, slice, address], ...],
//   cases: [{zp: [[address, value], ...], ram: [[bank, offset, [values]], ...]}, ...]}
// out.bin: 2K a case, the cartridge's RAM banks 2 and 3. Prints a line of JSON.
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { createRequire } from 'node:module';

const require = createRequire(path.join(os.homedir(), '.claude/skills/atari-2600/scripts/check.mjs'));
const unwrap = (m) => m.default ?? m;
const Board = unwrap(require('6502.ts/lib/machine/stella/Board'));
const Config = unwrap(require('6502.ts/lib/machine/stella/Config'));
const CartridgeFactory = unwrap(require('6502.ts/lib/machine/stella/cartridge/CartridgeFactory'));

const [romPath, casesPath, outPath] = process.argv.slice(2);
const { addr, pieces, cases } = JSON.parse(fs.readFileSync(casesPath, 'utf8'));
const cartridge = await new CartridgeFactory().createCartridge(new Uint8Array(fs.readFileSync(romPath)));
const board = new Board(Config.create({ tvMode: 0 }), cartridge);
const video = board.getVideoOutput();
const bus = board.getBus();
const cpu = board.getCpu();
const pixels = new Uint32Array(video.getWidth() * video.getHeight());
const surface = { getWidth: () => video.getWidth(), getHeight: () => video.getHeight(), getBuffer: () => pixels, getByteOrder: () => 0, fill: () => surface };
video.setSurfaceFactory(() => surface);

let frames = 0, lines = 0, last = 0, low = 255, cycles = 0, inside = null, which = -1;
const odd = [], longest = {}, took = [];
video.newFrame.addHandler(() => {
  frames++;
  if (which >= 0 && lines - last !== 262) odd.push([which, lines - last]);
  last = lines;
});
const run = (n, until) => {
  const from = frames;
  while (frames < from + n) {
    const f = frames;
    while (frames === f) {
      for (let i = 0; i < 76; i++) {
        board.tick(3);
        cycles++;
        const { p, s } = cpu.state;
        if (which < 0) continue;
        if (s < low) low = s;
        if (inside && s > inside.s) {
          const n = cycles - inside.at;
          if (n > (longest[inside.name]?.[0] ?? 0)) longest[inside.name] = [n, which, inside.pi];
          inside = null;
        }
        if (!inside) {
          const hit = pieces.find(([, slice, at]) => p === at && bus.peek(addr.curslice) === slice);
          if (hit) inside = { name: hit[0], at: cycles, s, pi: bus.peek(addr.PI) };
        }
      }
      lines++;
    }
    if (until?.()) break;
  }
  return frames - from;
};
board.boot();
const fire = board.getJoystick0().getFire();
run(30);
bus.write(addr.Over, 2);
bus.write(addr.EFrames, 0);
run(200);
const out = [];
for (const c of cases) {
  for (const [a, v] of c.zp) bus.write(a, v);
  for (const [bank, at, values] of c.ram) values.forEach((v, i) => { cartridge._ramBanks[bank][at + i] = v; });
  which++;
  fire.toggle(true);
  run(4);
  fire.toggle(false);
  took.push(run(900, () => bus.peek(addr.QST) === 5));
  out.push(Buffer.from(cartridge._ramBanks[2]), Buffer.from(cartridge._ramBanks[3]));
  run(4);
  fire.toggle(true);
  run(4);
  fire.toggle(false);
  run(6);
}
fs.writeFileSync(outPath, Buffer.concat(out));
console.log(JSON.stringify({ longest, low, took, odd: odd.slice(0, 12), oddCount: odd.length }));
