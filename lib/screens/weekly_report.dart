import 'package:material_ui/material_ui.dart';
import '../routes.dart';
import '../services/prayer.dart' show gregMonths, prayerKeys, prayerNames, weekdays;
import '../services/weekly.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../widgets/motion.dart';
import '../widgets/share_card.dart';
import '../widgets/ui.dart';
import 'mushaf.dart';
import 'tracker.dart';

/// «تقريري الأسبوعي»: the last seven days at a glance — an overall score ring, the five prayers of
/// each day as dots (prayed / in congregation), tiles compared with the week before (arrow + words,
/// never colour alone), the best day, the five-prayers streak and one encouraging line. Built only
/// from Store `tracker`, `pagesRead` and `readGoal` (see services/weekly.dart); nothing is stored.

/// Short weekday names, indexed by DateTime.weekday % 7 (Sunday = 0), for the narrow chart columns.
const _shortDays = ['أحد', 'اثنين', 'ثلاثاء', 'أربعاء', 'خميس', 'جمعة', 'سبت'];

String _range(WeekStat w) {
  final a = w.days.first.date, b = w.days.last.date;
  return a.month == b.month
      ? '${toAr(a.day)} – ${toAr(b.day)} ${gregMonths[b.month - 1]}'
      : '${toAr(a.day)} ${gregMonths[a.month - 1]} – ${toAr(b.day)} ${gregMonths[b.month - 1]}';
}

bool _isToday(DateTime d) => dateKey(d) == dateKey();

String _dayName(DateTime d) => _isToday(d) ? 'اليوم' : weekdays[d.weekday % 7];

/// «زاد ٣» / «نقص ٢» / «كما هو» — the change in words, shown beside an arrow.
String _changeText(int delta) => delta > 0 ? 'زاد ${toAr(delta)}' : (delta < 0 ? 'نقص ${toAr(-delta)}' : 'كما هو');

class WeeklyReportScreen extends StatefulWidget {
  const WeeklyReportScreen({super.key});
  @override
  State<WeeklyReportScreen> createState() => _WeeklyReportScreenState();
}

