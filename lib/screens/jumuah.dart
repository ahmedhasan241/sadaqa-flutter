import 'dart:async';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../data/repo.dart';
import '../routes.dart';
import '../services/prayer.dart';
import '../services/store.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../widgets/ui.dart';
import 'mushaf.dart';

const jumuahColors = [Color(0xFF4A5D23), Color(0xFF2F3C17)];

/// The Friday this screen is about: today on a Friday, otherwise the coming one.
DateTime comingFriday([DateTime? now]) {
  final d = now ?? DateTime.now();
  final today = DateTime(d.year, d.month, d.day);
  return today.add(Duration(days: (DateTime.friday - today.weekday) % 7));
}

/// How many Friday sunan are ticked for the coming Friday (Store `jumuah`), for the home card.
Future<int> jumuahDone() async {
  final log = await Store.get<Map>('jumuah', {});
  return ((log[dateKey(comingFriday())] as List?) ?? const []).length;
}

/// «سنن يوم الجمعة»: the day's virtue, a checklist of its Sunnah acts with their evidence
/// (assets/data/jumuah.json, Store `jumuah` per Friday), «ساعة الإجابة» with today's Asr–Maghrib
/// times and a live countdown, Surat al-Kahf in the Mushaf, salawat, and the Imam's readings.
class JumuahScreen extends StatefulWidget {
  const JumuahScreen({super.key});
  @override
  State<JumuahScreen> createState() => _JumuahScreenState();
}

class _JumuahScreenState extends State<JumuahScreen> {
  Map? data;
  Set<String> done = {};
  PrayerDay? friday;
  int? kahfPage;
  Timer? tick;
  final friDate = comingFriday();

  @override
  void initState() {
    super.initState();
    _load();
    // The «ساعة الإجابة» card counts down by the minute.
    tick = Timer.periodic(const Duration(seconds: 30), (_) => mounted ? setState(() {}) : null);
  }

  @override
  void dispose() {
    tick?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    final v = await Future.wait([Repo.load('jumuah'), Store.get<Map>('jumuah', {}), Repo.quran()]);
    if (!mounted) return;
    final log = v[1] as Map;
    final surahs = (v[2] as Map)['surahs'] as List;
    setState(() {
      data = v[0] as Map;
      done = {for (final x in (log[dateKey(friDate)] as List?) ?? const []) '$x'};
      kahfPage = (surahs[17]['page'] as num).toInt();
    });
    try {
      final days = await Prayer.days(7);
      final f = days.where((d) => d.date.weekday == DateTime.friday).firstOrNull;
      if (mounted) setState(() => friday = f);
    } catch (_) {}
  }

  Future<void> _toggle(String id) async {
    HapticFeedback.selectionClick();
    setState(() => done.contains(id) ? done.remove(id) : done.add(id));
    final log = Map<String, dynamic>.from(await Store.get<Map>('jumuah', {}));
    log[dateKey(friDate)] = done.toList();
    // Keep the last couple of months.
    final keys = log.keys.toList()..sort();
    for (final k in keys.take((keys.length - 8).clamp(0, keys.length))) {
      log.remove(k);
    }
    Store.set('jumuah', log);
  }

  void _action(String? a) {
    switch (a) {
      case 'kahf':
        if (kahfPage != null) go(context, MushafScreen(page: kahfPage!));
      case 'salawat':
        go(context, routeFor('/salawat')!);
      case 'duas':
        go(context, routeFor('/my-duas')!);
    }
  }

  String _inMinutes(Duration d) {
    final h = d.inHours, m = d.inMinutes % 60;
    if (h == 0) return arCount(m == 0 ? 1 : m, minutesN);
    return m == 0 ? arCount(h, const Noun('ساعة واحدة', 'ساعتين', 'ساعات', 'ساعة')) : '${arCount(h, const Noun('ساعة واحدة', 'ساعتين', 'ساعات', 'ساعة'))} و${arCount(m, minutesN)}';
  }

