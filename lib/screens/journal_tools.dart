import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../routes.dart';
import '../services/prayer.dart' show gregMonths, prayerKeys, prayerNames, weekdays;
import '../services/quiz_log.dart';
import '../services/store.dart';
import '../services/tracker.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../widgets/ui.dart';
import 'insight_tools.dart' show dateLabel, readLog, weekValue;
import 'mushaf.dart';
import 'routine_tools.dart' show DayActivity, dayActivity;

/// v1.51.0: «أهداف الأسبوع», «سجلّ يومي» and «يوميات القراءة», counted from the tracker log, the reading log
/// (Store pagesRead) and the quiz log.

// ───────────────────────────── helpers ─────────────────────────────

/// Pages as runs of pages in a row: {1, 2, 3, 7, 9, 10} → (1, 3), (7, 7), (9, 10).
List<(int, int)> pageRanges(Iterable<int> pages) {
  final sorted = pages.toSet().toList()..sort();
  final out = <(int, int)>[];
  for (final p in sorted) {
    if (out.isNotEmpty && out.last.$2 == p - 1) {
      out[out.length - 1] = (out.last.$1, p);
    } else {
      out.add((p, p));
    }
  }
  return out;
}

/// «١ إلى ٣، ٧، ٩ إلى ١٠».
String rangesLabel(Iterable<int> pages) => [
      for (final r in pageRanges(pages)) r.$1 == r.$2 ? toAr(r.$1) : '${toAr(r.$1)} إلى ${toAr(r.$2)}',
    ].join('، ');

DateTime _day(DateTime d, [int add = 0]) => DateTime(d.year, d.month, d.day + add);

/// «الأربعاء ٩ ديسمبر».
String weekdayDate(DateTime d) => '${weekdays[d.weekday % 7]} ${toAr(d.day)} ${gregMonths[d.month - 1]}';

// ───────────────────────────── أهداف الأسبوع ─────────────────────────────

/// The Saturday that the week of [now] starts on.
DateTime weekStart(DateTime now) => _day(now, -((now.weekday % 7 + 1) % 7));

/// A goal of the week: what it counts (a measure of `weekValue`), the targets offered, the one to start with,
/// and the most a day can carry (five prayers, nine habits; null when a day has no limit).
typedef GoalKind = ({String id, String title, IconData icon, List<int> choices, int start, int? dayMax});

const goalKinds = <GoalKind>[
  (id: 'prayers', title: 'صلوات مسجّلة', icon: Icons.mosque_rounded, choices: [25, 30, 35], start: 35, dayMax: 5),
  (id: 'pages', title: 'صفحات من المصحف', icon: Icons.menu_book_rounded, choices: [7, 14, 20, 35, 70, 140], start: 20, dayMax: null),
  (id: 'habits', title: 'عادات منجزة', icon: Icons.task_alt_rounded, choices: [7, 14, 21, 35], start: 14, dayMax: 9),
  (id: 'quiz', title: 'أسئلة في الاختبارات', icon: Icons.school_rounded, choices: [10, 30, 50, 100], start: 30, dayMax: null),
];

/// The target kept for [k] (Store weekGoals), or its starting one when none of the offered ones is kept.
int goalTarget(Map goals, GoalKind k) {
  final v = goals[k.id];
  return v is num && k.choices.contains(v.toInt()) ? v.toInt() : k.start;
}

/// Where a goal stands: [done] since Saturday, [last] in the week before, [left] to the target, and [perDay],
/// what a day must carry to reach it by Friday (today counted).
typedef GoalProgress = ({GoalKind kind, int target, int done, int last, int left, int perDay});

/// Days left in the week of [now], today counted: seven on Saturday, one on Friday.
int weekDaysLeft(DateTime now) => 7 - (now.weekday % 7 + 1) % 7;

List<GoalProgress> goalProgress(Map goals, int Function(String measure, String day) value, DateTime now) {
  final start = weekStart(now);
  final soFar = 8 - weekDaysLeft(now);
  return [
    for (final k in goalKinds)
      () {
        var done = 0, last = 0;
        for (var i = 0; i < soFar; i++) {
          done += value(k.id, dateKey(_day(start, i)));
        }
        for (var i = 1; i <= 7; i++) {
          last += value(k.id, dateKey(_day(start, -i)));
        }
        final target = goalTarget(goals, k);
        final left = done >= target ? 0 : target - done;
        final days = weekDaysLeft(now);
        return (kind: k, target: target, done: done, last: last, left: left, perDay: (left + days - 1) ~/ days);
      }(),
  ];
}

