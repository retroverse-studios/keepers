// The Keepers player (the same as The Deep Six's): 6502.ts's embeddable emulator, Stellerator (MIT,
// Christian Speckner and contributors), with the console's switches as page
// buttons. Built into ../player/player.js by `npm run build`.
//
//   KeepersPlayer.mount({ canvas, rom: 'arcade.bin', worker: '../player/worker.js',
//                         keys: element, onState: fn, report: 'report.json', onReport: fn })
//   -> { start(), reset(down), select(down), leftDifficulty(a), stop() }
import { RpcProvider } from 'worker-rpc';
import * as stelleratorModule from '6502.ts/lib/web/embedded/stellerator/Stellerator';

// The module is CommonJS and bundlers wrap its export in different ways.
function unwrap(m) {
  let v = m;
  while (v && typeof v !== 'function' && 'Stellerator' in v) v = v.Stellerator;
  while (v && typeof v !== 'function' && 'default' in v) v = v.default;
  return v;
}
const Stellerator = unwrap(stelleratorModule);

const SITE = 'https://reports.retroverse.studio/#';

// Watch for the end of a game, and then have its report's link made: twice a second, ask the console whether the
// game is over; the first time it is, take its memory, and let a second console in a worker of its own go on from
// there and make the letters. onReport gets { state: 'making' }, then { state: 'ready', link } or { state: 'none' }.
function watchReport({ ask, spec, bytes, worker, onReport }) {
  let wasOver = true, busy = false;             // true: whatever is in the memory at the start is not a game's end
  const make = (was) => new Promise((resolve, reject) => {
    const w = new Worker(worker), rpc = new RpcProvider((m, t) => w.postMessage(m, t));
    w.onmessage = (e) => rpc.dispatch(e.data);
    w.onerror = reject;
    rpc.rpc('/report/letters', { rom: bytes, spec, was }).then(resolve, reject).finally(() => w.terminate());
  });
  return setInterval(async () => {
    if (busy) return;
    busy = true;
    try {
      const now = await ask({ spec, all: false });
      const over = !!(now && now.over), ended = over && !wasOver;
      wasOver = over;
      if (ended) {
        const was = await ask({ spec, all: true });
        onReport({ state: 'making' });
        const code = await make(was).catch(() => null);
        onReport(code ? { state: 'ready', link: SITE + code } : { state: 'none' });
      }
    } catch (e) { /* the console is off, or between games: ask again */ }
    busy = false;
  }, 500);
}

function mount({ canvas, rom, worker, keys, onState, report, onReport }) {
  const s = new Stellerator(canvas, worker, {
    keyboardTarget: keys || document,
    fullscreenViaKeyboard: false,
    pauseViaKeyboard: false,
    resetViaKeyboard: false,
    enableGamepad: true,
    enableTouch: false,
    tvEmulation: 'composite',
    scalingMode: 'qis',
    phosphorLevel: 0.5,
    scanlineLevel: 0.2,
  });
  const panel = () => s.getControlPanel();
  const say = (state) => onState && onState(state);
  let bytes = null, watching = null;
  return {
    async start() {
      say('loading');
      if (!bytes) {
        const r = await fetch(rom);
        if (!r.ok) throw new Error(`Could not load ${rom}: ${r.status}`);
        bytes = new Uint8Array(await r.arrayBuffer());
      }
      const state = await s.run(bytes, 'ntsc');
      if (state === 'error') throw s.lastError() || new Error('The emulator could not start the game.');
      say('running');
      s.resize();
      if (report && onReport && !watching) {
        const r = await fetch(report).catch(() => null);
        if (r && r.ok) watching = watchReport({ ask: (m) => s._emulationService._rpc.rpc('/report/peek', m), spec: await r.json(), bytes, worker, onReport });
      }
    },
    // The console's switches. RESET and SELECT are buttons: held while down.
    reset(down) { panel().reset().toggle(down); },
    select(down) { panel().select().toggle(down); },
    // The left difficulty switch: true is A, false is B. Its switch reads
    // true at B on 6502.ts's control panel.
    leftDifficulty(a) { panel().difficultyPlayer1().toggle(!a); },
    resize() { s.resize(); },
    async stop() { clearInterval(watching); watching = null; await s.stop(); say('stopped'); },
  };
}

// The place on the page where the button appears: empty and hidden until a game is over. A plain link, so that no
// browser takes it for a pop-up. It stays until the next game ends.
function reportBar(el) {
  return ({ state, link }) => {
    const say = document.createElement('p');
    say.textContent = state === 'making' ? 'The game is over. Your report is being made...'
      : state === 'ready' ? 'Your report is ready. It opens in a new tab, and you can keep it there.'
        : 'The report could not be made here. REPORT CODE on the screen still shows it as a QR code.';
    el.replaceChildren(say);
    if (state === 'ready') {
      const a = document.createElement('a');
      Object.assign(a, { className: 'btn primary', href: link, target: '_blank', rel: 'noopener', textContent: 'Open my report' });
      el.prepend(a);
    }
    el.hidden = false;
  };
}

window.KeepersPlayer = { mount, reportBar };
