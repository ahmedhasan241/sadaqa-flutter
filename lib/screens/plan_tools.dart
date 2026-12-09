import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import '../routes.dart';
import '../services/prayer.dart' show gregMonths;
import '../services/store.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../widgets/ui.dart';
import 'hifz.dart' show Hifz;
import 'hifz_tools.dart' show memorizedSet;
import 'juz_tools.dart' show juzAyahs, juzChoices, juzLabel;
import 'routine_tools.dart' show percent;
import 'surah_tools.dart' show QuizPage, SurahData, SurahFacts, SurahQuestion;

/// v1.51.0: «خطة الحفظ» and «بداية الجزء».

// ───────────────────────────── خطة الحفظ ─────────────────────────────

/// How many ayahs a day a plan can ask for.
const planPaces = [3, 5, 10, 20];

/// The ayahs of a plan's target in mushaf order: juz' [juz], or the whole mushaf for 0.
List<(SurahFacts, int)> planAyahs(SurahData d, int juz) => juz == 0
    ? [
        for (final s in d.surahs)
          for (var a = 1; a <= s.ayahs; a++) (s, a),
      ]
    : juzAyahs(d, juz);

/// What is left of [target] to memorize, in mushaf order.
List<(SurahFacts, int)> planLeft(List<(SurahFacts, int)> target, Set<int> memorized) => [
      for (final x in target)
        if (!memorized.contains(x.$1.n * 1000 + x.$2)) x,
    ];

/// The days [left] ayahs take at [pace] a day.
int planDays(int left, int pace) => pace <= 0 || left <= 0 ? 0 : (left / pace).ceil();

/// The day the plan ends when its first portion is memorized on [today].
DateTime planEnd(DateTime today, int days) => DateTime(today.year, today.month, today.day + math.max(0, days - 1));

/// The whole percent of a target that is memorized; 100 only when nothing is left of it.
int planPercent(int done, int total) => total <= 0 || done >= total ? 100 : math.min(99, percent(done, total));

/// Ayahs [from] to [to] of one surah.
typedef AyahRun = ({SurahFacts surah, int from, int to});

/// The next [pace] ayahs still to memorize, as runs of following ayahs of one surah.
List<AyahRun> planPortion(List<(SurahFacts, int)> left, int pace) {
  final out = <AyahRun>[];
  for (final (s, a) in left.take(math.max(0, pace))) {
    if (out.isNotEmpty && out.last.surah.n == s.n && out.last.to == a - 1) {
      out[out.length - 1] = (surah: s, from: out.last.from, to: a);
    } else {
      out.add((surah: s, from: a, to: a));
    }
  }
  return out;
}

String runLabel(AyahRun r) => r.from == r.to ? 'سورة ${r.surah.short}: الآية ${toAr(r.from)}' : 'سورة ${r.surah.short}: من الآية ${toAr(r.from)} إلى ${toAr(r.to)}';

/// «خطة الحفظ»: a target (the whole mushaf or one juz') and a number of ayahs a day give the days it takes,
/// the day it ends, and today's portion. It counts from what is marked memorized in «الحفظ والمراجعة».
class HifzPlanScreen extends StatefulWidget {
  const HifzPlanScreen({super.key, this.now});
  final DateTime? now;
  @override
  State<HifzPlanScreen> createState() => HifzPlanScreenState();
}

