import 'dart:async';
import 'package:material_ui/material_ui.dart';
import '../data/repo.dart';
import '../routes.dart';
import '../services/prayer.dart';
import '../services/quran_tools.dart';
import '../services/seasons.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../widgets/share_card.dart';
import '../widgets/live_countdown.dart';
import '../widgets/ui.dart';
import 'plans.dart';

String _when(SeasonStatus s) => s.active
    ? (s.length > 1 ? 'اليوم ${toAr(s.day)} من ${toAr(s.length)}' : 'اليوم')
    : 'بعد ${arCount(s.startsIn, daysN)}، ${toAr(s.start.day)} ${gregMonths[s.start.month - 1]}';

const _seasonIcon = {
  'ramadan': Icons.nightlight_round,
  'last10': Icons.star_rounded,
  'eidFitr': Icons.celebration_rounded,
  'eidAdha': Icons.celebration_rounded,
  'arafah': Icons.landscape_rounded,
  'dhulHijjah10': Icons.auto_awesome_rounded,
  'ashura': Icons.water_drop_rounded,
  'muharram': Icons.calendar_month_rounded,
  'shaban': Icons.eco_rounded,
  'rajab': Icons.shield_moon_rounded,
  'dhulQadah': Icons.shield_moon_rounded,
  'shawwal6': Icons.restaurant_rounded,
  'whiteDays': Icons.brightness_3_rounded,
  'mondayThursday': Icons.restaurant_menu_rounded,
  'friday': Icons.mosque_rounded,
};

/// «مواسم الطاعات»: what's on now and what's coming, worked out from the Hijri calendar.
class SeasonsScreen extends StatefulWidget {
  const SeasonsScreen({super.key});
  @override
  State<SeasonsScreen> createState() => _SeasonsScreenState();
}

class _SeasonsScreenState extends State<SeasonsScreen> {
  Map? content;
  int offset = 0;

  @override
  void initState() {
    super.initState();
    Future.wait([Repo.load('seasons'), Prayer.hijriOffset()]).then((v) => mounted ? setState(() => (content = (v[0] as Map)['SEASONS'], offset = v[1] as int)) : null);
  }

