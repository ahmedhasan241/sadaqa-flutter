import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../data/repo.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../widgets/ui.dart';

/// «دليل العمرة والحج خطوة بخطوة» from assets/data/manasik.json: one chip per guide (umrah, hajj
/// day by day, ihram prohibitions, visiting the Prophet's ﷺ mosque), steps as a numbered path.
class ManasikScreen extends StatefulWidget {
  const ManasikScreen({super.key});
  @override
  State<ManasikScreen> createState() => _ManasikScreenState();
}

class _ManasikScreenState extends State<ManasikScreen> {
  Map? data;
  String guide = 'umrah';

  @override
  void initState() {
    super.initState();
    Repo.load('manasik').then((v) {
      if (!mounted) return;
      final g = (v['guides'] as List);
      setState(() => (data = v, guide = g.isEmpty ? '' : g.first['id']));
    });
  }

  @override
  Widget build(BuildContext context) {
    final d = data;
    if (d == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    final guides = (d['guides'] as List).cast<Map>();
    final g = guides.firstWhere((x) => x['id'] == guide, orElse: () => guides.first);
    final steps = (g['steps'] as List).cast<Map>();
    final numbered = g['id'] == 'umrah' || g['id'] == 'hajj';
    return AppPage(title: 'دليل العمرة والحج', children: [
      if (d['intro'] != null) Text(d['intro'], style: mutedStyle),
      ChipBar<String>(items: [for (final x in guides) (x['id'] as String, x['title'] as String)], value: g['id'], onChanged: (v) => setState(() => guide = v)),
      HeroBanner(title: g['title'], subtitle: g['subtitle'] ?? '', colors: g['id'] == 'visit' ? G.sky : G.primary),
      for (var i = 0; i < steps.length; i++) _Step(step: steps[i], n: numbered ? i + 1 : null, last: i == steps.length - 1),
      const Text('راجِع أهل العلم في بلدك أو حملتك فيما يُشكل عليك، فبعض المسائل فيها خلاف معتبر.', style: TextStyle(color: C.muted, fontSize: 12), textAlign: TextAlign.center),
    ]);
  }
}

class _Step extends StatelessWidget {
  final Map step;
  final int? n;
  final bool last;
  const _Step({required this.step, required this.n, required this.last});

  @override
  Widget build(BuildContext context) {
    final points = ((step['points'] as List?) ?? const []).cast<String>();
    final dhikr = ((step['dhikr'] as List?) ?? const []).cast<Map>();
    return IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        // The path: a numbered dot and a line down to the next step.
        SizedBox(
          width: 34,
          child: Column(children: [
            Container(
              width: 30,
              height: 30,
              alignment: Alignment.center,
              decoration: const BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(colors: G.gold)),
              child: n == null
                  ? const Icon(Icons.check_rounded, color: Colors.white, size: 18)
                  : Text(toAr(n!), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 14)),
            ),
            if (!last) Expanded(child: Container(width: 2, margin: const EdgeInsets.only(top: 4), color: C.border)),
          ]),
        ),
        const SizedBox(width: S.sm),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(bottom: S.xs),
            child: AppCard(
              padding: const EdgeInsets.all(S.md),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(step['title'] ?? '', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16.5, color: C.primary)),
                if ((step['when'] ?? '').toString().isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(step['when'], style: const TextStyle(color: C.gold, fontWeight: FontWeight.w700, fontSize: 12.5)),
                  ),
                if ((step['body'] ?? '').toString().isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text(step['body'], style: bodyStyle.copyWith(fontSize: 15))),
                for (final p in points)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const Padding(padding: EdgeInsets.only(top: 9), child: Icon(Icons.circle, size: 6, color: C.gold)),
                      const SizedBox(width: S.sm),
                      Expanded(child: Text(p, style: const TextStyle(fontSize: 14.5, height: 1.7))),
                    ]),
                  ),
                for (final z in dhikr)
                  Container(
                    margin: const EdgeInsets.only(top: S.sm),
                    padding: const EdgeInsets.all(S.md),
                    decoration: BoxDecoration(color: C.paper, borderRadius: BorderRadius.circular(R.md), border: Border.all(color: C.border)),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Text(z['text'] ?? '', textAlign: TextAlign.center, style: serifStyle.copyWith(fontSize: 19)),
                      Row(children: [
                        Expanded(child: Text(z['source'] ?? '', style: const TextStyle(color: C.muted, fontSize: 12))),
                        IconButton(
                          tooltip: 'نسخ',
                          visualDensity: VisualDensity.compact,
                          onPressed: () {
                            Clipboard.setData(ClipboardData(text: z['text'] ?? ''));
                            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم النسخ')));
                          },
                          icon: const Icon(Icons.copy_rounded, size: 18, color: C.muted),
                        ),
                      ]),
                    ]),
                  ),
                if ((step['note'] ?? '').toString().isNotEmpty)
                  Container(
                    margin: const EdgeInsets.only(top: S.sm),
                    padding: const EdgeInsets.all(S.sm + 2),
                    decoration: BoxDecoration(color: C.goldSoft, borderRadius: BorderRadius.circular(R.sm)),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const Icon(Icons.info_outline_rounded, size: 18, color: C.gold),
                      const SizedBox(width: S.sm),
                      Expanded(child: Text(step['note'], style: const TextStyle(fontSize: 13, height: 1.6))),
                    ]),
                  ),
              ]),
            ),
          ),
        ),
      ]),
    );
  }
}
