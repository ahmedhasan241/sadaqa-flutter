import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';
import '../routes.dart';
import '../services/notify.dart';
import '../services/prayer.dart';
import '../services/settings.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../widgets/share_card.dart' show appLink;
import '../widgets/ui.dart';
import 'mosques.dart';

const _six = ['Fajr', 'Sunrise', 'Dhuhr', 'Asr', 'Maghrib', 'Isha'];

/// Hijri month names short enough for one line of a table cell.
const _hijriShort = ['محرم', 'صفر', 'ربيع ١', 'ربيع ٢', 'جمادى ١', 'جمادى ٢', 'رجب', 'شعبان', 'رمضان', 'شوال', 'ذو القعدة', 'ذو الحجة'];

/// «٤:٥٢» — 12-hour time without ص/م, for the narrow table cells.
String _hm(DateTime t) => '${toAr(t.hour % 12 == 0 ? 12 : t.hour % 12)}:${toAr(two(t.minute))}';

/// «مواقيت الصلاة»: today's times with the times derived from them (imsak, duha, night thirds,
/// times when voluntary prayer is not allowed), the month's timetable and Ramadan's imsakiya.
class PrayerTimesScreen extends StatefulWidget {
  final bool ramadan;
  const PrayerTimesScreen({super.key, this.ramadan = false});
  @override
  State<PrayerTimesScreen> createState() => _PrayerTimesScreenState();
}

class _PrayerTimesScreenState extends State<PrayerTimesScreen> {
  City? city;
  int off = 0;
  /// Minutes from adhan to iqama (NotifySettings.iqamaMinutes, per prayer), shown under each prayer.
  int iqama = 15;
  Map<String, int> iqamaBy = const {};
  late String mode = widget.ramadan ? 'ramadan' : 'month';
  late DateTime month = DateTime(DateTime.now().year, DateTime.now().month);

  @override
  void initState() {
    super.initState();
    Prayer.changed.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    Prayer.changed.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    final c = await Prayer.city();
    final o = await Prayer.hijriOffset();
    final ns = await NotifySettings.load();
    if (mounted) setState(() => (city = c, off = o, iqama = ns.iqama, iqamaBy = ns.iqamaBy));
  }

  PrayerDay _day(DateTime d) => Prayer.dayFor(city!, d, hijriOffset: off);

  List<PrayerDay> _monthDays() {
    final n = DateTime(month.year, month.month + 1, 0).day;
    return [for (var i = 1; i <= n; i++) _day(DateTime(month.year, month.month, i))];
  }

  /// The days of this Ramadan if we are in it, otherwise of the next one.
  List<PrayerDay> _ramadanDays() {
    final now = DateTime.now();
    var start = DateTime(now.year, now.month, now.day);
    final today = _day(start);
    if (today.hijriMonth == 9) {
      start = start.subtract(Duration(days: today.hijriDay - 1));
    } else {
      for (var i = 1; i < 400; i++) {
        final d = _day(start.add(Duration(days: i)));
        if (d.hijriMonth == 9) {
          start = d.date;
          break;
        }
      }
    }
    final out = <PrayerDay>[];
    for (var i = 0; i < 31; i++) {
      final d = _day(start.add(Duration(days: i)));
      if (d.hijriMonth != 9) break;
      out.add(d);
    }
    return out;
  }

  void _share(List<PrayerDay> days, String title) {
    final ram = mode == 'ramadan';
    final lines = [
      '$title — ${city!.name}',
      for (final d in days)
        '${weekdays[d.weekday]} ${toAr(d.date.day)}/${toAr(d.date.month)} (${toAr(d.hijriDay)} ${hijriMonths[d.hijriMonth - 1]}): '
            '${ram ? 'الإمساك ${_hm(DayExtras.of(d, _day(d.date.add(const Duration(days: 1)))).imsak)} · ' : ''}'
            '${[for (final k in _six) if (!ram || k != 'Sunrise') '${prayerNames[k]} ${_hm(d.t[k]!)}'].join(' · ')}',
      '',
      'حسب ${methodName(city!, Prayer.calc)} — من تطبيق «غَرْس» · $appLink',
    ];
    SharePlus.instance.share(ShareParams(text: lines.join('\n')));
  }

