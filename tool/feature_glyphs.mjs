/**
 * v1.62.3 «أيقونات حقيقية»: the feature icons drawn as real things — a mosque, the Kaaba, a mushaf on its stand,
 * prayer beads, a lantern… — instead of generic symbols. One source for the app and the website:
 *
 *   node tool/feature_glyphs.mjs            writes lib/widgets/feature_glyph_data.dart and ../sadaqa/src/components/featureGlyphData.ts
 *   node tool/feature_glyphs.mjs --preview  also writes a contact sheet (SVG) to the path given after it
 *
 * Each shape is 24 × 24 and has two tones: the icon's colour (`m`, the default; `s` is the same at 60 %) and an accent
 * (`a`, clay on a soft tile, peach on a coloured one). Parts: a filled path (`hole` = even-odd, for doors and
 * windows), a circle, an ellipse or a round-capped line. Never people or faces.
 * Which shape a tile gets comes from its name ([LABEL_GLYPHS], so the app and the site agree), else from its icon.
 */
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { PICTURES } from './feature_pictures.mjs';

const r2 = (n) => Math.round(n * 100) / 100;

function star(cx, cy, r, inner = 0.46) {
  let d = '';
  for (let k = 0; k < 10; k++) {
    const rr = k % 2 ? r * inner : r;
    const a = -Math.PI / 2 + (k * Math.PI) / 5;
    d += `${k ? 'L' : 'M'}${r2(cx + Math.cos(a) * rr)} ${r2(cy + Math.sin(a) * rr)}`;
  }
  return d + 'Z';
}

/** A crescent opening to the right, centred on (cx, cy). */
function crescent(cx, cy, r) {
  const s = r / 9; // drawn from the 24-grid moon (r 9 around 12,12)
  const p = (x, y) => `${r2(cx + (x - 12) * s)} ${r2(cy + (y - 12) * s)}`;
  return `M${p(11.25, 3)}A${r2(9 * s)} ${r2(9 * s)} 0 1 0 ${p(19.2, 15.72)}A${r2(7.5 * s)} ${r2(7.5 * s)} 0 1 1 ${p(11.25, 3)}Z`;
}

function rays(cx, cy, from, to, n, start = -Math.PI / 2, span = 2 * Math.PI) {
  let d = '';
  for (let k = 0; k < n; k++) {
    const a = start + (span === 2 * Math.PI ? (k * span) / n : (k * span) / (n - 1));
    d += `M${r2(cx + Math.cos(a) * from)} ${r2(cy + Math.sin(a) * from)}L${r2(cx + Math.cos(a) * to)} ${r2(cy + Math.sin(a) * to)}`;
  }
  return d;
}

const beads = (cx, cy, r, n, br, gapDeg) => {
  const out = [];
  const from = Math.PI / 2 + (gapDeg / 2) * (Math.PI / 180);
  const span = 2 * Math.PI - gapDeg * (Math.PI / 180);
  for (let k = 0; k < n; k++) {
    const a = from + (k * span) / (n - 1);
    out.push({ c: [r2(cx + Math.cos(a) * r), r2(cy + Math.sin(a) * r), br] });
  }
  return out;
};

/** A pointed arch (door or window) standing on y = bottom. */
const arch = (x, bottom, w, h) => {
  const top = bottom - h;
  const shoulder = top + w * 0.7;
  return `M${r2(x)} ${r2(bottom)}V${r2(shoulder)}C${r2(x)} ${r2(top + w * 0.25)} ${r2(x + w / 2)} ${r2(top)} ${r2(x + w / 2)} ${r2(top)}C${r2(x + w / 2)} ${r2(top)} ${r2(x + w)} ${r2(top + w * 0.25)} ${r2(x + w)} ${r2(shoulder)}V${r2(bottom)}Z`;
};