class _WeeklyReportScreenState extends State<WeeklyReportScreen> {
  WeeklyReport? r;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final v = await WeeklyReport.load();
    if (mounted) setState(() => r = v);
  }

  Future<void> _open(Widget page) async {
    await go(context, page);
    _load();
  }

  void _share(WeeklyReport r) {
    final w = r.week;
    final lines = [
      'درجة الأسبوع: ${toAr(r.score)} من ١٠٠',
      'الصلوات: ${toAr(w.prayers)} من ٣٥${w.jamaah > 0 ? '، منها ${toAr(w.jamaah)} في جماعة' : ''}',
      'أذكار الصباح والمساء: ${toAr(w.azkar)} من ١٤',
      'القرآن: ${arCount(w.pages, pagesN)}',
      r.cheer,
    ];
    shareCard(context, ShareContent(label: 'تقريري الأسبوعي', text: lines.join('\n'), source: _range(w), font: CardFont.serif));
  }

  @override
  Widget build(BuildContext context) {
    final r = this.r;
    if (r == null) return const LoadingPage(title: 'تقريري الأسبوعي');
    if (r.empty) {
      return AppPage(title: 'تقريري الأسبوعي', children: [
        const HeroBanner(
          title: 'تقريري الأسبوعي',
          subtitle: 'ملخّص أسبوعك من الصلوات والأذكار والقراءة، يظهر هنا حين تبدأ التسجيل',
          icon: Icons.insights_rounded,
        ),
        AppCard(
          child: Column(children: [
            Icon(Icons.insights_rounded, size: 40, color: C.muted),
            const SizedBox(height: S.sm),
            Text('لا توجد بيانات بعد', maxLines: 1, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: C.text)),
            const SizedBox(height: 4),
            Text('سجّل صلواتك وأذكارك في «متابعة العبادات» واقرأ في المصحف، وسيظهر تقريرك هنا.', textAlign: TextAlign.center, style: mutedStyle.copyWith(fontSize: 12.5)),
          ]),
        ),
        AppButton('سجّل صلواتك', icon: Icons.checklist_rounded, onPressed: () => _open(const TrackerScreen())),
        AppButton('اقرأ الآن', icon: Icons.menu_book_rounded, outline: true, onPressed: () => _open(const MushafScreen())),
      ]);
    }

    final w = r.week, p = r.prev, compare = p.any;
    final tiles = [
      _Tile(icon: Icons.mosque_rounded, label: 'الصلوات', value: w.prayers, of: 'من ٣٥', delta: w.prayers - p.prayers, compare: compare),
      _Tile(icon: Icons.groups_rounded, label: 'في جماعة', value: w.jamaah, delta: w.jamaah - p.jamaah, compare: compare),
      _Tile(icon: Icons.event_available_rounded, label: 'أيام بالصلوات الخمس', value: w.fullDays, of: 'من ٧', delta: w.fullDays - p.fullDays, compare: compare),
      _Tile(icon: Icons.wb_twilight_rounded, label: 'أذكار الصباح والمساء', value: w.azkar, of: 'من ١٤', delta: w.azkar - p.azkar, compare: compare),
      _Tile(icon: Icons.menu_book_rounded, label: 'صفحات القرآن', value: w.pages, of: 'من ${toAr(r.goal * 7)}', delta: w.pages - p.pages, compare: compare),
      _Tile(icon: Icons.task_alt_rounded, label: 'عادات أخرى', value: w.habits, delta: w.habits - p.habits, compare: compare),
    ];
    return AppPage(title: 'تقريري الأسبوعي', children: [
      _Header(report: r),
      AppCard(
        color: C.goldSoft,
        child: Row(children: [
          Icon(Icons.auto_awesome_rounded, size: 22, color: C.gold),
          const SizedBox(width: S.sm),
          Expanded(child: Text(r.cheer, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15, height: 1.7, color: C.text))),
        ]),
      ),
      const SectionTitle('صلواتك في سبعة أيام'),
      AppCard(child: _PrayerWeek(days: w.days)),
      const SectionTitle('مقارنة بالأسبوع الماضي'),
      if (!compare) Text('هذا أول أسبوع في تقريرك، وستظهر المقارنة في الأسبوع القادم.', style: mutedStyle.copyWith(fontSize: 12.5)),
      for (var i = 0; i < tiles.length; i += 2)
        IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Expanded(child: tiles[i]),
            const SizedBox(width: S.md),
            Expanded(child: tiles[i + 1]),
          ]),
        ),
      AppButton('شارك تقريري', icon: Icons.ios_share_rounded, onPressed: () => _share(r)),
      AppButton('متابعة العبادات', icon: Icons.checklist_rounded, outline: true, onPressed: () => _open(const TrackerScreen())),
      AppButton('حصاد الشهر', icon: Icons.insights_rounded, outline: true, onPressed: () => go(context, routeFor('/month-report')!)),
      Text(
        'الدرجة من ١٠٠: نصفها للصلوات، وخُمسها لأذكار الصباح والمساء، وخُمسها لوردك من القرآن، وعُشرها للعادات الأخرى. بياناتك محفوظة على هذا الجهاز فقط.',
        textAlign: TextAlign.center,
        style: mutedStyle.copyWith(fontSize: 12),
      ),
    ]);
  }
}

/// Green banner: the score ring, the dates, the five-prayers streak, the best day and last week's score.
class _Header extends StatelessWidget {
  final WeeklyReport report;
  const _Header({required this.report});

