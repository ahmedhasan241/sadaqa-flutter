import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/services.dart';
import 'package:flutter_compass/flutter_compass.dart';
import 'package:material_ui/material_ui.dart';
import '../routes.dart';
import '../services/prayer.dart';
import '../services/sun_qibla.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../widgets/motion.dart';
import '../widgets/ui.dart';
import 'kin_tools.dart' show fullDateLabel;
import 'settings.dart';

const _kaaba = (lat: 21.4225, lng: 39.8262);

/// Great-circle distance to the Kaaba in km.
int distanceToKaaba(double lat, double lng) {
  const r = math.pi / 180;
  final a = math.pow(math.sin((_kaaba.lat - lat) * r / 2), 2) + math.cos(lat * r) * math.cos(_kaaba.lat * r) * math.pow(math.sin((_kaaba.lng - lng) * r / 2), 2);
  return (6371 * 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a))).round();
}

/// Live qibla compass: the dial turns with the phone, the Kaaba sits on the dial at the qibla
/// bearing, and the screen says how far to turn (right / left) until it reaches the top.
class QiblaScreen extends StatefulWidget {
  const QiblaScreen({super.key});
  @override
  State<QiblaScreen> createState() => _QiblaScreenState();
}

class _QiblaScreenState extends State<QiblaScreen> {
  City? city;
  double? heading;
  double dialTurns = 0; // cumulative, so the dial never spins the long way round 0°/360°
  double? accuracy;
  bool aligned = false, noSensor = false;
  StreamSubscription<CompassEvent>? sub;

  @override
  void initState() {
    super.initState();
    _loadCity();
    Prayer.changed.addListener(_loadCity);
    final events = FlutterCompass.events;
    if (events == null) {
      noSensor = true;
    } else {
      sub = events.listen((e) {
        final h = e.heading;
        if (h == null || !mounted) return;
        final prev = heading;
        var d = 0.0;
        if (prev != null) d = ((h - prev + 540) % 360) - 180;
        setState(() {
          dialTurns = prev == null ? -h / 360 : dialTurns - d / 360;
          heading = (h + 360) % 360;
          accuracy = e.accuracy;
        });
        _checkAligned();
      }, onError: (_) => mounted ? setState(() => noSensor = true) : null);
      // No reading within a few seconds → treat as no compass (desktop, some tablets).
      Future.delayed(const Duration(seconds: 4), () {
        if (mounted && heading == null) setState(() => noSensor = true);
      });
    }
  }

  Future<void> _loadCity() async {
    final c = await Prayer.city();
    if (mounted) setState(() => city = c);
  }

  void _checkAligned() {
    final c = city, h = heading;
    if (c == null || h == null) return;
    final now = _delta(Prayer.qibla(c), h).abs() < 4;
    if (now && !aligned) HapticFeedback.heavyImpact();
    if (now != aligned) setState(() => aligned = now);
  }

  /// How far to turn: positive = clockwise (to the right).
  double _delta(double qibla, double h) => ((qibla - h + 540) % 360) - 180;

