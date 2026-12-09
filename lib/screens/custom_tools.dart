import 'dart:math' as math;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../routes.dart';
import '../services/prayer.dart' show gregMonths;
import '../services/quiz_log.dart';
import '../services/store.dart';
import '../services/tracker.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../widgets/ui.dart';
import 'extra_tools.dart' show glossaryQuestions;
import 'insight_tools.dart' show oneDecimal, readLog, weekMeasures, weekValue;
import 'journal_tools.dart' show weekStart;
import 'life_tools.dart' show namesQuestions;
import 'progress_tools.dart' show MixedData, loadMixedData;
import 'record_tools.dart' show BestKind, quizEntries;
import 'review_tools.dart' show missingWordQuestions;
import 'routine_tools.dart' show activityOf, dayActivity;
import 'study_tools.dart' show nextAyahQuestions, whoQuestions;
import 'surah_tools.dart' show QuizPage, SurahQuestion, surahQuestions;

/// v1.51.0: «اختبار مخصّص», «أسابيعي الثمانية» and «أوسمة الاختبارات».

// ───────────────────────────── اختبار مخصّص ─────────────────────────────

/// What «اختبار مخصّص» can ask from: the makers of the app's own quizzes. [ayah] ones take their ayahs from
/// the last juz' or the whole mushaf.
const quizSources = <({String id, String title, bool ayah})>[
  (id: 'surahs', title: 'السور', ayah: false),
  (id: 'names', title: 'الأسماء الحسنى', ayah: false),
  (id: 'glossary', title: 'المصطلحات', ayah: false),
  (id: 'prophets', title: 'الأنبياء', ayah: false),
  (id: 'sahaba', title: 'الصحابة', ayah: false),
  (id: 'missing', title: 'الكلمة الناقصة', ayah: true),
  (id: 'next', title: 'الآية التالية', ayah: true),
];

/// The lengths offered.
const customCounts = [5, 10, 15, 20];

/// Ten questions of the source [id], from its own quiz's maker.
List<SurahQuestion> sourceQuestions(String id, MixedData m, math.Random r, {required bool juzAmma}) => switch (id) {
      'surahs' => surahQuestions(m.d, r),
      'names' => namesQuestions(m.names, m.meanings, m.evidence, r),
      'glossary' => glossaryQuestions(m.terms, m.cats, r),
      'prophets' => whoQuestions(m.prophets, r, prophets: true),
      'sahaba' => whoQuestions(m.sahaba, r, prophets: false),
      'missing' => missingWordQuestions(m.d, r, juzAmma: juzAmma),
      'next' => nextAyahQuestions(m.d, r, juzAmma: juzAmma),
      _ => const [],
    };

/// [count] questions taken in turn from the sources in [kinds] (as even a share as the count allows), no
/// question twice, then shuffled. Fewer come back only when the sources run out of new questions.
List<SurahQuestion> customQuestions(MixedData m, math.Random r, {required Iterable<String> kinds, required int count, required bool juzAmma}) {
  final ids = [for (final s in quizSources) if (kinds.contains(s.id)) s.id];
  if (ids.isEmpty) return [];
  final pools = {for (final id in ids) id: <SurahQuestion>[]};
  final seen = <String>{};
  final out = <SurahQuestion>[];
  var dry = 0;
  for (var i = 0; out.length < count && dry < ids.length * 3; i++) {
    final pool = pools[ids[i % ids.length]]!;
    if (pool.isEmpty) pool.addAll(sourceQuestions(ids[i % ids.length], m, r, juzAmma: juzAmma));
    SurahQuestion? q;
    while (pool.isNotEmpty && q == null) {
      final c = pool.removeAt(0);
      if (seen.add('${c.ask}|${c.quran}')) q = c;
    }
    if (q == null) {
      dry++;
    } else {
      dry = 0;
      out.add(q);
    }
  }
  return out..shuffle(r);
}

/// The choices kept for «اختبار مخصّص» (Store customQuiz): known sources only, an offered length, else the
/// starting ones (every source, ten questions, the last juz').
({Set<String> kinds, int count, bool amma}) customChoices(Map kept) {
  final k = {
    for (final x in (kept['kinds'] as List? ?? const []))
      if (quizSources.any((s) => s.id == x)) '$x',
  };
  final c = kept['count'];
  return (
    kinds: kept['kinds'] is List ? k : {for (final s in quizSources) s.id},
    count: c is num && customCounts.contains(c.toInt()) ? c.toInt() : 10,
    amma: kept['amma'] != false,
  );
}

