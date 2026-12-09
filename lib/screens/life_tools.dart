import 'dart:math' as math;
import 'package:flutter/services.dart';
import 'package:hijri/hijri_calendar.dart';
import 'package:material_ui/material_ui.dart';
import '../data/repo.dart';
import '../routes.dart';
import '../services/prayer.dart';
import '../services/seasons.dart';
import '../services/store.dart';
import '../services/tracker.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../widgets/ui.dart';
import 'surah_tools.dart' show QuizPage, SurahQuestion;

// ───────────────────────────── خريطة صلاتي ─────────────────────────────

/// What «خريطة صلاتي» shows, counted from the tracker log ({date: {prayers: {Fajr: 0|1|2}}}).
class PrayerMapData {
  /// The days drawn, oldest first: whole weeks from a Saturday up to today.
  final List<DateTime> days;
  /// Prayers logged on each of them (0–5), by date key.
  final Map<String, int> count;
  /// Days with all five, prayers logged, and those of them in congregation.
  final int fullDays, total, jamaah;
  /// Days counted for the shares: from the first logged day in the window to today (0 when nothing is logged).
  final int span;
  /// Days each prayer was logged on, within [span].
  final Map<String, int> perPrayer;
  const PrayerMapData({required this.days, required this.count, required this.fullDays, required this.total, required this.jamaah, required this.span, required this.perPrayer});

  /// The prayer logged least, when a week or more is logged and one prayer really is behind the best.
  String? get weakest {
    if (span < 7) return null;
    final low = perPrayer.values.reduce(math.min), high = perPrayer.values.reduce(math.max);
    return low < high ? prayerKeys.firstWhere((k) => perPrayer[k] == low) : null;
  }
}

/// Row of a day in the map: Saturday first, Friday last.
int weekRow(DateTime d) => (d.weekday % 7 + 1) % 7;

PrayerMapData prayerMap(Map<String, dynamic> all, DateTime now, {int weeks = 18}) {
  final today = DateTime(now.year, now.month, now.day);
  final start = DateTime(today.year, today.month, today.day - weekRow(today) - 7 * (weeks - 1));
  final days = [for (var d = start; !d.isAfter(today); d = DateTime(d.year, d.month, d.day + 1)) d];
  Map prayersOf(DateTime d) => (all[dateKey(d)]?['prayers'] as Map?) ?? const {};
  final count = <String, int>{};
  var full = 0, total = 0, jamaah = 0;
  DateTime? first;
  for (final d in days) {
    final p = prayersOf(d);
    final n = prayerKeys.where((k) => ((p[k] as num?) ?? 0) > 0).length;
    count[dateKey(d)] = n;
    total += n;
    jamaah += prayerKeys.where((k) => p[k] == 2).length;
    if (n == 5) full++;
    if (n > 0) first ??= d;
  }
  final counted = first == null ? const <DateTime>[] : days.where((d) => !d.isBefore(first!)).toList();
  return PrayerMapData(
    days: days,
    count: count,
    fullDays: full,
    total: total,
    jamaah: jamaah,
    span: counted.length,
    perPrayer: {for (final k in prayerKeys) k: counted.where((d) => ((prayersOf(d)[k] as num?) ?? 0) > 0).length},
  );
}

/// A grid of days, a column a week (Saturday at the top): each day is a square, darker the higher its [level]
/// (0–5). Tapping a day picks it.
class DayGrid extends StatelessWidget {
  final List<DateTime> days;
  final DateTime picked;
  final ValueChanged<DateTime> onPick;
  final int Function(DateTime) level;
  /// What a screen reader says for a day.
  final String Function(DateTime) label;
  /// Shows the «أقل … أكثر» key under the grid, for levels in between.
  final bool scale;
  const DayGrid({super.key, required this.days, required this.picked, required this.onPick, required this.level, required this.label, this.scale = false});

  static const _dayLetters = ['س', 'ح', 'ن', 'ث', 'ر', 'خ', 'ج'];

  static Color shade(int n) => n == 0 ? C.border : Color.lerp(C.card, C.primary, const [0.0, 0.32, 0.48, 0.64, 0.8, 1.0][n])!;