  @override
  void dispose() {
    Prayer.changed.removeListener(_loadCity);
    sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = city;
    if (c == null) return const LoadingPage();
    final qibla = Prayer.qibla(c);
    final h = heading;
    final live = h != null;
    final delta = live ? _delta(qibla, h) : 0.0;
    final km = distanceToKaaba(c.lat, c.lng);

    final (String head, String hint) = !live
        ? (noSensor ? 'البوصلة غير متاحة' : 'جارٍ تشغيل البوصلة…', noSensor ? 'وجّه أعلى الهاتف إلى ${toAr(qibla.round())}° من الشمال باستخدام أي بوصلة' : 'ثبّت الهاتف مستويًا لحظة')
        : aligned
            ? ('أنت متجه إلى القبلة', 'تقبّل الله صلاتك')
            : (delta > 0 ? 'استدر يمينًا ${toAr(delta.abs().round())}°' : 'استدر يسارًا ${toAr(delta.abs().round())}°', 'حتى تصل الكعبة إلى السهم في الأعلى');

    return Scaffold(
      backgroundColor: aligned ? const Color(0xFF0B3D33) : const Color(0xFF0E1F2E),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        foregroundColor: Colors.white,
        title: const Text('اتجاه القبلة', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
      ),
      body: Stack(children: [
        Positioned.fill(child: CustomPaint(painter: StarPattern(Colors.white.withValues(alpha: 0.04)))),
        ListView(padding: const EdgeInsets.fromLTRB(S.lg, 0, S.lg, S.xl), children: [
          // Location chip
          Center(
            child: GestureDetector(
              onTap: () async {
                await go(context, const SettingsScreen());
                _loadCity();
              },
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(99)),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.location_on_rounded, color: C.goldOnDark, size: 18),
                  const SizedBox(width: 4),
                  Text(c.name, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                  const SizedBox(width: 6),
                  const Icon(Icons.edit_rounded, color: Colors.white54, size: 14),
                ]),
              ),
            ),
          ),
          const SizedBox(height: S.lg),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 250),
            child: Column(key: ValueKey(head), children: [
              Text(head, textAlign: TextAlign.center, style: TextStyle(color: aligned ? C.goldOnDark : Colors.white, fontWeight: FontWeight.w700, fontSize: 24)),
              Text(hint, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70, fontSize: 14)),
            ]),
          ),
          const SizedBox(height: S.lg),
          LayoutBuilder(builder: (_, cs) {
            final size = math.min(cs.maxWidth, 360.0);
            return Center(
              child: SizedBox(
                width: size,
                height: size + 24,
                child: Stack(alignment: Alignment.topCenter, children: [
                  // Fixed pointer: the direction the top of the phone faces.
                  Positioned(
                    top: 0,
                    child: Icon(Icons.arrow_drop_down_rounded, size: 46, color: aligned ? C.goldOnDark : Colors.white),
                  ),
                  Positioned(
                    top: 24,
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 400),
                      width: size,
                      height: size,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        boxShadow: [BoxShadow(color: (aligned ? C.goldOnDark : Colors.black).withValues(alpha: aligned ? 0.55 : 0.35), blurRadius: aligned ? 40 : 24)],
                      ),
                      child: AnimatedRotation(
                        turns: dialTurns,
                        duration: const Duration(milliseconds: 200),
                        child: CustomPaint(painter: _DialPainter(qibla: qibla, aligned: aligned)),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 24 + size / 2 - 30,
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 300),
                      width: 60,
                      height: 60,
                      decoration: BoxDecoration(shape: BoxShape.circle, color: aligned ? C.goldOnDark : const Color(0xFF0E1F2E), border: Border.all(color: C.goldOnDark, width: 2)),
                      child: Icon(aligned ? Icons.check_rounded : Icons.navigation_rounded, color: aligned ? Colors.white : C.goldOnDark, size: 30),
                    ),
                  ),
                ]),
              ),
            );
          }),
          const SizedBox(height: S.lg),
          Row(children: [
            _info(Icons.explore_rounded, '${toAr(qibla.round())}°', 'من الشمال'),
            const SizedBox(width: S.sm),
            _info(Icons.straighten_rounded, toAr(km), 'كم إلى الكعبة'),
            const SizedBox(width: S.sm),
            _info(Icons.screen_rotation_alt_rounded, live ? '${toAr(h.round())}°' : '—', 'اتجاه هاتفك'),
          ]),
          const SizedBox(height: S.md),
          if (live && accuracy != null && accuracy! > 25) _tip(Icons.warning_amber_rounded, 'دقة البوصلة ضعيفة — حرّك الهاتف على شكل الرقم ٨ عدة مرات، وابتعد عن المعادن والمغناطيس.'),
          _tip(Icons.info_outline_rounded, 'ضع الهاتف مستويًا على كفّك، وأبعده عن السمّاعات والأجهزة المعدنية. إن بدت البوصلة غير دقيقة فحرّكه على شكل ٨.'),
          SunQiblaSection(lat: c.lat, lng: c.lng),
        ]),
      ]),
    );
  }

  Widget _info(IconData i, String v, String l) => Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: S.md),
          decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(R.md), border: Border.all(color: Colors.white12)),
          child: Column(children: [
            Icon(i, color: C.goldOnDark, size: 20),
            Text(v, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 18)),
            Text(l, style: const TextStyle(color: Colors.white60, fontSize: 11.5)),
          ]),
        ),
      );

  Widget _tip(IconData i, String t) => Padding(
        padding: const EdgeInsets.only(top: S.sm),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(i, color: C.goldOnDark, size: 18),
          const SizedBox(width: S.sm),
          Expanded(child: Text(t, style: const TextStyle(color: Colors.white70, fontSize: 13, height: 1.6))),
        ]),
      );
}

/// «القبلة بالشمس»: today's moments when the sun is in the qibla direction or right behind it, and the two
/// days a year it stands above the Kaaba (services/sun_qibla.dart). Worked out once per place, not on every
/// compass tick.
class SunQiblaSection extends StatefulWidget {
  final double lat, lng;
  final DateTime? now;
  const SunQiblaSection({super.key, required this.lat, required this.lng, this.now});
  @override
  State<SunQiblaSection> createState() => _SunQiblaSectionState();
}