/// «اختبار مخصّص»: pick what the questions are about and how many, then answer them.
class CustomQuizScreen extends StatefulWidget {
  const CustomQuizScreen({super.key});
  @override
  State<CustomQuizScreen> createState() => CustomQuizScreenState();
}

class CustomQuizScreenState extends State<CustomQuizScreen> {
  MixedData? data;
  Set<String> kinds = {};
  int count = 10;
  bool amma = true;

  @override
  void initState() {
    super.initState();
    Future.wait([loadMixedData(), Store.get<Map>('customQuiz', {})]).then((v) {
      if (!mounted) return;
      final c = customChoices(v[1] as Map);
      setState(() {
        data = v[0] as MixedData;
        kinds = c.kinds;
        count = c.count;
        amma = c.amma;
      });
    });
  }

  void _set(VoidCallback change) {
    HapticFeedback.selectionClick();
    setState(change);
    Store.set('customQuiz', {'kinds': [for (final s in quizSources) if (kinds.contains(s.id)) s.id], 'count': count, 'amma': amma});
  }

  @override
  Widget build(BuildContext context) {
    final m = data;
    if (m == null) return const LoadingPage(title: 'اختبار مخصّص');
    final ayah = quizSources.any((s) => s.ayah && kinds.contains(s.id));
    return AppPage(title: 'اختبار مخصّص', children: [
      HeroBanner(
        kicker: 'على اختيارك',
        title: 'اختبار مخصّص',
        subtitle: 'اختر ما تُسأل عنه وعدد الأسئلة، ثم ابدأ.',
        icon: Icons.tune_rounded,
        colors: G.rose,
        stats: [(kinds.length, 'مصادر مختارة'), (count, 'عدد الأسئلة')],
      ),
      const SectionTitle('مصادر الأسئلة'),
      AppCard(
        padding: const EdgeInsets.all(S.md),
        child: Wrap(spacing: 8, runSpacing: 8, children: [
          for (final s in quizSources)
            ChoiceChip(label: Text(s.title), selected: kinds.contains(s.id), onSelected: (on) => _set(() => on ? kinds.add(s.id) : kinds.remove(s.id))),
        ]),
      ),
      const SectionTitle('عدد الأسئلة'),
      AppCard(
        padding: const EdgeInsets.all(S.md),
        child: Wrap(spacing: 8, runSpacing: 8, children: [
          for (final c in customCounts) ChoiceChip(label: Text(toAr(c)), selected: count == c, onSelected: (_) => _set(() => count = c)),
        ]),
      ),
      if (ayah) ...[
        const SectionTitle('آيات الأسئلة'),
        AppCard(
          padding: const EdgeInsets.all(S.md),
          child: Wrap(spacing: 8, runSpacing: 8, children: [
            ChoiceChip(label: const Text('جزء عمّ'), selected: amma, onSelected: (_) => _set(() => amma = true)),
            ChoiceChip(label: const Text('كل المصحف'), selected: !amma, onSelected: (_) => _set(() => amma = false)),
          ]),
        ),
      ],
      if (kinds.isEmpty)
        Text('اختر مصدرًا واحدًا على الأقل.', style: TextStyle(color: C.danger, fontWeight: FontWeight.w700, fontSize: 13.5))
      else
        AppButton(
          'ابدأ الاختبار',
          icon: Icons.play_arrow_rounded,
          onPressed: () => go(
            context,
            QuizPage(title: 'اختبار مخصّص', bestKey: 'customQuizBest', make: (r) => customQuestions(m, r, kinds: kinds, count: count, juzAmma: amma)),
          ),
        ),
      AppButton('اختباراتي', icon: Icons.school_rounded, outline: true, onPressed: () => go(context, routeFor('/my-quizzes')!)),
      Text('الأسئلة من اختبارات التطبيق نفسها، وتُوزَّع على المصادر المختارة بالتساوي ما أمكن. اختياراتك محفوظة على هاتفك فقط.', style: mutedStyle.copyWith(fontSize: 12)),
    ]);
  }
}

