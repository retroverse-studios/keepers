// How much time is left over in each frame of the busiest line there can be.
//
//   node crowd.mjs rom.bin symbols.json FRAMES SEED
//
// Every track has a train, and each is a moment from its biggest piece of work: a heavy
// engine's load to be sold, a start, a breakdown. The stationmaster is about to finish a
// job, the yard keeps some goods, and the clock is put near the end of a week, a season or
// a year, with too little in the till. symbols.json:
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
  const put = (name, i, v) => bus.write(sym[name] + i, v);
  const lay = (name, i, v) => { floor[sym[name] + i] = v; };
  const length = [64, 96, 96, 128];
  put('Opened', 0, 4);
  put('OfficeOpen', 0, 0);
  for (let t = 0; t < 4; t++) {
    const state = [0, 1, 1, 1, 2, 3, 3, 0x81][rnd(8)];
    const load = rnd(5) ? 6 : rnd(7);
    lay('TKIND', t, rnd(4) ? 2 : rnd(3));
    lay('TN', t, state === 2 ? 0 : load);
    lay('TGOOD', t, state === 2 || !load ? 5 : state === 1 ? (t + 2) % 5 : t + 1);
    put('TState', t, state);
    put('TPos', t, state === 0 ? 0 : state === 1 ? length[t] - 1 - rnd(2) : state === 2 ? length[t] : state === 3 ? 1 + rnd(3) : 40);
    put('TCond', t, rnd(2) ? rnd(128) : 200);
    lay('TACC', t, 150 + rnd(100));
    lay('TFAIL', t, rnd(5) ? 0 : 1 + rnd(2));
    lay('TDWELL', t, 1 + rnd(3));
    lay('WASH', t, rnd(4) ? 0 : 20 + rnd(20));
    lay('ORDER', t, rnd(5));
    lay('N_PW', t, 60 + rnd(4));
    lay('N_PS', t, 60 + rnd(4));
    lay('N_OPEN', t, 1);
  }
  for (let g = 0; g < 5; g++) {
    lay('YARD', g, rnd(13));
    lay('STOCK', g, rnd(12));
    lay('KEEP', g, rnd(3) ? 0 : 1);
    lay('MADE', g, 7);
  }
  for (let i = 0; i < 25; i++) lay('GLUT', i, rnd(13));
  put('Cash', 0, rnd(60));
  put('Cash', 1, rnd(3) ? 0 : 30);
  put('Debt', 0, rnd(256));
  put('Debt', 1, 2);
  const row = rnd(4);
  put('Row', 0, row);
  put('MX', 0, 0);
  const job = [0, 1, 1, 1, 2, 3, 4][rnd(7)];
  put('Busy', 0, job ? 1 + rnd(2) : 0);
  put('Job', 0, job);
  put('JobT', 0, row);
  if (job === 1) { put('TState', row, 0); put('TPos', row, 0); lay('TN', row, 6); lay('TGOOD', row, row + 1); lay('KEEP', row + 1, rnd(2)); }
  put('Tick', 0, rnd(4) ? 62 : 30);
  put('Week', 0, rnd(3) ? 12 : rnd(12));
  put('Season', 0, rnd(2) ? 3 + 4 * rnd(9) : rnd(39));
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
