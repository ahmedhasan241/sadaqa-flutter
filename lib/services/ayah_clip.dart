import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import '../data/repo.dart';
import '../theme.dart';
import '../util/ar.dart';
import 'ayah_audio.dart';

export 'ayah_audio.dart' show ClipAudioError;

/// «مقطع من القرآن»: ayat picked in the mushaf (or by surah and range) shared as text, as one image, or as a
/// video: one slide per ayah, shown for as long as the chosen reciter recites it. The recitations are
/// EveryAyah's per-ayah files (everyayah.com), which the site can also read from the browser.

/// One picked ayah, its text exactly as the app's mushaf has it.
class PickedAyah {
  final int s, a;
  final String text;
  const PickedAyah(this.s, this.a, this.text);
  String get key => '$s:$a';
  @override
  bool operator ==(Object other) => other is PickedAyah && other.s == s && other.a == a;
  @override
  int get hashCode => Object.hash(s, a);
}

class ClipReciter {
  /// The key it is saved by: an EveryAyah folder, or `mq<id>` for an mp3quran.net reading.
  final String folder, name;

  /// «مرتل», «مجوّد», …
  final String kind;

  /// mp3quran.net only: the folder of its surah files, and the surahs it has ayah timings for.
  final String? server;
  final Set<int>? surahs;
  const ClipReciter(this.folder, this.name, {this.kind = 'مرتل', this.server, this.surahs});

  /// Cut ayah by ayah from whole-surah recordings by their timings (v1.62), rather than an EveryAyah file per ayah.
  bool get timed => server != null;
  int get read => int.parse(folder.substring(2));

  /// Where his recitation and its timings come from, as the screens credit it.
  String get credit => !timed
      ? 'التلاوات من موقع EveryAyah (everyayah.com)'
      : read >= AyahCutter.ownFrom
          ? 'التلاوة من أرشيف الإنترنت (archive.org)، وتوقيت آياتها من عمل التطبيق'
          : 'التلاوة وتوقيت آياتها من موقع mp3quran.net';
  bool has(int s) => surahs == null || surahs!.contains(s);
  String get label => kind == 'مرتل' ? name : '$name ($kind)';
}

