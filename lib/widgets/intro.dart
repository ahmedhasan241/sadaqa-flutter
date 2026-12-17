import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:material_ui/material_ui.dart';
import '../theme.dart';
import 'feature_glyph.dart';

/// v1.62.3 welcome «فجر الغرس» (~2.6 s, the same on the website): a night sky with twinkling stars and a crescent
/// turns to dawn behind a mosque on the horizon, while the mark of «غَرْس» plants itself: the clay soil, the stem
/// growing up, the two leaves and the bud opening, then the arch rising round it. A light ring spreads, the name,
/// tagline and verse rise, and it all fades away. A tap skips it; with reduced motion it is a quick fade.
class IntroOverlay extends StatefulWidget {
  final Widget child;
  const IntroOverlay({super.key, required this.child});
  @override
  State<IntroOverlay> createState() => _IntroOverlayState();
}

class _IntroOverlayState extends State<IntroOverlay> with TickerProviderStateMixin {
  late final AnimationController main = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600));
  late final AnimationController loop = AnimationController(vsync: this, duration: const Duration(milliseconds: 6000))..repeat();
  bool done = false;
  Timer? _safety;

  void _finish() {
    _safety?.cancel();
    if (mounted && !done) setState(() => done = true);
  }

  @override
  void initState() {
    super.initState();
    main.forward().whenComplete(_finish);
    // Safety net: never leave the app covered.
    _safety = Timer(const Duration(milliseconds: 4200), _finish);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Reduced motion: show the finished scene briefly, then fade.
    if (MediaQuery.of(context).disableAnimations && main.value < 0.8) {
      main.value = 0.8;
      main.forward().whenComplete(_finish);
    }
  }

  @override
  void dispose() {
    _safety?.cancel();
    main.dispose();
    loop.dispose();
    super.dispose();
  }

  static double _seg(double t, double a, double b, [Curve c = Curves.easeOutCubic]) => c.transform(((t - a) / (b - a)).clamp(0.0, 1.0));

  @override
  Widget build(BuildContext context) {
    if (done) return widget.child;
    final reduced = MediaQuery.of(context).disableAnimations;
    return Stack(children: [
      widget.child,
      Positioned.fill(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _finish,
          child: Semantics(
            label: 'غَرْس، ازرع اليوم ما تحصده غدًا',
            child: AnimatedBuilder(
              animation: Listenable.merge([main, loop]),
              builder: (context, _) {
                final t = main.value;
                final s = reduced ? 1.0 : t;
                final out = 1 - _seg(t, 0.86, 1.0, Curves.easeInQuad);
                final dawn = _seg(s, 0.05, 0.6, Curves.easeInOut);
                final horizon = _seg(s, 0, 0.35);
                final ring = _seg(s, 0.56, 0.8);
                final name = _seg(s, 0.56, 0.72);
                final verse = _seg(s, 0.64, 0.8);
                final w = MediaQuery.of(context).size.width;
                return Opacity(
                  opacity: out,
                  child: Transform.scale(
                    scale: 1 + (1 - out) * 0.05,
                    child: Stack(fit: StackFit.expand, children: [
                      CustomPaint(painter: _SkyPainter(dawn: dawn, twinkle: reduced ? 0 : loop.value)),
                      // The mosque on the horizon, rising with the dawn.
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: -24 + 24 * horizon,
                        child: Opacity(
                          opacity: 0.16 * horizon,
                          child: Center(child: FeatureGlyph('mosque', size: math.min(w, 520) * 0.5, color: Colors.white, accent: const Color(0xFFF7EBDD))),
                        ),
                      ),
                      Center(
                        child: Column(mainAxisSize: MainAxisSize.min, children: [
                          SizedBox(
                            width: 230,
                            height: 230,
                            child: Stack(alignment: Alignment.center, children: [
                              // Rays turning slowly behind the mark once it has grown.
                              Opacity(
                                opacity: 0.55 * _seg(s, 0.5, 0.7),
                                child: Transform.rotate(angle: reduced ? 0 : loop.value * math.pi * 2 / 3, child: CustomPaint(size: const Size(230, 230), painter: _RaysPainter())),
                              ),
                              // A ring of light spreading when the arch closes.
                              if (ring > 0 && ring < 1)
                                Container(
                                  width: 130 + 100 * ring,
                                  height: 130 + 100 * ring,
                                  decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: const Color(0xFFF7EBDD).withValues(alpha: 0.5 * (1 - ring)), width: 2)),
                                ),
                              CustomPaint(size: const Size(190, 190), painter: _MarkPainter(s)),
                            ]),
                          ),
                          const SizedBox(height: 6),
                          Opacity(
                            opacity: name,
                            child: Transform.translate(
                              offset: Offset(0, 14 * (1 - name)),
                              child: Column(children: [
                                const Text('غَرْس', style: TextStyle(fontFamily: F.serif, fontWeight: FontWeight.w700, fontSize: 40, height: 1.5, color: Color(0xFFF7EBDD))),
                                Text('ازرع اليوم ما تحصده غدًا', style: TextStyle(color: C.onPrimaryMuted, fontSize: 15, fontWeight: FontWeight.w600)),
                              ]),
                            ),
                          ),
                          Opacity(
                            opacity: verse,
                            child: Transform.translate(
                              offset: Offset(0, 10 * (1 - verse)),
                              child: Column(children: [
                                Container(width: 48 * verse, height: 2, margin: const EdgeInsets.symmetric(vertical: 14), decoration: BoxDecoration(color: const Color(0xFFE8956A), borderRadius: BorderRadius.circular(1))),
                                const Padding(
                                  padding: EdgeInsets.symmetric(horizontal: 32),
                                  child: Text(
                                    '﴿وَمَا تُقَدِّمُوا لِأَنفُسِكُم مِّنْ خَيْرٍ تَجِدُوهُ عِندَ اللَّهِ﴾',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(fontFamily: F.quran, fontSize: 18, color: Color(0xFFF7EBDD), height: 2),
                                  ),
                                ),
                                Text('البقرة: ١١٠', style: TextStyle(color: C.onPrimaryMuted.withValues(alpha: 0.75), fontSize: 11.5)),
                              ]),
                            ),
                          ),
                        ]),
                      ),
                    ]),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    ]);
  }
}

/// The night-to-dawn sky: a deep olive night, a warm clay glow rising at the horizon, twinkling stars that fade as the
/// light comes, and a crescent.
class _SkyPainter extends CustomPainter {
  final double dawn, twinkle;
  _SkyPainter({required this.dawn, required this.twinkle});

  static final _moon = parseSvgPath('M58 12 A38 38 0 1 0 88 66 A30 30 0 1 1 58 12 Z');
  /// (x, y as a share of the screen, radius, twinkle phase); the website uses the same list.
  static const _stars = [
    (0, 0.571, 0.98, 0.21),
    (0.729, 0.33, 1.03, 0.75),
    (0.755, 0.337, 1.49, 0.64),
    (0.817, 0.15, 1.09, 0.71),
    (0.698, 0.033, 1.49, 0.47),
    (0.922, 0.501, 0.76, 0.51),
    (0.923, 0.427, 1.44, 0.58),
    (0.912, 0.563, 1.08, 0.34),
    (0.837, 0.206, 0.8, 0.3),
    (0.428, 0.183, 1.82, 0.56),
    (0.729, 0.544, 0.68, 0.27),
    (0.561, 0.315, 1.15, 0.19),
    (0.909, 0.034, 1.08, 0.34),
    (0.664, 0.573, 1.27, 0.17),
    (0.406, 0.176, 1.07, 0.42),
    (0.333, 0.33, 1.4, 0.23),
    (0.906, 0.284, 1.72, 0.64),
    (0.634, 0.32, 1.26, 0.69),
    (0.94, 0.246, 1.52, 0.25),
    (0.587, 0.217, 1.03, 0.39),
    (0.795, 0.544, 0.74, 0.82),
    (0.078, 0.252, 0.8, 0.08),
    (0.996, 0.136, 1.42, 0.14),
    (0.457, 0.368, 0.78, 0.92),
    (0.885, 0.552, 1.75, 0.91),
    (0.761, 0.171, 0.61, 0.25),
    (0.076, 0.001, 1.4, 0.23),
    (0.741, 0.303, 1.49, 0.24),
    (0.882, 0.146, 1.09, 0.89),
    (0.118, 0.303, 0.6, 0.91),
    (0.637, 0.572, 0.63, 0.9),
    (0.188, 0.601, 1.33, 0.68),
    (0.266, 0.138, 0.87, 0.56),
    (0.052, 0.477, 1.51, 0.71),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final top = Color.lerp(const Color(0xFF141B0B), const Color(0xFF2B3916), dawn)!;
    final mid = Color.lerp(const Color(0xFF24310F), const Color(0xFF465A20), dawn)!;
    final low = Color.lerp(const Color(0xFF34451A), const Color(0xFF5A6B2C), dawn)!;
    canvas.drawRect(rect, Paint()..shader = ui.Gradient.linear(Offset.zero, Offset(0, size.height), [top, mid, low], [0, 0.6, 1]));
    // Dawn glow at the horizon.
    final c = Offset(size.width / 2, size.height * 1.02);
    canvas.drawCircle(
      c,
      size.height * 0.55,
      Paint()..shader = ui.Gradient.radial(c, size.height * 0.55, [const Color(0xFFE8956A).withValues(alpha: 0.42 * dawn), const Color(0xFFE8956A).withValues(alpha: 0)]),
    );
    // Stars.
    final star = Paint()..color = const Color(0xFFF7EBDD);
    for (final (x, y, r, ph) in _stars) {
      final tw = 0.55 + 0.45 * math.sin((twinkle + ph) * math.pi * 2 * 2);
      star.color = const Color(0xFFF7EBDD).withValues(alpha: (0.85 * tw * (1 - 0.6 * dawn)).clamp(0, 1));
      canvas.drawCircle(Offset(x * size.width, y * size.height), r, star);
    }
    // Crescent, top left (the start of an Arabic line); the website's crescent path, 44 px.
    canvas.save();
    canvas.translate(size.width * 0.18 - 26, size.height * 0.12 - 22);
    canvas.scale(0.44);
    canvas.drawPath(_moon, Paint()..color = const Color(0xFFF7EBDD).withValues(alpha: 0.9 - 0.35 * dawn));
    canvas.restore();
  }

  @override
  bool shouldRepaint(_SkyPainter old) => old.dawn != dawn || old.twinkle != twinkle;
}

/// Soft rays of light behind the mark.
class _RaysPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2;
    final glow = Paint()..shader = ui.Gradient.radial(c, r, [const Color(0x55F7EBDD), const Color(0x00F7EBDD)]);
    canvas.drawCircle(c, r, glow);
    final ray = Paint()..shader = ui.Gradient.radial(c, r, [const Color(0x40F7EBDD), const Color(0x00F7EBDD)]);
    for (var i = 0; i < 12; i++) {
      final a = i * math.pi / 6;
      final p = Path()
        ..moveTo(c.dx, c.dy)
        ..lineTo(c.dx + math.cos(a - 0.07) * r, c.dy + math.sin(a - 0.07) * r)
        ..lineTo(c.dx + math.cos(a + 0.07) * r, c.dy + math.sin(a + 0.07) * r)
        ..close();
      canvas.drawPath(p, ray);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

/// The mark of «غَرْس» (the paths of the website's LOGO_PATHS, 120 × 120) planting itself as [t] runs.
class _MarkPainter extends CustomPainter {
  final double t;
  _MarkPainter(this.t);

  static final arch = parseSvgPath('M35 92 L35 59 Q35 39 60 28 Q85 39 85 59 L85 92');
  static final ground = parseSvgPath('M43 92 L77 92');
  static final stem = parseSvgPath('M60 90 C60 80 60 72 60 61');
  static final leafRight = parseSvgPath('M60 70 C62 58.5 70 51.5 78 50.5 C77.5 61 70 69 60 70 Z');
  static final leafLeft = parseSvgPath('M60 77 C58 67.5 50.5 62 42 61.5 C43 71 50.5 77.5 60 77 Z');
  static final bud = parseSvgPath('M60 62 C58 56 60 50.5 65.5 47.5 C66.5 54 64.5 59 60 62 Z');
  static final veinRight = parseSvgPath('M61 69 Q69 61 76 52');
  static final veinLeft = parseSvgPath('M59 76 Q51.5 70 44 62.5');

  static double _seg(double t, double a, double b, [Curve c = Curves.easeOutCubic]) => _IntroOverlayState._seg(t, a, b, c);

  void _pop(Canvas canvas, double k, Offset pivot, void Function() draw) {
    if (k <= 0) return;
    canvas.save();
    canvas.translate(pivot.dx, pivot.dy);
    canvas.scale(k);
    canvas.translate(-pivot.dx, -pivot.dy);
    draw();
    canvas.restore();
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 120);
    // Centre the mark's own box (x 32..88, y 25..95) in the square.
    canvas.translate(0, -1);
    const cream = Color(0xFFF7EBDD), clay = Color(0xFFE8956A);
    final sprout = Paint()..shader = ui.Gradient.linear(const Offset(40, 45), const Offset(80, 85), [const Color(0xFFFBF3E8), const Color(0xFFEBDCC8)]);
    Paint stroke(Color c, double w) => Paint()
      ..color = c
      ..style = PaintingStyle.stroke
      ..strokeWidth = w
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    // 1. The soil, drawn out from the middle.
    final g = _seg(t, 0.08, 0.22);
    if (g > 0) {
      canvas.save();
      canvas.translate(60, 0);
      canvas.scale(g, 1);
      canvas.translate(-60, 0);
      canvas.drawPath(ground, stroke(clay, 4.6));
      canvas.restore();
    }
    // 2. The stem grows up.
    final st = _seg(t, 0.18, 0.36);
    if (st > 0) {
      canvas.save();
      canvas.clipRect(Rect.fromLTRB(0, 92 - 31 * st, 120, 120));
      canvas.drawPath(stem, stroke(const Color(0xFFEBDCC8), 4));
      canvas.restore();
    }
    // 3. The leaves and the bud open.
    final veins = stroke(const Color(0x8C4A5D23), 1.1);
    _pop(canvas, _seg(t, 0.28, 0.44, Curves.easeOutBack), const Offset(60, 77), () {
      canvas.drawPath(leafLeft, sprout);
      canvas.drawPath(veinLeft, veins);
    });
    _pop(canvas, _seg(t, 0.33, 0.49, Curves.easeOutBack), const Offset(60, 70), () {
      canvas.drawPath(leafRight, sprout);
      canvas.drawPath(veinRight, veins);
    });
    _pop(canvas, _seg(t, 0.4, 0.54, Curves.elasticOut), const Offset(60, 62), () => canvas.drawPath(bud, sprout));
    // 4. The arch rises round it, both sides meeting at the top.
    final a = _seg(t, 0.4, 0.62, Curves.easeInOutCubic);
    if (a > 0) {
      canvas.save();
      canvas.clipRect(Rect.fromLTRB(0, 95 - 70 * a, 120, 120));
      canvas.drawPath(arch, stroke(cream, 4.6));
      canvas.restore();
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_MarkPainter old) => old.t != t;
}
