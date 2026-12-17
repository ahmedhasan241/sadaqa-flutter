import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';
import 'package:gal/gal.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../data/repo.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../util/platform.dart';
import '../widgets/feature_glyph.dart';
import '../widgets/ui.dart';

/// One wallpaper's words: a verse from the Mushaf data, or a dhikr or dua with its source.
class WallText {
  final String text, source;
  final bool quran;
  const WallText(this.text, this.source, {this.quran = false});
}

/// A surah's plain name for a reference: «سُورَةُ الرَّعۡدِ» → «الرعد», «سُورَةُ آلِ عِمۡرَانَ» → «آل عمران».
String plainSurahName(String name) =>
    name.replaceAll('\u0627\u0653', '\u0622').replaceAll(RegExp(r'[\u064B-\u0652\u0653\u0670\u0640\u06D6-\u06ED]'), '').replaceAll('\u0671', '\u0627').replaceFirst(RegExp(r'^سورة\s*'), '').trim();

/// The verses (their text from the Mushaf data, so always exact), and the adhkar and duas, of wallpapers.json.
Future<({List<WallText> ayat, List<WallText> duas})> loadWallTexts() async {
  final data = await Repo.load('wallpapers');
  final q = await Repo.quran();
  final want = {for (final r in data['AYAT'] as List) '${r[0]}:${r[1]}'};
  final found = <String, String>{};
  for (final page in q['pages'] as List) {
    for (final a in page as List) {
      final k = '${a[0]}:${a[1]}';
      if (want.contains(k)) found[k] = (a[2] as String).replaceFirst(RegExp(r'^۞\s*'), '');
    }
  }
  final surahs = q['surahs'] as List;
  return (
    ayat: [
      for (final r in data['AYAT'] as List)
        WallText(found['${r[0]}:${r[1]}']!, '${plainSurahName(surahs[(r[0] as int) - 1]['name'] as String)}: ${toAr(r[1])}', quran: true),
    ],
    duas: [for (final d in (data['DUAS'] as List).cast<Map>()) WallText(d['text'] as String, d['src'] as String, quran: d['quran'] == true)],
  );
}

/// The four scenes, the same on the website (src/wallpapers.ts).
class WallScene {
  final String name;
  final List<Color> bg;
  final Color text, accent, source;
  const WallScene(this.name, this.bg, this.text, this.accent, this.source);
}

const wallScenes = [
  WallScene('فجر', [Color(0xFF2B3916), Color(0xFF465A20), Color(0xFF5A6B2C)], Color(0xFFF7EBDD), Color(0xFFE8956A), Color(0xFFE6ECD6)),
  WallScene('ليل', [Color(0xFF0E1B2C), Color(0xFF1D3D5E), Color(0xFF2A507A)], Colors.white, Color(0xFFF0A27E), Color(0xFFD8E3F0)),
  WallScene('ورقي', [Color(0xFFFFFCF6), Color(0xFFF6EEDC), Color(0xFFEFE3CB)], Color(0xFF1F2416), Color(0xFF4A5D23), Color(0xFFB5532C)),
  WallScene('زيتوني', [Color(0xFF5A6F2C), Color(0xFF465A22), Color(0xFF34451A)], Color(0xFFF7EBDD), Color(0xFFF0A27E), Color(0xFFE6ECD6)),
];

/// Font size by length, so a short dhikr fills the space and a long verse still fits (the website's sizes too).
double wallFontSize(String t) => t.length <= 32
    ? 34
    : t.length <= 70
        ? 27
        : t.length <= 120
            ? 23
            : 20;

/// A phone wallpaper at 360 × 780 (saved at 1080 × 2340): the scene, the words a little below the middle so the
/// lock screen's clock stays clear, the source, and a small «غَرْس» at the bottom.
class WallpaperArt extends StatelessWidget {
  final WallText item;
  final WallScene scene;
  const WallpaperArt({super.key, required this.item, required this.scene});

  static const size = Size(360, 780);

