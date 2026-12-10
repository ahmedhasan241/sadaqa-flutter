import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import '../services/prayer.dart';
import '../theme.dart';
import '../util/ar.dart';
import 'live_countdown.dart';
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
  SkyPhase.dawn: [Color(0xFF1F2A45), Color(0xFF3A4266), Color(0xFF6E5468)],
  SkyPhase.day: [Color(0xFF2B3A16), Color(0xFF3F5222), Color(0xFF4F6529)],
  SkyPhase.dusk: [Color(0xFF1E2A22), Color(0xFF3D3F33), Color(0xFF7A4E3A)],
  SkyPhase.night: [Color(0xFF0E1A12), Color(0xFF16261A), Color(0xFF203324)],
};

/// Deep olive around the arch (the frame of the page).
const heroFrame = Color(0xFF263218);
const heroFrameLight = Color(0xFF394A1F);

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

/// The home header: a sky that follows the time of day, the next prayer beside a ring that fills
/// from the last prayer to the next (the countdown inside, the sun or moon riding its edge), and
/// the day's prayers as a timeline to tick — with a nudge for the prayer whose time has come.
class PrayerHero extends StatelessWidget {
  final PrayerDay day;
  final String nextKey, nextName, city, hijri, greeting;
  final DateTime nextAt;
  final Duration left;
  final double progress; // 0..1 from the previous prayer to the next
  final SkyPhase phase;
  final List<String> prayed;
  /// The prayer whose time has come and isn't ticked yet (null when none).
  final String? dueKey;
  final int celebrate;
  final ValueChanged<String> onToggle;
  final VoidCallback onTimes, onBell, onCity, onSearch;
  const PrayerHero({
    super.key,
    required this.day,
    required this.nextKey,
    required this.nextName,
    required this.nextAt,
    required this.city,
    required this.hijri,
    required this.greeting,
    required this.left,
    required this.progress,
    required this.phase,
    required this.prayed,
    required this.dueKey,
    required this.celebrate,
    required this.onToggle,
    required this.onTimes,
    required this.onBell,
    required this.onCity,
    required this.onSearch,
  });

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    final night = phase == SkyPhase.night;
    final soon = left.inSeconds > 0 && left.inMinutes < 15;
    return ClipRRect(
      borderRadius: const BorderRadius.vertical(bottom: Radius.circular(32)),
      child: DecoratedBox(
        decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: _skies[phase]!)),
        child: Stack(children: [
          Positioned.fill(child: CustomPaint(painter: StarPattern(Colors.white.withValues(alpha: 0.035), step: 40, radius: 11))),
          if (phase != SkyPhase.day)
            for (var g = 0; g < 3; g++)
              Positioned.fill(
                child: Loop(
                  period: Duration(milliseconds: 2600 + g * 800),
                  delay: Duration(milliseconds: g * 500),
                  builder: (_, v, _) => Opacity(opacity: 1 - 0.75 * v, child: CustomPaint(painter: _Stars(group: g))),
                ),
              ),
          if (phase != SkyPhase.day) const Positioned.fill(child: _ShootingStar()),
          Padding(
            padding: EdgeInsets.fromLTRB(S.lg, top + S.sm, S.lg, S.md),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                Image.asset('assets/images/mark.png', width: 38, height: 38, semanticLabel: 'شعار غَرْس'),
                const SizedBox(width: S.sm),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Text('غَرْس', style: TextStyle(fontFamily: F.serif, fontWeight: FontWeight.w700, fontSize: 21, color: Colors.white, height: 1.3)),
                    Text(greeting, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: C.onPrimaryMuted, fontSize: 12)),
                  ]),
                ),
                _RoundIcon(Icons.search_rounded, onSearch),
                const SizedBox(width: S.sm),
                _RoundIcon(Icons.notifications_none_rounded, onBell, ring: true),
              ]),
              const SizedBox(height: S.sm),
              Row(children: [
                Flexible(child: _Chip(icon: Icons.nightlight_round, text: hijri)),
                const SizedBox(width: S.sm),
                _Chip(icon: Icons.near_me_rounded, text: city, onTap: onCity),
              ]),
              const SizedBox(height: S.md),
              // The next prayer, beside its ring.
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: 1),
                duration: const Duration(milliseconds: 700),
                curve: Curves.easeOutCubic,
                builder: (_, v, child) => Opacity(opacity: v, child: Transform.translate(offset: Offset(0, 14 * (1 - v)), child: child)),
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(soon ? 'اقترب الأذان، تهيّأ للصلاة' : 'الصلاة القادمة', maxLines: 1, style: TextStyle(color: soon ? const Color(0xFFFFE3CF) : C.onPrimaryMuted, fontSize: 13, fontWeight: FontWeight.w600)),
                      Row(children: [
                        Float(distance: 2.5, ms: 2600, child: Icon(prayerIcon(nextKey), color: C.goldOnDark, size: 28)),
                        const SizedBox(width: S.sm),
                        Flexible(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: AlignmentDirectional.centerStart,
                            child: Text(nextName, style: const TextStyle(fontFamily: F.serif, fontWeight: FontWeight.w700, fontSize: 38, color: Colors.white, height: 1.35)),
                          ),
                        ),
                      ]),
                      Text('الأذان ${clock(nextAt)}', style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w600)),
                      const SizedBox(height: S.sm + 2),
                      _Chip(icon: Icons.calendar_view_month_rounded, text: 'مواقيت اليوم والشهر', onTap: onTimes, strong: true),
                    ]),
                  ),
                  const SizedBox(width: S.sm),
                  Pulse(
                    active: soon,
                    scale: 1.04,
                    ms: 1400,
                    child: SizedBox(
                      width: 158,
                      height: 158,
                      child: Stack(alignment: Alignment.center, children: [
                        const Positioned.fill(child: CustomPaint(painter: _Rosette())),
                        Positioned.fill(child: CustomPaint(painter: _Ring(progress: progress.clamp(0.0, 1.0), soon: soon))),
                        Positioned.fill(child: _RingDot(progress: progress.clamp(0.0, 1.0), moon: night)),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 26),
                          child: Column(mainAxisSize: MainAxisSize.min, children: [
                            const Text('متبقٍّ', style: TextStyle(color: C.onPrimaryMuted, fontSize: 12)),
                            FittedBox(
                              child: LiveCountdown(
                                to: nextAt,
                                format: countdown,
                                textDirection: TextDirection.ltr,
                                style: TextStyle(
                                  color: soon ? const Color(0xFFFFE3CF) : Colors.white,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 27,
                                  height: 1.3,
                                  fontFeatures: const [FontFeature.tabularFigures()],
                                  shadows: const [Shadow(color: Color(0x59000000), blurRadius: 10, offset: Offset(0, 2))],
                                ),
                              ),
                            ),
                            Text('${toAr((progress.clamp(0.0, 1.0) * 100).round())}٪ من الوقت', style: const TextStyle(color: C.onPrimaryMuted, fontSize: 10.5)),
                          ]),
                        ),
                      ]),
                    ),
                  ),
                ]),
              ),
              const SizedBox(height: S.md),
              Stack(clipBehavior: Clip.none, children: [
                PrayerStrip(day: day, nextKey: nextKey, prayed: prayed, onToggle: onToggle),
                Celebration(trigger: celebrate, spread: 150),
              ]),
              const SizedBox(height: S.sm + 2),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 300),
                child: dueKey == null
                    ? const Padding(
                        key: ValueKey('hint'),
                        padding: EdgeInsets.symmetric(vertical: 6),
                        child: Text('اضغط على الصلاة بعد أدائها لتسجيلها', textAlign: TextAlign.center, style: TextStyle(color: C.onFillSoft, fontSize: 12)),
                      )
                    : Center(
                        key: ValueKey(dueKey),
                        child: PressScale(
                          onTap: () => onToggle(dueKey!),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                            decoration: BoxDecoration(
                              color: C.goldOnDark.withValues(alpha: 0.22),
                              borderRadius: BorderRadius.circular(99),
                              border: Border.all(color: C.goldOnDark.withValues(alpha: 0.7)),
                            ),
                            child: Row(mainAxisSize: MainAxisSize.min, children: [
                              Pulse(child: Icon(Icons.check_circle_outline_rounded, color: C.goldOnDark, size: 18)),
                              const SizedBox(width: 6),
                              // Narrow phones and large text: the line shrinks instead of running off the chip.
                              Flexible(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text('حان وقت ${prayerNames[dueKey]}، اضغط هنا إذا صلّيت', maxLines: 1, style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w700)),
                                ),
                              ),
                            ]),
                          ),
                        ),
                      ),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// A small glassy pill in the header (date, place, a link).
