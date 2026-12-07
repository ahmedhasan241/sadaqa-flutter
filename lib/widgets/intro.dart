import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import '../theme.dart';

/// Welcome screen (~2.3 s, like the RN Intro): the logo springs in inside a slowly turning
/// eight-pointed star with a soft glow, a mosque skyline rises, the name and a verse fade up with
/// loading dots, then everything fades away. With reduced motion it is a quick fade.
class IntroOverlay extends StatefulWidget {
  final Widget child;
  const IntroOverlay({super.key, required this.child});
  @override
  State<IntroOverlay> createState() => _IntroOverlayState();
}

class _IntroOverlayState extends State<IntroOverlay> with TickerProviderStateMixin {
  late final AnimationController main = AnimationController(vsync: this, duration: const Duration(milliseconds: 2300));
  late final AnimationController loop = AnimationController(vsync: this, duration: const Duration(milliseconds: 9000))..repeat();
  bool done = false;

  @override
  void initState() {
    super.initState();
    main.forward().whenComplete(() => mounted ? setState(() => done = true) : null);
    // Safety net: never leave the app covered.
    Future.delayed(const Duration(milliseconds: 3800), () => mounted ? setState(() => done = true) : null);
  }

  @override
  void dispose() {
    main.dispose();
    loop.dispose();
    super.dispose();
  }

  double _seg(double t, double a, double b, [Curve c = Curves.easeOutCubic]) => c.transform(((t - a) / (b - a)).clamp(0.0, 1.0));

  @override
  Widget build(BuildContext context) {
    if (done) return widget.child;
    final reduced = MediaQuery.of(context).disableAnimations;
    return Stack(children: [
      widget.child,
      Positioned.fill(
        child: IgnorePointer(
          child: AnimatedBuilder(
            animation: Listenable.merge([main, loop]),
            builder: (_, _) {
              final t = reduced ? 1.0 : main.value;
              final enter = _seg(t, 0, 0.38, Curves.elasticOut);
              final sky = _seg(t, 0, 0.4);
              final words = _seg(t, 0.38, 0.58);
              final out = 1 - _seg(main.value, 0.82, 1.0, Curves.easeInQuad);
              final glow = 0.5 + 0.5 * math.sin(loop.value * math.pi * 2 * 5);
              return Opacity(
                opacity: out,
                child: Transform.scale(
                  scale: 1 + (1 - out) * 0.04,
                  child: Container(
                    decoration: const BoxDecoration(gradient: LinearGradient(colors: G.primary, begin: Alignment.topCenter, end: Alignment.bottomCenter)),
                    child: Stack(alignment: Alignment.center, children: [
                      // Mosque skyline rising from the bottom.
                      Positioned(
                        bottom: -60 + sky * 60,
                        left: 0,
                        right: 0,
                        child: Opacity(opacity: 0.12 * sky, child: const Icon(Icons.mosque_rounded, size: 320, color: Colors.white)),
                      ),
                      Column(mainAxisSize: MainAxisSize.min, children: [
                        SizedBox(
                          width: 200,
                          height: 200,
                          child: Stack(alignment: Alignment.center, children: [
                            Container(
                              width: 170,
                              height: 170,
                              decoration: BoxDecoration(shape: BoxShape.circle, boxShadow: [BoxShadow(color: C.gold.withValues(alpha: 0.25 + 0.25 * glow), blurRadius: 40, spreadRadius: 6)]),
                            ),
                            Transform.rotate(angle: loop.value * math.pi * 2, child: CustomPaint(size: const Size(184, 184), painter: _StarPainter())),
                            Transform.scale(
                              scale: 0.6 + 0.4 * enter,
                              child: Opacity(
                                opacity: enter.clamp(0, 1),
                                child: ClipRRect(borderRadius: BorderRadius.circular(26), child: Image.asset('assets/images/logo.png', width: 104, height: 104, fit: BoxFit.cover)),
                              ),
                            ),
                          ]),
                        ),
                        const SizedBox(height: 18),
                        Opacity(
                          opacity: words,
                          child: Transform.translate(
                            offset: Offset(0, 14 * (1 - words)),
                            child: Column(children: [
                              const Text('غَرْس', style: TextStyle(fontFamily: F.serif, fontWeight: FontWeight.w700, fontSize: 36, color: Colors.white)),
                              Text('ازرع اليوم ما تحصده غدًا', style: TextStyle(color: C.gold, fontSize: 15, fontWeight: FontWeight.w600)),
                              Container(width: 60, height: 2, margin: const EdgeInsets.symmetric(vertical: 12), color: C.gold.withValues(alpha: 0.6)),
                              const Padding(
                                padding: EdgeInsets.symmetric(horizontal: 32),
                                child: Text('﴿وَمَا تُقَدِّمُوا لِأَنفُسِكُم مِّنْ خَيْرٍ تَجِدُوهُ عِندَ اللَّهِ﴾', textAlign: TextAlign.center, style: TextStyle(fontFamily: F.quran, fontSize: 18, color: C.onPrimaryMuted, height: 2)),
                              ),
                              const SizedBox(height: 14),
                              Row(mainAxisSize: MainAxisSize.min, children: [
                                for (var i = 0; i < 3; i++)
                                  Container(
                                    width: 8,
                                    height: 8,
                                    margin: const EdgeInsets.symmetric(horizontal: 4),
                                    decoration: BoxDecoration(shape: BoxShape.circle, color: C.gold.withValues(alpha: 0.3 + 0.7 * (0.5 + 0.5 * math.sin((loop.value * 40 - i * 0.9))))),
                                  ),
                              ]),
                            ]),
                          ),
                        ),
                      ]),
                    ]),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    ]);
  }
}

/// Eight-pointed star outline (two overlapping squares), in brass.
class _StarPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2;
    final p = Paint()
      ..color = C.gold
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    for (final rot in [0.0, math.pi / 4]) {
      final path = Path();
      for (var i = 0; i < 4; i++) {
        final a = rot + i * math.pi / 2;
        final pt = c + Offset(math.cos(a), math.sin(a)) * r;
        i == 0 ? path.moveTo(pt.dx, pt.dy) : path.lineTo(pt.dx, pt.dy);
      }
      path.close();
      canvas.drawPath(path, p);
    }
    canvas.drawCircle(c, r * 0.62, p..color = C.gold.withValues(alpha: 0.4));
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}
