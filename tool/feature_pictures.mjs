/**
 * v1.62.6 «أيقونات بالصور»: each feature shape of feature_glyphs.mjs drawn as a small full-colour picture — a scene
 * with its own sky or backdrop, light from the top left and soft shadows (a white mosque under a golden dome, the
 * Kaaba on its marble floor, a green mushaf…). Never people or faces. One source for the app and the website:
 *
 *   node tool/feature_pictures.mjs              writes assets/pictures/<name>.webp here and in ../sadaqa, and the site's
 *                                               list of them (src/components/featurePictures.ts)
 *   node tool/feature_pictures.mjs --sheet F    also writes a contact sheet PNG to F (large and at tile size)
 *
 * The pictures are square; the app and the site round their corners like the old icon squares.
 */
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { createRequire } from 'node:module';

const here = path.dirname(fileURLToPath(import.meta.url));
const require = createRequire(import.meta.url);
const sharp = require(path.join(here, '..', '..', 'sadaqa', 'node_modules', 'sharp'));

const r2 = (n) => Math.round(n * 100) / 100;

/** Builds one 256 × 256 picture; `draw` gets the gradient / blur helpers and returns the body. */
function picture(draw) {
  const defs = [];
  let n = 0;
  const id = () => `i${n++}`;
  const stopsOf = (stops) => stops.map(([o, c, a = 1]) => `<stop offset="${o}" stop-color="${c}" stop-opacity="${a}"/>`).join('');
  const h = {
    lin(stops, x1 = 0, y1 = 0, x2 = 0, y2 = 1) {
      const i = id();
      defs.push(`<linearGradient id="${i}" x1="${x1}" y1="${y1}" x2="${x2}" y2="${y2}">${stopsOf(stops)}</linearGradient>`);
      return `url(#${i})`;
    },
    rad(stops, cx = 0.5, cy = 0.5, r = 0.5, fx = cx, fy = cy) {
      const i = id();
      defs.push(`<radialGradient id="${i}" cx="${cx}" cy="${cy}" r="${r}" fx="${fx}" fy="${fy}">${stopsOf(stops)}</radialGradient>`);
      return `url(#${i})`;
    },
    blur(sd) {
      const i = id();
      defs.push(`<filter id="${i}" x="-50%" y="-50%" width="200%" height="200%"><feGaussianBlur stdDeviation="${sd}"/></filter>`);
      return `url(#${i})`;
    },
    mask(content) {
      const i = id();
      defs.push(`<mask id="${i}" maskUnits="userSpaceOnUse" x="0" y="0" width="256" height="256">${content}</mask>`);
      return `url(#${i})`;
    },
  };
  const body = draw(h);
  return `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 256 256" width="512" height="512"><defs>${defs.join('')}</defs>${body}</svg>`;
}

// ── Shared pieces ────────────────────────────────────────────────────────────────────────────────────────────
const sky = (h, top, bottom) => `<rect width="256" height="256" fill="${h.lin([[0, top], [1, bottom]])}"/>`;
/** The soft light from the top left that every picture shares. */
const light = (h, a = 0.42) => `<circle cx="64" cy="36" r="170" fill="${h.rad([[0, '#FFFFFF', a], [1, '#FFFFFF', 0]])}"/>`;
const shadow = (h, cx, cy, rx, ry, a = 0.22, b = 5) => `<ellipse cx="${cx}" cy="${cy}" rx="${rx}" ry="${ry}" fill="#1D1608" opacity="${a}" filter="${h.blur(b)}"/>`;
const EDGE = 'stroke="#3A2A10" stroke-opacity=".16" stroke-width="2" stroke-linejoin="round"';
const gold = (h) => h.lin([[0, '#FFE9A3'], [0.45, '#F2C14E'], [1, '#C6891F']], 0, 0, 1, 1);
const cloud = (x, y, s = 1, fill = '#FFFFFF', a = 0.92) =>
  `<g opacity="${a}" fill="${fill}"><ellipse cx="${x}" cy="${y}" rx="${26 * s}" ry="${11 * s}"/><circle cx="${x - 9 * s}" cy="${y - 7 * s}" r="${11 * s}"/><circle cx="${x + 7 * s}" cy="${y - 10 * s}" r="${14 * s}"/></g>`;
const sparkle = (x, y, r, fill = '#FFFFFF', a = 1) =>
  `<path d="M${x} ${y - r}Q${x} ${y} ${x + r} ${y}Q${x} ${y} ${x} ${y + r}Q${x} ${y} ${x - r} ${y}Q${x} ${y} ${x} ${y - r}Z" fill="${fill}" opacity="${a}"/>`;
/** A crescent opening to the right, centred on (cx, cy) (as in feature_glyphs.mjs). */
function crescent(cx, cy, r) {
  const s = r / 9;
  const p = (x, y) => `${r2(cx + (x - 12) * s)} ${r2(cy + (y - 12) * s)}`;
  return `M${p(11.25, 3)}A${r2(9 * s)} ${r2(9 * s)} 0 1 0 ${p(19.2, 15.72)}A${r2(7.5 * s)} ${r2(7.5 * s)} 0 1 1 ${p(11.25, 3)}Z`;
}
/** A pointed arch standing on y = bottom. */
const arch = (x, bottom, w, h) => {
  const top = bottom - h;
  return `M${x} ${bottom}V${r2(top + w * 0.7)}C${x} ${r2(top + w * 0.25)} ${r2(x + w / 2)} ${top} ${r2(x + w / 2)} ${top}C${r2(x + w / 2)} ${top} ${x + w} ${r2(top + w * 0.25)} ${x + w} ${r2(top + w * 0.7)}V${bottom}Z`;
};
const starPath = (cx, cy, r, inner = 0.46, points = 5) => {
  let d = '';
  for (let k = 0; k < points * 2; k++) {
    const rr = k % 2 ? r * inner : r;
    const a = -Math.PI / 2 + (k * Math.PI) / points;
    d += `${k ? 'L' : 'M'}${r2(cx + Math.cos(a) * rr)} ${r2(cy + Math.sin(a) * rr)}`;
  }
  return d + 'Z';
};
/** An eight-pointed star (two squares), the Islamic ornament. */
const octo = (cx, cy, r) => {
  const sq = (rot) => {
    let d = '';
    for (let k = 0; k < 4; k++) {
      const a = rot + (k * Math.PI) / 2;
      d += `${k ? 'L' : 'M'}${r2(cx + Math.cos(a) * r)} ${r2(cy + Math.sin(a) * r)}`;
    }
    return d + 'Z';
  };
  return sq(Math.PI / 4) + sq(0);
};
const minaret = (h, x, top, bottom, w = 20) => {
  const c = x + w / 2;
  return `<rect x="${x}" y="${top}" width="${w}" height="${bottom - top}" fill="${h.lin([[0, '#FFFFFF'], [1, '#D8CDB8']], 0, 0, 1, 0)}" ${EDGE}/>
    <rect x="${x - 4}" y="${top + 30}" width="${w + 8}" height="7" rx="2" fill="${h.lin([[0, '#F6F0E4'], [1, '#D2C4AA']])}" ${EDGE}/>
    <rect x="${x - 3}" y="${top + 62}" width="${w + 6}" height="6" rx="2" fill="${h.lin([[0, '#F6F0E4'], [1, '#D2C4AA']])}" ${EDGE}/>
    <path d="M${x} ${top}L${c} ${top - 28}L${x + w} ${top}Z" fill="${gold(h)}" ${EDGE}/>
    <circle cx="${c}" cy="${top - 31}" r="3.5" fill="${gold(h)}"/>
    <path d="${arch(c - 3, top + 22, 6, 12)}" fill="#3E8B86"/>`;
};