class _Chip extends StatelessWidget {
  final IconData icon;
  final String text;
  final VoidCallback? onTap;
  final bool strong;
  const _Chip({required this.icon, required this.text, this.onTap, this.strong = false});
  @override
  Widget build(BuildContext context) {
    final chip = Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: strong ? 0.16 : 0.09),
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: Colors.white.withValues(alpha: strong ? 0.28 : 0.12)),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 14, color: C.goldOnDark),
        const SizedBox(width: 5),
        Flexible(child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600))),
      ]),
    );
    return onTap == null ? chip : PressScale(onTap: onTap, child: chip);
  }
}

/// The ring around the countdown: a faint track with clock ticks, filled in gold.
class _Ring extends CustomPainter {
  final double progress;
  final bool soon;
  _Ring({required this.progress, required this.soon});
  @override
  void paint(Canvas c, Size s) {
    final center = s.center(Offset.zero), r = s.shortestSide / 2 - 10;
    final ticks = Paint()
      ..color = Colors.white.withValues(alpha: 0.22)
      ..strokeWidth = 1.2;
    for (var i = 0; i < 60; i++) {
      final a = -math.pi / 2 + 2 * math.pi * i / 60;
      final inner = r - (i % 5 == 0 ? 15 : 12);
      c.drawLine(center + Offset(math.cos(a), math.sin(a)) * inner, center + Offset(math.cos(a), math.sin(a)) * (r - 9), ticks);
    }
    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7
      ..color = Colors.white.withValues(alpha: 0.13);
    c.drawCircle(center, r, track);
    final arc = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7
      ..strokeCap = StrokeCap.round
      ..color = soon ? const Color(0xFFFFE3CF) : C.goldOnDark;
    c.drawArc(Rect.fromCircle(center: center, radius: r), -math.pi / 2, 2 * math.pi * progress, false, arc);
  }

