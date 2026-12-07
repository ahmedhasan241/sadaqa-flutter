import 'dart:math' as math;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../data/repo.dart';
import '../routes.dart' show go;
import '../services/quran_tools.dart';
import '../services/store.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../widgets/kids_ui.dart';
import '../widgets/motion.dart';
import '../widgets/ui.dart';
import 'mushaf.dart';
import 'prophets.dart' show surahName;

/// «أسماء الله الحسنى» for children: one name at a time with its meaning and an ayah that mentions it
/// (assets/data/asma.json ASMA / MEANINGS / EVIDENCE); «نجمة؟» earns a star (`kidsStars` "asma:i"),
/// the name open is kept in `kidsAsmaAt`; «اختبرني» asks up to five questions: a meaning, and three
/// names to pick from (from the names the child knows, when there are four or more).

const _quizLength = 5;
const _starsN = Noun('نجمة', 'نجمتان', 'نجوم', 'نجمة');
const _namesN = Noun('اسم واحد', 'اسمين', 'أسماء', 'اسمًا');
const _green = Color(0xFF3FA37A), _purple = Color(0xFF8E6BC4), _blue = Color(0xFF3A86A8), _off = Color(0xFF9AA5A0);

Color _tint(int i) => kidTints[i % kidTints.length];

class KidsAsmaScreen extends StatefulWidget {
  const KidsAsmaScreen({super.key});
  @override
  State<KidsAsmaScreen> createState() => _KidsAsmaScreenState();
}

class _KidsAsmaScreenState extends State<KidsAsmaScreen> {
  List<String> names = [], meanings = [];
  List evidence = [];
  bool loaded = false;
  int at = 0;
  Set<String> stars = {};
  bool quiz = false;

  @override
  void initState() {
    super.initState();
    Repo.load('asma').then((v) async {
      final saved = await Store.get<Object?>('kidsAsmaAt', 0);
      if (!mounted) return;
      setState(() {
        names = [for (final x in (v['ASMA'] as List?) ?? const []) '$x'];
        meanings = [for (final x in (v['MEANINGS'] as List?) ?? const []) '$x'];
        evidence = (v['EVIDENCE'] as List?) ?? const [];
        at = saved is int && saved >= 0 && saved < names.length ? saved : 0;
        loaded = true;
      });
    });
    Store.get<List>('kidsStars', []).then((v) => mounted ? setState(() => stars = {for (final x in v) if (x is String) x}) : null);
  }

  List<int> get known => [
        for (final x in stars)
          if (x.startsWith('asma:'))
            if (int.tryParse(x.substring(5)) case final n? when n >= 0 && n < names.length) n,
      ];

  String _meaning(int i) => i < meanings.length ? meanings[i] : '';

  void _go(int i) {
    final n = (i + names.length) % names.length;
    HapticFeedback.selectionClick();
    setState(() => at = n);
    Store.set('kidsAsmaAt', n);
  }

  Future<void> _toggle() async {
    final id = 'asma:$at', name = names[at];
    // Read the list again first, so stars earned elsewhere meanwhile are kept.
    final all = {for (final x in await Store.get<List>('kidsStars', [])) if (x is String) x};
    final on = !stars.contains(id);
    on ? all.add(id) : all.remove(id);
    if (!mounted) return;
    setState(() => stars = all);
    await Store.set('kidsStars', all.toList());
    if (on && mounted) {
      HapticFeedback.mediumImpact();
      await celebrate(context, title: 'أحسنت! نجمة جديدة', message: 'تعرّفتَ على اسم الله «$name».\nعندك الآن ${arCount(known.length, _starsN)} في أسماء الله.', stars: 1);
    }
  }

  Future<void> _openAyah(int s, int a) async {
    final p = await QuranTools.ayahPage(s, a);
    if (mounted) go(context, MushafScreen(page: p));
  }