  @override
  Widget build(BuildContext context) {
    final i = wallScenes.indexOf(scene);
    final fs = wallFontSize(item.text);
    // Its own text ground, so the words never pick up the page's styles (or the missing-Material underline); the
    // gradient is a decoration, so it is the words' known background.
    return SizedBox.fromSize(
      size: size,
      child: Material(
        type: MaterialType.transparency,
        child: DecoratedBox(
          decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: scene.bg, stops: const [0, 0.55, 1])),
          child: Stack(children: [
        Positioned.fill(child: CustomPaint(painter: _ScenePainter(scene, i))),
        if (i == 0) Positioned(left: 0, right: 0, bottom: 74, child: Center(child: Opacity(opacity: 0.17, child: FeatureGlyph('mosque', size: 170, color: Colors.white, accent: scene.text)))),
        if (i == 1) Positioned(right: 46, top: 250, child: Opacity(opacity: 0.9, child: FeatureGlyph('crescent', size: 54, color: scene.text, accent: scene.accent))),
        if (i == 2) Positioned(left: 0, right: 0, bottom: 150, child: Center(child: FeatureGlyph('sprout', size: 38, color: scene.accent, accent: scene.source))),
        if (i == 3) ...[
          Positioned(left: -14, bottom: 70, child: Opacity(opacity: 0.14, child: FeatureGlyph('palm', size: 150, color: Colors.white, accent: scene.accent))),
          Positioned(right: -14, bottom: 70, child: Opacity(opacity: 0.14, child: FeatureGlyph('palm', size: 150, color: Colors.white, accent: scene.accent))),
        ],
        Align(
          alignment: const Alignment(0, 0.14),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 34),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              CustomPaint(size: const Size(22, 22), painter: _StarPainter(scene.accent)),
              const SizedBox(height: 16),
              Text(
                item.quran ? '﴿${item.text}﴾' : item.text,
                textAlign: TextAlign.center,
                textDirection: TextDirection.rtl,
                style: TextStyle(fontFamily: item.quran ? F.quran : F.serif, fontWeight: item.quran ? FontWeight.w400 : FontWeight.w700, fontSize: fs, height: item.quran ? 2.0 : 1.75, color: scene.text),
              ),
              const SizedBox(height: 12),
              Text(item.source, textAlign: TextAlign.center, style: TextStyle(fontFamily: F.ui, fontSize: 13, fontWeight: FontWeight.w600, color: scene.source.withValues(alpha: 0.9))),
            ]),
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 52,
          child: Opacity(
            opacity: 0.62,
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              FeatureGlyph('sprout', size: 15, color: scene.text, accent: scene.accent),
              const SizedBox(width: 5),
              Text('غَرْس', style: TextStyle(fontFamily: F.serif, fontWeight: FontWeight.w700, fontSize: 13, color: scene.text)),
            ]),
          ),
        ),
      ])),
      ),
    );
  }
}

/// Over the scene's gradient: per scene the dawn glow and a few stars, a starry night, the mark's arch on
/// paper, or a soft light on olive.
class _ScenePainter extends CustomPainter {
  final WallScene s;
  final int i;
  _ScenePainter(this.s, this.i);

  /// The welcome's stars (x, y as a share, radius, phase); the website uses the same.
  static const stars = [
    (0.0, 0.468, 0.6, 0.04), (0.786, 0.163, 0.92, 0.16), (0.234, 0.358, 1.82, 0.91), (0.52, 0.025, 1.81, 0.04),
    (0.919, 0.04, 1.09, 0.66), (0.43, 0.474, 0.73, 0.38), (0.305, 0.093, 1.85, 0.43), (0.112, 0.244, 0.65, 0.87),
    (0.661, 0.308, 1.42, 0.19), (0.674, 0.531, 1.2, 0.58), (0.053, 0.091, 1.6, 0.27), (0.874, 0.416, 0.89, 0.62),
    (0.392, 0.198, 1.31, 0.74), (0.958, 0.272, 1.05, 0.33), (0.165, 0.565, 1.4, 0.51), (0.585, 0.127, 0.8, 0.95),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    if (i == 0 || i == 3) {
      final c = Offset(size.width / 2, size.height * (i == 0 ? 1.0 : 0.45));
      final r = size.height * (i == 0 ? 0.5 : 0.42);
      final glow = i == 0 ? const Color(0xFFE8956A) : const Color(0xFFF7EBDD);
      canvas.drawCircle(c, r, Paint()..shader = ui.Gradient.radial(c, r, [glow.withValues(alpha: i == 0 ? 0.4 : 0.1), glow.withValues(alpha: 0)]));
    }
    if (i == 0 || i == 1) {
      final p = Paint()..color = (i == 1 ? Colors.white : const Color(0xFFF7EBDD));
      for (final (x, y, r, ph) in stars) {
        if (i == 0 && y > 0.4) continue;
        p.color = p.color.withValues(alpha: 0.35 + 0.5 * ph);
        canvas.drawCircle(Offset(x * size.width, y * size.height * (i == 0 ? 1 : 1.5)), r, p);
      }
    }
    if (i == 2) {
      // The mark's arch round the words.
      canvas.save();
      canvas.translate(size.width / 2 - 60 * 5.2, size.height * 0.2);
      canvas.scale(5.2);
      canvas.translate(0, -24);
      canvas.drawPath(
        _arch,
        Paint()
          ..color = s.accent.withValues(alpha: 0.16)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.1
          ..strokeCap = StrokeCap.round,
      );
      canvas.restore();
    }
  }

  static final _arch = parseSvgPath('M35 92 L35 59 Q35 39 60 28 Q85 39 85 59 L85 92');

  @override
  bool shouldRepaint(_ScenePainter old) => old.s != s || old.i != i;
}

