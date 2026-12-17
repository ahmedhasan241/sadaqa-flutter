import 'dart:math' as math;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../routes.dart';
import '../services/notify.dart';
import '../services/prayer.dart';
import '../services/tracker.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../widgets/motion.dart';
import '../widgets/ui.dart';
import '../util/days.dart';

/// «متابعة العبادات»: today's five prayers as a timeline (tap: prayed → in congregation → clear),
/// the last week, a month calendar coloured by how many prayers each day has, badges earned from the
/// whole log (streaks, congregation, Fajr…), and the day's good deeds.
class TrackerScreen extends StatefulWidget {
  const TrackerScreen({super.key});
  @override
  State<TrackerScreen> createState() => _TrackerScreenState();
}

/// Short weekday letters, indexed by DateTime.weekday % 7 (Sunday = 0).
const _dayLetters = ['ح', 'ن', 'ث', 'ر', 'خ', 'ج', 'س'];

class _Stats {
  final int total, jamaah, fajr, fullDays, best;
  const _Stats(this.total, this.jamaah, this.fajr, this.fullDays, this.best);
}

/// (id, title, icon, colour, how to earn it, progress (have, need))
typedef _Badge = (String, String, IconData, Color, String, int Function(_Stats), int);

final _badges = <_Badge>[
  ('first', 'أول خطوة', Icons.flag_rounded, const Color(0xFF3FA37A), 'سجّل أول صلاة لك', (s) => s.total, 1),
  ('full', 'يوم كامل', Icons.wb_sunny_rounded, const Color(0xFFB9821F), 'صلِّ الصلوات الخمس في يوم واحد', (s) => s.fullDays, 1),
  ('s3', 'ثلاثة أيام', Icons.local_fire_department_rounded, const Color(0xFFC26A24), 'ثلاثة أيام متتالية بالصلوات الخمس', (s) => s.best, 3),
  ('s7', 'أسبوع كامل', Icons.whatshot_rounded, const Color(0xFFD9692E), 'سبعة أيام متتالية بالصلوات الخمس', (s) => s.best, 7),
  ('j10', 'صديق المسجد', Icons.groups_rounded, const Color(0xFF3A86A8), 'عشر صلوات في جماعة', (s) => s.jamaah, 10),
  ('f30', 'حارس الفجر', Icons.wb_twilight_rounded, const Color(0xFF6F8FD8), 'سجّل صلاة الفجر ثلاثين مرة', (s) => s.fajr, 30),
  ('p100', 'مئة صلاة', Icons.military_tech_rounded, const Color(0xFF8E6BC4), 'سجّل مئة صلاة', (s) => s.total, 100),
  ('s30', 'شهر كامل', Icons.emoji_events_rounded, const Color(0xFFB58A12), 'ثلاثون يومًا متتالية بالصلوات الخمس', (s) => s.best, 30),
  ('d40', 'أربعون يومًا', Icons.star_rounded, const Color(0xFFD45D79), 'أربعون يومًا كاملة بالصلوات الخمس', (s) => s.fullDays, 40),
  ('j100', 'قلبه معلّق بالمساجد', Icons.mosque_rounded, const Color(0xFF237A57), 'مئة صلاة في جماعة — «ورجل قلبه معلّق في المساجد» (متفق عليه)', (s) => s.jamaah, 100),
  ('p500', 'خمسمئة صلاة', Icons.workspace_premium_rounded, const Color(0xFF4F9D9A), 'سجّل خمسمئة صلاة', (s) => s.total, 500),
  ('p1000', 'ألف صلاة', Icons.diamond_rounded, const Color(0xFF5468C4), 'سجّل ألف صلاة', (s) => s.total, 1000),
];

class _TrackerScreenState extends State<TrackerScreen> {
  DateTime day = DateTime.now();
  late DateTime month = DateTime(DateTime.now().year, DateTime.now().month);
  Map<String, dynamic> rec = {'prayers': {}, 'habits': {}};
  Map<String, dynamic> all = {};
  Map<String, DateTime> times = {};
  int streak = 0, burst = 0;
  _Stats stats = const _Stats(0, 0, 0, 0, 0);

  @override
  void initState() {
    super.initState();
    _load();
    Prayer.days(1).then((d) => mounted && d.isNotEmpty ? setState(() => times = d.first.t) : null).catchError((_) => null);
  }

