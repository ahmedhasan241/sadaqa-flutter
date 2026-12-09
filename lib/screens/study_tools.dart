import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import '../data/repo.dart';
import '../routes.dart';
import '../services/prayer.dart' show gregMonths;
import '../services/tracker.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../widgets/ui.dart';
import 'review_tools.dart';
import 'surah_tools.dart' show QuizPage, SurahData, SurahFacts, SurahQuestion;

// ───────────────────────────── الآية التالية ─────────────────────────────

String _bare(String s) => s.replaceAll(RegExp('[^ء-يٱ]'), '').replaceAll('ٱ', 'ا');

/// Which ayah follows ayah [a] of [s], with four ayahs of the surah to choose from; null when the ayah does not
/// suit: the last of its surah, too long, or found twice in its surah.
SurahQuestion? nextAyahAt(SurahData d, math.Random r, SurahFacts s, int a, {int longest = 120}) {
  if (a < 1 || a >= s.ayahs) return null;
  final texts = [for (var x = 1; x <= s.ayahs; x++) d.ayah(s.n, x)?.$2 ?? ''];
  final text = texts[a - 1], next = texts[a];
  if (text.isEmpty || next.isEmpty || text.length > longest || next.length > longest) return null;
  final bare = [for (final t in texts) _bare(t)];
  // An ayah found twice in its surah (as in الرحمن and المرسلات) has more than one ayah after it.
  if (bare.where((b) => b == bare[a - 1]).length != 1 || bare[a] == bare[a - 1]) return null;
  // Wrong options: the nearest other ayahs of the surah, which is where a slip of memory lands.
  final near = [
    for (var x = 1; x <= s.ayahs; x++)
      if (x != a && x != a + 1 && texts[x - 1].isNotEmpty && texts[x - 1].length <= longest && bare[x - 1] != bare[a] && bare[x - 1] != bare[a - 1]) x,
  ]..sort((x, y) => (x - a - 1).abs().compareTo((y - a - 1).abs()));
  final wrong = <String, String>{};
  for (final x in near.take(6).toList()..shuffle(r)) {
    if (wrong.length < 3) wrong.putIfAbsent(bare[x - 1], () => texts[x - 1]);
  }
  if (wrong.length < 3) return null;
  return SurahQuestion(
    ask: 'ما الآية التي تأتي بعد هذه الآية من سورة ${s.short}؟',
    quran: text,
    answer: next,
    options: [next, ...wrong.values]..shuffle(r),
    note: 'هي الآية ${toAr(a + 1)} من سورة ${s.short}.',
    quranOptions: true,
    wrapOptions: true,
  );
}

/// «الآية التالية»: ten ayahs, each asking which ayah follows it, with four ayahs of the same surah to choose
/// from. With [juzAmma] the ayahs come from the last juz' only.
List<SurahQuestion> nextAyahQuestions(SurahData d, math.Random r, {required bool juzAmma, int longest = 120}) {
  final pool = d.surahs.where((s) => s.ayahs >= 5 && (!juzAmma || s.n >= 78)).toList();
  final out = <SurahQuestion>[];
  final seen = <int>{};
  for (var tries = 0; out.length < 10 && tries < 3000; tries++) {
    final s = pool[r.nextInt(pool.length)];
    final a = 1 + r.nextInt(s.ayahs - 1);
    if (seen.contains(s.n * 1000 + a)) continue;
    final q = nextAyahAt(d, r, s, a, longest: longest);
    if (q == null) continue;
    seen.add(s.n * 1000 + a);
    out.add(q);
  }
  return out;
}

class NextAyahScreen extends StatelessWidget {
  const NextAyahScreen({super.key});
  @override
  Widget build(BuildContext context) => ScopedAyahQuiz(
        title: 'الآية التالية',
        scopeKey: 'nextAyahAmma',
        bestKey: 'nextAyahBest',
        make: (d, r, amma) => nextAyahQuestions(d, r, juzAmma: amma),
      );
}

// ───────────────────────────── مَن هو؟ ─────────────────────────────

/// One of the prophets or the companions as the app's own stories describe them.
typedef Person = ({String id, String name, String title, String summary, bool woman});

/// Descriptions that would fit more than one of them («الصِّدّيق» is said of Idris and of Yusuf, Dawud was a
/// prophet and a king as Sulayman was…), so they are never asked about. They still appear as wrong options.
const whoSkip = {'idris', 'yusuf', 'dhulkifl', 'ilyas', 'alyasa', 'sulayman', 'ibnmasud', 'ibnumar', 'abudhar', 'abdurrahman'};

