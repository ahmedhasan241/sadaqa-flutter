import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import 'feature_glyph_data.dart';

/// v1.62.3 «أيقونات حقيقية»: a feature's icon drawn as the real thing (a mosque, the Kaaba, a mushaf on its stand,
/// prayer beads…), in two tones: [color] and [accent]. The shapes come from tool/feature_glyphs.mjs, which also
/// writes the website's copy, so both draw the same.
class FeatureGlyph extends StatelessWidget {
  final String name;
  final double size;
  final Color color, accent;
  const FeatureGlyph(this.name, {super.key, required this.size, required this.color, required this.accent});

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: CustomPaint(size: Size.square(size), painter: _GlyphPainter(featureGlyphs[name] ?? const [], color, accent)),
      );
}

/// v1.62.6 «أيقونات بالصور»: the shape as a small full-colour picture (a scene with its own sky or backdrop, light
/// and shadow), drawn by tool/feature_pictures.mjs into assets/pictures; the tiles show these instead of the flat
/// shapes, rounded like the old icon squares. The flat shapes stay for banners, wallpapers and the welcome.
class FeaturePicture extends StatelessWidget {
  final String name;
  final double size;
  const FeaturePicture(this.name, {super.key, required this.size});

  static bool has(String? name) => name != null && featurePictures.contains(name);

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(size * 0.34);
    // Decoded at the size it is shown, not the file's 192 px.
    final px = (size * MediaQuery.devicePixelRatioOf(context)).round().clamp(32, 192);
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(borderRadius: radius, boxShadow: const [BoxShadow(color: Color(0x261D1608), blurRadius: 10, offset: Offset(0, 4))]),
        child: ClipRRect(
          borderRadius: radius,
          child: Image.asset('assets/pictures/$name.webp', width: size, height: size, fit: BoxFit.cover, cacheWidth: px, filterQuality: FilterQuality.medium, gaplessPlayback: true),
        ),
      ),
    );
  }
}

/// The shapes that have a picture (tool/feature_pictures.mjs draws every one).
const featurePictures = {'balloons', 'books', 'bulb', 'calendar', 'clipboard', 'crescent', 'dates', 'ewer', 'hands', 'hourglass', 'house', 'inkwell', 'kaaba', 'lantern', 'mic', 'minaret', 'mosque', 'mushaf', 'openbook', 'palm', 'rug', 'scales', 'screen', 'shield', 'ship', 'sprout', 'sun', 'sunrise', 'tasbih', 'trophy', 'well'};

/// The shape for a tile: by its name for the main features (as the website does), else by its icon; null keeps the icon.
String? glyphFor({String? label, IconData? icon}) {
  final byName = label == null ? null : glyphLabels[label.replaceAll(RegExp('[\u064B-\u0652\u0670\u0640]'), '').trim()];
  return byName ?? (icon == null ? null : glyphAppIcons[icon]);
}

/// One part of a shape: a filled path (`hole` = even-odd), a circle, an ellipse or a round-capped line.
/// Tone `m` is the colour, `s` the colour at 60 %, `a` the accent.
class GlyphPart {
  final String kind, tone;
  final String? d;
  final bool hole;
  final double x, y, rx, ry, rot, w;
  const GlyphPart.path(String this.d, {this.hole = false, this.tone = 'm'})
      : kind = 'p',
        x = 0,
        y = 0,
        rx = 0,
        ry = 0,
        rot = 0,
        w = 0;
  const GlyphPart.circle(this.x, this.y, double r, {this.tone = 'm'})
      : kind = 'e',
        d = null,
        hole = false,
        rx = r,
        ry = r,
        rot = 0,
        w = 0;
  const GlyphPart.ellipse(this.x, this.y, this.rx, this.ry, this.rot, {this.tone = 'm'})
      : kind = 'e',
        d = null,
        hole = false,
        w = 0;
  const GlyphPart.line(String this.d, this.w, {this.tone = 'm'})
      : kind = 'l',
        hole = false,
        x = 0,
        y = 0,
        rx = 0,
        ry = 0,
        rot = 0;
}

class _GlyphPainter extends CustomPainter {
  final List<GlyphPart> parts;
  final Color color, accent;
  _GlyphPainter(this.parts, this.color, this.accent);

