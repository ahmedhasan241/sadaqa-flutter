import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../data/repo.dart';
import '../routes.dart';
import '../services/store.dart';
import '../services/tracker.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../widgets/motion.dart';
import '../widgets/ui.dart';

/// «السنن اليومية»: Prophetic sunnahs through the day, ticked off each day (kept ~2 months).
class DailySunnahScreen extends StatefulWidget {
  const DailySunnahScreen({super.key});
  @override
  State<DailySunnahScreen> createState() => _DailySunnahScreenState();
}

class _DailySunnahScreenState extends State<DailySunnahScreen> {
  List<Map>? groups;
  Map<String, dynamic> log = {};
  String? open;
  int cheer = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final g = [for (final x in (await Repo.load('sunnah_daily'))['groups'] as List) x as Map];
    final l = Map<String, dynamic>.from(await Store.get<Map>('sunnahDaily', {}));
    if (mounted) setState(() => (groups = g, log = l));
  }

  Set<String> _doneOn(DateTime d) => {...((log[dateKey(d)] as List?) ?? []).cast<String>()};

  Future<void> _toggle(String id, int total) async {
    final k = dateKey();
    final list = [...((log[k] as List?) ?? []).cast<String>()];
    final on = !list.contains(id);
    on ? list.add(id) : list.remove(id);
    on ? HapticFeedback.lightImpact() : HapticFeedback.selectionClick();
    log[k] = list;
    final keys = log.keys.toList()..sort();
    for (final old in keys.take((keys.length - 60).clamp(0, keys.length))) {
      log.remove(old);
    }
    await Store.set('sunnahDaily', log);
    if (on) Tracker.markActive();
    setState(() {
      if (on && list.length == total) cheer++;
    });
  }

  @override
  Widget build(BuildContext context) {
    final g = groups;
    if (g == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    final total = g.fold<int>(0, (n, x) => n + (x['items'] as List).length);
    final done = _doneOn(DateTime.now());
    final today = done.length;
    // Last 7 days, oldest first.
    final week = [for (var i = 6; i >= 0; i--) DateTime.now().subtract(Duration(days: i))];
    return Stack(children: [
      AppPage(title: 'السنن اليومية', children: [
        HeroBanner(
          kicker: 'أحيِ سنة كل يوم',
          title: 'السنن اليومية',
          subtitle: '«من أحيا سنةً من سنتي فعمل بها الناس كان له مثل أجر من عمل بها» — أحيِها في يومك أولًا',
          icon: Icons.wb_twilight_rounded,
          colors: G.dusk,
          child: Row(children: [
            SizedBox(
              width: 66,
              height: 66,
              child: Stack(alignment: Alignment.center, children: [
                SizedBox.expand(
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(end: total == 0 ? 0 : today / total),
                    duration: const Duration(milliseconds: 800),
                    curve: Curves.easeOutCubic,
                    builder: (_, v, _) => CircularProgressIndicator(value: v, strokeWidth: 7, strokeCap: StrokeCap.round, color: C.gold, backgroundColor: Colors.white24),
                  ),
                ),
                Text('${toAr(today)}/${toAr(total)}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13)),
              ]),
            ),
            const SizedBox(width: S.md),
            Expanded(
              child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                for (final d in week)
                  Column(children: [
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 400),
                      width: 22,
                      height: 22,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Color.lerp(Colors.white12, C.gold, (_doneOn(d).length / (total == 0 ? 1 : total)).clamp(0.0, 1.0)),
                        border: Border.all(color: dateKey(d) == dateKey() ? Colors.white : Colors.transparent, width: 1.5),
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(const ['ن', 'ث', 'ر', 'خ', 'ج', 'س', 'ح'][d.weekday - 1], style: const TextStyle(color: C.onPrimaryMuted, fontSize: 10.5)),
                  ]),
              ]),
            ),
          ]),
        ),
        for (final grp in g) ...[
          SectionTitle(grp['title']),
          for (final it in grp['items'] as List) _item(it as Map, done.contains(it['id']), total),
        ],
        const AppCard(color: C.goldSoft, child: Text('ابدأ بالقليل وداوم عليه: «أحبّ الأعمال إلى الله أدومها وإن قلّ» (متفق عليه).', textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w600))),
      ]),
      Celebration(trigger: cheer),
    ]);
  }

  Widget _item(Map it, bool on, int total) {
    final expanded = open == it['id'];
    return AppCard(
      onTap: () => _toggle(it['id'], total),
      color: on ? const Color(0xFFF1F9F5) : C.card,
      padding: const EdgeInsets.all(S.md),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeOutBack,
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: on ? C.primary : Colors.transparent,
              borderRadius: BorderRadius.circular(9),
              border: Border.all(color: on ? C.primary : C.border, width: 2),
            ),
            child: AnimatedScale(scale: on ? 1 : 0, duration: const Duration(milliseconds: 260), curve: Curves.easeOutBack, child: const Icon(Icons.check_rounded, color: Colors.white, size: 19)),
          ),
          const SizedBox(width: S.md),
          Expanded(child: Text(it['title'], style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15, color: on ? C.primary : C.text))),
          if (it['href'] != null && routeFor(it['href']) != null)
            IconButton(visualDensity: VisualDensity.compact, onPressed: () => go(context, routeFor(it['href'])!), icon: const Icon(Icons.chevron_left_rounded, color: C.primary), tooltip: 'افتح'),
          IconButton(
            visualDensity: VisualDensity.compact,
            onPressed: () => setState(() => open = expanded ? null : it['id']),
            icon: AnimatedRotation(turns: expanded ? 0.5 : 0, duration: const Duration(milliseconds: 260), child: const Icon(Icons.expand_more_rounded, color: C.muted)),
            tooltip: 'الدليل',
          ),
        ]),
        AnimatedSize(
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: !expanded
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: const EdgeInsetsDirectional.only(start: 40, top: S.xs),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    if (it['detail'] != null) Text(it['detail'], style: const TextStyle(fontFamily: F.serif, fontSize: 17, height: 1.8)),
                    Text(it['source'] ?? '', style: mutedStyle.copyWith(fontSize: 12)),
                  ]),
                ),
        ),
      ]),
    );
  }
}