  int _count(String k) => ((all[k]?['prayers'] as Map?)?.values.where((v) => (v as num) > 0).length) ?? 0;

  _Stats _stats(Map<String, dynamic> a) {
    var total = 0, jamaah = 0, fajr = 0, full = 0, best = 0, run = 0;
    DateTime? prev;
    final keys = a.keys.toList()..sort();
    for (final k in keys) {
      final p = (a[k]?['prayers'] as Map?) ?? const {};
      final n = p.values.where((v) => (v as num) > 0).length;
      total += n;
      jamaah += p.values.where((v) => v == 2).length;
      if (((p['Fajr'] ?? 0) as num) > 0) fajr++;
      if (n >= 5) {
        full++;
        final d = DateTime.tryParse(k);
        run = (d != null && prev != null && daysBetween(prev, d) == 1) ? run + 1 : 1;
        prev = d;
        best = math.max(best, run);
      } else {
        run = 0;
        prev = null;
      }
    }
    return _Stats(total, jamaah, fajr, full, best);
  }

  Future<void> _load() async {
    final r = await Tracker.day(dateKey(day));
    final a = await Tracker.all();
    final s = await Tracker.prayerStreak();
    if (mounted) setState(() => (rec = r, all = a, streak = s, stats = _stats(a)));
  }

  Future<void> _cycle(String k) async {
    final cur = ((rec['prayers'] as Map)[k] ?? 0) as num;
    final next = (cur.toInt() + 1) % 3; // لم تُسجّل → صلّيت → في جماعة → …
    HapticFeedback.selectionClick();
    final before = stats;
    await Tracker.setPrayer(dateKey(day), k, next);
    if (next > 0) await clearPrayerAlerts(dateKey(day), k);
    if (next == 1) burst++;
    await _load();
    Notify.sync();
    // A badge earned just now? Say so.
    for (final b in _badges) {
      if (b.$6(before) < b.$7 && b.$6(stats) >= b.$7 && mounted) {
        HapticFeedback.mediumImpact();
        _showBadge(b, justEarned: true);
        break;
      }
    }
  }

  void _pick(DateTime d) {
    if (d.isAfter(DateTime.now())) return;
    setState(() => day = d);
    _load();
  }