/// Every folder checked on everyayah.com (each serves 001001, 002255 and 114006): the best-known reciters, shown first.
const clipReciters = [
  ClipReciter('Minshawy_Murattal_128kbps', 'محمد صديق المنشاوي'),
  ClipReciter('Husary_128kbps', 'محمود خليل الحصري'),
  ClipReciter('Abdul_Basit_Murattal_192kbps', 'عبد الباسط عبد الصمد'),
  ClipReciter('Alafasy_128kbps', 'مشاري العفاسي'),
  ClipReciter('Mohammad_al_Tablaway_128kbps', 'محمد محمود الطبلاوي'),
  ClipReciter('Mustafa_Ismail_48kbps', 'مصطفى إسماعيل'),
  ClipReciter('Mahmoud_Ali_Al_Banna_32kbps', 'محمود علي البنا'),
  ClipReciter('Minshawy_Mujawwad_192kbps', 'محمد صديق المنشاوي', kind: 'مجوّد'),
  ClipReciter('Husary_128kbps_Mujawwad', 'محمود خليل الحصري', kind: 'مجوّد'),
  ClipReciter('Abdul_Basit_Mujawwad_128kbps', 'عبد الباسط عبد الصمد', kind: 'مجوّد'),
  ClipReciter('MaherAlMuaiqly128kbps', 'ماهر المعيقلي'),
  ClipReciter('Abdurrahmaan_As-Sudais_192kbps', 'عبد الرحمن السديس'),
  ClipReciter('Saood_ash-Shuraym_128kbps', 'سعود الشريم'),
  ClipReciter('Yasser_Ad-Dussary_128kbps', 'ياسر الدوسري'),
  ClipReciter('Nasser_Alqatami_128kbps', 'ناصر القطامي'),
  ClipReciter('Fares_Abbad_64kbps', 'فارس عباد'),
  ClipReciter('Ghamadi_40kbps', 'سعد الغامدي'),
  ClipReciter('Abu_Bakr_Ash-Shaatree_128kbps', 'أبو بكر الشاطري'),
  ClipReciter('Ahmed_ibn_Ali_al-Ajamy_128kbps_ketaballah.net', 'أحمد العجمي'),
  ClipReciter('Hudhaify_128kbps', 'علي الحذيفي'),
  ClipReciter('Muhammad_Ayyoub_128kbps', 'محمد أيوب'),
  ClipReciter('Muhammad_Jibreel_128kbps', 'محمد جبريل'),
  ClipReciter('Khaalid_Abdullaah_al-Qahtaanee_192kbps', 'خالد القحطاني'),
  ClipReciter('Salah_Al_Budair_128kbps', 'صلاح البدير'),
  ClipReciter('Abdullaah_3awwaad_Al-Juhaynee_128kbps', 'عبد الله الجهني'),
  ClipReciter('Abdullah_Matroud_128kbps', 'عبد الله المطرود'),
  ClipReciter('Hani_Rifai_192kbps', 'هاني الرفاعي'),
  ClipReciter('Abdullah_Basfar_192kbps', 'عبد الله بصفر'),
  ClipReciter('Ali_Jaber_64kbps', 'علي جابر'),
  ClipReciter('Muhsin_Al_Qasim_192kbps', 'محسن القاسم'),
  ClipReciter('Ayman_Sowaid_64kbps', 'أيمن سويد'),
  ClipReciter('Akram_AlAlaqimy_128kbps', 'أكرم العلاقمي'),
  ClipReciter('Sahl_Yassin_128kbps', 'سهل ياسين'),
];

ClipReciter clipReciter(String? folder) => clipReciters.firstWhere((r) => r.folder == folder, orElse: () => clipReciters.first);

List<ClipReciter>? _allReciters;

/// The EveryAyah reciters, then every Hafs reading mp3quran.net publishes ayah timings for, and the reciters
/// timed by tool/align_quran.mjs (assets/data/clip_reciters.json).
Future<List<ClipReciter>> allClipReciters() async {
  if (_allReciters != null) return _allReciters!;
  AyahCutter.ownTimings = () => rootBundle.loadString('assets/data/own_timings.json');
  final more = <ClipReciter>[];
  try {
    final j = jsonDecode(await rootBundle.loadString('assets/data/clip_reciters.json')) as Map<String, dynamic>;
    for (final r in j['reciters'] as List) {
      more.add(ClipReciter('mq${r['id']}', r['n'] as String, kind: r['m'] as String, server: r['u'] as String, surahs: surahRanges(r['s'] as String)));
    }
  } catch (_) {
    // Without the list the well-known reciters still work.
  }
  return _allReciters = [...clipReciters, ...more];
}

/// A saved reciter's key back to the reciter, the first one if it is gone.
Future<ClipReciter> findClipReciter(String? folder) async {
  final all = await allClipReciters();
  return all.firstWhere((r) => r.folder == folder, orElse: () => clipReciters.first);
}

/// «1-3,5» → {1, 2, 3, 5}.
Set<int> surahRanges(String s) => {
  for (final part in s.split(','))
    if (part.contains('-'))
      for (var i = int.parse(part.split('-')[0]); i <= int.parse(part.split('-')[1]); i++) i
    else if (part.trim().isNotEmpty)
      int.parse(part),
};

String _pad(int n) => n.toString().padLeft(3, '0');

/// One ayah's recitation. EveryAyah's 001001 is the basmala as al-Fatiha's first ayah; an mp3quran reading
/// gives `mq:<read>:<surah>:<ayah>`, cut from its surah file when the video is made (ayah 0 is the basmala).
String clipAudioUrl(ClipReciter r, int s, int a) => r.timed ? 'mq:${r.read}:$s:$a' : 'https://everyayah.com/data/${r.folder}/${_pad(s)}${_pad(a)}.mp3';

