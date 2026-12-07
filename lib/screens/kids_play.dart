import 'dart:math' as math;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../widgets/kids_ui.dart';
import '../widgets/motion.dart';
import '../widgets/ui.dart';
import 'kids_games.dart' show saveGameStars;

/// Two more quick games for the children's corner:
/// «صح ولا غلط؟» — swipe a card right for true or left for false (or tap the buttons), then read why;
/// «عدّ معي» — count the pictures (tap each one to number it) and pick the right number.

const _green = Color(0xFF3FA37A), _red = Color(0xFFD9534F);

Widget _progress(int round, int rounds, bool done, Color color) => Row(children: [
      Expanded(
        child: ClipRRect(
          borderRadius: BorderRadius.circular(99),
          child: TweenAnimationBuilder<double>(
            tween: Tween(end: (round + (done ? 1 : 0)) / rounds),
            duration: const Duration(milliseconds: 380),
            curve: Curves.easeOutCubic,
            builder: (_, v, _) => LinearProgressIndicator(value: v, minHeight: 12, color: color, backgroundColor: C.border),
          ),
        ),
      ),
      const SizedBox(width: S.sm),
      Text('${toAr(round + 1)} من ${toAr(rounds)}', style: TextStyle(fontWeight: FontWeight.w900, color: C.muted)),
    ]);

// ───────────────────────── True or false ─────────────────────────

