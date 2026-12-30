// How much time is left over in each frame of the busiest street there can be.
//
//   node crowd.mjs rom.bin symbols.json FRAMES SEED
//
// Nearly every lot is built on, with a car at the door that is about to be served by a hand,
// or to drive off. Another is about to pull in. Every few ticks they are changed for others,
// and the clock is put near the end of a week, a season or a year. symbols.json:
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
  if (frames > 40 && lines !== 262) odd.push([frames, lines, bus.peek(sym.Sub), bus.peek(sym.Tick), bus.peek(sym.Week)]);
});
board.boot();
const fire = board.getJoystick0().getFire();
const floor = cartridge._ramBanks[0];
const crowd = () => {
  const put = (name, v) => bus.write(sym[name], v);
  put('Over', 0);
  put('ShopOpen', 0);
  put('Name', 250);
  put('Road', 255);
  put('Holiday', rnd(2));
  put('Signs', 3);
  put('Exit', 1);
  put('Snd', 0);
  const all = rnd(4);                         // the hands serve them all, they all drive off, some of each, or cars are still to come
  for (let p = 0; p < 12; p++) {
    floor[sym.LKIND + p] = rnd(20) ? rnd(6) : 6;
    const none = floor[sym.LKIND + p] === 6, how = all === 2 ? rnd(2) : all;
    floor[sym.LSTOCK + p] = none ? 0 : rnd(12) ? 1 + rnd(bus.peek(sym.FullTab + floor[sym.LKIND + p])) : 0;
    floor[sym.LHAND + p] = none ? 0 : how === 1 ? rnd(6) ? 0 : 1 : rnd(12) ? 0x80 : 0;
    floor[sym.LWAIT + p] = none || !floor[sym.LSTOCK + p] || all === 3 && rnd(3) ? 0 : how === 1 ? 1 + rnd(3) : 51 + rnd(3);
    floor[sym.LSEC + p] = rnd(4) ? 0 : 1;
  }
  for (let r = 0; r < 12; r++)                // the notes are about to carry
    for (const f of [sym.F_SERVED, sym.F_OWN, sym.F_SECOND, sym.F_GAVE]) floor[sym.ROWS + r * sym.ROW + f] = 255 - rnd(2);
  for (let i = 0; i < 8; i++) floor[sym.V_CARS + i] = 255 - rnd(2);
  for (const n of ['V_STOCK', 'V_ROUNDS', 'V_FULL', 'V_TOTAL']) floor[sym[n]] = 255 - rnd(3);
  const near = rnd(2);
  put('Side', near);
  const kx = rnd(48);
  put('KX', kx);
  put('Busy', rnd(3) ? 1 + rnd(2) : 0);       // about to be done with a job
  put('Job', bus.peek(sym.Busy) ? 1 + rnd(2) : 0);
  put('JobLot', near * 6 + (kx >> 3));
  const cash = rnd(3) ? 9990 + rnd(10) : rnd(2) ? 300 : 0;      // a full till, some, or not enough for the season's costs
  put('Cash', cash & 255);
  bus.write(sym.Cash + 1, cash >> 8);
  bus.write(sym.Debt + 1, rnd(2));
  put('Tick', rnd(4) ? 62 : rnd(60));
  if (rnd(3)) put('Week', 12);
  if (bus.peek(sym.Season) > 37 && rnd(2)) put('Season', rnd(4) ? 35 : 3);
  else if (!rnd(4)) put('Season', bus.peek(sym.Season) | 3);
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
    if (bus.peek(sym.ShopOpen)) { was = p; continue; }
    if (!(k in left) || t < left[k]) left[k] = t;
  }
  was = p;
  if (frames >= next && bus.peek(sym.Sub) === 0 && p === sym.MVbl) {
    crowd();
    next = frames + 24;
    fire.toggle(!rnd(2));
  }
}
console.log(JSON.stringify({ left, low, oddCount: odd.length, odd: odd.slice(0, 12) }));