  @override
  Widget build(BuildContext context) {
    final weeks = [for (var i = 0; i < days.length; i += 7) days.skip(i).take(7).toList()];
    return Column(children: [
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Column(children: [
          for (final l in _dayLetters) SizedBox(height: 17, width: 18, child: Text(l, textAlign: TextAlign.center, style: mutedStyle.copyWith(fontSize: 10.5, height: 1.4))),
        ]),
        for (final w in weeks)
          Expanded(
            child: Column(children: [
              for (final d in w)
                Semantics(
                  button: true,
                  label: label(d),
                  excludeSemantics: true,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      onPick(d);
                    },
                    child: Container(
                      height: 14,
                      margin: const EdgeInsets.all(1.5),
                      decoration: BoxDecoration(
                        color: shade(level(d)),
                        borderRadius: BorderRadius.circular(3),
                        border: d == picked ? Border.all(color: C.gold, width: 2) : null,
                      ),
                    ),
                  ),
                ),
            ]),
          ),
      ]),
      if (scale) ...[
        const SizedBox(height: S.sm),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Text('أقل', style: mutedStyle.copyWith(fontSize: 11.5)),
          const SizedBox(width: 6),
          for (final n in const [0, 1, 3, 5]) Container(width: 13, height: 13, margin: const EdgeInsets.symmetric(horizontal: 2), decoration: BoxDecoration(color: shade(n), borderRadius: BorderRadius.circular(3))),
          const SizedBox(width: 6),
          Text('أكثر', style: mutedStyle.copyWith(fontSize: 11.5)),
        ]),
      ],
    ]);
  }
}

/// «خريطة صلاتي»: the last eighteen weeks as a grid of days, darker the more prayers were logged in «متابعة
/// العبادات», with each prayer's share and the one that needs care. Tap a day to see what was logged on it.
class PrayerMapScreen extends StatefulWidget {
  const PrayerMapScreen({super.key});
  @override
  State<PrayerMapScreen> createState() => _PrayerMapScreenState();
}

class _PrayerMapScreenState extends State<PrayerMapScreen> {
  Map<String, dynamic>? all;
  late DateTime picked;

  @override
  void initState() {
    super.initState();
    final n = DateTime.now();
    picked = DateTime(n.year, n.month, n.day);
    _load();
  }

  Future<void> _load() async {
    final a = await Tracker.all();
    if (mounted) setState(() => all = a);
  }

  String _dayName(DateTime d) => '${weekdays[d.weekday % 7]} ${toAr(d.day)} ${gregMonths[d.month - 1]}';

  @override
  Widget build(BuildContext context) {
    final a = all;
    if (a == null) return const LoadingPage(title: 'خريطة صلاتي');
    final m = prayerMap(a, DateTime.now());
    final weeks = [for (var i = 0; i < m.days.length; i += 7) m.days.skip(i).take(7).toList()];
    final day = (a[dateKey(picked)]?['prayers'] as Map?) ?? const {};
    final weak = m.weakest;
    return AppPage(title: 'خريطة صلاتي', children: [
      HeroBanner(
        kicker: 'آخر ${toAr(weeks.length)} أسبوعًا',
        title: 'صلواتك يومًا بيوم',
        subtitle: 'كل مربع يوم، ويزداد لونه كلما سجّلت فيه صلوات أكثر في «متابعة العبادات».',
        icon: Icons.calendar_view_month_rounded,
        colors: G.night,
        stats: [(m.fullDays, 'يوم كامل'), (m.total, 'صلاة مسجلة'), (m.jamaah, 'في جماعة')],
      ),
      AppCard(
        padding: const EdgeInsets.all(S.md),
        child: DayGrid(
          days: m.days,
          picked: picked,
          onPick: (d) => setState(() => picked = d),
          level: (d) => m.count[dateKey(d)] ?? 0,
          label: (d) => '${_dayName(d)}: ${toAr(m.count[dateKey(d)] ?? 0)} من ٥',
          scale: true,
        ),
      ),
      AppCard(
        padding: const EdgeInsets.all(S.md),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(_dayName(picked), style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5, color: C.text)),
          const SizedBox(height: S.sm),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final k in prayerKeys) _PrayerMark(name: prayerNames[k]!, state: ((day[k] as num?) ?? 0).toInt()),
          ]),
        ]),
      ),
      if (m.span > 0) ...[
        const SectionTitle('نصيب كل صلاة'),
        AppCard(
          padding: const EdgeInsets.all(S.md),
          child: Column(children: [
            for (final k in prayerKeys)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(children: [
                  SizedBox(width: 58, child: Text(prayerNames[k]!, style: TextStyle(fontWeight: FontWeight.w700, color: C.text))),
                  Expanded(child: LinearProgressIndicator(value: m.perPrayer[k]! / m.span, minHeight: 8, borderRadius: BorderRadius.circular(9), backgroundColor: C.border)),
                  SizedBox(width: 48, child: Text('${toAr(m.perPrayer[k]! * 100 ~/ m.span)}٪', textAlign: TextAlign.end, style: mutedStyle.copyWith(fontSize: 12.5))),
                ]),
              ),
            const SizedBox(height: 4),
            Text(
              weak == null ? 'محسوبة من أول يوم سجّلت فيه، وهي ${arCount(m.span, daysN)}.' : 'أكثر صلاة تحتاج عنايتك: ${prayerNames[weak]}. محسوبة من أول يوم سجّلت فيه، وهي ${arCount(m.span, daysN)}.',
              style: mutedStyle.copyWith(fontSize: 12.5),
            ),
          ]),
        ),
      ] else
        Text('لم تسجّل صلاة بعد. سجّل صلواتك في «متابعة العبادات» لتظهر هنا.', style: mutedStyle),
      AppButton('سجّل صلاة اليوم', icon: Icons.checklist_rounded, onPressed: () async {
        await go(context, routeFor('/tracker')!);
        _load();
      }),
      Text('الخريطة تعرض ما سجّلته أنت فقط، وهي محفوظة على هاتفك.', style: mutedStyle.copyWith(fontSize: 12)),
    ]);
  }
}

