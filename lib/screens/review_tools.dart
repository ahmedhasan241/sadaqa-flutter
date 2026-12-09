import 'dart:math' as math;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../data/repo.dart';
import '../routes.dart';
import '../services/prayer.dart' show gregMonths, prayerKeys, prayerNames;
import '../services/quran_tools.dart';
import '../services/store.dart';
import '../services/tracker.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../widgets/ui.dart';
import 'surah_tools.dart' show QuizPage, SurahData, SurahFacts, SurahQuestion;

// ───────────────────────────── حصاد الشهر ─────────────────────────────

/// One month of the tracker log and the reading log, for «حصاد الشهر».
class MonthReport {
  final int year, month;
  /// Days counted: the whole month, or up to today in the month we are in.
  final int days;
  final int prayers, fullDays, jamaah, pages;
  final Map<String, int> perPrayer, perHabit;
  const MonthReport({required this.year, required this.month, required this.days, required this.prayers, required this.fullDays, required this.jamaah, required this.pages, required this.perPrayer, required this.perHabit});

  /// The share of the month's prayers that were logged, out of a hundred.
  int get percent => days == 0 ? 0 : prayers * 100 ~/ (days * 5);
}

/// [pages] is the reading log: pages read by date key.
MonthReport monthReport(Map<String, dynamic> all, Map<String, int> pages, int year, int month, DateTime now) {
  final last = DateTime(year, month + 1, 0).day;
  final current = now.year == year && now.month == month;
  final future = DateTime(year, month).isAfter(DateTime(now.year, now.month));
  final days = future ? 0 : (current ? now.day : last);
  var prayers = 0, full = 0, jamaah = 0, read = 0;
  final perPrayer = {for (final k in prayerKeys) k: 0}, perHabit = {for (final h in habits) h.$1: 0};
  for (var d = 1; d <= days; d++) {
    final key = dateKey(DateTime(year, month, d));
    final rec = all[key] as Map?;
    final p = (rec?['prayers'] as Map?) ?? const {}, h = (rec?['habits'] as Map?) ?? const {};
    var n = 0;
    for (final k in prayerKeys) {
      final s = ((p[k] as num?) ?? 0).toInt();
      if (s > 0) {
        n++;
        perPrayer[k] = perPrayer[k]! + 1;
      }
      if (s == 2) jamaah++;
    }
    prayers += n;
    if (n == 5) full++;
    for (final x in habits) {
      if (h[x.$1] == true) perHabit[x.$1] = perHabit[x.$1]! + 1;
    }
    read += pages[key] ?? 0;
  }
  return MonthReport(year: year, month: month, days: days, prayers: prayers, fullDays: full, jamaah: jamaah, pages: read, perPrayer: perPrayer, perHabit: perHabit);
}

/// The first month with anything logged, as (year, month); the month we are in when the log is empty.
(int, int) firstLoggedMonth(Map<String, dynamic> all, DateTime now) {
  final keys = all.keys.where((k) => DateTime.tryParse(k) != null).toList()..sort();
  if (keys.isEmpty) return (now.year, now.month);
  final d = DateTime.parse(keys.first);
  return d.isAfter(now) ? (now.year, now.month) : (d.year, d.month);
}

/// «حصاد الشهر»: a month of what was logged in «متابعة العبادات» and read in the mushaf, beside the month
/// before it. Nothing is stored: it is counted from the logs each time.
class MonthReportScreen extends StatefulWidget {
  /// The month to open on; the month we are in when left out.
  final int? year, month;
  const MonthReportScreen({super.key, this.year, this.month});
  @override
  State<MonthReportScreen> createState() => _MonthReportScreenState();
}

class _MonthReportScreenState extends State<MonthReportScreen> {
  Map<String, dynamic>? all;
  Map<String, int> pages = {};
  late int year, month;

  @override
  void initState() {
    super.initState();
    final n = DateTime.now();
    year = widget.year ?? n.year;
    month = widget.month ?? n.month;
    Future.wait([Tracker.all(), QuranTools.pagesReadByDay()]).then((v) {
      if (mounted) {
        setState(() {
          all = v[0];
          pages = v[1] as Map<String, int>;
        });
      }
    });
  }

