import 'dart:math' as math;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../routes.dart';
import '../services/store.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../widgets/kids_ui.dart';
import '../widgets/motion.dart';
import '../widgets/ui.dart';
import 'kids_games.dart' show saveGameStars;

/// «حروفي»: the 28 Arabic letters for little ones — each with its name, a word that starts with it
/// (and a picture), and how it looks at the start, middle and end of a word. Letters opened are
/// remembered (Store kidsLettersSeen); «أين الحرف؟» is a quick game that earns stars.

const kidsLetters = <(String, String, String, IconData, Color)>[
  ('ا', 'ألف', 'أرنب', Icons.cruelty_free_rounded, Color(0xFFE0893A)),
  ('ب', 'باء', 'بيت', Icons.home_rounded, Color(0xFF3A86A8)),
  ('ت', 'تاء', 'تلفاز', Icons.tv_rounded, Color(0xFF8E6BC4)),
  ('ث', 'ثاء', 'ثلج', Icons.ac_unit_rounded, Color(0xFF4AA8D8)),
  ('ج', 'جيم', 'جبل', Icons.landscape_rounded, Color(0xFF4F9D9A)),
  ('ح', 'حاء', 'حديقة', Icons.park_rounded, Color(0xFF3FA37A)),
  ('خ', 'خاء', 'خبز', Icons.bakery_dining_rounded, Color(0xFF9E4826)),
  ('د', 'دال', 'دراجة', Icons.pedal_bike_rounded, Color(0xFFD45D79)),
  ('ذ', 'ذال', 'ذهب', Icons.monetization_on_rounded, Color(0xFFE5A50A)),
  ('ر', 'راء', 'ريح', Icons.air_rounded, Color(0xFF6F8FD8)),
  ('ز', 'زاي', 'زهرة', Icons.local_florist_rounded, Color(0xFFE06C9F)),
  ('س', 'سين', 'سيارة', Icons.directions_car_rounded, Color(0xFFD9534F)),
  ('ش', 'شين', 'شمس', Icons.wb_sunny_rounded, Color(0xFFF29B38)),
  ('ص', 'صاد', 'صاروخ', Icons.rocket_launch_rounded, Color(0xFF5468C4)),
  ('ض', 'ضاد', 'ضوء', Icons.lightbulb_rounded, Color(0xFFE0A93A)),
  ('ط', 'طاء', 'طائرة', Icons.flight_rounded, Color(0xFF3A86A8)),
  ('ظ', 'ظاء', 'ظرف', Icons.mail_rounded, Color(0xFFB46CD6)),
  ('ع', 'عين', 'عين', Icons.visibility_rounded, Color(0xFF237A57)),
  ('غ', 'غين', 'غيمة', Icons.cloud_rounded, Color(0xFF6F8FD8)),
  ('ف', 'فاء', 'فانوس', Icons.light_rounded, Color(0xFFC8963E)),
  ('ق', 'قاف', 'قمر', Icons.nightlight_round, Color(0xFF33429A)),
  ('ك', 'كاف', 'كتاب', Icons.menu_book_rounded, Color(0xFF3FA37A)),
  ('ل', 'لام', 'لعبة', Icons.toys_rounded, Color(0xFFE0893A)),
  ('م', 'ميم', 'مسجد', Icons.mosque_rounded, Color(0xFF237A57)),
  ('ن', 'نون', 'نجمة', Icons.star_rounded, Color(0xFFE5A50A)),
  ('ه', 'هاء', 'هاتف', Icons.phone_android_rounded, Color(0xFF5468C4)),
  ('و', 'واو', 'ورقة', Icons.eco_rounded, Color(0xFF4F9D9A)),
  ('ي', 'ياء', 'يد', Icons.back_hand_rounded, Color(0xFFD45D79)),
];

/// Letters that never join the letter after them, so they have no start/middle shapes of their own.
const _nonJoining = {'ا', 'د', 'ذ', 'ر', 'ز', 'و'};
const _zwj = '‍';

class KidsLettersScreen extends StatefulWidget {
  const KidsLettersScreen({super.key});
  @override
  State<KidsLettersScreen> createState() => _KidsLettersScreenState();
}

