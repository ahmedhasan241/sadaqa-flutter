import 'dart:math' as math;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../services/store.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../widgets/kids_ui.dart';
import '../widgets/motion.dart';
import '../widgets/ui.dart';

/// «سبّح مع نور»: the dhikr after prayer for children — سبحان الله ٣٣، الحمد لله ٣٣، الله أكبر ٣٣،
/// then «لا إله إلا الله وحده لا شريك له…» to make a hundred (Muslim 597). A ring of 33 beads lights
/// up with each tap; finishing earns one star a day (Store kidsTasbih, a list of dates).

const _steps = <(String, int, Color)>[
  ('سبحان الله', 33, Color(0xFF3FA37A)),
  ('الحمد لله', 33, Color(0xFF3A86A8)),
  ('الله أكبر', 33, Color(0xFF8E6BC4)),
  ('لا إله إلا الله وحده لا شريك له، له الملك وله الحمد، وهو على كل شيء قدير', 1, Color(0xFFE0893A)),
];

class KidsTasbihScreen extends StatefulWidget {
  const KidsTasbihScreen({super.key});
  @override
  State<KidsTasbihScreen> createState() => _KidsTasbihScreenState();
}

class _KidsTasbihScreenState extends State<KidsTasbihScreen> with SingleTickerProviderStateMixin {
  late final AnimationController tap = AnimationController(vsync: this, duration: const Duration(milliseconds: 380));
  int step = 0, count = 0, burst = 0;
  bool done = false, doneToday = false;

  @override
  void initState() {
    super.initState();
    Store.get<List>('kidsTasbih', []).then((v) => mounted ? setState(() => doneToday = v.contains(dateKey())) : null);
  }

  @override
  void dispose() {
    tap.dispose();
    super.dispose();
  }

  Future<void> _tap() async {
    final (_, n, _) = _steps[step];
    // Ignore taps while one set is finishing and the next is sliding in.
    if (done || count >= n) return;
    tap.forward(from: 0);
    setState(() => count++);
    if (count < n) {
      HapticFeedback.selectionClick();
      return;
    }
    HapticFeedback.mediumImpact();
    setState(() => burst++);
    if (step + 1 < _steps.length) {
      await Future.delayed(const Duration(milliseconds: 650));
      if (!mounted) return;
      setState(() {
        step++;
        count = 0;
      });
      return;
    }
    // All one hundred said.
    setState(() => done = true);
    final days = [for (final x in await Store.get<List>('kidsTasbih', [])) '$x'];
    final first = !days.contains(dateKey());
    if (first) {
      days.add(dateKey());
      await Store.set('kidsTasbih', days.length > 400 ? days.sublist(days.length - 400) : days);
    }
    if (!mounted) return;
    setState(() => doneToday = true);
    await celebrate(
      context,
      title: 'ما شاء الله! أتممتَ المئة',
      message: first ? 'قلتَ أذكار ما بعد الصلاة كاملة، فأخذتَ نجمة اليوم ⭐' : 'أحسنت! سبّح كل يوم بعد الصلاة.',
      stars: first ? 1 : 0,
      button: 'الحمد لله',
    );
  }

  void _restart() => setState(() {
        step = 0;
        count = 0;
        done = false;
      });