  @override
  Widget build(BuildContext context) {
    final c = city;
    if (c == null) return const LoadingPage();
    final now = DateTime.now();
    final today = _day(now), tomorrow = _day(now.add(const Duration(days: 1)));
    final yesterday = _day(now.subtract(const Duration(days: 1)));
    // Before Fajr we are still in last night: its middle and last third come from yesterday's Maghrib.
    final night = now.isBefore(today.t['Fajr']!) ? DayExtras.of(yesterday, today) : DayExtras.of(today, tomorrow);
    final x = DayExtras.of(today, tomorrow);
    String? next;
    for (final k in _six) {
      if (k != 'Sunrise' && today.t[k]!.isAfter(now)) {
        next = k;
        break;
      }
    }
    final ram = mode == 'ramadan';
    final days = ram ? _ramadanDays() : _monthDays();
    final title = ram
        ? 'إمساكية رمضان ${days.isEmpty ? '' : '${toAr(days.first.hijriYear)} هـ'}'
        : 'مواقيت ${gregMonths[month.month - 1]} ${toAr(month.year)}';

    return AppPage(title: 'مواقيت الصلاة', actions: [
      IconButton(tooltip: 'مشاركة الجدول', icon: const Icon(Icons.share_rounded), onPressed: days.isEmpty ? null : () => _share(days, title)),
    ], children: [
      AppCard(
        onTap: () async {
          await go(context, const PrayerCalcScreen());
          _load();
        },
        child: Row(children: [
          IconCircle(Icons.tune_rounded, bg: C.primarySoft, color: C.primary),
          const SizedBox(width: S.md),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(c.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
              Text(
                '${methodName(c, Prayer.calc)} · العصر ${Prayer.calc.hanafi ? 'على المذهب الحنفي' : 'على قول الجمهور'}'
                '${Prayer.calc.adjust.values.any((v) => v != 0) ? ' · مع تعديل يدوي' : ''}',
                style: mutedStyle.copyWith(fontSize: 12.5),
              ),
            ]),
          ),
          Text('ضبط', style: TextStyle(color: C.primary, fontWeight: FontWeight.w700)),
        ]),
      ),
      const SectionTitle('اليوم'),
      AppCard(
        padding: const EdgeInsets.symmetric(horizontal: S.lg, vertical: S.sm),
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Text('${weekdays[today.weekday]} ${toAr(today.hijriDay)} ${hijriMonths[today.hijriMonth - 1]} ${toAr(today.hijriYear)} هـ، ${toAr(now.day)} ${gregMonths[now.month - 1]}',
                style: mutedStyle),
          ),
          for (final k in _six)
            _TimeRow(
              label: prayerNames[k]!,
              sub: k == 'Sunrise' ? null : 'الإقامة ${clock(today.t[k]!.add(Duration(minutes: iqamaBy[k] ?? iqama)))}',
              time: today.t[k]!,
              on: k == next,
              icon: _icon(k),
            ),
        ]),
      ),
      AppCard(
        padding: const EdgeInsets.symmetric(horizontal: S.lg, vertical: S.sm),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Padding(padding: EdgeInsets.only(top: 6), child: Text('أوقات مهمة', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16))),
          _TimeRow(label: 'الإمساك', sub: 'احتياطًا قبل الفجر بعشر دقائق، والواجب الإمساك عند أذان الفجر', time: x.imsak, icon: Icons.no_food_rounded),
          _TimeRow(label: 'الضحى', sub: 'من ارتفاع الشمس حتى قُبيل الظهر، وأفضله حين يشتد الحر', time: x.duhaStart, end: x.duhaEnd, icon: Icons.wb_sunny_rounded),
          _TimeRow(label: 'منتصف الليل', sub: 'آخر وقت العشاء المختار (رواه مسلم)', time: night.midnight, icon: Icons.bedtime_rounded),
          _TimeRow(label: 'الثلث الأخير من الليل', sub: '«ينزل ربنا كل ليلة إلى السماء الدنيا حين يبقى ثلث الليل الآخر» (متفق عليه)', time: night.lastThird, icon: Icons.nights_stay_rounded),
        ]),
      ),
      AppCard(
        color: C.roseSoft,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(Icons.do_not_disturb_on_rounded, color: C.rose, size: 20),
            SizedBox(width: S.sm),
            Expanded(child: Text('أوقات النهي عن صلاة النافلة', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16))),
          ]),
          const SizedBox(height: 6),
          _Bullet('من صلاة الفجر حتى ترتفع الشمس قيد رمح — نحو ${clock(x.duhaStart)}'),
          _Bullet('حين تتوسط الشمس السماء قُبيل الظهر — من ${clock(x.duhaEnd)} إلى ${clock(today.t['Dhuhr']!)} تقريبًا'),
          _Bullet('من صلاة العصر حتى تغرب الشمس — ${clock(today.t['Maghrib']!)}'),
          const SizedBox(height: 4),
          Text(
            'لحديث عقبة بن عامر وأبي سعيد الخدري (رواهما مسلم والبخاري). أما قضاء الفريضة الفائتة فيجوز فيها عند جمهور العلماء، واختلفوا في ذوات الأسباب كتحية المسجد.',
            style: TextStyle(color: C.muted, fontSize: 12, height: 1.6),
          ),
        ]),
      ),
      AppCard(
        onTap: () => go(context, const MosquesScreen()),
        child: Row(children: [
          IconCircle(Icons.mosque_rounded, bg: C.goldSoft, color: C.primary),
          SizedBox(width: S.md),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('المساجد القريبة', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
              Text('أقرب المساجد إليك مع المسافة والاتجاه', style: mutedStyle),
            ]),
          ),
          Icon(Icons.chevron_right_rounded, color: C.muted),
        ]),
      ),
      const SectionTitle('الجدول'),
      ChipBar<String>(items: const [('month', 'جدول الشهر'), ('ramadan', 'إمساكية رمضان')], value: mode, onChanged: (v) => setState(() => mode = v)),
      if (!ram)
        Row(children: [
          IconButton(
            tooltip: 'الشهر السابق',
            onPressed: () => setState(() => month = DateTime(month.year, month.month - 1)),
            icon: const Icon(Icons.chevron_left_rounded),
          ),
          Expanded(child: Text(title, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16))),
          IconButton(
            tooltip: 'الشهر التالي',
            onPressed: () => setState(() => month = DateTime(month.year, month.month + 1)),
            icon: const Icon(Icons.chevron_right_rounded),
          ),
        ])
      else
        Text(
          days.isEmpty ? 'لم نتمكن من حساب رمضان القادم' : '$title — من ${toAr(days.first.date.day)} ${gregMonths[days.first.date.month - 1]} إلى ${toAr(days.last.date.day)} ${gregMonths[days.last.date.month - 1]} ${toAr(days.last.date.year)}',
          textAlign: TextAlign.center,
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
        ),
      _Table(days: days, ramadan: ram, extras: (d) => DayExtras.of(d, _day(d.date.add(const Duration(days: 1))))),
      Text(
        ram
            ? 'بداية رمضان محسوبة بتقويم أم القرى مع ضبط التاريخ الهجري من الإعدادات، والعبرة بإعلان رؤية الهلال في بلدك.'
            : 'الأوقات بنظام ١٢ ساعة. الفجر والشروق صباحًا، وما بعدهما مساءً.',
        style: mutedStyle.copyWith(fontSize: 12),
        textAlign: TextAlign.center,
      ),
    ]);
  }

  static IconData _icon(String k) => switch (k) {
        'Fajr' => Icons.wb_twilight_rounded,
        'Sunrise' => Icons.wb_sunny_outlined,
        'Dhuhr' => Icons.light_mode_rounded,
        'Asr' => Icons.sunny_snowing,
        'Maghrib' => Icons.wb_twilight_rounded,
        _ => Icons.dark_mode_rounded,
      };
}