  @override
  Widget build(BuildContext context) {
    final c = content;
    if (c == null) return const LoadingPage();
    final all = allSeasons(offset);
    final now = all.where((s) => s.active).toList();
    final next = all.where((s) => !s.active && !recurringSeasons.contains(s.id)).toList()..sort((a, b) => a.startsIn.compareTo(b.startsIn));
    final weekly = all.where((s) => !s.active && recurringSeasons.contains(s.id)).toList();
    Widget card(SeasonStatus s, {bool big = false}) => AppCard(
          color: big ? C.primaryFill : C.card,
          onTap: () => go(context, SeasonScreen(id: s.id)),
          child: Row(children: [
            IconCircle(_seasonIcon[s.id] ?? Icons.event_rounded, bg: big ? Colors.white24 : C.goldSoft, color: big ? Colors.white : C.primary),
            const SizedBox(width: S.md),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(c[s.id]['title'], style: TextStyle(fontWeight: FontWeight.w700, fontSize: big ? 19 : 16, color: big ? Colors.white : C.text)),
                Text(big ? c[s.id]['subtitle'] : _when(s), style: TextStyle(fontSize: 12.5, color: big ? C.onPrimaryMuted : C.muted)),
              ]),
            ),
            if (!s.active) Column(children: [Text(toAr(s.startsIn), style: TextStyle(color: C.primary, fontWeight: FontWeight.w700, fontSize: 20)), Text('يومًا', style: mutedStyle)]),
          ]),
        );
    return AppPage(title: 'مواسم الطاعات', children: [
      const HeroBanner(kicker: 'أوّلًا بأوّل', title: 'مواسم الطاعات', subtitle: 'رمضان والعشر وعرفة وعاشوراء — كلٌّ في وقته بأعماله وأدعيته', icon: Icons.nightlight_round, colors: G.night),
      AppCard(
        onTap: () => go(context, const PlansScreen()),
        child: Row(children: [
          IconCircle(Icons.checklist_rounded, bg: C.goldSoft, color: C.gold),
          SizedBox(width: S.md),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('خطط العبادة الجاهزة', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
              Text('الاستعداد لرمضان، ورمضان يومًا بيوم، والعشر، والأشهر الحرم', style: mutedStyle),
            ]),
          ),
          Icon(Icons.chevron_right_rounded, color: C.muted),
        ]),
      ),
      AppCard(
        color: C.paper,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('الأشهر الحرم', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16, color: C.primary)),
          const SizedBox(height: 4),
          const Text('﴿مِنْهَا أَرْبَعَةٌ حُرُمٌ ۚ ذَٰلِكَ الدِّينُ الْقَيِّمُ ۚ فَلَا تَظْلِمُوا فِيهِنَّ أَنفُسَكُمْ﴾', textAlign: TextAlign.center, style: TextStyle(fontFamily: F.quran, fontSize: 18, height: 1.9)),
          const SizedBox(height: S.sm),
          Wrap(alignment: WrapAlignment.center, spacing: S.sm, runSpacing: S.sm, children: [
            for (final (id, label) in const [('rajab', 'رجب'), ('dhulQadah', 'ذو القعدة'), ('dhulHijjah10', 'ذو الحجة'), ('muharram', 'المحرم')])
              ActionChip(label: Text(label, style: TextStyle(fontWeight: FontWeight.w700, color: C.primary)), backgroundColor: C.card, onPressed: () => go(context, SeasonScreen(id: id))),
          ]),
        ]),
      ),
      if (now.isNotEmpty) ...[const SectionTitle('الآن'), for (final s in now) card(s, big: true)],
      const SectionTitle('قادم'),
      for (final s in next) card(s),
      const SectionTitle('سنن متكررة'),
      for (final s in weekly) card(s),
      AppButton('التقويم الهجري', outline: true, icon: Icons.calendar_month_rounded, onPressed: () => go(context, const CalendarScreen())),
    ]);
  }
}

/// One season: intro, virtue, acts to tick (daily ones every day), duas, notes, days done.
class SeasonScreen extends StatefulWidget {
  final String id;
  const SeasonScreen({super.key, required this.id});
  @override
  State<SeasonScreen> createState() => _SeasonScreenState();
}