class _PrayerMark extends StatelessWidget {
  final String name;
  /// 0 = not logged, 1 = prayed, 2 = in congregation.
  final int state;
  const _PrayerMark({required this.name, required this.state});

  @override
  Widget build(BuildContext context) {
    final on = state > 0;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(color: on ? C.primarySoft : C.card, borderRadius: BorderRadius.circular(R.md), border: Border.all(color: C.border)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(state == 2 ? Icons.groups_rounded : (on ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded), size: 16, color: on ? C.primary : C.muted),
        const SizedBox(width: 6),
        Text(state == 2 ? '$name، جماعة' : name, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: on ? C.text : C.muted)),
      ]),
    );
  }
}

// ───────────────────────────── عمري بالهجري ─────────────────────────────

/// A person's age on both calendars and a few counts, from the birth date (Umm al-Qura).
class HijriAge {
  /// The Hijri birth date.
  final ({int d, int m, int y}) born;
  /// Age in Hijri and in Gregorian years, months and days.
  final (int, int, int) hijri, greg;
  /// Days lived; the Ramadans that began in that time; its Fridays.
  final int days, ramadans, fridays;
  /// The day the next Hijri year of age is complete, and how many days away it is (0 = today).
  final DateTime nextYear;
  final int toNext;
  const HijriAge({required this.born, required this.hijri, required this.greg, required this.days, required this.ramadans, required this.fridays, required this.nextYear, required this.toNext});
}

HijriAge hijriAge(DateTime birthDate, DateTime now) {
  final birth = DateTime(birthDate.year, birthDate.month, birthDate.day);
  final today = DateTime(now.year, now.month, now.day);
  final cal = HijriCalendar();
  final b = hijriOf(birth), t = hijriOf(today);

  var hy = t.y - b.y, hm = t.m - b.m, hd = t.d - b.d;
  if (hd < 0) {
    hm--;
    hd += t.m == 1 ? cal.getDaysInMonth(t.y - 1, 12) : cal.getDaysInMonth(t.y, t.m - 1);
  }
  if (hm < 0) {
    hy--;
    hm += 12;
  }

  var gy = today.year - birth.year, gm = today.month - birth.month, gd = today.day - birth.day;
  if (gd < 0) {
    gm--;
    gd += DateTime(today.year, today.month, 0).day;
  }
  if (gm < 0) {
    gy--;
    gm += 12;
  }

  final days = daysBetween(birth, today);
  var ramadans = 0;
  for (var y = b.y; y <= t.y; y++) {
    final r = gregorianOf(1, 9, y, 0);
    if (!r.isBefore(birth) && !r.isAfter(today)) ramadans++;
  }
  final toFriday = (DateTime.friday - birth.weekday) % 7;
  final fridays = toFriday > days ? 0 : (days - toFriday) ~/ 7 + 1;

  DateTime turn(int y) => gregorianOf(math.min(b.d, cal.getDaysInMonth(y, b.m)), b.m, y, 0);
  var next = turn(t.y);
  // The first one after the birth itself: a child born today completes a year next year.
  if (next.isBefore(today) || !next.isAfter(birth)) next = turn(t.y + 1);

  return HijriAge(born: b, hijri: (hy, hm, hd), greg: (gy, gm, gd), days: days, ramadans: ramadans, fridays: fridays, nextYear: next, toNext: daysBetween(today, next));
}

