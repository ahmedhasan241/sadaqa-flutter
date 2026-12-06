import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import '../services/prayer.dart';
import '../theme.dart';
import '../util/ar.dart';
import 'motion.dart';

/// Colours of the sky behind the arch: they follow the time of day (dawn, day, golden hour, night).
enum SkyPhase { dawn, day, dusk, night }

SkyPhase skyPhase(PrayerDay d, DateTime now) {
  if (now.isBefore(d.t['Fajr']!) || !now.isBefore(d.t['Isha']!)) return SkyPhase.night;
  if (now.isBefore(d.t['Sunrise']!.add(const Duration(minutes: 20)))) return SkyPhase.dawn;
  if (now.isBefore(d.t['Asr']!)) return SkyPhase.day;
  if (now.isBefore(d.t['Maghrib']!.add(const Duration(minutes: 25)))) return SkyPhase.dusk;
  return SkyPhase.night;
}

const _skies = {
  SkyPhase.dawn: [Color(0xFF1C3350), Color(0xFF4E5478), Color(0xFFC98E6B)],
  SkyPhase.day: [Color(0xFF14536A), Color(0xFF2F7F8F), Color(0xFF7FB7B2)],
  SkyPhase.dusk: [Color(0xFF123A48), Color(0xFF2F5F66), Color(0xFFC3895A)],
  SkyPhase.night: [Color(0xFF071C24), Color(0xFF0F3540), Color(0xFF1F5458)],
};

/// Deep teal around the arch (the frame of the page).
const heroFrame = Color(0xFF0A2C31);
const heroFrameLight = Color(0xFF123F44);

IconData prayerIcon(String key) => switch (key) {
      'Fajr' => Icons.wb_twilight_rounded,
      'Sunrise' => Icons.wb_sunny_outlined,
      'Dhuhr' => Icons.light_mode_rounded,
      'Asr' => Icons.sunny,
      'Maghrib' => Icons.nights_stay_outlined,
      _ => Icons.nightlight_round,
    };

String countdown(Duration d) {
  final s = d.inSeconds < 0 ? 0 : d.inSeconds;
  return toAr('${two(s ~/ 3600)}:${two(s % 3600 ~/ 60)}:${two(s % 60)}');
}