class _SeasonScreenState extends State<SeasonScreen> {
  Map? s;
  Map<String, List<String>> log = {};
  int offset = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final c = (await Repo.load('seasons'))['SEASONS'][widget.id];
    final l = await loadSeasonLog();
    final o = await Prayer.hijriOffset();
    if (mounted) setState(() => (s = c, log = l, offset = o));
  }

  @override
  Widget build(BuildContext context) {
    final c = s;
    if (c == null) return const LoadingPage();
    final st = seasonStatus(widget.id, offset);
    final done = doneOn(log, widget.id);
    final acts = (c['acts'] as List?) ?? [];
    final duas = (c['duas'] as List?) ?? [];
    final notes = (c['notes'] as List?) ?? [];
    return AppPage(title: c['title'], children: [
      HeroBanner(kicker: _when(st), title: c['title'], subtitle: c['subtitle'], icon: _seasonIcon[widget.id], colors: st.active ? G.primary : G.night),
      Text(c['intro'], style: bodyStyle),
      if (c['virtue'] != null) _quote(c['virtue']['text'], c['virtue']['source']),
      if (st.active && st.length > 1) ...[
        const SectionTitle('أيامك في هذا الموسم'),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final (i, d) in seasonDays(log, widget.id, st.start, st.length).indexed)
            Container(
              width: 34,
              height: 34,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: d.done > 0 ? C.primaryFill : (i + 1 == st.day ? C.goldSoft : C.card), borderRadius: BorderRadius.circular(10), boxShadow: cardShadow),
              child: Text(toAr(i + 1), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12, color: d.done > 0 ? Colors.white : C.text)),
            ),
        ]),
      ],
      const SectionTitle('الأعمال'),
      for (final a in acts)
        AppCard(
          onTap: st.active
              ? () async {
                  final l = await toggleSeasonAct(widget.id, a['id']);
                  setState(() => log = l);
                }
              : null,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              if (st.active) Icon(done.contains(a['id']) ? Icons.check_circle_rounded : Icons.radio_button_unchecked, color: done.contains(a['id']) ? C.primary : C.muted),
              if (st.active) const SizedBox(width: S.sm),
              Expanded(child: Text(a['title'], style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16))),
              if (a['daily'] == true) Text('يوميًا', style: mutedStyle.copyWith(color: C.gold)),
            ]),
            const SizedBox(height: 4),
            Text(a['detail'], style: mutedStyle.copyWith(fontSize: 14)),
            if (a['evidence'] != null) Padding(padding: const EdgeInsets.only(top: 6), child: _quote(a['evidence']['text'], a['evidence']['source'], small: true)),
            if (a['href'] != null && routeFor(a['href']) != null)
              Align(alignment: AlignmentDirectional.centerEnd, child: TextButton(onPressed: () => go(context, routeFor(a['href'])!), child: const Text('افتح ←'))),
          ]),
        ),
      if (duas.isNotEmpty) ...[
        const SectionTitle('أدعية'),
        for (final d in duas)
          AppCard(
            color: C.paper,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(d['title'], style: TextStyle(color: C.gold, fontWeight: FontWeight.w700)),
              Text(d['text'], style: serifStyle.copyWith(fontSize: 20)),
              Row(children: [Expanded(child: Text(d['source'], style: mutedStyle)), ShareCardButton(ShareContent(label: d['title'], text: d['text'], source: d['source']))]),
            ]),
          ),
      ],
      if (notes.isNotEmpty) AppCard(color: C.goldSoft, child: Text(notes.map((n) => '• $n').join('\n'), style: const TextStyle(fontSize: 13.5, height: 1.8))),
    ]);
  }
}

Widget _quote(String text, String source, {bool small = false}) => Container(
      padding: EdgeInsets.all(small ? S.md : S.lg),
      decoration: BoxDecoration(color: C.paper, borderRadius: BorderRadius.circular(R.md), border: BorderDirectional(start: BorderSide(color: C.gold, width: 4))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(text, style: serifStyle.copyWith(fontSize: small ? 17 : 20)),
        Text(source, style: mutedStyle.copyWith(color: C.gold)),
      ]),
    );

/// Month grid with Hijri and Gregorian dates, white days and occasions, plus what's coming.
class CalendarScreen extends StatefulWidget {
  const CalendarScreen({super.key});
  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  DateTime month = DateTime(DateTime.now().year, DateTime.now().month);
  List occasions = [];
  int offset = 0;

  @override
  void initState() {
    super.initState();
    Future.wait([Repo.load('hijri'), Prayer.hijriOffset()]).then((v) => mounted ? setState(() => (occasions = (v[0] as Map)['OCCASIONS'], offset = v[1] as int)) : null);
  }

  Map? _occasion(int hm, int hd) => occasions.where((o) => o['hm'] == hm && o['hd'] == hd).firstOrNull;

