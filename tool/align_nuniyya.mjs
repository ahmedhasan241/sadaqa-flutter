// Finds where in each of Sheikh Ibn Uthaymeen's 60 lessons on «النونية» each verse is read, so the
// app can show the verse being explained while a lesson plays.
//
// Samples of each lesson (the first 5 minutes, then one minute every 3 minutes) are transcribed on
// this computer with whisper.cpp (ffmpeg's whisper filter), and every sample is matched against
// the poem's text. The transcripts only place the verses: they are never shown, since a machine
// transcript is not the sheikh's words. Output: tool/mutun/nuniyya_1.json (read by build_mutun.mjs).
// The other explanations go through transcribe_lessons.mjs and align_text.mjs.
//
//   node tool/align_nuniyya.mjs <OpenITI text file> [first lesson] [last lesson]
//
// Needs ffmpeg with the whisper filter, and the model at E:/dev/models (WHISPER_MODEL to change).
import fs from 'node:fs';
import path from 'node:path';
import { execFile } from 'node:child_process';
import { promisify } from 'node:util';
import { fileURLToPath } from 'node:url';
import { readNuniyya, plain } from './nuniyya_text.mjs';

const run = promisify(execFile);
const here = path.dirname(fileURLToPath(import.meta.url));
const ITEM = 'alnooniyah_1_othaimeen_C_39';
const BASE = `https://archive.org/download/${ITEM}/`;
const WORK = process.env.NUNIYYA_WORK ?? 'E:/dev/tmp/nuniyya';
const MODEL = process.env.WHISPER_MODEL ?? 'E:/dev/models/ggml-large-v3-turbo-q5_0.bin';
const GPU = process.env.WHISPER_GPU ?? '1'; // the NVIDIA card here; 0 is the built-in Intel one
const OUT = path.join(here, 'mutun', 'nuniyya_1.json');

const [textFile, firstArg, lastArg] = process.argv.slice(2);
if (!textFile) throw new Error('Give the OpenITI text file of the poem.');
const poem = readNuniyya(textFile);
fs.mkdirSync(WORK, { recursive: true });

// ---- 1. Transcribe samples of each lesson ---------------------------------------------------

async function lessons() {
  const meta = await (await fetch(`https://archive.org/metadata/${ITEM}`)).json();
  return meta.files
    .filter((f) => /_C_\d+\.mp3$/.test(f.name))
    .sort((a, b) => a.name.localeCompare(b.name))
    .map((f, i) => ({ n: i + 1, f: f.name, d: Math.round(+f.length), size: +f.size }));
}

/** Windows [start, length] in seconds: the opening, then a minute every three. */
const windows = (d) => {
  const w = [[0, Math.min(300, d)]];
  for (let t = 300; t < d - 20; t += 180) w.push([t, Math.min(60, d - t)]);
  return w;
};

/**
 * The whole lesson file, downloaded once: seeking inside the file over the network costs a minute
 * a sample, while the whole file comes down in about two.
 */
async function download(lesson) {
  const file = path.join(WORK, `l${lesson.n}.mp3`);
  for (let tryNo = 1; ; tryNo++) {
    try {
      if (fs.existsSync(file) && fs.statSync(file).size === lesson.size) return file;
      await run('curl', ['-s', '-L', '--retry', '5', '-C', '-', '-o', file, BASE + lesson.f], { maxBuffer: 1 << 20 });
      if (fs.statSync(file).size === lesson.size) return file;
      throw new Error(`lesson ${lesson.n}: ${fs.statSync(file).size} of ${lesson.size} bytes`);
    } catch (e) {
      if (tryNo >= 5) throw e;
      await new Promise((r) => setTimeout(r, 5000 * tryNo));
    }
  }
}