export const GLYPHS = {
  mosque: [
    { d: `M5.2 13.4H18.8V21.4H5.2Z ${arch(10.3, 21.4, 3.4, 4.8)} ${arch(7, 19.6, 1.8, 3)} ${arch(15.2, 19.6, 1.8, 3)}`, hole: true },
    { d: 'M6.6 13.6C6.6 10.2 9.4 9.2 12 6.6C14.6 9.2 17.4 10.2 17.4 13.6Z' },
    { d: 'M11.5 4.2H12.5V7H11.5Z' },
    { d: 'M1.5 21.4V9.2L2.65 6L3.8 9.2V21.4Z M1 11.6H4.3V12.6H1Z' },
    { d: 'M20.2 21.4V9.2L21.35 6L22.5 9.2V21.4Z M19.7 11.6H23V12.6H19.7Z' },
    { d: 'M0.6 21.2H23.4V22.6H0.6Z', t: 's' },
    { d: crescent(12.3, 2.7, 1.7), t: 'a' },
    { c: [2.65, 5.1, 0.6], t: 'a' },
    { c: [21.35, 5.1, 0.6], t: 'a' },
    { d: 'M7.2 13.4H16.8V14.3H7.2Z', t: 'a' },
  ],
  kaaba: [
    { d: 'M2.4 8.4L11.6 5.8L21.6 8L13 10.8Z', t: 's' },
    { d: 'M2.4 8.4L13 10.8V21.6L2.4 19Z' },
    { d: 'M13 10.8L21.6 8V18.6L13 21.6Z', t: 's' },
    { d: 'M2.4 10.6L13 13V14.8L2.4 12.4Z', t: 'a' },
    { d: 'M13 13L21.6 10.2V12L13 14.8Z', t: 'a' },
    { d: 'M7.4 15.2L10.2 15.86V20.3L7.4 19.64Z', t: 'a' },
  ],
  mushaf: [
    { line: 'M5.6 22L17.6 15.2', w: 1.6, t: 's' },
    { line: 'M18.4 22L6.4 15.2', w: 1.6, t: 's' },
    { d: 'M11.4 7.4C9 5.8 5.4 5.4 1.8 6.4V16.8C5.4 15.8 9 16.2 11.4 17.8Z' },
    { d: 'M12.6 7.4C15 5.8 18.6 5.4 22.2 6.4V16.8C18.6 15.8 15 16.2 12.6 17.8Z' },
    { line: 'M3.6 8.9C5.6 8.4 7.8 8.5 9.8 9.3M3.6 11.4C5.6 10.9 7.8 11 9.8 11.8M3.6 13.9C5.6 13.4 7.8 13.5 9.8 14.3', w: 0.8, t: 'a' },
    { line: 'M14.2 9.3C16.2 8.5 18.4 8.4 20.4 8.9M14.2 11.8C16.2 11 18.4 10.9 20.4 11.4M14.2 14.3C16.2 13.5 18.4 13.4 20.4 13.9', w: 0.8, t: 'a' },
  ],
  openbook: [
    { d: 'M11.4 6.6C9 5 5.4 4.6 1.8 5.6V18.6C5.4 17.6 9 18 11.4 19.6Z' },
    { d: 'M12.6 6.6C15 5 18.6 4.6 22.2 5.6V18.6C18.6 17.6 15 18 12.6 19.6Z' },
    { line: 'M3.8 8.4C5.8 7.9 7.8 8 9.6 8.8M3.8 11C5.8 10.5 7.8 10.6 9.6 11.4M3.8 13.6C5.8 13.1 7.8 13.2 9.6 14', w: 0.8, t: 'a' },
    { d: 'M15.4 4.9H18V10.8L16.7 9.6L15.4 10.8Z', t: 'a' },
    { d: 'M1.2 19.2C5 18.2 8.8 18.6 12 20.4C15.2 18.6 19 18.2 22.8 19.2V20.6C19 19.6 15.2 20 12 21.8C8.8 20 5 19.6 1.2 20.6Z', t: 's' },
  ],
  crescent: [
    { d: crescent(11, 12, 9.6) },
    { d: star(17.4, 7.6, 2.9), t: 'a' },
    { c: [19.8, 14, 0.8], t: 'a' },
  ],
  sunrise: [
    { d: 'M6.2 17.2A5.8 5.8 0 0 1 17.8 17.2Z', t: 'a' },
    { line: rays(12, 17.2, 7.4, 10, 5, Math.PI, Math.PI), w: 1.5 },
    { d: 'M1.4 17.8H22.6V19.4H1.4Z' },
    { d: 'M5.6 20.8H18.4V22.2H5.6Z', t: 's' },
  ],
  sun: [
    { c: [12, 12, 5.2], t: 'a' },
    { line: rays(12, 12, 7.6, 10.4, 8), w: 1.7 },
  ],
  hands: [
    { d: 'M11.3 21.6C8.2 21.6 5.2 19.8 4.2 16.4L2.2 9.8C1.9 8.8 3.2 8.2 3.7 9.2L5.6 13L5.2 5.6C5.1 4.6 6.5 4.4 6.7 5.4L7.4 11.2L7.6 3.6C7.6 2.6 9 2.6 9.1 3.6L9.3 11.2L10.2 5C10.4 4 11.8 4.2 11.7 5.2L11.3 13.6Z' },
    { d: 'M12.7 21.6C15.8 21.6 18.8 19.8 19.8 16.4L21.8 9.8C22.1 8.8 20.8 8.2 20.3 9.2L18.4 13L18.8 5.6C18.9 4.6 17.5 4.4 17.3 5.4L16.6 11.2L16.4 3.6C16.4 2.6 15 2.6 14.9 3.6L14.7 11.2L13.8 5C13.6 4 12.2 4.2 12.3 5.2L12.7 13.6Z', t: 's' },
    { line: 'M8.4 17.4Q10 18.6 11.4 18.2M15.6 17.4Q14 18.6 12.6 18.2', w: 0.7, t: 'a' },
  ],
  tasbih: [
    ...beads(12, 9.4, 6.8, 17, 1.12, 52),
    { c: [12, 16.8, 1.55], t: 'a' },
    { d: 'M11.2 18.2H12.8L14.4 22.6H9.6Z', t: 'a' },
  ],
  lantern: [
    { d: 'M12 0.7A1.8 1.8 0 1 1 12 4.3A1.8 1.8 0 1 1 12 0.7Z M12 1.7A0.8 0.8 0 1 0 12 3.3A0.8 0.8 0 1 0 12 1.7Z', hole: true },
    { d: 'M8.2 4.9H15.8L18.3 7.9H5.7Z' },
    { d: 'M6.6 7.9H17.4V18.6Q17.4 20.4 15.6 20.4H8.4Q6.6 20.4 6.6 18.6Z M8.9 10.1H11.2V18.2H8.9Z M12.8 10.1H15.1V18.2H12.8Z', hole: true },
    { d: 'M8.9 10.1H11.2V18.2H8.9Z M12.8 10.1H15.1V18.2H12.8Z', t: 'a' },
    { d: 'M8 20.4H16L15 22.8H9Z' },
  ],
  minaret: [
    { d: `M9.4 10.6H14.6V20.8H9.4Z ${arch(11, 18.4, 2, 4)}`, hole: true },
    { d: 'M7.8 9.4H16.2V11H7.8Z' },
    { d: 'M10.3 6.6H13.7V9.4H10.3Z' },
    { d: 'M9.3 5.8H14.7V6.9H9.3Z' },
    { d: 'M9.9 5.8L12 2.2L14.1 5.8Z' },
    { d: 'M6.8 20.4H17.2V22.4H6.8Z', t: 's' },
    { d: crescent(12.25, 1.3, 1.1), t: 'a' },
    { line: 'M16.8 5.4Q18.1 6.8 16.8 8.2M18.9 4.2Q21.3 6.8 18.9 9.4', w: 1, t: 'a' },
    { line: 'M7.2 5.4Q5.9 6.8 7.2 8.2M5.1 4.2Q2.7 6.8 5.1 9.4', w: 1, t: 'a' },
  ],
  rug: [
    { d: `M5 2.6H19V21.4H5Z ${arch(8, 18.8, 8, 11)}`, hole: true },
    { d: arch(9.6, 17.4, 4.8, 8), t: 'a' },
    { line: 'M6.4 1.2V2.6M8.6 1.2V2.6M10.8 1.2V2.6M13.2 1.2V2.6M15.4 1.2V2.6M17.6 1.2V2.6M6.4 21.4V22.8M8.6 21.4V22.8M10.8 21.4V22.8M13.2 21.4V22.8M15.4 21.4V22.8M17.6 21.4V22.8', w: 0.7, t: 's' },
  ],
  ewer: [
    { line: 'M15.9 10.4C19.8 9.8 20.6 15 16.6 16.8', w: 1.5 },
    { d: 'M7.6 12.4C5.2 11.6 3.6 9.4 2.4 6.8L3.6 6.3C4.8 8.3 6.2 9.8 8 10.4Z' },
    { d: 'M8.6 9.6C6.2 11.6 6.2 18.4 9.2 20.8H14.8C17.8 18.4 17.8 11.6 15.4 9.6Z' },
    { d: 'M10.2 5.8H13.8L13.2 9.9H10.8Z' },
    { c: [12, 4.6, 1.1] },
    { d: 'M9.4 20.6H14.6V22H9.4Z' },
    { d: 'M6.95 13.4H17.05C17.15 13.8 17.2 14.2 17.2 14.6H6.8C6.8 14.2 6.85 13.8 6.95 13.4Z', t: 'a' },
    { d: 'M2.4 10C3.1 11 3.6 11.8 3.6 12.4C3.6 13.1 3.1 13.6 2.4 13.6C1.7 13.6 1.2 13.1 1.2 12.4C1.2 11.8 1.7 11 2.4 10Z', t: 'a' },
  ],
  dates: [
    { e: [7.6, 10.4, 2.8, 1.7, -22], t: 'a' },
    { e: [12.2, 9.2, 2.8, 1.7, 12], t: 'a' },
    { e: [16.6, 10.4, 2.6, 1.6, -8], t: 'a' },
    { e: [9.8, 6.6, 2.5, 1.55, 34], t: 'a' },
    { e: [14.6, 6.4, 2.4, 1.5, -30], t: 'a' },
    { d: 'M2.2 12.4H21.8C21.4 17.8 17.2 21.4 12 21.4C6.8 21.4 2.6 17.8 2.2 12.4Z' },
    { d: 'M8.6 21H15.4V22.6H8.6Z', t: 's' },
  ],
  books: [
    { d: 'M2.8 5H7.2V20.8H2.8Z' },
    { d: 'M8 2.8H12.4V20.8H8Z', t: 's' },
    { d: 'M13.7 6.3L17.9 5.1L21.9 20L17.7 21.2Z' },
    { d: 'M2.8 7.4H7.2V8.6H2.8Z M2.8 17.2H7.2V18.4H2.8Z M8 5.2H12.4V6.4H8Z M8 17.2H12.4V18.4H8Z', t: 'a' },
    { d: 'M14.4 8.7L18.6 7.5L18.9 8.66L14.7 9.86Z M17.1 18.6L21.3 17.4L21.6 18.56L17.4 19.76Z', t: 'a' },
    { d: 'M1.4 21H22.6V22.6H1.4Z', t: 's' },
  ],
  calendar: [
    { d: 'M2.8 5.2H21.2V21.4H2.8Z M4.6 9.8H19.4V19.6H4.6Z', hole: true },
    { line: 'M7.6 2.8V7.2M16.4 2.8V7.2', w: 1.8, t: 'a' },
    { d: crescent(11.4, 14.7, 3.6), t: 'a' },
    { d: star(15.6, 12.4, 1.3), t: 'a' },
  ],
  scales: [
    { d: 'M11.3 4.6H12.7V20.2H11.3Z' },
    { d: 'M7.2 20H16.8V21.8H7.2Z' },
    { line: 'M3.8 6.6H20.2', w: 1.5 },
    { line: 'M3.8 6.6L1.6 13.4M3.8 6.6L6 13.4M20.2 6.6L18 13.4M20.2 6.6L22.4 13.4', w: 0.6, t: 's' },
    { d: 'M1 13.4H6.6C6.6 15.6 5.4 16.8 3.8 16.8C2.2 16.8 1 15.6 1 13.4Z', t: 'a' },
    { d: 'M17.4 13.4H23C23 15.6 21.8 16.8 20.2 16.8C18.6 16.8 17.4 15.6 17.4 13.4Z', t: 'a' },
    { c: [12, 3.7, 1.4], t: 'a' },
  ],
  palm: [
    { d: 'M11.1 10.4C11.7 14 11.5 18 10.7 21.6H13.5C13.9 18 13.7 14 12.9 10.2Z' },
    { d: 'M12 10.6C9.8 6.4 5.6 5.6 1.8 8.2C2.8 8.8 3.6 9.8 4.2 10.8C6.2 9.2 9 9.2 12 10.6Z' },
    { d: 'M12 10.6C14.2 6.4 18.4 5.6 22.2 8.2C21.2 8.8 20.4 9.8 19.8 10.8C17.8 9.2 15 9.2 12 10.6Z' },
    { d: 'M12 10.6C11 6.4 8 3.8 4.2 3.8C4.6 4.6 4.8 5.4 4.8 6.2C7.6 6.2 10.2 7.8 12 10.6Z', t: 's' },
    { d: 'M12 10.6C13 6.4 16 3.8 19.8 3.8C19.4 4.6 19.2 5.4 19.2 6.2C16.4 6.2 13.8 7.8 12 10.6Z', t: 's' },
    { d: 'M12 10.6C11 7.2 11.6 4.2 13.6 1.8C13.8 2.8 14.2 3.6 14.6 4.2C13.2 6 12.6 8.2 12 10.6Z' },
    { c: [10.6, 12.1, 1.05], t: 'a' },
    { c: [12.4, 12.7, 1.05], t: 'a' },
    { c: [14, 11.7, 1.05], t: 'a' },
    { d: 'M5.4 21.2H18.6V22.6H5.4Z', t: 's' },
  ],
  well: [
    { d: 'M3.4 4.6L12 1.6L20.6 4.6V6.2H3.4Z', t: 'a' },
    { d: 'M5.4 6.2H6.8V13.4H5.4Z M17.2 6.2H18.6V13.4H17.2Z', t: 's' },
    { line: 'M6.4 8.4H17.6', w: 1 },
    { line: 'M12 8.4V11.6', w: 0.7, t: 's' },
    { d: 'M10.6 11.4H13.4L13 13.4H11Z', t: 'a' },
    { d: 'M3.6 13.4H20.4V15.4H3.6Z' },
    { d: 'M4.6 15.4H19.4V22H4.6Z M4.6 18.3H19.4V19.1H4.6Z M11.6 15.4H12.4V18.3H11.6Z M8 19.1H8.8V22H8Z M15.2 19.1H16V22H15.2Z', hole: true },
  ],
  house: [
    { d: 'M12 2.2L22 10.6H19.4V21.6H4.6V10.6H2Z M9.6 21.6V15.4C9.6 12.2 14.4 12.2 14.4 15.4V21.6Z', hole: true },
    { d: 'M15.8 3.4H18.2V7.4L15.8 5.4Z', t: 's' },
    { d: 'M12 6.4C13.6 6.4 14.6 7.6 14.6 9H9.4C9.4 7.6 10.4 6.4 12 6.4Z', t: 'a' },
    { d: 'M9.6 21.6V15.4C9.6 12.2 14.4 12.2 14.4 15.4V21.6Z', t: 'a' },
  ],
  sprout: [
    { d: 'M2.6 21.8C4.4 18.6 7.8 17.2 12 17.2C16.2 17.2 19.6 18.6 21.4 21.8Z', t: 'a' },
    { line: 'M12 17.6C12 14.2 12.1 11.6 12.6 8.8', w: 1.6 },
    { d: 'M12 13.6C8.2 14.2 4.8 12 3.8 7.8C7.8 7.4 11.2 9.6 12 13.6Z' },
    { d: 'M12.5 9.6C12.9 5.6 16.4 2.6 20.6 2.8C20.4 7 17 9.8 12.5 9.6Z', t: 's' },
    { line: 'M11.2 12.8C9.6 11.6 7.6 10.2 5.6 9.2M13.4 8.6C15.2 7.2 16.8 5.8 18.8 4.4', w: 0.6, t: 'a' },
  ],
  mic: [
    { line: 'M6.2 10.6C6.2 18.2 17.8 18.2 17.8 10.6', w: 1.5, t: 's' },
    { d: 'M8.6 6.2C8.6 1.6 15.4 1.6 15.4 6.2V11C15.4 15.6 8.6 15.6 8.6 11Z' },
    { line: 'M9.4 5.8H14.6M9.4 8.2H14.6M9.4 10.6H14.6', w: 0.8, t: 'a' },
    { d: 'M11.3 16.4H12.7V20.4H11.3Z' },
    { d: 'M7.8 20.2H16.2V21.8H7.8Z' },
  ],
  screen: [
    { d: 'M2.2 4.4H21.8V17.4H2.2Z M9.8 7.8L15.6 10.9L9.8 14Z', hole: true },
    { d: 'M9.8 7.8L15.6 10.9L9.8 14Z', t: 'a' },
    { d: 'M10.8 17.2H13.2V20H10.8Z', t: 's' },
    { d: 'M7.4 19.8H16.6V21.4H7.4Z' },
  ],
  trophy: [
    { line: 'M6.6 5.4H4C3.2 9.6 4.8 11.8 7.2 12.4M17.4 5.4H20C20.8 9.6 19.2 11.8 16.8 12.4', w: 1.5, t: 's' },
    { d: 'M6.2 2.8H17.8V8.8C17.8 13 15.2 15.4 12 15.4C8.8 15.4 6.2 13 6.2 8.8Z' },
    { d: 'M10.9 15.2H13.1V18.4H10.9Z' },
    { d: 'M7.4 18.2H16.6V21.6H7.4Z' },
    { d: star(12, 8.4, 2.8), t: 'a' },
    { d: 'M9 19.4H15V20.4H9Z', t: 'a' },
  ],
  shield: [
    { d: 'M12 1.8L20.6 5.2V11.4C20.6 16.4 17 20.4 12 22.2C7 20.4 3.4 16.4 3.4 11.4V5.2Z' },
    { d: 'M12 4.2L18.4 6.7V11.4C18.4 15.2 15.8 18.4 12 19.8Z', t: 's' },
    { d: crescent(11, 11.6, 4.2), t: 'a' },
  ],
  clipboard: [
    { d: 'M4.2 4H19.8V22.2H4.2Z M6.2 6.8H17.8V20.2H6.2Z', hole: true },
    { d: 'M8.4 2H15.6V6H8.4Z', t: 'a' },
    { line: 'M7.6 10.2L8.8 11.4L10.8 9.2M7.6 14.2L8.8 15.4L10.8 13.2', w: 1.1, t: 'a' },
    { line: 'M12.4 10.4H16.4M12.4 14.4H16.4M7.8 18H16.4', w: 1.1 },
  ],
  inkwell: [
    { line: 'M10.4 11.2L20.8 1.6', w: 1.7 },
    { d: 'M20 0.8L22.2 0.6L21.4 2.6Z', t: 'a' },
    { d: 'M4.4 15.4C4.4 12.8 6.2 11.6 7.8 11.6H12.6C14.2 11.6 16 12.8 16 15.4V21.4H4.4Z' },
    { d: 'M7.4 9.6H13V11.6H7.4Z', t: 's' },
    { d: 'M4.4 16.6H16V18H4.4Z', t: 'a' },
    { d: 'M2.6 21.2H17.8V22.6H2.6Z', t: 's' },
  ],
  bulb: [
    { d: 'M12 1.8C8 1.8 5.2 4.8 5.2 8.6C5.2 11.4 6.8 13 8.2 14.4C8.8 15 9 15.6 9 16.4H15C15 15.6 15.2 15 15.8 14.4C17.2 13 18.8 11.4 18.8 8.6C18.8 4.8 16 1.8 12 1.8Z' },
    { line: 'M10.2 12.2L11.1 9.2L12 11.4L12.9 9.2L13.8 12.2', w: 0.8, t: 'a' },
    { d: 'M9 17.2H15V18.6H9Z M9.4 19.4H14.6V20.8H9.4Z', t: 's' },
    { d: 'M10.6 21.4H13.4V22.4H10.6Z', t: 'a' },
    { line: 'M2.2 8.6H0.8M23.2 8.6H21.8M4.2 2.6L3.2 1.6M19.8 2.6L20.8 1.6', w: 1, t: 'a' },
  ],
  hourglass: [
    { d: 'M6.6 4C6.6 8.4 10 10.2 10.6 12C10 13.8 6.6 15.6 6.6 20H17.4C17.4 15.6 14 13.8 13.4 12C14 10.2 17.4 8.4 17.4 4Z', t: 's' },
    { d: 'M8.8 6.2H15.2C14.6 8.4 12.8 9.6 12 10.8C11.2 9.6 9.4 8.4 8.8 6.2Z', t: 'a' },
    { d: 'M8 19.4C8.6 16.8 11 15.8 12 15.2C13 15.8 15.4 16.8 16 19.4Z', t: 'a' },
    { line: 'M12 10.8V15.2', w: 0.6, t: 'a' },
    { d: 'M4.8 2.2H19.2V4H4.8Z M4.8 20H19.2V21.8H4.8Z' },
  ],
  balloons: [
    { line: 'M9 13.4Q8 17 11 22.4M15.6 14.4Q16.6 18 13 22.4', w: 0.6, t: 's' },
    { e: [8.8, 8, 4.6, 5.6, -8] },
    { d: 'M8.2 13.4H9.8L9 14.6Z' },
    { e: [15.8, 9.4, 4.1, 5, 10], t: 'a' },
    { d: 'M15 14.3H16.6L15.8 15.4Z', t: 'a' },
    { e: [7.2, 6.2, 1, 1.6, -20], t: 'a' },
  ],
  ship: [
    { line: 'M12 10.6V2.4', w: 1.1 },
    { d: 'M12.6 2.8L18.4 9.8H12.6Z', t: 'a' },
    { d: 'M11.4 4.2L7 9.8H11.4Z', t: 's' },
    { d: 'M7.2 10.6H16.8V14.2H7.2Z M9 11.6H10.4V13H9Z M11.3 11.6H12.7V13H11.3Z M13.6 11.6H15V13H13.6Z', hole: true },
    { d: 'M2 14.2H22L18.8 19.6H5.2Z' },
    { line: 'M1.4 21.8Q3.55 20.4 5.7 21.8T10 21.8T14.3 21.8T18.6 21.8T22.9 21.8', w: 1, t: 'a' },
  ],
};

