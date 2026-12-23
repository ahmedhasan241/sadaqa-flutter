import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'feature_glyph.dart';

/// Content gently fades and rises into place; [index] staggers items in a list
/// (same timing as the RN app: 280 ms, 45 ms per item, capped at 8 items).
class FadeIn extends StatefulWidget {
  final Widget child;
  final int index;
  /// Stagger in even when built long after the screen opened (e.g. tiles unfolded by «عرض المزيد»).
  final bool always;
  const FadeIn({super.key, required this.child, this.index = 0, this.always = false});
  @override
  State<FadeIn> createState() => _FadeInState();
}

/// When each screen first showed content, so items built later (scrolled into view) skip the
/// stagger delay and appear with a quick, light fade instead of lagging behind the finger.
final _routeOpened = Expando<DateTime>();

class _FadeInState extends State<FadeIn> with SingleTickerProviderStateMixin {
  late final AnimationController c = AnimationController(vsync: this, duration: const Duration(milliseconds: 520));
  late final Animation<double> a = CurvedAnimation(parent: c, curve: Curves.easeOutQuart);
  late final Animation<double> fade = CurvedAnimation(parent: c, curve: const Interval(0, 0.55));
  bool started = false, tardy = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (started) return;
    started = true;
    final route = ModalRoute.of(context);
    final now = DateTime.now();
    if (route != null) {
      final opened = _routeOpened[route] ??= now;
      tardy = !widget.always && now.difference(opened).inMilliseconds > 900;
    }
    // v1.57: a page that is still sliding in already moves as one piece, so its items show at once
    // instead of animating each on top of it (the doubled work made the transition stutter).
    // Content that arrives after the transition (loaded data, a tab) still staggers in.
    if (!widget.always && route?.animation?.status == AnimationStatus.forward) {
      c.value = 1;
      return;
    }
    if (tardy) {
      c.duration = const Duration(milliseconds: 260);
      c.forward();
    } else {
      Future.delayed(Duration(milliseconds: math.min(widget.index, 8) * 55), () => mounted ? c.forward() : null);
    }
  }

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.of(context).disableAnimations) return widget.child;
    // FadeTransition changes the layer's opacity without rebuilding, and draws nothing extra once opaque.
    return FadeTransition(
      opacity: fade,
      child: AnimatedBuilder(
        animation: a,
        // A rise only (v1.57 dropped the scale, which redrew each item's text on every frame).
        builder: (_, child) => Transform.translate(offset: Offset(0, (tardy ? 8 : 18) * (1 - a.value)), child: child),
        child: widget.child,
      ),
    );
  }
}

/// Shrinks a little while pressed and springs back, with a light haptic tick.
class PressScale extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double scale;
  final bool haptic;
  const PressScale({super.key, required this.child, this.onTap, this.onLongPress, this.scale = 0.97, this.haptic = false});
  @override
  State<PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<PressScale> {
  bool down = false;

  /// The finger lifts after the tap has already closed this screen (it opened another): the
  /// reports showed «Null check» from setState on a widget no longer there.
  void _press(bool v) {
    if (mounted && down != v) setState(() => down = v);
  }

  @override
  Widget build(BuildContext context) {
    final scaled = AnimatedScale(
      scale: down ? widget.scale : 1,
      duration: Duration(milliseconds: down ? 90 : 220),
      curve: down ? Curves.easeOut : Curves.easeOutBack,
      child: widget.child,
    );
    // Visual only: the child (e.g. an InkWell) keeps handling the tap itself.
    if (widget.onTap == null && widget.onLongPress == null) {
      return Listener(
        onPointerDown: (_) => _press(true),
        onPointerUp: (_) => _press(false),
        onPointerCancel: (_) => _press(false),
        child: scaled,
      );
    }
    return GestureDetector(
      onTapDown: (_) => _press(true),
      onTapUp: (_) => _press(false),
      onTapCancel: () => _press(false),
      onTap: () {
        if (widget.haptic) HapticFeedback.selectionClick();
        widget.onTap?.call();
      },
      onLongPress: widget.onLongPress,
      child: scaled,
    );
  }
}