async function pcm(file, start, len, out) {
  await run('ffmpeg', ['-hide_banner', '-loglevel', 'error', '-ss', `${start}`, '-t', `${len}`, '-i', file, '-vn', '-ac', '1', '-ar', '16000', '-f', 's16le', '-y', out], { maxBuffer: 1 << 20 });
  const b = fs.readFileSync(out);
  fs.rmSync(out);
  return b;
}

const wavHeader = (bytes) => {
  const h = Buffer.alloc(44);
  h.write('RIFF', 0);
  h.writeUInt32LE(36 + bytes, 4);
  h.write('WAVEfmt ', 8);
  h.writeUInt32LE(16, 16);
  h.writeUInt16LE(1, 20);
  h.writeUInt16LE(1, 22);
  h.writeUInt32LE(16000, 24);
  h.writeUInt32LE(32000, 28);
  h.writeUInt16LE(2, 32);
  h.writeUInt16LE(16, 34);
  h.write('data', 36);
  h.writeUInt32LE(bytes, 40);
  return h;
};

const srtTime = (s) => {
  const [h, m, rest] = s.split(':');
  return +h * 3600 + +m * 60 + +rest.replace(',', '.');
};

/** The lesson's samples as [{ t: seconds into the lesson, text }], cached in WORK. */
const doneFile = (lesson) => path.join(WORK, `l${lesson.n}.json`);

async function transcribe(lesson, mp3) {
  const done = doneFile(lesson);
  if (fs.existsSync(done)) return JSON.parse(fs.readFileSync(done, 'utf8'));
  const file = await mp3;
  const ws = windows(lesson.d);
  // The samples, joined with a second of silence between.
  const gap = Buffer.alloc(32000);
  const parts = [];
  const map = []; // [start in the joined audio, start in the lesson, length]
  let at = 0;
  for (const [i, [s, l]] of ws.entries()) {
    const b = await pcm(file, s, l, path.join(WORK, `w${lesson.n}_${i}.raw`));
    map.push([at, s, b.length / 32000]);
    parts.push(b, gap);
    at += b.length / 32000 + 1;
  }
  const data = Buffer.concat(parts);
  const wav = path.join(WORK, `l${lesson.n}.wav`);
  fs.writeFileSync(wav, Buffer.concat([wavHeader(data.length), data]));
  // The filter's options are split on «:», so the model and output go by paths without a drive.
  const rel = (p) => path.relative(WORK, p).split(path.sep).join('/');
  const srt = `l${lesson.n}.srt`;
  await run(
    'ffmpeg',
    ['-hide_banner', '-loglevel', 'error', '-i', `l${lesson.n}.wav`, '-af', `whisper=model=${rel(MODEL)}:language=ar:queue=20:gpu_device=${GPU}:destination=${srt}:format=srt`, '-f', 'null', '-'],
    { cwd: WORK, maxBuffer: 1 << 24 },
  );
  const segs = [];
  for (const block of fs.readFileSync(path.join(WORK, srt), 'utf8').split(/\r?\n\r?\n/)) {
    const lines = block.trim().split(/\r?\n/);
    const times = lines.find((l) => l.includes('-->'));
    if (!times) continue;
    const t0 = srtTime(times.split('-->')[0].trim());
    const text = lines.slice(lines.indexOf(times) + 1).join(' ').trim();
    const w = [...map].reverse().find(([a]) => a <= t0 + 0.01);
    if (!w || !text || t0 > w[0] + w[2]) continue;
    segs.push({ t: Math.round((w[1] + t0 - w[0]) * 10) / 10, text });
  }
  fs.writeFileSync(done, JSON.stringify(segs));
  for (const f of [`l${lesson.n}.wav`, `l${lesson.n}.mp3`]) fs.rmSync(path.join(WORK, f), { force: true });
  return segs;
}

// ---- 2. Match what was heard against the verses ---------------------------------------------