/// (statement, is it true, why). Only clear, well-known facts; ayat are quoted exactly.
const _facts = <(String, bool, String)>[
  ('نصلّي خمس صلوات في اليوم والليلة.', true, 'الصلوات المفروضة خمس: الفجر والظهر والعصر والمغرب والعشاء.'),
  ('صلاة الفجر أربع ركعات.', false, 'صلاة الفجر ركعتان فقط، والظهر والعصر والعشاء أربع، والمغرب ثلاث.'),
  ('عدد سور القرآن الكريم ١١٤ سورة.', true, 'نعم، أولها سورة الفاتحة وآخرها سورة الناس.'),
  ('أول سورة في المصحف سورة الفاتحة.', true, 'وهي أعظم سورة في القرآن، ونقرؤها في كل ركعة من صلاتنا.'),
  ('آخر سورة في المصحف سورة الناس.', true, 'وكان النبي ﷺ يقرؤها مع الفلق والإخلاص قبل النوم.'),
  ('أركان الإسلام سبعة.', false, 'أركان الإسلام خمسة: الشهادتان، والصلاة، والزكاة، وصوم رمضان، والحج.'),
  ('أركان الإيمان ستة.', true, 'الإيمان بالله، وملائكته، وكتبه، ورسله، واليوم الآخر، والقدر خيره وشره.'),
  ('نزل القرآن في شهر رمضان.', true, 'قال الله تعالى: «شَهْرُ رَمَضَانَ الَّذِي أُنزِلَ فِيهِ الْقُرْآنُ».'),
  ('ليلة القدر خير من ألف شهر.', true, 'قال الله تعالى: «لَيْلَةُ الْقَدْرِ خَيْرٌ مِّنْ أَلْفِ شَهْرٍ».'),
  ('نأكل ونشرب باليد اليسرى.', false, 'نأكل ونشرب باليد اليمنى، كما علّمنا النبي ﷺ.'),
  ('نقول «بسم الله» قبل أن نأكل.', true, 'وإذا نسينا في أوله نقول: «بسم الله أوله وآخره».'),
  ('نقول «بسم الله» بعد أن ننتهي من الأكل.', false, 'نسمّي الله قبل الأكل، وبعد الانتهاء نحمد الله.'),
  ('الكعبة في المدينة المنورة.', false, 'الكعبة في مكة المكرمة داخل المسجد الحرام، وفي المدينة المسجد النبوي.'),
  ('وُلد نبينا محمد ﷺ في مكة.', true, 'وُلد ﷺ في مكة، ثم هاجر إلى المدينة المنورة.'),
  ('نبينا محمد ﷺ هو خاتم الأنبياء.', true, 'لا نبيّ بعده ﷺ، وهو آخر الأنبياء والرسل.'),
  ('إذا عطسنا نقول: الحمد لله.', true, 'ومن يسمعنا يقول: يرحمك الله، ونردّ عليه: يهديكم الله ويصلح بالكم.'),
  ('الوضوء يبدأ بغسل القدمين.', false, 'نبدأ الوضوء بالتسمية وغسل الكفّين، وغسل القدمين يكون في آخره.'),
  ('عيد الفطر يأتي بعد شهر رمضان.', true, 'نفرح بعيد الفطر في أول يوم من شهر شوّال.'),
  ('الحج يكون في شهر رمضان.', false, 'الحج في شهر ذي الحجة، وفيه عيد الأضحى.'),
  ('نصوم في رمضان من الظهر إلى العصر فقط.', false, 'نصوم من طلوع الفجر إلى غروب الشمس، ثم نفطر عند أذان المغرب.'),
  ('صلاة الجمعة تكون يوم السبت.', false, 'صلاة الجمعة يوم الجمعة، وهو خير يوم طلعت عليه الشمس.'),
  ('صنع نوح عليه السلام السفينة بأمر الله.', true, 'فنجّاه الله ومن آمن معه من الطوفان.'),
  ('نجّى الله يونس عليه السلام من بطن الحوت.', true, 'لما دعا ربه: «لَا إِلَٰهَ إِلَّا أَنتَ سُبْحَانَكَ إِنِّي كُنتُ مِنَ الظَّالِمِينَ».'),
  ('رفع إبراهيم وابنه إسماعيل عليهما السلام قواعد الكعبة.', true, 'قال الله تعالى: «وَإِذْ يَرْفَعُ إِبْرَاهِيمُ الْقَوَاعِدَ مِنَ الْبَيْتِ وَإِسْمَاعِيلُ».'),
  ('الملائكة خلقهم الله من نور.', true, 'أخبرنا النبي ﷺ أن الملائكة خُلقوا من نور.'),
  ('الكذب من الأخلاق الحسنة.', false, 'الصدق هو الخلق الحسن، والصدق يهدي إلى البرّ والخير.'),
  ('تبسّمك في وجه أخيك صدقة.', true, 'هكذا علّمنا النبي ﷺ، فالابتسامة عمل طيب نؤجر عليه.'),
  ('نردّ السلام بكلام أقل منه.', false, 'نردّ السلام بأحسن منه أو مثله: «فَحَيُّوا بِأَحْسَنَ مِنْهَا أَوْ رُدُّوهَا».'),
  ('نلبس الحذاء بالقدم اليمنى أولًا.', true, 'ونخلعه باليسرى أولًا، كما علّمنا النبي ﷺ.'),
  ('نرفع أصواتنا ونلعب في المسجد وقت الصلاة.', false, 'المسجد بيت الله، نحافظ على هدوئه ولا نشوّش على المصلّين.'),
  ('برّ الوالدين من أحب الأعمال إلى الله.', true, 'سُئل النبي ﷺ: أي العمل أحب إلى الله؟ فقال: «الصلاة على وقتها، ثم برّ الوالدين».'),
  ('لا بأس أن نؤذي القطط ونحن نلعب.', false, 'لا نؤذي الحيوانات أبدًا، بل نرحمها، وفي سقي كل حيوان أجر.'),
  ('الزكاة ركن من أركان الإسلام.', true, 'يُخرجها الغني من ماله للفقراء والمحتاجين.'),
  ('نترك الصلاة إذا كنا مشغولين باللعب.', false, 'الصلاة أهم من اللعب، نصلّي في وقتها ثم نكمل لعبنا.'),
  ('نأخذ أغراض أصحابنا دون أن نستأذن.', false, 'نستأذن قبل أن نأخذ ما ليس لنا، فهذا من الأمانة والأدب.'),
];