class _KidsLettersScreenState extends State<KidsLettersScreen> {
  Set<String> seen = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final v = await Store.get<List>('kidsLettersSeen', []);
    if (mounted) setState(() => seen = {for (final x in v) '$x'});
  }

  Future<void> _open(int i) async {
    await go(context, LetterPager(start: i));
    _load();
  }

  @override
  Widget build(BuildContext context) => AppPage(title: 'حروفي', children: [
        KidsHello(seen.length >= kidsLetters.length ? 'تعرّفتَ على كل الحروف، ما شاء الله! العب «أين الحرف؟» لتربح النجوم ⭐' : 'اضغط على أي حرف لتتعرّف عليه وعلى كلمة تبدأ به ✨'),
        Row(children: [
          Expanded(child: KidButton('أين الحرف؟', icon: Icons.sports_esports_rounded, color: const Color(0xFF7BAE3F), onTap: () => go(context, const LetterGame()))),
          const SizedBox(width: S.sm),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: S.md, vertical: 10),
            decoration: BoxDecoration(color: C.goldSoft, borderRadius: BorderRadius.circular(18)),
            child: Text('${toAr(seen.length)} من ${toAr(kidsLetters.length)}', style: TextStyle(fontWeight: FontWeight.w900, color: C.gold, fontSize: 15)),
          ),
        ]),
        LayoutBuilder(builder: (context, box) {
          const gap = 10.0, cols = 4;
          final w = (box.maxWidth - gap * (cols - 1)) / cols;
          return Wrap(spacing: gap, runSpacing: gap, children: [
            for (final (i, l) in kidsLetters.indexed)
              SizedBox(
                width: w,
                height: w,
                child: Pop(
                  delayMs: math.min(i, 16) * 35,
                  child: Semantics(
                    button: true,
                    label: 'حرف ${l.$2}',
                    child: PressScale(
                      scale: 0.9,
                      onTap: () => _open(i),
                      child: Container(
                        decoration: BoxDecoration(
                          color: kidFace(l.$5),
                          borderRadius: BorderRadius.circular(20),
                          boxShadow: [BoxShadow(color: Color.lerp(l.$5, Colors.black, 0.3)!, offset: const Offset(0, 4))],
                        ),
                        child: Stack(children: [
                          Center(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(l.$1, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 38, height: 1.2)),
                            ),
                          ),
                          if (seen.contains(l.$1)) const PositionedDirectional(top: 4, end: 4, child: Icon(Icons.star_rounded, color: Color(0xFFFFE08A), size: 18)),
                        ]),
                      ),
                    ),
                  ),
                ),
              ),
          ]);
        }),
      ]);
}

/// One letter per page; swipe or use the buttons to go through all 28.
class LetterPager extends StatefulWidget {
  final int start;
  const LetterPager({super.key, this.start = 0});
  @override
  State<LetterPager> createState() => _LetterPagerState();
}

class _LetterPagerState extends State<LetterPager> {
  late final PageController pc = PageController(initialPage: widget.start);
  late int page = widget.start;

  @override
  void initState() {
    super.initState();
    _see(widget.start);
  }

  @override
  void dispose() {
    pc.dispose();
    super.dispose();
  }

  Future<void> _see(int i) async {
    final v = {for (final x in await Store.get<List>('kidsLettersSeen', [])) '$x'};
    if (v.add(kidsLetters[i].$1)) await Store.set('kidsLettersSeen', v.toList());
  }

  @override
  Widget build(BuildContext context) {
    final l = kidsLetters[page];
    return Scaffold(
      appBar: AppBar(title: Text('حرف ${l.$2}')),
      body: Column(children: [
        Expanded(
          child: PageView.builder(
            controller: pc,
            itemCount: kidsLetters.length,
            onPageChanged: (i) {
              HapticFeedback.selectionClick();
              setState(() => page = i);
              _see(i);
            },
            itemBuilder: (_, i) => _LetterPage(i: i),
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(S.lg, S.sm, S.lg, S.md + MediaQuery.paddingOf(context).bottom),
          child: Row(children: [
            Expanded(child: KidButton('السابق', icon: Icons.chevron_left_rounded, color: const Color(0xFF8E6BC4), onTap: page == 0 ? null : () => pc.previousPage(duration: const Duration(milliseconds: 380), curve: Curves.easeOutCubic))),
            const SizedBox(width: S.md),
            Expanded(child: KidButton('التالي', icon: Icons.chevron_right_rounded, iconEnd: true, color: const Color(0xFF3FA37A), onTap: page == kidsLetters.length - 1 ? null : () => pc.nextPage(duration: const Duration(milliseconds: 380), curve: Curves.easeOutCubic))),
          ]),
        ),
      ]),
    );
  }
}

class _LetterPage extends StatefulWidget {
  final int i;
  const _LetterPage({required this.i});
  @override
  State<_LetterPage> createState() => _LetterPageState();
}

class _LetterPageState extends State<_LetterPage> {
  int boing = 0;

