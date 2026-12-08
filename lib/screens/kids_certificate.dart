import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';
import 'package:gal/gal.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../util/platform.dart';
import '../widgets/kids_ui.dart';
import '../widgets/motion.dart';
import '../widgets/share_card.dart' show appLink;
import '../widgets/ui.dart';

/// «شهادة تقدير»: a certificate with the child's name, stars and level, to share with family or
/// save to the gallery. Always drawn in light colours, since it becomes an image.
class KidsCertificateScreen extends StatefulWidget {
  final String name, level;
  final int stars, levelNo;
  const KidsCertificateScreen({super.key, required this.name, required this.level, required this.stars, required this.levelNo});
  @override
  State<KidsCertificateScreen> createState() => _KidsCertificateScreenState();
}

class _KidsCertificateScreenState extends State<KidsCertificateScreen> {
  final key = GlobalKey();
  bool busy = false;

  Future<File> _render() async {
    await WidgetsBinding.instance.endOfFrame;
    final boundary = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 1080 / boundary.size.width);
    final bytes = (await image.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();
    final dir = await getTemporaryDirectory();
    final f = File('${dir.path}/shahada-${DateTime.now().millisecondsSinceEpoch}.png');
    await f.writeAsBytes(bytes, flush: true);
    return f;
  }

  Future<void> _share() async {
    setState(() => busy = true);
    try {
      final f = await _render();
      await SharePlus.instance.share(ShareParams(files: [XFile(f.path, mimeType: 'image/png')], text: 'شهادة تقدير لـ${widget.name} من ركن الطفل في تطبيق «غَرْس»'));
    } catch (_) {}
    if (mounted) setState(() => busy = false);
  }

  Future<void> _save() async {
    setState(() => busy = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final f = await _render();
      if (!await Gal.hasPermission(toAlbum: !onIOS)) await Gal.requestPermission(toAlbum: !onIOS);
      await Gal.putImage(f.path, album: onIOS ? null : 'Sadaqa');
      messenger.showSnackBar(const SnackBar(content: Text('حُفظت الشهادة في المعرض ✓')));
    } catch (_) {
      messenger.showSnackBar(const SnackBar(content: Text('تعذّر الحفظ — اسمح للتطبيق بالوصول إلى الصور')));
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final w = math.min(MediaQuery.sizeOf(context).width - 2 * S.lg, 400.0);
    return AppPage(title: 'شهادتي', children: [
      Center(
        child: RepaintBoundary(
          key: key,
          child: SizedBox(width: w, child: _Certificate(name: widget.name, level: widget.level, levelNo: widget.levelNo, stars: widget.stars)),
        ),
      ),
      Row(children: [
        Expanded(child: KidButton('مشاركة', icon: Icons.share_rounded, color: const Color(0xFF3A86A8), onTap: busy ? null : _share)),
        const SizedBox(width: S.md),
        Expanded(child: KidButton('حفظ', icon: Icons.download_rounded, color: const Color(0xFF3FA37A), onTap: busy ? null : _save)),
      ]),
      Text('اطبعها أو أرسلها للجدّ والجدّة، فتشجيع الطفل يزيده حبًّا للتعلّم.', textAlign: TextAlign.center, style: mutedStyle),
    ]);
  }
}

class _Certificate extends StatelessWidget {
  final String name, level;
  final int levelNo, stars;
  const _Certificate({required this.name, required this.level, required this.levelNo, required this.stars});

  @override
  Widget build(BuildContext context) {
    const ink = Color(0xFF4A3216), gold = Color(0xFFC8963E), orange = Color(0xFFD9692E);
    final d = DateTime.now();
    return MediaQuery(
      // The certificate keeps one layout whatever the phone's text size.
      data: MediaQuery.of(context).copyWith(textScaler: TextScaler.noScaling),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [Color(0xFFF2C66D), Color(0xFFC8963E), Color(0xFFF2C66D)], begin: Alignment.topLeft, end: Alignment.bottomRight),
          borderRadius: BorderRadius.circular(22),
          boxShadow: raisedShadow,
        ),
        child: Container(
          decoration: BoxDecoration(color: const Color(0xFFFFFAEE), borderRadius: BorderRadius.circular(14)),
          child: Stack(children: [
            Positioned.fill(child: ClipRRect(borderRadius: BorderRadius.circular(14), child: CustomPaint(painter: StarPattern(const Color(0xFFC8963E).withValues(alpha: 0.07), step: 44, radius: 11)))),
            for (final a in const [Alignment.topRight, Alignment.topLeft, Alignment.bottomRight, Alignment.bottomLeft])
              Align(alignment: a, child: const Padding(padding: EdgeInsets.all(8), child: Icon(Icons.star_rounded, color: gold, size: 22))),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const Text('بسم الله الرحمن الرحيم', style: TextStyle(color: gold, fontWeight: FontWeight.w700, fontSize: 13)),
                const SizedBox(height: 4),
                const Noor(size: 74, mood: NoorMood.cheer),
                const Text('شهادة تقدير', style: TextStyle(color: orange, fontWeight: FontWeight.w900, fontSize: 30, height: 1.3)),
                const SizedBox(height: 6),
                const Text('يسعد «ركن الطفل المسلم» أن يمنح هذه الشهادة إلى', textAlign: TextAlign.center, style: TextStyle(color: ink, fontSize: 14, height: 1.6)),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
                  decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: gold, width: 2))),
                  child: Text(name, textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFF4A5D23), fontWeight: FontWeight.w900, fontSize: 30, height: 1.4)),
                ),
                const SizedBox(height: 10),
                Text('تقديرًا لجمع ${arCount(stars, const Noun('نجمة', 'نجمتين', 'نجوم', 'نجمة'))} والوصول إلى المستوى ${toAr(levelNo)}: «$level»، في تعلّم الأدعية والآداب والسور والحكايات.',
                    textAlign: TextAlign.center, style: const TextStyle(color: ink, fontSize: 14.5, height: 1.75, fontWeight: FontWeight.w600)),
                const SizedBox(height: 8),
                Row(mainAxisSize: MainAxisSize.min, children: [for (var i = 0; i < 5; i++) const Icon(Icons.star_rounded, color: Color(0xFFF2B01E), size: 26)]),
                const SizedBox(height: 8),
                const Text('بارك الله فيك، وزادك علمًا، وجعلك قرّة عين لوالديك', textAlign: TextAlign.center, style: TextStyle(color: gold, fontWeight: FontWeight.w800, fontSize: 14.5, height: 1.6)),
                const SizedBox(height: 12),
                Row(children: [
                  Text('${toAr(d.day)}/${toAr(d.month)}/${toAr(d.year)}', style: const TextStyle(color: ink, fontSize: 12)),
                  const Spacer(),
                  Text('تطبيق «غَرْس» · $appLink', textDirection: TextDirection.rtl, style: const TextStyle(color: ink, fontSize: 10.5)),
                ]),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}
