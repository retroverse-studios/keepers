// How much time is left over in each frame of the busiest park there can be.
//
//   node crowd.mjs rom.bin symbols.json FRAMES SEED
//
// Every pen has an animal: some are out, hungry, sick or behind fences about to give way.
// Every few ticks they are changed for others, the wardens are a moment from bringing them
// all back, and the clock is put near the end of a week, a season or a year. symbols.json:
// {name: address}. Prints a line of JSON: for each quarter of a tick, before the picture (V)
// and after it (O), the least time left, in ticks of the timer (64 cycles; under 0 is too
// long), and the frames that were not 262 lines.
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { createRequire } from 'node:module';

const require = createRequire(path.join(os.homedir(), '.claude/skills/atari-2600/scripts/check.mjs'));
const unwrap = (m) => m.default ?? m;
const Board = unwrap(require('6502.ts/lib/machine/stella/Board'));
const Config = unwrap(require('6502.ts/lib/machine/stella/Config'));
const CartridgeFactory = unwrap(require('6502.ts/lib/machine/stella/cartridge/CartridgeFactory'));

const [romPath, symPath, framesText, seedText] = process.argv.slice(2);
const sym = JSON.parse(fs.readFileSync(symPath, 'utf8'));
const cartridge = await new CartridgeFactory().createCartridge(new Uint8Array(fs.readFileSync(romPath)));
const board = new Board(Config.create({ tvMode: 0 }), cartridge);
const video = board.getVideoOutput();
const bus = board.getBus();
const cpu = board.getCpu();
const pixels = new Uint32Array(video.getWidth() * video.getHeight());
const surface = { getWidth: () => video.getWidth(), getHeight: () => video.getHeight(), getBuffer: () => pixels, getByteOrder: () => 0, fill: () => surface };
video.setSurfaceFactory(() => surface);
let seed = Number(seedText);
const rnd = (n) => { seed = (seed * 1103515245 + 12345) % 2147483648; return Math.floor(seed / 65536) % n; };
let frames = 0, cycles = 0, last = 0, low = 255;
const odd = [], left = {};
video.newFrame.addHandler(() => {
  frames++;
  const lines = Math.round((cycles - last) / 76);
  last = cycles;
  if (frames > 40 && lines !== 262) odd.push([frames, lines, bus.peek(sym.Sub), bus.peek(sym.Tick)]);
});
board.boot();
const fire = board.getJoystick0().getFire();
const floor = cartridge._ramBanks[0];
const crowd = () => {
  const out = rnd(3);                         // none out, some, or all of them
  const put = (name, i, v) => bus.write(sym[name] + i, v);
  bus.write(sym.Built, 5);
  bus.write(sym.OfficeOpen, 0);
  bus.write(sym.Pending, 0);
  for (let p = 0; p < 5; p++) {
    const loose = out === 2 || (out === 1 && rnd(2));
    put('PKind', p, rnd(6));
    put('PState', p, loose ? 1 + !rnd(4) : 0);
    put('PHunger', p, rnd(256));
    put('PFence', p, rnd(3) ? rnd(120) : 200);
    put('PSICK', p, rnd(3) ? 0 : 1 + rnd(4));
    floor[sym.PPATH + p] = rnd(5);
    floor[sym.PMOVE + p] = 1 + rnd(2);
    floor[sym.OUTEV + p] = loose ? 1 + p : 0;
    floor[sym.OWK + p] = loose ? 1 + rnd(7) : 0;
    floor[sym.PGRADE + p] = rnd(3);
  }
  if (floor[sym.V_EVENTS] < 5) floor[sym.V_EVENTS] = 5;
  if (floor[sym.V_EVENTS] > 200) floor[sym.V_EVENTS] = 5;
  bus.write(sym.Hurt, 0);
  bus.write(sym.Cleared, rnd(4) ? 0 : 1);
  bus.write(sym.WardenT, rnd(2) ? 1 + rnd(3) : 0);
  bus.write(sym.Cash + 1, 3);
  bus.write(sym.Debt + 1, 0);
  bus.write(sym.Name, 200);
  bus.write(sym.Row, rnd(5));
  bus.write(sym.MX, rnd(2) ? 48 : 0);
  bus.write(sym.Busy, rnd(2));
  bus.write(sym.Job, bus.peek(sym.Busy) ? 1 + rnd(3) : 0);
  bus.write(sym.JobT, rnd(5));
  bus.write(sym.Tick, rnd(4) ? 62 : 15 + 16 * rnd(3));
  if (!rnd(3)) bus.write(sym.Week, 12);
  if (bus.peek(sym.Season) > 37) bus.write(sym.Season, 10);
};
let next = 60;
let was = 0;
let seen = 0;
while (frames < Number(framesText)) {
  board.tick(3);
  cycles++;
  const { p, s } = cpu.state;
  if (frames > 40 && s < low) low = s;
  if (p !== was && (p === sym.MVbl || p === sym.OWait) && frames > 60) {
    if (p === seen) continue;                 // only as each wait begins
    seen = p;
    const k = (p === sym.MVbl ? 'V' : 'O') + (p === sym.MVbl ? bus.peek(sym.Sub) : (bus.peek(sym.Sub) + 3) % 4);
    const late = bus.peek(0x285) & 0x80;
    const t = late ? bus.peek(0x284) - 256 : bus.peek(0x284);
    if (bus.peek(sym.OfficeOpen)) { was = p; continue; }
    if (!(k in left) || t < left[k]) left[k] = t;
  }
  was = p;
  if (frames >= next && bus.peek(sym.Sub) === 0 && p === sym.MVbl) {
    crowd();
    next = frames + 24;
    fire.toggle(!rnd(2));
  }
}
console.log(JSON.stringify({ left, low, oddCount: odd.length, odd: odd.slice(0, 8) }));