/// «عمري بالهجري»: pick the birth date to see it in Hijri, the age on both calendars, the days, Ramadans and
/// Fridays lived, and when the next Hijri year is complete. The date stays on the phone (Store birthDate).
class HijriAgeScreen extends StatefulWidget {
  const HijriAgeScreen({super.key});
  @override
  State<HijriAgeScreen> createState() => _HijriAgeScreenState();
}

class _HijriAgeScreenState extends State<HijriAgeScreen> {
  // The Umm al-Qura table in the hijri package starts in 1356 AH (1937).
  static final _min = DateTime(1938, 1, 1);
  DateTime? birth;
  bool loaded = false;

  @override
  void initState() {
    super.initState();
    Store.get<String>('birthDate', '').then((v) {
      if (!mounted) return;
      final d = DateTime.tryParse(v);
      setState(() {
        birth = d != null && !d.isBefore(_min) && !d.isAfter(DateTime.now()) ? d : null;
        loaded = true;
      });
    });
  }

  Future<void> _pick() async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: birth ?? DateTime(now.year - 25, now.month, now.day),
      firstDate: _min,
      lastDate: now,
      helpText: 'اختر تاريخ ميلادك',
      confirmText: 'تم',
      cancelText: 'إلغاء',
    );
    if (d == null || !mounted) return;
    setState(() => birth = d);
    await Store.set('birthDate', dateKey(d));
  }

  Future<void> _clear() async {
    setState(() => birth = null);
    await Store.set('birthDate', '');
  }

  String _greg(DateTime d) => '${weekdays[d.weekday % 7]} ${toAr(d.day)} ${gregMonths[d.month - 1]} ${toAr(d.year)} م';

  @override
  Widget build(BuildContext context) {
    if (!loaded) return const LoadingPage(title: 'عمري بالهجري');
    final b = birth;
    final a = b == null ? null : hijriAge(b, DateTime.now());
    return AppPage(title: 'عمري بالهجري', children: [
      const HeroBanner(
        kicker: 'تقويم أم القرى',
        title: 'عمري بالهجري',
        subtitle: 'السنة الهجرية أقصر من الميلادية بنحو أحد عشر يومًا، فعمرك بالهجري أكبر من عمرك بالميلادي.',
        icon: Icons.hourglass_bottom_rounded,
        colors: G.night,
      ),
      AppCard(
        onTap: _pick,
        child: Row(children: [
          const IconCircle(Icons.calendar_today_rounded),
          const SizedBox(width: S.md),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('تاريخ ميلادك', style: mutedStyle),
              Text(b == null ? 'اضغط لتختاره' : _greg(b), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16.5)),
            ]),
          ),
          Text(b == null ? 'اختيار' : 'تغيير', style: TextStyle(color: C.primary, fontWeight: FontWeight.w700)),
        ]),
      ),
      if (a != null) ...[
        AppCard(
          color: C.primarySoft,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('وُلدت بالهجري', style: mutedStyle),
            Text('${toAr(a.born.d)} ${hijriMonths[a.born.m - 1]} ${toAr(a.born.y)} هـ', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 19, color: C.text)),
          ]),
        ),
        const SectionTitle('عمرك بالهجري'),
        _AgeRow(a.hijri),
        const SectionTitle('عمرك بالميلادي'),
        _AgeRow(a.greg),
        const SectionTitle('مرّ عليك'),
        Row(children: [
          Expanded(child: _Count(toAr(a.days), 'يوم')),
          const SizedBox(width: S.sm),
          Expanded(child: _Count(toAr(a.ramadans), 'رمضان')),
          const SizedBox(width: S.sm),
          Expanded(child: _Count(toAr(a.fridays), 'جمعة')),
        ]),
        AppCard(
          child: Text(
            a.toNext == 0
                ? 'اليوم تتم سنة هجرية جديدة من عمرك.'
                : 'تتم سنة هجرية جديدة من عمرك يوم ${_greg(a.nextYear)}، بعد ${arCount(a.toNext, daysN)}.',
            style: TextStyle(fontSize: 14.5, height: 1.7, color: C.text),
          ),
        ),
        AppButton('امسح تاريخ ميلادي', icon: Icons.delete_outline_rounded, outline: true, onPressed: _clear),
      ],
      Text('الحساب بتقويم أم القرى، وقد يختلف يومًا عن رؤية الهلال في بلدك. تاريخ ميلادك محفوظ على هاتفك فقط.', style: mutedStyle.copyWith(fontSize: 12)),
    ]);
  }
}

