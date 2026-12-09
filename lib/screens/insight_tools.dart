import 'package:material_ui/material_ui.dart';
import '../routes.dart';
import '../services/prayer.dart' show gregMonths, weekdays;
import '../services/quiz_log.dart';
import '../services/store.dart';
import '../services/tracker.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../widgets/ui.dart';
import 'mushaf.dart';
import 'surah_tools.dart' show SurahData, SurahFacts;

/// v1.51.0: «متى أختم؟», «قراءتي بالسور» and «أيامي في الأسبوع», all counted from what the phone already
/// keeps: the reading log (Store pagesRead), the tracker log and the quiz log.

const mushafPages = 604;

/// The reading log (Store pagesRead: date → pages) as date → the mushaf pages read that day.
Map<String, Set<int>> readLog(Map raw) => {
      for (final e in raw.entries)
        if (e.value is List)
          '${e.key}': {
            for (final p in e.value as List)
              if (p is num && p >= 1 && p <= mushafPages) p.toInt(),
          },
    };

/// "2.4" → «٢٫٤», and a whole number without its «٫٠».
String oneDecimal(double v) {
  final s = v.toStringAsFixed(1);
  return toAr(s.endsWith('.0') ? s.substring(0, s.length - 2) : s.replaceAll('.', '٫'));
}

/// «٩ ديسمبر ٢٠٢٦».
String dateLabel(DateTime d) => '${toAr(d.day)} ${gregMonths[d.month - 1]} ${toAr(d.year)}';

// ───────────────────────────── متى أختم؟ ─────────────────────────────

/// The mushaf pages read in the days kept, those left, and the pages logged in the seven and thirty days that
/// end today.
typedef Forecast = ({int read, int left, int week, int month});

Forecast forecastOf(Map<String, Set<int>> log, DateTime now) {
  final read = {for (final s in log.values) ...s}.length;
  int over(int days) {
    var n = 0;
    for (var i = 0; i < days; i++) {
      n += log[dateKey(DateTime(now.year, now.month, now.day - i))]?.length ?? 0;
    }
    return n;
  }

  return (read: read, left: mushafPages - read, week: over(7), month: over(30));
}

/// Days to read [left] pages at a pace of [pages] in [window] days (rounded up), or null with nothing read.
int? daysToFinish(int left, int pages, int window) => pages <= 0 ? null : (left * window + pages - 1) ~/ pages;

/// A forecast further away than this many days (three years) is told as such, without a date.
const forecastLimit = 1095;

/// The pace of [pages] in [window] days, as pages a day; a pace that would round to nothing is «أقل من ٠٫١».
String paceLabel(int pages, int window) => pages * 20 < window ? 'أقل من ٠٫١' : oneDecimal(pages / window);

/// Pages a day that finish [left] pages in [days] days (rounded up).
int pagesPerDay(int left, int days) => (left + days - 1) ~/ days;

/// «متى أختم؟»: the pages of the mushaf left to read, when they end at the pace of the last week and month, and
/// the pages a day that end them in thirty, sixty or ninety days.
class KhatmaForecastScreen extends StatefulWidget {
  /// The day it is, for tests.
  final DateTime? now;
  const KhatmaForecastScreen({super.key, this.now});
  @override
  State<KhatmaForecastScreen> createState() => _KhatmaForecastScreenState();
}