/// Never offered against each other: the Prophet ﷺ said Allah took him as a khalil as He took Ibrahim.
const whoApart = {'ibrahim': 'muhammad'};

List<Person> people(Map data, String key) => [
      for (final p in (data[key] as List).cast<Map>())
        (id: p['id'] as String, name: p['name'] as String, title: (p['title'] ?? '') as String, summary: (p['summary'] ?? '') as String, woman: p['group'] == 'women'),
    ];

/// Ten questions: a description from the app's stories, and four of them to choose from. [prophets] says what
/// the list holds, for the wording of the question.
List<SurahQuestion> whoQuestions(List<Person> all, math.Random r, {required bool prophets}) {
  final asked = all.where((p) => !whoSkip.contains(p.id) && p.title.isNotEmpty).toList()..shuffle(r);
  final out = <SurahQuestion>[];
  for (final p in asked.take(10)) {
    final others = all.where((o) => o.id != p.id && o.woman == p.woman && whoApart[p.id] != o.id && whoApart[o.id] != p.id).toList()..shuffle(r);
    if (others.length < 3) continue;
    out.add(SurahQuestion(
      ask: '${prophets ? 'مَن النبي' : (p.woman ? 'مَن الصحابية' : 'مَن الصحابي')}: «${p.title}»؟',
      answer: p.name,
      options: [p.name, for (final o in others.take(3)) o.name]..shuffle(r),
      note: p.summary,
      wrapOptions: true,
    ));
  }
  return out;
}

/// «مَن هو؟»: who is described, from the titles the app's own stories of the prophets and the companions give.
class WhoIsScreen extends StatefulWidget {
  /// Opens on the companions instead of the prophets.
  final bool sahaba;
  const WhoIsScreen({super.key, this.sahaba = false});
  @override
  State<WhoIsScreen> createState() => _WhoIsScreenState();
}

class _WhoIsScreenState extends State<WhoIsScreen> {
  List<Person>? prophets, sahaba;
  late bool onSahaba = widget.sahaba;

