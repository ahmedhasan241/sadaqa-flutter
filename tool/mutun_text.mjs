// Prose texts («ثلاثة الأصول», «كتاب التوحيد», «العقيدة الواسطية»…) parsed from their OpenITI files
// (CC BY-NC-SA 4.0) into sections and short units, each a sentence or two, that the app shows one
// under the other and marks while the sheikh explains them.
//
// The words are the source's, in its order. Only the digital edition's markup goes: page and
// manuscript marks, its line joins and «|» breaks, the Quran markers (shown as ﴿ ﴾ instead), and the
// spaces it puts before punctuation. Western digits are written as Arabic ones.

/** Raw OpenITI file → { sections: [[firstUnit, title]], units: [text] }. */
export function parseProse(raw, o = {}) {
  const start = raw.indexOf('#META#Header#End#');
  const body = raw.slice(start >= 0 ? start + 17 : 0);
  // Paragraphs: a line starting «# » opens one, «~~» goes on with it.
  const paras = [];
  for (const line of body.split(/\r?\n/)) {
    const l = line.trim();
    if (!l) continue;
    if (l.startsWith('#')) paras.push(l.replace(/^#+\s*/, ''));
    else if (paras.length) paras[paras.length - 1] += ' ' + l.replace(/^~~/, '');
  }
  const drop = o.drop ?? [];
  const sections = [];
  const units = [];
  let pending = '';
  const flush = () => {
    if (pending) units.push(...split(pending, o.max ?? 70));
    pending = '';
  };
  for (const p of paras) {
    let text = clean(p);
    // Places where the edition runs on but a new part of the text begins.
    for (const re of o.breaks ?? []) text = text.replace(re, '|');
    for (let piece of text.split('|')) {
      piece = piece.trim();
      if (!piece || drop.some((re) => re.test(piece))) continue;
      // «2 ( باب 1 : فضل التوحيد )»: a heading of the edition.
      const h = piece.match(/^[0-9٠-٩]+\s*\(\s*(.+?)\s*\)\s*\.?$/);
      if (h) {
        flush();
        sections.push([units.length, tidy(h[1])]);
        continue;
      }
      const s = o.section?.(piece);
      if (s) {
        flush();
        sections.push([units.length, s]);
      }
      pending = pending ? `${pending} ${piece}` : piece;
      if (words(pending) >= (o.min ?? 10)) flush();
    }
    // A unit never runs over a paragraph's end.
    flush();
  }
  // Two headings in a row: the first heads nothing.
  const kept = sections.filter((s, i) => !(sections[i + 1] && sections[i + 1][0] === s[0]) || s[0] >= units.length);
  return { sections: kept.filter((s) => s[0] < units.length), units: units.map(tidy) };
}

const words = (s) => s.split(/\s+/).filter(Boolean).length;

/** The edition's marks out; Quran markers as ﴿ ﴾. */
const clean = (s) =>
  s
    .replace(/PageV\d+P\d+/g, ' ')
    .replace(/\bms\d+\b/g, ' ')
    .replace(/@QB@\s*/g, '﴿')
    .replace(/\s*@QE@/g, '﴾')
    .replace(/@[A-Z]+@/g, ' ')
    .replace(/\s{2,}/g, ' ');

/**
 * A long unit is cut into parts of about [max] words: at its sentence ends, then at its commas, and a
 * part still far too long at a word.
 */
function split(s, max) {
  if (words(s) <= max) return [s];
  const pack = (parts, joiner) => {
    const out = [];
    let cur = '';
    for (const p of parts) {
      if (cur && words(cur) + words(p) > max) {
        out.push(cur);
        cur = p;
      } else cur = cur ? cur + joiner + p : p;
    }
    if (cur) out.push(cur);
    return out;
  };
  return pack(s.split(/(?<=[.؟!])\s+/), ' ').flatMap((x) => {
    if (words(x) <= max * 1.3) return [x];
    return pack(x.split(/(?<=[،,])\s+/), ' ').flatMap((y) => {
      if (words(y) <= max * 1.5) return [y];
      const w = y.split(/\s+/);
      const out = [];
      for (let i = 0; i < w.length; i += max) out.push(w.slice(i, i + max).join(' '));
      return out;
    });
  });
}

const AR = '٠١٢٣٤٥٦٧٨٩';
/** No space before punctuation, quotes as « », Arabic digits. */
export const tidy = (s) =>
  s
    .replace(/'\s*([^']+?)\s*'/g, '«$1»')
    .replace(/'/g, '')
    .replace(/\s+([،.:؛؟!)\]﴾»,])/g, '$1')
    .replace(/([(\[﴿«])\s+/g, '$1')
    .replace(/([.])\s*[0-9]+$/, '$1') // a note number left at the end
    .replace(/[0-9]/g, (d) => AR[+d])
    .replace(/\s{2,}/g, ' ')
    .trim();