class _KhatmaForecastScreenState extends State<KhatmaForecastScreen> {
  Forecast? data;
  DateTime get now => widget.now ?? DateTime.now();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final raw = await Store.get<Map>('pagesRead', {});
    if (mounted) setState(() => data = forecastOf(readLog(raw), now));
  }

  @override
  Widget build(BuildContext context) {
    final f = data;
    if (f == null) return const LoadingPage(title: 'متى أختم؟');
    return AppPage(title: 'متى أختم؟', children: [
      HeroBanner(
        kicker: 'من سجل قراءتك',
        title: 'متى أختم؟',
        subtitle: f.left == 0
            ? 'قرأت صفحات المصحف كلها في الأيام المحفوظة. تقبّل الله منك.'
            : 'قرأت ${toAr(f.read)} من ${toAr(mushafPages)} صفحة، والباقي ${toAr(f.left)}.',
        icon: Icons.event_available_rounded,
        colors: G.sky,
        stats: [(f.read * 100 ~/ mushafPages, 'في المئة'), (f.left, 'صفحة باقية')],
      ),
      if (f.left > 0) ...[
        const SectionTitle('بمعدّلك الحالي'),
        _pace('معدّل آخر سبعة أيام', f.left, f.week, 7),
        _pace('معدّل آخر ثلاثين يومًا', f.left, f.month, 30),
        const SectionTitle('لتختم في مدة تختارها'),
        AppCard(
          padding: const EdgeInsets.all(S.md),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('الصفحات اللازمة كل يوم:', style: mutedStyle.copyWith(fontSize: 13)),
            const SizedBox(height: 4),
            for (final d in const [30, 60, 90]) _line('في ${toAr(d)} يومًا', toAr(pagesPerDay(f.left, d))),
          ]),
        ),
      ],
      AppButton('اقرأ الآن', icon: Icons.menu_book_rounded, onPressed: () => go(context, const MushafScreen()).then((_) => _load())),
      AppButton('قراءتي بالسور', icon: Icons.format_list_numbered_rtl_rounded, outline: true, onPressed: () => go(context, routeFor('/surah-progress')!).then((_) => _load())),
      AppButton('خريطة قراءتي', icon: Icons.grid_view_rounded, outline: true, onPressed: () => go(context, routeFor('/reading-map')!).then((_) => _load())),
      Text('الصفحات من سجل قراءتك في المصحف (آخر ١٢٠ يومًا). التوقّع تقريبي، ويفترض أن ما ستقرؤه صفحات لم تقرأها.', style: mutedStyle.copyWith(fontSize: 12)),
    ]);
  }

  Widget _pace(String title, int left, int pages, int window) {
    final days = daysToFinish(left, pages, window);
    return AppCard(
      padding: const EdgeInsets.all(S.md),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(title, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: C.text)),
        const SizedBox(height: 4),
        if (days == null)
          Text('لم تسجّل قراءة في هذه الأيام.', style: mutedStyle.copyWith(fontSize: 13.5))
        else ...[
          _line('صفحات في اليوم', paceLabel(pages, window)),
          if (days > forecastLimit)
            Text('بهذا المعدّل يحتاج الختم أكثر من ثلاث سنوات.', style: mutedStyle.copyWith(fontSize: 13.5))
          else ...[
            _line('الأيام الباقية', toAr(days)),
            _line('تاريخ الختم المتوقع', dateLabel(DateTime(now.year, now.month, now.day + days))),
          ],
        ],
      ]),
    );
  }
}

Widget _line(String label, String value) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(children: [
        Expanded(child: Text(label, style: TextStyle(fontSize: 14.5, color: C.text, height: 1.6))),
        Text(value, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5, color: C.primary)),
      ]),
    );

// ───────────────────────────── قراءتي بالسور ─────────────────────────────

/// A surah and the pages of it that were read; [next] is its first page not read yet, or null when all were.
typedef SurahProgress = ({SurahFacts s, int read, int? next});

List<SurahProgress> surahProgress(List<SurahFacts> surahs, Set<int> read) => [
      for (final s in surahs)
        (
          s: s,
          read: [for (var p = s.firstPage; p <= s.lastPage; p++) if (read.contains(p)) p].length,
          next: [for (var p = s.firstPage; p <= s.lastPage; p++) if (!read.contains(p)) p].firstOrNull,
        ),
    ];

/// 'done' when every page was read, 'none' when none was, else 'part'.
String progressKind(SurahProgress p) => p.read >= p.s.pages ? 'done' : (p.read == 0 ? 'none' : 'part');

/// «قراءتي بالسور»: the 114 surahs with the pages read of each, from the reading log. Tap a surah to go on from
/// its first page not read yet.
class SurahProgressScreen extends StatefulWidget {
  const SurahProgressScreen({super.key});
  @override
  State<SurahProgressScreen> createState() => SurahProgressScreenState();
}

