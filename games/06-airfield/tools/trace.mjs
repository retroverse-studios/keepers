// Run a ROM with no window, pressing the stick as a schedule says, and write
// the cartridge's memory after every tick of the game's rules.
//
//   node trace.mjs rom.bin schedule.json out.bin TICKNO_ADDR_HEX MAX_TICKS SHOPOPEN_ADDR_HEX [QST_ADDR_HEX [PIECES.json]]
//
// schedule.json: one entry a tick. A number is the stick (0 none 1 left 2 right
// 3 up 4 down) plus 5 if fire is held. [stick, "UDF..."] is a tick that begins with
// a page: the push that opens it, then the buttons to press there, U D L R and F for fire. out.bin: 256 bytes a tick (RAM $80-$FF, then the
// first 128 of the cartridge's own, where the parking places are), then one last record of how things stood at the end.
// With the last address given, and the game over, it goes on to the end screen, asks for the
// report's code, waits for it, and goes back. out.bin.ram is then the cartridge's first
// four RAM banks with the code on show, out.bin.zp the memory with the end screen up, and out.bin.end and .code the two screens as
// they looked, four bytes a dot, 160 dots a line.
// PIECES.json: [[name, slice, address], ...], pieces of the work on the code. Of each it says
// how many cycles the longest took. low is the lowest the stack went, all game.
// Prints a line of JSON: ticks written, frames run, frames that were not 262 lines.
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { createRequire } from 'node:module';

const require = createRequire(path.join(os.homedir(), '.claude/skills/atari-2600/scripts/check.mjs'));
const unwrap = (m) => m.default ?? m;
const Board = unwrap(require('6502.ts/lib/machine/stella/Board'));
const Config = unwrap(require('6502.ts/lib/machine/stella/Config'));
const CartridgeFactory = unwrap(require('6502.ts/lib/machine/stella/cartridge/CartridgeFactory'));

const [romPath, schedulePath, outPath, addrHex, maxTicksText, shopHex, codeHex, piecesPath] = process.argv.slice(2);
const rom = new Uint8Array(fs.readFileSync(romPath));
const schedule = JSON.parse(fs.readFileSync(schedulePath, 'utf8'));
const tickAddr = parseInt(addrHex, 16);
const shopAddr = parseInt(shopHex, 16);
const maxTicks = Number(maxTicksText);

const cartridge = await new CartridgeFactory().createCartridge(rom);
const board = new Board(Config.create({ tvMode: 0 }), cartridge);
const video = board.getVideoOutput();
const bus = board.getBus();
const width = video.getWidth();
const height = video.getHeight();
let shown = null;
let sliceAt = 0;
let low = 255;
video.setSurfaceFactory(() => {
  const pixels = new Uint32Array(width * height);
  shown = pixels;
  const surface = { getWidth: () => width, getHeight: () => height, getBuffer: () => pixels, getByteOrder: () => 0, fill: () => surface };
  return surface;
});

const snapshot = () => {
  const b = Buffer.alloc(256);
  for (let i = 0; i < 128; i++) b[i] = bus.peek(0x80 + i);
  for (let i = 0; i < 128; i++) b[128 + i] = cartridge._ramBanks[0][i];
  return b;
};
const tickNo = () => bus.peek(tickAddr) | (bus.peek(tickAddr + 1) << 8);

let frames = 0;
let lineNow = 0;
let lineAtLastFrame = 0;
let lastTick = 0;
let quiet = 0;
const odd = [];
const out = [];
video.newFrame.addHandler(() => {
  frames++;
  const lines = lineNow - lineAtLastFrame;
  lineAtLastFrame = lineNow;
  if (frames > 20 && lines !== 262) odd.push([frames, lines, lastTick]);
  quiet++;
});
// The memory is read as soon as a tick is over: the last quarter's work is done and
// Sub is 0 again. (The emulator ends its frame some lines before the console does,
// when the longest work may still be going on.)
const ticked = () => {
  const t = tickNo();
  if (t === lastTick || bus.peek(tickAddr - 1) !== 0) return;
  out.push(snapshot());
  lastTick = t;
  quiet = 0;
};
board.boot();