// ───────────────────────────── أسابيعي الثمانية ─────────────────────────────

/// A week (it starts on Saturday [start]) and what it adds up to; [current] is the week of today, not over yet.
typedef WeekTotal = ({DateTime start, int total, bool current});

/// The last [weeks] weeks, the oldest first and the week of [now] last (counted up to today).
List<WeekTotal> weekTotals(int Function(String day) value, DateTime now, {int weeks = 8}) {
  final first = weekStart(now), today = DateTime(now.year, now.month, now.day);
  return [
    for (var w = weeks - 1; w >= 0; w--)
      () {
        final start = DateTime(first.year, first.month, first.day - 7 * w);
        var total = 0;
        for (var i = 0; i < 7; i++) {
          final d = DateTime(start.year, start.month, start.day + i);
          if (d.isAfter(today)) break;
          total += value(dateKey(d));
        }
        return (start: start, total: total, current: w == 0);
      }(),
  ];
}

/// «أسابيعي الثمانية»: what each of the last eight weeks adds up to, for prayers, reading, habits and quiz
/// questions, with this week beside the average of the seven before it.
class WeekTrendScreen extends StatefulWidget {
  /// The day it is, for tests.
  final DateTime? now;
  const WeekTrendScreen({super.key, this.now});
  @override
  State<WeekTrendScreen> createState() => WeekTrendScreenState();
}

class WeekTrendScreenState extends State<WeekTrendScreen> {
  Map? tracker, quiz;
  Map<String, Set<int>> pages = {};
  String measure = 'prayers';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final v = await Future.wait([Tracker.all(), Store.get<Map>('pagesRead', {}), QuizLog.all()]);
    if (!mounted) return;
    setState(() {
      tracker = v[0];
      pages = readLog(v[1]);
      quiz = v[2];
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = tracker;
    if (t == null) return const LoadingPage(title: 'أسابيعي الثمانية');
    final weeks = weekTotals((d) => weekValue(measure, d, tracker: t, pages: pages, quiz: quiz ?? const {}), widget.now ?? DateTime.now());
    final m = weekMeasures.firstWhere((x) => x.$1 == measure);
    final top = weeks.fold<int>(0, (n, w) => math.max(n, w.total));
    final before = weeks.take(weeks.length - 1).fold<int>(0, (n, w) => n + w.total);
    // The first of the highest weeks is the one marked.
    final best = top == 0 ? null : weeks.firstWhere((w) => w.total == top);
    String label(WeekTotal w) => w.current ? 'هذا الأسبوع' : '${toAr(w.start.day)} ${gregMonths[w.start.month - 1]}';
    return AppPage(title: 'أسابيعي الثمانية', children: [
      HeroBanner(
        kicker: 'أسبوعًا بأسبوع',
        title: 'أسابيعي الثمانية',
        subtitle: top == 0
            ? 'لا شيء مسجّل من ${m.$2} في هذه الأسابيع بعد.'
            : '${m.$2}: هذا الأسبوع ${toAr(weeks.last.total)} حتى الآن، ومتوسط السبعة قبله ${oneDecimal(before / (weeks.length - 1))}',
        icon: Icons.stacked_bar_chart_rounded,
        colors: G.night,
        stats: [(top, 'أعلى أسبوع'), (weeks.fold<int>(0, (n, w) => n + w.total), 'المجموع')],
      ),
      ChipBar<String>(items: [for (final x in weekMeasures) (x.$1, x.$2)], value: measure, onChanged: (v) => setState(() => measure = v)),
      AppCard(
        padding: const EdgeInsets.all(S.md),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (final w in weeks)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Semantics(
                label: '${label(w)}: ${toAr(w.total)}',
                child: ExcludeSemantics(
                  child: Row(children: [
                    SizedBox(
                      width: 92,
                      child: Text(
                        label(w),
                        maxLines: 1,
                        style: TextStyle(fontSize: 13, fontWeight: w.current ? FontWeight.w800 : FontWeight.w500, color: w.current ? C.primary : C.text),
                      ),
                    ),
                    Expanded(
                      child: Container(
                        height: 12,
                        alignment: AlignmentDirectional.centerStart,
                        clipBehavior: Clip.antiAlias,
                        decoration: BoxDecoration(color: C.border, borderRadius: BorderRadius.circular(99)),
                        child: FractionallySizedBox(widthFactor: top == 0 ? 0 : w.total / top, heightFactor: 1, child: ColoredBox(color: w == best ? C.gold : C.primaryFill)),
                      ),
                    ),
                    SizedBox(width: 46, child: Text(toAr(w.total), textAlign: TextAlign.end, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5, color: C.text))),
                  ]),
                ),
              ),
            ),
          const SizedBox(height: S.sm),
          Text('كل سطر أسبوع يبدأ يوم السبت المذكور، والأسبوع الحالي لم يكتمل.', style: mutedStyle.copyWith(fontSize: 12)),
        ]),
      ),
      AppButton('أهداف الأسبوع', icon: Icons.flag_rounded, onPressed: () => go(context, routeFor('/week-goals')!)),
      AppButton('أيامي في الأسبوع', icon: Icons.calendar_view_week_rounded, outline: true, onPressed: () => go(context, routeFor('/week-pattern')!)),
      Text('يُحسب مما سجّلته في «متابعة العبادات» ومن سجل قراءتك واختباراتك. كل شيء محفوظ على هاتفك فقط.', style: mutedStyle.copyWith(fontSize: 12)),
    ]);
  }
}