/**
 * The main features get their shape by name (without tashkeel), the same on the app and the site. Other tiles get one
 * only through their icon (below), so a section keeps its varied icons instead of one picture repeated.
 */
export const LABEL_GLYPHS = {
  tasbih: ['المسبحة', 'الأذكار', 'الصلاة على النبي ﷺ', 'صل على النبي ﷺ', 'ذكر الله'],
  sunrise: ['أذكار الصباح', 'أذكار الصباح والمساء', 'خلفيات إيمانية', 'السنن اليومية', 'التوبة في القرآن'],
  crescent: ['أذكار المساء', 'سنن النوم', 'رأيت رؤيا'],
  kaaba: ['القبلة', 'دليل العمرة والحج', 'العمرة والحج', 'اتجاه القبلة', 'القبلة بالشمس', 'أضحيتي'],
  mosque: ['المساجد القريبة', 'مساجد قريبة', 'سنن يوم الجمعة', 'سنن الجمعة', 'الصلوات', 'الصلاة', 'في جماعة'],
  greendome: ['السيرة النبوية', 'محمد ﷺ في القرآن', 'رتّب أحداث السيرة'],
  minaret: ['منبهات الصلاة', 'مواقيت الصلاة', 'مواقيت اليوم والشهر', 'نداءات المؤمنين'],
  lantern: ['رمضان'],
  dates: ['صيام التطوع'],
  rug: ['دليل الصلاة', 'قضاء الفوائت', 'سجدات التلاوة', 'سور الصلوات', 'صلاة الجنازة', 'سجود السهو', 'فاتتني ركعة', 'صلواتي', 'متابعة الصلوات'],
  house: ['صلة الرحم', 'صلاة الأسرة', 'مولودي', 'برّ الوالدين'],
  well: ['أعمال يجري أجرها', 'أعمال بأجور عظيمة'],
  ship: ['قصص الأنبياء', 'رفيق السفر'],
  shield: ['الرقية الشرعية', 'حصن المسلم', 'الشيطان في القرآن'],
  hands: ['موسوعة الأدعية', 'أدعية الميت', 'دعواتي', 'آداب الدعاء', 'أدعية القرآن', 'أدعية من القرآن', 'أدعية القرآن والأنبياء', 'الدعاء للمتوفين', 'مساعدة الناس', 'صلاة الاستخارة'],
  honey: ['رفيق المريض'],
  coins: ['سجل صدقاتي', 'حاسبة الزكاة', 'الزكاة', 'الصدقة'],
  mushaf: ['المصحف', 'القرآن', 'صفحات القرآن', 'ختمة القرآن', 'الختمة', 'ورد البقرة', 'ورد البقرة اليومي', 'السور والأجزاء', 'الفهرس'],
  openbook: ['قصص الصحابة', 'قصص من السنة', 'قصص القرآن', 'التفسير', 'يوميات القراءة', 'قراءتي بالسور', 'أوائل الأرباع', 'موضوعات القرآن', 'كل الموضوعات', 'المحفوظات'],
  books: ['المكتبة الإسلامية', 'المكتبة', 'كتب الحديث', 'الأربعون النووية', 'الأحاديث القدسية', 'الشمائل المحمدية', 'معجم المصطلحات', 'المصطلحات', 'المرجع الديني', 'الموسوعة الإسلامية'],
  calendar: ['التقويم الهجري', 'التقويم', 'محول التاريخ', 'عمري بالهجري', 'مواسم الطاعات', 'التقويم والمناسبات'],
  scales: ['حاسبة المواريث', 'الكفارات', 'يوم القيامة في القرآن', 'يوم القيامة'],
  palm: ['غراس الجنة', 'نباتات وثمار في القرآن', 'نباتات وثمار'],
  sprout: ['لحظة سكينة', 'نعم اليوم', 'الجنة في القرآن'],
  inkwell: ['وصيتي وحقوقي', 'مفكرة الفوائد', 'العلم في القرآن', 'المتون المشروحة'],
  letter: ['رسالة إلى نفسي'],
  mic: ['الاستماع', 'البودكاست', 'دروس صوتية', 'التنزيلات', 'أحكام التجويد'],
  radio: ['الإذاعات', 'الإذاعة'],
  screen: ['يوتيوب', 'الدروس المرئية', 'الدروس', 'مقطع من القرآن'],
  trophy: ['تحديات إيمانية', 'أوسمة الاختبارات', 'تحدي اليوم', 'سؤال اليوم', 'أرقامي القياسية', 'سؤال اليوم والمسابقة'],
  clipboard: ['متابعة العبادات', 'خطط العبادة', 'خطط جاهزة', 'محاسبة النفس', 'خطط العبادة الجاهزة', 'وصايا القرآن', 'أخطائي', 'سجلّ يومي', 'عادات أخرى'],
  bulb: ['هل تعلم؟', 'مواعظ ونصائح', 'احزر السورة', 'أمثال القرآن', 'هل تعلم؟ عن القرآن'],
  balloons: ['ركن الطفل المسلم', 'ركن الطفل'],
  hourglass: ['أوقات الفضل اليوم', 'سنن الله', 'سنن الله في القرآن', 'يومي مع الصلاة', 'سباق الدقيقة'],
  sun: ['آيات الكون في القرآن', 'آيات الكون'],
  ewer: ['الوضوء خطوة بخطوة', 'دليل الوضوء', 'الوضوء'],
  heart: ['القلوب في القرآن', 'آيات لمشاعرك', 'مفضلاتي', 'المفضلة', 'الابتسامة'],
  quiz: ['اختبر سورة', 'اختبار شامل', 'اختبر نفسك', 'الاختبار المنوّع', 'أسئلة في القرآن', 'اختبار مخصّص', 'اختباراتي'],
  quizgold: ['اختبار السور', 'اختبر جزءًا', 'مِن أي سورة؟', 'في أي جزء؟', 'بداية الجزء', 'مَن هو؟'],
  quizred: ['صح أم خطأ', 'الكلمة الناقصة', 'الآية التالية', 'خاتمة الآية', 'اختبار المصطلحات', 'اختبر ما قرأت'],
  chart: ['إحصائيات القراءة', 'تقدّمي في القراءة', 'حصاد الشهر', 'أسابيعي الثمانية', 'تقريري الأسبوعي'],
  heatmap: ['خريطة قراءتي', 'خريطة عاداتي', 'خريطة صلاتي', 'أيامي في الأسبوع', 'حصاد السنة'],
  pie: ['دقّتي في الاختبارات', 'أين أخطئ؟', 'سجلّ الاختبارات'],
  medallion: ['أسماء الله الحسنى', 'فضائل السور', 'أقسام القرآن', 'اختبار الأسماء', 'اختبار الأسماء الحسنى'],
  search: ['بحث شامل', 'البحث الشامل', 'البحث في القرآن', 'بحث في القرآن', 'البحث', 'موضع آية', 'التحقق من حديث', 'تحقق من حديث'],
  flame: ['النار في القرآن', 'رحلتي', 'رحلتي وأوسمتي'],
  cards: ['بطاقات السور', 'بطاقات المراجعة'],
  gift: ['بطاقات التهنئة'],
  lawh: ['الحفظ والمراجعة', 'الحفظ', 'التسميع بالكتابة', 'احفظ الأربعين', 'حفظي بالأجزاء', 'خطة الحفظ', 'مراجعتي اليوم', 'اختبر محفوظي'],
  puzzle: ['المتشابهات اللفظية', 'المتشابهات', 'وصّل', 'رتّب الآيات', 'رتّب السور'],
  target: ['أهداف الأسبوع', 'متى أختم؟'],
  globe: ['نداءات للناس', 'أماكن في القرآن'],
  camel: ['حيوانات في القرآن'],
  rose: ['نساء في القرآن'],
  clouds: ['الملائكة في القرآن'],
};

