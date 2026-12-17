import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import 'feature_glyph_data.dart';
import 'feature_picture_data.dart';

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

/// v1.62.6 «صور تفاعلية»: the feature as a small full-colour picture (a scene with its own sky or backdrop, light
/// and shadow), drawn by tool/feature_pictures.mjs into assets/pictures; tiles and icon squares show these instead
/// of icons, rounded like the old squares. The flat shapes stay for banners, wallpapers and the welcome.
///
/// It answers a touch: it leans toward the finger and sinks a little, a gleam of light crosses it, and it springs
/// back when let go. Nothing runs until it is touched. [pulse] (a tile's press, 0 → 1) plays the gleam and a small
/// hop for a touch anywhere on the tile. [dimmed] greys it out for a feature that is switched off.
class FeaturePicture extends StatefulWidget {
  final String name;
  final double size;
  final Animation<double>? pulse;
  final bool dimmed;
  const FeaturePicture(this.name, {super.key, required this.size, this.pulse, this.dimmed = false});

  static bool has(String? name) => name != null && featurePictures.contains(name);

  @override
  State<FeaturePicture> createState() => _FeaturePictureState();
}

class _FeaturePictureState extends State<FeaturePicture> with TickerProviderStateMixin {
  // Made on the first touch: most pictures on a screen are never touched.
  AnimationController? _press, _gleam;
  Offset _lean = Offset.zero; // where the finger is, −1 … 1 on each axis

  static const _grey = ColorFilter.matrix([
    0.2126, 0.7152, 0.0722, 0, 0, //
    0.2126, 0.7152, 0.0722, 0, 0,
    0.2126, 0.7152, 0.0722, 0, 0,
    0, 0, 0, 0.55, 0,
  ]);

  @override
  void dispose() {
    _press?.dispose();
    _gleam?.dispose();
    super.dispose();
  }

  bool get _still => MediaQuery.disableAnimationsOf(context);

  void _aim(Offset local) {
    final half = widget.size / 2;
    _lean = Offset(((local.dx - half) / half).clamp(-1.0, 1.0), ((local.dy - half) / half).clamp(-1.0, 1.0));
  }

  void _down(PointerDownEvent e) {
    if (_still) return;
    _aim(e.localPosition);
    (_press ??= AnimationController(vsync: this, duration: const Duration(milliseconds: 140))..addListener(_tick)).forward();
    if (widget.pulse == null) (_gleam ??= AnimationController(vsync: this, duration: const Duration(milliseconds: 700))..addListener(_tick)).forward(from: 0);
  }

  void _move(PointerMoveEvent e) {
    if (_press == null || _press!.value == 0) return;
    setState(() => _aim(e.localPosition));
  }

  void _up(PointerEvent _) => _press?.animateBack(0, duration: const Duration(milliseconds: 650), curve: Curves.elasticOut);

  void _tick() => setState(() {});

  @override
  Widget build(BuildContext context) {
    final size = widget.size;
    final radius = BorderRadius.circular(size * 0.34);
    // Decoded at the size it is shown, not the file's 192 px.
    final px = (size * MediaQuery.devicePixelRatioOf(context)).round().clamp(32, 192);
    Widget picture = Image.asset('assets/pictures/${widget.name}.webp', width: size, height: size, fit: BoxFit.cover, cacheWidth: px, filterQuality: FilterQuality.medium, gaplessPlayback: true);
    if (widget.dimmed) picture = ColorFiltered(colorFilter: _grey, child: picture);
    final gleam = widget.pulse ?? _gleam;
    final card = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(borderRadius: radius, boxShadow: widget.dimmed ? null : const [BoxShadow(color: Color(0x261D1608), blurRadius: 10, offset: Offset(0, 4))]),
      child: ClipRRect(
        borderRadius: radius,
        child: gleam == null
            ? picture
            : Stack(fit: StackFit.expand, children: [
                picture,
                IgnorePointer(child: AnimatedBuilder(animation: gleam, builder: (_, _) => _Gleam(gleam.value))),
              ]),
      ),
    );
    final pulse = widget.pulse;
    return ExcludeSemantics(
      child: Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: _down,
        onPointerMove: _move,
        onPointerUp: _up,
        onPointerCancel: _up,
        child: AnimatedBuilder(
          animation: Listenable.merge([?pulse]),
          builder: (_, child) {
            final p = _press?.value ?? 0; // overshoots below 0 on the way back: a little pop
            // A tile's press: a short hop up and back.
            final t = pulse?.value ?? 0;
            final hop = t == 0 || t == 1 ? 0.0 : -math.sin(t * math.pi) * size * 0.08;
            final m = Matrix4.identity()
              ..setEntry(3, 2, 0.0018)
              ..translateByDouble(0, hop, 0, 1)
              // The finger's side sinks away from the eye.
              ..rotateX(_lean.dy * 0.32 * p)
              ..rotateY(-_lean.dx * 0.32 * p)
              ..scaleByDouble(1 - 0.07 * p, 1 - 0.07 * p, 1, 1);
            return Transform(alignment: Alignment.center, transform: m, child: child);
          },
          child: card,
        ),
      ),
    );
  }
}

/// A band of light crossing the picture from the top corner to the bottom one as [t] goes 0 → 1.
class _Gleam extends StatelessWidget {
  final double t;
  const _Gleam(this.t);

  @override
  Widget build(BuildContext context) {
    if (t <= 0 || t >= 1) return const SizedBox.expand();
    final at = -0.25 + Curves.easeOut.transform(t) * 1.5;
    double s(double v) => v.clamp(0.0, 1.0);
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
          colors: const [Color(0x00FFFFFF), Color(0x99FFFFFF), Color(0x00FFFFFF)],
          stops: [s(at - 0.16), s(at), s(at + 0.16)],
        ),
      ),
    );
  }
}

/// The shape for a tile: by its name for the main features (as the website does), else by its icon; null keeps the icon.
String? glyphFor({String? label, IconData? icon}) {
  String? byName;
  if (label != null) {
    final l = label.replaceAll(RegExp('[\u064B-\u0652\u0670\u0640]'), '').trim();
    // A live count after the name («صلواتي ٣/٥») does not change which feature it is.
    byName = glyphLabels[l] ?? glyphLabels[l.replaceFirst(RegExp(r'\s*[0-9\u0660-\u0669]+\s*/\s*[0-9\u0660-\u0669]+$'), '')];
  }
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
