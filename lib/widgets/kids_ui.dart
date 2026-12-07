import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../theme.dart';
import 'motion.dart';

/// Playful pieces for the children's corner (and celebrations anywhere in the app):
/// «نور» the lantern mascot, falling confetti, and a celebration pop-up.

enum NoorMood { happy, cheer, think, sleepy }

/// «نور»: a little brass lantern with a glowing, smiling face. It sways gently and blinks now and then.
/// With [onTap] it becomes a toy: a tap makes it jump, spin, cheer and burst into stars.
class Noor extends StatefulWidget {
  final double size;
  final NoorMood mood;
  final VoidCallback? onTap;
  const Noor({super.key, this.size = 96, this.mood = NoorMood.happy, this.onTap});
  @override
  State<Noor> createState() => _NoorState();
}

class _NoorState extends State<Noor> with TickerProviderStateMixin {
  late final AnimationController c = AnimationController(vsync: this, duration: const Duration(milliseconds: 4200))..repeat();
  late final AnimationController hop = AnimationController(vsync: this, duration: const Duration(milliseconds: 750));
  bool cheering = false;
  int pokes = 0;
  Timer? _calm;

  @override
  void dispose() {
    _calm?.cancel();
    c.dispose();
    hop.dispose();
    super.dispose();
  }

  void _poke() {
    HapticFeedback.lightImpact();
    hop.forward(from: 0);
    _calm?.cancel();
    _calm = Timer(const Duration(milliseconds: 1500), () => mounted ? setState(() => cheering = false) : null);
    setState(() {
      cheering = true;
      pokes++;
    });
    widget.onTap?.call();
  }

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    final mood = cheering ? NoorMood.cheer : widget.mood;
    final lantern = RepaintBoundary(
      child: SizedBox(
        width: widget.size,
        height: widget.size * 1.25,
        child: AnimatedBuilder(
          animation: Listenable.merge([c, hop]),
          builder: (_, _) {
            final t = still ? 0.0 : c.value;
            final h = still ? 0.0 : Curves.easeInOut.transform(hop.value);
            // Blink for ~120 ms twice per loop; sway and bob all the time; jump and spin when poked.
            final blink = !still && !cheering && ((t > 0.42 && t < 0.45) || (t > 0.9 && t < 0.93));
            return Transform.translate(
              offset: Offset(0, math.sin(t * math.pi * 2) * widget.size * 0.03 - math.sin(h * math.pi) * widget.size * 0.28),
              child: Transform.rotate(
                angle: h * math.pi * 2,
                child: Transform.rotate(
                  alignment: Alignment.topCenter,
                  angle: math.sin(t * math.pi * 2 + 0.6) * 0.06,
                  child: CustomPaint(painter: _NoorPainter(mood, blink, t)),
                ),
              ),
            );
          },
        ),
      ),
    );
    if (widget.onTap == null) return lantern;
    return Semantics(
      button: true,
      label: 'نور',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _poke,
        child: Stack(clipBehavior: Clip.none, children: [
          lantern,
          Celebration(trigger: pokes, count: 12, spread: widget.size * 0.9),
        ]),
      ),
    );
  }
}

class _NoorPainter extends CustomPainter {
  final NoorMood mood;
  final bool blink;
  final double t;
  _NoorPainter(this.mood, this.blink, this.t);

