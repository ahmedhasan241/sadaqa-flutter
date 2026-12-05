import 'package:material_ui/material_ui.dart';
import '../routes.dart';
import '../services/plans.dart';
import '../services/prayer.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../widgets/motion.dart';
import '../widgets/ui.dart';

const _icons = {
  'trending-up': Icons.trending_up_rounded,
  'moon': Icons.nightlight_round,
  'star': Icons.star_rounded,
  'sparkles': Icons.auto_awesome_rounded,
  'shield-checkmark': Icons.shield_moon_rounded,
  'leaf': Icons.eco_rounded,
};

List<Color> _colors(Map p) => [for (final c in p['colors'] as List) Color(int.parse('FF${(c as String).substring(1)}', radix: 16))];

/// Ready-made plans for Ramadan and the sacred seasons; each starts on its own when its season comes.
class PlansScreen extends StatefulWidget {
  const PlansScreen({super.key});
  @override
  State<PlansScreen> createState() => _PlansScreenState();
}

class _PlansScreenState extends State<PlansScreen> {
  List<(Map, PlanStatus)>? data;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final plans = await loadPlans();
    final logs = await loadPlanLogs();
    final offset = await Prayer.hijriOffset();
    if (mounted) setState(() => data = [for (final p in plans) (p, planStatus(p, logs[p['id']], offset))]);
  }

  @override
  Widget build(BuildContext context) {
    final d = data;
    if (d == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    final active = d.where((x) => x.$2.active).toList();
    int ahead(PlanStatus s) => s.startsIn < 0 ? 1 << 30 : s.startsIn;
    final rest = d.where((x) => !x.$2.active).toList()..sort((a, b) => ahead(a.$2).compareTo(ahead(b.$2)));
    Future<void> open(Map p) async {
      await go(context, PlanScreen(id: p['id']));
      _load();
    }

    return AppPage(title: 'خطط العبادة', children: [
      const HeroBanner(kicker: 'جاهزة ومرتّبة يومًا بيوم', title: 'خطط العبادة', subtitle: 'رمضان والاستعداد له، والعشر الأواخر، وعشر ذي الحجة، والأشهر الحرم', icon: Icons.checklist_rounded, colors: G.night),
      if (active.isNotEmpty) const SectionTitle('جارية الآن'),
      for (final (i, (p, s)) in active.indexed)
        FadeIn(
          index: i,
          child: AppCard(
            gradient: LinearGradient(colors: _colors(p), begin: Alignment.topRight, end: Alignment.bottomLeft),
            shine: true,
            onTap: () => open(p),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text(planWhen(p, s), style: const TextStyle(color: C.goldSoft, fontWeight: FontWeight.w700, fontSize: 12.5))),
                Pulse(child: Icon(_icons[p['icon']] ?? Icons.checklist_rounded, color: C.goldSoft, size: 28)),
              ]),
              Text(p['title'], style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 21)),
              Text(p['subtitle'], style: const TextStyle(color: C.onPrimaryMuted, fontSize: 13.5)),
              const SizedBox(height: S.sm),
              ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: LinearProgressIndicator(value: s.day / planLength(p), minHeight: 6, color: C.gold, backgroundColor: Colors.white.withValues(alpha: 0.18)),
              ),
            ]),
          ),
        ),
      const SectionTitle('كل الخطط'),
      for (final (i, (p, s)) in rest.indexed)
        FadeIn(
          index: i + active.length,
          child: AppCard(
            onTap: () => open(p),
            child: Row(children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(gradient: LinearGradient(colors: _colors(p)), borderRadius: BorderRadius.circular(15)),
                child: Icon(_icons[p['icon']] ?? Icons.checklist_rounded, color: C.goldSoft, size: 22),
              ),
              const SizedBox(width: S.md),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(p['title'], style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5)),
                  Text(p['subtitle'], maxLines: 1, overflow: TextOverflow.ellipsis, style: mutedStyle.copyWith(fontSize: 12.5)),
                  Text(planWhen(p, s), style: const TextStyle(color: C.primary, fontSize: 12, fontWeight: FontWeight.w600)),
                ]),
              ),
              Column(children: [
                Text(toAr(planLength(p)), style: const TextStyle(color: C.primary, fontWeight: FontWeight.w700, fontSize: 19)),
                Text(planLength(p) <= 10 ? 'أيام' : 'يومًا', style: mutedStyle.copyWith(fontSize: 11)),
              ]),
            ]),
          ),
        ),
    ]);
  }
}