  void _showBadge(_Badge b, {bool justEarned = false}) {
    final have = b.$6(stats), got = have >= b.$7;
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (_) => Padding(
        padding: const EdgeInsets.fromLTRB(S.lg, 0, S.lg, S.xl),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Pop(child: _BadgeCoin(badge: b, got: got, size: 92)),
          const SizedBox(height: S.md),
          Text(justEarned ? 'وسام جديد: ${b.$2}!' : b.$2, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 20)),
          const SizedBox(height: 4),
          Text(b.$5, textAlign: TextAlign.center, style: mutedStyle.copyWith(fontSize: 14.5, height: 1.7)),
          const SizedBox(height: S.md),
          if (!got) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(value: (have / b.$7).clamp(0.0, 1.0), minHeight: 10, color: b.$4, backgroundColor: C.border),
            ),
            const SizedBox(height: 6),
            Text('${toAr(math.min(have, b.$7))} من ${toAr(b.$7)}', style: TextStyle(fontWeight: FontWeight.w800, color: C.muted)),
          ] else
            Text('تقبّل الله منك 🤍', style: TextStyle(fontWeight: FontWeight.w800, color: b.$4)),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final week = [for (var i = 6; i >= 0; i--) now.subtract(Duration(days: i))];
    final weekPrayers = week.fold<int>(0, (n, d) => n + _count(dateKey(d)));
    final jamaah = week.fold<int>(0, (n, d) => n + (((all[dateKey(d)]?['prayers'] as Map?)?.values.where((v) => v == 2).length) ?? 0));
    final isToday = dateKey(day) == dateKey(now);
    final earned = _badges.where((b) => b.$6(stats) >= b.$7).length;
    return AppPage(title: 'متابعة العبادات', children: [
      _TodayCard(
        title: isToday ? 'يومك مع الصلاة' : '${weekdays[day.weekday % 7]} ${toAr(day.day)} ${gregMonths[day.month - 1]}',
        prayers: Map<String, dynamic>.from(rec['prayers'] as Map),
        times: isToday ? times : const {},
        streak: streak,
        burst: burst,
        onTap: _cycle,
      ),
      Text('اضغط مرة: صلّيتها · مرتين: في جماعة · ثلاثًا: إلغاء', textAlign: TextAlign.center, style: mutedStyle.copyWith(fontSize: 12.5)),
      SizedBox(
        height: 70,
        child: ListView(scrollDirection: Axis.horizontal, children: [
          for (final d in week.reversed)
            GestureDetector(
              onTap: () => _pick(d),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                width: 52,
                margin: const EdgeInsetsDirectional.only(end: 6),
                decoration: BoxDecoration(color: dateKey(d) == dateKey(day) ? C.primaryFill : C.card, borderRadius: BorderRadius.circular(14), boxShadow: cardShadow),
                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Text(weekdays[d.weekday % 7], maxLines: 1, style: TextStyle(fontSize: 10.5, color: dateKey(d) == dateKey(day) ? C.onFillSoft : C.muted)),
                  Text(toAr(d.day), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 17, color: dateKey(d) == dateKey(day) ? Colors.white : C.text)),
                  Text('${toAr(_count(dateKey(d)))}/٥', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: dateKey(d) == dateKey(day) ? C.goldLight : C.muted)),
                ]),
              ),
            ),
        ]),
      ),
      Row(children: [
        _Stat(value: toAr(stats.best), label: 'أطول سلسلة', icon: Icons.local_fire_department_rounded),
        const SizedBox(width: S.sm),
        _Stat(value: '${toAr(weekPrayers)}/${toAr(35)}', label: 'صلوات الأسبوع', icon: Icons.done_all_rounded),
        const SizedBox(width: S.sm),
        _Stat(value: toAr(jamaah), label: 'جماعة الأسبوع', icon: Icons.groups_rounded),
      ]),
      SectionTitle('تقويم الشهر'),
      _MonthCard(month: month, day: day, count: _count, onPick: _pick, onMonth: (m) => setState(() => month = m)),
      AppButton('خريطة صلاتي', icon: Icons.calendar_view_month_rounded, outline: true, onPressed: () => go(context, routeFor('/prayer-map')!)),
      AppButton('خريطة عاداتي', icon: Icons.grid_view_rounded, outline: true, onPressed: () => go(context, routeFor('/habit-map')!)),
      AppButton('أرقامي القياسية', icon: Icons.emoji_events_rounded, outline: true, onPressed: () => go(context, routeFor('/records')!)),
      SectionTitle('أوسمتي (${toAr(earned)} من ${toAr(_badges.length)})'),
      AppCard(
        padding: const EdgeInsets.symmetric(vertical: S.md, horizontal: S.sm),
        child: GridView.count(
          crossAxisCount: 4,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: S.sm,
          childAspectRatio: 0.78,
          children: [
            for (final (i, b) in _badges.indexed)
              FadeIn(
                index: i,
                child: PressScale(
                  onTap: () => _showBadge(b),
                  child: Column(children: [
                    _BadgeCoin(badge: b, got: b.$6(stats) >= b.$7, size: 56),
                    const SizedBox(height: 4),
                    FittedBox(fit: BoxFit.scaleDown, child: Text(b.$2, maxLines: 1, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: b.$6(stats) >= b.$7 ? C.text : C.muted))),
                  ]),
                ),
              ),
          ],
        ),
      ),
      const SectionTitle('أعمال اليوم'),
      TileGrid([
        for (final (k, label) in habits)
          Tile(
            icon: (rec['habits'] as Map)[k] == true ? Icons.check_circle_rounded : Icons.circle_outlined,
            label: label,
            tint: (rec['habits'] as Map)[k] == true ? Colors.white : C.primary,
            bg: (rec['habits'] as Map)[k] == true ? C.primary : C.primarySoft,
            onTap: () async {
              await Tracker.toggleHabit(dateKey(day), k);
              _load();
            },
          ),
      ]),
    ]);
  }
}

/// The day's five prayers as a timeline of circles: empty, prayed (✓) or in congregation (👥).
class _TodayCard extends StatelessWidget {
  final String title;
  final Map<String, dynamic> prayers;
  final Map<String, DateTime> times;
  final int streak, burst;
  final void Function(String) onTap;
  const _TodayCard({required this.title, required this.prayers, required this.times, required this.streak, required this.burst, required this.onTap});