  @override
  Widget build(BuildContext context) {
    final (l, name, word, icon, color) = kidsLetters[widget.i];
    final joins = !_nonJoining.contains(l);
    final forms = <(String, String)>[
      ('وحده', l),
      if (joins) ('في الأول', '$l$_zwj'),
      if (joins) ('في الوسط', '$_zwj$l$_zwj'),
      ('في الآخر', '$_zwj$l'),
    ];
    return ListView(padding: const EdgeInsets.fromLTRB(S.lg, S.md, S.lg, S.lg), children: [
      // The big letter: tap it and it bounces with a burst of stars.
      Center(
        child: GestureDetector(
          onTap: () {
            HapticFeedback.lightImpact();
            setState(() => boing++);
          },
          child: Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
            TweenAnimationBuilder<double>(
              key: ValueKey(boing),
              tween: Tween(begin: boing == 0 ? 0.6 : 1.25, end: 1),
              duration: const Duration(milliseconds: 800),
              curve: Curves.elasticOut,
              builder: (_, s, child) => Transform.scale(scale: s, child: child),
              child: Container(
                width: 170,
                height: 170,
                decoration: BoxDecoration(
                  color: kidFace(color),
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 6),
                  boxShadow: [BoxShadow(color: color.withValues(alpha: 0.45), blurRadius: 22, offset: const Offset(0, 10))],
                ),
                // Tall line box + fit, so letters with tails (ج ع ي…) stay inside the circle.
                padding: const EdgeInsets.all(26),
                child: FittedBox(child: Text(l, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 92, height: 1.7))),
              ),
            ),
            Celebration(trigger: boing, count: 14, spread: 130),
          ]),
        ),
      ),
      const SizedBox(height: S.md),
      Text('هذا حرف «$name»', textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w900, fontSize: 24, color: C.text)),
      const SizedBox(height: S.lg),
      // A word that starts with it.
      Container(
        padding: const EdgeInsets.all(S.md),
        decoration: BoxDecoration(color: Color.alphaBlend(color.withValues(alpha: C.dark ? 0.22 : 0.1), C.card), borderRadius: BorderRadius.circular(R.xl), border: Border.all(color: color.withValues(alpha: 0.5), width: 2)),
        child: Row(children: [
          Float(distance: 5, child: Container(width: 76, height: 76, decoration: BoxDecoration(color: color, shape: BoxShape.circle), child: Icon(icon, color: Colors.white, size: 42))),
          const SizedBox(width: S.md),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('$name… كما في', style: TextStyle(fontSize: 14, color: C.muted, fontWeight: FontWeight.w700)),
              FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerStart, child: Text(word, maxLines: 1, style: TextStyle(fontWeight: FontWeight.w900, fontSize: 40, color: kidInk(color), height: 1.4))),
            ]),
          ),
        ]),
      ),
      const SizedBox(height: S.lg),
      Text('شكله في الكلمة', textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w900, fontSize: 17, color: C.text)),
      const SizedBox(height: S.sm),
      Row(children: [
        for (final (i, (label, shape)) in forms.indexed) ...[
          if (i > 0) const SizedBox(width: S.sm),
          Expanded(
            child: Pop(
              delayMs: 120 + i * 110,
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: S.sm),
                decoration: BoxDecoration(color: C.card, borderRadius: BorderRadius.circular(18), boxShadow: cardShadow, border: C.dark ? Border.all(color: C.border) : null),
                child: Column(children: [
                  Text(shape, style: TextStyle(fontWeight: FontWeight.w900, fontSize: 40, color: kidInk(color), height: 1.4)),
                  FittedBox(fit: BoxFit.scaleDown, child: Text(label, maxLines: 1, style: TextStyle(fontSize: 12.5, color: C.muted, fontWeight: FontWeight.w700))),
                ]),
              ),
            ),
          ),
        ],
      ]),
    ]);
  }
}

/// «أين الحرف؟»: a letter is shown; pick the picture-word that starts with it. Eight rounds.
class LetterGame extends StatefulWidget {
  const LetterGame({super.key});
  @override
  State<LetterGame> createState() => _LetterGameState();
}