  void _move(int by) => setState(() {
        final d = DateTime(year, month + by);
        year = d.year;
        month = d.month;
      });

  static String _change(int now, int before) => now == before ? 'كما هو' : (now > before ? 'زاد ${toAr(now - before)}' : 'نقص ${toAr(before - now)}');

  @override
  Widget build(BuildContext context) {
    final a = all;
    if (a == null) return const LoadingPage(title: 'حصاد الشهر');
    final now = DateTime.now();
    final m = monthReport(a, pages, year, month, now);
    final prevDate = DateTime(year, month - 1);
    final before = monthReport(a, pages, prevDate.year, prevDate.month, now);
    final first = firstLoggedMonth(a, now);
    final canPrev = DateTime(year, month).isAfter(DateTime(first.$1, first.$2));
    final canNext = DateTime(year, month).isBefore(DateTime(now.year, now.month));
    final nextDate = DateTime(year, month + 1);
    // Day counts are only compared between whole months: nine days of this month against thirty would be unfair.
    final compareDays = canPrev && canNext;
    String name(DateTime d) => '${gregMonths[d.month - 1]} ${toAr(d.year)}';
    final empty = m.prayers == 0 && m.pages == 0 && m.perHabit.values.every((v) => v == 0);
    return AppPage(title: 'حصاد الشهر', children: [
      HeroBanner(
        kicker: name(DateTime(year, month)),
        title: empty ? 'لا شيء مسجّل' : 'سجّلت ${toAr(m.percent)}٪ من صلواته',
        subtitle: empty
            ? 'سجّل صلواتك وأعمالك في «متابعة العبادات» ليظهر حصاد هذا الشهر.'
            : (canPrev ? 'الشهر الذي قبله: ${toAr(before.percent)}٪ (${_change(m.percent, before.percent)}).' : 'محسوب من ${arCount(m.days, daysN)} من هذا الشهر.'),
        icon: Icons.insights_rounded,
        colors: G.primary,
        stats: [(m.fullDays, 'يوم كامل'), (m.prayers, 'صلاة مسجلة'), (m.jamaah, 'في جماعة')],
      ),
      PrevNextBar(
        prevLabel: 'الشهر السابق',
        nextLabel: 'الشهر التالي',
        prevTitle: canPrev ? name(prevDate) : null,
        onPrev: canPrev ? () => _move(-1) : null,
        nextTitle: canNext ? name(nextDate) : null,
        onNext: canNext ? () => _move(1) : null,
      ),
      const SectionTitle('الصلوات'),
      AppCard(
        padding: const EdgeInsets.all(S.md),
        child: Column(children: [
          for (final k in prayerKeys)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(children: [
                SizedBox(width: 58, child: Text(prayerNames[k]!, style: TextStyle(fontWeight: FontWeight.w700, color: C.text))),
                Expanded(child: LinearProgressIndicator(value: m.days == 0 ? 0 : m.perPrayer[k]! / m.days, minHeight: 8, borderRadius: BorderRadius.circular(9), backgroundColor: C.border)),
                SizedBox(width: 64, child: Text('${toAr(m.perPrayer[k]!)} من ${toAr(m.days)}', textAlign: TextAlign.end, style: mutedStyle.copyWith(fontSize: 12.5))),
              ]),
            ),
        ]),
      ),
      const SectionTitle('الأعمال'),
      AppCard(
        padding: const EdgeInsets.symmetric(horizontal: S.md, vertical: S.sm),
        child: Column(children: [
          for (final h in habits)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(children: [
                Expanded(child: Text(h.$2, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: FontWeight.w700, color: C.text))),
                Text(m.perHabit[h.$1] == 0 ? 'لم يُسجَّل' : arCount(m.perHabit[h.$1]!, daysN), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: m.perHabit[h.$1] == 0 ? C.muted : C.primary)),
                SizedBox(
                  width: 74,
                  child: Text(compareDays ? _change(m.perHabit[h.$1]!, before.perHabit[h.$1]!) : '', textAlign: TextAlign.end, style: mutedStyle.copyWith(fontSize: 12)),
                ),
              ]),
            ),
        ]),
      ),
      const SectionTitle('القرآن'),
      AppCard(
        padding: const EdgeInsets.all(S.md),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(m.pages == 0 ? 'لا صفحات مسجّلة في هذا الشهر.' : 'قرأت ${arCount(m.pages, pagesN)} من المصحف.', style: TextStyle(fontWeight: FontWeight.w700, color: C.text)),
          const SizedBox(height: 4),
          Text('سجل القراءة يحتفظ بآخر ١٢٠ يومًا فقط، فالشهور الأقدم تظهر بلا صفحات.', style: mutedStyle.copyWith(fontSize: 12.5)),
        ]),
      ),
      AppButton('حصاد السنة', icon: Icons.calendar_view_month_rounded, outline: true, onPressed: () => go(context, routeFor('/year-report')!)),
      AppButton('تقريري الأسبوعي', icon: Icons.bar_chart_rounded, outline: true, onPressed: () => go(context, routeFor('/weekly-report')!)),
      Text('الحصاد يعرض ما سجّلته أنت فقط، وهو محفوظ على هاتفك.', style: mutedStyle.copyWith(fontSize: 12)),
    ]);
  }
}

