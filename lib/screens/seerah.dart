import 'package:material_ui/material_ui.dart';
import '../data/repo.dart';
import '../routes.dart';
import '../services/story_audio.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../widgets/story_listen.dart';
import '../widgets/ui.dart';

/// «السيرة النبوية»: the Prophet's ﷺ life as a timeline (phase by phase, with his age at each
/// event), plus his description, the Mothers of the Believers, his children and the ghazawat.
class SeerahScreen extends StatefulWidget {
  const SeerahScreen({super.key});
  @override
  State<SeerahScreen> createState() => _SeerahScreenState();
}

class _SeerahScreenState extends State<SeerahScreen> {
  Map? data;
  String tab = 'timeline';
  String? phase;

  static const _phaseColors = [
    [Color(0xFF7A5A2E), Color(0xFF4A3414)],
    [Color(0xFF557A2E), Color(0xFF2E4A17)],
    [Color(0xFF2D6E8E), Color(0xFF173E52)],
    [Color(0xFF5B5BA8), Color(0xFF33336E)],
    [Color(0xFF8C3B33), Color(0xFF5A211B)],
    [Color(0xFF3F6B3A), Color(0xFF213D1E)],
  ];

  @override
  void initState() {
    super.initState();
    Repo.load('seerah').then((v) => mounted ? setState(() => data = v) : null);
  }

  @override
  Widget build(BuildContext context) {
    final d = data;
    if (d == null) return const LoadingPage();
    final phases = ((d['phases'] as List?) ?? const []).cast<Map>();
    final events = phases.fold<int>(0, (n, p) => n + ((p['events'] as List?)?.length ?? 0));
    return AppPage(title: 'السيرة النبوية', children: [
      HeroBanner(
        kicker: 'صلى الله عليه وسلم',
        title: 'سيرة النبي محمد ﷺ',
        subtitle: (d['intro'] ?? '').toString(),
        icon: Icons.mosque_rounded,
        stats: [(events, 'حدثًا'), (((d['battles'] as List?) ?? const []).length, 'غزوة')],
      ),
      AppButton('رتّب أحداث السيرة', icon: Icons.timeline_rounded, outline: true, onPressed: () => go(context, routeFor('/seerah-order')!)),
      const SeriesListen(title: 'استمع إلى السيرة', note: 'سلاسل مسموعة تحكي السيرة من أولها، وتعمل حلقاتها واحدة بعد الأخرى', load: StoryAudio.seerah),
      ChipBar<String>(
        items: const [('timeline', 'الخط الزمني'), ('profile', 'التعريف به ﷺ'), ('wives', 'أمهات المؤمنين'), ('children', 'أولاده'), ('battles', 'الغزوات')],
        value: tab,
        onChanged: (v) => setState(() => tab = v),
      ),
      ...switch (tab) {
        'profile' => [for (final p in ((d['profile'] as List?) ?? const []).cast<Map>()) _article(p['title'], p['body'])],
        'wives' => _people(((d['wives'] as List?) ?? const []).cast<Map>(), Icons.favorite_rounded, C.rose, C.roseSoft),
        'children' => _people(((d['children'] as List?) ?? const []).cast<Map>(), Icons.child_care_rounded, C.sky, C.skySoft),
        'battles' => _battles(((d['battles'] as List?) ?? const []).cast<Map>()),
        _ => _timeline(phases),
      },
    ]);
  }

