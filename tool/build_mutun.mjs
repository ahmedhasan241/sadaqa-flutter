// Builds «المتون المشروحة»' data files for the app (assets/data) and the website (../sadaqa/public/data):
//   mutun.json        the texts, their explanations, and how many lessons and hours each has
//   matn_<id>.json    one text: its sections and units, and each explanation's lessons with the
//                     units each explains and where in it some are read (from tool/mutun/*.json)
//
//   node tool/build_mutun.mjs
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { MUTUN, NO_UNITS, rawText, alignedFile } from './mutun.mjs';

const here = path.dirname(fileURLToPath(import.meta.url));
const app = path.join(here, '..');
const site = path.join(app, '..', 'sadaqa');
const write = (name, data) => {
  const json = JSON.stringify(data);
  for (const dir of [path.join(app, 'assets/data'), path.join(site, 'public/data')]) fs.writeFileSync(path.join(dir, `${name}.json`), json);
  return json.length;
};
const median = (xs) => [...xs].sort((a, b) => a - b)[Math.floor(xs.length / 2)];

/**
 * Each lesson explains from the first unit read in it to the unit before the next lesson's first. A
 * lesson that opens by going over the end of the one before starts after it. Lessons are taken in the
 * order of the text they read, which is the files' order but where two files were put up swapped.
 * The first lesson with units starts at the first unit (it may open on the text's introduction).
 *
 * A lesson that goes over mostly what earlier ones explained (the same verses given again, in
 * another sitting) keeps the stretch it reads, and the others are placed without it.
 */
function ranges(lessons, count, gap) {
  const ls = lessons.map((l) => ({ ...l, first: l.marks[0]?.[1], last: l.marks.at(-1)?.[1], mid: l.marks.length ? median(l.marks.map((m) => m[1])) : null }));
  const withMarks = ls.filter((l) => l.mid != null);
  const seen = new Set(); // units read in the lessons before
  for (const l of [...withMarks].sort((a, b) => a.n - b.n)) {
    let covered = 0;
    for (let u = l.first; u <= l.last; u++) if (seen.has(u)) covered++;
    // A short stretch counts too when every unit of it was read before (a short review sitting).
    const span = l.last - l.first + 1;
    l.again = (span > 11 && covered > 0.7 * span) || (span > 1 && covered === span);
    if (!l.again) for (let u = l.first; u <= l.last; u++) seen.add(u);
    if (l.again) {
      l.from = l.first;
      l.to = l.last;
    }
  }
  const placed = withMarks.filter((l) => !l.again).sort((a, b) => a.mid - b.mid || a.n - b.n);
  let prevLast = -1;
  for (const l of placed) {
    l.from = prevLast < 0 ? 0 : Math.max(l.first, prevLast + 1);
    prevLast = Math.max(prevLast, l.last);
  }
  placed.forEach((l, i) => {
    const next = placed[i + 1];
    // The last lesson reads to the end when it gets near it.
    // ... but not over a stretch the series never reads: when the next lesson starts far after this
    // one's last unit (a series that skips part of the text), this one ends at its last unit.
    l.to = next
      ? next.from - 1 - l.last > gap
        ? Math.max(l.last, l.from)
        : Math.max(next.from - 1, l.from)
      : Math.max(l.from, l.last >= count * 0.9 ? count - 1 : l.last);
  });
  return ls;
}

/**
 * The marks inside the lesson's own units, in whole seconds. A lesson often opens by going over the
 * one before: those marks are dropped, and the last of them says when the new units begin, so the
 * lesson's first unit is placed there. Two units heard in one line keep the first.
 */
function marksIn(l) {
  const m = [];
  const before = l.marks.filter(([, v]) => v < l.from).at(-1);
  if (before && !l.marks.some(([, v]) => v === l.from)) m.push([Math.round(before[0]), l.from]);
  for (const [t, v] of l.marks) {
    if (v < l.from || v > l.to) continue;
    const s = Math.round(t);
    if (m.length && (s <= m.at(-1)[0] || v <= m.at(-1)[1])) continue;
    m.push([s, v]);
  }
  return m;
}

const index = [];
for (const m of MUTUN) {
  const { sections, units } = m.parse(await rawText(m));
  const explanations = [];
  for (const e of m.explanations) {
    const file = alignedFile(m, e);
    if (!fs.existsSync(file)) {
      console.log(`${m.id} ${e.id}: not aligned yet, left out`);
      continue;
    }
    const aligned = JSON.parse(fs.readFileSync(file, 'utf8'));
    const lessons = ranges(aligned.lessons, units.length, m.kind === 'poem' ? 60 : 25).map((l) => ({
      n: l.n,
      f: l.f,
      d: l.d,
      ...(l.from != null ? { from: l.from, to: l.to, ...(l.again ? { again: 1 } : {}) } : { note: e.notes?.[l.n] ?? NO_UNITS }),
      m: l.from != null ? marksIn(l) : [],
    }));
    explanations.push({ id: e.id, sheikh: e.sheikh, title: e.title, note: e.note ?? '', base: `https://archive.org/download/${aligned.item}/`, lessons });
    console.log(`${m.id} ${e.id}: ${lessons.filter((l) => l.from != null).length}/${lessons.length} lessons placed`);
    for (const l of lessons) if (l.from == null) console.log(`   ${l.n}: — ${l.note}`);
  }
  if (!explanations.length) continue;
  const meta = { id: m.id, title: m.title, full: m.full, author: m.author, by: m.by, hint: m.hint, kind: m.kind, colors: m.colors, glyph: m.glyph };
  const size = write(`matn_${m.id}`, { ...meta, sections, units, explanations });
  index.push({
    ...meta,
    units: units.length,
    explanations: explanations.map((e) => ({ id: e.id, sheikh: e.sheikh, title: e.title, note: e.note, lessons: e.lessons.length, hours: Math.round(e.lessons.reduce((a, l) => a + l.d, 0) / 360) / 10 })),
  });
  console.log(`${m.id}: ${units.length} units, ${sections.length} sections, ${Math.round(size / 1024)} KB`);
}
write('mutun', index);
console.log(`${index.length} texts`);