class TrueFalseGame extends StatefulWidget {
  const TrueFalseGame({super.key});
  @override
  State<TrueFalseGame> createState() => _TrueFalseGameState();
}

class _TrueFalseGameState extends State<TrueFalseGame> with SingleTickerProviderStateMixin {
  static const rounds = 10;
  final rnd = math.Random();
  late List<int> order;
  int round = 0, score = 0, burst = 0;
  bool? picked; // the child's answer for this card; null while the card is still up
  double dx = 0, from = 0, to = 0;
  late final AnimationController fly = AnimationController(vsync: this, duration: const Duration(milliseconds: 260))
    ..addListener(() => setState(() => dx = from + (to - from) * Curves.easeOut.transform(fly.value)));

  @override
  void initState() {
    super.initState();
    _reset();
  }

  @override
  void dispose() {
    fly.dispose();
    super.dispose();
  }

  void _reset() {
    order = ([for (var i = 0; i < _facts.length; i++) i]..shuffle(rnd)).take(rounds).toList();
    round = 0;
    score = 0;
    picked = null;
    dx = 0;
  }

  Future<void> _slide(double target) {
    from = dx;
    to = target;
    return fly.forward(from: 0);
  }

  /// Right = «صح», left = «غلط» — the same sides as the two buttons below the card.
  Future<void> _answer(bool saysTrue) async {
    if (picked != null || fly.isAnimating) return;
    HapticFeedback.selectionClick();
    await _slide((saysTrue ? 1 : -1) * MediaQuery.sizeOf(context).width * 1.2);
    if (!mounted) return;
    final right = saysTrue == _facts[order[round]].$2;
    right ? HapticFeedback.mediumImpact() : HapticFeedback.heavyImpact();
    setState(() {
      picked = saysTrue;
      dx = 0;
      if (right) {
        score++;
        burst++;
      }
    });
  }

  Future<void> _next() async {
    if (round + 1 < rounds) {
      setState(() {
        round++;
        picked = null;
      });
      return;
    }
    final stars = score >= 9 ? 3 : (score >= 6 ? 2 : 1);
    await saveGameStars('truefalse', stars);
    if (!mounted) return;
    await celebrate(context, title: score >= 9 ? 'ما شاء الله! بطل المعلومات' : 'أحسنت!', message: 'عرفتَ الجواب الصحيح في ${toAr(score)} من ${toAr(rounds)}.', stars: stars, button: 'العب مرة أخرى');
    if (mounted) setState(_reset);
  }

  void _drag(DragUpdateDetails d) {
    if (picked != null || fly.isAnimating) return;
    setState(() => dx += d.delta.dx);
  }

  void _release(DragEndDetails d) {
    if (picked != null || fly.isAnimating) return;
    final v = d.velocity.pixelsPerSecond.dx;
    if (dx.abs() > 90) {
      _answer(dx > 0);
    } else if (v.abs() > 700) {
      _answer(v > 0);
    } else {
      _slide(0);
    }
  }