const basmala = 'بِسْمِ ٱللَّهِ ٱلرَّحْمَٰنِ ٱلرَّحِيمِ';

/// The most ayat one video takes: each is a slide and a download.
const clipVideoMax = 30;

/// The most ayat one image takes before its letters get too small to read.
const clipImageMaxChars = 1400;

/// The most ayat the mushaf lets you pick at once.
const clipPickMax = 300;

/// What a tap does while picking ayat (v1.62.2): the picked ayat are always one unbroken run, so nothing is skipped
/// inside a share. A later ayah adds itself and fills whatever lies between; only the first or the last can be let go.
enum PickStep { add, fill, remove, before, middle, tooMany }

/// [first] and [last] are the run's ends and [g] the tapped ayah, all counted through the whole mushaf.
PickStep pickStep(int? first, int? last, int g, {required bool isPicked, int max = clipPickMax}) {
  if (first == null || last == null) return PickStep.add;
  if (isPicked) return g == first || g == last ? PickStep.remove : PickStep.middle;
  if (g < first) return PickStep.before;
  if (g - first + 1 > max) return PickStep.tooMany;
  return g == last + 1 ? PickStep.add : PickStep.fill;
}

String shortSurahName(String name) => name.replaceFirst(RegExp(r'^سُورَةُ\s*'), '');

/// «١–٣، ٥، ٧–٨»: ayah numbers folded into runs.
String ayahRuns(List<int> ns) {
  final sorted = [...ns]..sort();
  final out = <String>[];
  var i = 0;
  while (i < sorted.length) {
    var j = i;
    while (j + 1 < sorted.length && sorted[j + 1] == sorted[j] + 1) {
      j++;
    }
    out.add(i == j ? toAr(sorted[i]) : '${toAr(sorted[i])}–${toAr(sorted[j])}');
    i = j + 1;
  }
  return out.join('، ');
}

/// Picked ayat in mushaf order, grouped by surah.
List<List<PickedAyah>> groupBySurah(Iterable<PickedAyah> ayat) {
  final sorted = [
    ...{...ayat},
  ]..sort((x, y) => x.s != y.s ? x.s - y.s : x.a - y.a);
  final groups = <List<PickedAyah>>[];
  for (final a in sorted) {
    if (groups.isEmpty || groups.last.first.s != a.s) groups.add([]);
    groups.last.add(a);
  }
  return groups;
}

/// The text to copy or send: each surah's ayat between ornate brackets with their numbers, then
/// «[البقرة: ٢٥٥–٢٥٧]». [names] are the surah names as quran.json has them.
String clipText(Iterable<PickedAyah> ayat, List<String> names, {bool credit = true}) {
  final parts = [
    for (final g in groupBySurah(ayat)) '﴿${g.map((a) => '${a.text} (${toAr(a.a)})').join(' ')}﴾\n[${shortSurahName(names[g.first.s - 1])}: ${ayahRuns([for (final a in g) a.a])}]',
  ];
  return [...parts, if (credit) '— من تطبيق «غَرْس» · ghars.makkah.tech'].join('\n\n');
}

/// «سورة البقرة، الآيات ٢٥٥–٢٥٧» for a title or a caption.
String clipTitle(Iterable<PickedAyah> ayat, List<String> names) {
  final groups = groupBySurah(ayat);
  if (groups.isEmpty) return '';
  return groups
      .map((g) {
        final n = g.length;
        return '${names[g.first.s - 1].replaceFirst('سُورَةُ', 'سورة')}، ${n == 1 ? 'الآية' : 'الآيات'} ${ayahRuns([for (final a in g) a.a])}';
      })
      .join('؛ ');
}