class _LetterGameState extends State<LetterGame> {
  static const rounds = 8;
  final rnd = math.Random();
  late List<int> order;
  int round = 0, mistakes = 0, burst = 0;
  late List<int> options;
  int? wrong;
  bool solved = false;

  @override
  void initState() {
    super.initState();
    _reset();
  }

  void _reset() {
    order = (List.generate(kidsLetters.length, (i) => i)..shuffle(rnd)).take(rounds).toList();
    round = 0;
    mistakes = 0;
    _deal();
  }

  void _deal() {
    final a = order[round];
    final others = (List.generate(kidsLetters.length, (i) => i)..remove(a)..shuffle(rnd)).take(2);
    options = [a, ...others]..shuffle(rnd);
    wrong = null;
    solved = false;
  }

  Future<void> _pick(int i) async {
    if (solved) return;
    if (i == order[round]) {
      HapticFeedback.mediumImpact();
      setState(() {
        solved = true;
        burst++;
      });
      await Future.delayed(const Duration(milliseconds: 900));
      if (!mounted) return;
      if (round + 1 < rounds) {
        setState(() {
          round++;
          _deal();
        });
      } else {
        final stars = mistakes <= 1 ? 3 : (mistakes <= 3 ? 2 : 1);
        await saveGameStars('letters', stars);
        if (!mounted) return;
        await celebrate(context, title: 'أحسنت يا بطل!', message: 'عرفتَ ${arCount(rounds, const Noun('حرفًا واحدًا', 'حرفين', 'حروف', 'حرفًا'))}${mistakes == 0 ? ' بلا أي خطأ!' : '.'}', stars: stars, button: 'العب مرة أخرى');
        if (mounted) setState(_reset);
      }
    } else {
      HapticFeedback.heavyImpact();
      setState(() {
        wrong = i;
        mistakes++;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final (l, name, _, _, color) = kidsLetters[order[round]];
    return AppPage(title: 'أين الحرف؟', children: [
      Row(children: [
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(value: (round + (solved ? 1 : 0)) / rounds, minHeight: 12, color: const Color(0xFF7BAE3F), backgroundColor: C.border),
          ),
        ),
        const SizedBox(width: S.sm),
        Text('${toAr(round + 1)} من ${toAr(rounds)}', style: TextStyle(fontWeight: FontWeight.w900, color: C.muted)),
      ]),
      const KidsHello('أيّ رسمة تبدأ بهذا الحرف؟', mood: NoorMood.think),
      Center(
        child: Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
          Pop(
            key: ValueKey(round),
            child: Container(
              width: 130,
              height: 130,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 5), boxShadow: raisedShadow),
              padding: const EdgeInsets.all(20),
              child: Semantics(label: 'حرف $name', child: FittedBox(child: Text(l, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 70, height: 1.7)))),
            ),
          ),
          Celebration(trigger: burst, count: 16, spread: 120),
        ]),
      ),
      for (final i in options)
        _Choice(
          key: ValueKey('$round-$i'),
          index: i,
          state: solved && i == order[round] ? 1 : (wrong == i ? -1 : 0),
          onTap: () => _pick(i),
        ),
    ]);
  }
}

class _Choice extends StatelessWidget {
  final int index, state; // 1 right, -1 wrong, 0 not picked
  final VoidCallback onTap;
  const _Choice({super.key, required this.index, required this.state, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final (_, _, word, icon, color) = kidsLetters[index];
    final border = state == 1 ? const Color(0xFF3FA37A) : (state == -1 ? const Color(0xFFD9534F) : C.border);
    return TweenAnimationBuilder<double>(
      key: ValueKey(state),
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 450),
      builder: (_, t, child) => Transform.translate(offset: Offset(state == -1 ? math.sin(t * math.pi * 6) * 8 * (1 - t) : 0, 0), child: child),
      child: PressScale(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          padding: const EdgeInsets.all(S.md),
          decoration: BoxDecoration(
            color: state == 1 ? Color.alphaBlend(const Color(0xFF3FA37A).withValues(alpha: 0.15), C.card) : C.card,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: border, width: state == 0 ? 1.5 : 3),
            boxShadow: cardShadow,
          ),
          child: Row(children: [
            Container(width: 58, height: 58, decoration: BoxDecoration(color: color, shape: BoxShape.circle), child: Icon(icon, color: Colors.white, size: 32)),
            const SizedBox(width: S.md),
            Expanded(child: Text(word, style: TextStyle(fontWeight: FontWeight.w900, fontSize: 26, color: C.text, height: 1.4))),
            if (state == 1) const Pop(child: Icon(Icons.check_circle_rounded, color: Color(0xFF3FA37A), size: 32)),
            if (state == -1) const Icon(Icons.cancel_rounded, color: Color(0xFFD9534F), size: 30),
          ]),
        ),
      ),
    );
  }
}