  Widget _hourCard() {
    final f = friday;
    if (f == null) return const SizedBox.shrink();
    final asr = f.t['Asr']!, maghrib = f.t['Maghrib']!;
    final start = maghrib.subtract(const Duration(hours: 1));
    final now = DateTime.now();
    final isToday = DateUtils.isSameDay(now, f.date);
    final live = isToday && now.isAfter(start) && now.isBefore(maghrib);
    final (String status, IconData icon) = switch (true) {
      _ when !isToday => ('الجمعة القادمة بعد ${arCount(f.date.difference(DateTime(now.year, now.month, now.day)).inDays, daysN)}', Icons.event_rounded),
      _ when live => ('الآن وقتها — أكثِر من الدعاء، تنتهي بعد ${_inMinutes(maghrib.difference(now))}', Icons.campaign_rounded),
      _ when now.isBefore(start) => ('تبدأ بعد ${_inMinutes(start.difference(now))}', Icons.hourglass_top_rounded),
      _ => ('انتهت لهذا الأسبوع — تقبّل الله دعاءك', Icons.check_circle_rounded),
    };
    return AppCard(
      gradient: live ? const LinearGradient(colors: G.gold) : null,
      padding: const EdgeInsets.all(S.lg),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          IconCircle(Icons.auto_awesome_rounded, size: 40, bg: live ? Colors.white24 : C.goldSoft, color: live ? Colors.white : C.gold),
          const SizedBox(width: S.md),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('ساعة الإجابة', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17, color: live ? Colors.white : C.text)),
              Text('من العصر ${clock(asr)} إلى المغرب ${clock(maghrib)}\nوأرجاها آخر ساعة: من ${clock(start)}',
                  style: TextStyle(fontSize: 13, height: 1.6, color: live ? Colors.white : C.muted)),
            ]),
          ),
        ]),
        const SizedBox(height: S.md),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: S.md, vertical: S.sm),
          decoration: BoxDecoration(color: live ? Colors.white.withValues(alpha: 0.18) : C.paper, borderRadius: BorderRadius.circular(R.sm)),
          child: Row(children: [
            Icon(icon, size: 18, color: live ? Colors.white : C.primary),
            const SizedBox(width: S.sm),
            Expanded(child: Text(status, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, color: live ? Colors.white : C.primary))),
          ]),
        ),
        const SizedBox(height: S.sm),
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: TextButton.icon(
            style: TextButton.styleFrom(foregroundColor: live ? Colors.white : C.primary),
            onPressed: () => _action('duas'),
            icon: const Icon(Icons.front_hand_rounded, size: 18),
            label: const Text('افتح دعواتي'),
          ),
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final d = data;
    if (d == null) return const LoadingPage(title: 'سنن يوم الجمعة');
    final sunan = ((d['sunan'] as List?) ?? const []).cast<Map>();
    final readings = ((d['readings'] as List?) ?? const []).cast<Map>();
    final virtue = d['virtue'] as Map?, warning = d['warning'] as Map?;
    final now = DateTime.now();
    final isFriday = now.weekday == DateTime.friday;
    final left = friDate.difference(DateTime(now.year, now.month, now.day)).inDays;
    return AppPage(title: 'سنن يوم الجمعة', children: [
      HeroBanner(
        kicker: isFriday ? 'اليوم الجمعة — جمعة مباركة' : (left == 1 ? 'الجمعة غدًا' : 'الجمعة بعد ${arCount(left, daysN)}'),
        title: 'سنن يوم الجمعة',
        subtitle: virtue == null ? null : '${virtue['text']} — ${virtue['source']}',
        icon: Icons.mosque_rounded,
        colors: jumuahColors,
        stats: [(done.length, 'من ${toAr(sunan.length)} سنن طبّقتها')],
        child: ClipRRect(
          borderRadius: BorderRadius.circular(99),
          child: LinearProgressIndicator(value: sunan.isEmpty ? 0 : done.length / sunan.length, minHeight: 6, backgroundColor: Colors.white24, color: C.goldOnDark),
        ),
      ),
      _hourCard(),
      const SectionTitle('سنن اليوم وأعماله'),
      for (final s in sunan) _SunnahCard(s: s, done: done.contains(s['id']), onToggle: () => _toggle('${s['id']}'), onAction: () => _action(s['action'] as String?)),
      if (readings.isNotEmpty) ...[
        const SectionTitle('ما يُقرأ في صلاتَي الجمعة'),
        AppCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (final (i, r) in readings.indexed) ...[
              if (i > 0) Divider(color: C.border, height: S.xl),
              Text('${r['title']}', style: TextStyle(fontWeight: FontWeight.w800, color: C.primary, fontSize: 15)),
              const SizedBox(height: 2),
              Text('${r['text']}', style: bodyStyle),
              Text('${r['source']}', style: mutedStyle.copyWith(fontSize: 12)),
            ],
          ]),
        ),
      ],
      if (warning != null)
        AppCard(
          color: C.roseSoft,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Icon(Icons.report_rounded, color: C.rose, size: 20),
              const SizedBox(width: S.sm),
              Text('تحذير من التهاون بها', style: TextStyle(fontWeight: FontWeight.w800, color: C.rose, fontSize: 15)),
            ]),
            const SizedBox(height: S.sm),
            Text('${warning['text']}', style: serifStyle.copyWith(fontSize: 18)),
            Text('${warning['source']}', style: mutedStyle.copyWith(fontSize: 12)),
          ]),
        ),
    ]);
  }
}

