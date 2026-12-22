// «النونية»: Ibn al-Qayyim's al-Kafiya al-Shafiya, parsed from the OpenITI text (CC BY-NC-SA 4.0)
// into sections and two-half verses. Used by mutun.mjs (the bundled data files) and
// align_nuniyya.mjs (matching the sheikh's lessons to the verses they explain).
//
// The text is kept word for word. The only repairs put back halves that a page break separated
// in the digital edition (the words are the source's, only their pairing is restored), each one
// listed in `fixes` so it can be checked.
import fs from 'node:fs';

export const SOURCE =
  'https://raw.githubusercontent.com/OpenITI/0775AH/master/data/0751IbnQayyimJawziyya/0751IbnQayyimJawziyya.KafiyaShafiya/0751IbnQayyimJawziyya.KafiyaShafiya.ShamAY0034419-ara1';

const strip = (s) =>
  s
    .replace(/PageV\d+P\d+/g, '')
    .replace(/\bms\d+\b/g, '')
    .replace(/^#+\s*\|?\s*(AUTO|CHECK)?\s*/, '')
    .replace(/^~~/, '')
    .replace(/\s{2,}/g, ' ')
    .trim();

/** One line of the poem that the digital edition printed with no « ... » between its halves. */
const UNSPLIT = { 'وترى الموحد دائما متنقلا بمنازل الطاعات والإحسان': ['وترى الموحد دائما متنقلا', 'بمنازل الطاعات والإحسان'] };

/** The raw OpenITI file → { sections: [[firstVerse, title]], verses: [[a, b]], fixes: [] }. */
export function parseNuniyya(raw) {
  const start = raw.indexOf('#META#Header#End#');
  const lines = raw
    .slice(start >= 0 ? start + 17 : 0)
    .split(/\r?\n/)
    .map((l) => l.trim())
    .filter(Boolean);
  const sections = [];
  const verses = [];
  const fixes = [];
  let inHeading = false;
  for (let i = 0; i < lines.length; i++) {
    const line = lines[i];
    if (line.startsWith('###')) {
      const t = strip(line);
      if (t.startsWith('[')) continue; // the edition's own title line
      sections.push([verses.length, t]);
      inHeading = true;
      continue;
    }
    const t = strip(line);
    // «...» alone is the edition's mark for a gap; it is no verse.
    if (!t || t === '...' || t === 'بسم الله الرحمن الرحيم' || t === 'تمت بحمد الله') continue;
    if (t.includes('...')) {
      inHeading = false;
      const [a, ...rest] = t.split('...');
      verses.push([a.trim(), rest.join('...').trim()]);
      continue;
    }
    if (inHeading) {
      // A long heading goes on over the next line.
      sections[sections.length - 1][1] += ' ' + t;
      continue;
    }
    if (UNSPLIT[t]) {
      verses.push(UNSPLIT[t]);
      fixes.push({ at: verses.length - 1, kind: 'split', line: t });
      continue;
    }
    // A lone first half, a whole line, then a lone second half: the page break crossed two
    // verses. The first half goes with the line's second half, the line's first half with the
    // lone second half.
    const next = lines[i + 1] && strip(lines[i + 1]);
    const after = lines[i + 2] && strip(lines[i + 2]);
    if (next && next.includes('...') && after && !after.includes('...')) {
      const [b1, b2] = next.split('...').map((s) => s.trim());
      verses.push([t, b2], [b1, after]);
      fixes.push({ at: verses.length - 2, kind: 'repair', lines: [t, next, after] });
      i += 2;
      continue;
    }
    throw new Error(`Unplaced line ${i}: ${t}`);
  }
  return { sections, verses, fixes };
}

/** Arabic letters only, without marks, with the alef, ya and ta marbuta forms made one. */
export const plain = (s) =>
  s
    .replace(/[\u064B-\u065F\u0670\u0640]/g, '')
    .replace(/[أإآٱ]/g, 'ا')
    .replace(/ى/g, 'ي')
    .replace(/ة/g, 'ه')
    .replace(/ؤ/g, 'و')
    .replace(/ئ/g, 'ي')
    .replace(/[^\u0621-\u064A\s]/g, ' ')
    .replace(/\s+/g, ' ')
    .trim();

export function readNuniyya(file) {
  return parseNuniyya(fs.readFileSync(file, 'utf8'));
}
