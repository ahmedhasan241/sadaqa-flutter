import 'dart:math' as math;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../data/repo.dart';
import '../routes.dart';
import '../services/prayer.dart' show gregMonths, prayerKeys;
import '../services/quran_tools.dart';
import '../services/store.dart';
import '../services/tracker.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../widgets/ui.dart';
import 'life_tools.dart' show namesClose;
import 'review_tools.dart' show monthReport;
import 'study_tools.dart' show people, whoApart, whoSkip;
import 'surah_tools.dart' show SurahData;

// ───────────────────────────── أرقامي القياسية ─────────────────────────────

/// A run of days in a row, and the day it ended on.
typedef Run = ({int length, DateTime? end});

int _prayed(Map? rec) => prayerKeys.where((k) => (((rec?['prayers'] as Map?)?[k] as num?) ?? 0) > 0).length;
bool _anything(Map? rec) => _prayed(rec) > 0 || ((rec?['habits'] as Map?)?.values.any((v) => v == true) ?? false);

/// The first day, up to today, with anything logged.
DateTime? firstLoggedDay(Map<String, dynamic> all, DateTime now) {
  final today = DateTime(now.year, now.month, now.day);
  DateTime? first;
  for (final e in all.entries) {
    final d = DateTime.tryParse(e.key);
    if (d == null || d.isAfter(today) || !_anything(e.value as Map?)) continue;
    if (first == null || d.isBefore(first)) first = DateTime(d.year, d.month, d.day);
  }
  return first;
}

/// The longest run of days, from the first logged day to today, on which [ok] holds. Of two equal runs the
/// later one is kept.
Run longestRun(Map<String, dynamic> all, DateTime now, bool Function(Map? rec) ok) {
  final first = firstLoggedDay(all, now);
  if (first == null) return (length: 0, end: null);
  final today = DateTime(now.year, now.month, now.day);
  var best = 0, run = 0;
  DateTime? end;
  for (var d = first; !d.isAfter(today); d = DateTime(d.year, d.month, d.day + 1)) {
    if (ok(all[dateKey(d)] as Map?)) {
      run++;
      if (run >= best) {
        best = run;
        end = d;
      }
    } else {
      run = 0;
    }
  }
  return (length: best, end: end);
}

/// Days in a row up to today on which [ok] holds; a today that is not done yet does not break the run.
int currentRun(Map<String, dynamic> all, DateTime now, bool Function(Map? rec) ok) {
  var d = DateTime(now.year, now.month, now.day);
  if (!ok(all[dateKey(d)] as Map?)) d = DateTime(d.year, d.month, d.day - 1);
  var n = 0;
  while (ok(all[dateKey(d)] as Map?)) {
    n++;
    d = DateTime(d.year, d.month, d.day - 1);
  }
  return n;
}

/// The user's own bests, counted from the tracker log and the reading log.
class Records {
  final DateTime? first;
  /// Days with anything logged, and the prayers logged on them.
  final int days, prayers, jamaah;
  /// The longest run of days with all five prayers, and the run up to today.
  final Run full;
  final int current;
  final Run fajr;
  /// The habit with the longest run, and the habit logged on most days.
  final (String key, Run run)? habitRun;
  final (String key, int days)? topHabit;
  /// The day with most pages read, among the days the reading log keeps.
  final (DateTime day, int pages)? topPages;
  /// The month with the largest share of its prayers logged, among months with a week or more counted.
  final (int year, int month, int percent)? bestMonth;
  const Records({required this.first, required this.days, required this.prayers, required this.jamaah, required this.full, required this.current, required this.fajr, this.habitRun, this.topHabit, this.topPages, this.bestMonth});
}

