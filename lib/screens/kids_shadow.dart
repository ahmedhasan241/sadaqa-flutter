import 'dart:math' as math;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../widgets/kids_ui.dart';
import '../widgets/motion.dart';
import '../widgets/ui.dart';
import 'kids_games.dart' show saveGameStars;

/// «ظلّ الرسمة» (kids game `shadow`): a dark shadow is shown; pick the colourful drawing it belongs to.
/// Eight rounds, three drawings to choose from and four from the fifth round; 3 / 2 / 1 stars for
/// no mistakes / up to two / more.

const _ink = Color(0xFF3B2A1A), _purple = Color(0xFF8E6BC4), _green = Color(0xFF3FA37A);

/// The drawing (null = the app's brass lantern), its name (said after a right answer) and its colour.
const _things = <(IconData?, String, Color)>[
  (null, 'فانوس', Color(0xFFE0893A)),
  (Icons.mosque_rounded, 'مسجد', Color(0xFF237A57)),
  (Icons.nightlight_round, 'هلال', Color(0xFFE0A93A)),
  (Icons.star_rounded, 'نجمة', Color(0xFFF2B01E)),
  (Icons.wb_sunny_rounded, 'شمس', Color(0xFFF29A1E)),
  (Icons.cloud_rounded, 'غيمة', Color(0xFF6F8FD8)),
  (Icons.local_florist_rounded, 'زهرة', Color(0xFFE06C9F)),
  (Icons.park_rounded, 'شجرة', Color(0xFF3FA37A)),
  (Icons.cruelty_free_rounded, 'أرنب', Color(0xFFA57B5C)),
  (Icons.flutter_dash_rounded, 'عصفور', Color(0xFF3A86A8)),
  (Icons.bug_report_rounded, 'نملة', Color(0xFF8B5A3C)),
  (Icons.home_rounded, 'بيت', Color(0xFFD45D79)),
  (Icons.landscape_rounded, 'جبل', Color(0xFF7A8B6F)),
  (Icons.favorite_rounded, 'قلب', Color(0xFFD9534F)),
  (Icons.set_meal_rounded, 'سمكة', Color(0xFF2A78A8)),
  (Icons.umbrella_rounded, 'مظلّة', Color(0xFF8E6BC4)),
  (Icons.flight_rounded, 'طائرة', Color(0xFF4AA8D8)),
  (Icons.directions_car_rounded, 'سيارة', Color(0xFFD9534F)),
  (Icons.sailing_rounded, 'قارب', Color(0xFF1F5F7D)),
  (Icons.pedal_bike_rounded, 'درّاجة', Color(0xFF3FA37A)),
  (Icons.key_rounded, 'مفتاح', Color(0xFFC98A0A)),
  (Icons.menu_book_rounded, 'كتاب', Color(0xFF4F9D9A)),
  (Icons.eco_rounded, 'ورقة شجر', Color(0xFF7BAE3F)),
  (Icons.redeem_rounded, 'هدية', Color(0xFFB46CD6)),
  (Icons.lightbulb_rounded, 'مصباح', Color(0xFFE0A93A)),
  (Icons.icecream_rounded, 'مثلّجات', Color(0xFFE06C9F)),
  (Icons.water_drop_rounded, 'قطرة ماء', Color(0xFF4AA8D8)),
  (Icons.emoji_events_rounded, 'كأس', Color(0xFFF2B01E)),
  (Icons.rocket_launch_rounded, 'صاروخ', Color(0xFFD45D79)),
  (Icons.directions_bus_rounded, 'حافلة', Color(0xFFE0893A)),
];

/// One drawing at [size]: a Material icon, or the brass lantern (all in [color] for its shadow).
Widget _glyph(int i, double size, Color color, {bool shadow = false}) {
  final icon = _things[i].$1;
  if (icon != null) return Icon(icon, size: size, color: color);
  return SizedBox(
    width: size,
    height: size,
    child: Center(child: Lantern(size: size / 1.75, color: color, glow: shadow ? color : const Color(0xFFFFE7A3))),
  );
}