/// Ayat by number, read from the mushaf text the app ships.
class AyahTexts {
  static Map<String, dynamic>? _q;
  static Future<Map<String, dynamic>> _quran() async => _q ??= await Repo.quran();

  static Future<List<String>> surahNames() async => [for (final s in (await _quran())['surahs'] as List) s['name'] as String];

  static Future<int> ayahCount(int s) async => ((await _quran())['surahs'] as List)[s - 1]['ayahs'] as int;

  /// Every ayah from (s1, a1) to (s2, a2), in order, at most [max].
  static Future<List<PickedAyah>> range(int s1, int a1, int s2, int a2, {int max = 6236}) async {
    final q = await _quran();
    final surahs = q['surahs'] as List, pages = q['pages'] as List;
    final out = <PickedAyah>[];
    bool after(int s, int a) => s > s2 || (s == s2 && a > a2);
    for (var p = (surahs[s1 - 1]['page'] as int); p <= pages.length; p++) {
      for (final x in pages[p - 1] as List) {
        final s = x[0] as int, a = x[1] as int;
        if (s < s1 || (s == s1 && a < a1)) continue;
        if (after(s, a) || out.length >= max) return out;
        out.add(PickedAyah(s, a, x[2] as String));
      }
    }
    return out;
  }
}

/// A slide's look: the same four colours as the shared images.
class ClipTheme {
  final String name;
  final List<Color> bg;
  final Color text, accent, sub, pattern;
  const ClipTheme(this.name, this.bg, this.text, this.accent, this.sub, this.pattern);
}

const clipThemes = [
  ClipTheme('زيتوني', G.olive, Colors.white, Color(0xFFF0A27E), Color(0xFFF7EBDD), Color(0xFFF7EBDD)),
  ClipTheme('ليلي', G.night, Colors.white, Color(0xFFF0A27E), Color(0xFFD8E3F0), Color(0xFFD8E3F0)),
  ClipTheme('طيني', [Color(0xFFF2C9A8), Color(0xFFD98A5E)], Color(0xFF2B1407), Color(0xFF34431A), Color(0xFF4A2412), Colors.white),
  ClipTheme('ورقي', [Color(0xFFFFFCF6), Color(0xFFF3EAD6)], Color(0xFF1F2416), Color(0xFF4A5D23), Color(0xFF66695B), Color(0xFFB5532C)),
];

enum SlideKind { intro, ayah, outro }

/// One slide of the video. [audio] is set for a recited ayah; otherwise it shows for [ms].
class ClipSlide {
  final SlideKind kind;
  final PickedAyah? ayah;
  final String surah; // «سورة البقرة»
  final String? audioUrl;
  final int ms;
  const ClipSlide(this.kind, {this.ayah, this.surah = '', this.audioUrl, this.ms = 0});
}

/// How long an unrecited slide stays: long enough to read it.
int readingMs(String text) => (2600 + text.length * 60).clamp(3200, 16000);

/// The slides of one video: a title, the basmala where a surah starts (not al-Fatiha, whose first ayah it is,
/// nor at-Tawba), every ayah, and the app's name at the end.
List<ClipSlide> planSlides(List<PickedAyah> ayat, List<String> names, ClipReciter? reciter) {
  final slides = <ClipSlide>[const ClipSlide(SlideKind.intro, ms: 2600)];
  for (final g in groupBySurah(ayat)) {
    final surah = names[g.first.s - 1].replaceFirst('سُورَةُ', 'سورة');
    for (final a in g) {
      if (a.a == 1 && a.s != 1 && a.s != 9) {
        final b = PickedAyah(a.s, 0, basmala);
        final audio = reciter == null ? null : (reciter.timed ? clipAudioUrl(reciter, a.s, 0) : clipAudioUrl(reciter, 1, 1));
        slides.add(ClipSlide(SlideKind.ayah, ayah: b, surah: surah, audioUrl: audio, ms: reciter == null ? 3200 : 0));
      }
      slides.add(ClipSlide(SlideKind.ayah, ayah: a, surah: surah, audioUrl: reciter == null ? null : clipAudioUrl(reciter, a.s, a.a), ms: reciter == null ? readingMs(a.text) : 0));
    }
  }
  slides.add(const ClipSlide(SlideKind.outro, ms: 3200));
  return slides;
}

