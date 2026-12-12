// Run a ROM with no window, pressing the stick as a schedule says, and write
// the cartridge's memory after every tick of the game's rules.
//
//   node trace.mjs rom.bin schedule.txt out.bin TICKNO_ADDR_HEX MAX_TICKS
//
// schedule.txt: one character a tick, stick (0 none 1 left 2 right 3 up 4 down)
// plus 5 if fire is held. out.bin: 256 bytes a tick (RAM $80-$FF, then the
// Superchip's 128), then one last record of how things stood at the end.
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

const [romPath, schedulePath, outPath, addrHex, maxTicksText] = process.argv.slice(2);
const rom = new Uint8Array(fs.readFileSync(romPath));
const schedule = fs.readFileSync(schedulePath, 'utf8').trim();
const tickAddr = parseInt(addrHex, 16);
const maxTicks = Number(maxTicksText);

const cartridge = await new CartridgeFactory().createCartridge(rom);
const board = new Board(Config.create({ tvMode: 0 }), cartridge);
const video = board.getVideoOutput();
const bus = board.getBus();
const width = video.getWidth();
const height = video.getHeight();
video.setSurfaceFactory(() => {
  const pixels = new Uint32Array(width * height);
  const surface = { getWidth: () => width, getHeight: () => height, getBuffer: () => pixels, getByteOrder: () => 0, fill: () => surface };
  return surface;
});

const snapshot = () => {
  const b = Buffer.alloc(256);
  for (let i = 0; i < 128; i++) b[i] = bus.peek(0x80 + i);
  for (let i = 0; i < 128; i++) b[128 + i] = bus.peek(0xf080 + i);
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
  const t = tickNo();
  if (t !== lastTick) {
    out.push(snapshot());
    lastTick = t;
    quiet = 0;
  } else quiet++;
});
board.boot();

const joystick = board.getJoystick0();
const sw = [null, joystick.getLeft(), joystick.getRight(), joystick.getUp(), joystick.getDown()];
const fire = joystick.getFire();
let frameSeen = -1;
while (lastTick < maxTicks && quiet < 60) {
  if (frames !== frameSeen) {
    frameSeen = frames;
    // The cartridge reads the stick at the end of a tick, for the next one.
    const code = Number(schedule[lastTick + 1] ?? '0');
    for (let d = 1; d <= 4; d++) sw[d].toggle(code % 5 === d);
    fire.toggle(code >= 5);
  }
  board.tick(228);
  lineNow++;
}
out.push(snapshot());
fs.writeFileSync(outPath, Buffer.concat(out));
console.log(JSON.stringify({ ticks: out.length - 1, frames, odd: odd.slice(0, 12), oddCount: odd.length }));