  @override
  bool shouldRepaint(covariant _Ring old) => old.progress != progress || old.soon != soon;
}

/// The sun (or the moon at night) with a breathing glow at the end of the ring's arc.
class _RingDot extends StatelessWidget {
  final double progress;
  final bool moon;
  const _RingDot({required this.progress, required this.moon});
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final r = box.biggest.shortestSide / 2 - 10;
        final a = -math.pi / 2 + 2 * math.pi * progress;
        final o = Offset(box.maxWidth / 2 + r * math.cos(a), box.maxHeight / 2 + r * math.sin(a));
        final glow = moon ? const Color(0xFFE8EEF2) : const Color(0xFFF2B860);
        return Stack(children: [
          Positioned(
            left: o.dx - 18,
            top: o.dy - 18,
            width: 36,
            height: 36,
            child: Loop(
              period: const Duration(milliseconds: 2600),
              builder: (_, v, _) => Stack(alignment: Alignment.center, children: [
                Container(width: 28 * (1 + 0.3 * v), height: 28 * (1 + 0.3 * v), decoration: BoxDecoration(shape: BoxShape.circle, color: glow.withValues(alpha: 0.2))),
                Container(width: 13, height: 13, decoration: BoxDecoration(shape: BoxShape.circle, color: glow, boxShadow: [BoxShadow(color: glow, blurRadius: 10)])),
              ]),
            ),
          ),
        ]);
      });
}