  @override
  Widget build(BuildContext context) {
    final r = report, score = r.score, best = r.week.best(r.goal);
    final last = r.prev.any ? r.prev.score(r.goal) : null;
    return Container(
      padding: const EdgeInsets.all(S.lg),
      decoration: BoxDecoration(
        gradient: const LinearGradient(begin: Alignment.topRight, end: Alignment.bottomLeft, colors: G.primary),
        borderRadius: BorderRadius.circular(R.xl),
        boxShadow: raisedShadow,
      ),
      child: Row(children: [
        Semantics(
          label: 'درجة الأسبوع ${toAr(score)} من ١٠٠',
          excludeSemantics: true,
          child: SizedBox(
            width: 96,
            height: 96,
            child: Stack(alignment: Alignment.center, children: [
              SizedBox.expand(
                child: TweenAnimationBuilder<double>(
                  tween: Tween(end: score / 100),
                  duration: const Duration(milliseconds: 900),
                  curve: Curves.easeOutCubic,
                  builder: (_, v, _) => CircularProgressIndicator(value: v, strokeWidth: 8, strokeCap: StrokeCap.round, color: C.goldOnDark, backgroundColor: Colors.white12),
                ),
              ),
              Column(mainAxisSize: MainAxisSize.min, children: [
                CountUp(score, format: toAr, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 28, height: 1.1)),
                const Text('من ١٠٠', style: TextStyle(color: C.onPrimaryMuted, fontSize: 12)),
              ]),
            ]),
          ),
        ),
        const SizedBox(width: S.lg),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: Text('تقريري الأسبوعي', maxLines: 1, style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 20)),
            ),
            Text(_range(r.week), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: C.onPrimaryMuted, fontSize: 13.5)),
            const SizedBox(height: 6),
            _Line(
              icon: Icons.local_fire_department_rounded,
              color: r.streak > 0 ? const Color(0xFFFFA24A) : Colors.white38,
              text: r.streak > 0 ? '${arCount(r.streak, daysN)} بالصلوات الخمس' : 'صلِّ الخمس اليوم لتبدأ سلسلتك',
            ),
            if (best != null) _Line(icon: Icons.emoji_events_rounded, color: C.goldLight, text: 'أفضل أيامك: ${_dayName(best.date)}'),
            if (last != null)
              _Line(
                icon: score > last ? Icons.arrow_upward_rounded : (score < last ? Icons.arrow_downward_rounded : Icons.remove_rounded),
                color: C.goldLight,
                text: 'الأسبوع الماضي: ${toAr(last)} من ١٠٠',
              ),
          ]),
        ),
      ]),
    );
  }
}

class _Line extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String text;
  const _Line({required this.icon, required this.color, required this.text});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 2),
        child: Row(children: [
          Icon(icon, color: color, size: 17),
          const SizedBox(width: 4),
          Expanded(child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13))),
        ]),
      );
}

/// Seven columns (oldest on the start side), one dot per prayer from Fajr down to Isha: a tick when
/// prayed, a group sign when in congregation, an empty ring when not logged.
class _PrayerWeek extends StatelessWidget {
  final List<WeekDay> days;
  const _PrayerWeek({required this.days});