Records records(Map<String, dynamic> all, Map<String, int> pages, DateTime now) {
  final today = DateTime(now.year, now.month, now.day);
  final first = firstLoggedDay(all, now);
  var days = 0, prayers = 0, jamaah = 0;
  final perHabit = {for (final h in habits) h.$1: 0};
  if (first != null) {
    for (var d = first; !d.isAfter(today); d = DateTime(d.year, d.month, d.day + 1)) {
      final rec = all[dateKey(d)] as Map?;
      if (!_anything(rec)) continue;
      days++;
      prayers += _prayed(rec);
      jamaah += prayerKeys.where((k) => (rec?['prayers'] as Map?)?[k] == 2).length;
      for (final h in habits) {
        if ((rec?['habits'] as Map?)?[h.$1] == true) perHabit[h.$1] = perHabit[h.$1]! + 1;
      }
    }
  }
  (String, Run)? habitRun;
  (String, int)? topHabit;
  for (final h in habits) {
    final run = longestRun(all, now, (rec) => (rec?['habits'] as Map?)?[h.$1] == true);
    if (run.length > (habitRun?.$2.length ?? 0)) habitRun = (h.$1, run);
    if (perHabit[h.$1]! > (topHabit?.$2 ?? 0)) topHabit = (h.$1, perHabit[h.$1]!);
  }
  (DateTime, int)? topPages;
  for (final e in pages.entries) {
    final d = DateTime.tryParse(e.key);
    if (d == null || d.isAfter(today) || e.value <= 0) continue;
    if (topPages == null || e.value > topPages.$2 || (e.value == topPages.$2 && d.isAfter(topPages.$1))) topPages = (d, e.value);
  }
  (int, int, int)? bestMonth;
  if (first != null) {
    for (var m = DateTime(first.year, first.month); !m.isAfter(today); m = DateTime(m.year, m.month + 1)) {
      final r = monthReport(all, const {}, m.year, m.month, now);
      if (r.days >= 7 && r.prayers > 0 && r.percent >= (bestMonth?.$3 ?? 0)) bestMonth = (m.year, m.month, r.percent);
    }
  }
  return Records(
    first: first,
    days: days,
    prayers: prayers,
    jamaah: jamaah,
    full: longestRun(all, now, (rec) => _prayed(rec) == 5),
    current: currentRun(all, now, (rec) => _prayed(rec) == 5),
    fajr: longestRun(all, now, (rec) => (((rec?['prayers'] as Map?)?['Fajr'] as num?) ?? 0) > 0),
    habitRun: habitRun,
    topHabit: topHabit,
    topPages: topPages,
    bestMonth: bestMonth,
  );
}

String _date(DateTime d) => '${toAr(d.day)} ${gregMonths[d.month - 1]} ${toAr(d.year)}';

/// «أرقامي القياسية»: the user's own bests, counted from «متابعة العبادات» and the reading log each time.
class RecordsScreen extends StatefulWidget {
  const RecordsScreen({super.key});
  @override
  State<RecordsScreen> createState() => _RecordsScreenState();
}

class _RecordsScreenState extends State<RecordsScreen> {
  Records? data;

  @override
  void initState() {
    super.initState();
    Future.wait([Tracker.all(), QuranTools.pagesReadByDay()]).then((v) {
      if (mounted) setState(() => data = records(v[0], v[1] as Map<String, int>, DateTime.now()));
    });
  }