// ───────────────────────────── رتّب أحداث السيرة ─────────────────────────────

/// An event of the Seerah timeline: its place in the timeline, its title and when it happened.
typedef SeerahEvent = ({int at, String title, String when});

/// The events of assets/data/seerah.json, in the order of its timeline.
List<SeerahEvent> seerahEvents(Map data) {
  final out = <SeerahEvent>[];
  for (final p in data['phases'] as List) {
    for (final e in (p['events'] as List? ?? const [])) {
      out.add((at: out.length, title: e['title'] as String, when: (e['when'] ?? '') as String));
    }
  }
  return out;
}

/// Four events, in the timeline's order, with at least one other event between each two: events that
/// follow each other directly can be within days of each other, which would be unfair to ask.
List<SeerahEvent> pickEvents(List<SeerahEvent> all, math.Random r, {int size = 4}) {
  for (;;) {
    final picks = (List.generate(all.length, (i) => i)..shuffle(r)).take(size).toList()..sort();
    var ok = true;
    for (var i = 1; i < picks.length; i++) {
      if (picks[i] - picks[i - 1] < 2) ok = false;
    }
    if (ok && {for (final i in picks) all[i].title}.length == size) return [for (final i in picks) all[i]];
  }
}

/// «رتّب أحداث السيرة»: four events of the Prophet's life ﷺ from the app's own timeline, shuffled; tap them
/// from the earliest to the latest.
class SeerahOrderScreen extends StatefulWidget {
  /// A fixed source of chance, for tests.
  final math.Random? random;
  const SeerahOrderScreen({super.key, this.random});
  @override
  State<SeerahOrderScreen> createState() => SeerahOrderScreenState();
}

class SeerahOrderScreenState extends State<SeerahOrderScreen> {
  late final math.Random _r = widget.random ?? math.Random();
  List<SeerahEvent> all = [];
  /// The round's events, earliest first.
  List<SeerahEvent> run = [];
  List<int> order = [];
  int placed = 0, mistakes = 0;
  int? wrong;
  int rounds = 0, streak = 0, best = 0;

  @override
  void initState() {
    super.initState();
    Future.wait([Repo.load('seerah'), Store.get<int>('seerahOrderBest', 0)]).then((v) {
      if (!mounted) return;
      setState(() {
        all = seerahEvents(v[0] as Map);
        best = v[1] as int;
        _next();
      });
    });
  }

  void _next() {
    run = pickEvents(all, _r);
    final o = List.generate(run.length, (i) => i);
    do {
      o.shuffle(_r);
    } while (o.indexed.every((e) => e.$1 == e.$2));
    order = o;
    placed = 0;
    mistakes = 0;
    wrong = null;
  }