/// Repeating leaves, the «غَرْس» signature pattern (banners, share cards). Kept under its old
/// name so every banner picks it up; solid strokes only (no gradient shaders).
class StarPattern extends CustomPainter {
  final Color color;
  final double step, radius;
  StarPattern(this.color, {this.step = 46, this.radius = 13});
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1
      ..strokeCap = StrokeCap.round;
    final len = radius * 1.7, w = len * 0.34, h = len / 2;
    final leaf = Path()
      ..moveTo(0, -h)
      ..quadraticBezierTo(w, 0, 0, h)
      ..quadraticBezierTo(-w, 0, 0, -h)
      ..close()
      ..moveTo(0, -h * 0.78)
      ..lineTo(0, h * 0.82);
    var row = 0;
    for (var y = 0.0; y < size.height + step; y += step, row++) {
      var col = 0;
      for (var x = row.isOdd ? step / 2 : 0.0; x < size.width + step; x += step, col++) {
        canvas.save();
        canvas.translate(x, y);
        canvas.rotate((col + row).isEven ? math.pi * 0.2 : -math.pi * 0.22);
        canvas.drawPath(leaf, p);
        canvas.restore();
      }
    }
  }

  @override
  bool shouldRepaint(covariant StarPattern old) => old.color != color;
}

/// Counts up to [value] when it first appears (stats, points, streaks).
class CountUp extends StatelessWidget {
  final int value;
  final TextStyle style;
  final String Function(int) format;
  const CountUp(this.value, {super.key, required this.style, required this.format});
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: value.toDouble()),
        duration: const Duration(milliseconds: 700),
        curve: Curves.easeOutCubic,
        builder: (_, v, _) => Text(format(v.round()), style: style),
      );
}

/// A repeating 0→1→0 animation handed to [builder] (still when animations are off).
class Loop extends StatefulWidget {
  final Duration period;
  final Duration delay;
  final bool reverse;
  final bool active;
  final Widget? child;
  final Widget Function(BuildContext, double, Widget?) builder;
  const Loop({super.key, required this.builder, this.child, this.period = const Duration(milliseconds: 2400), this.delay = Duration.zero, this.reverse = true, this.active = true});
  @override
  State<Loop> createState() => _LoopState();
}

class _LoopState extends State<Loop> with SingleTickerProviderStateMixin {
  late final AnimationController c = AnimationController(vsync: this, duration: widget.reverse ? widget.period ~/ 2 : widget.period);
  Timer? _t;

  @override
  void initState() {
    super.initState();
    _t = Timer(widget.delay, _start);
  }

  void _start() {
    if (!mounted || !widget.active) return;
    if (MediaQuery.maybeOf(context)?.disableAnimations ?? false) return;
    c.repeat(reverse: widget.reverse);
  }

  @override
  void didUpdateWidget(covariant Loop old) {
    super.didUpdateWidget(old);
    if (old.active != widget.active) {
      if (widget.active) {
        _start();
      } else {
        c.stop();
        c.value = 0;
      }
    }
  }

  @override
  void dispose() {
    _t?.cancel();
    c.dispose();
    super.dispose();
  }

  // v1.55: its own layer, so a bobbing icon repaints only itself and not the card or list around it.
  @override
  Widget build(BuildContext context) => RepaintBoundary(
        child: AnimatedBuilder(
          animation: c,
          child: widget.child,
          builder: (ctx, child) => widget.builder(ctx, widget.reverse ? Curves.easeInOutSine.transform(c.value) : c.value, child),
        ),
      );
}

/// Bobs gently up and down, like something floating.
class Float extends StatelessWidget {
  final Widget child;
  final double distance;
  final int ms, delayMs;
  const Float({super.key, required this.child, this.distance = 3, this.ms = 3200, this.delayMs = 0});
  @override
  Widget build(BuildContext context) => Loop(
        period: Duration(milliseconds: ms),
        delay: Duration(milliseconds: delayMs),
        child: child,
        builder: (_, v, c) => Transform.translate(offset: Offset(0, -distance * v), child: c),
      );
}

/// Softly grows and shrinks, to draw the eye.
class Pulse extends StatelessWidget {
  final Widget child;
  final double scale;
  final int ms;
  final bool active;
  const Pulse({super.key, required this.child, this.scale = 1.06, this.ms = 1800, this.active = true});
  @override
  Widget build(BuildContext context) => Loop(
        period: Duration(milliseconds: ms),
        active: active,
        child: child,
        builder: (_, v, c) => Transform.scale(scale: 1 + (scale - 1) * v, child: c),
      );
}

/// Swings from its top like a hanging lantern.
class Swing extends StatelessWidget {
  final Widget child;
  final double degrees;
  final int ms, delayMs;
  const Swing({super.key, required this.child, this.degrees = 7, this.ms = 3600, this.delayMs = 0});
  @override
  Widget build(BuildContext context) => Loop(
        period: Duration(milliseconds: ms),
        delay: Duration(milliseconds: delayMs),
        child: child,
        builder: (_, v, c) => Transform.rotate(angle: (v * 2 - 1) * degrees * math.pi / 180, alignment: Alignment.topCenter, child: c),
      );
}

