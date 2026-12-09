import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:gal/gal.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../theme.dart';
import '../util/platform.dart';
import '../widgets/motion.dart';

/// «ارسم ولوّن»: a finger-painting page — crayons, brush sizes, an eraser, stamps (stars, moons,
/// mosques…), a faint picture to trace if wanted, undo, and save to the gallery or share.

const _colors = [
  Color(0xFF2B2B2B), Color(0xFFD9534F), Color(0xFFF29B38), Color(0xFFF2C12E), Color(0xFF3FA37A),
  Color(0xFF4AA8D8), Color(0xFF3A5BC4), Color(0xFF8E6BC4), Color(0xFFE06C9F), Color(0xFF8B5A2B),
];
const _stamps = [Icons.star_rounded, Icons.nightlight_round, Icons.mosque_rounded, Icons.favorite_rounded, Icons.local_florist_rounded, Icons.wb_sunny_rounded, Icons.cloud_rounded, Icons.park_rounded];
const _templates = <(IconData?, String)>[(null, 'ورقة بيضاء'), (Icons.mosque_rounded, 'مسجد'), (Icons.light_rounded, 'فانوس'), (Icons.nightlight_round, 'هلال'), (Icons.home_rounded, 'بيت'), (Icons.local_florist_rounded, 'زهرة')];
const _sizes = [5.0, 11.0, 22.0];

enum _Tool { brush, eraser, stamp }

class _Mark {
  final Color color;
  final double width;
  final List<Offset> points;
  final IconData? stamp;
  _Mark(this.color, this.width, this.points, [this.stamp]);
}

class KidsDrawScreen extends StatefulWidget {
  const KidsDrawScreen({super.key});
  @override
  State<KidsDrawScreen> createState() => _KidsDrawScreenState();
}

class _KidsDrawScreenState extends State<KidsDrawScreen> {
  final key = GlobalKey();
  final marks = <_Mark>[];
  Color color = _colors[1];
  double size = _sizes[1];
  _Tool tool = _Tool.brush;
  IconData stamp = _stamps.first;
  IconData? template;
  bool busy = false;

  void _start(Offset p) {
    if (tool == _Tool.stamp) {
      HapticFeedback.lightImpact();
      setState(() => marks.add(_Mark(color, size * 3 + 26, [p], stamp)));
      return;
    }
    setState(() => marks.add(_Mark(tool == _Tool.eraser ? Colors.white : color, tool == _Tool.eraser ? size * 2 : size, [p])));
  }

  void _move(Offset p) {
    if (tool == _Tool.stamp || marks.isEmpty) return;
    setState(() => marks.last.points.add(p));
  }