/** When there is no label (or it matches no rule): the app's Material icon or the site's Ionicons name. */
export const APP_ICON_RULES = {
  mosque_rounded: 'mosque',
  menu_book_rounded: 'mushaf',
  auto_stories_rounded: 'openbook',
  history_edu_rounded: 'inkwell',
  military_tech_rounded: 'trophy',
  emoji_objects_rounded: 'bulb',
  tips_and_updates_rounded: 'bulb',
  nightlight_round: 'crescent',
  nights_stay_rounded: 'crescent',
  mode_night_rounded: 'crescent',
  wb_sunny_rounded: 'sun',
  wb_twilight_rounded: 'sunrise',
  volunteer_activism_rounded: 'hands',
  local_library_rounded: 'books',
  calendar_month_rounded: 'calendar',
  balance_rounded: 'scales',
  park_rounded: 'palm',
  podcasts_rounded: 'mic',
  mic_rounded: 'mic',
  emoji_events_rounded: 'trophy',
  shield_rounded: 'shield',
  lightbulb_rounded: 'bulb',
  hourglass_bottom_rounded: 'hourglass',
  smart_display_rounded: 'screen',
  local_florist_rounded: 'sprout',
  spa_rounded: 'sprout',
  eco_rounded: 'sprout',
  fingerprint_rounded: 'tasbih',
  accessibility_new_rounded: 'rug',
  favorite_rounded: 'heart',
  favorite: 'heart',
  favorite_border_rounded: 'heart',
  favorite_outline: 'heart',
  emoji_emotions_rounded: 'heart',
  sentiment_very_satisfied_rounded: 'heart',
  sentiment_satisfied_alt_rounded: 'heart',
  quiz_rounded: 'quiz',
  help_rounded: 'quiz',
  forum_rounded: 'quiz',
  chat_bubble_rounded: 'quiz',
  psychology_alt_rounded: 'quizgold',
  fact_check_rounded: 'quizred',
  shuffle_rounded: 'quiz',
  rule_folder_rounded: 'quizred',
  space_bar_rounded: 'quizred',
  skip_next_rounded: 'quizred',
  last_page_rounded: 'quizred',
  insights_rounded: 'chart',
  bar_chart_rounded: 'chart',
  assessment_rounded: 'chart',
  stacked_bar_chart_rounded: 'chart',
  trending_up_rounded: 'chart',
  speed_rounded: 'chart',
  pie_chart_rounded: 'pie',
  percent_rounded: 'pie',
  grid_view_rounded: 'heatmap',
  calendar_view_month_rounded: 'heatmap',
  calendar_view_week_rounded: 'heatmap',
  auto_awesome_rounded: 'star',
  auto_awesome: 'star',
  star_rounded: 'star',
  diamond_rounded: 'star',
  verified_rounded: 'medallion',
  search_rounded: 'search',
  manage_search_rounded: 'search',
  travel_explore_rounded: 'search',
  person_search_rounded: 'search',
  my_location_rounded: 'search',
  local_fire_department_rounded: 'flame',
  whatshot_rounded: 'flame',
  style_rounded: 'cards',
  card_giftcard_rounded: 'gift',
  redeem_rounded: 'gift',
  school_rounded: 'lawh',
  psychology_rounded: 'lawh',
  edit_note_rounded: 'lawh',
  view_week_rounded: 'lawh',
  compare_arrows_rounded: 'puzzle',
  sort_rounded: 'puzzle',
  timeline_rounded: 'puzzle',
  sports_esports_rounded: 'puzzle',
  extension_rounded: 'puzzle',
  flag_rounded: 'target',
  event_available_rounded: 'target',
  track_changes_rounded: 'target',
  public_rounded: 'globe',
  language_rounded: 'globe',
  translate_rounded: 'globe',
  place_rounded: 'globe',
  location_on_rounded: 'globe',
  pets_rounded: 'camel',
  woman_rounded: 'rose',
  cloud_rounded: 'clouds',
  light_rounded: 'greendome',
  restart_alt_rounded: 'sunrise',
  record_voice_over_rounded: 'mic',
  graphic_eq_rounded: 'mic',
  headphones_rounded: 'mic',
  library_music_rounded: 'mic',
  queue_music_rounded: 'mic',
  movie_creation_rounded: 'screen',
  movie_rounded: 'screen',
  tv_rounded: 'screen',
  subscriptions_rounded: 'screen',
  collections_bookmark_rounded: 'openbook',
  segment_rounded: 'openbook',
  format_list_numbered_rtl_rounded: 'openbook',
  chrome_reader_mode_rounded: 'openbook',
  bookmarks_rounded: 'openbook',
  bookmark_rounded: 'openbook',
  format_list_numbered_rounded: 'mushaf',
  book_rounded: 'books',
  checklist_rounded: 'clipboard',
  rule_rounded: 'clipboard',
  event_note_rounded: 'clipboard',
  task_alt_rounded: 'clipboard',
  receipt_long_rounded: 'clipboard',
  timer_rounded: 'hourglass',
  schedule_rounded: 'hourglass',
  access_time_filled_rounded: 'hourglass',
  watch_later_rounded: 'hourglass',
  hourglass_top_rounded: 'hourglass',
  campaign_rounded: 'minaret',
  alarm_rounded: 'bell',
  alarm_on_rounded: 'bell',
  notifications_rounded: 'bell',
  notifications_active_rounded: 'bell',
  add_alert_rounded: 'bell',
  ring_volume_rounded: 'bell',
  music_note_rounded: 'bell',
  tune_rounded: 'gear',
  settings_rounded: 'gear',
  palette_rounded: 'gear',
  radio_rounded: 'radio',
  medical_services_rounded: 'honey',
  healing_rounded: 'honey',
  health_and_safety_rounded: 'honey',
  payments_rounded: 'coins',
  savings_rounded: 'coins',
  monetization_on_rounded: 'coins',
  calculate_rounded: 'coins',
  mail_rounded: 'letter',
  drafts_rounded: 'letter',
  mark_email_unread_rounded: 'letter',
  markunread_mailbox_rounded: 'letter',
  calendar_today_rounded: 'calendar',
  event_rounded: 'calendar',
  date_range_rounded: 'calendar',
  today_rounded: 'calendar',
  event_repeat_rounded: 'calendar',
  back_hand_rounded: 'hands',
  front_hand_rounded: 'hands',
  waving_hand_rounded: 'hands',
  water_drop_rounded: 'ewer',
  water_rounded: 'ewer',
  clean_hands_rounded: 'ewer',
  forest_rounded: 'palm',
  grass_rounded: 'sprout',
  emoji_nature_rounded: 'sprout',
  self_improvement_rounded: 'sprout',
  bed_rounded: 'crescent',
  bedtime_rounded: 'crescent',
  dark_mode_rounded: 'crescent',
  'brightness_3_rounded': 'crescent',
  home_rounded: 'house',
  cottage_rounded: 'house',
  people_alt_rounded: 'house',
  groups_rounded: 'house',
  family_restroom_rounded: 'house',
  'diversity_3_rounded': 'house',
  restaurant_rounded: 'dates',
  restaurant_menu_rounded: 'dates',
  bakery_dining_rounded: 'dates',
  set_meal_rounded: 'dates',
  flight_rounded: 'ship',
  flight_takeoff_rounded: 'ship',
  directions_car_rounded: 'ship',
  directions_bus_rounded: 'ship',
  luggage_rounded: 'ship',
  sailing_rounded: 'ship',
  child_care_rounded: 'balloons',
  toys_rounded: 'balloons',
  child_friendly_rounded: 'balloons',
  celebration_rounded: 'balloons',
  festival_rounded: 'balloons',
  key_rounded: 'shield',
  lock_rounded: 'shield',
  shield_moon_rounded: 'shield',
  policy_rounded: 'shield',
  image_rounded: 'sunrise',
  wallpaper_rounded: 'sunrise',
  landscape_rounded: 'sunrise',
  terrain_rounded: 'sunrise',
  explore_rounded: 'kaaba',
  info_rounded: 'bulb',
  workspace_premium_rounded: 'trophy',
};
export const WEB_ICON_RULES = {
  book: 'mushaf',
  'book-outline': 'mushaf',
  library: 'books',
  'library-outline': 'books',
  moon: 'crescent',
  'moon-outline': 'crescent',
  sunny: 'sun',
  'sunny-outline': 'sun',
  'partly-sunny': 'sunrise',
  'hand-left': 'hands',
  calendar: 'calendar',
  'calendar-outline': 'calendar',
  leaf: 'sprout',
  'leaf-outline': 'sprout',
  flower: 'sprout',
  'shield-checkmark': 'shield',
  trophy: 'trophy',
  'trophy-outline': 'trophy',
  mic: 'mic',
  headset: 'mic',
  bulb: 'bulb',
  'bulb-outline': 'bulb',
  restaurant: 'dates',
  hourglass: 'hourglass',
  'hourglass-outline': 'hourglass',
  compass: 'kaaba',
  'logo-youtube': 'screen',
  'checkmark-done': 'clipboard',
  'search-outline': 'search',
  search: 'search',
  'list-outline': 'openbook',
  'albums-outline': 'cards',
  'school-outline': 'lawh',
  school: 'lawh',
  'stats-chart-outline': 'chart',
  'analytics-outline': 'chart',
  'bar-chart-outline': 'chart',
  'trending-up-outline': 'chart',
  'trending-up': 'chart',
  'pie-chart-outline': 'pie',
  'grid-outline': 'heatmap',
  'calendar-number-outline': 'heatmap',
  'sparkles-outline': 'star',
  sparkles: 'star',
  star: 'star',
  'star-outline': 'star',
  'star-half-outline': 'medallion',
  stars: 'star',
  'flame-outline': 'flame',
  flame: 'flame',
  fire: 'flame',
  'happy-outline': 'heart',
  happy: 'heart',
  'heart-outline': 'heart',
  heart: 'heart',
  'heart-circle-outline': 'heart',
  'heart-circle': 'heart',
  'heart-half': 'heart',
  'calendar-clear-outline': 'calendar',
  'today-outline': 'calendar',
  'location-outline': 'globe',
  'earth-outline': 'globe',
  earth: 'globe',
  globe: 'globe',
  'globe-outline': 'globe',
  'shield-checkmark-outline': 'shield',
  shield: 'shield',
  'key-outline': 'shield',
  key: 'shield',
  'help-circle-outline': 'quiz',
  'help-circle': 'quiz',
  'help-buoy-outline': 'quiz',
  'chatbubbles-outline': 'quiz',
  chatbubbles: 'quiz',
  'chatbubble-ellipses': 'quiz',
  'clipboard-outline': 'clipboard',
  'checkbox-outline': 'clipboard',
  checkbox: 'clipboard',
  'alert-circle-outline': 'clipboard',
  'checkmark-done-outline': 'clipboard',
  'flag-outline': 'target',
  'options-outline': 'gear',
  'settings-outline': 'gear',
  settings: 'gear',
  'calculator-outline': 'coins',
  cash: 'coins',
  'cash-outline': 'coins',
  wallet: 'coins',
  'wallet-outline': 'coins',
  'play-circle-outline': 'screen',
  'videocam-outline': 'screen',
  'bookmarks-outline': 'openbook',
  'bookmark-outline': 'openbook',
  bookmark: 'openbook',
  reader: 'openbook',
  'reader-outline': 'openbook',
  'megaphone-outline': 'minaret',
  'paw-outline': 'camel',
  paw: 'camel',
  camel: 'camel',
  'woman-outline': 'rose',
  'cloud-outline': 'clouds',
  cloud: 'clouds',
  rainy: 'clouds',
  'git-compare-outline': 'puzzle',
  'swap-horizontal-outline': 'puzzle',
  'swap-vertical-outline': 'puzzle',
  'git-commit-outline': 'puzzle',
  'shuffle-outline': 'puzzle',
  'mic-outline': 'mic',
  'gift-outline': 'gift',
  gift: 'gift',
  'timer-outline': 'hourglass',
  time: 'hourglass',
  'time-outline': 'hourglass',
  'notifications-outline': 'bell',
  notifications: 'bell',
  alarm: 'bell',
  'alarm-outline': 'bell',
  'information-circle-outline': 'bulb',
  ribbon: 'trophy',
  'ribbon-outline': 'trophy',
  people: 'house',
  'people-outline': 'house',
  home: 'house',
  'home-outline': 'house',
  mosque: 'mosque',
  kaaba: 'kaaba',
  medkit: 'honey',
  'medkit-outline': 'honey',
  airplane: 'ship',
  car: 'ship',
  boat: 'ship',
  'mail-outline': 'letter',
  mail: 'letter',
  water: 'ewer',
  'water-outline': 'ewer',
  bed: 'crescent',
  'bed-outline': 'crescent',
  tree: 'palm',
  hands: 'hands',
  sunrise: 'sunrise',
  dawn: 'sunrise',
  sunset: 'sunrise',
};