/// One plan: today's checklist, where you are in it, and every stage ahead.
class PlanScreen extends StatefulWidget {
  final String id;
  const PlanScreen({super.key, required this.id});
  @override
  State<PlanScreen> createState() => _PlanScreenState();
}

class _PlanScreenState extends State<PlanScreen> {
  Map? plan;
  Map<String, dynamic> logs = {};
  int offset = 0;
  int? openStage;
  int cheer = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final p = (await loadPlans()).where((x) => x['id'] == widget.id).firstOrNull;
    final l = await loadPlanLogs();
    final o = await Prayer.hijriOffset();
    if (mounted) setState(() => (plan = p, logs = l, offset = o));
  }

  @override
  Widget build(BuildContext context) {
    final p = plan;
    if (p == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    final log = logs[p['id']] as Map?;
    final s = planStatus(p, log, offset);
    final len = planLength(p);
    final tasks = s.active ? tasksFor(p, s.day) : <Map>[];
    final done = doneOnDay(log, DateTime.now());
    final doneCount = tasks.where((t) => done.contains(t['id'])).length;
    final cur = s.active ? stageOf(p, s.day) : null;
    final stages = p['stages'] as List;

    Future<void> toggle(String id) async {
      final wasDone = done.contains(id);
      final next = await togglePlanTask(p['id'], id);
      final now = doneOnDay(next[p['id']] as Map?, DateTime.now());
      setState(() {
        logs = next;
        if (!wasDone && tasks.every((t) => now.contains(t['id']))) cheer++;
      });
    }

    Widget task(Map t, {bool check = true}) => AppCard(
          onTap: check ? () => toggle(t['id']) : null,
          color: check && done.contains(t['id']) ? const Color(0xFFF3FAF7) : C.card,
          padding: const EdgeInsets.all(S.md),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (check)
              Pop(
                key: ValueKey('${t['id']}${done.contains(t['id'])}'),
                child: Icon(done.contains(t['id']) ? Icons.check_box_rounded : Icons.check_box_outline_blank_rounded, color: done.contains(t['id']) ? C.primary : C.muted, size: 26),
              )
            else
              const Padding(padding: EdgeInsets.only(top: 8), child: Icon(Icons.circle, size: 9, color: C.gold)),
            const SizedBox(width: S.md),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(t['title'], style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5, color: check && done.contains(t['id']) ? C.primary : C.text)),
                if ((t['detail'] ?? '').toString().isNotEmpty) Text(t['detail'], style: mutedStyle.copyWith(fontSize: 13.5)),
              ]),
            ),
            if (t['href'] != null && routeFor(t['href']) != null)
              IconButton(onPressed: () => go(context, routeFor(t['href'])!), icon: const Icon(Icons.chevron_left_rounded, color: C.primary), tooltip: 'افتح'),
          ]),
        );

    return Stack(children: [
      AppPage(title: p['title'], children: [
        Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(gradient: LinearGradient(colors: _colors(p), begin: Alignment.topRight, end: Alignment.bottomLeft), borderRadius: BorderRadius.circular(R.xl), boxShadow: raisedShadow),
          child: Stack(children: [
            Positioned.fill(child: CustomPaint(painter: StarPattern(Colors.white.withValues(alpha: 0.07)))),
            Padding(
              padding: const EdgeInsets.all(S.lg),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(planWhen(p, s), style: const TextStyle(color: C.goldSoft, fontWeight: FontWeight.w700, fontSize: 12.5)),
                      Text(p['title'], style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 22)),
                      Text(p['subtitle'], style: const TextStyle(color: C.onPrimaryMuted, fontSize: 13.5)),
                    ]),
                  ),
                  const SizedBox(width: S.md),
                  if (s.active)
                    SizedBox(
                      width: 74,
                      height: 74,
                      child: Stack(alignment: Alignment.center, children: [
                        SizedBox.expand(child: CircularProgressIndicator(value: tasks.isEmpty ? 0 : doneCount / tasks.length, strokeWidth: 7, color: C.gold, backgroundColor: Colors.white.withValues(alpha: 0.18))),
                        Column(mainAxisSize: MainAxisSize.min, children: [
                          Text('${toAr(doneCount)}/${toAr(tasks.length)}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                          const Text('اليوم', style: TextStyle(color: C.onPrimaryMuted, fontSize: 10.5)),
                        ]),
                      ]),
                    )
                  else
                    Float(child: Icon(_icons[p['icon']] ?? Icons.checklist_rounded, color: C.goldSoft, size: 40)),
                ]),
                if (s.active) ...[
                  const SizedBox(height: S.sm),
                  ClipRRect(borderRadius: BorderRadius.circular(99), child: LinearProgressIndicator(value: s.day / len, minHeight: 6, color: C.gold, backgroundColor: Colors.white.withValues(alpha: 0.18))),
                ],
              ]),
            ),
          ]),
        ),
        AppCard(child: Text(p['intro'], style: bodyStyle)),
        if (s.active && cur != null) ...[
          SectionTitle(cur.$2['title']),
          if (cur.$2['note'] != null) Text(cur.$2['note'], style: mutedStyle),
          for (final t in tasks) task(t),
          if (tasks.isNotEmpty && doneCount == tasks.length)
            const AppCard(color: C.goldSoft, child: Text('أتممت مهام اليوم — تقبّل الله منك وثبّتك 🤍', textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w700))),
          const SectionTitle('أيام الخطة'),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final d in runDays(p, log, s))
              Container(
                width: 36,
                height: 36,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: !d.future && d.ratio >= 1 ? C.primary : (!d.future && d.ratio > 0 ? C.primarySoft : C.card),
                  border: Border.all(color: d.day == s.day ? C.gold : C.border, width: d.day == s.day ? 2 : 1),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Text(toAr(d.day), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5, color: !d.future && d.ratio >= 1 ? Colors.white : C.text)),
              ),
          ]),
        ] else ...[
          AppButton('ابدأ الخطة الآن', icon: Icons.play_arrow_rounded, color: C.gold, onPressed: () async {
            final l = await startPlan(p['id']);
            setState(() => logs = l);
          }),
          if (s.startsIn > 0) Text('أو اتركها تبدأ وحدها مع موسمها: ${planWhen(p, s).replaceFirst('تبدأ تلقائيًا ', '')}.', style: mutedStyle),
          if (log?['stopped'] == true)
            AppButton('فعّلها مع موسمها تلقائيًا', outline: true, onPressed: () async {
              final l = await resumePlan(p['id']);
              setState(() => logs = l);
            }),
          const SectionTitle('كل يوم'),
          for (final t in p['daily'] as List) task(t as Map, check: false),
        ],
        const SectionTitle('مراحل الخطة'),
        for (final (i, st) in stages.indexed)
          AppCard(
            onTap: () => setState(() => openStage = openStage == i ? null : i),
            padding: const EdgeInsets.all(S.md),
            color: cur?.$1 == i ? C.goldSoft.withValues(alpha: 0.35) : C.card,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                CircleAvatar(
                  radius: 14,
                  backgroundColor: cur != null && i < cur.$1 ? C.primary : (cur?.$1 == i ? C.gold : C.border),
                  child: cur != null && i < cur.$1 ? const Icon(Icons.check_rounded, size: 15, color: Colors.white) : Text(toAr(i + 1), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: C.text)),
                ),
                const SizedBox(width: S.md),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(st['title'], style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                    if ((st['days'] as int) > 1) Text('${toAr(st['days'])} أيام', style: mutedStyle.copyWith(fontSize: 12)),
                  ]),
                ),
                Icon(openStage == i ? Icons.expand_less_rounded : Icons.expand_more_rounded, color: C.muted),
              ]),
              if (openStage == i) ...[
                const SizedBox(height: S.sm),
                if (st['note'] != null) Text(st['note'], style: mutedStyle),
                for (final t in st['tasks'] as List)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Row(children: [const Icon(Icons.circle, size: 7, color: C.gold), const SizedBox(width: S.sm), Expanded(child: Text(t['title'], style: const TextStyle(fontSize: 14.5)))]),
                  ),
              ],
            ]),
          ),
        if (s.active)
          AppButton(s.manual ? 'إيقاف الخطة' : 'إيقاف الخطة هذا الموسم', outline: true, onPressed: () async {
            final ok = await showDialog<bool>(
              context: context,
              builder: (ctx) => AlertDialog(
                title: const Text('إيقاف الخطة'),
                content: const Text('تريد إيقاف هذه الخطة؟ تبقى علاماتك محفوظة.'),
                actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')), FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('إيقاف'))],
              ),
            );
            if (ok != true) return;
            final l = await stopPlan(p['id']);
            setState(() => logs = l);
          }),
      ]),
      IgnorePointer(child: Celebration(trigger: cheer)),
    ]);
  }
}