/// The line under a goal's bar: met, or what is left, with the share of a day when a day can carry it.
String goalLeftLabel(GoalProgress x) {
  if (x.left == 0) return 'تحقّق الهدف';
  final max = x.kind.dayMax;
  return max != null && x.perDay > max ? 'الباقي ${toAr(x.left)}' : 'الباقي ${toAr(x.left)}، أي ${toAr(x.perDay)} في اليوم حتى الجمعة';
}

/// «أهداف الأسبوع»: four goals from Saturday to Friday, each with a target the person picks; the progress is
/// counted from the logs, nothing is ticked by hand.
class WeekGoalsScreen extends StatefulWidget {
  /// The day it is, for tests.
  final DateTime? now;
  const WeekGoalsScreen({super.key, this.now});
  @override
  State<WeekGoalsScreen> createState() => WeekGoalsScreenState();
}

class WeekGoalsScreenState extends State<WeekGoalsScreen> {
  Map<String, dynamic>? goals;
  Map tracker = const {}, quiz = const {};
  Map<String, Set<int>> pages = {};
  DateTime get now => widget.now ?? DateTime.now();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final v = await Future.wait([Store.get<Map>('weekGoals', {}), Tracker.all(), Store.get<Map>('pagesRead', {}), QuizLog.all()]);
    if (!mounted) return;
    setState(() {
      goals = Map<String, dynamic>.from(v[0]);
      tracker = v[1];
      pages = readLog(v[2]);
      quiz = v[3];
    });
  }

  void _pick(GoalKind k, int target) {
    HapticFeedback.selectionClick();
    setState(() => goals = {...?goals, k.id: target});
    Store.set('weekGoals', goals);
  }

  @override
  Widget build(BuildContext context) {
    final g = goals;
    if (g == null) return const LoadingPage(title: 'أهداف الأسبوع');
    final all = goalProgress(g, (m, d) => weekValue(m, d, tracker: tracker, pages: pages, quiz: quiz), now);
    final met = all.where((x) => x.left == 0).length;
    return AppPage(title: 'أهداف الأسبوع', children: [
      HeroBanner(
        kicker: 'من السبت إلى الجمعة',
        title: 'أهداف الأسبوع',
        subtitle: met == all.length ? 'ما شاء الله! حققت أهداف الأسبوع كلها.' : 'أربعة أهداف تختار مقدارها، ويُحسب تقدّمك من سجلاتك.',
        icon: Icons.flag_rounded,
        colors: G.gold,
        stats: [(met, 'أهداف تحققت'), (weekDaysLeft(now), 'باقٍ من الأيام')],
      ),
      for (final x in all)
        AppCard(
          padding: const EdgeInsets.all(S.md),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Icon(x.kind.icon, color: C.gold, size: 20),
              const SizedBox(width: 8),
              Expanded(child: Text(x.kind.title, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5, color: C.text))),
              Text('${toAr(x.done)} من ${toAr(x.target)}', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5, color: C.primary)),
            ]),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(value: (x.done / x.target).clamp(0.0, 1.0), minHeight: 9, backgroundColor: C.border, color: C.primaryFill),
            ),
            const SizedBox(height: 8),
            Text(
              goalLeftLabel(x),
              style: x.left == 0 ? TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5, color: C.primary) : TextStyle(fontSize: 13.5, color: C.text, height: 1.6),
            ),
            Text('الأسبوع الماضي: ${toAr(x.last)}', style: mutedStyle.copyWith(fontSize: 12.5)),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
              Text('الهدف:', style: mutedStyle.copyWith(fontSize: 12.5)),
              for (final c in x.kind.choices) ChoiceChip(label: Text(toAr(c)), selected: x.target == c, onSelected: (_) => _pick(x.kind, c)),
            ]),
          ]),
        ),
      AppButton('سجلّ يومي', icon: Icons.event_note_rounded, onPressed: () => go(context, routeFor('/day-log')!).then((_) => _load())),
      AppButton('أيامي في الأسبوع', icon: Icons.calendar_view_week_rounded, outline: true, onPressed: () => go(context, routeFor('/week-pattern')!)),
      Text('التقدّم من «متابعة العبادات» وسجل قراءتك واختباراتك، ولا يُعلَّم شيء باليد. الأهداف محفوظة على هاتفك فقط.', style: mutedStyle.copyWith(fontSize: 12)),
    ]);
  }
}

// ───────────────────────────── سجلّ يومي ─────────────────────────────

/// What was logged on a day: each prayer's state (0 not logged, 1 prayed, 2 in congregation), the habits done
/// (their names), the mushaf pages read, and the quizzes.
typedef DayLog = ({String day, Map<String, int> prayers, List<String> habits, List<int> pages, DayActivity quiz});

