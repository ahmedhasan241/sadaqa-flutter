import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';
import 'package:gal/gal.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../theme.dart';

/// Where people can get the app — printed on every shared image.
const appLink = 'sadaqa-zeta.vercel.app';

enum CardFont { quran, serif }

class ShareContent {
  final String label, text, source;
  final CardFont font;
  const ShareContent({required this.label, required this.text, this.source = '', this.font = CardFont.serif});
  String get plain => '$text\n${source.isNotEmpty ? '($source)\n' : ''}— من تطبيق «صدقة جارية» · $appLink';
}

/// Opens the designer: pick a template and a size, then share as an image, save it to the
/// gallery, or share as text. Every image carries the app's logo, name and link.
Future<void> shareCard(BuildContext context, ShareContent c) => showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _ShareSheet(content: c),
    );

/// A small "share as image" button for cards across the app.
class ShareCardButton extends StatelessWidget {
  final ShareContent content;
  final Color color;
  const ShareCardButton(this.content, {super.key, this.color = C.muted});
  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: 'مشاركة كصورة',
        visualDensity: VisualDensity.compact,
        onPressed: () => shareCard(context, content),
        icon: Icon(Icons.ios_share_rounded, size: 21, color: color),
      );
}

class _Theme {
  final String name;
  final List<Color> bg;
  final Color text, accent, sub, pattern;
  const _Theme(this.name, this.bg, this.text, this.accent, this.sub, this.pattern);
}

const _themes = [
  _Theme('زمردي', G.primary, Colors.white, C.gold, C.goldSoft, C.goldSoft),
  _Theme('ليلي', G.night, Colors.white, C.gold, Color(0xFFD8E3F0), Color(0xFFD8E3F0)),
  _Theme('ذهبي', [Color(0xFFE7C27A), Color(0xFFB8822E)], Color(0xFF2B1D07), Color(0xFF0A4A40), Color(0xFF3B2A0E), Colors.white),
  _Theme('ورقي', [Color(0xFFFFFCF5), Color(0xFFF3EAD6)], C.text, C.primary, C.muted, C.gold),
];

class _ShareSheet extends StatefulWidget {
  final ShareContent content;
  const _ShareSheet({required this.content});
  @override
  State<_ShareSheet> createState() => _ShareSheetState();
}

class _ShareSheetState extends State<_ShareSheet> {
  final key = GlobalKey();
  int theme = 0;
  bool story = false; // false = square post, true = 9:16 story / status
  bool busy = false;

  @override
  void initState() {
    super.initState();
    story = widget.content.text.length > 420;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    precacheImage(const AssetImage('assets/images/logo.png'), context);
  }

  /// Captures the card as an opaque, square-cornered PNG (transparent corners turn black in
  /// galleries and messengers), after the current frame has fully painted.
  Future<File> _render() async {
    await precacheImage(const AssetImage('assets/images/logo.png'), context);
    await WidgetsBinding.instance.endOfFrame;
    await Future.delayed(const Duration(milliseconds: 80));
    await WidgetsBinding.instance.endOfFrame;
    final boundary = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 1080 / boundary.size.width);
    final bytes = (await image.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();
    final dir = await getTemporaryDirectory();
    final f = File('${dir.path}/sadaqa-${DateTime.now().millisecondsSinceEpoch}.png');
    await f.writeAsBytes(bytes, flush: true);
    return f;
  }

  Future<void> _share() async {
    setState(() => busy = true);
    try {
      final f = await _render();
      await SharePlus.instance.share(ShareParams(files: [XFile(f.path, mimeType: 'image/png')], text: 'من تطبيق «صدقة جارية» · $appLink'));
    } catch (_) {
      await SharePlus.instance.share(ShareParams(text: widget.content.plain));
    }
    if (mounted) setState(() => busy = false);
  }