  Future<File> _render() async {
    await WidgetsBinding.instance.endOfFrame;
    final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final image = await b.toImage(pixelRatio: 3);
    final bytes = (await image.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();
    final dir = await getTemporaryDirectory();
    final f = File('${dir.path}/rasm-${DateTime.now().millisecondsSinceEpoch}.png');
    await f.writeAsBytes(bytes, flush: true);
    return f;
  }

  Future<void> _save() async {
    if (busy || marks.isEmpty) return;
    setState(() => busy = true);
    final m = ScaffoldMessenger.of(context);
    try {
      final f = await _render();
      if (!await Gal.hasPermission(toAlbum: !onIOS)) await Gal.requestPermission(toAlbum: !onIOS);
      await Gal.putImage(f.path, album: onIOS ? null : 'Sadaqa');
      m.showSnackBar(const SnackBar(content: Text('حُفظت لوحتك في المعرض 🎨')));
    } catch (_) {
      m.showSnackBar(const SnackBar(content: Text('تعذّر الحفظ — اسمح للتطبيق بالوصول إلى الصور')));
    }
    if (mounted) setState(() => busy = false);
  }

  Future<void> _share() async {
    if (busy || marks.isEmpty) return;
    setState(() => busy = true);
    try {
      final f = await _render();
      await SharePlus.instance.share(ShareParams(files: [XFile(f.path, mimeType: 'image/png')], text: 'رسمتي من ركن الطفل في تطبيق «غَرْس» 🎨'));
    } catch (_) {}
    if (mounted) setState(() => busy = false);
  }

  Future<void> _clear() async {
    if (marks.isEmpty) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('نبدأ لوحة جديدة؟'),
        content: const Text('ستُمسح الرسمة الحالية.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('لا')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('نعم، امسح')),
        ],
      ),
    );
    if (ok == true) setState(marks.clear);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('ارسم ولوّن'), actions: [
        IconButton(tooltip: 'تراجع', onPressed: marks.isEmpty ? null : () => setState(marks.removeLast), icon: const Icon(Icons.undo_rounded)),
        IconButton(tooltip: 'حفظ في المعرض', onPressed: marks.isEmpty || busy ? null : _save, icon: const Icon(Icons.download_rounded)),
        PopupMenuButton<int>(
          enabled: marks.isNotEmpty && !busy,
          onSelected: (v) => v == 0 ? _share() : _clear(),
          itemBuilder: (_) => const [
            PopupMenuItem(value: 0, child: ListTile(leading: Icon(Icons.share_rounded), title: Text('مشاركة'))),
            PopupMenuItem(value: 1, child: ListTile(leading: Icon(Icons.delete_sweep_rounded), title: Text('لوحة جديدة'))),
          ],
        ),
      ]),
      body: SafeArea(
        top: false,
        child: Column(children: [
          // Faint pictures to trace over.
          SizedBox(
            height: 46,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: S.lg, vertical: 6),
              scrollDirection: Axis.horizontal,
              itemCount: _templates.length,
              separatorBuilder: (_, _) => const SizedBox(width: 6),
              itemBuilder: (_, i) {
                final (icon, label) = _templates[i];
                final on = template == icon;
                return PressScale(
                  onTap: () => setState(() => template = icon),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: on ? C.primaryFill : C.card, borderRadius: BorderRadius.circular(99), border: Border.all(color: on ? C.primaryFill : C.border)),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(icon ?? Icons.crop_square_rounded, size: 17, color: on ? Colors.white : C.muted),
                      const SizedBox(width: 4),
                      Text(label, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: on ? Colors.white : C.text)),
                    ]),
                  ),
                );
              },
            ),
          ),
          // The paper.
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(S.lg, S.xs, S.lg, S.sm),
              child: Container(
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(R.xl), boxShadow: raisedShadow),
                clipBehavior: Clip.antiAlias,
                child: RepaintBoundary(
                  key: key,
                  child: GestureDetector(
                    onPanStart: (d) => _start(d.localPosition),
                    onPanUpdate: (d) => _move(d.localPosition),
                    // A tap (no drag) leaves a dot or a stamp; a drag never also counts as a tap.
                    onTapUp: (d) => _start(d.localPosition),
                    child: CustomPaint(painter: _Paper(marks, template), size: Size.infinite),
                  ),
                ),
              ),
            ),
          ),
          // Tools: brush / eraser / stamps, and sizes.
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: S.lg),
            child: Row(children: [
              _toolButton(_Tool.brush, Icons.brush_rounded, 'فرشاة'),
              const SizedBox(width: 6),
              _toolButton(_Tool.eraser, Icons.auto_fix_normal_rounded, 'ممحاة'),
              const SizedBox(width: 6),
              _toolButton(_Tool.stamp, Icons.interests_rounded, 'أختام'),
              const Spacer(),
              for (final s in _sizes)
                PressScale(
                  onTap: () => setState(() => size = s),
                  child: Container(
                    width: 38,
                    height: 38,
                    alignment: Alignment.center,
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      width: 6 + s * 0.9,
                      height: 6 + s * 0.9,
                      decoration: BoxDecoration(color: size == s ? color : C.muted.withValues(alpha: 0.4), shape: BoxShape.circle),
                    ),
                  ),
                ),
            ]),
          ),
          const SizedBox(height: 6),
          // Stamps (only when the stamp tool is on) or crayons.
          SizedBox(
            height: 54,
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: S.lg),
              scrollDirection: Axis.horizontal,
              children: [
                if (tool == _Tool.stamp)
                  for (final s in _stamps)
                    PressScale(
                      onTap: () => setState(() => stamp = s),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        width: 46,
                        margin: const EdgeInsets.symmetric(horizontal: 3, vertical: 4),
                        decoration: BoxDecoration(color: stamp == s ? color.withValues(alpha: 0.18) : Colors.transparent, borderRadius: BorderRadius.circular(14), border: Border.all(color: stamp == s ? color : C.border, width: stamp == s ? 2 : 1)),
                        child: Icon(s, color: color, size: 26),
                      ),
                    ),
                for (final c in _colors)
                  PressScale(
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() {
                        color = c;
                        if (tool == _Tool.eraser) tool = _Tool.brush;
                      });
                    },
                    child: AnimatedScale(
                      scale: color == c ? 1.18 : 1,
                      duration: const Duration(milliseconds: 350),
                      curve: Curves.elasticOut,
                      child: Container(
                        width: 38,
                        margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
                        decoration: BoxDecoration(color: c, shape: BoxShape.circle, border: Border.all(color: color == c ? C.text : Colors.white, width: color == c ? 3 : 2), boxShadow: cardShadow),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: S.sm),
        ]),
      ),
    );
  }

  Widget _toolButton(_Tool t, IconData icon, String label) {
    final on = tool == t;
    return Semantics(
      button: true,
      selected: on,
      label: label,
      child: PressScale(
        onTap: () {
          HapticFeedback.selectionClick();
          setState(() => tool = t);
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          padding: const EdgeInsets.all(9),
          decoration: BoxDecoration(color: on ? C.primaryFill : C.card, borderRadius: BorderRadius.circular(14), border: Border.all(color: on ? C.primaryFill : C.border)),
          child: Icon(icon, color: on ? Colors.white : C.text, size: 22),
        ),
      ),
    );
  }
}