DayLog dayLogOf(String day, {required Map tracker, required Map<String, Set<int>> pages, required Map quiz}) {
  final rec = tracker[day] is Map ? tracker[day] as Map : const {};
  final p = (rec['prayers'] as Map?) ?? const {}, h = (rec['habits'] as Map?) ?? const {};
  return (
    day: day,
    prayers: {for (final k in prayerKeys) k: p[k] is num ? (p[k] as num).toInt().clamp(0, 2) : 0},
    habits: [for (final x in habits) if (h[x.$1] == true) x.$2],
    pages: (pages[day] ?? const <int>{}).toList()..sort(),
    quiz: dayActivity(quiz, day),
  );
}

/// Whether nothing at all was logged on the day.
bool dayEmpty(DayLog d) => d.prayers.values.every((v) => v == 0) && d.habits.isEmpty && d.pages.isEmpty && d.quiz.asked == 0;

/// «سجلّ يومي»: everything logged on one day, the prayers, the habits, the mushaf pages and the quizzes, with
/// the day before and the day after a tap away.
class DayLogScreen extends StatefulWidget {
  /// The day it is, for tests.
  final DateTime? now;
  /// The day to open on (today when null).
  final DateTime? day;
  const DayLogScreen({super.key, this.now, this.day});
  @override
  State<DayLogScreen> createState() => DayLogScreenState();
}

class DayLogScreenState extends State<DayLogScreen> {
  Map? tracker;
  Map quiz = const {};
  Map<String, Set<int>> pages = {};
  late DateTime day = _day(widget.day ?? today);
  DateTime get today => _day(widget.now ?? DateTime.now());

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
    if (t == null) return const LoadingPage(title: 'سجلّ يومي');
    final d = dayLogOf(dateKey(day), tracker: t, pages: pages, quiz: quiz);
    final isToday = day == today;
    final prayed = d.prayers.values.where((v) => v > 0).length;
    return AppPage(title: 'سجلّ يومي', children: [
      HeroBanner(
        kicker: isToday ? 'اليوم' : weekdays[day.weekday % 7],
        title: dateLabel(day),
        subtitle: dayEmpty(d) ? 'لا شيء مسجّل في هذا اليوم.' : 'ما سجّلته في هذا اليوم من صلاة وعادات وقراءة واختبارات.',
        icon: Icons.event_note_rounded,
        colors: G.night,
        stats: [(prayed, 'صلوات'), (d.pages.length, 'صفحات'), (d.quiz.asked, 'أسئلة')],
      ),
      PrevNextBar(
        prevLabel: 'اليوم السابق',
        prevTitle: weekdayDate(_day(day, -1)),
        onPrev: () => setState(() => day = _day(day, -1)),
        nextLabel: 'اليوم التالي',
        nextTitle: weekdayDate(_day(day, 1)),
        onNext: isToday ? null : () => setState(() => day = _day(day, 1)),
      ),
      const SectionTitle('الصلوات'),
      AppCard(
        padding: const EdgeInsets.symmetric(horizontal: S.md, vertical: S.sm),
        child: Column(children: [
          for (final k in prayerKeys)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(children: [
                Icon(
                  const [Icons.radio_button_unchecked_rounded, Icons.check_circle_rounded, Icons.groups_rounded][d.prayers[k]!],
                  size: 20,
                  color: d.prayers[k] == 0 ? C.muted : C.primary,
                ),
                const SizedBox(width: 10),
                Expanded(child: Text(prayerNames[k]!, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15, color: C.text))),
                Text(
                  const ['لم تُسجَّل', 'صلّيتها', 'في جماعة'][d.prayers[k]!],
                  style: TextStyle(fontSize: 13.5, fontWeight: d.prayers[k] == 0 ? FontWeight.w500 : FontWeight.w800, color: d.prayers[k] == 0 ? C.muted : C.primary),
                ),
              ]),
            ),
        ]),
      ),
      const SectionTitle('العادات'),
      _text(d.habits.isEmpty ? 'لم تُسجَّل عادات في هذا اليوم.' : d.habits.join('، '), d.habits.isEmpty),
      const SectionTitle('القراءة'),
      _text(d.pages.isEmpty ? 'لم تُسجَّل قراءة في المصحف.' : 'عدد الصفحات: ${toAr(d.pages.length)}\nالصفحات: ${rangesLabel(d.pages)}', d.pages.isEmpty),
      const SectionTitle('الاختبارات'),
      _text(
        d.quiz.asked == 0 ? 'لم يُسجَّل اختبار في هذا اليوم.' : 'الأسئلة: ${toAr(d.quiz.asked)}، الصحيح منها: ${toAr(d.quiz.right)}\n${d.quiz.titles.join('، ')}',
        d.quiz.asked == 0,
      ),
      if (!isToday) AppButton('عُد إلى اليوم', icon: Icons.today_rounded, outline: true, onPressed: () => setState(() => day = today)),
      AppButton('متابعة العبادات', icon: Icons.checklist_rounded, onPressed: () => go(context, routeFor('/tracker')!).then((_) => _load())),
      Text('سجل القراءة يحفظ آخر ١٢٠ يومًا، وسجل الاختبارات آخر ٩٠ يومًا، وكله على هاتفك فقط.', style: mutedStyle.copyWith(fontSize: 12)),
    ]);
  }

  Widget _text(String s, bool empty) => AppCard(
        padding: const EdgeInsets.all(S.md),
        child: Text(s, style: empty ? mutedStyle.copyWith(fontSize: 13.5) : TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5, color: C.text, height: 1.8)),
      );
}