  Widget _row(IconData icon, String label, String value, String? detail) => AppCard(
        padding: const EdgeInsets.all(S.md),
        child: Row(children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(color: C.primarySoft, borderRadius: BorderRadius.circular(R.md)),
            child: Icon(icon, color: C.primary, size: 22),
          ),
          const SizedBox(width: S.md),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label, style: mutedStyle.copyWith(fontSize: 12.5)),
              Text(value, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: C.text, height: 1.5)),
              if (detail != null) Text(detail, style: mutedStyle.copyWith(fontSize: 12.5, height: 1.5)),
            ]),
          ),
        ]),
      );

  String? _ended(Run r, DateTime now) {
    final e = r.end;
    if (e == null) return null;
    final today = DateTime(now.year, now.month, now.day);
    return !e.isBefore(DateTime(today.year, today.month, today.day - 1)) ? 'مستمرة حتى الآن' : 'انتهت يوم ${_date(e)}';
  }

  @override
  Widget build(BuildContext context) {
    final r = data;
    if (r == null) return const LoadingPage(title: 'أرقامي القياسية');
    final now = DateTime.now();
    String habit(String key) => habits.firstWhere((h) => h.$1 == key).$2;
    return AppPage(title: 'أرقامي القياسية', children: [
      HeroBanner(
        kicker: r.first == null ? 'من سجلّك أنت' : 'منذ ${_date(r.first!)}',
        title: 'أرقامي القياسية',
        subtitle: r.first == null ? 'سجّل صلواتك وأعمالك في «متابعة العبادات» لتظهر أرقامك هنا.' : 'أفضل ما وصلت إليه، لتسابق نفسك لا غيرك.',
        icon: Icons.emoji_events_rounded,
        colors: G.gold,
        stats: [(r.days, 'يوم مسجل'), (r.prayers, 'صلاة مسجلة'), (r.jamaah, 'في جماعة')],
      ),
      if (r.first != null) ...[
        const SectionTitle('الصلاة'),
        _row(Icons.local_fire_department_rounded, 'أطول سلسلة أيام بصلواتها الخمس', r.full.length == 0 ? 'لم تكتمل بعد' : arCount(r.full.length, daysN), r.full.length == 0 ? null : _ended(r.full, now)),
        _row(Icons.bolt_rounded, 'سلسلتك الآن', r.current == 0 ? 'ابدأها اليوم' : arCount(r.current, daysN), r.current > 0 && r.current == r.full.length ? 'هذا رقمك القياسي، واصل!' : null),
        _row(Icons.wb_twilight_rounded, 'أطول سلسلة لصلاة الفجر', r.fajr.length == 0 ? 'لم تُسجَّل بعد' : arCount(r.fajr.length, daysN), r.fajr.length == 0 ? null : _ended(r.fajr, now)),
        if (r.bestMonth != null) _row(Icons.insights_rounded, 'أفضل شهر', '${gregMonths[r.bestMonth!.$2 - 1]} ${toAr(r.bestMonth!.$1)}', 'سجّلت ${toAr(r.bestMonth!.$3)}٪ من صلواته'),
        const SectionTitle('الأعمال والقرآن'),
        if (r.habitRun != null) _row(Icons.repeat_rounded, 'أطول سلسلة لعادة', '${habit(r.habitRun!.$1)}: ${arCount(r.habitRun!.$2.length, daysN)}', _ended(r.habitRun!.$2, now)),
        if (r.topHabit != null) _row(Icons.star_rounded, 'أكثر عادة سجّلتها', '${habit(r.topHabit!.$1)}: ${arCount(r.topHabit!.$2, daysN)}', null),
        if (r.habitRun == null) _row(Icons.repeat_rounded, 'العادات', 'لم تُسجَّل بعد', null),
        _row(Icons.menu_book_rounded, 'أكثر يوم قراءة', r.topPages == null ? 'لا صفحات مسجّلة' : arCount(r.topPages!.$2, pagesN), r.topPages == null ? null : 'يوم ${_date(r.topPages!.$1)} (من آخر ١٢٠ يومًا)'),
        AppButton('حصاد السنة', icon: Icons.calendar_view_month_rounded, outline: true, onPressed: () => go(context, routeFor('/year-report')!)),
      ] else
        AppButton('متابعة العبادات', icon: Icons.checklist_rounded, onPressed: () => go(context, routeFor('/tracker')!)),
      Text('الأرقام تُحسب مما سجّلته أنت فقط، وهي محفوظة على هاتفك.', style: mutedStyle.copyWith(fontSize: 12)),
    ]);
  }
}

// ───────────────────────────── وصّل ─────────────────────────────

/// A pair to match: [a] is the short side (a name), [b] what goes with it.
typedef MatchPair = ({String a, String b});

String _bare(String s) => s.replaceAll(RegExp('[^ء-يٱ]'), '').replaceAll('ٱ', 'ا');

/// The names with a meaning short enough for a card.
List<MatchPair> namePairs(List<String> names, List<String> meanings, {int longest = 60}) => [
      for (var i = 0; i < names.length; i++)
        if (meanings[i].length <= longest) (a: names[i], b: meanings[i]),
    ];

/// The surahs whose first ayah is theirs alone (not «الٓمٓ» or «حمٓ»), is short, and is not their own name.
List<MatchPair> surahPairs(SurahData d, {int longest = 60}) {
  final count = <String, int>{};
  for (final s in d.surahs) {
    count[_bare(s.first)] = (count[_bare(s.first)] ?? 0) + 1;
  }
  return [
    for (final s in d.surahs)
      if (s.first.isNotEmpty && s.first.length <= longest && count[_bare(s.first)] == 1 && _bare(s.first) != _bare(s.short)) (a: 'سورة ${s.short}', b: s.first),
  ];
}