/// The home header: an arch over a sky that follows the time of day, a mosque on the horizon,
/// the sun (or moon) travelling from the last prayer to the next, and a large countdown.
class PrayerHero extends StatelessWidget {
  final String nextName, city, hijri, greeting;
  final Duration left;
  final double progress; // 0..1 from the previous prayer to the next
  final SkyPhase phase;
  final VoidCallback onSettings, onBell, onCity;
  const PrayerHero({
    super.key,
    required this.nextName,
    required this.city,
    required this.hijri,
    required this.greeting,
    required this.left,
    required this.progress,
    required this.phase,
    required this.onSettings,
    required this.onBell,
    required this.onCity,
  });

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    final night = phase == SkyPhase.night;
    final soon = left.inSeconds > 0 && left.inMinutes < 15;
    return Container(
      color: heroFrame,
      child: Stack(children: [
        Positioned.fill(child: CustomPaint(painter: StarPattern(C.goldSoft.withValues(alpha: 0.05), step: 40, radius: 11))),
        Padding(
      padding: EdgeInsets.fromLTRB(S.lg, top + S.sm, S.lg, 46),
      child: Column(children: [
        // Brand, greeting and the bell (as before), on the dark frame.
        Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('صدقة جارية', style: TextStyle(fontFamily: F.serif, fontWeight: FontWeight.w700, fontSize: 24, color: Colors.white, height: 1.3)),
              Text('أجرٌ لا ينقطع · $greeting', style: const TextStyle(color: C.onPrimaryMuted, fontSize: 12)),
            ]),
          ),
          _RoundIcon(Icons.notifications_none_rounded, onBell, ring: true),
        ]),
        const SizedBox(height: S.sm),
        Row(children: [
          const Icon(Icons.nightlight_round, size: 15, color: C.gold),
          const SizedBox(width: 5),
          Expanded(child: Text(hijri, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 12.5))),
          GestureDetector(
            onTap: onCity,
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Text(city, style: const TextStyle(color: Colors.white, fontSize: 12.5)),
              const SizedBox(width: 4),
              const Icon(Icons.near_me_rounded, size: 15, color: C.gold),
            ]),
          ),
        ]),
        const SizedBox(height: S.md),
        // The arch opens up when the page appears.
        TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: const Duration(milliseconds: 900),
          curve: Curves.easeOutBack,
          builder: (_, v, child) => Opacity(opacity: v.clamp(0.0, 1.0), child: Transform.scale(scale: 0.9 + 0.1 * v, child: child)),
          child: AspectRatio(
          aspectRatio: 1.02,
          child: ClipPath(
            clipper: ArchClipper(),
            child: Stack(fit: StackFit.expand, children: [
              DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: _skies[phase]!))),
              if (phase != SkyPhase.day)
                for (var g = 0; g < 3; g++)
                  Loop(
                    period: Duration(milliseconds: 2600 + g * 800),
                    delay: Duration(milliseconds: g * 500),
                    builder: (_, v, _) => Opacity(opacity: 1 - 0.75 * v, child: CustomPaint(painter: _Stars(group: g))),
                  ),
              if (phase != SkyPhase.day) const _ShootingStar(),
              CustomPaint(painter: _SunArc(progress: progress.clamp(0.0, 1.0), moon: night)),
              _Sun(progress: progress.clamp(0.0, 1.0), moon: night),
              const Align(alignment: Alignment.bottomCenter, child: FractionallySizedBox(heightFactor: 0.42, widthFactor: 1, child: CustomPaint(painter: MosquePainter()))),
              Align(
                alignment: Alignment.bottomCenter,
                child: FractionallySizedBox(
                  heightFactor: 0.42,
                  widthFactor: 1,
                  child: Loop(period: const Duration(milliseconds: 3000), delay: const Duration(milliseconds: 300), builder: (_, v, _) => CustomPaint(painter: _Windows(0.45 + 0.5 * v))),
                ),
              ),
              CustomPaint(painter: _ArchStroke()),
              const Align(alignment: Alignment(-0.82, -0.62), child: Swing(degrees: 7, ms: 3800, child: Lantern(size: 20))),
              const Align(alignment: Alignment(0.82, -0.62), child: Swing(degrees: 7, ms: 4300, delayMs: 600, child: Lantern(size: 20))),
              Padding(
                padding: const EdgeInsets.fromLTRB(S.lg, 54, S.lg, 0),
                child: Column(children: [
                  const Text('الصلاة القادمة', style: TextStyle(color: C.onPrimaryMuted, fontSize: 12.5)),
                  Text(nextName, style: const TextStyle(fontFamily: F.serif, fontWeight: FontWeight.w700, fontSize: 38, color: Colors.white, height: 1.35)),
                  Text(soon ? 'اقترب الأذان — تهيّأ للصلاة' : 'متبقٍّ على الأذان', style: TextStyle(color: soon ? C.goldSoft : C.onPrimaryMuted, fontSize: 12.5)),
                  const SizedBox(height: 2),
                  Pulse(
                    active: soon,
                    scale: 1.06,
                    ms: 1400,
                    child: FittedBox(
                      child: Text(
                        countdown(left),
                        textDirection: TextDirection.ltr,
                        style: TextStyle(
                          color: soon ? const Color(0xFFF6D58E) : Colors.white,
                          fontWeight: FontWeight.w700,
                          fontSize: 46,
                          height: 1.25,
                          letterSpacing: 1.5,
                          fontFeatures: const [FontFeature.tabularFigures()],
                          shadows: [Shadow(color: soon ? const Color(0xA6F2B860) : const Color(0x59000000), blurRadius: soon ? 18 : 14, offset: const Offset(0, 2))],
                        ),
                      ),
                    ),
                  ),
                ]),
              ),
              Align(
                alignment: const Alignment(0, 0.93),
                child: Material(
                  color: Colors.black.withValues(alpha: 0.28),
                  clipBehavior: Clip.antiAlias,
                  shape: StadiumBorder(side: BorderSide(color: Colors.white.withValues(alpha: 0.18))),
                  child: Stack(children: [
                    const Shine(everyMs: 5000, delayMs: 2000, opacity: 0.35),
                    InkWell(
                    customBorder: const StadiumBorder(),
                    onTap: onSettings,
                    child: const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Icon(Icons.calendar_view_month_rounded, size: 16, color: Colors.white),
                        SizedBox(width: 6),
                        Text('مواقيت الشهر وأوقات الليل والضحى', style: TextStyle(color: Colors.white, fontSize: 12)),
                      ]),
                    ),
                  ),
                  ]),
                ),
              ),
            ]),
          ),
        ),
        ),
      ]),
        ),
      ]),
    );
  }
}

