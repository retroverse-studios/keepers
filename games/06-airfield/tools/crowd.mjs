// How much time is left over in each frame of the busiest field there can be.
//
//   node crowd.mjs rom.bin symbols.json FRAMES SEED
//
// Nearly every place has a plane, and they are about to be fuelled by the hand, or to leave.
// Another is about to land. Every few ticks they are changed for others, and the clock is
// put near the end of a week, a season or a year. symbols.json:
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
  const put = (name, v) => bus.write(sym[name], v);
  put('Over', 0);
  put('ShopOpen', 0);
  put('Places', 6);
  put('Hangars', rnd(2) ? 6 : rnd(7));
  put('Runway', rnd(3));
  put('Tank', rnd(3));
  put('Hand', rnd(4) ? 1 : 0);
  put('Rough', rnd(3) ? rnd(256) : 170);
  put('Fuel', rnd(3) ? 90 : rnd(14));
  put('Parts', rnd(3));
  put('Name', 250);
  put('Closed', 0);
  put('Show', rnd(2));
  put('Snd', 0);
  const all = rnd(3);                         // the hand fuels them all, they all leave, or some of each
  for (let p = 0; p < 6; p++) {
    floor[sym.PPLANE + p] = rnd(12) ? rnd(3) : 3;
    const how = all === 2 ? rnd(2) : all;
    floor[sym.PWANT + p] = floor[sym.PPLANE + p] === 3 ? 0 : how ? rnd(4) : rnd(8) ? 1 : rnd(4);
    floor[sym.PWAIT + p] = 1 + rnd(how ? 3 : 100);
    floor[sym.V_SPOTS + p] = floor[sym.V_SHEDS + p] = 256 - 1 - rnd(6);     // about to carry
  }
  for (const [n, k] of [['V_KINDS', 3], ['V_SOLD', 1], ['V_HAND', 1], ['V_REP', 1], ['V_FULLS', 1]])
    for (let i = 0; i < k; i++) floor[sym[n] + i] = 255 - rnd(3);
  put('Air', rnd(4));
  put('AirTicks', 1 + rnd(3));
  put('Side', rnd(4) ? 1 : 0);
  put('KX', rnd(48));
  put('Busy', rnd(2));
  put('Job', bus.peek(sym.Busy) ? 1 + rnd(3) : 0);
  put('JobAt', rnd(6));
  bus.write(sym.Cash + 1, rnd(3) ? 3 : 0);    // enough for the season's costs, or not
  bus.write(sym.Debt + 1, 0);
  for (const n of ['FuelDue', 'PartsDue']) floor[sym[n]] = rnd(3);
  floor[sym.FuelComing] = rnd(96);
  put('Tick', rnd(4) ? 62 : rnd(60));
  if (!rnd(3)) put('Week', 12);
  if (bus.peek(sym.Season) > 37) put('Season', rnd(4) ? 3 : 0);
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
console.log(JSON.stringify({ left, low, oddCount: odd.length, odd: odd.slice(0, 8) }));