  static const brass = Color(0xFFC8963E), brassDark = Color(0xFF9C6A22), brassLight = Color(0xFFE9C27A);

  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width, h = s.height;
    final cx = w / 2;
    // Soft glow behind the lantern: stacked translucent discs (plain fills only — gradient
    // shaders in this painter took down some Android GPU drivers).
    for (final (r, a) in const [(0.5, 0.12), (0.42, 0.14), (0.34, 0.18)]) {
      canvas.drawCircle(Offset(cx, h * 0.56), w * r, Paint()..color = const Color(0xFFFFE7A3).withValues(alpha: a));
    }
    // Ring and cap.
    canvas.drawCircle(Offset(cx, h * 0.07), w * 0.07, Paint()..color = brassDark..style = PaintingStyle.stroke..strokeWidth = w * 0.035);
    final cap = Path()
      ..moveTo(cx - w * 0.12, h * 0.13)
      ..lineTo(cx + w * 0.12, h * 0.13)
      ..quadraticBezierTo(cx + w * 0.36, h * 0.17, cx + w * 0.34, h * 0.25)
      ..lineTo(cx - w * 0.34, h * 0.25)
      ..quadraticBezierTo(cx - w * 0.36, h * 0.17, cx - w * 0.12, h * 0.13)
      ..close();
    canvas.drawPath(cap, Paint()..color = brass);
    canvas.drawLine(Offset(cx - w * 0.1, h * 0.145), Offset(cx + w * 0.1, h * 0.145), Paint()..color = brassLight..strokeWidth = w * 0.03..strokeCap = StrokeCap.round);
    // Glass body with a warm glow, built from nested solid shapes.
    final body = RRect.fromRectAndRadius(Rect.fromLTRB(cx - w * 0.33, h * 0.24, cx + w * 0.33, h * 0.84), Radius.circular(w * 0.2));
    canvas.drawRRect(body, Paint()..color = const Color(0xFFF29B38));
    canvas.drawRRect(body.deflate(w * 0.045), Paint()..color = const Color(0xFFFFC95C));
    canvas.drawOval(Rect.fromCenter(center: Offset(cx, h * 0.5), width: w * 0.44, height: h * 0.36), Paint()..color = const Color(0xFFFFE39A));
    canvas.drawOval(Rect.fromCenter(center: Offset(cx, h * 0.48), width: w * 0.3, height: h * 0.24), Paint()..color = const Color(0xFFFFF4C8));
    canvas.drawRRect(body, Paint()..color = brass..style = PaintingStyle.stroke..strokeWidth = w * 0.035);
    // Two brass ribs on the glass.
    final rib = Paint()..color = brass.withValues(alpha: 0.55)..strokeWidth = w * 0.018;
    canvas.drawLine(Offset(cx - w * 0.2, h * 0.26), Offset(cx - w * 0.22, h * 0.82), rib);
    canvas.drawLine(Offset(cx + w * 0.2, h * 0.26), Offset(cx + w * 0.22, h * 0.82), rib);
    // Base.
    final base = Path()
      ..moveTo(cx - w * 0.3, h * 0.83)
      ..lineTo(cx + w * 0.3, h * 0.83)
      ..lineTo(cx + w * 0.22, h * 0.93)
      ..lineTo(cx - w * 0.22, h * 0.93)
      ..close();
    canvas.drawPath(base, Paint()..color = brass);
    canvas.drawLine(Offset(cx - w * 0.22, h * 0.925), Offset(cx + w * 0.22, h * 0.925), Paint()..color = brassDark..strokeWidth = w * 0.025);
    // Face.
    final eyeY = h * 0.5, eyeDx = w * 0.12, eyeR = w * 0.05;
    final ink = Paint()..color = const Color(0xFF3B2A1A);
    for (final sx in [-1, 1]) {
      final e = Offset(cx + sx * eyeDx, eyeY);
      if (blink || mood == NoorMood.cheer || mood == NoorMood.sleepy) {
        // Closed / happy eyes: little arcs.
        final p = Path()
          ..moveTo(e.dx - eyeR, e.dy + (mood == NoorMood.cheer ? eyeR * 0.3 : 0))
          ..quadraticBezierTo(e.dx, e.dy - (mood == NoorMood.cheer ? eyeR * 1.2 : -eyeR * 0.4), e.dx + eyeR, e.dy + (mood == NoorMood.cheer ? eyeR * 0.3 : 0));
        canvas.drawPath(p, Paint()..color = ink.color..style = PaintingStyle.stroke..strokeWidth = w * 0.025..strokeCap = StrokeCap.round);
      } else {
        canvas.drawOval(Rect.fromCenter(center: e, width: eyeR * 1.7, height: eyeR * 2.2), ink);
        canvas.drawCircle(e + Offset(-eyeR * 0.3, -eyeR * 0.45), eyeR * 0.38, Paint()..color = Colors.white);
      }
      // Rosy cheeks.
      canvas.drawCircle(Offset(cx + sx * w * 0.2, h * 0.6), w * 0.05, Paint()..color = const Color(0xFFF07C7C).withValues(alpha: 0.45));
    }
    final mouthY = h * 0.62;
    switch (mood) {
      case NoorMood.cheer:
        final m = Path()
          ..moveTo(cx - w * 0.08, mouthY - w * 0.01)
          ..quadraticBezierTo(cx, mouthY + w * 0.12, cx + w * 0.08, mouthY - w * 0.01)
          ..close();
        canvas.drawPath(m, ink);
        canvas.drawCircle(Offset(cx, mouthY + w * 0.045), w * 0.025, Paint()..color = const Color(0xFFE86A6A));
      case NoorMood.think:
        canvas.drawCircle(Offset(cx + w * 0.02, mouthY + w * 0.02), w * 0.025, ink);
      case NoorMood.sleepy:
        canvas.drawOval(Rect.fromCenter(center: Offset(cx, mouthY + w * 0.025), width: w * 0.05, height: w * 0.065), ink);
      case NoorMood.happy:
        final m = Path()
          ..moveTo(cx - w * 0.07, mouthY)
          ..quadraticBezierTo(cx, mouthY + w * 0.08, cx + w * 0.07, mouthY);
        canvas.drawPath(m, Paint()..color = ink.color..style = PaintingStyle.stroke..strokeWidth = w * 0.025..strokeCap = StrokeCap.round);
    }
    // A little twinkling star beside it (sleepy Noor breathes out «z»s instead).
    final tw = 0.6 + 0.4 * math.sin(t * math.pi * 4);
    if (mood == NoorMood.sleepy) {
      for (var k = 0; k < 3; k++) {
        final p = (t * 2 + k / 3) % 1.0;
        final tp = TextPainter(
          text: TextSpan(text: 'z', style: TextStyle(color: const Color(0xFF9FB3E8).withValues(alpha: (1 - p) * 0.95), fontSize: w * (0.1 + 0.08 * p), fontWeight: FontWeight.w900)),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(canvas, Offset(cx + w * (0.3 + 0.14 * p), h * (0.3 - 0.26 * p)));
      }
      return;
    }
    _star(canvas, Offset(cx + w * 0.42, h * 0.2), w * 0.07 * tw, const Color(0xFFF2B01E));
    if (mood == NoorMood.cheer) {
      _star(canvas, Offset(cx - w * 0.44, h * 0.34), w * 0.05 * (1.6 - tw), const Color(0xFF7BC6A8));
      _star(canvas, Offset(cx + w * 0.46, h * 0.62), w * 0.045 * tw, const Color(0xFFE88AA0));
    }
  }