/// The sun (or moon) with a breathing glow, riding its arc.
class _Sun extends StatelessWidget {
  final double progress;
  final bool moon;
  const _Sun({required this.progress, required this.moon});
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final w = box.maxWidth, h = box.maxHeight;
        final a = math.pi * 2 - math.pi * progress;
        final o = Offset(w / 2 + w * 0.47 * math.cos(a), h * 0.86 + h * 0.25 * math.sin(a));
        final glow = moon ? const Color(0xFFE8EEF2) : const Color(0xFFF2B860);
        return Stack(children: [
          Positioned(
            left: o.dx - 20,
            top: o.dy - 20,
            width: 40,
            height: 40,
            child: Loop(
              period: const Duration(milliseconds: 2600),
              builder: (_, v, _) => Stack(alignment: Alignment.center, children: [
                Container(width: 32 * (1 + 0.35 * v), height: 32 * (1 + 0.35 * v), decoration: BoxDecoration(shape: BoxShape.circle, color: glow.withValues(alpha: 0.18))),
                Container(width: 20 * (1 + 0.15 * v), height: 20 * (1 + 0.15 * v), decoration: BoxDecoration(shape: BoxShape.circle, color: glow.withValues(alpha: 0.35))),
                Container(width: 12, height: 12, decoration: BoxDecoration(shape: BoxShape.circle, color: glow, boxShadow: [BoxShadow(color: glow, blurRadius: 12)])),
              ]),
            ),
          ),
        ]);
      });
}

/// Now and then a streak of light crosses the night sky.
class _ShootingStar extends StatelessWidget {
  const _ShootingStar();
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final w = box.maxWidth, h = box.maxHeight;
        return Loop(
          period: const Duration(milliseconds: 6150),
          reverse: false,
          builder: (_, t, _) {
            final p = ((t * 6150 - 5200) / 950).clamp(0.0, 1.0);
            if (p <= 0 || p >= 1) return const SizedBox.shrink();
            final e = Curves.easeIn.transform(p);
            final fade = p < 0.1 ? p / 0.1 : (p > 0.75 ? (1 - p) / 0.25 : 1.0);
            return Stack(children: [
              Positioned(
                left: w * (0.62 - 0.34 * e),
                top: h * (0.16 + 0.14 * e),
                child: Opacity(
                  opacity: fade,
                  child: Transform.rotate(
                    angle: -0.38,
                    alignment: Alignment.centerLeft,
                    child: Container(
                      width: 70,
                      height: 2,
                      decoration: BoxDecoration(borderRadius: BorderRadius.circular(1), gradient: LinearGradient(colors: [Colors.white, Colors.white.withValues(alpha: 0)])),
                    ),
                  ),
                ),
              ),
            ]);
          },
        );
      });
}

/// The mosque's glowing windows (drawn on the same 42% band as [MosquePainter]).
class _Windows extends CustomPainter {
  final double alpha;
  _Windows(this.alpha);
  @override
  void paint(Canvas c, Size s) {
    final w = s.width, h = s.height;
    final light = Paint()..color = const Color(0xFFF2C46D).withValues(alpha: alpha);
    for (var i = 0; i < 5; i++) {
      final x = w * (0.32 + i * 0.09);
      c.drawRRect(RRect.fromRectAndCorners(Rect.fromLTWH(x - 4, h * 0.70, 8, h * 0.12), topLeft: const Radius.circular(4), topRight: const Radius.circular(4)), light);
    }
  }

  @override
  bool shouldRepaint(covariant _Windows old) => old.alpha != alpha;
}

class _RoundIcon extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  final bool ring;
  const _RoundIcon(this.icon, this.onTap, {this.ring = false});
  @override
  Widget build(BuildContext context) {
    Widget i = Icon(icon, color: Colors.white);
    // A bell gives a little ring every few seconds.
    if (ring) {
      i = Loop(
        period: const Duration(milliseconds: 5040),
        reverse: false,
        child: i,
        builder: (_, t, c) {
          final p = ((t * 5040 - 4500) / 540).clamp(0.0, 1.0);
          final a = p <= 0 || p >= 1 ? 0.0 : math.sin(p * math.pi * 5) * (1 - p) * 0.32;
          return Transform.rotate(angle: a, alignment: Alignment.topCenter, child: c);
        },
      );
    }
    return Material(
      color: Colors.white.withValues(alpha: 0.08),
      shape: const CircleBorder(),
      child: IconButton(onPressed: onTap, icon: i),
    );
  }
}

