// Does "Open my report" give the letters the cartridge gives?
//
//   node test.mjs GAME_FOLDER [GAME ...]       such as: node test.mjs ../../games/01-arcade 21 22
//
// A ten-year game takes a few minutes, so give it a few at a time, side by side.
//
// tools/compare.py in each game leaves the whole games it played in build/: the stick's schedule, and the
// cartridge's memory with the code on show. Here each is played again, and as in the page the console is asked twice
// a second whether the game is over. It must say no until the end, and report.js must then make the same letters.
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { execFileSync } from 'node:child_process';
import { buildSync } from 'esbuild';

const [folder, ...only] = process.argv.slice(2);
const build = path.resolve(folder, 'build'), site = path.basename(folder).slice(3);
const page = path.resolve('..', site), rom = path.join(page, fs.readdirSync(page).find((f) => /^\w+\.bin$/.test(f)));
const spec = path.join(page, 'report.json'), name = path.basename(rom, '.bin');
const syms = Object.fromEntries([...fs.readFileSync(path.join(build, name + '.sym'), 'utf8').matchAll(/^(\w+)\s+([0-9a-f]{4})\b/gm)].map((m) => [m[1], m[2]]));
const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'report-'));
buildSync({ entryPoints: ['report.js'], bundle: true, platform: 'node', format: 'cjs', outfile: path.join(dir, 'report.cjs'), logLevel: 'error' });
// The game's own trace.mjs, with the button's questions put into it.
let trace = fs.readFileSync(path.join(folder, 'tools/trace.mjs'), 'utf8');
const put = (after, text) => { if (trace.split(after).length !== 2) throw new Error('trace.mjs has changed: ' + after); trace = trace.replace(after, after + text); };
put('let frameSeen = -1;', `
const { peek, letters } = require(${JSON.stringify(path.join(dir, 'report.cjs'))});
const spec = JSON.parse(fs.readFileSync(${JSON.stringify(spec)}));
let was = null, asked = 0, early = 0;
const ask = () => { if (was || frames - asked < 30) return; asked = frames; if (frames > 60 && peek(board, spec).over) { was = peek(board, spec, true); early = maxTicks - lastTick; } };`);
put('frameSeen = frames;', ' ask();');
put('if (stuck) {', `}
for (let i = 0; !was && i < 60 * 262; i++) { board.tick(228); ask(); }
console.log(JSON.stringify({ code: was && await letters(rom, spec, was), early }));
process.exit(0);
{`);
fs.writeFileSync(path.join(dir, 'trace.mjs'), trace);

let bad = 0, good = 0;
const games = fs.readdirSync(build).filter((f) => /^trace-.*\.bin\.ram$/.test(f)).sort().filter((f) => !only.length || only.includes(f.slice(6, -8)));
for (const f of games) {
  const id = f.slice(6, -8), schedule = path.join(build, `schedule-${id}.json`);
  const s = JSON.parse(fs.readFileSync(schedule, 'utf8')), ram = fs.readFileSync(path.join(build, f)), { bank, at, game } = JSON.parse(fs.readFileSync(spec, 'utf8'));
  const played = path.join(build, `compare-${id}.bin`), a = fs.readFileSync(played), b = fs.readFileSync(rom);   // the cartridge with this game's seed in it
  if (a.filter((v, i) => v !== b[i]).length > 24) { console.log(`${site} ${id}: left out, it was played on another build`); continue; }
  const out = execFileSync('node', [path.join(dir, 'trace.mjs'), played, schedule, '/dev/null', syms.TickNo, String(s.length), syms.ShopOpen ?? syms.OfficeOpen], { encoding: 'utf8', maxBuffer: 1 << 26 });
  const { code, early } = JSON.parse(out.trim().split('\n').pop());
  const letter = (v) => '0123456789ABCDEFGHIJKLMNOPQRSTUV'[v] ?? '?';
  const want = code && game + [...ram.subarray(bank * 1024 + at, bank * 1024 + at + code.length - 1)].map(letter).join('');
  if (code && code === want && early <= 1) { good++; console.log(`${site} ${id}: right, ${code.length} letters`); }
  else { bad++; console.log(`${site} ${id}: ${code ? (early > 1 ? `said over ${early} ticks early` : `differs\n  ${code}\n  ${want}`) : 'no letters'}`); }
}
console.log(`${site}: ${good} right, ${bad} wrong`);
process.exit(bad ? 1 : 0);