// ── The pictures ─────────────────────────────────────────────────────────────────────────────────────────────
export const PICTURES = {
  mosque: (h) => `${sky(h, '#86CDF0', '#EAF6FC')}${light(h)}${cloud(58, 70, 1)}${cloud(204, 56, 0.75)}
    <path d="M0 200C70 188 186 188 256 200V256H0Z" fill="${h.lin([[0, '#F3E3B9'], [1, '#D9BC84']])}"/>
    ${shadow(h, 128, 208, 96, 8)}
    ${minaret(h, 40, 92, 206)}${minaret(h, 196, 92, 206)}
    <rect x="68" y="138" width="120" height="68" rx="3" fill="${h.lin([[0, '#FFFFFF'], [1, '#DED3C0']], 0, 0, 1, 0)}" ${EDGE}/>
    <rect x="64" y="131" width="128" height="10" rx="3" fill="${h.lin([[0, '#F7F1E6'], [1, '#D6C8AE']])}" ${EDGE}/>
    <rect x="98" y="112" width="60" height="22" fill="${h.lin([[0, '#FFFFFF'], [1, '#E0D6C4']], 0, 0, 1, 0)}" ${EDGE}/>
    <path d="M92 116C92 84 110 70 128 56C146 70 164 84 164 116Z" fill="${h.rad([[0, '#FFF4C4'], [0.5, '#F4C650'], [1, '#C4861C']], 0.34, 0.3, 0.85)}" ${EDGE}/>
    <path d="M104 108C104 90 112 79 122 70C117 83 113 94 113 108Z" fill="#FFFFFF" opacity=".38"/>
    <rect x="126.5" y="38" width="3" height="20" fill="#D9A33A"/>
    <path d="${crescent(129, 33, 7)}" fill="${gold(h)}"/>
    <path d="M113 206V180C113 170 121 163 128 160C135 163 143 170 143 180V206Z" fill="${h.lin([[0, '#46958F'], [1, '#1F5552']])}"/>
    <path d="${arch(80, 190, 13, 24)}" fill="#3E8B86"/><path d="${arch(163, 190, 13, 24)}" fill="#3E8B86"/>`,

  kaaba: (h) => `${sky(h, '#F5D7A6', '#FBF3E6')}${light(h, 0.5)}
    <ellipse cx="128" cy="204" rx="120" ry="40" fill="${h.lin([[0, '#FFFFFF'], [1, '#DCD7CE']])}"/>
    <ellipse cx="128" cy="204" rx="96" ry="30" fill="none" stroke="#CFC8BB" stroke-width="2" opacity=".7"/>
    ${shadow(h, 132, 202, 78, 12, 0.32)}
    <path d="M58 92L128 76L198 92L128 110Z" fill="${h.lin([[0, '#4A4A52'], [1, '#2C2C33']])}"/>
    <path d="M58 92L128 110V206L58 186Z" fill="${h.lin([[0, '#2E2E35'], [1, '#18181C']])}"/>
    <path d="M128 110L198 92V186L128 206Z" fill="${h.lin([[0, '#1C1C21'], [1, '#0C0C0E']])}"/>
    <path d="M58 106L128 125V138L58 119Z" fill="${gold(h)}"/>
    <path d="M128 125L198 106V119L128 138Z" fill="${h.lin([[0, '#E9B649'], [1, '#B07A1A']])}"/>
    <path d="M66 112l6 1.6M80 115.6l8 2.2M96 120l6 1.6M108 123.2l10 2.6M138 129l8-2.2M154 124.6l6-1.6M168 120.8l10-2.6M186 116l6-1.6" stroke="#7A4E0C" stroke-width="2.4" stroke-linecap="round" opacity=".55"/>
    <path d="M150 146L172 140V180L150 187Z" fill="${h.lin([[0, '#F7D37A'], [1, '#B98420']])}"/>
    <path d="M154 150L168 146V176L154 181Z" fill="none" stroke="#8A5A10" stroke-width="1.5" opacity=".5"/>
    <path d="M58 92L128 110L198 92" fill="none" stroke="#FFFFFF" stroke-opacity=".22" stroke-width="2"/>`,

  mushaf: (h) => `${sky(h, '#FFF3DB', '#F3D9AC')}${light(h)}
    ${shadow(h, 126, 212, 70, 9)}
    <rect x="178" y="52" width="14" height="152" rx="4" fill="${h.lin([[0, '#FFF9EA'], [1, '#E3D3B0']], 0, 0, 1, 0)}" ${EDGE}/>
    <path d="M181 62V196M185 62V196M189 62V196" stroke="#CDBB93" stroke-width="1"/>
    <rect x="62" y="44" width="122" height="164" rx="10" fill="${h.lin([[0, '#2E9467'], [1, '#125A3D']], 0, 0, 1, 1)}" ${EDGE}/>
    <rect x="62" y="44" width="18" height="164" rx="8" fill="${h.lin([[0, '#0E4A31'], [1, '#147249']], 0, 0, 1, 0)}"/>
    <rect x="88" y="58" width="84" height="136" rx="6" fill="none" stroke="${gold(h)}" stroke-width="3.5"/>
    <rect x="94" y="64" width="72" height="124" rx="4" fill="none" stroke="#E7BE5A" stroke-width="1.2" opacity=".8"/>
    <path d="${octo(130, 126, 27)}" fill="${gold(h)}"/>
    <circle cx="130" cy="126" r="15" fill="#17684A"/>
    <path d="${octo(130, 126, 9)}" fill="#F2C14E"/>
    <path d="M94 70a10 10 0 0 0 10-10M166 70a10 10 0 0 1-10-10M94 182a10 10 0 0 1 10 10M166 182a10 10 0 0 0-10 10" stroke="#F2C14E" stroke-width="3" fill="none"/>
    <path d="M70 52h4v148h-4z" fill="#FFFFFF" opacity=".12"/>`,

  openbook: (h) => `${sky(h, '#E2EFFA', '#FCFAF4')}${light(h)}
    ${shadow(h, 128, 208, 100, 10)}
    <path d="M128 200C106 188 70 186 30 194V82L40 78V186C74 178 108 180 128 194C148 180 182 178 216 186V78L226 82V194C186 186 150 188 128 200Z" fill="${h.lin([[0, '#9A5630'], [1, '#6E3A1E']])}"/>
    <path d="M128 86C108 72 74 70 40 78V186C74 178 108 180 128 194Z" fill="${h.lin([[0, '#FFFFFF'], [1, '#EFE5D0']], 1, 0, 0, 0)}" ${EDGE}/>
    <path d="M128 86C148 72 182 70 216 78V186C182 178 148 180 128 194Z" fill="${h.lin([[0, '#FFFFFF'], [1, '#EFE5D0']], 0, 0, 1, 0)}" ${EDGE}/>
    <path d="M52 100Q84 92 116 102M52 116Q84 108 116 118M52 132Q84 124 116 134M52 148Q84 140 116 150M52 164Q80 157 104 164M140 102Q172 92 204 100M140 118Q172 108 204 116M140 134Q172 124 204 132M140 150Q172 140 204 148M152 164Q176 157 204 164" stroke="#C7B48F" stroke-width="3.2" stroke-linecap="round" fill="none"/>
    <path d="M128 88V194" stroke="#000" stroke-opacity=".14" stroke-width="6" filter="${h.blur(2)}"/>
    <path d="M160 188V222L167 214L174 222V186Z" fill="${h.lin([[0, '#D9473A'], [1, '#A52A20']])}"/>`,

  crescent: (h) => `${sky(h, '#152454', '#3A5AA6')}
    <circle cx="96" cy="128" r="110" fill="${h.rad([[0, '#FFE7A0', 0.3], [1, '#FFE7A0', 0]])}"/>
    ${sparkle(46, 58, 9, '#FFF3C8')}${sparkle(206, 196, 8, '#FFF3C8')}${sparkle(212, 70, 5, '#FFFFFF', 0.9)}${sparkle(60, 196, 5, '#FFFFFF', 0.8)}
    <circle cx="190" cy="40" r="2" fill="#FFFFFF" opacity=".8"/><circle cx="30" cy="120" r="2" fill="#FFFFFF" opacity=".7"/><circle cx="226" cy="136" r="1.6" fill="#FFFFFF" opacity=".7"/>
    <path d="${crescent(132, 124, 78)}" fill="${h.rad([[0, '#FFF6CF'], [0.55, '#F5C94F'], [1, '#D4931C']], 0.3, 0.35, 0.8)}"/>
    <path d="${crescent(132, 124, 78)}" fill="none" stroke="#FFF4C4" stroke-opacity=".5" stroke-width="2"/>`,

  sunrise: (h) => `${sky(h, '#F08A6A', '#FFEBC6')}
    <circle cx="128" cy="168" r="96" fill="${h.rad([[0, '#FFF3C4', 0.7], [1, '#FFF3C4', 0]])}"/>
    <path d="M128 168L60 60M128 168L104 40M128 168L152 40M128 168L196 60M128 168L30 112M128 168L226 112" stroke="#FFF6DA" stroke-width="10" stroke-linecap="round" opacity=".32"/>
    <circle cx="128" cy="168" r="48" fill="${h.rad([[0, '#FFFBE3'], [0.5, '#FFD45E'], [1, '#FF9F2E']], 0.42, 0.38, 0.7)}"/>
    <path d="M0 176C64 150 110 170 140 172C182 174 214 156 256 164V256H0Z" fill="${h.lin([[0, '#8DB563'], [1, '#55833A']])}"/>
    <path d="M0 206C80 180 140 204 190 200C220 198 240 192 256 194V256H0Z" fill="${h.lin([[0, '#62913F'], [1, '#3C6426']])}"/>
    ${cloud(200, 74, 0.7, '#FFF4E4', 0.85)}`,

  sun: (h) => `${sky(h, '#76C4EF', '#E0F3FC')}${light(h, 0.3)}
    <g transform="translate(128 112)">${Array.from({ length: 12 }, (_, k) => `<path d="M-7 -56L0 -80L7 -56Z" fill="#FFD25E" transform="rotate(${k * 30})"/>`).join('')}</g>
    <circle cx="128" cy="112" r="62" fill="${h.rad([[0, '#FFF3B0', 0.6], [1, '#FFF3B0', 0]])}"/>
    <circle cx="128" cy="112" r="46" fill="${h.rad([[0, '#FFFBE0'], [0.5, '#FFD54A'], [1, '#F4A21F']], 0.38, 0.34, 0.72)}"/>
    <g>${cloud(92, 190, 1.5)}<ellipse cx="92" cy="196" rx="36" ry="8" fill="#C9E2F0" opacity=".6"/></g>`,

  hands: (h) => `${sky(h, '#DDF2EC', '#FDF6E9')}
    <path d="M128 -10L60 256H196Z" fill="#FFFFFF" opacity=".45" filter="${h.blur(8)}"/>
    ${light(h, 0.3)}${sparkle(60, 54, 7, '#FFFFFF')}${sparkle(198, 48, 9, '#FFFFFF')}
    ${shadow(h, 128, 226, 76, 8)}
    <g transform="translate(26 22) scale(8.5)">
      <path d="M11.3 21.6C8.2 21.6 5.2 19.8 4.2 16.4L2.2 9.8C1.9 8.8 3.2 8.2 3.7 9.2L5.6 13L5.2 5.6C5.1 4.6 6.5 4.4 6.7 5.4L7.4 11.2L7.6 3.6C7.6 2.6 9 2.6 9.1 3.6L9.3 11.2L10.2 5C10.4 4 11.8 4.2 11.7 5.2L11.3 13.6Z" fill="${h.lin([[0, '#F6D1AE'], [1, '#D9A27A']], 0, 0, 1, 1)}" stroke="#8A5534" stroke-opacity=".25" stroke-width=".22" stroke-linejoin="round"/>
      <path d="M12.7 21.6C15.8 21.6 18.8 19.8 19.8 16.4L21.8 9.8C22.1 8.8 20.8 8.2 20.3 9.2L18.4 13L18.8 5.6C18.9 4.6 17.5 4.4 17.3 5.4L16.6 11.2L16.4 3.6C16.4 2.6 15 2.6 14.9 3.6L14.7 11.2L13.8 5C13.6 4 12.2 4.2 12.3 5.2L12.7 13.6Z" fill="${h.lin([[0, '#F1C6A0'], [1, '#CF9570']], 1, 0, 0, 1)}" stroke="#8A5534" stroke-opacity=".25" stroke-width=".22" stroke-linejoin="round"/>
      <path d="M8.4 17.4Q10 18.6 11.4 18.2M15.6 17.4Q14 18.6 12.6 18.2" stroke="#A96D48" stroke-width=".45" stroke-linecap="round" fill="none" opacity=".6"/>
    </g>`,

  tasbih: (h) => {
    const beads = [];
    const cx = 128, cy = 104, r = 66, n = 21, gap = 46;
    const from = Math.PI / 2 + ((gap / 2) * Math.PI) / 180, span = 2 * Math.PI - (gap * Math.PI) / 180;
    const g = h.rad([[0, '#FFE2A8'], [0.45, '#C9782B'], [1, '#7A3E12']], 0.35, 0.3, 0.75);
    for (let k = 0; k < n; k++) {
      const a = from + (k * span) / (n - 1);
      beads.push(`<circle cx="${r2(cx + Math.cos(a) * r)}" cy="${r2(cy + Math.sin(a) * r)}" r="10.5" fill="${g}"/>`);
    }
    return `${sky(h, '#E7F1E2', '#FBF5E7')}${light(h)}
      ${shadow(h, 128, 214, 70, 9)}
      <circle cx="${cx}" cy="${cy}" r="${r}" fill="none" stroke="#8A5A2B" stroke-width="2.5" opacity=".5"/>
      ${beads.join('')}
      <circle cx="128" cy="178" r="13" fill="${h.rad([[0, '#B5E3C6'], [0.5, '#2F8A5C'], [1, '#135237']], 0.35, 0.3, 0.75)}"/>
      <path d="M121 190H135L146 226H110Z" fill="${h.lin([[0, '#2F8A5C'], [1, '#165C3B']])}"/>
      <path d="M116 206L114 224M122 206L121 225M128 206V226M134 206L135 225M140 206L142 224" stroke="#0F4A2E" stroke-width="2" opacity=".55"/>
      <rect x="119" y="188" width="18" height="7" rx="3" fill="${gold(h)}"/>`;
  },

  lantern: (h) => `${sky(h, '#1D2C5E', '#3D4F8F')}
    ${sparkle(46, 50, 8, '#FFE9B0')}${sparkle(214, 80, 6, '#FFE9B0')}${sparkle(40, 170, 5, '#FFFFFF', 0.8)}<circle cx="212" cy="190" r="2" fill="#FFF" opacity=".7"/>
    <circle cx="128" cy="140" r="96" fill="${h.rad([[0, '#FFC75A', 0.55], [1, '#FFC75A', 0]])}"/>
    <path d="M128 10V30" stroke="#C99A3A" stroke-width="3"/><circle cx="128" cy="28" r="7" fill="none" stroke="${gold(h)}" stroke-width="4"/>
    <path d="M100 66C100 44 114 36 128 34C142 36 156 44 156 66Z" fill="${gold(h)}" ${EDGE}/>
    <rect x="92" y="64" width="72" height="10" rx="3" fill="${gold(h)}" ${EDGE}/>
    <path d="M96 74H160L170 170H86Z" fill="${h.rad([[0, '#FFF6C8'], [0.5, '#FFC54F'], [1, '#E07A1F']], 0.5, 0.45, 0.65)}"/>
    <path d="M96 74H160L170 170H86Z" fill="none" stroke="#B5842C" stroke-width="4" stroke-linejoin="round"/>
    <path d="M118 74L114 170M138 74L142 170" stroke="#B5842C" stroke-width="4"/>
    <path d="M100 98H156M98 140H158" stroke="#B5842C" stroke-width="3" opacity=".8"/>
    <path d="${starPath(128, 120, 10)}" fill="#FFFFFF" opacity=".7"/>
    <path d="M86 170H170L160 186H96Z" fill="${gold(h)}" ${EDGE}/>
    <path d="M110 186H146L136 204H120Z" fill="${gold(h)}" ${EDGE}/><circle cx="128" cy="210" r="5" fill="#E0A93A"/>`,

  minaret: (h) => `${sky(h, '#7FC9EE', '#EAF6FC')}${light(h)}${cloud(62, 92, 1.1)}${cloud(206, 150, 0.8)}
    <path d="M0 214C80 204 176 204 256 214V256H0Z" fill="${h.lin([[0, '#F2E1B4'], [1, '#D8BA80']])}"/>
    ${shadow(h, 128, 218, 50, 6)}
    <rect x="104" y="80" width="48" height="138" fill="${h.lin([[0, '#FFFFFF'], [1, '#D6CAB4']], 0, 0, 1, 0)}" ${EDGE}/>
    <rect x="96" y="114" width="64" height="12" rx="3" fill="${h.lin([[0, '#F6F0E4'], [1, '#CDBFA3']])}" ${EDGE}/>
    <path d="M100 126h56l-6 8h-44z" fill="#E4D9C4"/>
    <rect x="98" y="166" width="60" height="10" rx="3" fill="${h.lin([[0, '#F6F0E4'], [1, '#CDBFA3']])}" ${EDGE}/>
    <rect x="112" y="54" width="32" height="28" fill="${h.lin([[0, '#FFFFFF'], [1, '#DCD1BD']], 0, 0, 1, 0)}" ${EDGE}/>
    <rect x="106" y="78" width="44" height="7" rx="2" fill="#E9DFCB" ${EDGE}/>
    <path d="M108 56L128 14L148 56Z" fill="${gold(h)}" ${EDGE}/>
    <path d="M128 14V4" stroke="#D9A33A" stroke-width="3"/><path d="${crescent(129, 0, 6)}" fill="${gold(h)}"/>
    <path d="${arch(121, 76, 14, 18)}" fill="#3E8B86"/><path d="${arch(119, 156, 18, 26)}" fill="#3E8B86"/><path d="${arch(119, 208, 18, 26)}" fill="#3E8B86"/>`,

  rug: (h) => `${sky(h, '#F6EAD8', '#EBD7B9')}${light(h)}
    ${shadow(h, 128, 212, 92, 12, 0.26)}
    <path d="M70 36H186L214 206H42Z" fill="${h.lin([[0, '#B8323A'], [1, '#7E1A24']])}" ${EDGE}/>
    <path d="M80 48H176L198 194H58Z" fill="none" stroke="${gold(h)}" stroke-width="5"/>
    <path d="M90 60H166L184 182H72Z" fill="${h.lin([[0, '#9E2530'], [1, '#6C1520']])}"/>
    <path d="M128 72C112 86 104 98 104 118V182H152V118C152 98 144 86 128 72Z" fill="${h.lin([[0, '#1F5E73'], [1, '#143F4E']])}" stroke="#E9BE55" stroke-width="3"/>
    <path d="${starPath(128, 116, 9, 0.45, 8)}" fill="#F2C14E"/>
    <path d="M92 70l6 6-6 6-6-6zM164 70l6 6-6 6-6-6zM78 166l6 6-6 6-6-6zM178 166l6 6-6 6-6-6z" fill="#F2C14E"/>
    <path d="M46 208V222M58 208V222M70 208V222M82 208V222M94 208V222M106 208V222M118 208V222M130 208V222M142 208V222M154 208V222M166 208V222M178 208V222M190 208V222M202 208V222" stroke="#E9D9B4" stroke-width="3" stroke-linecap="round"/>`,

  ewer: (h) => `${sky(h, '#DDF1F6', '#F8FBF8')}${light(h)}
    ${shadow(h, 120, 214, 62, 9)}
    <path d="M168 104C188 98 208 74 220 54L226 58C216 84 196 116 172 126Z" fill="${h.lin([[0, '#F0B36A'], [1, '#B3641F']])}" ${EDGE}/>
    <path d="M86 92C62 96 54 130 72 150L80 142C68 128 72 108 88 104Z" fill="none" stroke="${h.lin([[0, '#E9A65C'], [1, '#A85A1A']])}" stroke-width="9" stroke-linecap="round"/>
    <path d="M104 52H140L136 72C164 86 176 116 170 148C164 182 142 206 120 206C98 206 76 182 70 148C64 116 76 86 104 72Z" fill="${h.rad([[0, '#FFD9A0'], [0.45, '#E39A4C'], [1, '#9C5016']], 0.36, 0.34, 0.8)}" ${EDGE}/>
    <path d="M100 46H144L140 56H104Z" fill="${gold(h)}" ${EDGE}/>
    <path d="M82 140C96 150 144 150 158 140" stroke="#F7D28A" stroke-width="4" fill="none" opacity=".8"/>
    <path d="M88 110C90 96 98 86 108 80" stroke="#FFFFFF" stroke-width="5" stroke-linecap="round" fill="none" opacity=".5"/>
    <path d="M226 72C230 82 234 88 234 94A8 8 0 0 1 218 94C218 88 222 82 226 72Z" fill="${h.lin([[0, '#BDEBFA'], [1, '#4BB0D6']])}"/>
    <path d="M214 108C217 115 220 119 220 123A6 6 0 0 1 208 123C208 119 211 115 214 108Z" fill="${h.lin([[0, '#BDEBFA'], [1, '#4BB0D6']])}"/>`,

  dates: (h) => {
    const d = (x, y, rot, s = 1) =>
      `<ellipse cx="${x}" cy="${y}" rx="${14 * s}" ry="${22 * s}" transform="rotate(${rot} ${x} ${y})" fill="${h.rad([[0, '#C07A3A'], [0.5, '#7A3A14'], [1, '#4A1E08']], 0.35, 0.3, 0.75)}"/>` +
      `<ellipse cx="${x - 4 * s}" cy="${y - 8 * s}" rx="${3.5 * s}" ry="${7 * s}" transform="rotate(${rot} ${x} ${y})" fill="#FFFFFF" opacity=".35"/>`;
    return `${sky(h, '#FFF1D6', '#F4DDB3')}${light(h)}
      ${shadow(h, 128, 214, 84, 9)}
      ${d(100, 118, -20)}${d(130, 110, 8)}${d(158, 120, 28)}${d(116, 140, 60, 0.95)}${d(146, 142, -50, 0.95)}
      <path d="M42 140H214C210 180 176 210 128 210C80 210 46 180 42 140Z" fill="${h.lin([[0, '#FFFFFF'], [1, '#DCE7EE']])}" ${EDGE}/>
      <path d="M42 140H214" stroke="#B9CBD8" stroke-width="3"/>
      <path d="M58 158C90 172 166 172 198 158" stroke="#2D6E8E" stroke-width="5" fill="none" opacity=".75"/>
      <path d="${octo(128, 186, 9)}" fill="#2D6E8E" opacity=".75"/>`;
  },

  books: (h) => `${sky(h, '#E9F1F6', '#FBF6EC')}${light(h)}
    ${shadow(h, 128, 214, 96, 9)}
    <rect x="44" y="168" width="170" height="38" rx="6" fill="${h.lin([[0, '#2E7D5B'], [1, '#175138']])}" ${EDGE}/>
    <rect x="196" y="172" width="14" height="30" rx="3" fill="#FBF3E1"/>
    <path d="M58 176H186M58 198H186" stroke="${gold(h)}" stroke-width="3"/>
    <rect x="56" y="128" width="150" height="40" rx="6" fill="${h.lin([[0, '#A63A3A'], [1, '#6E1F22']])}" ${EDGE}/>
    <rect x="60" y="132" width="12" height="32" rx="3" fill="#FBF3E1"/>
    <path d="${octo(140, 148, 9)}" fill="#F2C14E"/>
    <path d="M88 136V160M190 136V160" stroke="#F2C14E" stroke-width="3"/>
    <g transform="rotate(-8 128 104)"><rect x="50" y="86" width="158" height="38" rx="6" fill="${h.lin([[0, '#2F4D86'], [1, '#1B2F5A']])}" ${EDGE}/>
    <rect x="190" y="90" width="12" height="30" rx="3" fill="#FBF3E1"/>
    <path d="M64 96H176M64 114H176" stroke="${gold(h)}" stroke-width="3"/></g>`,

  calendar: (h) => `${sky(h, '#E8F0F7', '#FBF7EE')}${light(h)}
    ${shadow(h, 128, 214, 84, 9)}
    <rect x="48" y="52" width="160" height="160" rx="18" fill="${h.lin([[0, '#FFFFFF'], [1, '#EEE7DA']])}" ${EDGE}/>
    <path d="M48 70A18 18 0 0 1 66 52H190A18 18 0 0 1 208 70V96H48Z" fill="${h.lin([[0, '#E0644C'], [1, '#B63E2C']])}"/>
    <path d="${crescent(110, 74, 13)}" fill="#FFF1D2"/><path d="${starPath(140, 72, 7)}" fill="#FFF1D2"/>
    ${[0, 1, 2, 3].map((r) => [0, 1, 2, 3, 4].map((c) => `<rect x="${64 + c * 27}" y="${108 + r * 24}" width="18" height="14" rx="4" fill="${r === 1 && c === 2 ? '#2F8A5C' : '#DCD3C2'}"/>`).join('')).join('')}
    <rect x="78" y="38" width="12" height="30" rx="6" fill="${h.lin([[0, '#9AA3AD'], [1, '#5E6670']], 0, 0, 1, 0)}"/>
    <rect x="166" y="38" width="12" height="30" rx="6" fill="${h.lin([[0, '#9AA3AD'], [1, '#5E6670']], 0, 0, 1, 0)}"/>`,

  scales: (h) => `${sky(h, '#EDE8F6', '#FBF7EF')}${light(h)}
    ${shadow(h, 128, 218, 70, 8)}
    <path d="M100 216H156L148 200H108Z" fill="${gold(h)}" ${EDGE}/>
    <rect x="123" y="60" width="10" height="144" rx="4" fill="${h.lin([[0, '#F6D27A'], [1, '#B07A1A']], 0, 0, 1, 0)}"/>
    <circle cx="128" cy="56" r="10" fill="${gold(h)}" ${EDGE}/>
    <path d="M44 74H212" stroke="${h.lin([[0, '#F6D27A'], [1, '#B07A1A']])}" stroke-width="8" stroke-linecap="round"/>
    <path d="M56 78L34 140M56 78L78 140M200 78L178 140M200 78L222 140" stroke="#B98A2E" stroke-width="2.5"/>
    <path d="M24 140H88C86 160 72 170 56 170C40 170 26 160 24 140Z" fill="${h.lin([[0, '#F7D37A'], [1, '#B98420']])}" ${EDGE}/>
    <path d="M168 140H232C230 160 216 170 200 170C184 170 170 160 168 140Z" fill="${h.lin([[0, '#F7D37A'], [1, '#B98420']])}" ${EDGE}/>
    <path d="M24 140H88M168 140H232" stroke="#FFF1C4" stroke-width="2" opacity=".7"/>`,

  palm: (h) => {
    const leaf = (rot, len = 78) =>
      `<path d="M0 0C${len * 0.3} -18 ${len * 0.75} -14 ${len} 6C${len * 0.7} -2 ${len * 0.3} 0 0 8Z" fill="${h.lin([[0, '#8CC152'], [1, '#3E7A22']])}" transform="rotate(${rot})"/>`;
    return `${sky(h, '#7FC6EC', '#EEF8FC')}${light(h)}${cloud(206, 60, 0.8)}
      <ellipse cx="128" cy="222" rx="110" ry="28" fill="${h.lin([[0, '#F4E3B6'], [1, '#D7B57A']])}"/>
      ${shadow(h, 132, 214, 60, 7)}
      <path d="M120 214C118 170 122 120 136 82L146 84C134 120 132 170 136 214Z" fill="${h.lin([[0, '#B7834E'], [1, '#7C5129']], 0, 0, 1, 0)}"/>
      <path d="M121 200h14M121 184h14M122 168h14M123 152h14M125 136h13M128 120h12M131 104h11" stroke="#6B4320" stroke-width="2.5" opacity=".5"/>
      <g transform="translate(140 82)">${leaf(-160)}${leaf(-120, 70)}${leaf(-60, 72)}${leaf(-20)}${leaf(20, 70)}${leaf(160, 70)}${leaf(-90, 56)}</g>
      <circle cx="132" cy="96" r="6" fill="#B8541F"/><circle cx="142" cy="98" r="6" fill="#9E4416"/><circle cx="137" cy="105" r="6" fill="#C2621F"/><circle cx="148" cy="92" r="5" fill="#B8541F"/>`;
  },

  well: (h) => `${sky(h, '#86CDF0', '#EEF8FC')}${light(h)}${cloud(206, 54, 0.8)}
    <path d="M0 196C80 186 176 186 256 196V256H0Z" fill="${h.lin([[0, '#9CCB6A'], [1, '#5E9A3A']])}"/>
    ${shadow(h, 128, 214, 86, 9)}
    <path d="M64 70L128 32L192 70Z" fill="${h.lin([[0, '#C0603A'], [1, '#8A3A1E']])}" ${EDGE}/>
    <rect x="72" y="70" width="10" height="84" fill="${h.lin([[0, '#A9784A'], [1, '#6E4824']], 0, 0, 1, 0)}"/>
    <rect x="174" y="70" width="10" height="84" fill="${h.lin([[0, '#A9784A'], [1, '#6E4824']], 0, 0, 1, 0)}"/>
    <path d="M78 96H178" stroke="#6E4824" stroke-width="5"/><path d="M128 96V128" stroke="#7A5A3A" stroke-width="2"/>
    <path d="M118 128H138L135 146H121Z" fill="${h.lin([[0, '#A9784A'], [1, '#6E4824']])}"/>
    <ellipse cx="128" cy="152" rx="70" ry="14" fill="#2E6F8E"/>
    <ellipse cx="128" cy="154" rx="58" ry="9" fill="${h.lin([[0, '#6CC3E6'], [1, '#2E86B0']])}"/>
    <path d="M58 152V200C58 210 198 210 198 200V152C198 162 58 162 58 152Z" fill="${h.lin([[0, '#D8CDBA'], [1, '#A89A82']])}" ${EDGE}/>
    <path d="M60 172C90 180 166 180 196 172M60 190C90 198 166 198 196 190M96 160V178M128 162V180M160 160V178M80 178V196M112 180V198M144 180V198M176 178V196" stroke="#8D7F68" stroke-width="2" fill="none" opacity=".6"/>`,

  house: (h) => `${sky(h, '#F6B98A', '#FCEBD8')}${light(h, 0.3)}<circle cx="196" cy="62" r="18" fill="#FFF3D0" opacity=".9"/>
    <path d="M0 204C80 196 176 196 256 204V256H0Z" fill="${h.lin([[0, '#9CC56C'], [1, '#5C8F3A']])}"/>
    ${shadow(h, 128, 210, 84, 8)}
    <circle cx="206" cy="150" r="28" fill="${h.rad([[0, '#8CC152'], [1, '#3E7A22']], 0.35, 0.3, 0.7)}"/><rect x="202" y="168" width="8" height="36" fill="#7C5129"/>
    <rect x="64" y="118" width="128" height="88" fill="${h.lin([[0, '#FFF7EA'], [1, '#E7D7BC']], 0, 0, 1, 0)}" ${EDGE}/>
    <path d="M52 124L128 64L204 124Z" fill="${h.lin([[0, '#D46A3E'], [1, '#9A3E1E']])}" ${EDGE}/>
    <rect x="156" y="70" width="16" height="30" fill="#A94A26"/>
    <path d="M116 206V168C116 160 140 160 140 168V206Z" fill="${h.lin([[0, '#8A5A34'], [1, '#5C3A1E']])}"/>
    <rect x="78" y="140" width="26" height="24" rx="3" fill="${h.rad([[0, '#FFF4C0'], [1, '#F3B33E']])}" stroke="#A97A4A" stroke-width="3"/>
    <rect x="152" y="140" width="26" height="24" rx="3" fill="${h.rad([[0, '#FFF4C0'], [1, '#F3B33E']])}" stroke="#A97A4A" stroke-width="3"/>
    <path d="M91 140V164M78 152H104M165 140V164M152 152H178" stroke="#A97A4A" stroke-width="2"/>`,

  sprout: (h) => `${sky(h, '#E4F3DA', '#FBF7EA')}
    <circle cx="128" cy="96" r="96" fill="${h.rad([[0, '#FFF6CC', 0.8], [1, '#FFF6CC', 0]])}"/>
    ${sparkle(58, 64, 8, '#FFFFFF')}${sparkle(196, 54, 6, '#FFFFFF')}
    ${shadow(h, 128, 214, 76, 8)}
    <path d="M126 176C126 150 128 124 130 104" stroke="${h.lin([[0, '#6DAA3E'], [1, '#3E7A22']])}" stroke-width="9" stroke-linecap="round" fill="none"/>
    <path d="M130 112C120 84 92 70 58 74C62 106 92 126 130 112Z" fill="${h.lin([[0, '#A6D66A'], [1, '#4E8F2C']], 1, 0, 0, 1)}"/>
    <path d="M128 110C110 98 88 86 66 80" stroke="#3E7A22" stroke-width="2.5" fill="none" opacity=".6"/>
    <path d="M131 104C142 72 170 56 204 62C198 96 166 114 131 104Z" fill="${h.lin([[0, '#B4E07A'], [1, '#5A9E34']], 0, 0, 1, 1)}"/>
    <path d="M134 102C152 88 174 76 196 68" stroke="#3E7A22" stroke-width="2.5" fill="none" opacity=".6"/>
    <path d="M60 176C60 160 196 160 196 176L186 214H70Z" fill="${h.lin([[0, '#D9774A'], [1, '#A44A24']])}" ${EDGE}/>
    <ellipse cx="128" cy="174" rx="66" ry="12" fill="${h.lin([[0, '#7A4A28'], [1, '#5A3418']])}"/>
    <rect x="54" y="164" width="148" height="14" rx="6" fill="${h.lin([[0, '#E68A5C'], [1, '#B8582E']])}" ${EDGE}/>`,

  mic: (h) => `${sky(h, '#E6E4F6', '#F8F5FC')}${light(h)}
    <path d="M44 96C34 110 34 134 44 148M28 84C12 108 12 136 28 160M212 96C222 110 222 134 212 148M228 84C244 108 244 136 228 160" stroke="#7C6BC4" stroke-width="6" stroke-linecap="round" fill="none" opacity=".55"/>
    ${shadow(h, 128, 222, 56, 7)}
    <path d="M86 116V128C86 154 104 170 128 170C152 170 170 154 170 128V116" stroke="${h.lin([[0, '#C9CED6'], [1, '#7D848E']], 0, 0, 1, 0)}" stroke-width="8" fill="none" stroke-linecap="round"/>
    <rect x="123" y="170" width="10" height="36" fill="#8A919B"/>
    <path d="M96 218C96 208 160 208 160 218Z" fill="${h.lin([[0, '#9AA1AB'], [1, '#5E6670']])}"/><rect x="94" y="214" width="68" height="8" rx="4" fill="#6E7680"/>
    <rect x="98" y="36" width="60" height="112" rx="30" fill="${h.lin([[0, '#F2F4F7'], [0.5, '#B9C0CA'], [1, '#7D848E']], 0, 0, 1, 0)}" ${EDGE}/>
    <path d="M104 64H152M102 80H154M102 96H154M104 112H152" stroke="#6E7680" stroke-width="2.5" opacity=".55"/>
    <path d="M112 54V128M128 40V142M144 54V128" stroke="#6E7680" stroke-width="2" opacity=".4"/>
    <rect x="98" y="120" width="60" height="10" fill="#5B4BA8" opacity=".85"/>
    <path d="M108 50C106 62 106 76 108 88" stroke="#FFFFFF" stroke-width="5" stroke-linecap="round" opacity=".6"/>`,

  screen: (h) => `${sky(h, '#E1EEF8', '#F8FBFD')}${light(h)}
    ${shadow(h, 128, 214, 86, 8)}
    <path d="M110 186H146L152 206H104Z" fill="${h.lin([[0, '#9AA1AB'], [1, '#5E6670']])}"/><rect x="88" y="204" width="80" height="8" rx="4" fill="#6E7680"/>
    <rect x="34" y="56" width="188" height="132" rx="14" fill="${h.lin([[0, '#3B4250'], [1, '#1C2029']])}" ${EDGE}/>
    <rect x="44" y="66" width="168" height="112" rx="8" fill="${h.lin([[0, '#4FA3C9'], [0.6, '#2D6E8E'], [1, '#1F4F68']], 0, 0, 1, 1)}"/>
    <path d="M44 150C84 130 120 146 150 136C176 128 196 132 212 138V170A8 8 0 0 1 204 178H52A8 8 0 0 1 44 170Z" fill="#1F5A45" opacity=".55"/>
    <circle cx="128" cy="122" r="28" fill="#FFFFFF" opacity=".92"/>
    <path d="M119 107L143 122L119 137Z" fill="#D9473A"/>
    <path d="M52 70L92 70L52 110Z" fill="#FFFFFF" opacity=".12"/>`,

  trophy: (h) => `${sky(h, '#DCEBFA', '#F8FBFF')}${light(h)}
    ${sparkle(52, 60, 10, '#F2C14E')}${sparkle(204, 74, 8, '#F2C14E')}${sparkle(190, 182, 6, '#7FC6EC')}${sparkle(64, 176, 5, '#E0644C')}
    ${shadow(h, 128, 218, 66, 8)}
    <path d="M82 70C54 70 48 96 60 114C70 128 86 132 96 132" stroke="${h.lin([[0, '#FFE08A'], [1, '#C68A1E']])}" stroke-width="9" fill="none" stroke-linecap="round"/>
    <path d="M174 70C202 70 208 96 196 114C186 128 170 132 160 132" stroke="${h.lin([[0, '#FFE08A'], [1, '#C68A1E']])}" stroke-width="9" fill="none" stroke-linecap="round"/>
    <path d="M78 52H178V92C178 128 156 150 128 150C100 150 78 128 78 92Z" fill="${h.lin([[0, '#FFF0B8'], [0.4, '#F5C84F'], [1, '#B97C17']], 0, 0, 1, 0)}" ${EDGE}/>
    <path d="M118 150H138V176H118Z" fill="${h.lin([[0, '#F5C84F'], [1, '#B97C17']], 0, 0, 1, 0)}"/>
    <path d="M96 176H160L166 200H90Z" fill="${h.lin([[0, '#F5C84F'], [1, '#B97C17']])}" ${EDGE}/>
    <rect x="84" y="198" width="88" height="16" rx="4" fill="${h.lin([[0, '#6E4A2A'], [1, '#3E2812']])}"/>
    <path d="${starPath(128, 96, 22)}" fill="#FFFFFF" opacity=".88"/>
    <path d="M90 60C88 80 92 100 100 116" stroke="#FFFFFF" stroke-width="6" stroke-linecap="round" fill="none" opacity=".5"/>`,

  shield: (h) => `${sky(h, '#DFF0EA', '#F9FBF6')}
    <circle cx="128" cy="124" r="104" fill="${h.rad([[0, '#BDE8D3', 0.7], [1, '#BDE8D3', 0]])}"/>${light(h, 0.3)}
    ${shadow(h, 128, 222, 62, 8)}
    <path d="M128 30L206 58V118C206 166 172 200 128 218C84 200 50 166 50 118V58Z" fill="${gold(h)}" ${EDGE}/>
    <path d="M128 44L192 67V118C192 158 164 188 128 203C92 188 64 158 64 118V67Z" fill="${h.lin([[0, '#2E9C74'], [1, '#14583F']], 0, 0, 1, 1)}"/>
    <path d="M128 44L192 67V118C192 158 164 188 128 203Z" fill="#000" opacity=".12"/>
    <path d="${crescent(124, 120, 34)}" fill="#FFF4D0"/><path d="${starPath(150, 112, 9)}" fill="#FFF4D0"/>
    <path d="M78 76L120 60" stroke="#FFFFFF" stroke-width="6" stroke-linecap="round" opacity=".35"/>`,

  clipboard: (h) => `${sky(h, '#E4F0F8', '#FAF8F2')}${light(h)}
    ${shadow(h, 128, 222, 76, 8)}
    <rect x="58" y="44" width="140" height="176" rx="14" fill="${h.lin([[0, '#C58A52'], [1, '#8A5A2C']], 0, 0, 1, 1)}" ${EDGE}/>
    <rect x="70" y="62" width="116" height="146" rx="6" fill="${h.lin([[0, '#FFFFFF'], [1, '#EEE8DC']])}"/>
    <rect x="98" y="34" width="60" height="26" rx="8" fill="${h.lin([[0, '#D6DBE2'], [1, '#8A919B']])}" ${EDGE}/>
    <circle cx="128" cy="42" r="5" fill="#6E7680"/>
    ${[0, 1, 2].map((k) => `<rect x="84" y="${84 + k * 40}" width="22" height="22" rx="6" fill="${k < 2 ? '#2F8A5C' : '#FFFFFF'}" stroke="${k < 2 ? '#2F8A5C' : '#B9C2CC'}" stroke-width="3"/>${k < 2 ? `<path d="M89 ${95 + k * 40}l4 5 9-10" stroke="#FFFFFF" stroke-width="4" fill="none" stroke-linecap="round" stroke-linejoin="round"/>` : ''}<rect x="116" y="${90 + k * 40}" width="${k === 1 ? 46 : 58}" height="9" rx="4.5" fill="#CFC6B4"/>`).join('')}`,

  inkwell: (h) => `${sky(h, '#FBF0DC', '#EFDDBE')}${light(h)}
    ${shadow(h, 128, 216, 92, 9)}
    <path d="M30 186C30 170 40 166 52 166H196C206 166 214 172 214 186C214 200 206 206 196 206H52C40 206 30 202 30 186Z" fill="${h.lin([[0, '#FFF9EC'], [1, '#E2D2B2']])}" ${EDGE}/>
    <path d="M44 180H136M44 192H120" stroke="#C7B48F" stroke-width="3" stroke-linecap="round"/>
    <path d="M140 132C140 120 196 120 196 132V190C196 202 140 202 140 190Z" fill="${h.lin([[0, '#36506E'], [1, '#18283E']], 0, 0, 1, 0)}" ${EDGE}/>
    <ellipse cx="168" cy="132" rx="28" ry="8" fill="#0E1A2A"/><rect x="152" y="116" width="32" height="12" rx="4" fill="${gold(h)}"/>
    <path d="M148 146C150 158 150 172 148 184" stroke="#FFFFFF" stroke-width="5" stroke-linecap="round" opacity=".35"/>
    <path d="M166 124L96 26C116 30 134 46 146 66C156 84 164 104 168 122Z" fill="${h.lin([[0, '#FFFFFF'], [1, '#D9D2C4']], 0, 0, 1, 1)}" ${EDGE}/>
    <path d="M166 122L104 34" stroke="#B9AE98" stroke-width="2.5"/>
    <path d="M106 40C118 46 128 52 134 62M114 52C124 58 132 64 138 74M122 66C130 70 138 78 144 88" stroke="#C9C0AE" stroke-width="2" fill="none"/>`,

  bulb: (h) => `${sky(h, '#2C3E66', '#4E6AA0')}
    <circle cx="128" cy="104" r="104" fill="${h.rad([[0, '#FFE99A', 0.55], [1, '#FFE99A', 0]])}"/>
    <g stroke="#FFE7A0" stroke-width="7" stroke-linecap="round" opacity=".8"><path d="M128 10V26M56 38L68 50M200 38L188 50M30 104H46M210 104H226"/></g>
    ${shadow(h, 128, 222, 40, 6, 0.3)}
    <path d="M128 40C94 40 72 66 72 96C72 120 86 132 96 146C102 154 104 162 104 172H152C152 162 154 154 160 146C170 132 184 120 184 96C184 66 162 40 128 40Z" fill="${h.rad([[0, '#FFFDEB'], [0.5, '#FFE27A'], [1, '#F4B53A']], 0.4, 0.36, 0.75)}" ${EDGE}/>
    <path d="M112 172V128L120 118L128 128L136 118L144 128V172" stroke="#C88A1E" stroke-width="3.5" fill="none" stroke-linejoin="round"/>
    <path d="M90 92C92 74 104 60 118 56" stroke="#FFFFFF" stroke-width="7" stroke-linecap="round" fill="none" opacity=".7"/>
    <rect x="102" y="172" width="52" height="34" rx="6" fill="${h.lin([[0, '#D6DBE2'], [1, '#7D848E']], 0, 0, 1, 0)}"/>
    <path d="M104 182H152M104 194H152" stroke="#6E7680" stroke-width="3"/>
    <path d="M114 206H142L136 216H120Z" fill="#5E6670"/>`,

  hourglass: (h) => `${sky(h, '#F3E2CC', '#FBF6EE')}${light(h)}
    ${shadow(h, 128, 222, 70, 8)}
    <path d="M86 46H170C170 96 136 110 136 128C136 146 170 160 170 210H86C86 160 120 146 120 128C120 110 86 96 86 46Z" fill="#D6ECF5" opacity=".55" stroke="#9CC4D6" stroke-width="2.5"/>
    <path d="M98 76H158C152 98 134 108 130 126H126C122 108 104 98 98 76Z" fill="${h.lin([[0, '#F7D37A'], [1, '#D9A033']])}"/>
    <path d="M128 126V194" stroke="#E2AE45" stroke-width="3"/>
    <path d="M94 208C100 184 116 176 128 174C140 176 156 184 162 208Z" fill="${h.lin([[0, '#F7D37A'], [1, '#D9A033']])}"/>
    <path d="M98 60C100 80 108 92 118 102" stroke="#FFFFFF" stroke-width="5" stroke-linecap="round" fill="none" opacity=".65"/>
    <rect x="66" y="28" width="124" height="20" rx="6" fill="${h.lin([[0, '#B7834E'], [1, '#7C5129']])}" ${EDGE}/>
    <rect x="66" y="208" width="124" height="20" rx="6" fill="${h.lin([[0, '#B7834E'], [1, '#7C5129']])}" ${EDGE}/>
    <rect x="72" y="46" width="8" height="164" rx="3" fill="${h.lin([[0, '#A9784A'], [1, '#6E4824']], 0, 0, 1, 0)}"/>
    <rect x="176" y="46" width="8" height="164" rx="3" fill="${h.lin([[0, '#A9784A'], [1, '#6E4824']], 0, 0, 1, 0)}"/>`,

  balloons: (h) => {
    const b = (x, y, c1, c2, rot) =>
      `<path d="M${x} ${y + 48}C${x - 6} ${y + 80} ${x + 14} ${y + 110} 128 216" stroke="#8A8F98" stroke-width="2" fill="none"/>` +
      `<g transform="rotate(${rot} ${x} ${y})"><ellipse cx="${x}" cy="${y}" rx="34" ry="42" fill="${h.rad([[0, c1], [1, c2]], 0.36, 0.3, 0.75)}"/>` +
      `<path d="M${x - 6} ${y + 41}L${x + 6} ${y + 41}L${x} ${y + 50}Z" fill="${c2}"/><ellipse cx="${x - 12}" cy="${y - 16}" rx="8" ry="13" fill="#FFFFFF" opacity=".45"/></g>`;
    return `${sky(h, '#86CDF0', '#EEF8FC')}${light(h)}${cloud(204, 196, 0.9)}${cloud(48, 210, 0.7)}
      ${b(86, 92, '#FFB3A6', '#E0533F', -12)}${b(170, 86, '#B8E39A', '#4E9A30', 12)}${b(128, 62, '#FFE48A', '#E9A821', 0)}`;
  },

  ship: (h) => `${sky(h, '#8ACFF0', '#EEF8FC')}${light(h)}${cloud(60, 52, 0.9)}
    <path d="M0 196C30 186 52 200 84 192C116 184 140 200 172 192C204 184 226 198 256 190V256H0Z" fill="${h.lin([[0, '#4FA8D4'], [1, '#1F6E9A']])}"/>
    ${shadow(h, 128, 196, 86, 6, 0.25)}
    <path d="M124 40V152" stroke="#6E4824" stroke-width="6"/>
    <path d="M130 48C170 66 186 104 182 140H130Z" fill="${h.lin([[0, '#FFFFFF'], [1, '#E6DCC8']], 0, 0, 1, 0)}" ${EDGE}/>
    <path d="M118 62C92 80 80 112 84 140H118Z" fill="${h.lin([[0, '#FFF6E4'], [1, '#DCCFB4']], 1, 0, 0, 0)}" ${EDGE}/>
    <path d="M124 40L148 34L124 28Z" fill="#2F8A5C"/>
    <path d="M40 152H216L194 196H62Z" fill="${h.lin([[0, '#B7834E'], [1, '#6E4824']])}" ${EDGE}/>
    <path d="M48 164H210M56 178H202" stroke="#5A3A1C" stroke-width="3" opacity=".55"/>
    <circle cx="84" cy="170" r="5" fill="#FBEFD8"/><circle cx="112" cy="170" r="5" fill="#FBEFD8"/><circle cx="140" cy="170" r="5" fill="#FBEFD8"/><circle cx="168" cy="170" r="5" fill="#FBEFD8"/>
    <path d="M0 214C34 204 54 218 90 210C126 202 150 218 186 210C216 204 236 214 256 208V256H0Z" fill="${h.lin([[0, '#6CC0E6'], [1, '#2E86B0']])}" opacity=".9"/>
    <path d="M20 222C40 216 56 224 76 220M150 226C170 220 186 228 206 224" stroke="#FFFFFF" stroke-width="3" stroke-linecap="round" opacity=".6" fill="none"/>`,
};