class ShadowGame extends StatefulWidget {
  const ShadowGame({super.key});
  @override
  State<ShadowGame> createState() => _ShadowGameState();
}

class _ShadowGameState extends State<ShadowGame> {
  static const rounds = 8;
  final rnd = math.Random();
  int round = 0, mistakes = 0, shake = 0, burst = 0, answer = -1;
  List<int> options = [];
  final wrong = <int>[];
  bool solved = false;

  @override
  void initState() {
    super.initState();
    _deal();
  }

  /// Three drawings to choose from, four from the fifth round; never the same shadow twice in a row.
  void _deal() {
    var a = answer;
    while (a == answer) {
      a = rnd.nextInt(_things.length);
    }
    answer = a;
    final others = ([for (var i = 0; i < _things.length; i++) if (i != a) i]..shuffle(rnd)).take(round < 4 ? 2 : 3);
    options = [a, ...others]..shuffle(rnd);
    wrong.clear();
    solved = false;
  }

  Future<void> _pick(int i) async {
    if (solved || wrong.contains(i)) return;
    if (i != answer) {
      HapticFeedback.heavyImpact();
      setState(() {
        mistakes++;
        wrong.add(i);
        shake++;
      });
      return;
    }
    HapticFeedback.mediumImpact();
    setState(() {
      solved = true;
      burst++;
    });
    await Future.delayed(const Duration(milliseconds: 1100));
    if (!mounted) return;
    if (round + 1 < rounds) {
      setState(() {
        round++;
        _deal();
      });
      return;
    }
    final stars = mistakes == 0 ? 3 : (mistakes <= 2 ? 2 : 1);
    await saveGameStars('shadow', stars);
    if (!mounted) return;
    await celebrate(
      context,
      title: mistakes == 0 ? 'عيونك قوية! بلا أي خطأ' : 'أحسنت! عرفتَ كل الظلال',
      message: mistakes == 0 ? 'ما شاء الله، عرفتَ كل ظلّ من أول مرة.' : 'أخطأتَ ${arCount(mistakes, timesN)}، جرّب مرة أخرى لتأخذ ٣ نجوم.',
      stars: stars,
      button: 'العب مرة أخرى',
    );
    if (mounted) {
      setState(() {
        round = 0;
        mistakes = 0;
        _deal();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final (_, word, color) = _things[answer];
    final still = MediaQuery.of(context).disableAnimations;
    final say = solved ? 'أحسنت! هذا ظلّ $word' : (wrong.isNotEmpty ? 'ليس هذا… انظر إلى شكل الظلّ جيدًا' : 'ظلّ مَن هذا؟ اختر الرسمة التي لها هذا الظلّ');
    return AppPage(title: 'ظلّ الرسمة', children: [
      KidsHello(say, mood: solved ? NoorMood.cheer : (wrong.isNotEmpty ? NoorMood.think : NoorMood.happy)),
      _progress(),
      Container(
        constraints: const BoxConstraints(minHeight: 230),
        padding: const EdgeInsets.symmetric(vertical: S.xl, horizontal: S.md),
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [Color(0xFFFFF6E5), Color(0xFFFDE9C8)], begin: Alignment.topLeft, end: Alignment.bottomRight),
          borderRadius: BorderRadius.circular(R.lg),
          boxShadow: raisedShadow,
        ),
        child: Stack(alignment: Alignment.center, clipBehavior: Clip.none, children: [
          Column(mainAxisSize: MainAxisSize.min, children: [
            Float(
              distance: 6,
              ms: 2600,
              child: AnimatedSwitcher(
                duration: Duration(milliseconds: still ? 0 : 260),
                child: solved
                    ? Pop(key: ValueKey('c$round'), child: _glyph(answer, 132, color))
                    : Opacity(key: ValueKey('s$round'), opacity: 0.88, child: _glyph(answer, 132, _ink, shadow: true)),
              ),
            ),
            const SizedBox(height: S.sm),
            Container(width: 120, height: 12, decoration: BoxDecoration(color: _ink.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(60))),
            AnimatedSize(
              duration: Duration(milliseconds: still ? 0 : 220),
              child: solved
                  ? Padding(
                      padding: const EdgeInsets.only(top: S.sm),
                      child: Pop(key: ValueKey('w$round'), child: Text(word, maxLines: 1, style: TextStyle(color: kidInk(color), fontWeight: FontWeight.w900, fontSize: 24, height: 1.6))),
                    )
                  : const SizedBox(width: double.infinity),
            ),
          ]),
          Celebration(trigger: burst, count: 18, spread: 150),
        ]),
      ),
      LayoutBuilder(builder: (_, box) {
        final four = options.length == 4;
        final w = four ? (box.maxWidth - S.md) / 2 : (box.maxWidth - 2 * S.md) / 3;
        return Wrap(alignment: WrapAlignment.center, spacing: S.md, runSpacing: S.md, children: [
          for (final i in options)
            SizedBox(
              key: ValueKey('$round-$i'),
              width: w,
              height: w,
              child: _Shake(trigger: wrong.contains(i) ? shake : 0, child: _option(i)),
            ),
        ]);
      }),
      Container(
        padding: const EdgeInsets.all(S.md),
        decoration: BoxDecoration(color: Color.alphaBlend(_purple.withValues(alpha: 0.1), C.card), borderRadius: BorderRadius.circular(R.md)),
        child: Row(children: [
          const Icon(Icons.lightbulb_rounded, size: 18, color: _purple),
          const SizedBox(width: S.sm),
          Expanded(child: Text('انظر إلى الحواف والأطراف: الأذن، الذيل، الأجنحة… كلها تظهر في الظلّ.', style: TextStyle(fontSize: 13, height: 1.7, color: C.text))),
        ]),
      ),
    ]);
  }

  Widget _progress() => Row(children: [
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: TweenAnimationBuilder<double>(
              tween: Tween(end: (round + (solved ? 1 : 0)) / rounds),
              duration: const Duration(milliseconds: 380),
              curve: Curves.easeOutCubic,
              builder: (_, v, _) => LinearProgressIndicator(value: v, minHeight: 12, color: _purple, backgroundColor: C.border),
            ),
          ),
        ),
        const SizedBox(width: S.sm),
        Text('${toAr(round + 1)} من ${toAr(rounds)}', style: TextStyle(fontWeight: FontWeight.w900, color: C.muted)),
      ]);

  Widget _option(int i) {
    final (_, name, col) = _things[i];
    final bad = wrong.contains(i);
    final right = solved && i == answer;
    return Semantics(
      button: true,
      label: name,
      child: PressScale(
        scale: 0.94,
        onTap: () => _pick(i),
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 200),
          opacity: bad ? 0.6 : 1,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            decoration: BoxDecoration(
              color: right ? C.doneTint : (bad ? C.roseSoft : C.card),
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: right ? _green : (bad ? C.rose : C.border), width: 2.5),
              boxShadow: cardShadow,
            ),
            child: Stack(children: [
              Center(child: _glyph(i, 58, col)),
              if (right) const PositionedDirectional(top: 6, end: 6, child: Icon(Icons.check_circle_rounded, size: 26, color: _green)),
              if (bad) PositionedDirectional(top: 6, end: 6, child: Icon(Icons.cancel_rounded, size: 26, color: C.rose)),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Shakes its child sideways whenever [trigger] changes to a non-zero value (still when animations are off).
class _Shake extends StatelessWidget {
  final int trigger;
  final Widget child;
  const _Shake({required this.trigger, required this.child});
  @override
  Widget build(BuildContext context) {
    if (trigger == 0 || MediaQuery.of(context).disableAnimations) return child;
    return TweenAnimationBuilder<double>(
      key: ValueKey(trigger),
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 420),
      child: child,
      builder: (_, v, c) => Transform.translate(offset: Offset(math.sin(v * math.pi * 6) * 10 * (1 - v), 0), child: c),
    );
  }
}