/// «كوّن الكلمة»: a picture, empty boxes for its word, and the word's letters shuffled; tap the
/// letters in order to spell it. Six short words (two to four letters).
/// More short picture-words for «كوّن الكلمة», beside the letters' own words (2–4 letters each).
const _extraWords = <(String, IconData, Color)>[
  ('قلب', Icons.favorite_rounded, Color(0xFFD9534F)),
  ('باب', Icons.door_front_door_rounded, Color(0xFF9E4826)),
  ('ماء', Icons.water_drop_rounded, Color(0xFF4AA8D8)),
  ('سمك', Icons.set_meal_rounded, Color(0xFF3A86A8)),
  ('قطة', Icons.pets_rounded, Color(0xFFE0893A)),
  ('شجرة', Icons.park_rounded, Color(0xFF3FA37A)),
  ('وردة', Icons.local_florist_rounded, Color(0xFFE06C9F)),
  ('نحلة', Icons.emoji_nature_rounded, Color(0xFFE5A50A)),
  ('بحر', Icons.waves_rounded, Color(0xFF2A78A8)),
  ('مظلة', Icons.umbrella_rounded, Color(0xFF8E6BC4)),
  ('كرة', Icons.sports_soccer_rounded, Color(0xFF237A57)),
  ('ساعة', Icons.watch_rounded, Color(0xFF5468C4)),
  ('قلم', Icons.edit_rounded, Color(0xFFD45D79)),
  ('نار', Icons.local_fire_department_rounded, Color(0xFFD9692E)),
];

final _wordPool = <(String, IconData, Color)>[
  for (final l in kidsLetters)
    if (l.$3.length <= 4) (l.$3, l.$4, l.$5),
  ..._extraWords,
];

class WordGame extends StatefulWidget {
  const WordGame({super.key});
  @override
  State<WordGame> createState() => _WordGameState();
}

class _WordGameState extends State<WordGame> {
  static const rounds = 6;
  final rnd = math.Random();
  late List<int> order;
  int round = 0, mistakes = 0, burst = 0, placed = 0, shakeKey = 0;
  List<String> letters = [];
  List<(int, String)> tiles = [];
  final used = <int>{};
  int? shake, hint;

  @override
  void initState() {
    super.initState();
    _reset();
  }

  void _reset() {
    final pool = [for (var i = 0; i < _wordPool.length; i++) i]..shuffle(rnd);
    order = pool.take(rounds).toList();
    round = 0;
    mistakes = 0;
    _deal();
  }

  void _deal() {
    letters = _wordPool[order[round]].$1.split('');
    tiles = [for (final (i, c) in letters.indexed) (i, c)]..shuffle(rnd);
    used.clear();
    placed = 0;
    shake = null;
    hint = null;
  }

  /// «ساعدني يا نور»: the next right letter glows for a moment (counts as one try).
  void _hint() {
    if (placed >= letters.length) return;
    final t = tiles.firstWhere((t) => !used.contains(t.$1) && t.$2 == letters[placed]);
    HapticFeedback.lightImpact();
    setState(() {
      mistakes++;
      hint = t.$1;
    });
    Future.delayed(const Duration(milliseconds: 1800), () => mounted && hint == t.$1 ? setState(() => hint = null) : null);
  }

  Future<void> _tap((int, String) t) async {
    if (placed >= letters.length || used.contains(t.$1)) return;
    if (t.$2 != letters[placed]) {
      HapticFeedback.heavyImpact();
      setState(() {
        mistakes++;
        shake = t.$1;
        shakeKey++;
      });
      return;
    }
    HapticFeedback.selectionClick();
    setState(() {
      used.add(t.$1);
      placed++;
      hint = null;
    });
    if (placed < letters.length) return;
    HapticFeedback.mediumImpact();
    setState(() => burst++);
    await Future.delayed(const Duration(milliseconds: 1300));
    if (!mounted) return;
    if (round + 1 < rounds) {
      setState(() {
        round++;
        _deal();
      });
      return;
    }
    final stars = mistakes <= 1 ? 3 : (mistakes <= 4 ? 2 : 1);
    await saveGameStars('words', stars);
    if (!mounted) return;
    await celebrate(context, title: 'كاتب صغير ماهر!', message: 'كتبتَ ${arCount(rounds, const Noun('كلمة واحدة', 'كلمتين', 'كلمات', 'كلمة'))}${mistakes == 0 ? ' بلا أي خطأ!' : '.'}', stars: stars, button: 'العب مرة أخرى');
    if (mounted) setState(_reset);
  }