  @override
  Widget build(BuildContext context) {
    int st(String k) => ((prayers[k] ?? 0) as num).toInt();
    final done = prayerKeys.where((k) => st(k) > 0).length;
    return Container(
      padding: const EdgeInsets.all(S.lg),
      decoration: BoxDecoration(gradient: const LinearGradient(begin: Alignment.topRight, end: Alignment.bottomLeft, colors: G.primary), borderRadius: BorderRadius.circular(R.xl), boxShadow: raisedShadow),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, maxLines: 1, style: const TextStyle(color: C.onPrimaryMuted, fontWeight: FontWeight.w700, fontSize: 13.5)),
              TweenAnimationBuilder<double>(
                tween: Tween(end: done.toDouble()),
                duration: const Duration(milliseconds: 500),
                builder: (_, v, _) => Text('${toAr(v.round())} من ٥ صلوات', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 26)),
              ),
            ]),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(99)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Pulse(active: streak > 0, child: Icon(Icons.local_fire_department_rounded, color: streak > 0 ? const Color(0xFFFFA24A) : Colors.white38, size: 20)),
              const SizedBox(width: 4),
              Text(streak > 0 ? arCount(streak, daysN) : 'ابدأ سلسلتك', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 13)),
            ]),
          ),
        ]),
        const SizedBox(height: S.lg),
        Stack(children: [
          // The line joining the circles, filled up to the last prayer done.
          Positioned(
            top: 21,
            left: 24,
            right: 24,
            child: Container(height: 3, color: Colors.white.withValues(alpha: 0.18)),
          ),
          Row(children: [
            for (final k in prayerKeys)
              Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onTap(k),
                  child: Column(children: [
                    Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 300),
                        curve: Curves.easeOutBack,
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: st(k) > 0 ? C.gold : const Color(0xFF0E3B33),
                          shape: BoxShape.circle,
                          border: Border.all(color: st(k) > 0 ? C.goldOnDark : Colors.white38, width: 2),
                        ),
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 250),
                          transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
                          child: Icon(
                            switch (st(k)) { 1 => Icons.check_rounded, 2 => Icons.groups_rounded, _ => Icons.circle_outlined },
                            key: ValueKey(st(k)),
                            color: st(k) > 0 ? Colors.white : Colors.white24,
                            size: st(k) > 0 ? 24 : 14,
                          ),
                        ),
                      ),
                      Celebration(trigger: st(k) > 0 ? burst : 0, count: 10, spread: 60),
                    ]),
                    const SizedBox(height: 6),
                    Text(prayerNames[k]!, maxLines: 1, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 13)),
                    Text(
                      st(k) == 2 ? 'في جماعة' : (times[k] != null ? clock(times[k]!) : (st(k) == 1 ? 'صلّيتها' : ' ')),
                      maxLines: 1,
                      style: TextStyle(color: st(k) == 2 ? C.goldOnDark : C.onPrimaryMuted, fontSize: 11, fontWeight: FontWeight.w600),
                    ),
                  ]),
                ),
              ),
          ]),
        ]),
      ]),
    );
  }
}