  Widget _stamp(String t, Color c, double angle) => Transform.rotate(
        angle: angle,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(10), border: Border.all(color: c, width: 3)),
          child: Text(t, style: TextStyle(color: kidInk(c), fontWeight: FontWeight.w900, fontSize: 20, height: 1.5)),
        ),
      );

  Widget _card(String text, {double lean = 0, bool back = false}) {
    final yes = (lean / 110).clamp(0.0, 1.0), no = (-lean / 110).clamp(0.0, 1.0);
    return Container(
      width: double.infinity,
      height: 250,
      padding: const EdgeInsets.all(S.lg),
      decoration: BoxDecoration(
        color: back ? Color.alphaBlend(const Color(0xFF5468C4).withValues(alpha: 0.10), C.card) : C.card,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: Color.lerp(Color.lerp(C.border, _green, yes), _red, no)!, width: 3),
        boxShadow: raisedShadow,
      ),
      child: back
          ? Center(child: Icon(Icons.help_rounded, size: 70, color: const Color(0xFF5468C4).withValues(alpha: 0.25)))
          : Stack(children: [
              Center(child: Text(text, textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w900, fontSize: 21, height: 1.6, color: C.text))),
              // Dragged right, «صح» shows on the side it leaves behind; dragged left, «غلط».
              PositionedDirectional(top: 0, end: 0, child: Opacity(opacity: yes, child: _stamp('صح ✓', _green, -0.2))),
              PositionedDirectional(top: 0, start: 0, child: Opacity(opacity: no, child: _stamp('غلط ✗', _red, 0.2))),
            ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final f = _facts[order[round]];
    final answered = picked != null, right = answered && picked == f.$2;
    final last = round + 1 >= rounds;
    return AppPage(title: 'صح ولا غلط؟', children: [
      _progress(round, rounds, answered, const Color(0xFF5468C4)),
      KidsHello(
        !answered ? 'اسحب البطاقة يمينًا إذا كانت صحيحة، ويسارًا إذا كانت خطأ!' : (right ? 'أحسنت! إجابتك صحيحة 🌟' : 'لا بأس، تعلّمنا شيئًا جديدًا!'),
        mood: !answered ? NoorMood.think : (right ? NoorMood.cheer : NoorMood.happy),
      ),
      AnimatedSwitcher(
        duration: const Duration(milliseconds: 320),
        transitionBuilder: (c, a) => FadeTransition(opacity: a, child: ScaleTransition(scale: Tween(begin: 0.9, end: 1.0).animate(CurvedAnimation(parent: a, curve: Curves.easeOutBack)), child: c)),
        child: !answered
            ? Column(key: ValueKey('q$round'), children: [
                SizedBox(
                  height: 270,
                  child: Stack(alignment: Alignment.center, clipBehavior: Clip.none, children: [
                    if (!last) Transform.translate(offset: const Offset(0, 22), child: Transform.scale(scale: 0.9, child: _card('', back: true))),
                    GestureDetector(
                      onHorizontalDragUpdate: _drag,
                      onHorizontalDragEnd: _release,
                      child: Transform.translate(
                        offset: Offset(dx, 0),
                        child: Transform.rotate(angle: dx / 900, child: Pop(key: ValueKey(round), child: _card(f.$1, lean: dx))),
                      ),
                    ),
                  ]),
                ),
                const SizedBox(height: S.sm),
                Row(children: [
                  Expanded(child: KidButton('صح', icon: Icons.check_rounded, color: _green, onTap: () => _answer(true))),
                  const SizedBox(width: S.md),
                  Expanded(child: KidButton('غلط', icon: Icons.close_rounded, color: _red, onTap: () => _answer(false))),
                ]),
              ])
            : Column(key: ValueKey('a$round'), children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(S.lg),
                  decoration: BoxDecoration(
                    color: Color.alphaBlend((right ? _green : _red).withValues(alpha: 0.10), C.card),
                    borderRadius: BorderRadius.circular(28),
                    border: Border.all(color: right ? _green : _red, width: 3),
                  ),
                  child: Column(children: [
                    Stack(alignment: Alignment.center, clipBehavior: Clip.none, children: [
                      Pop(child: Icon(right ? Icons.check_circle_rounded : Icons.cancel_rounded, color: right ? _green : _red, size: 66)),
                      Celebration(trigger: burst, count: 16, spread: 120),
                    ]),
                    const SizedBox(height: S.sm),
                    Text(f.$1, textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18, height: 1.6, color: C.text)),
                    const SizedBox(height: S.sm),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 3),
                      decoration: BoxDecoration(color: (f.$2 ? _green : _red).withValues(alpha: 0.15), borderRadius: BorderRadius.circular(99)),
                      child: Text(f.$2 ? 'العبارة صحيحة ✓' : 'العبارة خطأ ✗', style: TextStyle(fontWeight: FontWeight.w900, color: f.$2 ? _green : _red)),
                    ),
                    const SizedBox(height: S.sm),
                    Text(f.$3, textAlign: TextAlign.center, style: bodyStyle.copyWith(color: C.text)),
                  ]),
                ),
                const SizedBox(height: S.md),
                Pop(delayMs: 250, child: KidButton(last ? 'النتيجة' : 'التالي', icon: Icons.arrow_forward_rounded, iconEnd: true, color: const Color(0xFF5468C4), onTap: _next)),
              ]),
      ),
    ]);
  }
}