  static final _paths = <String, Path>{};

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 24);
    for (final p in parts) {
      final c = p.tone == 'a' ? accent : (p.tone == 's' ? color.withValues(alpha: color.a * 0.6) : color);
      final paint = Paint()
        ..color = c
        ..isAntiAlias = true;
      switch (p.kind) {
        case 'p':
          final path = _paths.putIfAbsent(p.d!, () => parseSvgPath(p.d!));
          path.fillType = p.hole ? PathFillType.evenOdd : PathFillType.nonZero;
          canvas.drawPath(path, paint);
        case 'e':
          canvas.save();
          canvas.translate(p.x, p.y);
          if (p.rot != 0) canvas.rotate(p.rot * math.pi / 180);
          canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: p.rx * 2, height: p.ry * 2), paint);
          canvas.restore();
        default:
          canvas.drawPath(
            _paths.putIfAbsent(p.d!, () => parseSvgPath(p.d!)),
            paint
              ..style = PaintingStyle.stroke
              ..strokeWidth = p.w
              ..strokeCap = StrokeCap.round
              ..strokeJoin = StrokeJoin.round,
          );
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_GlyphPainter old) => old.parts != parts || old.color != color || old.accent != accent;
}

final _token = RegExp(r'[MmLlHhVvCcSsQqTtAaZz]|[-+]?(?:\d*\.\d+|\d+\.?\d*)(?:[eE][-+]?\d+)?');

/// SVG path data (M L H V C S Q T A Z, absolute and relative) as a Flutter [Path].
Path parseSvgPath(String d) {
  final t = [for (final m in _token.allMatches(d)) m.group(0)!];
  final path = Path();
  var i = 0;
  var cmd = 'M';
  double x = 0, y = 0, sx = 0, sy = 0, lcx = 0, lcy = 0;
  var last = '';
  bool isCmd(String s) => s.length == 1 && RegExp('[A-Za-z]').hasMatch(s);
  double n() => double.parse(t[i++]);
  while (i < t.length) {
    if (isCmd(t[i])) {
      cmd = t[i++];
    } else if (cmd == 'M') {
      cmd = 'L';
    } else if (cmd == 'm') {
      cmd = 'l';
    }
    final rel = cmd != cmd.toUpperCase();
    final ox = rel ? x : 0.0, oy = rel ? y : 0.0;
    switch (cmd.toUpperCase()) {
      case 'M':
        x = ox + n();
        y = oy + n();
        path.moveTo(x, y);
        sx = x;
        sy = y;
      case 'L':
        x = ox + n();
        y = oy + n();
        path.lineTo(x, y);
      case 'H':
        x = ox + n();
        path.lineTo(x, y);
      case 'V':
        y = (rel ? y : 0.0) + n();
        path.lineTo(x, y);
      case 'C':
        final x1 = ox + n(), y1 = oy + n(), x2 = ox + n(), y2 = oy + n();
        x = ox + n();
        y = oy + n();
        path.cubicTo(x1, y1, x2, y2, x, y);
        lcx = x2;
        lcy = y2;
      case 'S':
        final r = 'CS'.contains(last.toUpperCase());
        final x1 = r ? 2 * x - lcx : x, y1 = r ? 2 * y - lcy : y;
        final x2 = ox + n(), y2 = oy + n();
        x = ox + n();
        y = oy + n();
        path.cubicTo(x1, y1, x2, y2, x, y);
        lcx = x2;
        lcy = y2;
      case 'Q':
        lcx = ox + n();
        lcy = oy + n();
        x = ox + n();
        y = oy + n();
        path.quadraticBezierTo(lcx, lcy, x, y);
      case 'T':
        final r = 'QT'.contains(last.toUpperCase());
        lcx = r ? 2 * x - lcx : x;
        lcy = r ? 2 * y - lcy : y;
        x = ox + n();
        y = oy + n();
        path.quadraticBezierTo(lcx, lcy, x, y);
      case 'A':
        final arx = n(), ary = n(), rotation = n(), large = n() != 0, sweep = n() != 0;
        x = ox + n();
        y = oy + n();
        path.arcToPoint(Offset(x, y), radius: Radius.elliptical(arx, ary), rotation: rotation, largeArc: large, clockwise: sweep);
      case 'Z':
        path.close();
        x = sx;
        y = sy;
    }
    last = cmd;
  }
  return path;
}