class _AgeRow extends StatelessWidget {
  final (int, int, int) age;
  const _AgeRow(this.age);
  @override
  Widget build(BuildContext context) => Row(children: [
        Expanded(child: _Count(toAr(age.$1), 'سنة')),
        const SizedBox(width: S.sm),
        Expanded(child: _Count(toAr(age.$2), 'شهر')),
        const SizedBox(width: S.sm),
        Expanded(child: _Count(toAr(age.$3), 'يوم')),
      ]);
}

class _Count extends StatelessWidget {
  final String value, label;
  const _Count(this.value, this.label);
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: S.sm, vertical: 10),
        decoration: BoxDecoration(color: C.card, borderRadius: BorderRadius.circular(R.md), border: Border.all(color: C.border)),
        child: Column(children: [
          FittedBox(fit: BoxFit.scaleDown, child: Text(value, maxLines: 1, style: TextStyle(color: C.primary, fontWeight: FontWeight.w900, fontSize: 20))),
          FittedBox(fit: BoxFit.scaleDown, child: Text(label, maxLines: 1, style: mutedStyle.copyWith(fontSize: 12.5))),
        ]),
      );
}

// ───────────────────────────── اختبار الأسماء الحسنى ─────────────────────────────

/// A name without harakat, «ال» and the letters that come and go between forms of one root, so that «الغفار»
/// and «الغفور», or «القادر» and «المقتدر», are seen as close.
String _skeleton(String name) {
  var s = name.replaceAll(RegExp('[ً-ٰٟـ]'), '').replaceAll(RegExp('[أإآٱ]'), 'ا');
  if (s.startsWith('ال')) s = s.substring(2);
  // «المميت» or «الحي» would lose nearly every letter: keep such a name whole.
  final core = s.replaceAll(RegExp('[اويمت]'), '');
  return core.length >= 2 ? core : s;
}

/// Two names close enough that one should not be a wrong option for the other.
bool namesClose(String a, String b) {
  final x = _skeleton(a), y = _skeleton(b);
  return x.contains(y) || y.contains(x);
}

/// «اختبار الأسماء الحسنى»: ten questions from the app's own list of names and meanings: the meaning of a name,
/// or the name for a meaning. Names of one root are never offered against each other.
List<SurahQuestion> namesQuestions(List<String> names, List<String> meanings, List<dynamic> evidence, math.Random r) {
  final order = List.generate(names.length, (i) => i)..shuffle(r);
  return [
    for (var i = 0; i < 10; i++)
      () {
        final k = order[i];
        final rest = List.generate(names.length, (j) => j).where((j) => j != k).toList()..shuffle(r);
        final far = rest.where((j) => !namesClose(names[k], names[j])).toList();
        final others = (far.length >= 3 ? far : rest).take(3).toList();
        final ev = k < evidence.length ? evidence[k] as Map? : null;
        final note = ev == null ? null : '﴿${ev['text']}﴾ (${ev['name']} ${toAr((ev['ayah'] as num).toInt())})';
        return i.isEven
            ? SurahQuestion(ask: 'ما معنى اسم الله «${names[k]}»؟', answer: meanings[k], options: [meanings[k], for (final j in others) meanings[j]]..shuffle(r), note: note, wrapOptions: true)
            : SurahQuestion(ask: 'أي الأسماء الحسنى معناه: «${meanings[k]}»؟', answer: names[k], options: [names[k], for (final j in others) names[j]]..shuffle(r), note: note);
      }(),
  ];
}

class NamesQuizScreen extends StatefulWidget {
  const NamesQuizScreen({super.key});
  @override
  State<NamesQuizScreen> createState() => _NamesQuizScreenState();
}

class _NamesQuizScreenState extends State<NamesQuizScreen> {
  Map<String, dynamic>? data;

  @override
  void initState() {
    super.initState();
    Repo.load('asma').then((v) => mounted ? setState(() => data = Map<String, dynamic>.from(v as Map)) : null);
  }

  @override
  Widget build(BuildContext context) {
    final d = data;
    if (d == null) return const LoadingPage(title: 'اختبار الأسماء الحسنى');
    final names = (d['ASMA'] as List).cast<String>(), meanings = (d['MEANINGS'] as List).cast<String>();
    return QuizPage(title: 'اختبار الأسماء الحسنى', bestKey: 'namesQuizBest', make: (r) => namesQuestions(names, meanings, (d['EVIDENCE'] as List?) ?? const [], r));
  }
}