  void _star(Canvas canvas, Offset o, double r, Color c) {
    final p = Path();
    for (var k = 0; k < 10; k++) {
      final rr = k.isEven ? r : r * 0.45;
      final a = -math.pi / 2 + k * math.pi / 5;
      final pt = o + Offset(math.cos(a) * rr, math.sin(a) * rr);
      k == 0 ? p.moveTo(pt.dx, pt.dy) : p.lineTo(pt.dx, pt.dy);
    }
    canvas.drawPath(p..close(), Paint()..color = c);
  }

  @override
  bool shouldRepaint(covariant _NoorPainter o) => o.t != t || o.blink != blink || o.mood != mood;
}

/// A speech bubble pointing at the mascot (which sits on the start side).
class SpeechBubble extends StatelessWidget {
  final String text;
  final Color? color;
  const SpeechBubble(this.text, {super.key, this.color});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: S.md, vertical: S.sm),
        decoration: BoxDecoration(
          color: color ?? Colors.white,
          borderRadius: const BorderRadiusDirectional.only(
            topStart: Radius.circular(18),
            topEnd: Radius.circular(18),
            bottomEnd: Radius.circular(18),
            bottomStart: Radius.circular(4),
          ),
          boxShadow: const [BoxShadow(color: Color(0x22000000), blurRadius: 10, offset: Offset(0, 4))],
        ),
        child: Text(text, style: const TextStyle(color: Color(0xFF3B2A1A), fontWeight: FontWeight.w700, fontSize: 14.5, height: 1.6)),
      );
}

