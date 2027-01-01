// Works out where every ayah starts in a reciter's surah recordings, for a reciter nobody has published
// ayah timings for (Alaa Aql): the recitation is transcribed on this computer, the transcript's letters
// are matched to the mushaf's, and each boundary is moved to the pause in the sound nearest to it.
// The transcript only places the ayat: what the app shows is always the mushaf's own text.
//
//   node tool/align_quran.mjs <work folder> [first surah] [last surah]
//
// <work>/mp3/NNN.mp3 are the recordings and <work>/srt20/NNN.srt their transcripts. Writes
// <work>/align/NNN.json: [{ a, t, how, conf, pause }] with t in milliseconds from the file's start.
import fs from 'node:fs';
import path from 'node:path';
import { spawnSync } from 'node:child_process';

export const [work, firstArg = '1', lastArg = '114'] = process.argv.slice(2);
const SRT = process.env.SRT ?? 'srt20';
const QUEUE = +(SRT.match(/\d+/)?.[0] ?? 20);
const quran = JSON.parse(fs.readFileSync(new URL('../assets/data/quran.json', import.meta.url)));
export const ayat = {};
for (const p of quran.pages) for (const [s, a, t] of p) (ayat[s] ??= [])[a - 1] = t;

/** The bare letters a listener writes: no marks, one alif, no alif at all (the mushaf often leaves it out). */
export const bare = (s) =>
  s
    .replace(/[\u0610-\u061a\u064b-\u065f\u0670\u06d6-\u06ed\u0640]/g, '')
    .replace(/[أإآٱءئؤ]/g, 'ا')
    .replace(/ى/g, 'ي')
    .replace(/ة/g, 'ه')
    .replace(/[^ا-ي]/g, '')
    .replace(/[اوي]/g, '');

// The letters that open surahs are recited by their names.
const openers = { الم: 'ألف لام ميم', المص: 'ألف لام ميم صاد', الر: 'ألف لام را', المر: 'ألف لام ميم را', كهيعص: 'كاف ها يا عين صاد', طه: 'طا ها', طسم: 'طا سين ميم', طس: 'طا سين', يس: 'يا سين', ص: 'صاد', حم: 'حا ميم', عسق: 'عين سين قاف', ق: 'قاف', ن: 'نون' };
const strip = (s) => s.replace(/[\u0610-\u061a\u064b-\u065f\u0670\u06d6-\u06ed\u0640]/g, '').replace(/ٱ/g, 'ا');
export const spoken = (s, a, t) => {
  if (a > 2) return t;
  const w = t.split(/\s+/);
  const o = openers[strip(w[0])];
  return o && !(s !== 20 && strip(w[0]) === 'طه') ? [o, ...w.slice(1)].join(' ') : t;
};

const srtTime = (x) => {
  const [h, m, r] = x.split(':');
  return +h * 3600 + +m * 60 + +r.replace(',', '.');
};
export function segments(file) {
  const out = [];
  for (const block of fs.readFileSync(file, 'utf8').split(/\r?\n\r?\n/)) {
    const lines = block.trim().split(/\r?\n/);
    const k = lines.findIndex((l) => l.includes('-->'));
    if (k < 0) continue;
    const [f, t] = lines[k].split('-->').map((x) => srtTime(x.trim()));
    const line = lines.slice(k + 1).join(' ');
    // What the transcriber makes up over silence.
    if (/نانسي|اشتركوا|القناة|ترجمة /.test(line)) continue;
    const text = bare(line);
    if (text) out.push({ f, t, text });
  }
  return out;
}

/** Loudness every 10 ms, in dB. */
export function envelope(mp3) {
  const r = spawnSync('ffmpeg', ['-v', 'error', '-i', mp3, '-vn', '-ac', '1', '-ar', '8000', '-f', 's16le', '-'], { maxBuffer: 1 << 30 });
  const b = new Int16Array(r.stdout.buffer, r.stdout.byteOffset, r.stdout.length >> 1);
  const n = Math.floor(b.length / 80);
  const e = new Float32Array(n);
  for (let i = 0; i < n; i++) {
    let s = 1;
    for (let k = i * 80; k < i * 80 + 80; k++) s += b[k] * b[k];
    e[i] = 10 * Math.log10(s / 80);
  }
  return e;
}