/// Draws the slides: the shared-image design at video size (1080 wide), in code so they render off screen.
class SlidePainter {
  final ClipTheme t;
  final double w, h;
  final ui.Image? logo;
  final String reciterLine; // «بصوت الشيخ …», or empty
  final String title; // the intro's «سورة البقرة، الآيات ٢٥٥–٢٥٧»
  /// «صدقة جارية عن روح …» on the first slide, or empty (v1.61).
  final String dedication;
  SlidePainter({required this.t, required this.w, required this.h, required this.logo, required this.reciterLine, required this.title, this.dedication = ''});

  double get k => w / 1080; // every size below is for 1080 wide
  bool get tall => h > w * 1.3;

  static Future<ui.Image> loadLogo() async {
    final data = await rootBundle.load('assets/images/logo.png');
    final codec = await ui.instantiateImageCodec(data.buffer.asUint8List(), targetWidth: 220);
    return (await codec.getNextFrame()).image;
  }

  TextPainter _text(String s, {required double size, required Color color, String family = F.ui, FontWeight weight = FontWeight.w400, double height = 1.5, double? maxWidth}) {
    final p = TextPainter(
      text: TextSpan(
        text: s,
        style: TextStyle(fontFamily: family, fontSize: size, color: color, fontWeight: weight, height: height),
      ),
      textDirection: TextDirection.rtl,
      textAlign: TextAlign.center,
    );
    p.layout(maxWidth: maxWidth ?? w - 160 * k);
    return p;
  }

  void _centre(Canvas c, TextPainter p, double y) => p.paint(c, Offset((w - p.width) / 2, y));

  void _background(Canvas c) {
    final rect = Offset.zero & Size(w, h);
    c.drawRect(rect, Paint()..shader = ui.Gradient.linear(Offset(w, 0), Offset(0, h), t.bg));
    final p = Paint()
      ..color = t.pattern.withValues(alpha: 0.08)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3 * k;
    final step = 138 * k, r = 39 * k;
    for (var y = 0.0, row = 0; y < h + step; y += step, row++) {
      for (var x = row.isOdd ? step / 2 : 0.0; x < w + step; x += step) {
        for (final rot in [0.0, math.pi / 4]) {
          final path = Path();
          for (var i = 0; i < 4; i++) {
            final a = rot + i * math.pi / 2;
            final pt = Offset(x, y) + Offset(math.cos(a), math.sin(a)) * r;
            i == 0 ? path.moveTo(pt.dx, pt.dy) : path.lineTo(pt.dx, pt.dy);
          }
          c.drawPath(path..close(), p);
        }
      }
    }
  }

  /// The label pill at the top; returns its bottom.
  double _pill(Canvas c, String label, double top) {
    // Dark letters on a light accent (the orange), white on a dark one.
    final p = _text(label, size: 38 * k, color: t.accent.computeLuminance() > 0.4 ? const Color(0xFF2B1407) : Colors.white, weight: FontWeight.w700, height: 1.3);
    final pw = p.width + 72 * k, ph = p.height + 22 * k;
    final r = RRect.fromRectAndRadius(Rect.fromLTWH((w - pw) / 2, top, pw, ph), Radius.circular(ph / 2));
    c.drawRRect(r, Paint()..color = t.accent);
    _centre(c, p, top + 11 * k);
    return top + ph;
  }