  Future<void> _save() async {
    setState(() => busy = true);
    try {
      final f = await _render();
      if (!await Gal.hasPermission(toAlbum: true)) await Gal.requestPermission(toAlbum: true);
      await Gal.putImage(f.path, album: 'Sadaqa');
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('حُفظت الصورة في المعرض ✓')));
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تعذّر الحفظ — اسمح للتطبيق بالوصول إلى الصور')));
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final w = math.min(MediaQuery.of(context).size.width - 48, 360.0);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(S.lg),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: IconButton.filledTonal(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close_rounded)),
          ),
          Flexible(
            child: SingleChildScrollView(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 250),
                child: ClipRRect(
                  key: ValueKey('$theme-$story'),
                  borderRadius: BorderRadius.circular(R.xl),
                  child: RepaintBoundary(
                    key: key,
                    child: SizedBox(
                      width: w,
                      height: story ? w * 16 / 9 : w,
                      child: _CardFace(content: widget.content, t: _themes[theme], story: story),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: S.md),
          Container(
            padding: const EdgeInsets.all(S.md),
            decoration: BoxDecoration(color: C.bg, borderRadius: BorderRadius.circular(R.lg)),
            child: Column(children: [
              Row(children: [
                for (var i = 0; i < _themes.length; i++)
                  Expanded(
                    child: GestureDetector(
                      onTap: () => setState(() => theme = i),
                      child: Column(children: [
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: LinearGradient(colors: _themes[i].bg),
                            border: Border.all(color: theme == i ? C.gold : Colors.transparent, width: 3),
                          ),
                        ),
                        Text(_themes[i].name, style: const TextStyle(fontSize: 11)),
                      ]),
                    ),
                  ),
              ]),
              const SizedBox(height: S.sm),
              Row(children: [
                Expanded(child: ChoiceChip(label: const Center(child: Text('مربع (منشور)')), selected: !story, onSelected: (_) => setState(() => story = false))),
                const SizedBox(width: S.sm),
                Expanded(child: ChoiceChip(label: const Center(child: Text('طولي (حالة / ستوري)')), selected: story, onSelected: (_) => setState(() => story = true))),
              ]),
              const SizedBox(height: S.sm),
              Row(children: [
                Expanded(
                  flex: 2,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(backgroundColor: C.gold, minimumSize: const Size.fromHeight(46)),
                    onPressed: busy ? null : _share,
                    icon: const Icon(Icons.image_rounded),
                    label: Text(busy ? 'جارٍ التجهيز…' : 'مشاركة كصورة'),
                  ),
                ),
                const SizedBox(width: S.sm),
                Expanded(
                  child: OutlinedButton.icon(style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(46)), onPressed: busy ? null : _save, icon: const Icon(Icons.download_rounded), label: const Text('حفظ')),
                ),
                const SizedBox(width: S.sm),
                IconButton.outlined(tooltip: 'مشاركة كنص', onPressed: () => SharePlus.instance.share(ShareParams(text: widget.content.plain)), icon: const Icon(Icons.text_fields_rounded)),
              ]),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// The designed image itself.
class _CardFace extends StatelessWidget {
  final ShareContent content;
  final _Theme t;
  final bool story;
  const _CardFace({required this.content, required this.t, required this.story});

  @override
  Widget build(BuildContext context) {
    final long = content.text.length;
    final base = content.font == CardFont.quran ? 24.0 : 21.0;
    final size = (long > 420 ? base - 6 : long > 240 ? base - 3 : base) + (story ? 2 : 0);
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Container(
        decoration: BoxDecoration(gradient: LinearGradient(colors: t.bg, begin: Alignment.topRight, end: Alignment.bottomLeft)),
        child: Stack(children: [
          Positioned.fill(child: CustomPaint(painter: _PatternPainter(t.pattern.withValues(alpha: 0.08)))),
          Padding(
            padding: EdgeInsets.fromLTRB(S.xl, story ? 56 : S.xl, S.xl, S.lg),
            child: Column(children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 3),
                decoration: BoxDecoration(color: t.accent, borderRadius: BorderRadius.circular(99)),
                child: Text(content.label, style: TextStyle(color: t.accent == C.gold ? C.primaryDark : Colors.white, fontWeight: FontWeight.w700, fontSize: 13)),
              ),
              Expanded(
                child: Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: SizedBox(
                      width: 300,
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        Text(
                          content.text,
                          textAlign: TextAlign.center,
                          style: TextStyle(fontFamily: content.font == CardFont.quran ? F.quran : F.serif, fontSize: size, height: content.font == CardFont.quran ? 2.1 : 1.9, color: t.text),
                        ),
                        if (content.source.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text(content.source, textAlign: TextAlign.center, style: TextStyle(color: t.sub, fontSize: 13.5))),
                      ]),
                    ),
                  ),
                ),
              ),
              Container(width: 46, height: 2, color: t.accent, margin: const EdgeInsets.only(bottom: S.sm)),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                ClipRRect(borderRadius: BorderRadius.circular(8), child: Image.asset('assets/images/logo.png', width: 32, height: 32)),
                const SizedBox(width: 8),
                Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text('صدقة جارية', style: TextStyle(fontFamily: F.serif, fontWeight: FontWeight.w700, fontSize: 17, color: t.text, height: 1.4)),
                  Text(appLink, textDirection: TextDirection.ltr, style: TextStyle(color: t.sub, fontSize: 10.5, letterSpacing: 0.3)),
                ]),
              ]),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// Repeating eight-pointed stars in the background.
class _PatternPainter extends CustomPainter {
  final Color color;
  _PatternPainter(this.color);
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    const step = 46.0;
    for (var y = 0.0; y < size.height + step; y += step) {
      for (var x = (y ~/ step).isOdd ? step / 2 : 0.0; x < size.width + step; x += step) {
        for (final rot in [0.0, math.pi / 4]) {
          final path = Path();
          for (var i = 0; i < 4; i++) {
            final a = rot + i * math.pi / 2;
            final pt = Offset(x, y) + Offset(math.cos(a), math.sin(a)) * 13;
            i == 0 ? path.moveTo(pt.dx, pt.dy) : path.lineTo(pt.dx, pt.dy);
          }
          canvas.drawPath(path..close(), p);
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _PatternPainter old) => old.color != color;
}