/// The prophets and companions that «مَن هو؟» asks about, with their descriptions.
List<MatchPair> peoplePairs(Map prophets, Map sahaba, {int longest = 60}) => [
      for (final p in [...people(prophets, 'prophets'), ...people(sahaba, 'sahaba')])
        if (!whoSkip.contains(p.id) && !whoApart.containsKey(p.id) && !whoApart.containsValue(p.id) && p.title.isNotEmpty && p.title.length <= longest) (a: p.name, b: p.title),
    ];

/// [size] pairs for a round. With [apart], no two of them are close (names of one root).
List<MatchPair> matchRound(List<MatchPair> pool, math.Random r, {int size = 5, bool Function(String a, String b)? apart}) {
  final out = <MatchPair>[];
  for (final p in pool.toList()..shuffle(r)) {
    if (out.length == size) break;
    if (out.any((o) => o.a == p.a || o.b == p.b || (apart != null && apart(o.a, p.a)))) continue;
    out.add(p);
  }
  return out;
}

/// «وصّل»: five pairs in two columns; tap a card, then the card that goes with it.
class MatchScreen extends StatefulWidget {
  /// A fixed source of chance, for tests.
  final math.Random? random;
  const MatchScreen({super.key, this.random});
  @override
  State<MatchScreen> createState() => MatchScreenState();
}

class MatchScreenState extends State<MatchScreen> {
  late final math.Random _r = widget.random ?? math.Random();
  Map<String, List<MatchPair>>? pools;
  String set = 'names';
  List<MatchPair> round = [];
  /// The order the two columns are drawn in: indexes into [round].
  List<int> left = [], right = [];
  final matched = <int>{};
  /// The card picked and waiting for its pair: (column, index into [round]).
  (bool isLeft, int at)? picked;
  (int, int)? wrong;
  int mistakes = 0, rounds = 0, streak = 0, best = 0;

  @override
  void initState() {
    super.initState();
    Future.wait([Repo.load('asma'), SurahData.load(), Repo.load('prophets'), Repo.load('sahaba'), Store.get<String>('matchSet', 'names'), Store.get<int>('matchBest', 0)]).then((v) {
      if (!mounted) return;
      final asma = v[0] as Map;
      setState(() {
        pools = {
          'names': namePairs((asma['ASMA'] as List).cast<String>(), (asma['MEANINGS'] as List).cast<String>()),
          'surahs': surahPairs(v[1] as SurahData),
          'people': peoplePairs(v[2] as Map, v[3] as Map),
        };
        final s = v[4] as String;
        set = pools!.containsKey(s) ? s : 'names';
        best = v[5] as int;
        _next();
      });
    });
  }

  void _next() {
    round = matchRound(pools![set]!, _r, apart: set == 'names' ? namesClose : null);
    left = List.generate(round.length, (i) => i)..shuffle(_r);
    do {
      right = List.generate(round.length, (i) => i)..shuffle(_r);
    } while (right.indexed.every((e) => e.$2 == left[e.$1]));
    matched.clear();
    picked = null;
    wrong = null;
    mistakes = 0;
  }

  void _tap(bool isLeft, int i) {
    if (matched.contains(i)) return;
    final p = picked;
    if (p == null || p.$1 == isLeft) {
      HapticFeedback.selectionClick();
      setState(() {
        picked = (isLeft, i);
        wrong = null;
      });
      return;
    }
    if (p.$2 != i) {
      HapticFeedback.heavyImpact();
      setState(() {
        wrong = isLeft ? (i, p.$2) : (p.$2, i);
        picked = null;
        mistakes++;
      });
      return;
    }
    HapticFeedback.selectionClick();
    setState(() {
      matched.add(i);
      picked = null;
      wrong = null;
      if (matched.length == round.length) {
        rounds++;
        streak = mistakes == 0 ? streak + 1 : 0;
        if (streak > best) {
          best = streak;
          Store.set('matchBest', best);
        }
      }
    });
  }