  @override
  Widget build(BuildContext context) {
    final today = DateTime.now();
    final th = hijriToday(offset);
    final first = month;
    final days = DateTime(month.year, month.month + 1, 0).day;
    final lead = first.weekday % 7; // Sunday first, like the RN calendar
    final h1 = hijriOf(first.add(Duration(days: offset)));
    final hLast = hijriOf(DateTime(month.year, month.month, days).add(Duration(days: offset)));
    // Upcoming occasions within a year.
    final upcoming = <(Map, DateTime)>[];
    for (final o in occasions) {
      var g = gregorianOf(o['hd'], o['hm'], th.y, offset);
      if (g.isBefore(DateTime(today.year, today.month, today.day))) g = gregorianOf(o['hd'], o['hm'], th.y + 1, offset);
      upcoming.add((o, g));
    }
    upcoming.sort((a, b) => a.$2.compareTo(b.$2));
    return AppPage(title: 'التقويم الهجري', children: [
      HeroBanner(
        kicker: 'اليوم',
        title: '${toAr(th.d)} ${hijriMonths[th.m - 1]} ${toAr(th.y)} هـ',
        subtitle: '${toAr(today.day)} ${gregMonths[today.month - 1]} ${toAr(today.year)} م',
      ),
      Row(children: [
        IconButton(onPressed: () => setState(() => month = DateTime(month.year, month.month - 1)), icon: Icon(Icons.chevron_left_rounded, color: C.primary)),
        Expanded(
          child: Column(children: [
            Text('${gregMonths[month.month - 1]} ${toAr(month.year)}', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 18, color: C.primary)),
            Text('${hijriMonths[h1.m - 1]}${h1.m != hLast.m ? ' – ${hijriMonths[hLast.m - 1]}' : ''} ${toAr(hLast.y)}', style: mutedStyle),
          ]),
        ),
        IconButton(onPressed: () => setState(() => month = DateTime(month.year, month.month + 1)), icon: Icon(Icons.chevron_right_rounded, color: C.primary)),
      ]),
      AppCard(
        padding: const EdgeInsets.all(S.sm),
        child: Column(children: [
          Row(children: [for (final w in weekdays) Expanded(child: Text(w, textAlign: TextAlign.center, style: mutedStyle.copyWith(fontSize: 11)))]),
          const SizedBox(height: 4),
          for (var row = 0; row * 7 < lead + days; row++)
            Row(children: [
              for (var col = 0; col < 7; col++)
                Expanded(
                  child: Builder(builder: (_) {
                    final n = row * 7 + col - lead + 1;
                    if (n < 1 || n > days) return const SizedBox(height: 50);
                    final d = DateTime(month.year, month.month, n);
                    final h = hijriOf(d.add(Duration(days: offset)));
                    final isToday = dateKey(d) == dateKey(today);
                    final occ = _occasion(h.m, h.d);
                    final white = [13, 14, 15].contains(h.d) && !(h.m == 12 && h.d == 13);
                    return Container(
                      height: 50,
                      margin: const EdgeInsets.all(1.5),
                      decoration: BoxDecoration(color: isToday ? C.primaryFill : null, borderRadius: BorderRadius.circular(10)),
                      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                        Text(toAr(n), style: TextStyle(fontWeight: FontWeight.w700, color: isToday ? Colors.white : C.text)),
                        Text(toAr(h.d), style: TextStyle(fontSize: 10.5, color: isToday ? C.goldLight : C.gold)),
                        if (occ != null || white) Icon(Icons.circle, size: 5, color: occ != null ? C.rose : C.gold),
                      ]),
                    );
                  }),
                ),
            ]),
          const SizedBox(height: 4),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(Icons.circle, size: 7, color: C.rose),
            Text(' مناسبة   ', style: mutedStyle),
            Icon(Icons.circle, size: 7, color: C.gold),
            Text(' الأيام البيض', style: mutedStyle),
          ]),
        ]),
      ),
      const SectionTitle('المناسبات القادمة'),
      for (final (o, g) in upcoming)
        AppCard(
          child: Row(children: [
            IconCircle(iconFor(o['icon']), bg: C.goldSoft),
            const SizedBox(width: S.md),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(o['name'], style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                Text('${toAr(g.day)} ${gregMonths[g.month - 1]} ${toAr(g.year)}', style: mutedStyle),
                if (o['note'] != null) Text(o['note'], style: mutedStyle.copyWith(fontSize: 12)),
              ]),
            ),
            Column(children: [
              Text(toAr(daysBetween(today, g)), style: TextStyle(color: C.primary, fontWeight: FontWeight.w700, fontSize: 22)),
              Text('يومًا', style: mutedStyle),
            ]),
          ]),
        ),
    ]);
  }
}