class SurahProgressScreenState extends State<SurahProgressScreen> {
  List<SurahProgress>? all;
  String filter = 'all';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final v = await Future.wait([SurahData.load(), Store.get<Map>('pagesRead', {})]);
    if (!mounted) return;
    final read = {for (final s in readLog(v[1] as Map).values) ...s};
    setState(() => all = surahProgress((v[0] as SurahData).surahs, read));
  }

  @override
  Widget build(BuildContext context) {
    final a = all;
    if (a == null) return const LoadingPage(title: 'قراءتي بالسور');
    int count(String k) => a.where((p) => progressKind(p) == k).length;
    final shown = [for (final p in a) if (filter == 'all' || progressKind(p) == filter) p];
    return AppPage(title: 'قراءتي بالسور', children: [
      HeroBanner(
        kicker: 'من سجل قراءتك',
        title: 'قراءتي بالسور',
        subtitle: 'كل سورة وما قرأته من صفحاتها. اضغط سورة لتكمل من أول صفحة لم تقرأها.',
        icon: Icons.format_list_numbered_rtl_rounded,
        colors: G.primary,
        stats: [(count('done'), 'مكتملة'), (count('part'), 'ناقصة'), (count('none'), 'لم تبدأ')],
      ),
      ChipBar<String>(
        items: const [('all', 'الكل'), ('part', 'ناقصة'), ('done', 'مكتملة'), ('none', 'لم تبدأ')],
        value: filter,
        onChanged: (v) => setState(() => filter = v),
      ),
      if (shown.isEmpty) Text('لا سور في هذا القسم.', style: mutedStyle),
      for (final p in shown)
        AppCard(
          onTap: () => go(context, MushafScreen(page: p.next ?? p.s.firstPage)).then((_) => _load()),
          padding: const EdgeInsets.symmetric(horizontal: S.md, vertical: 12),
          child: Row(children: [
            SizedBox(width: 34, child: Text(toAr(p.s.n), style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: C.muted))),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('سورة ${p.s.short}', style: TextStyle(fontFamily: F.serif, fontWeight: FontWeight.w700, fontSize: 16.5, color: C.text)),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(99),
                  child: LinearProgressIndicator(value: p.read / p.s.pages, minHeight: 7, backgroundColor: C.border, color: C.primaryFill),
                ),
              ]),
            ),
            const SizedBox(width: 12),
            if (progressKind(p) == 'done')
              Icon(Icons.check_circle_rounded, color: C.primary, size: 22, semanticLabel: 'مكتملة')
            else
              Text('${toAr(p.read)} من ${toAr(p.s.pages)}', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: p.read == 0 ? C.muted : C.primary)),
          ]),
        ),
      Text('الأرقام صفحات المصحف التي تقع فيها السورة. تُعدّ السورة مكتملة حين تُقرأ صفحاتها كلها في آخر ١٢٠ يومًا، والسور القصيرة تشترك في الصفحة الواحدة.', style: mutedStyle.copyWith(fontSize: 12)),
    ]);
  }
}

// ───────────────────────────── أيامي في الأسبوع ─────────────────────────────

/// What a day of the week adds up to: [weekday] 0 is Sunday, [total] the sum over its [days] days.
typedef WeekdayStat = ({int weekday, int total, int days});

/// The last [weeks] weeks that end today, day of the week by day of the week, Saturday first; [value] gives
/// what a day (date key) counts.
List<WeekdayStat> weekdayPattern(int Function(String day) value, DateTime now, {int weeks = 8}) {
  final total = List.filled(7, 0), days = List.filled(7, 0);
  for (var i = 0; i < weeks * 7; i++) {
    final d = DateTime(now.year, now.month, now.day - i);
    total[d.weekday % 7] += value(dateKey(d));
    days[d.weekday % 7]++;
  }
  return [for (final w in const [6, 0, 1, 2, 3, 4, 5]) (weekday: w, total: total[w], days: days[w])];
}

/// The day with the highest total and the one with the lowest (the first of equals, Saturday first); null when
/// nothing is logged, and the lowest is null when all days are equal.
({WeekdayStat best, WeekdayStat? low})? weekdayEnds(List<WeekdayStat> l) {
  if (l.every((x) => x.total == 0)) return null;
  var best = l.first, low = l.first;
  for (final x in l) {
    if (x.total > best.total) best = x;
    if (x.total < low.total) low = x;
  }
  return (best: best, low: low.total == best.total ? null : low);
}

/// What «أيامي في الأسبوع» can count, with the chip's label and the line under the chart.
const weekMeasures = [
  ('prayers', 'الصلوات', 'متوسط الصلوات المسجّلة في اليوم (من ٥).'),
  ('pages', 'القراءة', 'متوسط صفحات المصحف المقروءة في اليوم.'),
  ('habits', 'العادات', 'متوسط العادات المنجزة في اليوم (من ٩).'),
  ('quiz', 'الاختبارات', 'متوسط الأسئلة المُجابة في اليوم.'),
];