class _SunQiblaSectionState extends State<SunQiblaSection> {
  late DateTime now;
  List<SunQiblaMoment> today = const [];
  ({DateTime day, List<SunQiblaMoment> moments})? next;
  List<DateTime> transits = const [];

  @override
  void initState() {
    super.initState();
    _work();
  }

  @override
  void didUpdateWidget(SunQiblaSection old) {
    super.didUpdateWidget(old);
    if (old.lat != widget.lat || old.lng != widget.lng) _work();
  }

  void _work() {
    now = widget.now ?? DateTime.now();
    today = sunQiblaMoments(widget.lat, widget.lng, now);
    next = today.any((m) => m.at.isAfter(now)) ? null : nextSunQiblaDay(widget.lat, widget.lng, DateTime(now.year, now.month, now.day + 1));
    transits = nextKaabaTransits(now);
  }

  static String _what(SunQiblaKind k) =>
      k == SunQiblaKind.face ? 'الشمس في جهة القبلة: استقبلها، وظلّك خلفك' : 'الشمس خلف القبلة: اجعلها خلفك، فظلّك يشير إلى القبلة';
  static IconData _icon(SunQiblaKind k) => k == SunQiblaKind.face ? Icons.wb_sunny_outlined : Icons.accessibility_new_rounded;

  Widget _label(String t) => Padding(
        padding: const EdgeInsets.only(top: S.md),
        child: Text(t, style: const TextStyle(color: C.goldOnDark, fontWeight: FontWeight.w700, fontSize: 13.5)),
      );

  Widget _row(IconData icon, String head, String text, {bool dim = false}) => Padding(
        padding: const EdgeInsets.only(top: S.sm),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, color: dim ? Colors.white38 : C.goldOnDark, size: 20),
          const SizedBox(width: S.sm),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(head, style: TextStyle(color: dim ? Colors.white54 : Colors.white, fontWeight: FontWeight.w700, fontSize: 15)),
              Text(text, style: TextStyle(color: dim ? Colors.white54 : Colors.white70, fontSize: 13, height: 1.55)),
            ]),
          ),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    const body = TextStyle(color: Colors.white70, fontSize: 13, height: 1.6);
    final n = next;
    return Container(
      margin: const EdgeInsets.only(top: S.lg),
      padding: const EdgeInsets.all(S.md),
      decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(R.md), border: Border.all(color: Colors.white12)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Row(children: [
          Icon(Icons.wb_sunny_rounded, color: C.goldOnDark, size: 22),
          SizedBox(width: S.sm),
          Expanded(child: Text('القبلة بالشمس، بلا بوصلة', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 16))),
        ]),
        const SizedBox(height: S.xs),
        const Text('في هذه الأوقات يدلّك ظلّك، أو ظلّ أي شيء قائم، على القبلة، ولو لم تعمل البوصلة.', style: body),
        if (today.isNotEmpty) ...[
          _label('اليوم'),
          for (final m in today)
            _row(_icon(m.kind), m.at.isAfter(now) ? clock(m.at.toLocal()) : '${clock(m.at.toLocal())}، مضى', _what(m.kind), dim: !m.at.isAfter(now)),
        ] else
          const Padding(
            padding: EdgeInsets.only(top: S.md),
            child: Text('لا تمرّ الشمس اليوم بجهة القبلة ولا خلفها وهي فوق الأفق في مدينتك.', style: body),
          ),
        if (n != null) ...[
          _label('${today.isEmpty ? 'أقرب يوم' : 'التالي'}: ${fullDateLabel(dateKey(n.day))}'),
          for (final m in n.moments) _row(_icon(m.kind), clock(m.at.toLocal()), _what(m.kind)),
        ],
        const Divider(color: Colors.white12, height: S.xl),
        const Row(children: [
          Icon(Icons.mosque_rounded, color: C.goldOnDark, size: 22),
          SizedBox(width: S.sm),
          Expanded(child: Text('تعامد الشمس على الكعبة', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 16))),
        ]),
        const SizedBox(height: S.xs),
        const Text('مرتين في السنة تقف الشمس فوق الكعبة تمامًا، فكل من يراها في تلك اللحظة يستقبلها يستقبل القبلة.', style: body),
        for (final t in transits)
          _row(
            Icons.event_rounded,
            '${fullDateLabel(dateKey(t.toLocal()))}، ${clock(t.toLocal())}',
            sunPosition(t, widget.lat, widget.lng).elevation > 3 ? 'الشمس فوق الأفق عندك وقتها، وجهتها هي القبلة' : 'الشمس تحت الأفق عندك وقتها، فلا تراها من مدينتك',
          ),
        const SizedBox(height: S.md),
        const Text('لا تحدّق في الشمس، يكفيك الظلّ. يُحسب موقع الشمس بمعادلات NOAA الفلكية بدقة دقيقة تقريبًا، والأوقات بتوقيت هاتفك.',
            style: TextStyle(color: Colors.white54, fontSize: 12, height: 1.6)),
      ]),
    );
  }
}