  @override
  Widget build(BuildContext context) {
    final (word, icon, color) = _wordPool[order[round]];
    final complete = placed == letters.length;
    return AppPage(title: 'كوّن الكلمة', children: [
      Row(children: [
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(value: (round + (complete ? 1 : 0)) / rounds, minHeight: 12, color: const Color(0xFF4AA8D8), backgroundColor: C.border),
          ),
        ),
        const SizedBox(width: S.sm),
        Text('${toAr(round + 1)} من ${toAr(rounds)}', style: TextStyle(fontWeight: FontWeight.w900, color: C.muted)),
      ]),
      const KidsHello('ما اسم هذه الرسمة؟ اضغط على الحروف بالترتيب لتكتبه!', mood: NoorMood.think),
      Center(
        child: Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
          Pop(
            key: ValueKey(round),
            child: Float(
              distance: 5,
              child: Container(
                width: 120,
                height: 120,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 5), boxShadow: raisedShadow),
                child: Icon(icon, color: Colors.white, size: 62),
              ),
            ),
          ),
          Celebration(trigger: burst, count: 18, spread: 130),
        ]),
      ),
      // The boxes, filled from the right as letters are found; the joined word pops in at the end.
      AnimatedSwitcher(
        duration: const Duration(milliseconds: 350),
        transitionBuilder: (c, a) => ScaleTransition(scale: CurvedAnimation(parent: a, curve: Curves.easeOutBack), child: c),
        child: complete
            ? Center(key: const ValueKey('word'), child: Text(word, style: TextStyle(fontWeight: FontWeight.w900, fontSize: 46, color: kidInk(color), height: 1.5)))
            : Row(
                key: const ValueKey('boxes'),
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < letters.length; i++)
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 250),
                      width: 58,
                      height: 66,
                      margin: const EdgeInsets.symmetric(horizontal: 4),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: i < placed ? color : C.card,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: i == placed ? color : C.border, width: i == placed ? 3 : 1.5),
                      ),
                      child: i < placed ? Pop(child: Text(letters[i], style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 32, height: 1.3))) : null,
                    ),
                ],
              ),
      ),
      // The shuffled letters.
      Wrap(alignment: WrapAlignment.center, spacing: 12, runSpacing: 12, children: [
        for (final t in tiles)
          AnimatedOpacity(
            duration: const Duration(milliseconds: 250),
            opacity: used.contains(t.$1) ? 0.15 : 1,
            child: TweenAnimationBuilder<double>(
              key: ValueKey('${t.$1}-${shake == t.$1 ? shakeKey : 0}'),
              tween: Tween(begin: 0, end: 1),
              duration: const Duration(milliseconds: 450),
              builder: (_, v, child) => Transform.translate(offset: Offset(shake == t.$1 ? math.sin(v * math.pi * 6) * 8 * (1 - v) : 0, 0), child: child),
              child: PressScale(
                scale: 0.88,
                onTap: () => _tap(t),
                child: Container(
                  width: 66,
                  height: 66,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: hint == t.$1 ? const Color(0xFF3FA37A) : const Color(0xFFF2A14A),
                    borderRadius: BorderRadius.circular(18),
                    border: hint == t.$1 ? Border.all(color: const Color(0xFFFFE08A), width: 4) : null,
                    boxShadow: [BoxShadow(color: hint == t.$1 ? const Color(0xFF237A57) : const Color(0xFFB85A22), offset: const Offset(0, 4))],
                  ),
                  child: Text(t.$2, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 32, height: 1.3)),
                ),
              ),
            ),
          ),
      ]),
      if (!complete)
        Center(child: Pop(delayMs: 400, child: KidButton('ساعدني يا نور', icon: Icons.tips_and_updates_rounded, color: const Color(0xFF8E6BC4), onTap: hint == null ? _hint : null))),
    ]);
  }
}