// ───────────────────────── Count with me ─────────────────────────

/// What to count: the icon, its plural (as in «كم عدد النجوم؟») and its colour.
const _things = <(IconData, String, Color)>[
  (Icons.star_rounded, 'النجوم', Color(0xFFF2B01E)),
  (Icons.nightlight_round, 'الأهلّة', Color(0xFFE0893A)),
  (Icons.set_meal_rounded, 'الأسماك', Color(0xFF3A86A8)),
  (Icons.local_florist_rounded, 'الزهور', Color(0xFFE06C9F)),
  (Icons.favorite_rounded, 'القلوب', Color(0xFFD9534F)),
  (Icons.cloud_rounded, 'الغيوم', Color(0xFF6F8FD8)),
  (Icons.park_rounded, 'الأشجار', Color(0xFF3FA37A)),
  (Icons.cruelty_free_rounded, 'الأرانب', Color(0xFFA57B5C)),
  (Icons.emoji_nature_rounded, 'النحلات', Color(0xFFE5A50A)),
  (Icons.mosque_rounded, 'المساجد', Color(0xFF237A57)),
  (Icons.menu_book_rounded, 'الكتب', Color(0xFF4F9D9A)),
];

const _numberWords = ['واحد', 'اثنان', 'ثلاثة', 'أربعة', 'خمسة', 'ستة', 'سبعة', 'ثمانية', 'تسعة', 'عشرة'];

class CountGame extends StatefulWidget {
  const CountGame({super.key});
  @override
  State<CountGame> createState() => _CountGameState();
}

class _CountGameState extends State<CountGame> {
  static const rounds = 8;
  final rnd = math.Random();
  int round = 0, n = 1, thing = 0, mistakes = 0, burst = 0, shakeKey = 0;
  List<int> options = [];
  final taps = <int>[]; // pictures tapped, in counting order
  int? wrong;
  bool solved = false;

  @override
  void initState() {
    super.initState();
    _deal();
  }

  void _deal() {
    // Small numbers first, then up to ten.
    var k = n;
    while (k == n) {
      k = 1 + rnd.nextInt(round < 3 ? 5 : 10);
    }
    n = k;
    var t = thing;
    while (t == thing) {
      t = rnd.nextInt(_things.length);
    }
    thing = t;
    final near = [for (var d = -3; d <= 3; d++) if (d != 0 && n + d >= 1 && n + d <= 10) n + d]..shuffle(rnd);
    options = [n, ...near.take(2)]..shuffle(rnd);
    taps.clear();
    wrong = null;
    solved = false;
  }

  void _count(int i) {
    if (solved || taps.contains(i)) return;
    HapticFeedback.selectionClick();
    setState(() => taps.add(i));
  }