process.on('uncaughtException', (e) => {     // the cartridge ran into something that is no instruction
  const { p, s, x, y } = board.getCpu().state;
  const hex = (v) => v.toString(16);
  const mem = Array.from({ length: 128 }, (_, i) => hex(bus.peek(0x80 + i)).padStart(2, '0')).join(' ');
  console.error(`${e.message} at tick ${lastTick}, frame ${frames}: pc ${hex(p)} s ${hex(s)} x ${hex(x)} y ${hex(y)}\n${mem}`);
  process.exit(1);
});
const joystick = board.getJoystick0();
const sw = [null, joystick.getLeft(), joystick.getRight(), joystick.getUp(), joystick.getDown()];
const fire = joystick.getFire();
let frameSeen = -1;
let keys = '';          // buttons still to press on a page
let shopFrames = 0;
let stuck = null;
const KEY = { L: 1, R: 2, U: 3, D: 4 };
while (lastTick < maxTicks && quiet < 60 && !stuck) {
  if (frames !== frameSeen) {
    frameSeen = frames;
    let code = 0;
    if (bus.peek(shopAddr)) {
      // A page is open and the game is stopped. Press each button for
      // four frames and let go for four.
      quiet = 0;
      const i = Math.floor(shopFrames / 8) - 1;
      const k = i >= 0 && shopFrames % 8 < 4 ? keys[i] : undefined;
      if (k) code = k === 'F' ? 5 : KEY[k];
      if (i > keys.length + 8) stuck = `the page did not close at tick ${lastTick}`;
      shopFrames++;
    } else {
      // The cartridge reads the stick at the end of a tick, for the next one.
      const entry = schedule[lastTick + 1] ?? 0;
      if (Array.isArray(entry)) {
        code = entry[0];   // 5: a new press of the button opens the shed's page
        keys = entry[1];
        shopFrames = 0;
      } else code = entry;
    }
    for (let d = 1; d <= 4; d++) sw[d].toggle(code % 5 === d);
    fire.toggle(code >= 5);
  }
  if (bus.peek(shopAddr) || lastTick % 64 === 63) {   // the stack goes deepest on the pages, and as a week ends: watched all the time there
    for (let i = 0; i < 76; i++) {
      board.tick(3);
      if (frames > 20 && board.getCpu().state.s < low) low = board.getCpu().state.s;
    }
  } else board.tick(228);
  lineNow++;
  ticked();
  if (frames > 20 && board.getCpu().state.s < low) low = board.getCpu().state.s;
}
if (stuck) {
  console.log(JSON.stringify({ error: stuck }));
  process.exit(1);
}
out.push(snapshot());
fs.writeFileSync(outPath, Buffer.concat(out));
let report;
const cpu = board.getCpu();
const pieces = piecesPath ? JSON.parse(fs.readFileSync(piecesPath, 'utf8')) : [];
const longest = {};
let inside = null;
let cycles = 0;
const watch = () => {                         // a line of the picture, a cycle of the processor at a time
  for (let i = 0; i < 76; i++) {
    board.tick(3);
    cycles++;
    const { p, s } = cpu.state;
    if (inside && s > inside.s) {
      longest[inside.name] = Math.max(longest[inside.name] ?? 0, cycles - inside.at);
      inside = null;
    }
    if (!inside && (p & 0x1fff) >= 0x1000) {
      const hit = pieces.find(([, slice, at]) => p === at && bus.peek(sliceAt) === slice);
      if (hit) inside = { name: hit[0], at: cycles, s };
    }
  }
};
if (codeHex) {
  const at = parseInt(codeHex, 16);
  sliceAt = pieces.shift()?.[2];
  for (const s of sw) s?.toggle(false);
  const run = (n, until) => {                 // n frames, or until something is so. How many it took
    const from = frames;
    while (frames < from + n) {
      const f = frames;
      while (frames === f) { watch(); lineNow++; if (cpu.state.s < low) low = cpu.state.s; }
      if (until?.()) break;
    }
    return frames - from;
  };
  const marks = {};
  const press = (s) => { s.toggle(true); run(4); s.toggle(false); run(8); };
  const picture = (name) => { marks[name] = frames; fs.writeFileSync(outPath + name, Buffer.from(shown.buffer.slice(0))); };
  fire.toggle(false);
  run(260);
  const before = odd.length;
  picture('.end');
  fs.writeFileSync(outPath + '.zp', snapshot());
  press(sw[4]);                               // down, and up again
  press(sw[3]);
  fire.toggle(true);
  run(4);
  fire.toggle(false);
  const took = run(900, () => bus.peek(at) === 5);
  run(4);
  picture('.code');
  fs.writeFileSync(outPath + '.ram', Buffer.concat([0, 1, 2, 3].map((b) => Buffer.from(cartridge._ramBanks[b]))));
  press(fire);                                // back to the end screen,
  run(40);
  picture('.back');
  press(fire);                                // the code again,
  run(20);
  press(fire);
  press(sw[4]);                               // and to the title
  press(fire);
  run(30);
  picture('.title');
  report = { marks, longest, took, odd: odd.length - before, width, height };
}
console.log(JSON.stringify({ report, low, ticks: out.length - 1, frames, odd: odd.slice(0, 12), oddCount: odd.length }));