/// The six times under the arch; tap a prayer once you've prayed it.
class PrayerStrip extends StatelessWidget {
  final PrayerDay day;
  final String? nextKey;
  final List<String> prayed;
  final ValueChanged<String> onToggle;
  const PrayerStrip({super.key, required this.day, required this.nextKey, required this.prayed, required this.onToggle});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: heroFrameLight,
        borderRadius: BorderRadius.circular(R.lg),
        border: Border.all(color: Colors.white.withValues(alpha: 0.10)),
        boxShadow: const [BoxShadow(color: Color(0x33071C24), blurRadius: 18, offset: Offset(0, 8))],
      ),
      child: Row(children: [
        for (final k in ['Fajr', 'Sunrise', 'Dhuhr', 'Asr', 'Maghrib', 'Isha'])
          Expanded(child: _slot(k)),
      ]),
    );
  }

  Widget _slot(String k) {
    final next = k == nextKey, done = prayed.contains(k), sunrise = k == 'Sunrise';
    return GestureDetector(
      onTap: sunrise ? null : () => onToggle(k),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        margin: const EdgeInsets.symmetric(horizontal: 2),
        padding: const EdgeInsets.symmetric(vertical: 9),
        decoration: BoxDecoration(
          color: next ? Colors.white.withValues(alpha: 0.14) : Colors.transparent,
          borderRadius: BorderRadius.circular(R.md),
          border: next ? Border.all(color: C.gold.withValues(alpha: 0.6)) : null,
          boxShadow: next ? [BoxShadow(color: C.gold.withValues(alpha: 0.35), blurRadius: 14)] : null,
        ),
        child: Column(children: [
          Stack(clipBehavior: Clip.none, children: [
            if (next)
              Float(distance: 2.5, ms: 2000, child: Icon(prayerIcon(k), size: 22, color: C.gold))
            else
              Icon(prayerIcon(k), size: 21, color: sunrise ? Colors.white54 : const Color(0xFFE9C987)),
            if (done)
              const PositionedDirectional(
                end: -7,
                top: -5,
                child: Pop(child: CircleAvatar(radius: 7, backgroundColor: C.gold, child: Icon(Icons.check_rounded, size: 11, color: heroFrame))),
              ),
          ]),
          const SizedBox(height: 4),
          Text(prayerNames[k]!, style: TextStyle(fontSize: 11.5, fontWeight: next ? FontWeight.w700 : FontWeight.w400, color: Colors.white)),
          Text(clock(day.t[k]!), style: TextStyle(fontSize: 10.5, color: next ? C.goldSoft : C.onPrimaryMuted)),
        ]),
      ),
    );
  }
}

/// A pointed (Moorish) arch: straight sides, rounded shoulders meeting at a point on top.
class ArchClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size s) => archPath(s);
  @override
  bool shouldReclip(covariant CustomClipper<Path> old) => false;
}

Path archPath(Size s) {
  final w = s.width, h = s.height, r = 26.0;
  final shoulder = h * 0.30;
  return Path()
    ..moveTo(0, h - r)
    ..lineTo(0, shoulder)
    ..cubicTo(0, shoulder * 0.45, w * 0.30, shoulder * 0.30, w * 0.43, shoulder * 0.14)
    ..quadraticBezierTo(w * 0.5, 0, w * 0.57, shoulder * 0.14)
    ..cubicTo(w * 0.70, shoulder * 0.30, w, shoulder * 0.45, w, shoulder)
    ..lineTo(w, h - r)
    ..quadraticBezierTo(w, h, w - r, h)
    ..lineTo(r, h)
    ..quadraticBezierTo(0, h, 0, h - r)
    ..close();
}

