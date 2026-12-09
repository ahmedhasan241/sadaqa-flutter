import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import '../routes.dart';
import '../services/quiz_log.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../widgets/ui.dart';
import 'hifz.dart' show Hifz;
import 'juz_tools.dart' show JuzTestScreen, juzAyahs;
import 'record_tools.dart' show quizEntries;
import 'review_tools.dart' show missingWordAt;
import 'routine_tools.dart' show percent;
import 'study_tools.dart' show nextAyahAt;
import 'surah_tools.dart' show QuizPage, SurahData, SurahQuestion;

/// v1.51.0: «اختبر محفوظي», «حفظي بالأجزاء» and «دقّتي في الاختبارات».

// ───────────────────────────── اختبر محفوظي ─────────────────────────────

/// The ayahs marked memorized in «الحفظ والمراجعة» (Store hifz: memorized, surah → ayahs), each as
/// surah * 1000 + ayah; what is not an ayah of the mushaf is left out.
Set<int> memorizedSet(SurahData d, Map progress) {
  final out = <int>{};
  final m = progress['memorized'];
  if (m is! Map) return out;
  m.forEach((s, list) {
    final n = int.tryParse('$s');
    if (n == null || n < 1 || n > d.surahs.length || list is! List) return;
    for (final a in list) {
      if (a is num && a >= 1 && a <= d.surahs[n - 1].ayahs) out.add(n * 1000 + a.toInt());
    }
  });
  return out;
}

/// The surahs with a memorized ayah.
int memorizedSurahs(Set<int> memorized) => {for (final k in memorized) k ~/ 1000}.length;

/// Up to ten questions from the memorized ayahs: a word left out of one, or the ayah that follows it (asked
/// only when that ayah is memorized too). The two kinds stay near even, as in «اختبر سورة».
List<SurahQuestion> hifzQuestions(SurahData d, math.Random r, Set<int> memorized) {
  final out = <SurahQuestion>[];
  var words = 0;
  for (final k in (memorized.toList()..sort())..shuffle(r)) {
    if (out.length == 10) break;
    final s = d.surahs[k ~/ 1000 - 1], a = k % 1000;
    SurahQuestion? next() => s.ayahs >= 5 && memorized.contains(k + 1) ? nextAyahAt(d, r, s, a) : null;
    final wordFirst = words * 2 <= out.length;
    final q = (wordFirst ? missingWordAt(d, r, s, a) : null) ?? next() ?? (wordFirst ? null : missingWordAt(d, r, s, a));
    if (q == null) continue;
    if (q.ask.startsWith('ما الكلمة الناقصة')) words++;
    out.add(q);
  }
  return out;
}

/// «اختبر محفوظي»: questions from the ayahs marked memorized in «الحفظ والمراجعة».
class HifzQuizScreen extends StatefulWidget {
  const HifzQuizScreen({super.key});
  @override
  State<HifzQuizScreen> createState() => HifzQuizScreenState();
}

class HifzQuizScreenState extends State<HifzQuizScreen> {
  SurahData? data;
  Set<int> memorized = {};
  List<SurahQuestion> first = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final v = await Future.wait([SurahData.load(), Hifz.progress()]);
    if (!mounted) return;
    final d = v[0] as SurahData, m = memorizedSet(d, v[1] as Map);
    setState(() {
      data = d;
      memorized = m;
      // The first set also says whether the memorized ayahs can be asked about.
      first = hifzQuestions(d, math.Random(), m);
    });
  }

  @override
  Widget build(BuildContext context) {
    final d = data;
    if (d == null) return const LoadingPage(title: 'اختبر محفوظي');
    if (first.isEmpty) {
      return AppPage(title: 'اختبر محفوظي', children: [
        HeroBanner(
          kicker: 'راجع حفظك',
          title: 'اختبر محفوظي',
          subtitle: memorized.isEmpty
              ? 'لم تسجّل حفظًا بعد. علّم ما تحفظه في «الحفظ والمراجعة» لتُسأل عنه هنا.'
              : 'ما سجّلته من حفظ آيات قصيرة لا يُسأل عنها هنا. سجّل المزيد في «الحفظ والمراجعة».',
          icon: Icons.psychology_alt_rounded,
          colors: G.primary,
        ),
        AppButton('الحفظ والمراجعة', icon: Icons.school_rounded, onPressed: () => go(context, routeFor('/hifz')!).then((_) => _load())),
        AppButton('اختبر جزءًا', icon: Icons.fact_check_rounded, outline: true, onPressed: () => go(context, routeFor('/juz-test')!)),
      ]);
    }
    return QuizPage(
      key: ValueKey(memorized.length),
      title: 'اختبر محفوظي',
      bestKey: 'hifzQuizBest',
      make: (r) {
        final qs = hifzQuestions(d, r, memorized);
        return qs.isEmpty ? first : qs;
      },
      top: Text(
        'الأسئلة مما سجّلته في «الحفظ والمراجعة»: ${arCount(memorized.length, ayahsN)}، وعدد سورها ${toAr(memorizedSurahs(memorized))}.',
        style: mutedStyle.copyWith(fontSize: 12.5),
      ),
    );
  }
}