/// Bright paper confetti that bursts up and floats down once [trigger] changes (and isn't 0).
class Confetti extends StatefulWidget {
  final int trigger;
  final int count;
  const Confetti({super.key, required this.trigger, this.count = 70});
  @override
  State<Confetti> createState() => _ConfettiState();
}

class _ConfettiState extends State<Confetti> with SingleTickerProviderStateMixin {
  late final AnimationController c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600));
  int seed = 1;

  @override
  void initState() {
    super.initState();
    if (widget.trigger != 0) WidgetsBinding.instance.addPostFrameCallback((_) => _go());
  }

  void _go() {
    if (!mounted || (MediaQuery.maybeOf(context)?.disableAnimations ?? false)) return;
    seed = DateTime.now().millisecondsSinceEpoch;
    c.forward(from: 0);
  }

  @override
  void didUpdateWidget(covariant Confetti old) {
    super.didUpdateWidget(old);
    if (widget.trigger != old.trigger && widget.trigger != 0) _go();
  }

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: AnimatedBuilder(
          animation: c,
          builder: (_, _) => c.value == 0 || c.value == 1 ? const SizedBox.expand() : CustomPaint(size: Size.infinite, painter: _ConfettiPainter(c.value, widget.count, seed)),
        ),
      );
}

class _ConfettiPainter extends CustomPainter {
  final double t;
  final int count, seed;
  _ConfettiPainter(this.t, this.count, this.seed);
  static const colors = [Color(0xFFF2B01E), Color(0xFF3FA37A), Color(0xFF3A86A8), Color(0xFFE0893A), Color(0xFF8E6BC4), Color(0xFFD45D79), Color(0xFF5BC0EB)];

  @override
  void paint(Canvas canvas, Size s) {
    final r = math.Random(seed);
    final fade = t > 0.8 ? (1 - t) / 0.2 : 1.0;
    for (var i = 0; i < count; i++) {
      // Each piece shoots up from the bottom centre area, then falls with a little flutter.
      final x0 = s.width * (0.2 + r.nextDouble() * 0.6);
      final vx = (r.nextDouble() - 0.5) * s.width * 1.1;
      final vy = -s.height * (0.75 + r.nextDouble() * 0.5);
      final g = s.height * 1.6;
      final tt = t * 1.4;
      final x = x0 + vx * tt + math.sin(tt * 10 + i) * 12;
      final y = s.height * 0.95 + vy * tt + 0.5 * g * tt * tt;
      final size = 6.0 + r.nextDouble() * 7;
      final spin = r.nextDouble() * 12;
      final paint = Paint()..color = colors[i % colors.length].withValues(alpha: fade.clamp(0.0, 1.0));
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(spin * tt);
      // Flip in 3D-ish: squash the width with a cosine.
      final sq = math.cos(tt * 8 + i).abs() * 0.8 + 0.2;
      if (i % 3 == 0) {
        canvas.drawCircle(Offset.zero, size * 0.45, paint);
      } else {
        canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: size * sq, height: size * 0.55), const Radius.circular(2)), paint);
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _ConfettiPainter o) => o.t != t;
}