  Widget _card(bool isLeft, int i) {
    final on = matched.contains(i), sel = picked == (isLeft, i), bad = wrong != null && (isLeft ? wrong!.$1 : wrong!.$2) == i;
    final quran = !isLeft && set == 'surahs';
    return Padding(
      padding: const EdgeInsets.only(bottom: S.sm),
      child: Semantics(
        button: !on,
        selected: sel,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => _tap(isLeft, i),
          child: Container(
            constraints: const BoxConstraints(minHeight: 74),
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: on ? C.primarySoft : (bad ? C.roseSoft : C.card),
              borderRadius: BorderRadius.circular(R.md),
              border: Border.all(color: on || sel ? C.primary : (bad ? C.danger : C.border), width: sel ? 2.5 : 1.5),
            ),
            child: Text(
              isLeft ? round[i].a : round[i].b,
              textAlign: TextAlign.center,
              style: quran ? quranStyle.copyWith(fontSize: 17, height: 1.8) : TextStyle(fontWeight: isLeft ? FontWeight.w800 : FontWeight.w600, fontSize: isLeft ? 15.5 : 13.5, height: 1.5, color: C.text),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (pools == null) return const LoadingPage(title: 'وصّل');
    final done = matched.length == round.length;
    return AppPage(title: 'وصّل', children: [
      HeroBanner(
        kicker: 'لعبة توصيل',
        title: 'وصّل كل بطاقة بما يناسبها',
        subtitle: 'اضغط بطاقة من عمود، ثم البطاقة التي تناسبها من العمود الآخر.',
        icon: Icons.compare_arrows_rounded,
        colors: G.sky,
        stats: [(rounds, 'جولة'), (streak, 'بلا خطأ الآن'), (best, 'أفضل سلسلة')],
      ),
      ChipBar<String>(
        items: const [('names', 'الأسماء الحسنى'), ('surahs', 'أوائل السور'), ('people', 'الألقاب')],
        value: set,
        onChanged: (v) {
          Store.set('matchSet', v);
          setState(() {
            set = v;
            _next();
          });
        },
      ),
      Row(children: [
        Expanded(child: Text(done ? 'أحسنت، اكتملت الجولة' : 'وصّلت ${toAr(matched.length)} من ${toAr(round.length)}', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5, color: C.text))),
        Text('الأخطاء: ${toAr(mistakes)}', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, color: mistakes == 0 ? C.muted : C.danger)),
      ]),
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(flex: 4, child: Column(children: [for (final i in left) _card(true, i)])),
        const SizedBox(width: S.sm),
        Expanded(flex: 6, child: Column(children: [for (final i in right) _card(false, i)])),
      ]),
      AppButton(done ? 'جولة جديدة' : 'بطاقات أخرى', icon: done ? Icons.refresh_rounded : Icons.shuffle_rounded, outline: !done, onPressed: () => setState(_next)),
      Text(
        switch (set) {
          'names' => 'الأسماء ومعانيها من «أسماء الله الحسنى» في التطبيق.',
          'surahs' => 'أوائل السور من نص المصحف الذي يعرضه التطبيق.',
          _ => 'الألقاب من «قصص الأنبياء» و«قصص الصحابة» في التطبيق.',
        },
        style: mutedStyle.copyWith(fontSize: 12),
      ),
    ]);
  }
}

// ───────────────────────────── اختباراتي ─────────────────────────────

/// How a best score is worded: out of ten questions, a run of rounds without a mistake, a bare number, or a
/// run of days.
enum BestKind { ofTen, rounds, plain, days }

/// One of the app's quizzes: where it opens, and the store keys its best scores are kept under.
typedef QuizEntry = ({String title, String route, IconData icon, List<String> keys, BestKind kind, bool quran});

