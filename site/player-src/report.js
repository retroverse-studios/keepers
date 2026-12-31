// The report of a finished game, taken from the cartridge while it runs in the page.
//
// A cartridge that makes a report draws it as a QR code, when the player asks for it. A page needs no camera:
// peek() takes the console's and the cartridge's memory at the moment the game is over, and letters() puts it
// into a second console, which goes on to the end screen, presses fire on REPORT CODE and leaves the report's
// letters in its memory. The game on the page is not touched. The spec (report.json, made by tools/report_spec.py
// from the cartridge's own symbols) says where things are:
//
//   over  the byte that is not 0 once the game is over
//   qst   how far the cartridge has got with the code, and what it says when the letters are there
//   len   how many letters; bank, at: where they are; game: the first of them
import * as boardModule from '6502.ts/lib/machine/stella/Board';
import * as configModule from '6502.ts/lib/machine/stella/Config';
import * as factoryModule from '6502.ts/lib/machine/stella/cartridge/CartridgeFactory';

const open = (m) => { while (m && typeof m === 'object' && 'default' in m) m = m.default; return m; };
const Board = open(boardModule), Config = open(configModule), CartridgeFactory = open(factoryModule);

const LETTERS = '0123456789ABCDEFGHIJKLMNOPQRSTUV', BANKS = 4, FETCH = 1;
const PIA = ['_timerValue', '_subTimer', '_timerDivide', '_interruptFlag', '_timerWrapped'];
const PACKING = 1, PACKED = 2, DONE = 5;        // of qst: QS_PACK, QS_TEXT and QS_DONE in the cartridges

// Is the game over? And if so, and it is asked for, everything the second console needs to go on from here.
export function peek(board, spec, all) {
  const over = board._pia.ram[spec.over - 0x80];
  if (!all) return { over };
  const cpu = board._cpu, cart = board._cartridge;
  for (let i = 0; cpu.executionState !== FETCH && i < 100; i++) board.tick(3);   // see out the instruction
  const { a, x, y, s, p, flags } = cpu.state;
  return {
    over, cpu: { a, x, y, s, p, flags }, ram: board._pia.ram.slice(), pia: PIA.map((k) => board._pia[k]),
    banks: cart._ramBanks.slice(0, BANKS).map((b) => b.slice()),
    slice: cart._banks.indexOf(cart._bank0), ramSelect: cart._ramSelect, ramBank: Math.max(0, cart._ramBanks.indexOf(cart._ramBank)),
  };
}

// The report's letters, or null if the cartridge did not get there.
export async function letters(rom, spec, was) {
  const cart = await new CartridgeFactory().createCartridge(rom);
  const board = new Board(Config.create({ tvMode: 0, enableAudio: false }), cart).boot();
  Object.assign(board._cpu.state, was.cpu);
  board._pia.ram.set(was.ram);
  PIA.forEach((k, i) => { board._pia[k] = was.pia[i]; });
  was.banks.forEach((b, i) => cart._ramBanks[i].set(b));
  cart._bank0 = cart._banks[was.slice]; cart._ramSelect = was.ramSelect; cart._ramBank = cart._ramBanks[was.ramBank];

  let frames = 0;
  board.getVideoOutput().newFrame.addHandler(() => { frames++; });
  board.getVideoOutput().setSurfaceFactory(blank(board.getVideoOutput()));
  const run = (n, until) => { for (const end = frames + n, stop = Date.now() + 60000; frames < end && Date.now() < stop;) { board.tick(228); if (until?.()) return true; } return !until; };
  const qst = () => board._pia.ram[spec.qst - 0x80], fire = board.getJoystick0().getFire();
  for (const wait of [260, 120, 240]) {         // the end screen comes about 150 frames after the end
    run(wait);
    fire.toggle(true); run(4); fire.toggle(false);
    if (!run(240, () => qst() === PACKING && cart._bank0 === cart._banks[spec.slice])) continue;
    if (!run(900, () => qst() >= PACKED && qst() <= DONE)) return null;
    const n = board._pia.ram[spec.len - 0x80] - 1, got = [...cart._ramBanks[spec.bank].slice(spec.at, spec.at + n)];
    return n > 6 && n < 200 && got.every((v) => v < 32) && got.some((v) => v) ? spec.game + got.map((v) => LETTERS[v]).join('') : null;
  }
  return null;
}

function blank(video) {
  const w = video.getWidth(), h = video.getHeight(), pixels = new Uint32Array(w * h);
  const surface = { getWidth: () => w, getHeight: () => h, getBuffer: () => pixels, getByteOrder: () => 0, fill: () => surface };
  return () => surface;
}