/// Ramadan: countdown before it, the day's acts and progress during it, Laylat al-Qadr in the last ten.
class RamadanScreen extends StatefulWidget {
  const RamadanScreen({super.key});
  @override
  State<RamadanScreen> createState() => _RamadanScreenState();
}

class _RamadanScreenState extends State<RamadanScreen> {
  Map? seasons;
  Map<String, List<String>> log = {};
  int offset = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final c = (await Repo.load('seasons'))['SEASONS'];
    final l = await loadSeasonLog();
    final o = await Prayer.hijriOffset();
    if (mounted) setState(() => (seasons = c, log = l, offset = o));
  }

  @override
  Widget build(BuildContext context) {
    final c = seasons;
    if (c == null) return const LoadingPage();
    final info = ramadanInfo(offset);
    final ram = c['ramadan'];
    final last10 = info.during && info.day >= 20;
    final dailyRam = (ram['acts'] as List).where((a) => a['daily'] == true).toList();
    final done = doneOn(log, 'ramadan');
    Widget box(int v, String l) => Expanded(
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 3),
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(12)),
            child: Column(children: [Text(toAr(v), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 22)), Text(l, style: const TextStyle(color: C.onPrimaryMuted, fontSize: 11))]),
          ),
        );
    return AppPage(title: 'رمضان', children: [
      if (info.during)
        HeroBanner(colors: G.night, icon: Icons.nightlight_round, kicker: 'رمضان ${toAr(info.hijriYear)} هـ', title: 'اليوم ${toAr(info.day)} من رمضان', subtitle: 'رمضان كريم — تقبّل الله صيامكم وقيامكم')
      else
        HeroBanner(
          colors: G.night,
          icon: Icons.nightlight_round,
          kicker: 'العدّ التنازلي',
          title: info.eid ? 'عيد مبارك 🎉' : 'اقترب رمضان',
          subtitle: 'يبدأ تقريبًا ${weekdays[info.start.weekday % 7]} ${toAr(info.start.day)} ${gregMonths[info.start.month - 1]} — حسب تقويم أم القرى، وقد يختلف يومًا حسب بلدك',
          // Only the four boxes tick each second, not the whole page.
          child: info.start.isBefore(DateTime.now())
              ? null
              : Ticking(builder: (_) {
                  final left = info.start.difference(DateTime.now());
                  return Row(children: [box(left.inDays, 'يوم'), box(left.inHours % 24, 'ساعة'), box(left.inMinutes % 60, 'دقيقة'), box(left.inSeconds % 60, 'ثانية')]);
                }),
        ),
      if (info.during) ...[
        RamadanKhatmaCard(day: info.day),
        const SectionTitle('يومك في رمضان'),
        for (final a in dailyRam)
          AppCard(
            onTap: () async {
              final l = await toggleSeasonAct('ramadan', a['id']);
              setState(() => log = l);
            },
            child: Row(children: [
              Icon(done.contains(a['id']) ? Icons.check_circle_rounded : Icons.radio_button_unchecked, color: done.contains(a['id']) ? C.primary : C.muted),
              const SizedBox(width: S.sm),
              Expanded(child: Text(a['title'], style: const TextStyle(fontWeight: FontWeight.w700))),
            ]),
          ),
        const SectionTitle('رحلتك في رمضان'),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final (i, d) in seasonDays(log, 'ramadan', info.start, 30).indexed)
            Container(
              width: 34,
              height: 34,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: d.done > 0 ? C.primaryFill : (i + 1 == info.day ? C.goldSoft : C.card), borderRadius: BorderRadius.circular(10), boxShadow: cardShadow),
              child: Text(toAr(i + 1), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: d.done > 0 ? Colors.white : C.text)),
            ),
        ]),
        if (last10)
          HeroBanner(
            colors: G.gold,
            title: 'تحرَّ ليلة القدر',
            subtitle: 'في الليالي الوترية من العشر الأواخر — الليلة القادمة هي ليلة ${toAr(info.day + 1)}',
            child: Wrap(spacing: 6, runSpacing: 6, children: [
              for (final n in [21, 23, 25, 27, 29])
                Chip(label: Text(toAr(n)), backgroundColor: info.day + 1 == n ? Colors.white : Colors.white24, labelStyle: TextStyle(color: info.day + 1 == n ? C.primaryDark : Colors.white, fontWeight: FontWeight.w700)),
            ]),
          ),
      ] else ...[
        const SectionTitle('استعد لرمضان'),
        const RamadanKhatmaCard(day: 0),
        for (final a in c['shaban']['acts'] as List)
          AppCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(a['title'], style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
              Text(a['detail'], style: mutedStyle),
            ]),
          ),
      ],
      Text(ram['intro'], style: bodyStyle),
      if (ram['virtue'] != null) _quote(ram['virtue']['text'], ram['virtue']['source']),
      AppButton('خطط رمضان الجاهزة: الاستعداد، واليومية، والعشر', color: C.gold, icon: Icons.checklist_rounded, onPressed: () => go(context, const PlansScreen())),
      AppButton('كل مواسم الطاعات', outline: true, icon: Icons.calendar_month_rounded, onPressed: () => go(context, const SeasonsScreen())),
    ]);
  }
}