  /// Logo and «غَرْس» at the bottom, no link; returns the top of that block.
  double _footer(Canvas c) {
    final bottom = h - (tall ? 120 : 56) * k;
    final name = _text('غَرْس', size: 50 * k, color: t.text, family: F.serif, weight: FontWeight.w700, height: 1.2);
    final logoSize = 84 * k;
    final rowW = logoSize + 20 * k + name.width;
    final rowTop = bottom - logoSize;
    final x0 = (w - rowW) / 2;
    // RTL: the name to the right of the logo.
    if (logo != null) {
      c.save();
      c.clipRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x0 + name.width + 20 * k, rowTop, logoSize, logoSize), Radius.circular(20 * k)));
      c.drawImageRect(
        logo!,
        Rect.fromLTWH(0, 0, logo!.width.toDouble(), logo!.height.toDouble()),
        Rect.fromLTWH(x0 + name.width + 20 * k, rowTop, logoSize, logoSize),
        Paint()..filterQuality = FilterQuality.high,
      );
      c.restore();
    }
    name.paint(c, Offset(x0, rowTop + (logoSize - name.height) / 2));
    final top = rowTop - 30 * k;
    c.drawRect(Rect.fromLTWH((w - 130 * k) / 2, top, 130 * k, 5 * k), Paint()..color = t.accent);
    return top;
  }

  /// The ayah text, as large as fits between [top] and [bottom].
  void _ayah(Canvas c, String text, double top, double bottom) {
    final room = bottom - top;
    var size = (tall ? 70 : 60) * k;
    late TextPainter p;
    while (true) {
      p = _text(text, size: size, color: t.text, family: F.quran, height: 2.0, maxWidth: w - 150 * k);
      if (p.height <= room || size <= 24 * k) break;
      size -= 2 * k;
    }
    _centre(c, p, top + math.max(0, (room - p.height) / 2));
  }

  void _progress(Canvas c, int index, int total, double y) {
    if (total < 2) return;
    final maxW = w - 260 * k, gap = 10 * k;
    final seg = math.min(70 * k, (maxW - gap * (total - 1)) / total);
    final full = seg * total + gap * (total - 1);
    for (var i = 0; i < total; i++) {
      // RTL: the first ayah on the right.
      final x = (w + full) / 2 - (i + 1) * seg - i * gap;
      c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x, y, seg, 8 * k), Radius.circular(4 * k)), Paint()..color = i <= index ? t.accent : t.sub.withValues(alpha: 0.3));
    }
  }

  void paint(Canvas c, ClipSlide s, {int index = 0, int total = 1}) {
    _background(c);
    final footerTop = _footer(c);
    final top0 = (tall ? 150 : 64) * k;
    switch (s.kind) {
      case SlideKind.intro:
        final pillBottom = _pill(c, 'من القرآن الكريم', top0);
        final ttl = _text(title, size: (tall ? 66 : 56) * k, color: t.text, family: F.serif, weight: FontWeight.w700, height: 1.6);
        final rec = reciterLine.isEmpty ? null : _text(reciterLine, size: 38 * k, color: t.sub, height: 1.5);
        final ded = dedication.isEmpty ? null : _text('🤍 $dedication', size: 42 * k, color: t.accent, weight: FontWeight.w700, height: 1.6);
        final blockH = ttl.height + (rec == null ? 0 : rec.height + 34 * k) + (ded == null ? 0 : ded.height + 60 * k);
        final y = pillBottom + (footerTop - pillBottom - blockH) / 2;
        _centre(c, ttl, y);
        if (rec != null) _centre(c, rec, y + ttl.height + 34 * k);
        if (ded != null) _centre(c, ded, y + blockH - ded.height);
      case SlideKind.outro:
        final big = 300 * k;
        final y = (h - big) / 2 - (tall ? 160 : 90) * k;
        if (logo != null) {
          c.save();
          final r = Rect.fromLTWH((w - big) / 2, y, big, big);
          c.clipRRect(RRect.fromRectAndRadius(r, Radius.circular(64 * k)));
          c.drawImageRect(logo!, Rect.fromLTWH(0, 0, logo!.width.toDouble(), logo!.height.toDouble()), r, Paint()..filterQuality = FilterQuality.high);
          c.restore();
        }
        final name = _text('غَرْس', size: 110 * k, color: t.text, family: F.serif, weight: FontWeight.w700, height: 1.3);
        _centre(c, name, y + big + 20 * k);
        final line = _text('تطبيق إسلامي مجاني بالكامل، لوجه الله\nالقرآن والأذكار ومواقيت الصلاة وأكثر', size: 38 * k, color: t.sub, height: 1.6);
        _centre(c, line, y + big + 20 * k + name.height + 10 * k);
      case SlideKind.ayah:
        final a = s.ayah!;
        final label = a.a == 0 ? s.surah : '${s.surah}، الآية ${toAr(a.a)}';
        final pillBottom = _pill(c, label, top0);
        final rec = reciterLine.isEmpty ? null : _text(reciterLine, size: 32 * k, color: t.sub, height: 1.4);
        final barY = footerTop - 40 * k;
        _progress(c, index, total, barY);
        final recTop = barY - 24 * k - (rec?.height ?? 0);
        if (rec != null) _centre(c, rec, recTop);
        final text = a.a == 0 ? a.text : '${a.text} ﴿${toAr(a.a)}﴾';
        _ayah(c, text, pillBottom + 36 * k, recTop - 30 * k);
    }
  }

  Future<ui.Image> image(ClipSlide s, {int index = 0, int total = 1}) {
    final rec = ui.PictureRecorder();
    paint(Canvas(rec), s, index: index, total: total);
    return rec.endRecording().toImage(w.round(), h.round());
  }

  Future<Uint8List> png(ClipSlide s, {int index = 0, int total = 1}) async {
    final img = await image(s, index: index, total: total);
    final data = await img.toByteData(format: ui.ImageByteFormat.png);
    img.dispose();
    return data!.buffer.asUint8List();
  }
}