/// A small eight-pointed star above the words.
class _StarPainter extends CustomPainter {
  final Color color;
  _StarPainter(this.color);
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final p = Paint()..color = color;
    for (final rot in [0.0, 0.7853981634]) {
      canvas.save();
      canvas.translate(c.dx, c.dy);
      canvas.rotate(rot);
      canvas.drawRect(Rect.fromCenter(center: Offset.zero, width: size.width * 0.62, height: size.width * 0.62), p);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_StarPainter old) => old.color != color;
}

/// «خلفيات إيمانية»: pick the words and a scene, then save the wallpaper to the photos or share it.
class WallpapersScreen extends StatefulWidget {
  const WallpapersScreen({super.key});
  @override
  State<WallpapersScreen> createState() => _WallpapersScreenState();
}

class _WallpapersScreenState extends State<WallpapersScreen> {
  final key = GlobalKey();
  ({List<WallText> ayat, List<WallText> duas})? items;
  int index = 0, scene = 0;
  bool duas = false, busy = false;

  @override
  void initState() {
    super.initState();
    loadWallTexts().then((v) => mounted ? setState(() => items = v) : null);
  }

  Future<File> _render() async {
    await WidgetsBinding.instance.endOfFrame;
    final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final img = await b.toImage(pixelRatio: 1080 / WallpaperArt.size.width);
    final bytes = (await img.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();
    final dir = await getTemporaryDirectory();
    final f = File('${dir.path}/ghars-wallpaper-${DateTime.now().millisecondsSinceEpoch}.png');
    await f.writeAsBytes(bytes, flush: true);
    return f;
  }

  Future<void> _save() async {
    setState(() => busy = true);
    try {
      final f = await _render();
      if (!await Gal.hasPermission(toAlbum: !onIOS)) await Gal.requestPermission(toAlbum: !onIOS);
      await Gal.putImage(f.path, album: onIOS ? null : 'Sadaqa');
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('حُفظت الخلفية في الصور، اخترها من إعدادات الخلفية ✓')));
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تعذّر الحفظ، اسمح للتطبيق بالوصول إلى الصور')));
    }
    if (mounted) setState(() => busy = false);
  }

  Future<void> _share() async {
    setState(() => busy = true);
    try {
      final f = await _render();
      await SharePlus.instance.share(ShareParams(files: [XFile(f.path, mimeType: 'image/png')], text: 'خلفية من تطبيق «غَرْس»'));
    } catch (_) {}
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final all = items;
    if (all == null) return const AppPage(title: 'خلفيات إيمانية', children: [Center(child: CircularProgressIndicator())]);
    final list = duas ? all.duas : all.ayat;
    final n = list.length;
    final i = index.clamp(0, n - 1);
    final item = list[i];
    final h = MediaQuery.of(context).size.height * 0.5;
    return AppPage(title: 'خلفيات إيمانية', children: [
      Text('خلفية لشاشة القفل أو الرئيسية: آية أو ذكر يذكّرك كلما فتحت هاتفك.', style: mutedStyle, textAlign: TextAlign.center),
      Center(
        child: Container(
          height: h,
          width: h * WallpaperArt.size.width / WallpaperArt.size.height,
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(22), boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.18), blurRadius: 18, offset: const Offset(0, 8))]),
          clipBehavior: Clip.antiAlias,
          child: FittedBox(child: RepaintBoundary(key: key, child: WallpaperArt(item: item, scene: wallScenes[scene]))),
        ),
      ),
      Wrap(alignment: WrapAlignment.center, spacing: 8, runSpacing: 8, children: [
        for (final (k, label) in [(false, 'آيات'), (true, 'أذكار وأدعية')])
          ChoiceChip(label: Text(label), selected: duas == k, onSelected: (_) => setState(() {
                duas = k;
                index = 0;
              })),
        const SizedBox(width: 12),
        for (var s = 0; s < wallScenes.length; s++)
          ChoiceChip(
            avatar: CircleAvatar(backgroundColor: wallScenes[s].bg[1], radius: 8),
            label: Text(wallScenes[s].name),
            selected: scene == s,
            onSelected: (_) => setState(() => scene = s),
          ),
      ]),
      PrevNextBar(onPrev: () => setState(() => index = (i - 1 + n) % n), onNext: () => setState(() => index = (i + 1) % n)),
      Text('${toAr(i + 1)} من ${toAr(n)}', style: mutedStyle, textAlign: TextAlign.center),
      AppButton(busy ? 'جارٍ التجهيز…' : 'حفظ في الصور', icon: Icons.download_rounded, onPressed: busy ? null : _save),
      AppButton('مشاركة', icon: Icons.ios_share_rounded, outline: true, onPressed: busy ? null : _share),
      Text('الآيات من نص المصحف في التطبيق (رواية حفص)، والأذكار والأدعية من «حصن المسلم» وكتب السنة، ومصدر كل منها تحته.', style: mutedStyle.copyWith(fontSize: 12), textAlign: TextAlign.center),
    ]);
  }
}