  @override
  Widget build(BuildContext context) {
    if (!loaded || names.isEmpty) return const LoadingPage(title: 'أسماء الله الحسنى');
    final k = known;
    return AppPage(title: 'أسماء الله الحسنى', children: [
      KidsHello(
        quiz ? 'اقرأ المعنى، ثم اختر اسم الله الذي يدلّ عليه' : 'لله أسماء حسنى، هيا نتعرّف عليها اسمًا اسمًا، وخذ نجمة على كل اسم تعرفه!',
        mood: quiz ? NoorMood.think : NoorMood.happy,
      ),
      Row(children: [
        Expanded(child: KidButton('تعلّم', icon: Icons.menu_book_rounded, color: quiz ? _off : _green, onTap: () => setState(() => quiz = false))),
        const SizedBox(width: S.sm),
        Expanded(child: KidButton('اختبرني', icon: Icons.help_rounded, color: quiz ? _purple : _off, onTap: () => setState(() => quiz = true))),
      ]),
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: Text(k.isEmpty ? 'اضغط النجمة على كل اسم تعرفه لتأخذ نجمة' : 'تعرّفتَ على ${arCount(k.length, _namesN)} من ${toAr(names.length)}', maxLines: 1, style: TextStyle(fontWeight: FontWeight.w800, color: C.muted, fontSize: 14)),
        ),
        const SizedBox(height: 6),
        _Bar(value: k.length / names.length, color: const Color(0xFFF2B01E)),
      ]),
      if (quiz) _AsmaQuiz(key: ValueKey(k.length), names: names, meanings: meanings, known: k) else ..._learn(),
      Container(
        padding: const EdgeInsets.all(S.md),
        decoration: BoxDecoration(color: C.goldSoft, borderRadius: BorderRadius.circular(R.lg)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Icons.favorite_rounded, color: C.gold, size: 24),
          const SizedBox(width: S.sm),
          Expanded(
            child: Text('للوالدين: علّم طفلك أن يدعو الله بأسمائه: «يا رحمن ارحمني، يا رزّاق ارزقني». قال تعالى: ﴿وَلِلَّهِ الْأَسْمَاءُ الْحُسْنَىٰ فَادْعُوهُ بِهَا﴾.',
                style: TextStyle(fontSize: 13.5, height: 1.8, color: C.text)),
          ),
        ]),
      ),
    ]);
  }

  List<Widget> _learn() {
    final c = _tint(at);
    final ev = at < evidence.length && evidence[at] is Map ? evidence[at] as Map : null;
    final es = (ev?['surah'] as num?)?.toInt(), ea = (ev?['ayah'] as num?)?.toInt();
    return [
      Pop(
        key: ValueKey('name$at'),
        child: Container(
          padding: const EdgeInsets.all(S.lg),
          decoration: BoxDecoration(
            gradient: LinearGradient(colors: [kidFace(c), Color.lerp(kidFace(c), Colors.black, 0.25)!], begin: Alignment.topRight, end: Alignment.bottomLeft),
            borderRadius: BorderRadius.circular(28),
            boxShadow: raisedShadow,
          ),
          child: Column(children: [
            Row(children: [
              Container(
                constraints: const BoxConstraints(minWidth: 38),
                height: 38,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                alignment: Alignment.center,
                decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.18), borderRadius: BorderRadius.circular(19)),
                child: Text(toAr(at + 1), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 15, height: 1.5)),
              ),
              const Spacer(),
              _StarToggle(on: stars.contains('asma:$at'), onTap: _toggle),
            ]),
            const SizedBox(height: S.sm),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(names[at], maxLines: 1, textAlign: TextAlign.center, style: const TextStyle(fontFamily: F.serif, fontWeight: FontWeight.w700, fontSize: 52, height: 1.7, color: Colors.white)),
            ),
            const SizedBox(height: S.sm),
            Text(_meaning(at), textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 18, height: 1.75)),
          ]),
        ),
      ),
      if (ev != null && es != null && ea != null && es >= 1 && es <= 114)
        Semantics(
          button: true,
          child: PressScale(
            onTap: () => _openAyah(es, ea),
            child: Container(
              padding: const EdgeInsets.all(S.md),
              decoration: BoxDecoration(color: C.paper, borderRadius: BorderRadius.circular(R.lg), border: Border.all(color: c.withValues(alpha: 0.4), width: 1.5)),
              child: Column(children: [
                Text('﴿${ev['text']}﴾', textAlign: TextAlign.center, style: quranStyle.copyWith(fontSize: 21)),
                const SizedBox(height: 4),
                Text('سورة ${surahName(es)}: ${toAr(ea)}', textAlign: TextAlign.center, style: mutedStyle.copyWith(fontSize: 12.5)),
              ]),
            ),
          ),
        ),
      Row(children: [
        Expanded(child: KidButton('السابق', icon: Icons.arrow_back_rounded, color: _blue, onTap: () => _go(at - 1))),
        const SizedBox(width: S.sm),
        Expanded(child: KidButton('التالي', icon: Icons.arrow_forward_rounded, iconEnd: true, color: _blue, onTap: () => _go(at + 1))),
      ]),
    ];
  }
}

/// A rounded progress bar that grows smoothly (at once when animations are off).
class _Bar extends StatelessWidget {
  final double value;
  final Color color;
  const _Bar({required this.value, required this.color});
  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(99),
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: value.clamp(0.0, 1.0)),
          duration: Duration(milliseconds: MediaQuery.of(context).disableAnimations ? 0 : 700),
          curve: Curves.easeOutCubic,
          builder: (_, v, _) => LinearProgressIndicator(value: v, minHeight: 12, color: color, backgroundColor: C.border),
        ),
      );
}

/// A meaning, and three names to choose from (from the names the child knows, when there are enough).
List<(int, List<int>)> _makeQuiz(List<int> known, int total) {
  final rnd = math.Random();
  final pool = known.length >= 4 ? [...known] : List.generate(math.min(20, total), (i) => i);
  final big = pool.length >= 6;
  final range = math.min(30, total);
  return [
    for (final answer in ([...pool]..shuffle(rnd)).take(_quizLength))
      () {
        final others = <int>{};
        while (others.length < 2) {
          final n = big ? pool[rnd.nextInt(pool.length)] : rnd.nextInt(range);
          if (n != answer) others.add(n);
        }
        return (answer, [answer, ...others]..shuffle(rnd));
      }(),
  ];
}