class _Bullet extends StatelessWidget {
  final String text;
  const _Bullet(this.text);
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(padding: EdgeInsets.only(top: 8), child: Icon(Icons.circle, size: 6, color: C.rose)),
          const SizedBox(width: S.sm),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 14, height: 1.6))),
        ]),
      );
}

class _TimeRow extends StatelessWidget {
  final String label;
  final String? sub;
  final DateTime time;
  final DateTime? end;
  final bool on;
  final IconData icon;
  const _TimeRow({required this.label, this.sub, required this.time, this.end, this.on = false, required this.icon});

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.symmetric(vertical: 3),
        padding: const EdgeInsets.symmetric(horizontal: S.sm, vertical: 8),
        decoration: BoxDecoration(color: on ? C.primarySoft : null, borderRadius: BorderRadius.circular(R.md)),
        child: Row(children: [
          Icon(icon, size: 20, color: on ? C.primary : C.gold),
          const SizedBox(width: S.md),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label, style: TextStyle(fontWeight: on ? FontWeight.w800 : FontWeight.w600, fontSize: 15)),
              if (sub != null) Text(sub!, style: TextStyle(color: C.muted, fontSize: 11.5, height: 1.5)),
            ]),
          ),
          Text(end == null ? clock(time) : '${clock(time)} – ${clock(end!)}',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: end == null ? 15 : 13, color: on ? C.primary : C.text)),
        ]),
      );
}