// ───────────────────────────── أوسمة الاختبارات ─────────────────────────────

/// What the quiz badges are counted from: the quiz log's totals (quizzes finished, questions answered, days
/// with answers), the quizzes tried, whether any ten-question quiz was answered whole, the longest run of
/// «تحدي اليوم», and whether a day had twenty answers or more with nine in ten right.
typedef BadgeFacts = ({int quizzes, int asked, int activeDays, int tried, bool perfect, int challengeBest, bool sharpDay});

BadgeFacts badgeFacts({required Map log, required Map<String, int> bests, required int challengeBest, required DateTime now}) {
  final a = activityOf(log, now);
  var sharp = false;
  for (final k in log.keys) {
    final d = dayActivity(log, '$k');
    if (d.asked >= 20 && d.right * 10 >= d.asked * 9) sharp = true;
  }
  return (
    quizzes: a.quizzes,
    asked: a.asked,
    activeDays: a.activeDays,
    tried: quizEntries.where((q) => (bests[q.route] ?? 0) > 0).length,
    perfect: quizEntries.any((q) => q.kind == BestKind.ofTen && (bests[q.route] ?? 0) >= 10),
    challengeBest: challengeBest,
    sharpDay: sharp,
  );
}

/// A badge: how to earn it, and how far along ([have] of [need]).
typedef QuizBadge = ({String id, String title, String how, IconData icon, int have, int need});

List<QuizBadge> quizBadges(BadgeFacts f) => [
      (id: 'start', title: 'البداية', how: 'أنهِ اختبارًا واحدًا.', icon: Icons.flag_rounded, have: f.quizzes, need: 1),
      (id: 'hundred', title: 'مئة سؤال', how: 'أجب عن مئة سؤال.', icon: Icons.looks_one_rounded, have: f.asked, need: 100),
      (id: 'fiveHundred', title: 'خمسمئة سؤال', how: 'أجب عن خمسمئة سؤال.', icon: Icons.looks_5_rounded, have: f.asked, need: 500),
      (id: 'week', title: 'سبعة أيام', how: 'أجب عن أسئلة في سبعة أيام مختلفة.', icon: Icons.date_range_rounded, have: f.activeDays, need: 7),
      (id: 'month', title: 'ثلاثون يومًا', how: 'أجب عن أسئلة في ثلاثين يومًا مختلفًا.', icon: Icons.calendar_month_rounded, have: f.activeDays, need: 30),
      (id: 'perfect', title: 'العلامة الكاملة', how: 'أجب عن الأسئلة العشرة كلها صحيحة في أي اختبار.', icon: Icons.verified_rounded, have: f.perfect ? 1 : 0, need: 1),
      (id: 'sharp', title: 'يوم دقيق', how: 'أصب في تسعة من كل عشرة في يوم أجبت فيه عن عشرين سؤالًا فأكثر.', icon: Icons.track_changes_rounded, have: f.sharpDay ? 1 : 0, need: 1),
      (id: 'variety', title: 'متنوّع', how: 'جرّب عشرة اختبارات مختلفة.', icon: Icons.apps_rounded, have: f.tried, need: 10),
      (id: 'challenge', title: 'أسبوع التحدي', how: 'أنجز «تحدي اليوم» سبعة أيام متتالية.', icon: Icons.local_fire_department_rounded, have: f.challengeBest, need: 7),
    ];