/// The khatma on the Ramadan page (where the App Store's «ختمة رمضان» event opens the app): the one being read with
/// today's pages, or a new one. [day] of Ramadan, 0 before it. Started in Ramadan, it is planned to end with the month.
class RamadanKhatmaCard extends StatefulWidget {
  final int day;
  const RamadanKhatmaCard({super.key, required this.day});
  @override
  State<RamadanKhatmaCard> createState() => _RamadanKhatmaCardState();
}

class _RamadanKhatmaCardState extends State<RamadanKhatmaCard> {
  Map<String, dynamic>? k;
  bool loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final v = await QuranTools.khatma();
    if (mounted) setState(() => (k = v, loaded = true));
  }

  Future<void> _open({int? start}) async {
    if (start != null) await QuranTools.startKhatma(start);
    if (!mounted) return;
    await go(context, routeFor('/khatma')!);
    _load();
  }

  @override
  Widget build(BuildContext context) {
    if (!loaded) return const SizedBox.shrink();
    final kk = k;
    if (kk != null && kk['ended'] != true && (kk['readTo'] as num) < pageCount) {
      final p = QuranTools.todayPlan(kk);
      return _card('ختمتك', p.done ? '✓ أتممت ورد اليوم — بارك الله فيك' : 'وِرد اليوم: صفحة ${toAr(p.from)} – ${toAr(p.to)}', 'تابع', _open);
    }
    if (widget.day == 0) return _card('خطة ختمة في رمضان', 'نحو ${toAr(21)} صفحة يوميًا تختم القرآن في ثلاثين يومًا', 'ابدأ', _open);
    final days = ramadanKhatmaDays(widget.day);
    if (days == null) return const SizedBox.shrink();
    return _card('ختمة رمضان', 'نحو ${arCount((pageCount / days).ceil(), pagesN)} يوميًا لتختم قبل العيد بإذن الله', 'ابدأ', () => _open(start: days));
  }

  Widget _card(String title, String sub, String action, VoidCallback onTap) => AppCard(
        onTap: onTap,
        child: Row(children: [
          const IconCircle(Icons.menu_book_rounded),
          const SizedBox(width: S.md),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
              Text(sub, style: mutedStyle),
            ]),
          ),
          Text(action, style: TextStyle(color: C.primary, fontWeight: FontWeight.w700)),
        ]),
      );
}