/// Turns round and round, slowly.
class Spin extends StatelessWidget {
  final Widget child;
  final int ms;
  const Spin({super.key, required this.child, this.ms = 9000});
  @override
  Widget build(BuildContext context) => Loop(
        period: Duration(milliseconds: ms),
        reverse: false,
        child: child,
        builder: (_, v, c) => Transform.rotate(angle: v * 2 * math.pi, child: c),
      );
}

/// Springs in from small to full size after [delayMs].
class Pop extends StatelessWidget {
  final Widget child;
  final int delayMs;
  const Pop({super.key, required this.child, this.delayMs = 0});
  @override
  Widget build(BuildContext context) {
    if (MediaQuery.of(context).disableAnimations) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 650 + delayMs),
      curve: Interval(delayMs / (650 + delayMs), 1, curve: Curves.elasticOut),
      child: child,
      builder: (_, v, c) => Opacity(opacity: v.clamp(0.0, 1.0), child: Transform.scale(scale: 0.4 + 0.6 * v, child: c)),
    );
  }
}

/// A band of light that sweeps across its parent every few seconds (clip the parent).
/// v1.55: it rests on a timer between sweeps, so no frames are drawn while nothing moves (the old
/// version ran a 60 fps loop the whole time and drew an empty box most of it).
class Shine extends StatefulWidget {
  final int everyMs, delayMs;
  final double opacity;
  const Shine({super.key, this.everyMs = 4200, this.delayMs = 0, this.opacity = 0.35});
  @override
  State<Shine> createState() => _ShineState();
}

class _ShineState extends State<Shine> with SingleTickerProviderStateMixin {
  late final AnimationController c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100));
  Timer? _t;

  @override
  void initState() {
    super.initState();
    _t = Timer(Duration(milliseconds: widget.delayMs + widget.everyMs), _sweep);
  }

  void _sweep() {
    if (!mounted) return;
    final still = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    // Only sweep while this screen is the one in front (tickers are off for covered routes).
    if (!still && TickerMode.valuesOf(context).enabled) c.forward(from: 0);
    _t = Timer(Duration(milliseconds: widget.everyMs + 1100), _sweep);
  }

  @override
  void dispose() {
    _t?.cancel();
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final opacity = widget.opacity;
    return Positioned.fill(
      child: IgnorePointer(
        child: RepaintBoundary(
          child: LayoutBuilder(builder: (context, box) {
          final w = box.maxWidth, band = math.max(60.0, w * 0.35);
          return AnimatedBuilder(
            animation: c,
            builder: (_, _) {
              final p = c.value;
              if (p <= 0 || p >= 1) return const SizedBox.shrink();
              final x = -band * 1.5 + (w + band * 2) * Curves.easeInOut.transform(p);
              return Stack(clipBehavior: Clip.none, children: [
                Positioned(
                  left: x,
                  top: -40,
                  bottom: -40,
                  width: band,
                  child: Transform.rotate(
                    angle: 0.32,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(colors: [Colors.white.withValues(alpha: 0), Colors.white.withValues(alpha: opacity), Colors.white.withValues(alpha: 0)]),
                      ),
                    ),
                  ),
                ),
              ]);
            },
          );
          }),
        ),
      ),
    );
  }
}

/// Golden stars burst out of the middle whenever [trigger] changes (and is not 0).
class Celebration extends StatefulWidget {
  final int trigger;
  final int count;
  final double spread;
  const Celebration({super.key, required this.trigger, this.count = 18, this.spread = 140});
  @override
  State<Celebration> createState() => _CelebrationState();
}

class _CelebrationState extends State<Celebration> with SingleTickerProviderStateMixin {
  late final AnimationController c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100));
  static const colors = [Color(0xFFC8963E), Color(0xFFF2C46D), Color(0xFF6B8236), Color(0xFFD77A8C), Color(0xFFFFFFFF)];

  @override
  void didUpdateWidget(covariant Celebration old) {
    super.didUpdateWidget(old);
    if (widget.trigger != old.trigger && widget.trigger != 0 && !(MediaQuery.maybeOf(context)?.disableAnimations ?? false)) c.forward(from: 0);
  }

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Positioned.fill(
        child: IgnorePointer(
          child: AnimatedBuilder(
            animation: c,
            builder: (_, _) => c.value == 0 || c.value == 1 ? const SizedBox.shrink() : CustomPaint(painter: _Burst(Curves.easeOutCubic.transform(c.value), widget.count, widget.spread)),
          ),
        ),
      );
}

