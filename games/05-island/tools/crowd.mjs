// How much time is left over in each frame of the busiest island there can be.
//
//   node crowd.mjs rom.bin symbols.json FRAMES SEED
//
// Nearly every square is built on, with what it makes ready for a hand to gather, or about to
// spoil. A cloud is about to move on. Every few ticks they are changed for others,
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
  const room = (at, v) => { floor[at] = v; };
  put('Over', 0);
  put('ShopOpen', 0);
  put('Snd', 0);
  const how = rnd(4);                         // ready to be gathered by hands; about to spoil; growing; some of each
  const poor = !rnd(3);
  put('People', 90 + rnd(10));
  put('Mood', rnd(3) ? 60 + rnd(40) : 5 + rnd(25));
  for (let p = 0; p < 30; p++) {
    const shore = p % 6 === 0 || p % 6 === 5;
    const kind = rnd(20) ? shore ? (rnd(4) ? 1 : 4) : [0, 0, 3, 3, 2, 5][rnd(6)] : 6;
    const makes = kind === 0 || kind === 1 || kind === 3;
    room(sym.SKIND + p, kind);
    const h = how === 3 ? rnd(3) : how;
    room(sym.SGROW + p, !makes ? 0 : h === 0 ? 64 + rnd(30) : h === 1 ? 95 : rnd(64));
    room(sym.SFLAG + p, kind === 6 ? 0 : (makes && (h === 0 ? rnd(12) : h === 1 ? !rnd(12) : rnd(2)) ? 1 : 0) | (rnd(8) ? 0 : 2));
    for (let f = 0; f < 7; f++) room(sym.N_ROWS + f * 30 + p, f === 0 ? (kind === 6 ? 0 : kind + 1) : f === 2 ? 255 : f < 4 ? 0 : 40 + rnd(2));
  }
  for (let i = 0; i < 8; i++) room(sym.V_GOT + i, 255 - rnd(2));     // the notes are about to carry
  for (const n of ['V_FULL', 'V_WASTE', 'V_LAY', 'V_CROWD', 'V_IDLE', 'V_HUNG', 'V_SPOILT', 'V_TAXES', 'V_MEND']) room(sym[n], 255 - rnd(3));
  const at = rnd(30);
  put('Sq', at);
  put('Busy', rnd(3) ? 1 + rnd(2) : 0);       // about to be done with a job
  put('Job', bus.peek(sym.Busy) ? 1 + rnd(2) : 0);
  put('JobSq', at);
  const storm = rnd(4);                       // a storm or rain about to move on, or nothing in the sky
  put('Cloud', storm > 1 ? 2 : storm);
  put('CloudRow', rnd(5));
  put('CloudCol', rnd(6));
  put('CloudDir', rnd(2) ? 1 : 255);
  put('CloudTicks', 1 + rnd(3));
  const food = rnd(3) ? 390 + rnd(11) : rnd(20);
  put('Food', food & 255);
  bus.write(sym.Food + 1, food >> 8);
  const cash = poor ? rnd(40) : rnd(2) ? 9900 + rnd(100) : 600;      // a full till, some, or not enough for the season's costs
  put('Cash', cash & 255);
  bus.write(sym.Cash + 1, cash >> 8);
  bus.write(sym.Debt + 1, rnd(3));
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
