// «المتون المشروحة»: the texts the app shows with a sheikh's audio explanation, each unit (a verse,
// or a sentence or two of prose) marked while it is explained. Used by align_text.mjs (placing the
// units in the lessons) and build_mutun.mjs (the data files).
//
// Texts: OpenITI (CC BY-NC-SA 4.0). Audio: the Internet Archive (each item's page names who put it there).
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { parseNuniyya } from './nuniyya_text.mjs';
import { parseProse } from './mutun_text.mjs';

const here = path.dirname(fileURLToPath(import.meta.url));
const RAW = 'https://raw.githubusercontent.com/OpenITI/';
const CACHE = process.env.MUTUN_TEXTS ?? 'E:/dev/tmp/mutun-texts';
const OTHAIMEEN = 'الشيخ محمد بن صالح العثيمين';

export const MUTUN = [
  {
    id: 'nuniyya',
    title: 'النونية',
    full: 'الكافية الشافية في الانتصار للفرقة الناجية',
    author: 'ابن قيم الجوزية',
    by: 'لابن قيم الجوزية رحمه الله',
    hint: 'ابحث في الأبيات: العرش، الجنة، التعطيل…',
    kind: 'poem',
    colors: ['#6B4A2B', '#452E18'],
    glyph: 'inkwell',
    source: '0775AH/master/data/0751IbnQayyimJawziyya/0751IbnQayyimJawziyya.KafiyaShafiya/0751IbnQayyimJawziyya.KafiyaShafiya.ShamAY0034419-ara1',
    parse: (raw) => {
      const { sections, verses } = parseNuniyya(raw);
      return { sections, units: verses };
    },
    explanations: [
      { id: '1', sheikh: OTHAIMEEN, title: 'الشرح الأول', note: 'سنة ١٤٠٨هـ', item: 'alnooniyah_1_othaimeen_C_39', notes: { 1: 'يبدأ الشيخ في هذا الدرس شرح القصيدة، ويعلّق على مقدمة ابن القيم النثرية التي قبل أول بيت.' } },
      { id: '2', sheikh: OTHAIMEEN, title: 'الشرح الثاني', note: 'شرح آخر للقصيدة', item: 'alnooniyah_2_othaimeen_C_23', notes: { 1: 'يبدأ الشيخ في هذا الدرس شرح القصيدة، ويعلّق على مقدمة ابن القيم النثرية التي قبل أول بيت.' } },
    ],
  },
  {
    id: 'usul',
    title: 'ثلاثة الأصول',
    full: 'ثلاثة الأصول وأدلتها',
    author: 'محمد بن عبد الوهاب',
    by: 'للشيخ محمد بن عبد الوهاب رحمه الله',
    hint: 'ابحث في المتن: العبادة، الإحسان، الهجرة…',
    kind: 'prose',
    colors: ['#2F5D50', '#1F4238'],
    glyph: 'scroll',
    source: '1225AH/master/data/1206IbnCabdWahhab/1206IbnCabdWahhab.ThalathatUsul/1206IbnCabdWahhab.ThalathatUsul.JK006872-ara1',
    parse: (raw) =>
      parseProse(raw, {
        drop: [/تأليف شيخ الإسلام/, /قام بالتصحيح/],
        breaks: [/(?=فإذا قيل لك ما الأصول الثلاثة)/, /(?=فإذا قيل لك\s*:\s*من ربك)/],
        section: (p) =>
          /^اعلم رحمك الله أنه يجب علينا/.test(p)
            ? 'المسائل الأربع'
            : /^اعلم رحمك الله أنه يجب على كل مسلم/.test(p)
              ? 'المسائل الثلاث'
              : /^اعلم أرشدك الله/.test(p)
                ? 'الحنيفية ملة إبراهيم'
                : /^فإذا قيل لك ما الأصول الثلاثة/.test(p)
                  ? 'الأصول الثلاثة'
                  : /^فإذا قيل لك\s*:\s*من ربك/.test(p)
                    ? 'الأصل الأول: معرفة الرب'
                    : /^\(?\s*الأصل الثاني/.test(p)
                      ? 'الأصل الثاني: معرفة دين الإسلام بالأدلة'
                      : /^\(?\s*الأصل الثالث/.test(p)
                        ? 'الأصل الثالث: معرفة النبي ﷺ'
                        : null,
      }),
    explanations: [{ id: '1', sheikh: OTHAIMEEN, title: 'شرح ثلاثة الأصول', item: 'thalathah_alosool_othaimeen_C_03' }],
  },
  {
    id: 'tawhid',
    title: 'كتاب التوحيد',
    full: 'كتاب التوحيد الذي هو حق الله على العبيد',
    author: 'محمد بن عبد الوهاب',
    by: 'للشيخ محمد بن عبد الوهاب رحمه الله',
    hint: 'ابحث في المتن: الشفاعة، الرقى، الحلف…',
    kind: 'prose',
    colors: ['#2D5A7B', '#1E4260'],
    glyph: 'book',
    source: '1225AH/master/data/1206IbnCabdWahhab/1206IbnCabdWahhab.Tawhid/1206IbnCabdWahhab.Tawhid.JK006870-ara1',
    parse: (raw) => parseProse(raw),
    explanations: [{ id: '1', sheikh: OTHAIMEEN, title: 'شرح كتاب التوحيد', item: 'altawheed_othaimeen_C_28' }],
  },
];

/** A text's raw OpenITI file, downloaded once into CACHE. */
export async function rawText(m) {
  fs.mkdirSync(CACHE, { recursive: true });
  const file = path.join(CACHE, `${m.id}.txt`);
  if (!fs.existsSync(file)) {
    const r = await fetch(RAW + m.source);
    if (!r.ok) throw new Error(`${m.id}: ${r.status} for ${m.source}`);
    fs.writeFileSync(file, await r.text());
  }
  return fs.readFileSync(file, 'utf8');
}

/** Where an explanation's transcripts and placed units live. */
export const lessonsWork = (e) => path.join(process.env.LESSONS_WORK ?? 'E:/dev/tmp/lessons', e.item);
export const alignedFile = (m, e) => path.join(here, 'mutun', `${m.id}_${e.id}.json`);

/** What the app says a lesson with no unit placed in it holds, when no note was written for it. */
export const NO_UNITS = 'لم نحدّد بعدُ موضع هذا الدرس من النص، استمع إليه كاملًا.';