const quizEntries = <QuizEntry>[
  (title: 'اختبار السور', route: '/surah-quiz', icon: Icons.quiz_rounded, keys: ['surahQuizBest'], kind: BestKind.ofTen, quran: true),
  (title: 'الكلمة الناقصة', route: '/missing-word', icon: Icons.space_bar_rounded, keys: ['missingWordBest', 'missingWordBestAmma'], kind: BestKind.ofTen, quran: true),
  (title: 'الآية التالية', route: '/next-ayah', icon: Icons.skip_next_rounded, keys: ['nextAyahBest', 'nextAyahBestAmma'], kind: BestKind.ofTen, quran: true),
  (title: 'خاتمة الآية', route: '/ayah-ending', icon: Icons.last_page_rounded, keys: ['ayahEndingBest', 'ayahEndingBestAmma'], kind: BestKind.ofTen, quran: true),
  (title: 'مِن أي سورة؟', route: '/which-surah', icon: Icons.travel_explore_rounded, keys: ['whichSurahBest', 'whichSurahBestAmma'], kind: BestKind.ofTen, quran: true),
  (title: 'في أي جزء؟', route: '/which-juz', icon: Icons.explore_rounded, keys: ['whichJuzBest'], kind: BestKind.ofTen, quran: true),
  (title: 'بداية الجزء', route: '/juz-start', icon: Icons.flag_rounded, keys: ['juzStartBest'], kind: BestKind.ofTen, quran: true),
  (title: 'احزر السورة', route: '/guess-surah', icon: Icons.lightbulb_rounded, keys: ['guessSurahBest'], kind: BestKind.plain, quran: true),
  (title: 'اختبر ما قرأت', route: '/read-quiz', icon: Icons.fact_check_rounded, keys: ['readQuizBest'], kind: BestKind.plain, quran: true),
  (title: 'اختبر سورة', route: '/surah-test', icon: Icons.quiz_rounded, keys: ['surahTestBest'], kind: BestKind.plain, quran: true),
  (title: 'اختبر جزءًا', route: '/juz-test', icon: Icons.fact_check_rounded, keys: ['juzTestBest'], kind: BestKind.ofTen, quran: true),
  (title: 'اختبر محفوظي', route: '/hifz-quiz', icon: Icons.psychology_alt_rounded, keys: ['hifzQuizBest'], kind: BestKind.ofTen, quran: true),
  (title: 'رتّب السور', route: '/surah-order', icon: Icons.sort_rounded, keys: ['surahOrderBest'], kind: BestKind.rounds, quran: true),
  (title: 'رتّب الآيات', route: '/ayah-order', icon: Icons.sort_rounded, keys: ['ayahOrderBest'], kind: BestKind.rounds, quran: true),
  (title: 'المتشابهات', route: '/mutashabihat', icon: Icons.compare_rounded, keys: ['mutashBest'], kind: BestKind.plain, quran: true),
  (title: 'أحكام التجويد', route: '/tajweed', icon: Icons.record_voice_over_rounded, keys: ['tajweedBest'], kind: BestKind.plain, quran: true),
  (title: 'اختبار الأسماء الحسنى', route: '/names-quiz', icon: Icons.auto_awesome_rounded, keys: ['namesQuizBest'], kind: BestKind.ofTen, quran: false),
  (title: 'اختبار المصطلحات', route: '/glossary-quiz', icon: Icons.translate_rounded, keys: ['glossaryQuizBest'], kind: BestKind.ofTen, quran: false),
  (title: 'مَن هو؟', route: '/who-is', icon: Icons.person_search_rounded, keys: ['whoIsBest', 'whoIsBestSahaba'], kind: BestKind.ofTen, quran: false),
  (title: 'رتّب أحداث السيرة', route: '/seerah-order', icon: Icons.timeline_rounded, keys: ['seerahOrderBest'], kind: BestKind.rounds, quran: false),
  (title: 'تحدي اليوم', route: '/daily-challenge', icon: Icons.today_rounded, keys: ['dailyChallengeBest'], kind: BestKind.days, quran: false),
  (title: 'الاختبار المنوّع', route: '/mixed-quiz', icon: Icons.shuffle_rounded, keys: ['mixedQuizBest'], kind: BestKind.ofTen, quran: false),
  (title: 'اختبار مخصّص', route: '/custom-quiz', icon: Icons.tune_rounded, keys: ['customQuizBest'], kind: BestKind.plain, quran: false),
  (title: 'صح أم خطأ', route: '/true-false', icon: Icons.rule_folder_rounded, keys: ['trueFalseBest'], kind: BestKind.ofTen, quran: false),
  (title: 'سباق الدقيقة', route: '/minute-race', icon: Icons.timer_rounded, keys: ['minuteRaceBest'], kind: BestKind.plain, quran: false),
  (title: 'وصّل', route: '/match', icon: Icons.compare_arrows_rounded, keys: ['matchBest'], kind: BestKind.rounds, quran: false),
];

