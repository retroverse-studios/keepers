// How much time is left over in each frame of the busiest floor there can be.
//
//   node crowd.mjs rom.bin symbols.json FRAMES SEED
//
// Every place has a machine and every child a place. Every few ticks they are changed
// for others, and the clock is put near the end of a day, a month or a year. symbols.json:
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
  if (frames > 40 && lines !== 262) odd.push([frames, lines, bus.peek(sym.Sub), bus.peek(sym.DayDue)]);
});
board.boot();
const fire = board.getJoystick0().getFire();
const floor = cartridge._ramBanks[0];
const crowd = () => {
  const users = Array(18).fill(0);
  for (let i = 0; i < 9; i++) {               // the children: walking, playing, waiting
    const s = rnd(6) ? 3 : 1;
    let at = rnd(18);
    while (users[at]) at = rnd(18);
    if (s === 3) users[at] = i + 1;
    floor[sym.KSTATE + i] = s;
    floor[sym.KSLOT + i] = at;
    floor[sym.KTIMER + i] = 1 + rnd(3);
    floor[sym.KCOINS + i] = 0x88;
  }
  for (let x = 0; x < 18; x++) {
    floor[sym.MKIND + x] = rnd(8) + 16 * rnd(2) + (users[x] || rnd(4) ? 0 : 128);
    floor[sym.MCOND + x] = 20 + rnd(230);
    floor[sym.MBOX + x] = rnd(3) ? rnd(120) : 200;
    floor[sym.MUSER + x] = users[x];
  }
  bus.write(sym.PestSlot, 255);
  bus.write(sym.Cash + 1, 3);
  bus.write(sym.Debt + 1, 0);
  bus.write(sym.Tick, sym.TICKS_PER_DAY - 2);
  if (!rnd(3)) bus.write(sym.Day, sym.DAYS_PER_MONTH - 1);
  if (bus.peek(sym.Month) > 33) bus.write(sym.Month, 10);
};
let next = 60;
let was = 0;
let seen = 0;
let days = 0;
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
    if (bus.peek(sym.DayDue) && k === 'O3') days++;
    if (!(k in left) || t < left[k]) left[k] = t;
  }
  was = p;
  if (frames >= next && bus.peek(sym.Sub) === 0 && p === sym.MVbl) {
    crowd();
    next = frames + 24;
    fire.toggle(!rnd(2));
  }
}
console.log(JSON.stringify({ left, days, low, oddCount: odd.length, odd: odd.slice(0, 8) }));