/**
 * The pauses: where the sound drops well under its surroundings. The recordings echo, so there is no
 * true silence; a pause is a dip of the smoothed loudness, and the next words begin at its far edge.
 */
export function pauses(e, least = 9) {
  const sm = new Float32Array(e.length);
  let acc = 0;
  const W = 12; // 120 ms
  for (let i = 0; i < e.length + W; i++) {
    if (i < e.length) acc += e[i];
    if (i >= W) acc -= e[i - W];
    const c = i - W / 2;
    if (c >= 0 && c < e.length) sm[c] = acc / W;
  }
  const out = [];
  const R = 150; // look 1.5 s either way for the voice's own level
  for (let i = 1; i < sm.length - 1; i++) {
    if (!(sm[i] <= sm[i - 1] && sm[i] < sm[i + 1])) continue;
    let l = -99, r = -99;
    for (let k = Math.max(0, i - R); k < i; k++) if (sm[k] > l) l = sm[k];
    for (let k = i; k < Math.min(sm.length, i + R); k++) if (sm[k] > r) r = sm[k];
    const depth = Math.min(l, r) - sm[i];
    if (depth < least) continue;
    // The onset: the last quiet moment before the voice rises again.
    let on = i;
    while (on < sm.length - 1 && on - i < 120 && sm[on + 1] < sm[i] + Math.min(8, depth * 0.45)) on++;
    const p = { at: i / 100, on: on / 100, depth };
    const last = out.at(-1);
    if (last && p.at - last.at < 0.35) {
      if (p.depth > last.depth) out[out.length - 1] = { ...p, on: Math.max(p.on, last.on) };
    } else out.push(p);
  }
  return out;
}

/** Each mushaf letter's time by the best alignment of the two letter strings (banded edit distance). */
export function align(ref, hyp, hypT) {
  const n = ref.length, m = hyp.length;
  const B = Math.min(Math.max(600, Math.abs(n - m) + 400), m);
  const width = 2 * B + 1;
  const dir = new Uint8Array((n + 1) * width);
  let prev = new Float64Array(width).fill(1e9), cur = new Float64Array(width);
  const mid = (i) => Math.round((i * m) / n);
  for (let i = 0; i <= n; i++) {
    cur.fill(1e9);
    const c = mid(i), pc = i ? mid(i - 1) : 0;
    for (let w = 0; w < width; w++) {
      const j = c - B + w;
      if (j < 0 || j > m) continue;
      if (i === 0) {
        cur[w] = j * 0.9;
        dir[w] = 2;
        continue;
      }
      const pw = j - pc + B; // same j in the row before
      let best = 1e9, d = 0;
      if (pw - 1 >= 0 && pw - 1 < width && j > 0) {
        const v = prev[pw - 1] + (ref[i - 1] === hyp[j - 1] ? 0 : 1.3);
        if (v < best) (best = v), (d = 1);
      }
      if (pw >= 0 && pw < width) {
        const v = prev[pw] + 1;
        if (v < best) (best = v), (d = 3);
      }
      if (w > 0) {
        const v = cur[w - 1] + 0.9;
        if (v < best) (best = v), (d = 2);
      }
      cur[w] = best;
      dir[i * width + w] = d;
    }
    [prev, cur] = [cur, prev];
  }
  const at = new Int32Array(n).fill(-1);
  let i = n, j = m;
  while (i > 0) {
    const w = j - mid(i) + B;
    const d = dir[i * width + w];
    if (d === 1) {
      if (ref[i - 1] === hyp[j - 1]) at[i - 1] = j - 1;
      i--, j--;
    } else if (d === 3) i--;
    else if (d === 2 && j > 0) j--;
    else break;
  }
  return at;
}