// ---- writing the app's and the site's data ------------------------------------------------------------------------

const here = path.dirname(fileURLToPath(import.meta.url));
const appOut = path.join(here, '..', 'lib', 'widgets', 'feature_glyph_data.dart');
const webOut = path.join(here, '..', '..', 'sadaqa', 'src', 'components', 'featureGlyphData.ts');

// Names are looked up without tashkeel; every name once; every target a flat shape or a picture.
const norm = (l) => l.replace(/[\u064B-\u0652\u0670\u0640]/g, '').trim();
{
  const seen = new Map();
  for (const [g, ls] of Object.entries(LABEL_GLYPHS)) {
    for (const l of ls) {
      if (seen.has(norm(l))) throw new Error(`«${l}» is under both ${seen.get(norm(l))} and ${g}`);
      seen.set(norm(l), g);
    }
  }
  const known = new Set([...Object.keys(GLYPHS), ...Object.keys(PICTURES)]);
  for (const g of [...Object.keys(LABEL_GLYPHS), ...Object.values(APP_ICON_RULES), ...Object.values(WEB_ICON_RULES)]) {
    if (!known.has(g)) throw new Error(`no shape or picture called ${g}`);
  }
}

const dartStr = (s) => `'${s.replace(/\\/g, '\\\\').replace(/'/g, "\\'").replace(/\$/g, '\\$')}'`;
const dartPart = (p) => {
  const t = p.t ?? 'm';
  if (p.d) return `GlyphPart.path(${dartStr(p.d)}${p.hole ? ', hole: true' : ''}, tone: '${t}')`;
  if (p.c) return `GlyphPart.circle(${p.c.join(', ')}, tone: '${t}')`;
  if (p.e) return `GlyphPart.ellipse(${p.e.join(', ')}, tone: '${t}')`;
  if (p.line) return `GlyphPart.line(${dartStr(p.line)}, ${p.w}, tone: '${t}')`;
  throw new Error('bad part');
};
const head = '// Generated by tool/feature_glyphs.mjs (in the app repo): edit that file, then run `node tool/feature_glyphs.mjs`.';
const dart = [
  head,
  "import 'package:material_ui/material_ui.dart' show IconData, Icons;",
  "import 'feature_glyph.dart' show GlyphPart;",
  '',
  'const featureGlyphs = <String, List<GlyphPart>>{',
  ...Object.entries(GLYPHS).map(([k, parts]) => `  '${k}': [\n${parts.map((p) => `    ${dartPart(p)},`).join('\n')}\n  ],`),
  '};',
  '',
  'const glyphLabels = <String, String>{',
  ...Object.entries(LABEL_GLYPHS).flatMap(([g, ls]) => ls.map((l) => `  ${dartStr(norm(l))}: '${g}',`)),
  '};',
  '',
  'final glyphAppIcons = <IconData, String>{',
  ...Object.entries(APP_ICON_RULES).map(([k, g]) => `  Icons.${k}: '${g}',`),
  '};',
  '',
].join('\n');
const webParts = (p) => JSON.stringify({ ...p, t: p.t ?? 'm' });
const ts = [
  head.replace('// ', '/* ') + ' */',
  "import type { GlyphPart } from './FeatureGlyph';",
  '',
  'export const FEATURE_GLYPHS: Record<string, GlyphPart[]> = {',
  ...Object.entries(GLYPHS).map(([k, parts]) => `  ${k}: [\n${parts.map((p) => `    ${webParts(p)},`).join('\n')}\n  ],`),
  '};',
  '',
  'export const GLYPH_LABELS: Record<string, string> = {',
  ...Object.entries(LABEL_GLYPHS).flatMap(([g, ls]) => ls.map((l) => `  ${JSON.stringify(norm(l))}: '${g}',`)),
  '};',
  '',
  'export const GLYPH_WEB_ICONS: Record<string, string> = {',
  ...Object.entries(WEB_ICON_RULES).map(([k, g]) => `  ${JSON.stringify(k)}: '${g}',`),
  '};',
  '',
].join('\n');