/// Raised when the person stops the video while it is being made.
class ClipCancelled implements Exception {}

/// Makes the video: downloads the recitations, draws the slides, and has the phone's own encoder
/// (Android MediaCodec, iPhone AVFoundation) write an MP4 — see AyahVideo.kt and AppDelegate.swift.
class ClipVideo {
  static const _ch = MethodChannel('sadaqa/video');
  bool _cancelled = false;

  void cancel() {
    _cancelled = true;
    _ch.invokeMethod('cancel').catchError((_) => null);
  }

  void _check() {
    if (_cancelled) throw ClipCancelled();
  }

  static Future<Directory> _dir(String name) async {
    final d = Directory('${(await getTemporaryDirectory()).path}/$name');
    if (!d.existsSync()) d.createSync(recursive: true);
    return d;
  }

  /// [onStep] gets the step's words and the share done (0–1).
  Future<File> make({
    required List<PickedAyah> ayat,
    required List<String> names,
    required ClipReciter? reciter,
    required ClipTheme theme,
    required bool tall,
    required void Function(String step, double done) onStep,
    String dedication = '',
  }) async {
    final slides = planSlides(ayat, names, reciter);
    // A dedication is read before the recitation starts.
    if (dedication.isNotEmpty) slides[0] = const ClipSlide(SlideKind.intro, ms: 3800);
    final audioDir = await _dir('clip-audio');
    final files = <int, String>{};
    if (reciter != null && reciter.timed) {
      for (final g in groupBySurah(ayat)) {
        if (!reciter.has(g.first.s)) {
          throw ClipAudioError('لم يُسجَّل للشيخ ${reciter.name} ${names[g.first.s - 1].replaceFirst('سُورَةُ', 'سورة')}، اختر قارئًا آخر');
        }
      }
    }
    // 1. The recitations, four at a time; each file is kept for the next video.
    final recited = [
      for (var i = 0; i < slides.length; i++)
        if (slides[i].audioUrl != null) i,
    ];
    var got = 0;
    for (var i = 0; i < recited.length; i += 4) {
      _check();
      await Future.wait([
        for (final j in recited.skip(i).take(4))
          () async {
            final url = slides[j].audioUrl!;
            if (url.startsWith('mq:')) {
              final p = url.split(':'), s = int.parse(p[2]), a = int.parse(p[3]);
              final f = File('${audioDir.path}/${reciter!.folder}-${_pad(s)}${_pad(a)}.mp3');
              if (!f.existsSync() || f.lengthSync() < 400) {
                final bytes = await AyahCutter.ayah(
                  read: reciter.read,
                  server: reciter.server!,
                  s: s,
                  a: a,
                  ayahs: await AyahTexts.ayahCount(s),
                  surah: names[s - 1].replaceFirst('سُورَةُ', 'سورة'),
                  cacheDir: audioDir,
                );
                // A basmala the recording has no separate part for stays on screen silently.
                if (bytes != null) await f.writeAsBytes(bytes, flush: true);
              }
              if (f.existsSync()) files[j] = f.path;
            } else {
              final f = File('${audioDir.path}/${reciter!.folder}-${url.split('/').last}');
              if (!f.existsSync() || f.lengthSync() < 1000) {
                final r = await http.get(Uri.parse(url)).timeout(const Duration(seconds: 40));
                if (r.statusCode != 200 || r.bodyBytes.length < 1000) throw HttpException('${r.statusCode}');
                await f.writeAsBytes(r.bodyBytes, flush: true);
              }
              files[j] = f.path;
            }
            got++;
            onStep('جارٍ تنزيل التلاوة…', 0.25 * got / recited.length);
          }(),
      ]);
    }
    // 2. The slides, drawn at 1080 wide.
    final w = 1080.0, h = tall ? 1920.0 : 1080.0;
    final painter = SlidePainter(t: theme, w: w, h: h, logo: await SlidePainter.loadLogo(), reciterLine: reciter == null ? '' : 'بصوت الشيخ ${reciter.name}', title: clipTitle(ayat, names), dedication: dedication);
    final slideDir = await _dir('clip-slides');
    for (final f in slideDir.listSync()) {
      f.deleteSync();
    }
    final ayahSlides = [
      for (final s in slides)
        if (s.kind == SlideKind.ayah) s,
    ];
    final segments = <Map<String, Object?>>[];
    for (var i = 0; i < slides.length; i++) {
      _check();
      final s = slides[i];
      final f = File('${slideDir.path}/$i.png');
      await f.writeAsBytes(await painter.png(s, index: ayahSlides.indexOf(s), total: ayahSlides.length), flush: true);
      segments.add({'image': f.path, 'audio': files[i], 'ms': files[i] == null && s.ms == 0 ? 3200 : s.ms});
      onStep('جارٍ رسم الشرائح…', 0.25 + 0.15 * (i + 1) / slides.length);
    }
    // 3. The video.
    _check();
    final g = groupBySurah(ayat);
    final out = File('${(await _dir('clips')).path}/ghars-quran-${g.first.first.s}-${g.first.first.a}-${g.last.last.a}${tall ? '' : '-square'}.mp4');
    if (out.existsSync()) out.deleteSync();
    _ch.setMethodCallHandler((c) async {
      if (c.method == 'progress' && !_cancelled) onStep('جارٍ صنع الفيديو…', 0.4 + 0.6 * (c.arguments as num).toDouble());
    });
    try {
      await _ch.invokeMethod<String>('make', {'segments': segments, 'out': out.path, 'width': w.round(), 'height': h.round(), 'fps': 15});
    } on PlatformException catch (e) {
      if (_cancelled || e.code == 'cancelled') throw ClipCancelled();
      rethrow;
    } finally {
      _ch.setMethodCallHandler(null);
    }
    _check();
    return out;
  }
}
