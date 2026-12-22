// Transcribes samples of every lesson of an Internet Archive item on this computer (whisper.cpp
// through ffmpeg's whisper filter), so a text's units can be placed in the lessons that explain it
// (tool/align_text.mjs). The transcripts are only used to place the text: they are never shown,
// since a machine transcript is not the sheikh's words.
//
//   node tool/transcribe_lessons.mjs <archive item> [every seconds=180] [sample seconds=60] [first] [last]
//
// every=0 transcribes whole lessons. Output, per lesson: <WORK>/<item>/l<n>.json, [{ t, text }], and
// the item's lessons in <WORK>/<item>/lessons.json. WORKERS (default 2) lessons go through the
// graphics card at once.
import fs from 'node:fs';
import path from 'node:path';
import { execFile } from 'node:child_process';
import { promisify } from 'node:util';

const run = promisify(execFile);
const [item, everyArg = '180', lenArg = '60', firstArg, lastArg] = process.argv.slice(2);
if (!item) throw new Error('Give the archive item.');
const BASE = `https://archive.org/download/${item}/`;
const WORK = path.join(process.env.LESSONS_WORK ?? 'E:/dev/tmp/lessons', item);
const MODEL = process.env.WHISPER_MODEL ?? 'E:/dev/models/ggml-large-v3-turbo-q5_0.bin';
const GPU = process.env.WHISPER_GPU ?? '1'; // the NVIDIA card here; 0 is the built-in Intel one
const EVERY = +everyArg;
const LEN = +lenArg;
fs.mkdirSync(WORK, { recursive: true });

/** The item's original MP3 files in name order, numbered from 1. */
async function lessons() {
  const meta = await (await fetch(`https://archive.org/metadata/${item}`)).json();
  const files = meta.files
    .filter((f) => /\.mp3$/i.test(f.name) && f.source === 'original')
    .sort((a, b) => a.name.localeCompare(b.name, 'en', { numeric: true }));
  const out = [];
  for (const [i, f] of files.entries()) {
    let d = Math.round(+f.length);
    // Some items carry no length; the file's own header says it.
    if (!Number.isFinite(d) || d <= 0) d = Math.round(await probe(BASE + encodeURIComponent(f.name)));
    out.push({ n: i + 1, f: f.name, d, size: +f.size });
  }
  fs.writeFileSync(path.join(WORK, 'lessons.json'), JSON.stringify({ item, lessons: out }, null, 1));
  return out;
}

async function probe(url) {
  const { stdout } = await run('ffprobe', ['-v', 'error', '-show_entries', 'format=duration', '-of', 'default=nw=1:nk=1', url], { maxBuffer: 1 << 20 });
  return +stdout.trim();
}

/** Windows [start, length] in seconds: the opening five minutes, then LEN every EVERY (or all of it). */
const windows = (d) => {
  if (EVERY <= 0) {
    const w = [];
    for (let t = 0; t < d; t += 600) w.push([t, Math.min(600, d - t)]);
    return w;
  }
  const w = [[0, Math.min(300, d)]];
  for (let t = 300; t < d - 20; t += EVERY) w.push([t, Math.min(LEN, d - t)]);
  return w;
};

/** The whole lesson file, downloaded once (seeking over the network costs a minute a sample). */
async function download(lesson) {
  const file = path.join(WORK, `l${lesson.n}.mp3`);
  for (let tryNo = 1; ; tryNo++) {
    try {
      if (fs.existsSync(file) && fs.statSync(file).size === lesson.size) return file;
      await run('curl', ['-s', '-L', '--retry', '5', '-C', '-', '-o', file, BASE + encodeURIComponent(lesson.f)], { maxBuffer: 1 << 20 });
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

const doneFile = (lesson) => path.join(WORK, `l${lesson.n}.json`);

async function transcribe(lesson, mp3) {
  const done = doneFile(lesson);
  if (fs.existsSync(done)) return JSON.parse(fs.readFileSync(done, 'utf8'));
  const file = await mp3;
  const gap = Buffer.alloc(32000); // a second of silence between samples
  const parts = [];
  const map = []; // [start in the joined audio, start in the lesson, length]
  let at = 0;
  for (const [i, [s, l]] of windows(lesson.d).entries()) {
    const b = await pcm(file, s, l, path.join(WORK, `w${lesson.n}_${i}.raw`));
    map.push([at, s, b.length / 32000]);
    parts.push(b, gap);
    at += b.length / 32000 + 1;
  }
  const data = Buffer.concat(parts);
  fs.writeFileSync(path.join(WORK, `l${lesson.n}.wav`), Buffer.concat([wavHeader(data.length), data]));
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
  for (const f of [`l${lesson.n}.wav`, `l${lesson.n}.mp3`, srt]) fs.rmSync(path.join(WORK, f), { force: true });
  return segs;
}

const all = await lessons();
const todo = all.filter((l) => l.n >= +(firstArg ?? 1) && l.n <= +(lastArg ?? all.length));
const mp3s = new Map();
const fetchAhead = (i) => {
  for (const l of todo.slice(i, i + 4)) if (!mp3s.has(l.n) && !fs.existsSync(doneFile(l))) mp3s.set(l.n, download(l));
};
let next = 0;
async function worker() {
  while (next < todo.length) {
    const i = next++;
    const lesson = todo[i];
    const t0 = Date.now();
    fetchAhead(i);
    const segs = await transcribe(lesson, mp3s.get(lesson.n));
    mp3s.delete(lesson.n);
    console.log(`${item} lesson ${lesson.n}/${all.length}: ${segs.length} segments (${Math.round((Date.now() - t0) / 1000)}s)`);
  }
}
await Promise.all(Array.from({ length: +(process.env.WORKERS ?? 2) }, worker));
console.log(`${item}: done`);
