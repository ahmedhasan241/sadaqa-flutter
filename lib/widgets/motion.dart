import 'dart:math' as math;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Content gently fades and rises into place; [index] staggers items in a list
/// (same timing as the RN app: 280 ms, 45 ms per item, capped at 8 items).
class FadeIn extends StatefulWidget {
  final Widget child;
  final int index;
  const FadeIn({super.key, required this.child, this.index = 0});
  @override
  State<FadeIn> createState() => _FadeInState();
}

class _FadeInState extends State<FadeIn> with SingleTickerProviderStateMixin {
  late final AnimationController c = AnimationController(vsync: this, duration: const Duration(milliseconds: 280));
  late final Animation<double> a = CurvedAnimation(parent: c, curve: Curves.easeOutCubic);

  @override
  void initState() {
    super.initState();
    Future.delayed(Duration(milliseconds: math.min(widget.index, 8) * 45), () => mounted ? c.forward() : null);
  }

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.of(context).disableAnimations) return widget.child;
    return AnimatedBuilder(
      animation: a,
      builder: (_, child) => Opacity(opacity: a.value, child: Transform.translate(offset: Offset(0, 14 * (1 - a.value)), child: child)),
      child: widget.child,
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
        onPointerDown: (_) => setState(() => down = true),
        onPointerUp: (_) => setState(() => down = false),
        onPointerCancel: (_) => setState(() => down = false),
        child: scaled,
      );
    }
    return GestureDetector(
      onTapDown: (_) => setState(() => down = true),
      onTapUp: (_) => setState(() => down = false),
      onTapCancel: () => setState(() => down = false),
      onTap: () {
        if (widget.haptic) HapticFeedback.selectionClick();
        widget.onTap?.call();
      },
      onLongPress: widget.onLongPress,
      child: scaled,
    );
  }
}

/// Repeating eight-pointed stars, the app's signature pattern (banners, share cards).
class StarPattern extends CustomPainter {
  final Color color;
  final double step, radius;
  StarPattern(this.color, {this.step = 46, this.radius = 13});
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1;
    for (var y = 0.0; y < size.height + step; y += step) {
      for (var x = (y ~/ step).isOdd ? step / 2 : 0.0; x < size.width + step; x += step) {
        for (final rot in [0.0, math.pi / 4]) {
          final path = Path();
          for (var i = 0; i < 4; i++) {
            final a = rot + i * math.pi / 2;
            final pt = Offset(x, y) + Offset(math.cos(a), math.sin(a)) * radius;
            i == 0 ? path.moveTo(pt.dx, pt.dy) : path.lineTo(pt.dx, pt.dy);
          }
          canvas.drawPath(path..close(), p);
        }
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
