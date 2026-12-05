import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import '../services/prayer.dart';
import '../theme.dart';
import '../util/ar.dart';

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
    return Container(
      color: heroFrame,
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
          _RoundIcon(Icons.notifications_none_rounded, onBell),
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
        AspectRatio(
          aspectRatio: 1.02,
          child: ClipPath(
            clipper: ArchClipper(),
            child: Stack(fit: StackFit.expand, children: [
              DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: _skies[phase]!))),
              if (phase != SkyPhase.day) const CustomPaint(painter: _Stars()),
              CustomPaint(painter: _SunArc(progress: progress.clamp(0.0, 1.0), moon: night)),
              const Align(alignment: Alignment.bottomCenter, child: FractionallySizedBox(heightFactor: 0.42, widthFactor: 1, child: CustomPaint(painter: MosquePainter()))),
              CustomPaint(painter: _ArchStroke()),
              Padding(
                padding: const EdgeInsets.fromLTRB(S.lg, 54, S.lg, 0),
                child: Column(children: [
                  const Text('الصلاة القادمة', style: TextStyle(color: C.onPrimaryMuted, fontSize: 12.5)),
                  Text(nextName, style: const TextStyle(fontFamily: F.serif, fontWeight: FontWeight.w700, fontSize: 38, color: Colors.white, height: 1.35)),
                  const Text('متبقٍّ على الأذان', style: TextStyle(color: C.onPrimaryMuted, fontSize: 12.5)),
                  const SizedBox(height: 2),
                  FittedBox(
                    child: Text(
                      countdown(left),
                      textDirection: TextDirection.ltr,
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 46, height: 1.25, letterSpacing: 1.5, fontFeatures: [FontFeature.tabularFigures()]),
                    ),
                  ),
                ]),
              ),
              Align(
                alignment: const Alignment(0, 0.93),
                child: Material(
                  color: Colors.black.withValues(alpha: 0.28),
                  shape: StadiumBorder(side: BorderSide(color: Colors.white.withValues(alpha: 0.18))),
                  child: InkWell(
                    customBorder: const StadiumBorder(),
                    onTap: onSettings,
                    child: const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Icon(Icons.tune_rounded, size: 16, color: Colors.white),
                        SizedBox(width: 6),
                        Text('إعدادات أوقات الصلاة والتنبيهات', style: TextStyle(color: Colors.white, fontSize: 12)),
                      ]),
                    ),
                  ),
                ),
              ),
            ]),
          ),
        ),
      ]),
    );
  }
}

class _RoundIcon extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  const _RoundIcon(this.icon, this.onTap);
  @override
  Widget build(BuildContext context) => Material(
        color: Colors.white.withValues(alpha: 0.08),
        shape: const CircleBorder(),
        child: IconButton(onPressed: onTap, icon: Icon(icon, color: Colors.white)),
      );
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
        ),
        child: Column(children: [
          Stack(clipBehavior: Clip.none, children: [
            Icon(prayerIcon(k), size: 21, color: next ? C.gold : (sunrise ? Colors.white54 : const Color(0xFFE9C987))),
            if (done)
              const PositionedDirectional(
                end: -7,
                top: -5,
                child: CircleAvatar(radius: 7, backgroundColor: C.gold, child: Icon(Icons.check_rounded, size: 11, color: heroFrame)),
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
  const _Stars();
  @override
  void paint(Canvas c, Size s) {
    final rnd = math.Random(7);
    final p = Paint();
    for (var i = 0; i < 55; i++) {
      final o = Offset(rnd.nextDouble() * s.width, rnd.nextDouble() * s.height * 0.62);
      p.color = Colors.white.withValues(alpha: 0.25 + rnd.nextDouble() * 0.55);
      c.drawCircle(o, rnd.nextDouble() * 1.3 + 0.3, p);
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
    // RTL: the day moves from the right (east on the reader's side) to the left.
    final a = math.pi * 2 - math.pi * progress;
    final o = Offset(rect.center.dx + rect.width / 2 * math.cos(a), rect.center.dy + rect.height / 2 * math.sin(a));
    final glow = moon ? const Color(0xFFE8EEF2) : const Color(0xFFF2B860);
    c.drawCircle(o, 16, Paint()..color = glow.withValues(alpha: 0.18));
    c.drawCircle(o, 10, Paint()..color = glow.withValues(alpha: 0.35));
    c.drawCircle(o, 6, Paint()..color = glow);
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
    // Arched windows glowing softly.
    final light = Paint()..color = const Color(0xFFF2C46D).withValues(alpha: 0.55);
    for (var i = 0; i < 5; i++) {
      final x = w * (0.32 + i * 0.09);
      c.drawRRect(RRect.fromRectAndCorners(Rect.fromLTWH(x - 4, h * 0.70, 8, h * 0.12), topLeft: const Radius.circular(4), topRight: const Radius.circular(4)), light);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}
