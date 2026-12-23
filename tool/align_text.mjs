// Places a text's units (tool/mutun.mjs) in the lessons of one of its explanations, from the
// samples tool/transcribe_lessons.mjs transcribed: every stretch of speech that reads a unit marks
// where that unit is read. The transcripts only place the units: they are never shown, since a
// machine transcript is not the sheikh's words. Output: tool/mutun/<text>_<explanation>.json.
//
//   node tool/align_text.mjs <text id> <explanation id>
import fs from 'node:fs';
import path from 'node:path';
import { MUTUN, rawText, lessonsWork, alignedFile } from './mutun.mjs';
import { plain } from './nuniyya_text.mjs';

const [id, eid] = process.argv.slice(2);
const m = MUTUN.find((x) => x.id === id);
const e = m?.explanations.find((x) => x.id === eid);
if (!e) throw new Error(`No explanation ${eid} of ${id}.`);
const { units } = m.parse(await rawText(m));
const poem = m.kind === 'poem';
const work = lessonsWork(e);
const { lessons } = JSON.parse(fs.readFileSync(path.join(work, 'lessons.json'), 'utf8'));

const grams = (s) => {
  const t = plain(s).replace(/ /g, '');
  const g = new Set();
  for (let i = 0; i + 3 <= t.length; i++) g.add(t.slice(i, i + 3));
  return g;
};
const unitGrams = units.map((u) => grams(Array.isArray(u) ? u.join('') : u));
const index = new Map();
unitGrams.forEach((g, u) => {
  for (const x of g) {
    if (!index.has(x)) index.set(x, []);
    index.get(x).push(u);
  }
});

/**
 * The unit a stretch of speech reads, when it reads one clearly. A verse must be mostly heard; a
 * prose unit, longer than what one line of speech says, must hold most of what was heard, and
 * hold it better than any other unit (a phrase that opens many units, «والدليل قوله تعالى»,
 * places nothing).
 */
function bestUnit(text) {
  const g = grams(text);
  if (g.size < (poem ? 12 : 18)) return null;
  const count = new Map();
  for (const x of g) for (const u of index.get(x) ?? []) count.set(u, (count.get(u) ?? 0) + 1);
  const scored = [];
  for (const [u, c] of count) {
    if (poem) {
      if (unitGrams[u].size >= 14) scored.push([u, c / unitGrams[u].size]);
    } else if (c >= 16) scored.push([u, c / Math.min(g.size, unitGrams[u].size)]);
  }
  scored.sort((a, b) => b[1] - a[1]);
  const [best, second] = scored;
  if (!best || best[1] < (poem ? 0.62 : 0.6)) return null;
  if (!poem && second && second[1] > best[1] - 0.06 && Math.abs(second[0] - best[0]) > 1) return null;
  return best;
}

/** Hits [t, unit] of one lesson, each segment alone and joined with the next. */
function hits(segs) {
  const out = [];
  segs.forEach((s, i) => {
    for (const text of [s.text, i + 1 < segs.length && segs[i + 1].t - s.t < 30 ? s.text + ' ' + segs[i + 1].text : null]) {
      if (!text) continue;
      const b = bestUnit(text);
      if (b && !out.some(([t, u]) => u === b[0] && Math.abs(t - s.t) < 60)) out.push([s.t, b[0]]);
    }
  });
  return out.sort((a, b) => a[0] - b[0]);
}

/**
 * The longest run of hits whose units go forward with time: a unit quoted from elsewhere drops out.
 * One step may skip at most a few minutes of reading: in a short text («ثلاثة الأصول», 75 units)
 * that is a dozen units, not most of the book.
 */
function forward(hs) {
  const gap = poem ? 120 : Math.min(60, Math.max(12, Math.round(units.length * 0.08)));
  const n = hs.length;
  const len = new Array(n).fill(1);
  const prev = new Array(n).fill(-1);
  for (let i = 0; i < n; i++)
    for (let j = 0; j < i; j++)
      if (hs[j][1] <= hs[i][1] && hs[i][1] - hs[j][1] <= gap && len[j] + 1 > len[i]) {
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

/**
 * Drops one or two marks at a lesson's start or end that sit far from the rest: a lesson ends or
 * opens on a phrase the book repeats elsewhere (a hadith quoted in two chapters), not on a jump of
 * dozens of units.
 */
function trimEdges(marks) {
  const jump = poem ? 60 : 25;
  let m = [...marks]; // units never go back (forward), so a jump is a difference
  for (const k of [1, 2]) {
    const i = m.length - k; // the last k marks, after a jump from the one before them
    if (m.length > k + 2 && m[i][1] - m[i - 1][1] > jump) {
      m = m.slice(0, i);
      break;
    }
  }
  for (const k of [1, 2]) {
    if (m.length > k + 2 && m[k][1] - m[k - 1][1] > jump) {
      m = m.slice(k);
      break;
    }
  }
  return m;
}

const out = { item: e.item, lessons: [] };
for (const l of lessons) {
  const f = path.join(work, `l${l.n}.json`);
  if (!fs.existsSync(f)) {
    console.log(`lesson ${l.n}: not transcribed yet`);
    continue;
  }
  const marks = trimEdges(forward(hits(JSON.parse(fs.readFileSync(f, 'utf8')))));
  out.lessons.push({ ...l, marks });
  const us = marks.map((x) => x[1]);
  console.log(`lesson ${l.n}: ${marks.length} placed${us.length ? `, units ${Math.min(...us) + 1}–${Math.max(...us) + 1}` : ''}`);
}
fs.mkdirSync(path.dirname(alignedFile(m, e)), { recursive: true });
fs.writeFileSync(alignedFile(m, e), JSON.stringify(out).replace(/\{"n"/g, '\n{"n"'));
console.log(`${m.id} ${e.id}: ${out.lessons.length}/${lessons.length} lessons → ${path.relative(process.cwd(), alignedFile(m, e))}`);