/// A joyful pop-up: «نور» cheering, confetti, a row of stars and a message. Used when a child
/// earns a star, finishes a game or a quiz, and for other small victories in the app.
Future<void> celebrate(BuildContext context, {required String title, String? message, int stars = 1, String button = 'رائع!'}) {
  HapticFeedback.mediumImpact();
  return showGeneralDialog(
    context: context,
    barrierDismissible: true,
    barrierLabel: title,
    barrierColor: Colors.black.withValues(alpha: 0.45),
    transitionDuration: const Duration(milliseconds: 320),
    transitionBuilder: (_, a, _, child) => Transform.scale(scale: Curves.easeOutBack.transform(a.value).clamp(0.0, 1.2), child: Opacity(opacity: a.value, child: child)),
    pageBuilder: (ctx, _, _) => Stack(children: [
      const Positioned.fill(child: Confetti(trigger: 1)),
      Center(
        child: Padding(
          padding: const EdgeInsets.all(S.xl),
          child: Material(
            color: C.card,
            borderRadius: BorderRadius.circular(R.xl),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(S.xl, S.lg, S.xl, S.lg),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const Noor(size: 92, mood: NoorMood.cheer),
                const SizedBox(height: S.sm),
                if (stars > 0)
                  Row(mainAxisSize: MainAxisSize.min, children: [
                    for (var i = 0; i < stars.clamp(1, 5); i++)
                      Pop(delayMs: 150 + i * 140, child: const Padding(padding: EdgeInsets.symmetric(horizontal: 2), child: Icon(Icons.star_rounded, color: Color(0xFFF2B01E), size: 34))),
                  ]),
                const SizedBox(height: S.sm),
                Text(title, textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w900, fontSize: 22, color: C.primary)),
                if (message != null) ...[
                  const SizedBox(height: S.xs),
                  Text(message, textAlign: TextAlign.center, style: TextStyle(fontSize: 15, height: 1.7, color: C.text)),
                ],
                const SizedBox(height: S.lg),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: const Color(0xFFF2A14A), minimumSize: const Size.fromHeight(48), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(R.md))),
                    onPressed: () => Navigator.pop(ctx),
                    child: Text(button, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                  ),
                ),
              ]),
            ),
          ),
        ),
      ),
    ]),
  );
}

/// A face colour deep enough for white text: light kids colours (orange, yellow, lime) are deepened a little.
/// A face colour deep enough for white text (4.5:1): the same hue and saturation, with less lightness
/// only as far as needed (v1.33.2; it used to stop at about 3:1).
Color kidFace(Color c) {
  double white(Color x) => 1.05 / (x.computeLuminance() + 0.05);
  if (white(c) >= 4.5) return c;
  var h = HSLColor.fromColor(c);
  while (h.lightness > 0 && white(h.toColor()) < 4.5) {
    h = h.withLightness((h.lightness - 0.005).clamp(0.0, 1.0));
  }
  return h.toColor();
}

/// A kids gradient with white text on it: each stop deepened like [kidFace].
List<Color> kidGrad(List<Color> c) => [for (final x in c) kidFace(x)];

/// A bright kids colour used as text: the same hue, deepened on the light theme and lifted on the
/// dark one only as far as 4.5:1 needs. It is measured against the colour's own 22% tint over the
/// page or card (whichever is closer to the text), the softest surface kids text sits on.
Color kidInk(Color c) {
  final darkLook = C.card.computeLuminance() < 0.2;
  final under = Color.alphaBlend(c.withValues(alpha: 0.22), darkLook ? C.card : C.bg).computeLuminance();
  double ratio(Color x) {
    final a = x.computeLuminance();
    return a > under ? (a + 0.05) / (under + 0.05) : (under + 0.05) / (a + 0.05);
  }

  if (ratio(c) >= 4.5) return c;
  final step = darkLook ? 0.005 : -0.005;
  var h = HSLColor.fromColor(c);
  while (h.lightness > 0 && h.lightness < 1 && ratio(h.toColor()) < 4.5) {
    h = h.withLightness((h.lightness + step).clamp(0.0, 1.0));
  }
  return h.toColor();
}

/// A chunky, candy-coloured button with a darker «floor» under it that presses down.
class KidButton extends StatefulWidget {
  final String label;
  final IconData? icon;
  final Color color;
  final VoidCallback? onTap;
  /// The icon after the label («التالي ←»), for arrows that point the way forward.
  final bool iconEnd;
  const KidButton(this.label, {super.key, this.icon, this.color = const Color(0xFFF2A14A), this.onTap, this.iconEnd = false});
  @override
  State<KidButton> createState() => _KidButtonState();
}

