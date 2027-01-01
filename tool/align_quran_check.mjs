// Listens to the boundaries tool/align_quran.mjs was not sure of (and a sample of the others): the sound is
// cut at every pause near the boundary, and the cut whose two sides read as the end of one ayah and the
// start of the next is the right one.
//
//   node tool/align_quran_check.mjs <work folder> <first surah> <last surah> [sample every=25]
// SHORT=1 listens to every short ayah it was sure of, and nothing else.
//
// Writes <work>/check/NNN.json: [{ a, sure, was, t, score, was Score }], scores 0 (wrong) to 1.
import fs from 'node:fs';
import path from 'node:path';
import { spawnSync } from 'node:child_process';
import { ayat, bare, envelope, pauses, segments, spoken } from './align_quran.mjs';

const [work, first, last, everyArg = '25'] = process.argv.slice(2);
const SIDE = 8, WIN = 20; // seconds heard on each side; the transcriber takes 20 s at a time
const RATE = 16000;

/** How well [hyp] begins with [ref] (both bare letters), 0..1. */
function begins(ref, hyp) {
  const n = Math.min(ref.length, 9);
  if (!n) return 1;
  const a = ref.slice(0, n);
  let prev = [...Array(n + 4).keys()];
  const b = hyp.slice(0, n + 3);
  let best = n;
  for (let i = 1; i <= n; i++) {
    const cur = [i];
    for (let j = 1; j <= b.length; j++) cur[j] = Math.min((prev[j] ?? 99) + 1, cur[j - 1] + 1, (prev[j - 1] ?? 99) + (a[i - 1] === b[j - 1] ? 0 : 1));
    prev = cur;
  }
  best = Math.min(...prev.slice(0, b.length + 1));
  return Math.max(0, 1 - best / n);
}
/**
 * Where the boundary is in what was heard around a cut: [L] is the text before the cut, [R] after it, and
 * the answer is in seconds from the cut (null when the two ayat's words are not both there).
 */
function locate(prev, next, L, R) {
  const H = L + R;
  let best = null;
  for (let p = 0; p <= H.length; p++) {
    const A = begins(rev(prev), rev(H.slice(0, p))), B = begins(next, H.slice(p));
    if (!best || A + B > best.v) best = { v: A + B, p };
  }
  if (!best || best.v < 1.2) return null;
  const { p } = best;
  return p <= L.length ? -SIDE * (1 - p / Math.max(1, L.length)) : (SIDE * (p - L.length)) / Math.max(1, R.length);
}
const rev = (s) => [...s].reverse().join('');