/// What the day [day] counts for [measure], from the tracker log, the reading log and the quiz log.
int weekValue(String measure, String day, {required Map tracker, required Map<String, Set<int>> pages, required Map quiz}) {
  final rec = tracker[day] is Map ? tracker[day] as Map : const {};
  return switch (measure) {
    'prayers' => ((rec['prayers'] as Map?) ?? const {}).values.where((v) => v is num && v > 0).length,
    'habits' => ((rec['habits'] as Map?) ?? const {}).values.where((v) => v == true).length,
    'pages' => pages[day]?.length ?? 0,
    _ => quiz[day] is Map ? (((quiz[day] as Map)['q'] as num?)?.toInt() ?? 0) : 0,
  };
}

/// «أيامي في الأسبوع»: which days of the week carry the most prayers, reading, habits and quiz questions, as
/// the average of the last eight weeks.
class WeekPatternScreen extends StatefulWidget {
  /// The day it is, for tests.
  final DateTime? now;
  const WeekPatternScreen({super.key, this.now});
  @override
  State<WeekPatternScreen> createState() => WeekPatternScreenState();
}

class WeekPatternScreenState extends State<WeekPatternScreen> {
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
    if (t == null) return const LoadingPage(title: 'أيامي في الأسبوع');
    final stats = weekdayPattern((d) => weekValue(measure, d, tracker: t, pages: pages, quiz: quiz ?? const {}), widget.now ?? DateTime.now());
    final ends = weekdayEnds(stats);
    final m = weekMeasures.firstWhere((x) => x.$1 == measure);
    final top = ends == null ? 1.0 : ends.best.total / ends.best.days;
    String avg(WeekdayStat x) => oneDecimal(x.total / x.days);
    return AppPage(title: 'أيامي في الأسبوع', children: [
      HeroBanner(
        kicker: 'آخر ثمانية أسابيع',
        title: 'أيامي في الأسبوع',
        subtitle: ends == null ? 'لا شيء مسجّل من ${m.$2} في هذه الأسابيع بعد.' : 'أعلى أيامك في ${m.$2}: ${weekdays[ends.best.weekday]}',
        icon: Icons.calendar_view_week_rounded,
        colors: G.dusk,
        stats: [(stats.fold<int>(0, (n, x) => n + x.total), 'المجموع')],
      ),
      ChipBar<String>(items: [for (final x in weekMeasures) (x.$1, x.$2)], value: measure, onChanged: (v) => setState(() => measure = v)),
      AppCard(
        padding: const EdgeInsets.all(S.md),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (final x in stats)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Semantics(
                label: '${weekdays[x.weekday]}: ${avg(x)}',
                child: ExcludeSemantics(
                  child: Row(children: [
                    SizedBox(
                      width: 78,
                      child: Text(
                        weekdays[x.weekday],
                        maxLines: 1,
                        style: TextStyle(fontSize: 13.5, fontWeight: x == ends?.best ? FontWeight.w800 : FontWeight.w500, color: x == ends?.best ? C.primary : C.text),
                      ),
                    ),
                    Expanded(
                      child: Container(
                        height: 12,
                        alignment: AlignmentDirectional.centerStart,
                        clipBehavior: Clip.antiAlias,
                        decoration: BoxDecoration(color: C.border, borderRadius: BorderRadius.circular(99)),
                        child: FractionallySizedBox(
                          widthFactor: ends == null || top <= 0 ? 0 : (x.total / x.days / top).clamp(0.0, 1.0),
                          heightFactor: 1,
                          child: ColoredBox(color: x == ends?.best ? C.gold : C.primaryFill),
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 46,
                      child: Text(avg(x), textAlign: TextAlign.end, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5, color: C.text)),
                    ),
                  ]),
                ),
              ),
            ),
          const SizedBox(height: S.sm),
          Text(m.$3, style: mutedStyle.copyWith(fontSize: 12)),
        ]),
      ),
      if (ends != null)
        AppCard(
          padding: const EdgeInsets.all(S.md),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _line('الأعلى', '${weekdays[ends.best.weekday]} (${avg(ends.best)})'),
            if (ends.low != null) _line('الأقل', '${weekdays[ends.low!.weekday]} (${avg(ends.low!)})'),
          ]),
        ),
      AppButton('متابعة العبادات', icon: Icons.checklist_rounded, onPressed: () => go(context, routeFor('/tracker')!).then((_) => _load())),
      AppButton('تقريري الأسبوعي', icon: Icons.bar_chart_rounded, outline: true, onPressed: () => go(context, routeFor('/weekly-report')!)),
      Text('يُحسب من آخر ثمانية أسابيع مما سجّلته في «متابعة العبادات» ومن سجل قراءتك واختباراتك. كل شيء محفوظ على هاتفك فقط.', style: mutedStyle.copyWith(fontSize: 12)),
    ]);
  }
}
