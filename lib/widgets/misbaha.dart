import 'dart:math' as math;

import 'package:flutter/gestures.dart' show DragStartBehavior;
import 'package:flutter/physics.dart';
import 'package:material_ui/material_ui.dart';

import '../theme.dart';

/// v1.62.6 «مسبحة تفاعلية»: a loop of 33 wooden beads and the long head bead with its tassel, on one string.
///
/// A tap anywhere on it counts one bead: the loop turns by one bead, and the bead that reaches the bottom (where the
/// thumb would push it) pops and turns gold. The beads can also be pulled round with a finger, one count for each bead
/// that passes the bottom. A whole round of 33 turns every bead gold and glows; the next count carries the head bead
/// past the bottom, so the round starts over with the head back in place. [progress] (0 … 1) is drawn as a thin gold
/// ring inside the beads, for a target other than 33. The website draws the same misbaha (src/components/Misbaha.tsx).
class Misbaha extends StatefulWidget {
  /// How many times this dhikr was said, all rounds together.
  final int count;

  /// One more bead counted, by a tap or by pulling the beads.
  final VoidCallback onBead;
  final double progress;
  final String semanticsLabel;

  /// What sits in the middle of the loop (the number).
  final Widget child;
  const Misbaha({super.key, required this.count, required this.onBead, required this.progress, required this.semanticsLabel, required this.child});

  static const beads = 33;
  static const _slots = beads + 1; // the head bead takes a place on the string too
  static const size = 290.0;

  /// How many places the loop has turned after [count] beads: one per bead, and one more each time a round ends, when
  /// the head bead passes the bottom.
  static int turnsFor(int count) => count == 0 ? 0 : count + (count - 1) ~/ beads;

  /// The beads of the current round already counted (gold): 1 … 33, or none before the first.
  static int countedFor(int count) => count == 0 ? 0 : (count - 1) % beads + 1;

  @override
  State<Misbaha> createState() => _MisbahaState();
}

class _MisbahaState extends State<Misbaha> with TickerProviderStateMixin {
  // How far the loop has turned, in places; unbounded, it only ever grows.
  late final _turn = AnimationController.unbounded(vsync: this, value: Misbaha.turnsFor(widget.count).toDouble());
  late final _pop = AnimationController(vsync: this, duration: const Duration(milliseconds: 420), value: 1);
  late final _glow = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100), value: 1);
  // While a finger pulls: the beads counted so far (ahead of [Misbaha.count] until the screen catches up), and the
  // places pulled past them that do not make a bead yet.
  int? _base;
  double _pull = 0;
  double? _lastAngle;

  /// Where the loop is drawn: under the finger while it pulls, else where it springs to.
  double get _shown => _base == null ? _turn.value : Misbaha.turnsFor(_base!) + _pull;

  static const _spring = SpringDescription(mass: 1, stiffness: 260, damping: 18);

  @override
  void dispose() {
    _turn.dispose();
    _pop.dispose();
    _glow.dispose();
    super.dispose();
  }

  bool get _still => MediaQuery.disableAnimationsOf(context);

  @override
  void didUpdateWidget(Misbaha old) {
    super.didUpdateWidget(old);
    if (old.count == widget.count) return;
    final to = Misbaha.turnsFor(widget.count).toDouble();
    final step = widget.count - old.count;
    if (_base != null && step > 0) {
      // A pull: the loop is already where the finger put it.
      _pop.forward(from: 0);
      if (Misbaha.countedFor(widget.count) == Misbaha.beads) _glow.forward(from: 0);
    } else if (step == 1 && !_still) {
      _turn.animateWith(SpringSimulation(_spring, _turn.value, to, _turn.velocity));
      _pop.forward(from: 0);
      if (Misbaha.countedFor(widget.count) == Misbaha.beads) _glow.forward(from: 0);
    } else {
      // Another dhikr, or a reset: no spinning through many rounds.
      _turn.value = to;
      _base = null;
      _lastAngle = null;
      _pull = 0;
    }
  }

  double _angleOf(Offset p) => math.atan2(p.dy - Misbaha.size / 2, p.dx - Misbaha.size / 2);

  void _start(DragStartDetails d) {
    if (_still) return;
    _turn.stop();
    _lastAngle = _angleOf(d.localPosition);
    _base = widget.count;
    // From wherever the last spring had got to.
    _pull = math.max(0, _turn.value - Misbaha.turnsFor(widget.count));
  }

  void _drag(DragUpdateDetails d) {
    final last = _lastAngle, base = _base;
    if (last == null || base == null) return;
    final now = _angleOf(d.localPosition);
    var delta = now - last;
    if (delta > math.pi) delta -= 2 * math.pi;
    if (delta < -math.pi) delta += 2 * math.pi;
    _lastAngle = now;
    // Clockwise pulls the beads on; back the other way only as far as the last counted bead.
    _pull = math.max(0, _pull + delta / (2 * math.pi / Misbaha._slots));
    // Every bead that passes the bottom counts, however fast the pull.
    var n = base;
    while (_pull >= Misbaha.turnsFor(n + 1) - Misbaha.turnsFor(n)) {
      _pull -= Misbaha.turnsFor(n + 1) - Misbaha.turnsFor(n);
      n++;
      _base = n;
      widget.onBead();
    }
    setState(() {});
  }

  void _end([DragEndDetails? _]) {
    if (_lastAngle == null || _base == null) return;
    // A bead pulled part of the way slides back.
    final from = _shown;
    _lastAngle = null;
    _base = null;
    _pull = 0;
    _turn.value = from;
    _turn.animateWith(SpringSimulation(_spring, from, Misbaha.turnsFor(widget.count).toDouble(), 0));
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: widget.semanticsLabel,
      onTap: widget.onBead,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        // The pull is measured from where the finger came down.
        dragStartBehavior: DragStartBehavior.down,
        onTap: widget.onBead,
        onPanStart: _start,
        onPanUpdate: _drag,
        onPanEnd: _end,
        onPanCancel: _end,
        child: SizedBox.square(
          dimension: Misbaha.size,
          child: Stack(alignment: Alignment.center, children: [
            Positioned.fill(
              child: RepaintBoundary(
                child: AnimatedBuilder(
                  animation: Listenable.merge([_turn, _pop, _glow]),
                  builder: (_, _) => CustomPaint(
                    painter: _MisbahaPainter(
                      turn: _shown,
                      counted: Misbaha.countedFor(_base ?? widget.count),
                      pop: Curves.easeOut.transform(_pop.value),
                      glow: _glow.value,
                      progress: widget.progress,
                      string: C.dark ? const Color(0x99C9A77E) : const Color(0x998C6A4A),
                      track: C.goldSoft,
                      gold: C.gold,
                    ),
                  ),
                ),
              ),
            ),
            widget.child,
          ]),
        ),
      ),
    );
  }
}