  Widget _article(Object? title, Object? body) => AppCard(
        padding: const EdgeInsets.all(S.lg),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('$title', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16.5, color: C.primary)),
          const SizedBox(height: 6),
          Text('${body ?? ''}', style: bodyStyle.copyWith(height: 1.95)),
        ]),
      );

  List<Widget> _timeline(List<Map> phases) {
    final shown = phase ?? (phases.isEmpty ? null : phases.first['id']);
    return [
      ChipBar<String>(
        items: [for (final p in phases) (p['id'].toString(), p['title'].toString())],
        value: shown,
        onChanged: (v) => setState(() => phase = v),
        fill: C.paper,
      ),
      for (final (pi, p) in phases.indexed)
        if (p['id'] == shown) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: S.lg, vertical: S.md),
            decoration: BoxDecoration(gradient: LinearGradient(colors: _phaseColors[pi % _phaseColors.length]), borderRadius: BorderRadius.circular(R.lg)),
            child: Row(children: [
              Expanded(child: Text(p['title'] ?? '', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 17))),
              if ((p['range'] ?? '').toString().isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                  decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(99)),
                  child: Text(p['range'], style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 12.5)),
                ),
            ]),
          ),
          for (final (k, e) in ((p['events'] as List?) ?? const []).cast<Map>().indexed)
            _Event(e: e, last: k == ((p['events'] as List).length - 1), color: _phaseColors[pi % _phaseColors.length].first),
          if (pi < phases.length - 1)
            AppButton('المرحلة التالية: ${phases[pi + 1]['title']}', outline: true, icon: Icons.arrow_forward_rounded, iconEnd: true, onPressed: () => setState(() => phase = phases[pi + 1]['id'])),
        ],
    ];
  }

  List<Widget> _people(List<Map> list, IconData icon, Color c, Color bg) => [
        for (final (i, p) in list.indexed)
          AppCard(
            padding: const EdgeInsets.all(S.md),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(
                width: 34,
                height: 34,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
                child: Text(toAr(i + 1), style: TextStyle(color: c, fontWeight: FontWeight.w800)),
              ),
              const SizedBox(width: S.md),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(p['name'] ?? '', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5)),
                  if ((p['note'] ?? '').toString().isNotEmpty) Text(p['note'], style: const TextStyle(fontSize: 14, height: 1.7)),
                ]),
              ),
            ]),
          ),
      ];

  List<Widget> _battles(List<Map> list) => [
        for (final b in list)
          AppCard(
            padding: const EdgeInsets.all(S.md),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                Icon(Icons.shield_moon_rounded, color: C.gold, size: 20),
                const SizedBox(width: S.sm),
                Expanded(child: Text(b['name'] ?? '', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5, color: C.primary))),
                if ((b['when'] ?? '').toString().isNotEmpty) Text(b['when'], style: TextStyle(color: C.gold, fontWeight: FontWeight.w700, fontSize: 12.5)),
              ]),
              if ((b['note'] ?? '').toString().isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text(b['note'], style: const TextStyle(fontSize: 14, height: 1.7))),
            ]),
          ),
      ];
}

/// One event on the timeline: a dot with the Prophet's ﷺ age, a line down to the next event, and the card.
class _Event extends StatelessWidget {
  final Map e;
  final bool last;
  final Color color;
  const _Event({required this.e, required this.last, required this.color});

  @override
  Widget build(BuildContext context) {
    final age = e['age'];
    return IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SizedBox(
          width: 46,
          child: Column(children: [
            Container(
              width: 42,
              padding: const EdgeInsets.symmetric(vertical: 4),
              decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(12)),
              child: Column(children: [
                Text(age == null ? '•' : toAr(age), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 15, height: 1.2)),
                if (age != null) const Text('سنة', style: TextStyle(color: C.onFillSoft, fontSize: 9.5, height: 1.2)),
              ]),
            ),
            if (!last) Expanded(child: Container(width: 2, margin: const EdgeInsets.only(top: 4), color: C.border)),
          ]),
        ),
        const SizedBox(width: S.sm),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(bottom: S.sm),
            child: AppCard(
              padding: const EdgeInsets.all(S.md),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(e['title'] ?? '', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5)),
                if ((e['when'] ?? '').toString().isNotEmpty) Text(e['when'], style: TextStyle(color: C.gold, fontWeight: FontWeight.w700, fontSize: 12.5)),
                if ((e['body'] ?? '').toString().isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text(e['body'], style: const TextStyle(fontSize: 14.5, height: 1.85))),
                if ((e['lesson'] ?? '').toString().isNotEmpty)
                  Container(
                    margin: const EdgeInsets.only(top: S.sm),
                    padding: const EdgeInsets.all(S.sm + 2),
                    decoration: BoxDecoration(color: C.goldSoft, borderRadius: BorderRadius.circular(R.sm)),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Icon(Icons.lightbulb_rounded, size: 17, color: C.gold),
                      const SizedBox(width: 6),
                      Expanded(child: Text(e['lesson'], style: const TextStyle(fontSize: 13, height: 1.6))),
                    ]),
                  ),
                if ((e['ref'] ?? '').toString().isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text(e['ref'], style: mutedStyle.copyWith(fontSize: 11.5))),
              ]),
            ),
          ),
        ),
      ]),
    );
  }
}