/// The rotating dial: emerald face, degree ticks, Arabic cardinals and the Kaaba at the qibla bearing.
class _DialPainter extends CustomPainter {
  final double qibla;
  final bool aligned;
  _DialPainter({required this.qibla, required this.aligned});

  Offset _at(Offset c, double r, double deg) {
    final a = deg * math.pi / 180;
    return c + Offset(math.sin(a) * r, -math.cos(a) * r);
  }

  void _text(Canvas canvas, String s, Offset at, TextStyle style, double deg) {
    final tp = TextPainter(text: TextSpan(text: s, style: style), textDirection: TextDirection.rtl)..layout();
    canvas.save();
    canvas.translate(at.dx, at.dy);
    canvas.rotate(deg * math.pi / 180);
    tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
    canvas.restore();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2;

    // Face
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = RadialGradient(colors: aligned ? const [Color(0xFF6B8236), Color(0xFF34431A)] : const [Color(0xFF1B3A52), Color(0xFF0D1C29)]).createShader(Rect.fromCircle(center: c, radius: r)),
    );
    canvas.drawCircle(c, r - 2, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..color = C.goldOnDark);
    canvas.drawCircle(c, r - 30, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = C.goldOnDark.withValues(alpha: 0.35));

    // Ticks every 5°, longer every 30°, degrees every 30°.
    for (var d = 0; d < 360; d += 5) {
      final major = d % 30 == 0;
      canvas.drawLine(
        _at(c, r - 8, d.toDouble()),
        _at(c, r - (major ? 22 : 14), d.toDouble()),
        Paint()
          ..strokeWidth = major ? 2.2 : 1
          ..strokeCap = StrokeCap.round
          ..color = Colors.white.withValues(alpha: major ? 0.85 : 0.35),
      );
      if (major && d % 90 != 0) {
        _text(canvas, toAr(d), _at(c, r - 42, d.toDouble()), const TextStyle(color: Colors.white54, fontSize: 11, fontFamily: F.ui), d.toDouble());
      }
    }
    const cardinals = {0: 'ش', 90: 'ق', 180: 'ج', 270: 'غ'};
    cardinals.forEach((d, s) {
      _text(canvas, s, _at(c, r - 44, d.toDouble()), TextStyle(color: d == 0 ? const Color(0xFFFF7A6E) : Colors.white, fontSize: 20, fontWeight: FontWeight.w700, fontFamily: F.ui), d.toDouble());
    });

    // Golden sweep and line from the centre to the Kaaba.
    final k = _at(c, r - 70, qibla);
    canvas.drawLine(c, k, Paint()
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..shader = LinearGradient(colors: [C.goldOnDark.withValues(alpha: 0.1), C.goldOnDark]).createShader(Rect.fromPoints(c, k)));
    canvas.drawArc(Rect.fromCircle(center: c, radius: r - 30), (qibla - 90 - 6) * math.pi / 180, 12 * math.pi / 180, false, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6
      ..color = C.goldOnDark);

    // The Kaaba: black cube with a golden band, upright towards the rim.
    canvas.save();
    canvas.translate(k.dx, k.dy);
    canvas.rotate(qibla * math.pi / 180);
    canvas.drawCircle(Offset.zero, 26, Paint()..color = C.goldOnDark.withValues(alpha: 0.22));
    final cube = RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: 30, height: 32), const Radius.circular(4));
    canvas.drawRRect(cube, Paint()..color = const Color(0xFF111111));
    canvas.drawRect(Rect.fromLTWH(-15, -8, 30, 5), Paint()..color = C.goldOnDark);
    canvas.drawRect(Rect.fromLTWH(-4, 4, 8, 12), Paint()..color = C.goldOnDark.withValues(alpha: 0.75));
    canvas.drawRRect(cube, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..color = C.goldOnDark);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _DialPainter old) => old.qibla != qibla || old.aligned != aligned;
}