/// «آداب الدعاء وأوقات الإجابة».
class DuaGuideScreen extends StatefulWidget {
  const DuaGuideScreen({super.key});
  @override
  State<DuaGuideScreen> createState() => _DuaGuideScreenState();
}

class _DuaGuideScreenState extends State<DuaGuideScreen> {
  Map? data;
  String tab = 'times';

  @override
  void initState() {
    super.initState();
    Repo.load('dua_guide').then((d) => mounted ? setState(() => data = d as Map) : null);
  }

  @override
  Widget build(BuildContext context) {
    final d = data;
    if (d == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    final items = d[tab] as List;
    return AppPage(title: 'آداب الدعاء وأوقات الإجابة', children: [
      const HeroBanner(
        kicker: '﴿ادْعُونِي أَسْتَجِبْ لَكُمْ﴾',
        title: 'متى يُستجاب الدعاء؟ وكيف أدعو؟',
        subtitle: 'أوقات وأحوال ثبت أن الدعاء فيها أرجى، وآداب الدعاء من القرآن والسنة الصحيحة',
        icon: Icons.back_hand_rounded,
        colors: G.night,
      ),
      ChipBar<String>(items: [('times', 'أوقات الإجابة (${toAr((d['times'] as List).length)})'), ('adab', 'آداب الدعاء (${toAr((d['adab'] as List).length)})')], value: tab, onChanged: (v) => setState(() => tab = v)),
      for (final (i, it) in items.indexed)
        FadeIn(
          key: ValueKey('$tab$i'),
          index: i < 6 ? i : 6,
          child: AppCard(
            onTap: it['href'] != null && routeFor(it['href']) != null ? () => go(context, routeFor(it['href'])!) : null,
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(
                width: 36,
                height: 36,
                alignment: Alignment.center,
                decoration: BoxDecoration(gradient: LinearGradient(colors: tab == 'times' ? G.gold : G.primary), borderRadius: BorderRadius.circular(12)),
                child: Text(toAr(i + 1), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
              ),
              const SizedBox(width: S.md),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(it['title'], style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16, color: C.primary)),
                  const SizedBox(height: 2),
                  Text(it['detail'] ?? '', style: const TextStyle(fontFamily: F.serif, fontSize: 17.5, height: 1.8)),
                  Text(it['source'] ?? '', style: mutedStyle.copyWith(fontSize: 12)),
                ]),
              ),
            ]),
          ),
        ),
    ]);
  }
}