// ───────────────────────────── حفظي بالأجزاء ─────────────────────────────

/// A juz' and how many of its ayahs are memorized.
typedef JuzHifz = ({int juz, int total, int done});

/// The thirty juz', each with its ayahs and how many of them are in [memorized].
List<JuzHifz> juzHifz(SurahData d, Set<int> memorized) => [
      for (var j = 1; j <= 30; j++)
        () {
          final ayahs = juzAyahs(d, j);
          return (juz: j, total: ayahs.length, done: ayahs.where((x) => memorized.contains(x.$1.n * 1000 + x.$2)).length);
        }(),
    ];

/// «حفظي بالأجزاء»: how much of each juz' is marked memorized in «الحفظ والمراجعة»; a juz' opens its test.
class HifzJuzScreen extends StatefulWidget {
  const HifzJuzScreen({super.key});
  @override
  State<HifzJuzScreen> createState() => HifzJuzScreenState();
}

class HifzJuzScreenState extends State<HifzJuzScreen> {
  List<JuzHifz>? all;
  String show = 'all';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final v = await Future.wait([SurahData.load(), Hifz.progress()]);
    if (!mounted) return;
    final d = v[0] as SurahData;
    setState(() => all = juzHifz(d, memorizedSet(d, v[1] as Map)));
  }

  @override
  Widget build(BuildContext context) {
    final l = all;
    if (l == null) return const LoadingPage(title: 'حفظي بالأجزاء');
    final whole = l.where((x) => x.done == x.total).length, started = l.where((x) => x.done > 0).length;
    final done = l.fold<int>(0, (n, x) => n + x.done);
    final shown = [for (final x in l) if (show == 'all' || x.done > 0) x];
    return AppPage(title: 'حفظي بالأجزاء', children: [
      HeroBanner(
        kicker: 'محفوظك من القرآن',
        title: 'حفظي بالأجزاء',
        subtitle: done == 0 ? 'لم تسجّل حفظًا بعد. علّم ما تحفظه في «الحفظ والمراجعة» ليظهر هنا.' : 'ما سجّلته في «الحفظ والمراجعة»: ${arCount(done, ayahsN)}، موزّعة على الأجزاء.',
        icon: Icons.view_week_rounded,
        colors: G.dusk,
        stats: [(whole, 'مكتمل من الأجزاء'), (started, 'بدأته من الأجزاء')],
      ),
      if (done > 0) ChipBar<String>(items: const [('all', 'كل الأجزاء'), ('started', 'ما بدأته')], value: show, onChanged: (v) => setState(() => show = v)),
      for (final x in shown)
        AppCard(
          onTap: () => go(context, JuzTestScreen(juz: x.juz)),
          padding: const EdgeInsets.symmetric(horizontal: S.md, vertical: 10),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Expanded(child: Text('الجزء ${toAr(x.juz)}', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: C.text))),
              if (x.done == x.total)
                Text('مكتمل', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: C.primary))
              else
                Text('${toAr(x.done)} من ${toAr(x.total)}', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: x.done > 0 ? C.text : C.muted)),
              Icon(Icons.chevron_left_rounded, color: C.muted),
            ]),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(value: x.done / x.total, minHeight: 6, backgroundColor: C.border, color: x.done == x.total ? C.gold : C.primaryFill),
            ),
          ]),
        ),
      AppButton('الحفظ والمراجعة', icon: Icons.school_rounded, onPressed: () => go(context, routeFor('/hifz')!).then((_) => _load())),
      AppButton('اختبر محفوظي', icon: Icons.psychology_alt_rounded, outline: true, onPressed: () => go(context, routeFor('/hifz-quiz')!)),
      Text('الرقم بجانب كل جزء عدد آياته التي علّمتها محفوظة من مجموع آياته. اضغط جزءًا لتختبر نفسك فيه.', style: mutedStyle.copyWith(fontSize: 12)),
    ]);
  }
}