const grams = (s) => {
  const t = plain(s).replace(/ /g, '');
  const g = new Set();
  for (let i = 0; i + 3 <= t.length; i++) g.add(t.slice(i, i + 3));
  return g;
};
const verseGrams = poem.verses.map(([a, b]) => grams(a + b));
const index = new Map();
verseGrams.forEach((g, v) => {
  for (const x of g) {
    if (!index.has(x)) index.set(x, []);
    index.get(x).push(v);
  }
});

/** The verse a stretch of speech reads, when it reads one clearly: [verse, share of it heard]. */
function bestVerse(text) {
  const g = grams(text);
  if (g.size < 12) return null;
  const count = new Map();
  for (const x of g) for (const v of index.get(x) ?? []) count.set(v, (count.get(v) ?? 0) + 1);
  let best = null;
  for (const [v, c] of count) {
    const share = c / verseGrams[v].size;
    if (verseGrams[v].size >= 14 && (!best || share > best[1])) best = [v, share];
  }
  return best && best[1] >= 0.62 ? best : null;
}

/** Hits [t, verse] of one lesson, each segment alone and joined with the next. */
function hits(segs) {
  const out = [];
  segs.forEach((s, i) => {
    for (const text of [s.text, i + 1 < segs.length && segs[i + 1].t - s.t < 30 ? s.text + ' ' + segs[i + 1].text : null]) {
      if (!text) continue;
      const b = bestVerse(text);
      if (b && !out.some(([t, v]) => v === b[0] && Math.abs(t - s.t) < 60)) out.push([s.t, b[0]]);
    }
  });
  return out.sort((a, b) => a[0] - b[0]);
}

/** The longest run of hits whose verses go forward with time: a verse quoted from elsewhere drops out. */
function forward(hs) {
  const n = hs.length;
  const len = new Array(n).fill(1);
  const prev = new Array(n).fill(-1);
  for (let i = 0; i < n; i++)
    for (let j = 0; j < i; j++)
      if (hs[j][1] <= hs[i][1] && hs[i][1] - hs[j][1] <= 120 && len[j] + 1 > len[i]) {
        len[i] = len[j] + 1;
        prev[i] = j;
      }
  let end = len.indexOf(Math.max(0, ...len));
  const keep = [];
  while (end >= 0) {
    keep.unshift(hs[end]);
    end = prev[end];
  }
  return keep;
}

const all = await lessons();
const first = +(firstArg ?? 1);
const last = +(lastArg ?? all.length);
const out = fs.existsSync(OUT) ? JSON.parse(fs.readFileSync(OUT, 'utf8')) : { item: ITEM, lessons: [] };
const todo = all.filter((l) => l.n >= first && l.n <= last);
// The next lessons download while these are transcribed.
const mp3s = new Map();
const fetchAhead = (i) => {
  for (const l of todo.slice(i, i + 4)) if (!mp3s.has(l.n) && !fs.existsSync(doneFile(l))) mp3s.set(l.n, download(l));
};
// Two lessons go through the graphics card at once (WORKERS to change); results keep their order.
let next = 0;
async function worker() {
  while (next < todo.length) {
    const i = next++;
    const lesson = todo[i];
    const t0 = Date.now();
    fetchAhead(i);
    const segs = await transcribe(lesson, mp3s.get(lesson.n));
    mp3s.delete(lesson.n);
    const marks = forward(hits(segs));
    out.lessons = out.lessons.filter((l) => l.n !== lesson.n).concat([{ ...lesson, marks }]).sort((a, b) => a.n - b.n);
    fs.writeFileSync(OUT, JSON.stringify(out, null, 0).replace(/\{"n"/g, '\n{"n"'));
    const vs = marks.map((m) => m[1]);
    console.log(`lesson ${lesson.n}: ${segs.length} segments, ${marks.length} verses placed${vs.length ? `, verses ${Math.min(...vs) + 1}–${Math.max(...vs) + 1}` : ''} (${Math.round((Date.now() - t0) / 1000)}s)`);
  }
}
await Promise.all(Array.from({ length: +(process.env.WORKERS ?? 2) }, worker));