// ── Output ───────────────────────────────────────────────────────────────────────────────────────────────────
const appDir = path.join(here, '..', 'assets', 'pictures');
const webDir = path.join(here, '..', '..', 'sadaqa', 'assets', 'pictures');
const SIZE = 192;

async function main() {
  const sheetAt = process.argv.indexOf('--sheet');
  fs.mkdirSync(appDir, { recursive: true });
  fs.mkdirSync(webDir, { recursive: true });
  const names = Object.keys(PICTURES);
  const pngs = {};
  for (const name of names) {
    const svg = picture(PICTURES[name]);
    const webp = await sharp(Buffer.from(svg)).resize(SIZE, SIZE).webp({ quality: 88, effort: 6 }).toBuffer();
    fs.writeFileSync(path.join(appDir, `${name}.webp`), webp);
    fs.writeFileSync(path.join(webDir, `${name}.webp`), webp);
    if (sheetAt > 0) pngs[name] = await sharp(Buffer.from(svg)).resize(SIZE, SIZE).png().toBuffer();
  }
  if (sheetAt > 0) {
    // Large on top, and each again at tile size (52 px, rounded) underneath.
    const cols = 8, cell = 200, small = 52, rows = Math.ceil(names.length / cols);
    const W = cols * cell, H = rows * cell + rows * (small + 12) + 20;
    const layers = [];
    for (const [i, name] of names.entries()) {
      const x = (i % cols) * cell + 4, y = Math.floor(i / cols) * cell + 4;
      layers.push({ input: pngs[name], left: x, top: y });
      const round = Buffer.from(`<svg width="${small}" height="${small}"><rect width="${small}" height="${small}" rx="${small * 0.34}" fill="#fff"/></svg>`);
      const tile = await sharp(pngs[name]).resize(small, small).composite([{ input: round, blend: 'dest-in' }]).png().toBuffer();
      layers.push({ input: tile, left: (i % cols) * (small + 14) + 10, top: rows * cell + 10 + Math.floor(i / cols) * (small + 12) });
    }
    await sharp({ create: { width: W, height: H, channels: 4, background: '#F8F5EE' } }).composite(layers).png().toFile(process.argv[sheetAt + 1]);
  }
  // The site loads each picture through the bundler, so it needs a require per file.
  const ts = [
    '// Written by sadaqa_flutter/tool/feature_pictures.mjs: do not edit by hand.',
    'export const FEATURE_PICTURES: Record<string, number> = {',
    ...names.sort().map((n) => `  ${n}: require('../../assets/pictures/${n}.webp'),`),
    '};',
    '',
  ].join('\n');
  fs.writeFileSync(path.join(here, '..', '..', 'sadaqa', 'src', 'components', 'featurePictures.ts'), ts);
  const total = names.reduce((s, n) => s + fs.statSync(path.join(appDir, `${n}.webp`)).size, 0);
  console.log(`${names.length} pictures, ${Math.round(total / 1024)} KB`);
}

main();