// ───────────────────────────── دقّتي في الاختبارات ─────────────────────────────

/// A quiz and what was answered in it since the count began: rounds finished, questions answered, answered
/// right, the whole percent of right ones, and where the quiz opens (null when it is not one of «اختباراتي»).
typedef QuizAccuracy = ({String title, int rounds, int asked, int right, int pct, String? route});

/// The quizzes of the totals kept by [QuizLog] (Store quizTotals: title → n, q, r). With [weakFirst] the
/// lowest share of right answers comes first (then the most questions); otherwise the most questions first.
List<QuizAccuracy> quizAccuracy(Map totals, {bool weakFirst = true}) {
  final out = <QuizAccuracy>[];
  totals.forEach((t, v) {
    if (v is! Map) return;
    int n(String k) => (v[k] as num?)?.toInt() ?? 0;
    if (n('q') <= 0) return;
    out.add((title: '$t', rounds: n('n'), asked: n('q'), right: n('r'), pct: percent(n('r'), n('q')), route: quizEntries.where((q) => q.title == '$t').map((q) => q.route).firstOrNull));
  });
  int byTitle(QuizAccuracy a, QuizAccuracy b) => a.title.compareTo(b.title);
  int byAsked(QuizAccuracy a, QuizAccuracy b) => b.asked != a.asked ? b.asked - a.asked : byTitle(a, b);
  return out..sort(weakFirst ? (a, b) => a.pct != b.pct ? a.pct - b.pct : byAsked(a, b) : byAsked);
}

/// «دقّتي في الاختبارات»: the share of right answers in each quiz since the count began, the weakest first.
class QuizAccuracyScreen extends StatefulWidget {
  const QuizAccuracyScreen({super.key});
  @override
  State<QuizAccuracyScreen> createState() => QuizAccuracyScreenState();
}

class QuizAccuracyScreenState extends State<QuizAccuracyScreen> {
  Map? totals;
  bool weakFirst = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final v = await QuizLog.totals();
    if (mounted) setState(() => totals = v);
  }

  @override
  Widget build(BuildContext context) {
    final t = totals;
    if (t == null) return const LoadingPage(title: 'دقّتي في الاختبارات');
    final l = quizAccuracy(t, weakFirst: weakFirst);
    final asked = l.fold<int>(0, (n, x) => n + x.asked), right = l.fold<int>(0, (n, x) => n + x.right);
    return AppPage(title: 'دقّتي في الاختبارات', children: [
      HeroBanner(
        kicker: 'في كل اختبار',
        title: 'دقّتي في الاختبارات',
        subtitle: l.isEmpty ? 'يبدأ العدّ من أول اختبار تنهيه بعد الآن.' : 'نسبة إصابتك في كل ما أجبت عنه: ${toAr(percent(right, asked))}٪',
        icon: Icons.percent_rounded,
        colors: G.sky,
        stats: [(asked, 'أسئلة أجبتها'), (l.length, 'اختبارات')],
      ),
      if (l.length > 1)
        ChipBar<bool>(items: const [(true, 'الأضعف أولًا'), (false, 'الأكثر أسئلة')], value: weakFirst, onChanged: (v) => setState(() => weakFirst = v)),
      for (final x in l)
        AppCard(
          onTap: x.route == null ? null : () => go(context, routeFor(x.route!)!).then((_) => _load()),
          padding: const EdgeInsets.all(S.md),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Expanded(child: Text(x.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: C.text))),
              Text('${toAr(x.pct)}٪', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: C.primary)),
              if (x.route != null) Icon(Icons.chevron_left_rounded, color: C.muted),
            ]),
            Text('الأسئلة: ${toAr(x.asked)}، الصحيح منها: ${toAr(x.right)}، الجولات: ${toAr(x.rounds)}', style: mutedStyle.copyWith(fontSize: 12.5)),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(value: x.pct / 100, minHeight: 8, backgroundColor: C.border, color: C.primaryFill),
            ),
          ]),
        ),
      AppButton('اختباراتي', icon: Icons.school_rounded, onPressed: () => go(context, routeFor('/my-quizzes')!).then((_) => _load())),
      AppButton('أين أخطئ؟', icon: Icons.pie_chart_rounded, outline: true, onPressed: () => go(context, routeFor('/mistake-map')!)),
      Text('يُحسب كل اختبار تنهيه منذ إضافة هذه الصفحة، ولا يشمل ما قبلها. كل شيء محفوظ على هاتفك فقط.', style: mutedStyle.copyWith(fontSize: 12)),
    ]);
  }
}