/// An eight-pointed star (two squares) and a circle, faint behind the ring.
class _Rosette extends CustomPainter {
  const _Rosette();
  @override
  void paint(Canvas c, Size s) {
    final center = s.center(Offset.zero), r = s.shortestSide / 2 - 26;
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = Colors.white.withValues(alpha: 0.08);
    for (final turn in [0.0, math.pi / 4]) {
      final path = Path();
      for (var i = 0; i < 4; i++) {
        final a = turn + math.pi / 4 + i * math.pi / 2;
        final pt = center + Offset(math.cos(a), math.sin(a)) * r;
        i == 0 ? path.moveTo(pt.dx, pt.dy) : path.lineTo(pt.dx, pt.dy);
      }
      c.drawPath(path..close(), p);
    }
    c.drawCircle(center, r * 0.72, p);
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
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
                top: h * (0.10 + 0.10 * e),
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
      color: Colors.white.withValues(alpha: 0.10),
      shape: CircleBorder(side: BorderSide(color: Colors.white.withValues(alpha: 0.12))),
      child: IconButton(onPressed: onTap, icon: i),
    );
  }
}

/// The day's six times as a timeline on glass: ticked prayers in gold, the next one lit, a missed
/// one (its time passed, not ticked) outlined; tap a prayer once you've prayed it.
class PrayerStrip extends StatelessWidget {
  final PrayerDay day;
  final String? nextKey;
  final List<String> prayed;
  final ValueChanged<String> onToggle;
  const PrayerStrip({super.key, required this.day, required this.nextKey, required this.prayed, required this.onToggle});

  static const _keys = ['Fajr', 'Sunrise', 'Dhuhr', 'Asr', 'Maghrib', 'Isha'];

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final now = DateTime.now();
    final reached = _keys.lastIndexWhere((k) => !day.t[k]!.isAfter(now));
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
      ),
      child: LayoutBuilder(builder: (context, box) {
        final w = box.maxWidth, slot = w / _keys.length;
        double cx(int i) => rtl ? w - (i + 0.5) * slot : (i + 0.5) * slot;
        return Stack(children: [
          // The line through the day, gold up to now.
          Positioned(top: 17, left: slot / 2, right: slot / 2, child: Container(height: 2, color: Colors.white.withValues(alpha: 0.14))),
          if (reached > 0)
            Positioned(
              top: 17,
              left: rtl ? cx(reached) : slot / 2,
              right: rtl ? slot / 2 : w - cx(reached),
              child: Container(height: 2, color: C.goldOnDark.withValues(alpha: 0.7)),
            ),
          Row(children: [for (final (i, k) in _keys.indexed) Expanded(child: _slot(k, i <= reached))]),
        ]);
      }),
    );
  }

  Widget _slot(String k, bool passed) {
    final next = k == nextKey, done = prayed.contains(k), sunrise = k == 'Sunrise';
    final missed = passed && !done && !sunrise && !next;
    final Widget dot = AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      width: 36,
      height: 36,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: done ? C.goldOnDark : (next ? const Color(0xFF0E3B45) : const Color(0xFF0B2F38)),
        border: Border.all(
          color: done ? C.goldOnDark : (next ? C.goldOnDark : (missed ? Colors.white54 : Colors.white.withValues(alpha: 0.18))),
          width: next || missed ? 1.6 : 1,
        ),
        boxShadow: next ? [BoxShadow(color: C.goldOnDark.withValues(alpha: 0.45), blurRadius: 14)] : null,
      ),
      child: done
          ? Pop(child: Icon(Icons.check_rounded, size: 20, color: heroFrame))
          : Icon(prayerIcon(k), size: 18, color: next ? C.goldOnDark : (sunrise ? Colors.white38 : Colors.white70)),
    );
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: sunrise ? null : () => onToggle(k),
      child: Column(children: [
        next ? Float(distance: 2, ms: 2000, child: dot) : dot,
        const SizedBox(height: 6),
        Text(prayerNames[k]!, maxLines: 1, style: TextStyle(fontSize: 11.5, fontWeight: next || done ? FontWeight.w800 : FontWeight.w500, color: sunrise ? const Color(0xD9FFFFFF) : Colors.white)),
        Text(clock(day.t[k]!), maxLines: 1, style: TextStyle(fontSize: 10.5, color: next ? const Color(0xFFFFE3CF) : C.onPrimaryMuted)),
      ]),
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
