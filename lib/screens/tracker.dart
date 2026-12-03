import 'package:material_ui/material_ui.dart';
import '../services/notify.dart';
import '../services/prayer.dart';
import '../services/tracker.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../widgets/ui.dart';

/// Prayer & habit tracker for the last week, with the five-prayer streak.
class TrackerScreen extends StatefulWidget {
  const TrackerScreen({super.key});
  @override
  State<TrackerScreen> createState() => _TrackerScreenState();
}

class _TrackerScreenState extends State<TrackerScreen> {
  DateTime day = DateTime.now();
  Map<String, dynamic> rec = {'prayers': {}, 'habits': {}};
  Map<String, dynamic> all = {};
  int streak = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final r = await Tracker.day(dateKey(day));
    final a = await Tracker.all();
    final s = await Tracker.prayerStreak();
    if (mounted) setState(() => (rec = r, all = a, streak = s));
  }

  Future<void> _cycle(String k) async {
    final cur = ((rec['prayers'] as Map)[k] ?? 0) as num;
    final next = (cur.toInt() + 1) % 3; // لم تُسجّل → صلّيت → في جماعة → …
    await Tracker.setPrayer(dateKey(day), k, next);
    if (next > 0) await clearPrayerAlerts(dateKey(day), k);
    await _load();
    Notify.sync();
  }

  @override
  Widget build(BuildContext context) {
    final week = [for (var i = 6; i >= 0; i--) DateTime.now().subtract(Duration(days: i))];
    final weekPrayers = week.fold<int>(0, (n, d) => n + (((all[dateKey(d)]?['prayers'] as Map?)?.values.where((v) => (v as num) > 0).length) ?? 0));
    final jamaah = week.fold<int>(0, (n, d) => n + (((all[dateKey(d)]?['prayers'] as Map?)?.values.where((v) => v == 2).length) ?? 0));
    return AppPage(title: 'متابعة العبادات', children: [
      Row(children: [
        _Stat(value: toAr(streak), label: 'أيام متتالية بالصلوات الخمس', icon: Icons.local_fire_department_rounded),
        const SizedBox(width: S.sm),
        _Stat(value: '${toAr(weekPrayers)}/${toAr(35)}', label: 'صلوات هذا الأسبوع', icon: Icons.done_all_rounded),
        const SizedBox(width: S.sm),
        _Stat(value: toAr(jamaah), label: 'في جماعة هذا الأسبوع', icon: Icons.groups_rounded),
      ]),
      SizedBox(
        height: 70,
        child: ListView(scrollDirection: Axis.horizontal, children: [
          for (final d in week.reversed)
            GestureDetector(
              onTap: () {
                setState(() => day = d);
                _load();
              },
              child: Container(
                width: 52,
                margin: const EdgeInsetsDirectional.only(end: 6),
                decoration: BoxDecoration(color: dateKey(d) == dateKey(day) ? C.primary : C.card, borderRadius: BorderRadius.circular(14), boxShadow: cardShadow),
                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Text(weekdays[d.weekday % 7], style: TextStyle(fontSize: 10.5, color: dateKey(d) == dateKey(day) ? Colors.white70 : C.muted)),
                  Text(toAr(d.day), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 17, color: dateKey(d) == dateKey(day) ? Colors.white : C.text)),
                ]),
              ),
            ),
        ]),
      ),
      const SectionTitle('الصلوات'),
      Text('اضغط مرة: صلّيتها · مرتين: في جماعة · ثلاثًا: إلغاء', style: mutedStyle),
      AppCard(
        child: Column(children: [
          for (final k in prayerKeys)
            InkWell(
              onTap: () => _cycle(k),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Row(children: [
                  Icon(
                    switch (((rec['prayers'] as Map)[k] ?? 0) as num) { 1 => Icons.check_circle_rounded, 2 => Icons.groups_rounded, _ => Icons.radio_button_unchecked },
                    color: (((rec['prayers'] as Map)[k] ?? 0) as num) > 0 ? C.primary : C.muted,
                  ),
                  const SizedBox(width: S.md),
                  Expanded(child: Text(prayerNames[k]!, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 17))),
                  Text(switch (((rec['prayers'] as Map)[k] ?? 0) as num) { 1 => 'صلّيتها', 2 => 'في جماعة', _ => 'لم تُسجَّل' }, style: mutedStyle),
                ]),
              ),
            ),
        ]),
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
            Icon(icon, color: C.gold, size: 20),
            Text(value, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 20)),
            Text(label, textAlign: TextAlign.center, style: const TextStyle(color: C.onPrimaryMuted, fontSize: 11, height: 1.4)),
          ]),
        ),
      );
}