  @override
  Widget build(BuildContext context) {
    final (text, n, color) = _steps[step];
    final total = _steps.take(step).fold<int>(0, (a, s) => a + s.$2) + count;
    return AppPage(title: 'سبّح مع نور', children: [
      KidsHello(done ? 'أحسنت يا بطل! هكذا نسبّح بعد كل صلاة 🤲' : 'اضغط على الدائرة الكبيرة مع كل تسبيحة، وأنا أعدّ معك!', mood: done ? NoorMood.cheer : NoorMood.happy),
      // The words to say now, sliding in as each set begins.
      AnimatedSwitcher(
        duration: const Duration(milliseconds: 420),
        transitionBuilder: (child, a) => FadeTransition(opacity: a, child: SlideTransition(position: Tween(begin: const Offset(0, 0.3), end: Offset.zero).animate(CurvedAnimation(parent: a, curve: Curves.easeOutBack)), child: child)),
        child: Container(
          key: ValueKey(step),
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: S.md, vertical: S.md),
          decoration: BoxDecoration(color: Color.alphaBlend(color.withValues(alpha: C.dark ? 0.22 : 0.1), C.card), borderRadius: BorderRadius.circular(R.xl), border: Border.all(color: color.withValues(alpha: 0.6), width: 2)),
          child: Column(children: [
            Text(text, textAlign: TextAlign.center, style: serifStyle.copyWith(fontSize: n == 1 ? 21 : 32, height: 1.7, color: kidInk(color), fontWeight: FontWeight.w700)),
            Text(n == 1 ? 'مرة واحدة لتكتمل المئة' : arCount(n, const Noun('مرة', 'مرتين', 'مرات', 'مرة')), style: TextStyle(color: C.muted, fontWeight: FontWeight.w700, fontSize: 13.5)),
          ]),
        ),
      ),
      // The bead ring with the big button in the middle.
      Center(
        child: LayoutBuilder(builder: (context, box) {
          final size = math.min(box.maxWidth, 330.0);
          return SizedBox(
            width: size,
            height: size,
            child: Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
              AnimatedBuilder(
                animation: tap,
                builder: (_, _) => CustomPaint(size: Size.square(size), painter: _Beads(n == 1 ? 1 : n, count, color, tap.value, C.dark)),
              ),
              Semantics(
                button: true,
                label: '$text، ${toAr(count)} من ${toAr(n)}',
                child: GestureDetector(
                  onTapDown: (_) => _tap(),
                  child: AnimatedBuilder(
                    animation: tap,
                    builder: (_, child) => Transform.scale(scale: 1 - math.sin(tap.value * math.pi) * 0.07, child: child),
                    child: Container(
                      width: size * 0.56,
                      height: size * 0.56,
                      decoration: BoxDecoration(
                        color: kidFace(color),
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 6),
                        boxShadow: [BoxShadow(color: Color.lerp(color, Colors.black, 0.3)!, offset: const Offset(0, 6)), BoxShadow(color: color.withValues(alpha: 0.35), blurRadius: 24)],
                      ),
                      alignment: Alignment.center,
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        AnimatedSwitcher(
                          duration: const Duration(milliseconds: 180),
                          transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
                          child: Text(toAr(count), key: ValueKey('$step-$count'), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 58, height: 1.2)),
                        ),
                        Text('من ${toAr(n)}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 15)),
                      ]),
                    ),
                  ),
                ),
              ),
              Celebration(trigger: burst, count: 22, spread: size * 0.55),
            ]),
          );
        }),
      ),
      // Where we are in the hundred.
      Row(children: [
        for (final (i, s) in _steps.indexed) ...[
          if (i > 0) const SizedBox(width: 6),
          Expanded(
            flex: s.$2 == 1 ? 1 : 3,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              height: 10,
              decoration: BoxDecoration(color: i < step || done ? s.$3 : (i == step ? s.$3.withValues(alpha: 0.45) : C.border), borderRadius: BorderRadius.circular(99)),
            ),
          ),
        ],
      ]),
      Text('${toAr(total)} من ١٠٠ · ${doneToday ? 'أخذتَ نجمة اليوم ⭐' : 'أتمم المئة لتأخذ نجمة اليوم'}', textAlign: TextAlign.center, style: TextStyle(color: C.muted, fontWeight: FontWeight.w700)),
      if (done) KidButton('سبّح مرة أخرى', icon: Icons.replay_rounded, color: const Color(0xFF3FA37A), onTap: _restart),
      Container(
        padding: const EdgeInsets.all(S.md),
        decoration: BoxDecoration(color: C.goldSoft, borderRadius: BorderRadius.circular(R.lg)),
        child: Text(
          'للوالدين: قال النبي ﷺ: «من سبّح الله في دبر كل صلاة ثلاثًا وثلاثين، وحمد الله ثلاثًا وثلاثين، وكبّر الله ثلاثًا وثلاثين… وقال تمام المئة: لا إله إلا الله وحده لا شريك له، له الملك وله الحمد وهو على كل شيء قدير، غُفرت خطاياه وإن كانت مثل زبد البحر» (رواه مسلم).',
          style: TextStyle(fontSize: 13.5, height: 1.8, color: C.text),
        ),
      ),
    ]);
  }
}

/// 33 (or fewer) beads around a ring; the said ones glow, the newest one pops.
class _Beads extends CustomPainter {
  final int n, count;
  final Color color;
  final double pop;
  final bool dark;
  _Beads(this.n, this.count, this.color, this.pop, this.dark);

  @override
  void paint(Canvas canvas, Size s) {
    final c = s.center(Offset.zero);
    final r = s.width * 0.42;
    canvas.drawCircle(c, r, Paint()
      ..color = color.withValues(alpha: 0.25)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5);
    final bead = n == 1 ? s.width * 0.05 : math.min(s.width * 0.034, math.pi * r / n * 0.8);
    final off = Paint()..color = dark ? const Color(0xFF4A4A4A) : const Color(0xFFE6E1D8);
    final on = Paint()..color = const Color(0xFFF2B01E);
    final rim = Paint()
      ..color = const Color(0xFFC98A0E)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    for (var i = 0; i < n; i++) {
      // Start at the top and go round the way Arabic reads: right to left (anticlockwise).
      final a = -math.pi / 2 - 2 * math.pi * i / n;
      final p = c + Offset(math.cos(a), math.sin(a)) * r;
      final lit = i < count;
      final grow = lit && i == count - 1 ? 1 + math.sin(pop * math.pi) * 0.6 : 1.0;
      canvas.drawCircle(p, bead * grow, lit ? on : off);
      if (lit) canvas.drawCircle(p, bead * grow, rim);
    }
  }

  @override
  bool shouldRepaint(covariant _Beads o) => o.count != count || o.pop != pop || o.n != n || o.color != color || o.dark != dark;
}