if (!process.argv.includes('--no-write')) {
  fs.writeFileSync(appOut, dart);
  fs.writeFileSync(webOut, ts);
}

// ---- contact sheet ---------------------------------------------------------------------------------------------
const pi = process.argv.indexOf('--preview');
if (pi > 0) {
  const svgPart = (p, main, accent) => {
    const fill = p.t === 'a' ? accent : main;
    const op = p.t === 's' ? ' fill-opacity="0.6" stroke-opacity="0.6"' : '';
    if (p.d) return `<path d="${p.d}" fill="${fill}"${p.hole ? ' fill-rule="evenodd"' : ''}${op}/>`;
    if (p.c) return `<circle cx="${p.c[0]}" cy="${p.c[1]}" r="${p.c[2]}" fill="${fill}"${op}/>`;
    if (p.e) return `<ellipse cx="${p.e[0]}" cy="${p.e[1]}" rx="${p.e[2]}" ry="${p.e[3]}" transform="rotate(${p.e[4]} ${p.e[0]} ${p.e[1]})" fill="${fill}"${op}/>`;
    return `<path d="${p.line}" fill="none" stroke="${fill}" stroke-width="${p.w}" stroke-linecap="round" stroke-linejoin="round"${op}/>`;
  };
  const names = Object.keys(GLYPHS);
  const cols = 6, cell = 150, rows = Math.ceil(names.length / cols);
  let body = '';
  names.forEach((n, i) => {
    const x = (i % cols) * cell, y = Math.floor(i / cols) * cell * 2;
    // soft tile, then gradient tile
    body += `<g transform="translate(${x + 15} ${y + 10})"><rect width="64" height="64" rx="22" fill="#EDF1E2"/><g transform="translate(13 13) scale(1.6)">${GLYPHS[n].map((p) => svgPart(p, '#4A5D23', '#A84B26')).join('')}</g></g>`;
    body += `<g transform="translate(${x + 15} ${y + 84})"><rect width="64" height="64" rx="22" fill="#4A5D23"/><g transform="translate(13 13) scale(1.6)">${GLYPHS[n].map((p) => svgPart(p, '#FFFFFF', '#FFE3CF')).join('')}</g></g>`;
    body += `<text x="${x + 90}" y="${y + 50}" font-size="14" font-family="Arial">${n}</text>`;
  });
  fs.writeFileSync(process.argv[pi + 1], `<svg xmlns="http://www.w3.org/2000/svg" width="${cols * cell}" height="${rows * cell * 2}"><rect width="100%" height="100%" fill="#F8F5EE"/>${body}</svg>`);
}