class HifzPlanScreenState extends State<HifzPlanScreen> {
  SurahData? data;
  Set<int> memorized = {};
  /// 0 for the whole mushaf, or a juz'.
  int juz = 30;
  int pace = 5;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final v = await Future.wait([SurahData.load(), Hifz.progress(), Store.get<Map>('hifzPlan', {})]);
    if (!mounted) return;
    final d = v[0] as SurahData, kept = v[2] as Map;
    final j = (kept['juz'] as num?)?.toInt(), p = (kept['pace'] as num?)?.toInt();
    setState(() {
      data = d;
      memorized = memorizedSet(d, v[1] as Map);
      if (j != null && j >= 0 && j <= 30) juz = j;
      if (p != null && planPaces.contains(p)) pace = p;
    });
  }

  void _set({int? j, int? p}) {
    setState(() {
      juz = j ?? juz;
      pace = p ?? pace;
    });
    Store.set('hifzPlan', {'juz': juz, 'pace': pace});
  }

  @override
  Widget build(BuildContext context) {
    final d = data;
    if (d == null) return const LoadingPage(title: 'خطة الحفظ');
    final target = planAyahs(d, juz), left = planLeft(target, memorized);
    final done = target.length - left.length, days = planDays(left.length, pace);
    final end = planEnd(widget.now ?? DateTime.now(), days);
    final goal = juz == 0 ? 'القرآن كله' : juzLabel(juz);
    return AppPage(title: 'خطة الحفظ', children: [
      HeroBanner(
        kicker: 'خطّط لحفظك',
        title: 'خطة الحفظ',
        subtitle: left.isEmpty ? 'أتممت حفظ $goal. اختر هدفًا آخر.' : 'هدفك: $goal. بهذا المعدّل تُتمّه في ${arCount(days, daysN)}.',
        icon: Icons.event_available_rounded,
        colors: G.primary,
        stats: [(left.length, 'الباقي من الآيات'), (done, 'المحفوظ منها')],
      ),
      const SectionTitle('هدفك: القرآن كله أو جزء منه'),
      ChipBar<int>(items: [(0, 'القرآن كله'), for (var j = 30; j >= 1; j--) (j, toAr(j))], value: juz, onChanged: (v) => _set(j: v)),
      const SectionTitle('كم آية في اليوم؟'),
      ChipBar<int>(items: [for (final p in planPaces) (p, arCount(p, ayahsN))], value: pace, onChanged: (v) => _set(p: v)),
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(child: Text('المحفوظ من $goal', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: C.text))),
            Text('${toAr(planPercent(done, target.length))}٪', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: C.primary)),
          ]),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(value: target.isEmpty ? 0 : done / target.length, minHeight: 8, backgroundColor: C.border, color: C.primaryFill),
          ),
          const SizedBox(height: 6),
          Text('${toAr(done)} من ${toAr(target.length)}', style: mutedStyle.copyWith(fontSize: 12.5)),
          if (left.isNotEmpty) ...[
            const SizedBox(height: S.sm),
            Text('إن بدأت اليوم تُتمّه يوم ${toAr(end.day)} ${gregMonths[end.month - 1]} ${toAr(end.year)}.', style: TextStyle(fontSize: 13.5, height: 1.6, color: C.text)),
          ],
        ]),
      ),
      const SectionTitle('حفظ اليوم'),
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (left.isEmpty)
            Text('لا شيء باقٍ من هذا الهدف. بارك الله لك في حفظك.', style: TextStyle(fontSize: 14, height: 1.7, color: C.text))
          else
            for (final r in planPortion(left, pace))
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(children: [
                  Icon(Icons.bookmark_outline_rounded, size: 18, color: C.primary),
                  const SizedBox(width: 8),
                  Expanded(child: Text(runLabel(r), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5, height: 1.6, color: C.text))),
                ]),
              ),
        ]),
      ),
      AppButton('الحفظ والمراجعة', icon: Icons.school_rounded, onPressed: () => go(context, routeFor('/hifz')!).then((_) => _load())),
      AppButton('حفظي بالأجزاء', icon: Icons.view_week_rounded, outline: true, onPressed: () => go(context, routeFor('/hifz-juz')!)),
      Text('تُحسب الخطة مما علّمته محفوظًا في «الحفظ والمراجعة»، وتتغيّر كلما علّمت آيات جديدة. حفظ اليوم هو أول ما لم تحفظه من هدفك بترتيب المصحف.', style: mutedStyle.copyWith(fontSize: 12)),
    ]);
  }
}

// ───────────────────────────── بداية الجزء ─────────────────────────────

/// Ten of the thirty juz': the surah a juz' begins in, picked from four near surahs; or, for a surah that
/// only one juz' begins in, which juz' that is.
List<SurahQuestion> juzStartQuestions(SurahData d, math.Random r) {
  final perSurah = <int, int>{};
  for (final j in d.juzStarts) {
    perSurah[j.$3] = (perSurah[j.$3] ?? 0) + 1;
  }
  final out = <SurahQuestion>[];
  for (final (n, page, s, a) in ([...d.juzStarts]..shuffle(r)).take(10)) {
    final surah = d.surahs[s - 1];
    final note = '${juzLabel(n)} يبدأ من سورة ${surah.short}، آية ${toAr(a)} (ص ${toAr(page)})';
    if (out.length.isOdd && perSurah[s] == 1) {
      out.add(SurahQuestion(ask: 'أي جزء يبدأ في سورة ${surah.short}؟', answer: juzLabel(n), options: [for (final x in juzChoices(n, r)) juzLabel(x)], note: note));
      continue;
    }
    final near = [
      for (var k = s - 4; k <= s + 4; k++)
        if (k >= 1 && k <= d.surahs.length && k != s) k,
    ]..shuffle(r);
    final picks = [s, ...near.take(3)]..sort();
    out.add(SurahQuestion(ask: 'في أي سورة يبدأ ${juzLabel(n)}؟', answer: surah.short, options: [for (final k in picks) d.surahs[k - 1].short], note: note));
  }
  return out;
}

/// «بداية الجزء»: where each juz' of the mushaf begins.
class JuzStartScreen extends StatefulWidget {
  const JuzStartScreen({super.key});
  @override
  State<JuzStartScreen> createState() => _JuzStartScreenState();
}

class _JuzStartScreenState extends State<JuzStartScreen> {
  SurahData? data;

  @override
  void initState() {
    super.initState();
    SurahData.load().then((d) {
      if (mounted) setState(() => data = d);
    });
  }

  @override
  Widget build(BuildContext context) {
    final d = data;
    if (d == null) return const LoadingPage(title: 'بداية الجزء');
    return QuizPage(
      title: 'بداية الجزء',
      bestKey: 'juzStartBest',
      make: (r) => juzStartQuestions(d, r),
      top: Text('عشرة من أجزاء المصحف الثلاثين: في أي سورة يبدأ الجزء، أو أي جزء يبدأ في السورة.', style: mutedStyle.copyWith(fontSize: 12.5)),
    );
  }
}