/// The ids earned: those kept before ([kept], Store quizBadges) and those reached now. A badge stays once
/// earned, though the quiz log it was counted from keeps ninety days only.
Set<String> earnedBadges(List<QuizBadge> all, Iterable kept) => {
      for (final b in all)
        if (b.have >= b.need || kept.contains(b.id)) b.id,
    };

/// «أوسمة الاختبارات»: nine badges earned by answering in the quizzes, with how far along each one is.
class QuizBadgesScreen extends StatefulWidget {
  /// The day it is, for tests.
  final DateTime? now;
  const QuizBadgesScreen({super.key, this.now});
  @override
  State<QuizBadgesScreen> createState() => QuizBadgesScreenState();
}

class QuizBadgesScreenState extends State<QuizBadgesScreen> {
  List<QuizBadge>? all;
  Set<String> earned = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final bests = <String, int>{};
    for (final q in quizEntries) {
      var b = 0;
      for (final k in q.keys) {
        b = math.max(b, (await Store.get<num>(k, 0)).toInt());
      }
      bests[q.route] = b;
    }
    final log = await QuizLog.all();
    final kept = await Store.get<List>('quizBadges', []);
    final list = quizBadges(badgeFacts(log: log, bests: bests, challengeBest: (await Store.get<num>('dailyChallengeBest', 0)).toInt(), now: widget.now ?? DateTime.now()));
    final got = earnedBadges(list, kept);
    if (got.length > kept.toSet().length) await Store.set('quizBadges', [for (final b in list) if (got.contains(b.id)) b.id]);
    if (!mounted) return;
    setState(() {
      all = list;
      earned = got;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = all;
    if (l == null) return const LoadingPage(title: 'أوسمة الاختبارات');
    return AppPage(title: 'أوسمة الاختبارات', children: [
      HeroBanner(
        kicker: 'ثمرة المراجعة',
        title: 'أوسمة الاختبارات',
        subtitle: earned.length == l.length ? 'ما شاء الله! نلت الأوسمة كلها.' : 'تسعة أوسمة تنالها بالإجابة في اختبارات التطبيق.',
        icon: Icons.military_tech_rounded,
        colors: G.gold,
        stats: [(earned.length, 'أوسمة نلتها'), (l.length - earned.length, 'أوسمة باقية')],
      ),
      for (final b in l)
        AppCard(
          padding: const EdgeInsets.all(S.md),
          child: Row(children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(color: earned.contains(b.id) ? C.goldFill : C.border, shape: BoxShape.circle),
              child: Icon(b.icon, size: 22, color: earned.contains(b.id) ? Colors.white : C.muted),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(b.title, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5, color: C.text)),
                Text(b.how, style: mutedStyle.copyWith(fontSize: 12.5)),
                if (!earned.contains(b.id) && b.need > 1) ...[
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(99),
                    child: LinearProgressIndicator(value: (b.have / b.need).clamp(0.0, 1.0), minHeight: 6, backgroundColor: C.border, color: C.primaryFill),
                  ),
                ],
              ]),
            ),
            const SizedBox(width: 12),
            if (earned.contains(b.id))
              Text('نلته', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5, color: C.primary))
            else if (b.need > 1)
              Text('${toAr(math.min(b.have, b.need))} من ${toAr(b.need)}', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: C.muted)),
          ]),
        ),
      AppButton('اختباراتي', icon: Icons.school_rounded, onPressed: () => go(context, routeFor('/my-quizzes')!).then((_) => _load())),
      AppButton('سجلّ الاختبارات', icon: Icons.insights_rounded, outline: true, onPressed: () => go(context, routeFor('/quiz-activity')!)),
      Text('الأعداد من سجل الاختبارات (آخر ٩٠ يومًا) ومن أفضل نتائجك، والوسام الذي نلته يبقى. كل شيء محفوظ على هاتفك فقط.', style: mutedStyle.copyWith(fontSize: 12)),
    ]);
  }
}