  void _tap(int i) {
    if (placed >= run.length || i < placed) return;
    if (i != placed) {
      HapticFeedback.heavyImpact();
      setState(() {
        wrong = i;
        mistakes++;
      });
      return;
    }
    HapticFeedback.selectionClick();
    setState(() {
      wrong = null;
      placed++;
      if (placed == run.length) {
        rounds++;
        streak = mistakes == 0 ? streak + 1 : 0;
        if (streak > best) {
          best = streak;
          Store.set('seerahOrderBest', best);
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    if (run.isEmpty) return const LoadingPage(title: 'رتّب أحداث السيرة');
    final done = placed == run.length;
    final cards = done ? List.generate(run.length, (i) => i) : order;
    return AppPage(title: 'رتّب أحداث السيرة', children: [
      HeroBanner(
        kicker: 'من الخط الزمني للسيرة',
        title: 'رتّب أحداث السيرة',
        subtitle: 'أربعة أحداث من حياة النبي ﷺ. اضغطها من الأقدم إلى الأحدث.',
        icon: Icons.timeline_rounded,
        colors: G.gold,
        stats: [(rounds, 'جولة'), (streak, 'بلا خطأ الآن'), (best, 'أفضل سلسلة')],
      ),
      Row(children: [
        Expanded(child: Text(done ? 'الترتيب الصحيح' : 'ما الذي حدث أولًا؟', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5, color: C.text))),
        Text('الأخطاء: ${toAr(mistakes)}', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, color: mistakes == 0 ? C.muted : C.danger)),
      ]),
      for (final i in cards)
        Semantics(
          button: !done && i >= placed,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => _tap(i),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: S.md, vertical: 12),
              decoration: BoxDecoration(
                color: i < placed ? C.primarySoft : (wrong == i ? C.roseSoft : C.card),
                borderRadius: BorderRadius.circular(R.md),
                border: Border.all(color: i < placed ? C.primary : (wrong == i ? C.danger : C.border), width: 1.5),
              ),
              child: Row(children: [
                Container(
                  width: 28,
                  height: 28,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: i < placed ? C.primaryFill : null, border: i < placed ? null : Border.all(color: C.border, width: 1.5)),
                  child: i < placed ? Text(toAr(i + 1), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 12.5)) : null,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(run[i].title, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5, color: C.text, height: 1.5)),
                    if (done && run[i].when.isNotEmpty) Text(run[i].when, style: mutedStyle.copyWith(fontSize: 12.5, height: 1.5)),
                  ]),
                ),
              ]),
            ),
          ),
        ),
      if (done) ...[
        AppCard(
          color: C.primarySoft,
          padding: const EdgeInsets.all(S.md),
          child: Text(mistakes == 0 ? 'أحسنت! رتّبتها بلا خطأ.' : 'تم الترتيب. راجع تواريخها تحت كل حدث.', style: TextStyle(fontWeight: FontWeight.w700, color: C.text, height: 1.6)),
        ),
        AppButton('جولة جديدة', icon: Icons.refresh_rounded, onPressed: () => setState(_next)),
        AppButton('افتح السيرة النبوية', icon: Icons.menu_book_rounded, outline: true, onPressed: () => go(context, routeFor('/seerah')!)),
      ] else
        AppButton('أحداث أخرى', icon: Icons.shuffle_rounded, outline: true, onPressed: () => setState(_next)),
      Text('الأحداث وترتيبها من «السيرة النبوية» في التطبيق، والتواريخ تقريبية على القول الراجح عند أهل السيرة.', style: mutedStyle.copyWith(fontSize: 12)),
    ]);
  }
}

// ───────────────────────────── الكلمة الناقصة ─────────────────────────────

final _letters = RegExp('[ء-يٱ]');
String _bareWord(String s) => s.replaceAll(RegExp('[^ء-يٱ]'), '').replaceAll('ٱ', 'ا');