/// The month (or Ramadan) as a compact table; today's row is marked, Fridays tinted.
class _Table extends StatelessWidget {
  final List<PrayerDay> days;
  final bool ramadan;
  final DayExtras Function(PrayerDay) extras;
  const _Table({required this.days, required this.ramadan, required this.extras});

  @override
  Widget build(BuildContext context) {
    if (days.isEmpty) return const SizedBox.shrink();
    final cols = ramadan ? ['Imsak', 'Fajr', 'Dhuhr', 'Asr', 'Maghrib', 'Isha'] : _six;
    final head = {...prayerNames, 'Imsak': 'الإمساك'};
    final today = dateKey();
    const cell = TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, fontFeatures: [FontFeature.tabularFigures()]);
    Widget row(List<Widget> children, {Color? bg, bool bold = false}) => Container(
          color: bg,
          padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 4),
          child: Row(children: [
            for (var i = 0; i < children.length; i++) Expanded(flex: i == 0 ? 13 : 10, child: children[i]),
          ]),
        );
    return AppCard(
      padding: EdgeInsets.zero,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(R.lg),
        child: Column(children: [
          row([
            const Text('اليوم', textAlign: TextAlign.center, style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 12)),
            for (final k in cols) Text(head[k]!, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 11.5)),
          ], bg: C.primaryFill),
          for (final d in days)
            row(
              [
                Column(children: [
                  Text(ramadan ? '${toAr(d.hijriDay)} رمضان' : '${weekdays[d.weekday]} ${toAr(d.date.day)}',
                      textAlign: TextAlign.center, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700)),
                  Text(ramadan ? '${weekdays[d.weekday]} ${toAr(d.date.day)}/${toAr(d.date.month)}' : '${toAr(d.hijriDay)} ${_hijriShort[d.hijriMonth - 1]}',
                      maxLines: 1, textAlign: TextAlign.center, style: TextStyle(fontSize: 10, color: C.muted)),
                ]),
                for (final k in cols) Text(_hm(k == 'Imsak' ? extras(d).imsak : d.t[k]!), textAlign: TextAlign.center, style: cell),
              ],
              bg: dateKey(d.date) == today ? C.goldSoft : (d.weekday == 5 ? C.primarySoft.withValues(alpha: 0.5) : null),
            ),
        ]),
      ),
    );
  }
}

/// «طريقة حساب المواقيت»: the method, Asr, and minutes added to each prayer to match the local mosque.
class PrayerCalcScreen extends StatefulWidget {
  const PrayerCalcScreen({super.key});
  @override
  State<PrayerCalcScreen> createState() => _PrayerCalcScreenState();
}

class _PrayerCalcScreenState extends State<PrayerCalcScreen> {
  City? city;
  late PrayerCalc calc = Prayer.calc;
  Timer? _resync;

  @override
  void dispose() {
    // Leaving the screen before the delay ends still reschedules the adhan.
    if (_resync?.isActive ?? false) {
      _resync!.cancel();
      Notify.sync();
    }
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    Prayer.city().then((c) => mounted ? setState(() => (city = c, calc = Prayer.calc)) : null);
  }