class _MisbahaPainter extends CustomPainter {
  final double turn, pop, glow, progress;
  final int counted;
  final Color string, track, gold;
  _MisbahaPainter({required this.turn, required this.counted, required this.pop, required this.glow, required this.progress, required this.string, required this.track, required this.gold});

  static const ringR = 108.0, beadR = 9.0;
  static const _wood = [Color(0xFFC08A5B), Color(0xFF7A4E2D), Color(0xFF3B2312)];
  static const _goldBead = [Color(0xFFFFEDB0), Color(0xFFD9A23A), Color(0xFF85560F)];
  static const _head = [Color(0xFFC6DB98), Color(0xFF5F7F2E), Color(0xFF2B3D12)];

  /// A ball lit from the top left, with a soft shadow under it.
  void _bead(Canvas canvas, Offset c, double r, List<Color> tone) {
    canvas.drawCircle(c + Offset(r * 0.18, r * 0.32), r, Paint()..color = const Color(0x33000000));
    final rect = Rect.fromCircle(center: c, radius: r);
    canvas.drawCircle(
      c,
      r,
      Paint()..shader = RadialGradient(center: const Alignment(-0.4, -0.45), radius: 1.05, colors: tone, stops: const [0, 0.55, 1]).createShader(rect),
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    final o = size.center(Offset.zero);
    final step = 2 * math.pi / Misbaha._slots;
    final turnAngle = turn * step;

    // The progress toward the target, inside the beads.
    final inner = Rect.fromCircle(center: o, radius: ringR - 20);
    canvas.drawCircle(o, ringR - 20, Paint()..style = PaintingStyle.stroke..strokeWidth = 4..color = track);
    if (progress > 0) {
      canvas.drawArc(inner, -math.pi / 2, 2 * math.pi * progress.clamp(0, 1), false, Paint()..style = PaintingStyle.stroke..strokeWidth = 4..strokeCap = StrokeCap.round..color = gold);
    }

    // A whole round glows.
    if (glow < 1) {
      final a = math.sin(glow * math.pi);
      canvas.drawCircle(o, ringR, Paint()..style = PaintingStyle.stroke..strokeWidth = 26..color = gold.withValues(alpha: 0.35 * a)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10));
    }

    canvas.drawCircle(o, ringR, Paint()..style = PaintingStyle.stroke..strokeWidth = 1.6..color = string);

    // The head bead, long, along the string's radius, with its tassel hanging outward.
    final headAngle = math.pi / 2 + turnAngle;
    canvas.save();
    canvas.translate(o.dx + ringR * math.cos(headAngle), o.dy + ringR * math.sin(headAngle));
    canvas.rotate(headAngle - math.pi / 2); // its long side now runs outward, as at the bottom
    final threads = Paint()..color = gold..strokeWidth = 1.4..strokeCap = StrokeCap.round;
    for (var i = -3; i <= 3; i++) {
      canvas.drawLine(const Offset(0, 16), Offset(i * 2.6, 34 - (i.abs() * 0.8)), threads);
    }
    canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: const Offset(0, 17), width: 8, height: 5), const Radius.circular(2)), Paint()..color = gold);
    final head = Rect.fromCenter(center: const Offset(0, 2), width: 17, height: 27);
    canvas.drawOval(head.shift(const Offset(1.5, 2.5)), Paint()..color = const Color(0x33000000));
    canvas.drawOval(head, Paint()..shader = RadialGradient(center: const Alignment(-0.4, -0.5), radius: 1.0, colors: _head, stops: const [0, 0.55, 1]).createShader(head));
    canvas.restore();

    // The 33 beads: bead i reaches the bottom after i + 1 places.
    for (var i = Misbaha.beads - 1; i >= 0; i--) {
      final a = math.pi / 2 - (i + 1) * step + turnAngle;
      final c = o + Offset(ringR * math.cos(a), ringR * math.sin(a));
      final isNew = i == counted - 1 && pop < 1;
      final r = beadR * (isNew ? 1 + 0.38 * (1 - pop) : 1);
      _bead(canvas, c, r, i < counted ? _goldBead : _wood);
    }
  }

  @override
  bool shouldRepaint(_MisbahaPainter old) =>
      old.turn != turn || old.counted != counted || old.pop != pop || old.glow != glow || old.progress != progress || old.string != string || old.gold != gold || old.track != track;
}