  Future<void> _pick(int k) async {
    if (solved) return;
    if (k != n) {
      HapticFeedback.heavyImpact();
      setState(() {
        wrong = k;
        mistakes++;
        shakeKey++;
      });
      return;
    }
    HapticFeedback.mediumImpact();
    setState(() {
      solved = true;
      wrong = null;
      burst++;
    });
    await Future.delayed(const Duration(milliseconds: 1400));
    if (!mounted) return;
    if (round + 1 < rounds) {
      setState(() {
        round++;
        _deal();
      });
      return;
    }
    final stars = mistakes <= 1 ? 3 : (mistakes <= 3 ? 2 : 1);
    await saveGameStars('count', stars);
    if (!mounted) return;
    await celebrate(context, title: 'عدّاد ماهر!', message: 'أنهيتَ ${arCount(rounds, const Noun('جولة واحدة', 'جولتين', 'جولات', 'جولة'))}${mistakes == 0 ? ' بلا أي خطأ!' : '.'}', stars: stars, button: 'العب مرة أخرى');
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
    final (icon, plural, color) = _things[thing];
    return AppPage(title: 'عدّ معي', children: [
      _progress(round, rounds, solved, const Color(0xFFE0893A)),
      KidsHello(solved ? 'أحسنت! ${toAr(n)} — ${_numberWords[n - 1]} 🎉' : 'كم عدد $plural؟ اضغط على كل واحدة لتعدّها!', mood: solved ? NoorMood.cheer : NoorMood.think),
      Container(
        key: ValueKey('board$round'),
        padding: const EdgeInsets.all(S.md),
        decoration: BoxDecoration(color: Color.alphaBlend(color.withValues(alpha: 0.08), C.card), borderRadius: BorderRadius.circular(26), border: Border.all(color: color.withValues(alpha: 0.3), width: 2)),
        child: Stack(alignment: Alignment.center, clipBehavior: Clip.none, children: [
          Wrap(alignment: WrapAlignment.center, spacing: 10, runSpacing: 12, children: [
            for (var i = 0; i < n; i++)
              PressScale(
                scale: 0.85,
                onTap: () => _count(i),
                child: Pop(
                  delayMs: i * 90,
                  child: SizedBox(
                    width: 62,
                    height: 62,
                    child: Stack(clipBehavior: Clip.none, children: [
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 220),
                        width: 62,
                        height: 62,
                        decoration: BoxDecoration(color: taps.contains(i) ? color.withValues(alpha: 0.22) : Colors.white, shape: BoxShape.circle, boxShadow: cardShadow),
                        child: Float(distance: 3, ms: 2200 + i * 170, child: Icon(icon, color: color, size: 38)),
                      ),
                      if (taps.contains(i))
                        PositionedDirectional(
                          top: -6,
                          end: -6,
                          child: Pop(
                            child: Container(
                              width: 28,
                              height: 28,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(color: color, shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 2)),
                              child: Text(toAr(taps.indexOf(i) + 1), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 14, height: 1.2)),
                            ),
                          ),
                        ),
                    ]),
                  ),
                ),
              ),
          ]),
          Celebration(trigger: burst, count: 20, spread: 140),
        ]),
      ),
      const SizedBox(height: S.sm),
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        for (final k in options)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: TweenAnimationBuilder<double>(
              key: ValueKey('$round-$k-${wrong == k ? shakeKey : 0}'),
              tween: Tween(begin: 0, end: 1),
              duration: const Duration(milliseconds: 450),
              builder: (_, v, child) => Transform.translate(offset: Offset(wrong == k ? math.sin(v * math.pi * 6) * 8 * (1 - v) : 0, 0), child: child),
              child: PressScale(
                scale: 0.88,
                onTap: () => _pick(k),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  width: 92,
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  decoration: BoxDecoration(
                    color: solved && k == n ? _green : (wrong == k ? _red : const Color(0xFFE0893A)),
                    borderRadius: BorderRadius.circular(24),
                    boxShadow: [BoxShadow(color: solved && k == n ? const Color(0xFF237A57) : (wrong == k ? const Color(0xFFA33A36) : const Color(0xFFB85A22)), offset: const Offset(0, 5))],
                  ),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Text(toAr(k), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 40, height: 1.25)),
                    FittedBox(fit: BoxFit.scaleDown, child: Text(_numberWords[k - 1], maxLines: 1, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 14))),
                  ]),
                ),
              ),
            ),
          ),
      ]),
    ]);
  }
}