export function alignSurah(s) {
  const nnn = String(s).padStart(3, '0');
  const segs = segments(path.join(work, SRT, `${nnn}.srt`));
  const e = envelope(path.join(work, 'mp3', `${nnn}.mp3`));
  const ps = pauses(e);
  const texts = ayat[s].map((t, i) => bare(spoken(s, i + 1, t)));
  const head = s === 1 || s === 9 ? '' : bare('بسم الله الرحمن الرحيم');
  let ref = head;
  const starts = texts.map((t) => {
    const k = ref.length;
    ref += t;
    return k;
  });
  let hyp = '';
  const seg = [], frac = [];
  segs.forEach((x, k) => {
    for (let i = 0; i < x.text.length; i++) (hyp += x.text[i]), seg.push(k), frac.push((i + 0.5) / x.text.length);
  });
  const at = align(ref, hyp);
  const time = (j) => segs[seg[j]].f + frac[j] * (segs[seg[j]].t - segs[seg[j]].f);
  const out = [];
  starts.forEach((k, i) => {
    const t = texts[i];
    if (i === 0 && !head) return out.push({ a: 1, t: 0, how: 'start', conf: 1 });
    // The nearest heard letters on each side of the boundary.
    let l = k - 1, r = k;
    while (l >= 0 && at[l] < 0) l--;
    while (r < ref.length && at[r] < 0) r++;
    const before = l >= 0 ? at[l] : -1, after = r < ref.length ? at[r] : hyp.length;
    const near = [...Array(8).keys()];
    const conf = (near.filter((d) => k - 1 - d >= 0 && at[k - 1 - d] >= 0).length / Math.min(8, k) + near.filter((d) => k + d < ref.length && at[k + d] >= 0).length / Math.min(8, ref.length - k)) / 2;
    const tl = before >= 0 ? time(before) : 0, tr = after < hyp.length ? time(after) : e.length / 100;
    const edge = before >= 0 && after < hyp.length && seg[before] !== seg[after];
    // The transcriber hears 20 s at a time: a line that ends there was cut by the clock, not by a pause.
    const q = edge ? segs[seg[after]].f % QUEUE : 9;
    const split = edge && Math.min(q, QUEUE - q) > 0.25;
    // Between two lines of the transcript the boundary is the line's own; inside one it is an estimate.
    const est = edge ? segs[seg[after]].f : (tl + tr) / 2;
    const reach = split ? 1.2 : 2.5;
    let best = null;
    for (const p of ps) {
      if (p.on < est - reach - 1 || p.at > est + reach + 1) continue;
      const d = Math.abs((p.at + p.on) / 2 - est);
      if (d > reach) continue;
      const score = Math.min(p.depth, 30) - d * (split ? 9 : 5);
      if (!best || score > best.score) best = { ...p, score, d };
    }
    out.push({ a: i + 1, t: Math.round((best ? best.on : est) * 1000), at: best ? Math.round(best.at * 1000) : null, est: Math.round(est * 1000), how: split ? 'line' : 'inside', conf: +conf.toFixed(2), pause: best ? +best.depth.toFixed(1) : 0, gap: r - l - 1, near: ps.filter((p) => Math.abs((p.at + p.on) / 2 - est) < 4).map((p) => Math.round(p.on * 1000)) });
  });
  return { s, ms: e.length * 10, ayat: out };
}

if (process.argv[1] && import.meta.url.endsWith(path.basename(process.argv[1]))) {
  fs.mkdirSync(path.join(work, 'align'), { recursive: true });
  for (let s = +firstArg; s <= +lastArg; s++) {
    const nnn = String(s).padStart(3, '0');
    if (!fs.existsSync(path.join(work, SRT, `${nnn}.srt`))) continue;
    const r = alignSurah(s);
    fs.writeFileSync(path.join(work, 'align', `${nnn}.json`), JSON.stringify(r));
    const n = r.ayat.length, line = r.ayat.filter((x) => x.how !== 'inside').length, sure = r.ayat.filter((x) => x.conf >= 0.75 && x.pause >= 12).length;
    const back = r.ayat.filter((x, i) => i && x.t <= r.ayat[i - 1].t + 300).length;
    console.log(`${nnn}: ${n} ayat, ${line} at a line, ${sure} sure, ${back} out of order`);
  }
}