class _AsmaQuiz extends StatefulWidget {
  final List<String> names, meanings;
  final List<int> known;
  const _AsmaQuiz({super.key, required this.names, required this.meanings, required this.known});
  @override
  State<_AsmaQuiz> createState() => _AsmaQuizState();
}

class _AsmaQuizState extends State<_AsmaQuiz> {
  late List<(int, List<int>)> qs = _makeQuiz(widget.known, widget.names.length);
  int i = 0, score = 0, shake = 0;
  int? picked;

  void _pick(int n) {
    if (picked != null) return;
    final right = n == qs[i].$1;
    right ? HapticFeedback.mediumImpact() : HapticFeedback.heavyImpact();
    setState(() {
      picked = n;
      if (right) {
        score++;
      } else {
        shake++;
      }
    });
  }

  Future<void> _next() async {
    if (i + 1 < qs.length) {
      setState(() {
        i++;
        picked = null;
      });
      return;
    }
    final n = qs.length;
    final stars = score >= n ? 3 : (score >= n - 2 ? 2 : 1);
    await celebrate(
      context,
      title: score == n ? 'ممتاز! كل الإجابات صحيحة' : 'أحسنت!',
      message: 'أجبتَ ${toAr(score)} من ${toAr(n)} إجابات صحيحة.',
      stars: stars,
      button: 'اختبار جديد',
    );
    if (!mounted) return;
    setState(() {
      qs = _makeQuiz(widget.known, widget.names.length);
      i = 0;
      score = 0;
      picked = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final (answer, options) = qs[i];
    final meaning = answer < widget.meanings.length ? widget.meanings[answer] : '';
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('السؤال ${toAr(i + 1)} من ${toAr(qs.length)}', style: TextStyle(fontWeight: FontWeight.w800, color: C.muted, fontSize: 14)),
      const SizedBox(height: S.md),
      Pop(
        key: ValueKey('q$i-${qs.hashCode}'),
        child: Container(
          padding: const EdgeInsets.all(S.lg),
          decoration: BoxDecoration(color: Color.alphaBlend(_purple.withValues(alpha: 0.1), C.card), borderRadius: BorderRadius.circular(R.lg)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('أيّ اسم يدلّ على هذا المعنى؟', style: TextStyle(fontWeight: FontWeight.w800, color: _purple, fontSize: 14)),
            const SizedBox(height: S.sm),
            Text(meaning, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18, height: 1.75, color: C.text)),
          ]),
        ),
      ),
      for (final n in options) ...[
        const SizedBox(height: S.md),
        _option(n, answer),
      ],
      if (picked != null) ...[
        const SizedBox(height: S.md),
        Pop(child: KidButton(i + 1 < qs.length ? 'التالي' : 'النتيجة', icon: Icons.arrow_forward_rounded, iconEnd: true, color: _purple, onTap: _next)),
      ],
    ]);
  }

  Widget _option(int n, int answer) {
    final right = picked != null && n == answer;
    final wrong = picked == n && n != answer;
    return _Shake(
      key: ValueKey('$i-$n'),
      trigger: wrong ? shake : 0,
      child: Semantics(
        button: true,
        label: widget.names[n],
        child: PressScale(
          scale: 0.96,
          onTap: () => _pick(n),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            padding: const EdgeInsets.symmetric(horizontal: S.md, vertical: S.sm),
            decoration: BoxDecoration(
              color: right ? C.doneTint : (wrong ? C.roseSoft : C.card),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: right ? _green : (wrong ? C.rose : C.border), width: 2),
              boxShadow: cardShadow,
            ),
            child: Row(children: [
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(widget.names[n], maxLines: 1, style: TextStyle(fontFamily: F.serif, fontWeight: FontWeight.w700, fontSize: 26, height: 1.75, color: C.text)),
                ),
              ),
              if (right) const Icon(Icons.check_circle_rounded, size: 26, color: _green),
              if (wrong) Icon(Icons.cancel_rounded, size: 26, color: C.rose),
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
  const _Shake({super.key, required this.trigger, required this.child});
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

/// The «نجمة؟ / حفظتُه» pill, as on the cards of the children's corner.
class _StarToggle extends StatelessWidget {
  final bool on;
  final VoidCallback onTap;
  const _StarToggle({required this.on, required this.onTap});
  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        checked: on,
        label: on ? 'حفظتُه' : 'حفظتُه؟ خذ نجمة',
        child: PressScale(
          scale: 0.9,
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: on ? const Color(0xFFFFF1C7) : C.paper,
              borderRadius: BorderRadius.circular(99),
              border: Border.all(color: on ? const Color(0xFFF2B01E) : C.border, width: 1.5),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(on ? Icons.star_rounded : Icons.star_outline_rounded, color: on ? const Color(0xFFF2B01E) : C.muted, size: 24),
              const SizedBox(width: 2),
              Text(on ? 'حفظتُه' : 'نجمة؟', maxLines: 1, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5, color: on ? const Color(0xFF9C6A22) : C.muted)),
            ]),
          ),
        ),
      );
}