  @override
  void initState() {
    super.initState();
    Future.wait([Repo.load('prophets'), Repo.load('sahaba')]).then((v) {
      if (mounted) {
        setState(() {
          prophets = people(v[0] as Map, 'prophets');
          sahaba = people(v[1] as Map, 'sahaba');
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = prophets, s = sahaba;
    if (p == null || s == null) return const LoadingPage(title: 'مَن هو؟');
    return QuizPage(
      key: ValueKey(onSahaba),
      title: 'مَن هو؟',
      bestKey: onSahaba ? 'whoIsBestSahaba' : 'whoIsBest',
      make: (r) => whoQuestions(onSahaba ? s : p, r, prophets: !onSahaba),
      top: ChipBar<bool>(
        items: const [(false, 'الأنبياء'), (true, 'الصحابة')],
        value: onSahaba,
        onChanged: (v) => setState(() => onSahaba = v),
      ),
    );
  }
}

// ───────────────────────────── حصاد السنة ─────────────────────────────

/// A year of the tracker log, month by month, for «حصاد السنة».
class YearReport {
  final int year;
  /// The twelve months, January first.
  final List<MonthReport> months;
  const YearReport(this.year, this.months);

  int _sum(int Function(MonthReport) f) => months.fold(0, (n, m) => n + f(m));
  int get days => _sum((m) => m.days);
  int get prayers => _sum((m) => m.prayers);
  int get fullDays => _sum((m) => m.fullDays);
  int get jamaah => _sum((m) => m.jamaah);
  int habit(String key) => _sum((m) => m.perHabit[key] ?? 0);
  int get percent => days == 0 ? 0 : prayers * 100 ~/ (days * 5);

  /// The month with the largest share of its prayers logged (1–12), or null when nothing is logged.
  int? get bestMonth {
    MonthReport? best;
    for (final m in months) {
      if (m.prayers > 0 && (best == null || m.prayers * best.days > best.prayers * m.days)) best = m;
    }
    return best?.month;
  }
}

YearReport yearReport(Map<String, dynamic> all, Map<String, int> pages, int year, DateTime now) =>
    YearReport(year, [for (var m = 1; m <= 12; m++) monthReport(all, pages, year, m, now)]);

/// «حصاد السنة»: the twelve months of a year beside each other, counted from «متابعة العبادات» each time.
class YearReportScreen extends StatefulWidget {
  const YearReportScreen({super.key});
  @override
  State<YearReportScreen> createState() => _YearReportScreenState();
}

class _YearReportScreenState extends State<YearReportScreen> {
  Map<String, dynamic>? all;
  int year = DateTime.now().year;

  @override
  void initState() {
    super.initState();
    Tracker.all().then((v) {
      if (mounted) setState(() => all = v);
    });
  }

  @override
  Widget build(BuildContext context) {
    final a = all;
    if (a == null) return const LoadingPage(title: 'حصاد السنة');
    final now = DateTime.now();
    final y = yearReport(a, const {}, year, now);
    final first = firstLoggedMonth(a, now).$1;
    final best = y.bestMonth;
    final empty = y.prayers == 0 && habits.every((h) => y.habit(h.$1) == 0);
    return AppPage(title: 'حصاد السنة', children: [
      HeroBanner(
        kicker: 'سنة ${toAr(year)}',
        title: empty ? 'لا شيء مسجّل' : 'سجّلت ${toAr(y.percent)}٪ من صلواتها',
        subtitle: empty
            ? 'سجّل صلواتك وأعمالك في «متابعة العبادات» ليظهر حصاد هذه السنة.'
            : (best == null ? 'محسوب من ${arCount(y.days, daysN)}.' : 'أفضل شهورك: ${gregMonths[best - 1]} (${toAr(y.months[best - 1].percent)}٪).'),
        icon: Icons.calendar_view_month_rounded,
        colors: G.night,
        stats: [(y.fullDays, 'يوم كامل'), (y.prayers, 'صلاة مسجلة'), (y.jamaah, 'في جماعة')],
      ),
      PrevNextBar(
        prevLabel: 'السنة السابقة',
        nextLabel: 'السنة التالية',
        prevTitle: year > first ? 'سنة ${toAr(year - 1)}' : null,
        onPrev: year > first ? () => setState(() => year--) : null,
        nextTitle: year < now.year ? 'سنة ${toAr(year + 1)}' : null,
        onNext: year < now.year ? () => setState(() => year++) : null,
      ),
      const SectionTitle('الشهور'),
      AppCard(
        padding: const EdgeInsets.symmetric(horizontal: S.md, vertical: S.sm),
        child: Column(children: [
          for (final m in y.months)
            Semantics(
              button: m.days > 0,
              child: InkWell(
                onTap: m.days == 0 ? null : () => go(context, MonthReportScreen(year: year, month: m.month)),
                borderRadius: BorderRadius.circular(R.sm),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 9),
                  child: Row(children: [
                    SizedBox(width: 66, child: Text(gregMonths[m.month - 1], maxLines: 1, style: TextStyle(fontWeight: FontWeight.w700, color: m.days == 0 ? C.muted : C.text))),
                    Expanded(child: LinearProgressIndicator(value: m.days == 0 ? 0 : m.prayers / (m.days * 5), minHeight: 8, borderRadius: BorderRadius.circular(9), backgroundColor: C.border)),
                    SizedBox(width: 50, child: Text(m.days == 0 ? 'لم يأتِ' : '${toAr(m.percent)}٪', textAlign: TextAlign.end, style: mutedStyle.copyWith(fontSize: 12.5))),
                    Icon(Icons.chevron_left_rounded, size: 18, color: m.days == 0 ? Colors.transparent : C.muted),
                  ]),
                ),
              ),
            ),
        ]),
      ),
      Text('اضغط على شهر لتفتح حصاده.', style: mutedStyle.copyWith(fontSize: 12.5)),
      const SectionTitle('الأعمال في السنة'),
      AppCard(
        padding: const EdgeInsets.symmetric(horizontal: S.md, vertical: S.sm),
        child: Column(children: [
          for (final h in habits)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(children: [
                Expanded(child: Text(h.$2, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: FontWeight.w700, color: C.text))),
                Text(y.habit(h.$1) == 0 ? 'لم يُسجَّل' : arCount(y.habit(h.$1), daysN), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: y.habit(h.$1) == 0 ? C.muted : C.primary)),
              ]),
            ),
        ]),
      ),
      AppButton('حصاد الشهر', icon: Icons.insights_rounded, outline: true, onPressed: () => go(context, routeFor('/month-report')!)),
      Text('الحصاد يعرض ما سجّلته أنت فقط، وهو محفوظ على هاتفك.', style: mutedStyle.copyWith(fontSize: 12)),
    ]);
  }
}