class _KidButtonState extends State<KidButton> {
  bool down = false;
  @override
  Widget build(BuildContext context) {
    final floor = Color.lerp(widget.color, Colors.black, 0.25)!;
    return GestureDetector(
      onTapDown: (_) => setState(() => down = true),
      onTapCancel: () => setState(() => down = false),
      onTapUp: (_) => setState(() => down = false),
      onTap: widget.onTap == null
          ? null
          : () {
              HapticFeedback.lightImpact();
              widget.onTap!();
            },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 90),
        margin: EdgeInsets.only(top: down ? 4 : 0),
        padding: const EdgeInsets.symmetric(horizontal: S.lg, vertical: 12),
        decoration: BoxDecoration(
          color: kidFace(widget.color),
          borderRadius: BorderRadius.circular(18),
          boxShadow: [BoxShadow(color: floor, offset: Offset(0, down ? 0 : 4))],
        ),
        child: Row(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
          if (widget.icon != null && !widget.iconEnd) ...[Icon(widget.icon, color: Colors.white, size: 22), const SizedBox(width: S.sm)],
          Flexible(child: Text(widget.label, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 16.5, shadows: [Shadow(color: Color(0x59000000), offset: Offset(0, 1), blurRadius: 2)]))),
          if (widget.icon != null && widget.iconEnd) ...[const SizedBox(width: S.sm), Icon(widget.icon, color: Colors.white, size: 22)],
        ]),
      ),
    );
  }
}

/// The children's corner palette: a warm orange hero and bright, friendly tints for cards.
const kidColors = [Color(0xFFF2A14A), Color(0xFFD9692E)];
const kidTints = [Color(0xFF3FA37A), Color(0xFF3A86A8), Color(0xFFE0893A), Color(0xFF8E6BC4), Color(0xFFD45D79), Color(0xFF4F9D9A)];

/// «نور» saying something to the child, in a speech bubble.
class KidsHello extends StatelessWidget {
  final String text;
  final NoorMood mood;
  const KidsHello(this.text, {super.key, this.mood = NoorMood.happy});
  @override
  Widget build(BuildContext context) => Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        Noor(size: 60, mood: mood),
        const SizedBox(width: S.sm),
        Expanded(child: Padding(padding: const EdgeInsets.only(bottom: S.md), child: SpeechBubble(text, color: const Color(0xFFFFF4DC)))),
      ]);
}

/// A big, colourful card used for the sections and games of the children's corner.
class KidsTile extends StatelessWidget {
  final String title;
  final String? sub;
  final IconData icon;
  final List<Color> colors;
  final int? stars; // best stars (0–3) for a game
  final String? badge; // e.g. «٥ من ٣٠ ⭐»
  final VoidCallback? onTap;
  const KidsTile({super.key, required this.title, this.sub, required this.icon, required this.colors, this.stars, this.badge, this.onTap});

  @override
  Widget build(BuildContext context) => PressScale(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(S.md),
          decoration: BoxDecoration(
            gradient: LinearGradient(colors: kidGrad(colors), begin: AlignmentDirectional.topStart, end: AlignmentDirectional.bottomEnd),
            borderRadius: BorderRadius.circular(22),
            boxShadow: [BoxShadow(color: colors.last.withValues(alpha: 0.35), blurRadius: 14, offset: const Offset(0, 6))],
          ),
          child: Stack(children: [
            PositionedDirectional(end: -18, bottom: -22, child: Icon(icon, size: 96, color: Colors.white.withValues(alpha: 0.13))),
            Row(children: [
              Container(
                width: 58,
                height: 58,
                decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.95), shape: BoxShape.circle, boxShadow: const [BoxShadow(color: Color(0x22000000), blurRadius: 6, offset: Offset(0, 3))]),
                child: Icon(icon, color: colors.first, size: 32),
              ),
              const SizedBox(width: S.md),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerStart,
                    child: Text(title, maxLines: 1, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 18.5, height: 1.4)),
                  ),
                  if (sub != null) FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerStart, child: Text(sub!, maxLines: 1, style: TextStyle(color: Colors.white, fontSize: 13.5, height: 1.5))),
                  if (stars != null || badge != null) const SizedBox(height: 6),
                  if (stars != null)
                    Row(mainAxisSize: MainAxisSize.min, children: [
                      for (var i = 0; i < 3; i++) Icon(i < stars! ? Icons.star_rounded : Icons.star_outline_rounded, size: 22, color: i < stars! ? const Color(0xFFFFD54A) : Colors.white70),
                    ]),
                  if (badge != null)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                      decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.18), borderRadius: BorderRadius.circular(99)),
                      child: Text(badge!, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 12.5)),
                    ),
                ]),
              ),
              const Icon(Icons.chevron_right_rounded, color: Colors.white, size: 28),
            ]),
          ]),
        ),
      );
}