class _Burst extends CustomPainter {
  final double t, spread;
  final int count;
  _Burst(this.t, this.count, this.spread);
  @override
  void paint(Canvas canvas, Size s) {
    final o = Offset(s.width / 2, s.height / 2);
    final fade = t < 0.15 ? t / 0.15 : (t > 0.75 ? (1 - t) / 0.25 : 1.0);
    for (var i = 0; i < count; i++) {
      final a = math.pi * 2 * i / count + (i.isOdd ? 0.25 : -0.1);
      final d = spread * (0.55 + ((i * 37) % 45) / 100) * t;
      final size = (8 + (i * 13) % 9) * (t < 0.3 ? 0.3 + t / 0.3 * 0.85 : 1.15 - (t - 0.3) * 0.64);
      final p = o + Offset(math.cos(a) * d, math.sin(a) * d - 20 * t);
      canvas.save();
      canvas.translate(p.dx, p.dy);
      canvas.rotate((i.isOdd ? 1 : -1) * t * 3.8);
      final path = Path();
      for (var k = 0; k < 16; k++) {
        final r = k.isEven ? size : size * 0.45;
        final ang = k * math.pi / 8;
        final pt = Offset(math.cos(ang) * r, math.sin(ang) * r);
        k == 0 ? path.moveTo(pt.dx, pt.dy) : path.lineTo(pt.dx, pt.dy);
      }
      canvas.drawPath(path..close(), Paint()..color = _CelebrationState.colors[i % 5].withValues(alpha: fade.clamp(0.0, 1.0)));
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _Burst old) => old.t != t;
}

/// A brass lantern on its chain.
class Lantern extends StatelessWidget {
  final double size;
  final Color color, glow;
  const Lantern({super.key, this.size = 22, this.color = const Color(0xFFC8963E), this.glow = const Color(0xFFF7EBDD)});
  @override
  Widget build(BuildContext context) => SizedBox(width: size, height: size * 1.7, child: CustomPaint(painter: _LanternPainter(color, glow)));
}

class _LanternPainter extends CustomPainter {
  final Color color, glow;
  _LanternPainter(this.color, this.glow);
  @override
  void paint(Canvas c, Size s) {
    c.scale(s.width / 60, s.height / 102);
    final p = Paint()..color = color;
    c.drawRect(const Rect.fromLTWH(29, 0, 2, 16), p);
    c.drawCircle(const Offset(30, 18), 4, Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2);
    c.drawPath(Path()..moveTo(18, 30)..lineTo(30, 22)..lineTo(42, 30)..close(), p);
    c.drawPath(Path()..moveTo(16, 32)..lineTo(44, 32)..lineTo(50, 52)..lineTo(44, 76)..lineTo(16, 76)..lineTo(10, 52)..close(), p);
    c.drawPath(Path()..moveTo(22, 36)..lineTo(38, 36)..lineTo(42, 52)..lineTo(38, 72)..lineTo(22, 72)..lineTo(18, 52)..close(), Paint()..color = glow.withValues(alpha: 0.9));
    c.drawPath(Path()..moveTo(18, 78)..lineTo(42, 78)..lineTo(36, 88)..lineTo(24, 88)..close(), p);
    c.drawCircle(const Offset(30, 94), 4, p);
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

/// An icon on a rounded square with a colour gradient and a matching soft shadow.
class GradientIcon extends StatelessWidget {
  final IconData icon;
  final List<Color> colors;
  final double size;

  /// v1.62.3: the real-shape drawing to show instead of [icon], white with a peach accent; by default the icon's.
  final String? glyph;

  /// v1.62.6: a tile's press (0 → 1), played by the picture as a gleam and a hop.
  final Animation<double>? pulse;
  const GradientIcon(this.icon, this.colors, {super.key, this.size = 50, this.glyph, this.pulse});
  @override
  Widget build(BuildContext context) {
    // v1.62.6: a shape that has a picture shows the picture instead of the gradient square.
    final pic = glyph ?? glyphFor(icon: icon);
    if (FeaturePicture.has(pic)) return FeaturePicture(pic!, size: size, pulse: pulse);
    return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(size * 0.34),
          gradient: LinearGradient(colors: colors, begin: Alignment.topRight, end: Alignment.bottomLeft),
          boxShadow: [BoxShadow(color: colors.last.withValues(alpha: 0.33), blurRadius: 12, offset: const Offset(0, 5))],
        ),
        alignment: Alignment.center,
        child: switch (glyph ?? glyphFor(icon: icon)) {
          final g? => FeatureGlyph(g, size: size * 0.62, color: Colors.white, accent: const Color(0xFFFFE3CF)),
          null => Icon(icon, color: Colors.white, size: size * 0.46),
        },
      );
  }
}