class _Paper extends CustomPainter {
  final List<_Mark> marks;
  final IconData? template;
  _Paper(this.marks, this.template);

  void _icon(Canvas canvas, IconData icon, Offset center, double size, Color color) {
    final tp = TextPainter(
      text: TextSpan(text: String.fromCharCode(icon.codePoint), style: TextStyle(fontFamily: icon.fontFamily, package: icon.fontPackage, fontSize: size, color: color)),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, center - Offset(tp.width / 2, tp.height / 2));
  }

  @override
  void paint(Canvas canvas, Size s) {
    canvas.drawRect(Offset.zero & s, Paint()..color = Colors.white);
    if (template != null) _icon(canvas, template!, s.center(Offset.zero), s.shortestSide * 0.8, const Color(0x1F000000));
    for (final m in marks) {
      if (m.stamp != null) {
        _icon(canvas, m.stamp!, m.points.first, m.width, m.color);
        continue;
      }
      final p = Paint()
        ..color = m.color
        ..strokeWidth = m.width
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke;
      if (m.points.length == 1) {
        canvas.drawCircle(m.points.first, m.width / 2, p..style = PaintingStyle.fill);
        continue;
      }
      final path = Path()..moveTo(m.points.first.dx, m.points.first.dy);
      for (var i = 1; i < m.points.length - 1; i++) {
        // Smooth the line through the midpoints.
        final a = m.points[i], b = m.points[i + 1];
        path.quadraticBezierTo(a.dx, a.dy, (a.dx + b.dx) / 2, (a.dy + b.dy) / 2);
      }
      path.lineTo(m.points.last.dx, m.points.last.dy);
      canvas.drawPath(path, p);
    }
  }

  @override
  bool shouldRepaint(covariant _Paper o) => true;
}
