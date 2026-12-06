import 'package:material_ui/material_ui.dart';
import '../data/repo.dart';
import '../services/notify.dart';
import '../services/prayer.dart';
import '../services/seasons.dart';
import '../services/settings.dart';
import '../services/store.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../widgets/ui.dart';

/// Why a day is a good day to fast (or a day not to fast), worked out from its weekday and Hijri date.
class FastDay {
  final DateTime date;
  final ({int d, int m, int y}) h;
  final List<String> reasons;
  final String? forbidden;
  const FastDay(this.date, this.h, this.reasons, this.forbidden);
}

FastDay fastDayOf(DateTime date, int offset) {
  final h = hijriOf(DateTime(date.year, date.month, date.day + offset));
  final r = <String>[];
  String? no;
  if (h.m == 10 && h.d == 1) no = 'عيد الفطر';
  if (h.m == 12 && h.d == 10) no = 'عيد الأضحى';
  if (h.m == 12 && h.d >= 11 && h.d <= 13) no = 'من أيام التشريق';
  if (h.m == 9) r.add('رمضان');
  if (h.m == 12 && h.d == 9) r.add('يوم عرفة');
  if (h.m == 12 && h.d <= 8) r.add('من عشر ذي الحجة');
  if (h.m == 1 && h.d == 10) r.add('يوم عاشوراء');
  if (h.m == 1 && h.d == 9) r.add('تاسوعاء');
  if (h.m != 9 && h.d >= 13 && h.d <= 15) r.add('من الأيام البيض');
  if (h.m == 10 && h.d >= 2) r.add('من ست شوال');
  if (date.weekday == DateTime.monday) r.add('الاثنين');
  if (date.weekday == DateTime.thursday) r.add('الخميس');
  return FastDay(date, h, no != null ? const [] : r, no);
}