fs.mkdirSync(path.join(work, 'check'), { recursive: true });
for (let s = +first; s <= +last; s++) {
  const nnn = String(s).padStart(3, '0');
  const f = path.join(work, 'align', `${nnn}.json`);
  if (!fs.existsSync(f)) continue;
  const { ayat: list, ms } = JSON.parse(fs.readFileSync(f));
  const text = ayat[s].map((t, i) => bare(spoken(s, i + 1, t)));
  const first1 = [];
  list.forEach((x, i) => {
    if (x.how === 'start') return;
    const sure = x.conf >= 0.99 && x.pause >= 12 && x.how === 'line' && x.gap === 0;
    const short = s >= 78 || (list[i + 1]?.t ?? Infinity) - x.t < 7000 || x.t - (list[i - 1]?.t ?? 0) < 7000;
    if (process.env.SHORT ? !sure || !short : sure && (i * 7 + s) % +everyArg) return;
    first1.push({ i, t: x.t, sure });
  });
  const out = [];
  if (first1.length) {
    const by = new Map();
    const r = spawnSync('ffmpeg', ['-v', 'error', '-i', path.join(work, 'mp3', `${nnn}.mp3`), '-vn', '-ac', '1', '-ar', `${RATE}`, '-f', 's16le', '-'], { maxBuffer: 2 ** 31 - 1 });
    const pcm = r.stdout;
    const listen = (jobs) => {
      if (!jobs.length) return;
    const all = Buffer.alloc(jobs.length * 2 * WIN * RATE * 2);
    const at = (sec) => Math.max(0, Math.min(pcm.length, Math.round(sec * RATE) * 2));
    jobs.forEach((j, k) => {
      const t = j.t / 1000;
      pcm.copy(all, (2 * k * WIN + 1) * RATE * 2, at(t - SIDE), at(t));
      pcm.copy(all, ((2 * k + 1) * WIN + 1) * RATE * 2, at(t), at(t + SIDE));
    });
    const raw = `check/${nnn}.raw`, srt = `check/${nnn}.srt`;
    fs.writeFileSync(path.join(work, raw), all);
    const w = spawnSync('ffmpeg', ['-v', 'error', '-y', '-f', 's16le', '-ar', `${RATE}`, '-ac', '1', '-i', raw, '-af', `asetnsamples=n=1600:p=0,whisper=model=${process.env.MODEL ?? '../../models/ggml-large-v3-turbo-q5_0.bin'}:language=ar:queue=${WIN}:gpu_device=1:destination=${srt}:format=srt`, '-f', 'null', '-'], { cwd: work });
    if (w.status) throw new Error(w.stderr.toString().slice(0, 500));
    const heard = Array(jobs.length * 2).fill('');
    for (const g of segments(path.join(work, srt))) heard[Math.min(heard.length - 1, Math.floor((g.f + 0.5) / WIN))] += g.text;
    fs.rmSync(path.join(work, raw));
    jobs.forEach((j, k) => {
      const before = j.i ? text[j.i - 1] : bare('بسم الله الرحمن الرحيم');
      const A = begins(rev(before), rev(heard[2 * k])), B = begins(text[j.i], heard[2 * k + 1]);
      if (!by.has(j.i)) by.set(j.i, { sure: j.sure, c: [] });
      by.get(j.i).c.push({ t: j.t, v: +((A + B) / 2).toFixed(2), A: +A.toFixed(2), B: +B.toFixed(2), h: [heard[2 * k], heard[2 * k + 1]] });
    });
    };
    listen(first1);
    listen([...by].filter(([, x]) => x.c[0].v < 0.78).flatMap(([i, x]) => [...new Set(list[i].near)].filter((t) => t !== list[i].t).map((t) => ({ i, t, sure: x.sure }))));
    // Still wrong: the ayat run on without a clear pause, or the cut is far off. What was heard says where
    // the boundary is; go there (or look further either way), and listen again.
    const dips = pauses(envelope(path.join(work, 'mp3', `${nnn}.mp3`)), 3).map((d) => Math.round(d.on * 1000));
    for (let round = 0; round < 3; round++) {
      const next = [];
      for (const [i, x] of by) {
        const top = x.c.reduce((a, b) => (b.v > a.v ? b : a));
        if (top.v >= 0.78) continue;
        const had = new Set(x.c.map((y) => y.t)), want = new Set();
        const before = i ? text[i - 1] : bare('بسم الله الرحمن الرحيم');
        for (const y of x.c) {
          const d = locate(before, text[i], ...y.h);
          if (d === null) continue;
          const t = Math.round(y.t + d * 1000);
          const close = dips.filter((z) => Math.abs(z - t) < 1100).sort((a, b) => Math.abs(a - t) - Math.abs(b - t)).slice(0, 3);
          for (const z of close.length ? close : [t]) want.add(z);
        }
        if (!want.size) for (const d of [-7000, 7000].map((z) => z * (round + 1))) want.add(x.c[0].t + d);
        const lo = i ? list[i - 1].t + 400 : 400, hi = i + 1 < list.length ? list[i + 1].t + 6000 : ms;
        for (const t of [...want].filter((t) => !had.has(t) && t > lo && t < hi).slice(0, 5)) next.push({ i, t, sure: x.sure });
      }
      listen(next);
    }
    for (const [i, { sure, c }] of by) {
      const was = c[0];
      const best = c.reduce((x, y) => (y.v > x.v + 0.05 ? y : x));
      out.push({ a: i + 1, sure, was: was.t, wasScore: was.v, t: best.t, score: best.v, h: best.v < 0.75 ? [(i ? text[i - 1] : '').slice(-12), text[i].slice(0, 12), ...best.h] : undefined });
    }
  }
  fs.writeFileSync(path.join(work, 'check', `${nnn}.json`), JSON.stringify(out));
  const u = out.filter((x) => !x.sure), k = out.filter((x) => x.sure);
  console.log(`${nnn}: ${u.length} unsure (${u.filter((x) => x.t !== x.was).length} moved, ${u.filter((x) => x.score < 0.75).length} still weak), sample ${k.length} (${k.filter((x) => x.score >= 0.75 && x.t === x.was).length} right)`);
}