class _SunnahCard extends StatelessWidget {
  final Map s;
  final bool done;
  final VoidCallback onToggle, onAction;
  const _SunnahCard({required this.s, required this.done, required this.onToggle, required this.onAction});

  @override
  Widget build(BuildContext context) {
    final action = s['action'] as String?;
    return AppCard(
      color: done ? C.doneTint : null,
      padding: const EdgeInsets.fromLTRB(S.lg, S.md, S.lg, S.md),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          GestureDetector(
            onTap: onToggle,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: done ? const LinearGradient(colors: G.primary) : null,
                color: done ? null : C.goldSoft,
              ),
              child: Icon(done ? Icons.check_rounded : iconFor(s['icon'] as String?), size: 19, color: done ? Colors.white : C.gold),
            ),
          ),
          const SizedBox(width: S.md),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${s['title']}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16, height: 1.5)),
              if ((s['when'] ?? '').toString().isNotEmpty) Text('${s['when']}', style: TextStyle(color: C.gold, fontWeight: FontWeight.w700, fontSize: 12.5)),
            ]),
          ),
        ]),
        if ((s['detail'] ?? '').toString().isNotEmpty) ...[
          const SizedBox(height: S.sm),
          Text('${s['detail']}', style: const TextStyle(fontSize: 14.5, height: 1.75)),
        ],
        const SizedBox(height: S.sm),
        Container(
          padding: const EdgeInsets.all(S.md),
          decoration: BoxDecoration(color: C.paper, borderRadius: BorderRadius.circular(R.md), border: Border.all(color: C.border)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('${s['hadith']}', style: serifStyle.copyWith(fontSize: 17.5, height: 1.85)),
            const SizedBox(height: 2),
            Text('${s['source']}', style: mutedStyle.copyWith(fontSize: 12)),
          ]),
        ),
        const SizedBox(height: S.xs),
        Row(children: [
          TextButton.icon(
            style: TextButton.styleFrom(foregroundColor: done ? C.primary : C.muted),
            onPressed: onToggle,
            icon: Icon(done ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded, size: 20),
            label: Text(done ? 'فعلتُها — تقبّل الله' : 'علّمها: فعلتُها'),
          ),
          const Spacer(),
          if (action != null)
            FilledButton.tonalIcon(
              style: FilledButton.styleFrom(visualDensity: VisualDensity.compact, backgroundColor: C.primarySoft, foregroundColor: C.primary),
              onPressed: onAction,
              icon: Icon(
                switch (action) {
                  'kahf' => Icons.menu_book_rounded,
                  'salawat' => Icons.favorite_rounded,
                  _ => Icons.front_hand_rounded,
                },
                size: 18,
              ),
              label: Text(switch (action) {
                'kahf' => 'اقرأ الكهف',
                'salawat' => 'صلِّ عليه ﷺ',
                _ => 'دعواتي',
              }),
            ),
        ]),
      ]),
    );
  }
}