  static const _rowH = 26.0, _countH = 20.0, _labelH = 22.0;

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        ExcludeSemantics(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const SizedBox(height: _countH),
            for (final k in prayerKeys)
              SizedBox(
                height: _rowH,
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(prayerNames[k]!, maxLines: 1, style: mutedStyle.copyWith(fontSize: 11, height: 1.2)),
                ),
              ),
          ]),
        ),
        const SizedBox(width: S.sm),
        for (final (i, d) in days.indexed)
          Expanded(
            child: Semantics(
              label: '${_dayName(d.date)}: ${d.prayers == 0 ? 'لم تُسجَّل صلوات' : arCount(d.prayers, prayersN)}${d.jamaah > 0 ? '، منها ${toAr(d.jamaah)} في جماعة' : ''}',
              excludeSemantics: true,
              child: Column(children: [
                SizedBox(
                  height: _countH,
                  child: Center(
                    child: Text(
                      d.prayers == 0 ? '' : toAr(d.prayers),
                      style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12, color: d.prayers >= 5 ? C.primary : C.muted),
                    ),
                  ),
                ),
                for (final s in d.states) SizedBox(height: _rowH, child: Center(child: s == 0 ? const _Dot(0) : Pop(delayMs: 60 * i, child: _Dot(s)))),
                SizedBox(
                  height: _labelH,
                  child: Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        _isToday(d.date) ? 'اليوم' : _shortDays[d.date.weekday % 7],
                        maxLines: 1,
                        style: mutedStyle.copyWith(fontSize: 11, height: 1.2, fontWeight: _isToday(d.date) ? FontWeight.w800 : null, color: _isToday(d.date) ? C.text : null),
                      ),
                    ),
                  ),
                ),
              ]),
            ),
          ),
      ]),
      const SizedBox(height: S.sm),
      ExcludeSemantics(
        child: Wrap(alignment: WrapAlignment.center, spacing: S.md, runSpacing: 4, children: const [
          _Legend(1, 'صُلّيت'),
          _Legend(2, 'في جماعة'),
          _Legend(0, 'لم تُسجَّل'),
        ]),
      ),
    ]);
  }
}

class _Dot extends StatelessWidget {
  final int state;
  final double size;
  const _Dot(this.state, {this.size = 20});
  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: state == 2 ? C.goldFill : (state == 1 ? C.primaryFill : Colors.transparent),
          border: state == 0 ? Border.all(color: C.border, width: 1.5) : null,
        ),
        child: state == 0 ? null : Icon(state == 2 ? Icons.groups_rounded : Icons.check_rounded, size: size * 0.62, color: state == 2 ? C.primaryDark : Colors.white),
      );
}

class _Legend extends StatelessWidget {
  final int state;
  final String label;
  const _Legend(this.state, this.label);
  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        _Dot(state, size: 16),
        const SizedBox(width: 4),
        Text(label, maxLines: 1, style: mutedStyle.copyWith(fontSize: 12)),
      ]);
}

/// A figure of this week with its change from last week, as an arrow and in words.
class _Tile extends StatelessWidget {
  final IconData icon;
  final String label, of;
  final int value, delta;
  final bool compare;
  const _Tile({required this.icon, required this.label, required this.value, this.of = '', required this.delta, required this.compare});

  @override
  Widget build(BuildContext context) {
    final color = delta > 0 ? C.primary : (delta < 0 ? C.rose : C.muted);
    final bg = delta > 0 ? C.primarySoft : (delta < 0 ? C.roseSoft : C.bg);
    return Semantics(
      label: '$label: ${toAr(value)}${of.isEmpty ? '' : ' $of'}${compare ? '، ${_changeText(delta)} عن الأسبوع الماضي' : ''}',
      excludeSemantics: true,
      child: AppCard(
        padding: const EdgeInsets.all(S.md),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            IconCircle(icon, size: 30),
            if (compare)
              Flexible(
                child: Container(
                  margin: const EdgeInsetsDirectional.only(start: S.xs),
                  padding: const EdgeInsets.symmetric(horizontal: S.sm, vertical: 2),
                  decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(99)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(delta > 0 ? Icons.arrow_upward_rounded : (delta < 0 ? Icons.arrow_downward_rounded : Icons.remove_rounded), size: 15, color: color),
                    const SizedBox(width: 3),
                    Flexible(child: Text(_changeText(delta), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12, color: color))),
                  ]),
                ),
              ),
          ]),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text.rich(
              TextSpan(children: [
                TextSpan(text: toAr(value), style: TextStyle(fontWeight: FontWeight.w900, fontSize: 24, height: 1.3, color: C.primary)),
                if (of.isNotEmpty) TextSpan(text: '  $of', style: TextStyle(fontSize: 12, color: C.muted)),
              ]),
              maxLines: 1,
            ),
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text(label, maxLines: 1, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5, height: 1.5, color: C.text)),
          ),
        ]),
      ),
    );
  }
}