class _ArchStroke extends CustomPainter {
  @override
  void paint(Canvas c, Size s) {
    c.drawPath(archPath(s), Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..color = C.gold.withValues(alpha: 0.35));
    // A small finial on the tip.
    c.drawCircle(Offset(s.width / 2, 9), 3, Paint()..color = C.gold.withValues(alpha: 0.7));
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

class _Stars extends CustomPainter {
  final int group;
  const _Stars({this.group = 0});
  @override
  void paint(Canvas c, Size s) {
    final rnd = math.Random(7);
    final p = Paint();
    for (var i = 0; i < 55; i++) {
      final o = Offset(rnd.nextDouble() * s.width, rnd.nextDouble() * s.height * 0.62);
      p.color = Colors.white.withValues(alpha: 0.25 + rnd.nextDouble() * 0.55);
      final r = rnd.nextDouble() * 1.4 + 0.35;
      if (i % 3 == group) c.drawCircle(o, r, p);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

/// The sun (or the moon at night) on a dotted arc, moving from the last prayer to the next.
class _SunArc extends CustomPainter {
  final double progress;
  final bool moon;
  _SunArc({required this.progress, required this.moon});

  @override
  void paint(Canvas c, Size s) {
    final rect = Rect.fromCenter(center: Offset(s.width / 2, s.height * 0.86), width: s.width * 0.94, height: s.height * 0.50);
    final dots = Paint()..color = Colors.white.withValues(alpha: 0.28);
    for (var i = 0; i <= 40; i++) {
      final a = math.pi + math.pi * i / 40;
      c.drawCircle(Offset(rect.center.dx + rect.width / 2 * math.cos(a), rect.center.dy + rect.height / 2 * math.sin(a)), 1.1, dots);
    }
  }

  @override
  bool shouldRepaint(covariant _SunArc old) => old.progress != progress || old.moon != moon;
}

/// A mosque on the horizon: a big dome between two minarets, smaller domes and a low wall.
class MosquePainter extends CustomPainter {
  const MosquePainter();

  @override
  void paint(Canvas c, Size s) {
    final w = s.width, h = s.height;
    final back = Paint()..color = const Color(0xFF06181D).withValues(alpha: 0.55);
    final front = Paint()..color = const Color(0xFF041216).withValues(alpha: 0.92);

    // Distant city line.
    final far = Path()..moveTo(0, h);
    for (var x = 0.0; x <= w; x += w / 14) {
      final y = h * (0.55 + 0.12 * math.sin(x / w * 9));
      far
        ..lineTo(x, y)
        ..lineTo(x + w / 28, y);
    }
    far
      ..lineTo(w, h)
      ..close();
    c.drawPath(far, back);

    void minaret(double x, double top, double width) {
      final body = Rect.fromLTRB(x - width / 2, top + width * 2.2, x + width / 2, h);
      c.drawRect(body, front);
      // Balconies.
      for (final f in [0.38, 0.62]) {
        final y = top + (h - top) * f;
        c.drawRect(Rect.fromLTRB(x - width * 0.85, y, x + width * 0.85, y + width * 0.35), front);
      }
      // Pointed cap and crescent tip.
      c.drawPath(
          Path()
            ..moveTo(x - width * 0.7, top + width * 2.3)
            ..quadraticBezierTo(x - width * 0.6, top + width * 0.9, x, top)
            ..quadraticBezierTo(x + width * 0.6, top + width * 0.9, x + width * 0.7, top + width * 2.3)
            ..close(),
          front);
      c.drawLine(Offset(x, top), Offset(x, top - width * 0.9), front..strokeWidth = 1.6);
    }

    void dome(double cx, double base, double r) {
      c.drawPath(
          Path()
            ..moveTo(cx - r, base)
            ..cubicTo(cx - r, base - r * 1.05, cx - r * 0.25, base - r * 1.25, cx, base - r * 1.55)
            ..cubicTo(cx + r * 0.25, base - r * 1.25, cx + r, base - r * 1.05, cx + r, base)
            ..close(),
          front);
      c.drawLine(Offset(cx, base - r * 1.55), Offset(cx, base - r * 1.85), front..strokeWidth = 1.4);
      c.drawCircle(Offset(cx, base - r * 1.92), r * 0.07 + 1, front);
    }

    final base = h * 0.58;
    // Prayer hall.
    c.drawRect(Rect.fromLTRB(w * 0.22, base, w * 0.78, h), front);
    c.drawRect(Rect.fromLTRB(w * 0.05, h * 0.80, w * 0.95, h), front);
    dome(w * 0.5, base + 2, w * 0.16);
    dome(w * 0.31, base + h * 0.06, w * 0.065);
    dome(w * 0.69, base + h * 0.06, w * 0.065);
    minaret(w * 0.13, h * 0.02, w * 0.026);
    minaret(w * 0.87, h * 0.02, w * 0.026);
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}