/// One month: each day tinted by how many prayers it has (five = solid), today ringed in gold.
class _MonthCard extends StatelessWidget {
  final DateTime month, day;
  final int Function(String) count;
  final void Function(DateTime) onPick;
  final void Function(DateTime) onMonth;
  const _MonthCard({required this.month, required this.day, required this.count, required this.onPick, required this.onMonth});

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final first = DateTime(month.year, month.month);
    final days = DateTime(month.year, month.month + 1, 0).day;
    // Weeks start on Saturday: Sat=0 … Fri=6.
    final lead = (first.weekday + 1) % 7;
    final canNext = DateTime(month.year, month.month + 1).isBefore(DateTime(now.year, now.month + 1));
    var full = 0;
    for (var i = 1; i <= days; i++) {
      if (count(dateKey(DateTime(month.year, month.month, i))) >= 5) full++;
    }
    return AppCard(
      padding: const EdgeInsets.all(S.md),
      child: Column(children: [
        Row(children: [
          IconButton(onPressed: () => onMonth(DateTime(month.year, month.month - 1)), icon: const Icon(Icons.chevron_left_rounded), tooltip: 'الشهر السابق'),
          Expanded(
            child: Column(children: [
              Text('${gregMonths[month.month - 1]} ${toAr(month.year)}', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
              Text('${arCount(full, daysN)} بالصلوات الخمس', style: mutedStyle.copyWith(fontSize: 12)),
            ]),
          ),
          IconButton(onPressed: canNext ? () => onMonth(DateTime(month.year, month.month + 1)) : null, icon: const Icon(Icons.chevron_right_rounded), tooltip: 'الشهر التالي'),
        ]),
        const SizedBox(height: S.sm),
        Row(children: [
          for (final w in [6, 0, 1, 2, 3, 4, 5]) Expanded(child: Text(_dayLetters[w], textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12, color: w == 5 ? C.primary : C.muted))),
        ]),
        const SizedBox(height: 4),
        GridView.count(
          crossAxisCount: 7,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 4,
          crossAxisSpacing: 4,
          children: [
            for (var i = 0; i < lead; i++) const SizedBox(),
            for (var i = 1; i <= days; i++)
              Builder(builder: (context) {
                final d = DateTime(month.year, month.month, i);
                final n = count(dateKey(d));
                final future = d.isAfter(now);
                final today = dateKey(d) == dateKey(now), picked = dateKey(d) == dateKey(day);
                return GestureDetector(
                  onTap: future ? null : () => onPick(d),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 250),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: n >= 5 ? C.primaryFill : (n > 0 ? C.primary.withValues(alpha: 0.12 + n * 0.1) : Colors.transparent),
                      shape: BoxShape.circle,
                      border: picked ? Border.all(color: C.gold, width: 2.5) : (today ? Border.all(color: C.gold.withValues(alpha: 0.6), width: 1.5) : null),
                    ),
                    child: Text(toAr(i), style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: future ? C.muted : (n >= 5 ? Colors.white : C.text))),
                  ),
                );
              }),
          ],
        ),
        const SizedBox(height: S.sm),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          for (final (n, label) in [(0, 'لا شيء'), (2, 'بعضها'), (5, 'الخمس')]) ...[
            Container(width: 14, height: 14, decoration: BoxDecoration(color: n >= 5 ? C.primary : (n > 0 ? C.primary.withValues(alpha: 0.32) : C.border.withValues(alpha: 0.5)), shape: BoxShape.circle)),
            const SizedBox(width: 4),
            Text(label, style: mutedStyle.copyWith(fontSize: 11.5)),
            const SizedBox(width: S.md),
          ],
        ]),
      ]),
    );
  }
}

class _BadgeCoin extends StatelessWidget {
  final _Badge badge;
  final bool got;
  final double size;
  const _BadgeCoin({required this.badge, required this.got, required this.size});
  @override
  Widget build(BuildContext context) => Stack(alignment: Alignment.center, children: [
        Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: got ? badge.$4 : C.border.withValues(alpha: 0.45),
            shape: BoxShape.circle,
            border: Border.all(color: got ? Color.lerp(badge.$4, Colors.white, 0.45)! : C.border, width: size / 18),
            boxShadow: got ? [BoxShadow(color: badge.$4.withValues(alpha: 0.35), blurRadius: 10, offset: const Offset(0, 4))] : null,
          ),
          child: Icon(badge.$3, color: got ? Colors.white : C.muted.withValues(alpha: 0.5), size: size * 0.48),
        ),
        if (!got) PositionedDirectional(bottom: 0, end: 0, child: Icon(Icons.lock_rounded, size: size * 0.3, color: C.muted)),
      ]);
}

class _Stat extends StatelessWidget {
  final String value, label;
  final IconData icon;
  const _Stat({required this.value, required this.label, required this.icon});
  @override
  Widget build(BuildContext context) => Expanded(
        child: Container(
          padding: const EdgeInsets.all(S.md),
          decoration: BoxDecoration(gradient: const LinearGradient(colors: G.primary), borderRadius: BorderRadius.circular(R.md)),
          child: Column(children: [
            Icon(icon, color: C.goldOnDark, size: 20),
            Text(value, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 20)),
            Text(label, textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: C.onPrimaryMuted, fontSize: 11, height: 1.4)),
          ]),
        ),
      );
}