/// The ayah with one word left out and four words of its surah to choose from, or null when the ayah does not
/// suit: too long, or with no word worth asking about.
SurahQuestion? missingWordAt(SurahData d, math.Random r, SurahFacts s, int a) {
  final text = d.ayah(s.n, a)?.$2;
  if (text == null || text.length > 140) return null;
  final words = text.split(' ');
  // Words worth asking about: real words of three letters or more, found once in the ayah.
  final bare = [for (final w in words) _bareWord(w)];
  final asked = [
    for (var i = 0; i < words.length; i++)
      if (_letters.hasMatch(words[i]) && bare[i].length >= 3 && bare.where((b) => b == bare[i]).length == 1) i,
  ];
  if (words.where(_letters.hasMatch).length < 4 || asked.isEmpty) return null;
  final at = asked[r.nextInt(asked.length)];
  // Wrong options: other words of the same surah that are not in this ayah.
  final others = <String, String>{};
  for (var x = 1; x <= s.ayahs; x++) {
    if (x == a) continue;
    for (final w in (d.ayah(s.n, x)?.$2 ?? '').split(' ')) {
      final b = _bareWord(w);
      if (b.length >= 3 && !bare.contains(b)) others.putIfAbsent(b, () => w);
    }
  }
  if (others.length < 3) return null;
  final wrong = (others.values.toList()..shuffle(r)).take(3);
  return SurahQuestion(
    ask: 'ما الكلمة الناقصة من الآية ${toAr(a)} من سورة ${s.short}؟',
    quran: [for (var i = 0; i < words.length; i++) i == at ? '.....' : words[i]].join(' '),
    answer: words[at],
    options: [words[at], ...wrong]..shuffle(r),
    note: '﴿$text﴾',
    quranOptions: true,
  );
}

/// «الكلمة الناقصة»: ten ayahs, each with one word left out and four words of its surah to choose from. With
/// [juzAmma] the ayahs come from the last juz' only.
List<SurahQuestion> missingWordQuestions(SurahData d, math.Random r, {required bool juzAmma}) {
  final pool = d.surahs.where((s) => !juzAmma || s.n >= 78).toList();
  final out = <SurahQuestion>[];
  final seen = <int>{};
  for (var tries = 0; out.length < 10 && tries < 2000; tries++) {
    final s = pool[r.nextInt(pool.length)];
    final a = 1 + r.nextInt(s.ayahs);
    if (!seen.add(s.n * 1000 + a)) continue;
    final q = missingWordAt(d, r, s, a);
    if (q != null) out.add(q);
  }
  return out;
}

class MissingWordScreen extends StatelessWidget {
  const MissingWordScreen({super.key});
  @override
  Widget build(BuildContext context) => ScopedAyahQuiz(
        title: 'الكلمة الناقصة',
        scopeKey: 'missingWordAmma',
        bestKey: 'missingWordBest',
        make: (d, r, amma) => missingWordQuestions(d, r, juzAmma: amma),
      );
}

/// A ten-question quiz over ayahs, with chips to ask from the last juz' or from the whole mushaf. The choice
/// is kept in [scopeKey]; the best score in [bestKey], and in «[bestKey]Amma» for the last juz'.
class ScopedAyahQuiz extends StatefulWidget {
  final String title, scopeKey, bestKey;
  final List<SurahQuestion> Function(SurahData d, math.Random r, bool juzAmma) make;
  const ScopedAyahQuiz({super.key, required this.title, required this.scopeKey, required this.bestKey, required this.make});
  @override
  State<ScopedAyahQuiz> createState() => _ScopedAyahQuizState();
}

class _ScopedAyahQuizState extends State<ScopedAyahQuiz> {
  SurahData? data;
  bool juzAmma = true;

  @override
  void initState() {
    super.initState();
    Future.wait([SurahData.load(), Store.get<bool>(widget.scopeKey, true)]).then((v) {
      if (mounted) {
        setState(() {
          data = v[0] as SurahData;
          juzAmma = v[1] as bool;
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final d = data;
    if (d == null) return LoadingPage(title: widget.title);
    return QuizPage(
      key: ValueKey(juzAmma),
      title: widget.title,
      bestKey: juzAmma ? '${widget.bestKey}Amma' : widget.bestKey,
      make: (r) => widget.make(d, r, juzAmma),
      top: ChipBar<bool>(
        items: const [(true, 'جزء عمّ'), (false, 'كل المصحف')],
        value: juzAmma,
        onChanged: (v) {
          Store.set(widget.scopeKey, v);
          setState(() => juzAmma = v);
        },
      ),
    );
  }
}