// ───────────────────────────── يوميات القراءة ─────────────────────────────

/// A day of the reading log: the pages read on it.
typedef ReadDay = ({String day, List<int> pages});

/// The days with pages read, the newest first.
List<ReadDay> readDays(Map<String, Set<int>> log) => [
      for (final k in (log.keys.where((k) => log[k]!.isNotEmpty && DateTime.tryParse(k) != null).toList()..sort()).reversed) (day: k, pages: log[k]!.toList()..sort()),
    ];

/// «ديسمبر ٢٠٢٦», the month a day (date key) is in.
String monthLabel(String day) {
  final d = DateTime.parse(day);
  return '${gregMonths[d.month - 1]} ${toAr(d.year)}';
}

/// «يوميات القراءة»: every day with mushaf pages read in the kept log, month by month, with the pages of each.
/// Tap a day to see everything logged on it.
class ReadingLogScreen extends StatefulWidget {
  /// The day it is, for tests.
  final DateTime? now;
  const ReadingLogScreen({super.key, this.now});
  @override
  State<ReadingLogScreen> createState() => _ReadingLogScreenState();
}

class _ReadingLogScreenState extends State<ReadingLogScreen> {
  List<ReadDay>? days;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final raw = await Store.get<Map>('pagesRead', {});
    if (mounted) setState(() => days = readDays(readLog(raw)));
  }

  @override
  Widget build(BuildContext context) {
    final l = days;
    if (l == null) return const LoadingPage(title: 'يوميات القراءة');
    final total = l.fold<int>(0, (n, d) => n + d.pages.length);
    final most = l.fold<int>(0, (n, d) => d.pages.length > n ? d.pages.length : n);
    final months = <String, List<ReadDay>>{};
    for (final d in l) {
      months.putIfAbsent(monthLabel(d.day), () => []).add(d);
    }
    return AppPage(title: 'يوميات القراءة', children: [
      HeroBanner(
        kicker: 'آخر ١٢٠ يومًا',
        title: 'يوميات القراءة',
        subtitle: l.isEmpty ? 'لم تُسجَّل قراءة في المصحف بعد. تُحسب الصفحة بعد بقائها أمامك عشر ثوانٍ.' : 'كل يوم قرأت فيه من المصحف، وما قرأته من صفحات.',
        icon: Icons.auto_stories_rounded,
        colors: G.primary,
        stats: [(l.length, 'أيام قراءة'), (total, 'صفحة مسجّلة'), (most, 'في أعلى يوم')],
      ),
      for (final m in months.entries) ...[
        SectionTitle('${m.key} (${toAr(m.value.fold<int>(0, (n, d) => n + d.pages.length))})'),
        for (final d in m.value)
          AppCard(
            onTap: () => go(context, DayLogScreen(now: widget.now, day: DateTime.parse(d.day))).then((_) => _load()),
            padding: const EdgeInsets.symmetric(horizontal: S.md, vertical: 12),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(weekdayDate(DateTime.parse(d.day)), style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: C.text)),
                  Text('الصفحات: ${rangesLabel(d.pages)}', style: mutedStyle.copyWith(fontSize: 12.5)),
                ]),
              ),
              const SizedBox(width: 12),
              Text(toAr(d.pages.length), style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17, color: C.primary)),
              Icon(Icons.chevron_left_rounded, color: C.muted),
            ]),
          ),
      ],
      AppButton('اقرأ الآن', icon: Icons.menu_book_rounded, onPressed: () => go(context, const MushafScreen()).then((_) => _load())),
      AppButton('متى أختم؟', icon: Icons.event_available_rounded, outline: true, onPressed: () => go(context, routeFor('/khatma-forecast')!)),
      Text('الرقم بجانب كل يوم عدد الصفحات المقروءة فيه، وبجانب الشهر مجموعه. السجل على هاتفك فقط.', style: mutedStyle.copyWith(fontSize: 12)),
    ]);
  }
}