/// The words under a quiz's name, for its best score.
String bestLabel(BestKind kind, int best) => best <= 0
    ? 'لم تجرّبه بعد'
    : switch (kind) {
        BestKind.ofTen => 'أفضل نتيجة: ${toAr(best)} من ١٠',
        BestKind.rounds => 'أفضل سلسلة بلا خطأ: ${toAr(best)}',
        BestKind.plain => 'أفضل نتيجة: ${toAr(best)}',
        BestKind.days => 'أطول سلسلة أيام: ${toAr(best)}',
      };

/// «اختباراتي»: every quiz and game of the app in one place, with the best score kept for each.
class MyQuizzesScreen extends StatefulWidget {
  const MyQuizzesScreen({super.key});
  @override
  State<MyQuizzesScreen> createState() => _MyQuizzesScreenState();
}

class _MyQuizzesScreenState extends State<MyQuizzesScreen> {
  Map<String, int>? best;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final out = <String, int>{};
    for (final q in quizEntries) {
      var b = 0;
      for (final k in q.keys) {
        b = math.max(b, await Store.get<int>(k, 0));
      }
      out[q.route] = b;
    }
    if (mounted) setState(() => best = out);
  }

  Future<void> _open(String route) async {
    await go(context, routeFor(route)!);
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final b = best;
    if (b == null) return const LoadingPage(title: 'اختباراتي');
    final tried = b.values.where((v) => v > 0).length;
    final full = quizEntries.where((q) => q.kind == BestKind.ofTen && b[q.route] == 10).length;
    Widget row(QuizEntry q) => AppCard(
          onTap: () => _open(q.route),
          padding: const EdgeInsets.all(S.md),
          child: Row(children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(color: C.primarySoft, borderRadius: BorderRadius.circular(R.md)),
              child: Icon(q.icon, color: C.primary, size: 22),
            ),
            const SizedBox(width: S.md),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(q.title, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5, color: C.text)),
                Text(bestLabel(q.kind, b[q.route]!), style: b[q.route]! > 0 ? TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5, color: C.primary) : mutedStyle.copyWith(fontSize: 12.5)),
              ]),
            ),
            if (q.kind == BestKind.ofTen && b[q.route] == 10) Icon(Icons.verified_rounded, color: C.gold, size: 20),
            Icon(Icons.chevron_left_rounded, color: C.muted),
          ]),
        );
    return AppPage(title: 'اختباراتي', children: [
      HeroBanner(
        kicker: 'راجع ما تعلّمت',
        title: 'اختباراتي',
        subtitle: 'كل اختبارات التطبيق وألعابه في مكان واحد، مع أفضل نتيجة لك في كل منها.',
        icon: Icons.school_rounded,
        colors: G.dusk,
        stats: [(quizEntries.length, 'اختبار ولعبة'), (tried, 'جرّبتها'), (full, 'علامة كاملة')],
      ),
      const SectionTitle('القرآن الكريم'),
      for (final q in quizEntries.where((q) => q.quran)) row(q),
      const SectionTitle('العلم والسيرة'),
      for (final q in quizEntries.where((q) => !q.quran)) row(q),
      AppButton('مراجعتي اليوم', icon: Icons.checklist_rounded, onPressed: () => go(context, routeFor('/today-review')!)),
      AppButton('سجلّ الاختبارات', icon: Icons.insights_rounded, outline: true, onPressed: () => go(context, routeFor('/quiz-activity')!)),
      AppButton('أخطائي', icon: Icons.rule_rounded, outline: true, onPressed: () => go(context, routeFor('/mistakes')!)),
      AppButton('بطاقات المراجعة', icon: Icons.style_rounded, outline: true, onPressed: () => go(context, routeFor('/flashcards')!)),
      Text('النتائج محفوظة على هاتفك فقط.', style: mutedStyle.copyWith(fontSize: 12)),
    ]);
  }
}
