// Puts the boundaries of tool/align_quran.mjs, corrected by tool/align_quran_check.mjs, into
// assets/data/own_timings.json: per reading, `starts` (each ayah's start and the last one's end, in
// milliseconds) and `files` (surahs taken from another upload of the same recording, with a constant bitrate).
//
//   node tool/build_own_timings.mjs <work folder> <reading id>
//
// <work>/src.json names the other upload's files and <work>/offs.json how far its sound is shifted.
import fs from 'node:fs';
import path from 'node:path';

const [work, id] = process.argv.slice(2);
const OUT = new URL('../assets/data/own_timings.json', import.meta.url);
const ALT = 'https://archive.org/download/a015aaaaaaaaaaaaas/';
const read = (...p) => JSON.parse(fs.readFileSync(path.join(work, ...p), 'utf8'));
const src = new Map(read('src.json').map((x) => [+x.n, x]));
const offs = read('offs.json');
const has = (...p) => fs.existsSync(path.join(work, ...p));
/** The second listening, to the short ayat (SHORT=1), and the boundaries set by ear after that ("surah:ayah": ms). */
const short = (n) => (has('short', `${n}.json`) ? read('short', `${n}.json`) : []);
const fix = has('fix.json') ? read('fix.json') : {};
const starts = {}, files = {};
let moved = 0, weak = 0, checked = 0, sampled = 0, sampleRight = 0;
for (let s = 1; s <= 114; s++) {
  const n = String(s).padStart(3, '0');
  const { ayat, ms } = read('align', `${n}.json`);
  const t = ayat.map((x) => x.t);
  for (const c of read('check', `${n}.json`)) {
    checked++;
    if (c.sure) sampled++, (sampleRight += c.t === c.was && c.score >= 0.75);
    if (c.t !== t[c.a - 1]) moved++;
    t[c.a - 1] = c.t;
    if (c.score < 0.75 && !fix[`${s}:${c.a}`]) weak++, console.log('weak', `${s}:${c.a}`, c.t, c.score, (c.h ?? []).join(' | '));
  }
  for (const c of short(n)) if (c.t !== c.was && c.score >= 0.78) t[c.a - 1] = c.t;
  for (let a = 1; a <= t.length; a++) if (fix[`${s}:${a}`]) t[a - 1] = fix[`${s}:${a}`];
  t.push(ms);
  const shift = offs[n]?.[2][0] ?? 0;
  if (offs[n]) files[s] = ALT + encodeURIComponent(src.get(s).cn);
  starts[s] = t.map((x, i) => (x === 0 ? 0 : x + (i < t.length - 1 ? shift : 0)));
  for (let i = 1; i < t.length; i++) if (t[i] - t[i - 1] < 700) console.log('short', `${s}:${i}`, t[i - 1], t[i]);
}
const all = fs.existsSync(OUT) ? JSON.parse(fs.readFileSync(OUT, 'utf8')) : {};
all[id] = { files, starts };
fs.writeFileSync(OUT, JSON.stringify(all));
console.log({ ayat: Object.values(starts).reduce((a, x) => a + x.length - 1, 0), checked, moved, weak, sampled, sampleRight, files: Object.keys(files).length });