String _key(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
const _weekdays = ['الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت', 'الأحد'];
const _gMonths = ['يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو', 'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر'];

/// «صيام التطوع»: the next sunnah fasts with their dates, a calendar to mark the days fasted,
/// the reminder switch, and a guide (kinds of voluntary fasts, days not to fast, rulings, manners).
class FastingScreen extends StatefulWidget {
  const FastingScreen({super.key});
  @override
  State<FastingScreen> createState() => _FastingScreenState();
}

class _FastingScreenState extends State<FastingScreen> {
  Map? guide;
  int offset = 0;
  Set<String> log = {};
  NotifySettings? notify;
  String tab = 'next';
  DateTime month = DateTime(DateTime.now().year, DateTime.now().month);

  @override
  void initState() {
    super.initState();
    Future.wait([Repo.load('fasting'), Prayer.hijriOffset(), Store.get<List>('fastLog', []), NotifySettings.load()]).then((v) {
      if (!mounted) return;
      setState(() {
        guide = v[0] as Map;
        offset = v[1] as int;
        log = {for (final x in v[2] as List) x.toString()};
        notify = v[3] as NotifySettings;
      });
    });
  }

  Future<void> _toggle(DateTime d) async {
    final k = _key(d);
    setState(() => log.contains(k) ? log.remove(k) : log.add(k));
    await Store.set('fastLog', log.toList()..sort());
  }

  @override
  Widget build(BuildContext context) {
    final g = guide;
    if (g == null) return const LoadingPage();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final thisMonth = log.where((k) => k.startsWith(_key(today).substring(0, 7))).length;
    final thisYear = log.where((k) => k.startsWith('${today.year}-')).length;
    final th = hijriToday(offset);
    final monthNote = th.m == 1
        ? 'نحن في شهر الله المحرم: «أَفْضَلُ الصِّيَامِ بَعْدَ رَمَضَانَ شَهْرُ اللَّهِ الْمُحَرَّمُ» رواه مسلم'
        : th.m == 8
            ? 'نحن في شعبان: كان النبي ﷺ يُكثر فيه من الصيام (متفق عليه)'
            : null;
    return AppPage(title: 'صيام التطوع', children: [
      HeroBanner(
        kicker: '${toAr(th.d)} ${hijriMonths[th.m - 1]} ${toAr(th.y)} هـ',
        title: 'صيام التطوع',
        subtitle: (g['intro'] ?? '').toString(),
        icon: Icons.nights_stay_rounded,
        colors: G.night,
        stats: [(thisMonth, 'يومًا هذا الشهر'), (thisYear, 'يومًا هذا العام')],
      ),
      if (monthNote != null)
        Container(
          padding: const EdgeInsets.all(S.md),
          decoration: BoxDecoration(color: C.goldSoft, borderRadius: BorderRadius.circular(R.md)),
          child: Text(monthNote, style: const TextStyle(fontSize: 13.5, height: 1.7)),
        ),
      ChipBar<String>(
        items: const [('next', 'الأيام القادمة'), ('log', 'سجل صيامي'), ('kinds', 'أنواعه وفضله'), ('rules', 'أحكام وآداب')],
        value: tab,
        onChanged: (v) => setState(() => tab = v),
      ),
      ...switch (tab) {
        'log' => _logTab(today),
        'kinds' => _kinds(g),
        'rules' => _rules(g),
        _ => _next(today),
      },
    ]);
  }

  List<Widget> _next(DateTime today) {
    final days = <FastDay>[];
    for (var i = 0; i < 70 && days.length < 14; i++) {
      final f = fastDayOf(today.add(Duration(days: i)), offset);
      if (f.reasons.isNotEmpty || f.forbidden != null) days.add(f);
    }
    final n = notify;
    return [
      if (n != null)
        AppCard(
          padding: const EdgeInsets.symmetric(horizontal: S.lg, vertical: S.md),
          child: SwitchRow(
            label: 'ذكّرني ليلة الصيام',
            sub: 'الساعة ٩:٣٠ مساءً قبل الاثنين والخميس والأيام البيض وعرفة وعاشوراء',
            value: n.fasting,
            onChanged: (v) async {
              setState(() => n.fasting = v);
              await n.save();
              await Notify.sync();
            },
          ),
        ),
      for (final f in days) _dayRow(f, today),
    ];
  }

  Widget _dayRow(FastDay f, DateTime today) {
    final diff = f.date.difference(today).inDays;
    final when = diff == 0 ? 'اليوم' : diff == 1 ? 'غدًا' : 'بعد ${toAr(diff)} أيام';
    final done = log.contains(_key(f.date));
    final no = f.forbidden != null;
    return AppCard(
      padding: const EdgeInsets.all(S.md),
      color: done ? C.doneTint : null,
      onTap: no || diff > 0 ? null : () => _toggle(f.date),
      child: Row(children: [
        Container(
          width: 54,
          padding: const EdgeInsets.symmetric(vertical: 6),
          decoration: BoxDecoration(color: no ? C.roseSoft : C.primarySoft, borderRadius: BorderRadius.circular(R.sm)),
          child: Column(children: [
            Text(toAr(f.date.day), style: TextStyle(fontWeight: FontWeight.w800, fontSize: 20, height: 1.2, color: no ? C.rose : C.primary)),
            Text(_gMonths[f.date.month - 1], style: TextStyle(fontSize: 11, color: no ? C.rose : C.primary)),
          ]),
        ),
        const SizedBox(width: S.md),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(no ? 'لا يُصام: ${f.forbidden}' : f.reasons.join(' · '), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15, color: no ? C.rose : C.text)),
            Text('${_weekdays[f.date.weekday - 1]} ${toAr(f.h.d)} ${hijriMonths[f.h.m - 1]} · $when', style: mutedStyle),
          ]),
        ),
        if (done) Icon(Icons.check_circle_rounded, color: C.primary) else if (diff == 0 && !no) Text('صمتُ؟', style: TextStyle(color: C.primary, fontWeight: FontWeight.w700)),
      ]),
    );
  }

  List<Widget> _logTab(DateTime today) {
    final first = DateTime(month.year, month.month);
    final days = DateTime(month.year, month.month + 1, 0).day;
    final lead = (first.weekday + 1) % 7; // weeks start on Saturday
    final n = log.where((k) => k.startsWith(_key(first).substring(0, 7))).length;
    return [
      AppCard(
        padding: const EdgeInsets.all(S.md),
        child: Column(children: [
          Row(children: [
            IconButton(onPressed: () => setState(() => month = DateTime(month.year, month.month - 1)), icon: const Icon(Icons.chevron_left_rounded)),
            Expanded(
              child: Column(children: [
                Text('${_gMonths[month.month - 1]} ${toAr(month.year)}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                Text('صُمتَ ${toAr(n)} ${n == 1 ? 'يومًا' : 'أيام'}', style: mutedStyle),
              ]),
            ),
            IconButton(onPressed: () => setState(() => month = DateTime(month.year, month.month + 1)), icon: const Icon(Icons.chevron_right_rounded)),
          ]),
          const SizedBox(height: S.sm),
          Row(children: [
            for (final w in const ['سبت', 'أحد', 'اثنين', 'ثلاثاء', 'أربعاء', 'خميس', 'جمعة'])
              Expanded(child: FittedBox(fit: BoxFit.scaleDown, child: Text(w, maxLines: 1, textAlign: TextAlign.center, style: mutedStyle.copyWith(fontSize: 11)))),
          ]),
          const SizedBox(height: 4),
          GridView.count(
            crossAxisCount: 7,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 4,
            crossAxisSpacing: 4,
            childAspectRatio: 0.82,
            children: [
              for (var i = 0; i < lead; i++) const SizedBox(),
              for (var d = 1; d <= days; d++) _cell(DateTime(month.year, month.month, d), today),
            ],
          ),
          const SizedBox(height: S.sm),
          Wrap(spacing: S.md, runSpacing: 4, alignment: WrapAlignment.center, children: [
            _legend(C.primary, 'صُمتُه'),
            _legend(C.gold, 'يُستحب صيامه'),
            _legend(C.rose, 'لا يُصام'),
          ]),
        ]),
      ),
      Text('اضغط على أي يوم مضى لتسجّل أنك صمته أو لتلغي التسجيل. يُحفظ على هاتفك فقط.', style: mutedStyle, textAlign: TextAlign.center),
    ];
  }

  Widget _legend(Color c, String t) => Row(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 10, height: 10, decoration: BoxDecoration(color: c, shape: BoxShape.circle)),
        const SizedBox(width: 4),
        Text(t, style: mutedStyle.copyWith(fontSize: 12)),
      ]);

  Widget _cell(DateTime d, DateTime today) {
    final f = fastDayOf(d, offset);
    final done = log.contains(_key(d));
    final future = d.isAfter(today);
    final isToday = d == today;
    final no = f.forbidden != null;
    return GestureDetector(
      onTap: future || no ? null : () => _toggle(d),
      child: Container(
        decoration: BoxDecoration(
          color: done ? C.primary : (no ? C.roseSoft : C.bg),
          borderRadius: BorderRadius.circular(10),
          border: isToday ? Border.all(color: C.gold, width: 2) : null,
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Text(toAr(d.day), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: done ? Colors.white : (future ? C.muted : C.text))),
          Text(toAr(f.h.d), style: TextStyle(fontSize: 10, color: done ? Colors.white70 : C.muted)),
          Container(
            width: 5,
            height: 5,
            margin: const EdgeInsets.only(top: 2),
            decoration: BoxDecoration(shape: BoxShape.circle, color: no ? C.rose : (f.reasons.where((r) => r != 'رمضان').isNotEmpty ? (done ? Colors.white : C.gold) : Colors.transparent)),
          ),
          ]),
        ),
      ),
    );
  }

  List<Widget> _kinds(Map g) => [
        for (final t in (g['types'] as List? ?? const []).cast<Map>())
          AppCard(
            padding: const EdgeInsets.all(S.md),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                IconCircle(Icons.nights_stay_rounded, size: 38, bg: C.goldSoft, color: C.gold),
                const SizedBox(width: S.sm),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(t['title'] ?? '', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: C.primary)),
                    if ((t['when'] ?? '').toString().isNotEmpty) Text(t['when'], style: TextStyle(color: C.gold, fontWeight: FontWeight.w700, fontSize: 12.5)),
                  ]),
                ),
              ]),
              if ((t['virtue'] ?? '').toString().isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text(t['virtue'], style: bodyStyle.copyWith(fontSize: 14.5))),
              for (final h in (t['hadith'] as List? ?? const []).cast<Map>())
                Container(
                  margin: const EdgeInsets.only(top: S.sm),
                  padding: const EdgeInsets.all(S.md),
                  decoration: BoxDecoration(color: C.paper, borderRadius: BorderRadius.circular(R.md), border: Border.all(color: C.border)),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Text(h['text'] ?? '', style: serifStyle.copyWith(fontSize: 18)),
                    Text(h['source'] ?? '', style: mutedStyle.copyWith(fontSize: 12)),
                  ]),
                ),
              if ((t['note'] ?? '').toString().isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text('💡 ${t['note']}', style: mutedStyle)),
            ]),
          ),
      ];

  List<Widget> _rules(Map g) {
    Widget block(String title, IconData icon, Color tint, List<Widget> body) => AppCard(
          padding: const EdgeInsets.all(S.md),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [Icon(icon, color: tint, size: 22), const SizedBox(width: S.sm), Text(title, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: tint))]),
            ...body,
          ]),
        );
    Widget item(String title, String body, [String? source]) => Padding(
          padding: const EdgeInsets.only(top: S.sm),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5)),
            Text(body, style: const TextStyle(fontSize: 14, height: 1.7)),
            if (source != null && source.isNotEmpty) Text(source, style: mutedStyle.copyWith(fontSize: 12)),
          ]),
        );
    Widget bullet(String t) => Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(padding: const EdgeInsets.only(top: 8), child: Icon(Icons.circle, size: 6, color: C.gold)),
            const SizedBox(width: S.sm),
            Expanded(child: Text(t, style: const TextStyle(fontSize: 14, height: 1.7))),
          ]),
        );
    return [
      block('أيام لا تُصام', Icons.block_rounded, C.rose, [
        for (final f in (g['forbidden'] as List? ?? const []).cast<Map>()) item(f['title'] ?? '', f['body'] ?? '', f['source']),
      ]),
      block('أحكام صيام التطوع', Icons.gavel_rounded, C.primary, [
        for (final r in (g['rules'] as List? ?? const []).cast<Map>()) item(r['title'] ?? '', r['body'] ?? ''),
      ]),
      block('من آداب الصيام', Icons.spa_rounded, C.gold, [for (final a in (g['adab'] as List? ?? const [])) bullet(a.toString())]),
      for (final d in (g['duas'] as List? ?? const []).cast<Map>())
        AppCard(
          padding: const EdgeInsets.all(S.md),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text((d['title'] ?? 'دعاء الإفطار').toString(), style: TextStyle(color: C.gold, fontWeight: FontWeight.w700, fontSize: 13)),
            const SizedBox(height: 4),
            Text(d['text'] ?? '', textAlign: TextAlign.center, style: serifStyle.copyWith(fontSize: 20)),
            Text(d['source'] ?? '', textAlign: TextAlign.center, style: mutedStyle.copyWith(fontSize: 12)),
          ]),
        ),
    ];
  }
}