  Future<void> _set(PrayerCalc c) async {
    setState(() => calc = c);
    await Prayer.setCalc(c);
    // The adhan and reminders follow the new times (once the taps stop).
    _resync?.cancel();
    _resync = Timer(const Duration(milliseconds: 900), Notify.sync);
  }

  @override
  Widget build(BuildContext context) {
    final c = city;
    if (c == null) return const LoadingPage();
    final today = Prayer.dayFor(c, DateTime.now());
    return AppPage(title: 'طريقة حساب المواقيت', children: [
      AppCard(
        color: C.primaryFill,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('مواقيت اليوم في ${c.name}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 15)),
          const SizedBox(height: S.sm),
          Row(children: [
            for (final k in _six)
              Expanded(
                child: Column(children: [
                  Text(prayerNames[k]!, style: const TextStyle(color: C.onPrimaryMuted, fontSize: 11.5)),
                  Text(_hm(today.t[k]!), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 15)),
                ]),
              ),
          ]),
        ]),
      ),
      Text('اختر الطريقة التي يعتمدها بلدك أو مسجدك. «تلقائي» يختار الطريقة الرسمية لبلدك حسب موقعك.', style: mutedStyle),
      const SectionTitle('طريقة الحساب'),
      AppCard(
        padding: const EdgeInsets.symmetric(vertical: S.xs),
        child: RadioGroup<String>(
          groupValue: calc.method,
          onChanged: (v) => _set(PrayerCalc(method: v ?? 'auto', hanafi: calc.hanafi, adjust: calc.adjust)),
          child: Column(children: [
            for (final (key, name, sub) in calcMethods)
              RadioListTile<String>(
                value: key,
                dense: true,
                title: Text(key == 'auto' ? '$name — ${methodName(c, const PrayerCalc())}' : name, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5)),
                subtitle: Text(sub, style: TextStyle(fontSize: 12, color: C.muted)),
              ),
          ]),
        ),
      ),
      const SectionTitle('صلاة العصر'),
      ChipBar<bool>(
        items: const [(false, 'الجمهور: ظل الشيء مثله'), (true, 'الحنفي: ظل الشيء مثلاه')],
        value: calc.hanafi,
        onChanged: (v) => _set(PrayerCalc(method: calc.method, hanafi: v, adjust: calc.adjust)),
      ),
      SectionTitle('تعديل يدوي بالدقائق', action: calc.adjust.values.any((v) => v != 0) ? 'إرجاع' : null, onAction: () => _set(PrayerCalc(method: calc.method, hanafi: calc.hanafi))),
      Text('لو مسجدك بيأذّن قبل أو بعد المواقيت المحسوبة بدقائق، عدّلها هنا. الأذان والتنبيهات هتمشي على الأوقات الجديدة.', style: mutedStyle),
      AppCard(
        padding: const EdgeInsets.symmetric(horizontal: S.md, vertical: S.xs),
        child: Column(children: [
          for (final k in _six)
            Row(children: [
              Expanded(child: Text(prayerNames[k]!, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15))),
              IconButton(
                tooltip: 'دقيقة أقل',
                onPressed: (calc.adjust[k] ?? 0) <= -30 ? null : () => _bump(k, -1),
                icon: Icon(Icons.remove_circle_outline_rounded, color: C.primary),
              ),
              SizedBox(
                width: 64,
                child: Text(
                  (calc.adjust[k] ?? 0) == 0 ? 'بدون' : '${(calc.adjust[k]! > 0) ? '+' : '−'}${toAr((calc.adjust[k]!).abs())} د',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontWeight: FontWeight.w700, color: (calc.adjust[k] ?? 0) == 0 ? C.muted : C.primary),
                ),
              ),
              IconButton(
                tooltip: 'دقيقة أكثر',
                onPressed: (calc.adjust[k] ?? 0) >= 30 ? null : () => _bump(k, 1),
                icon: Icon(Icons.add_circle_outline_rounded, color: C.primary),
              ),
            ]),
        ]),
      ),
    ]);
  }

  void _bump(String k, int by) {
    final a = Map<String, int>.from(calc.adjust);
    a[k] = (a[k] ?? 0) + by;
    if (a[k] == 0) a.remove(k);
    _set(PrayerCalc(method: calc.method, hanafi: calc.hanafi, adjust: a));
  }
}
