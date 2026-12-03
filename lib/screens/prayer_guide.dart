import 'package:material_ui/material_ui.dart';
import '../data/repo.dart';
import '../routes.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../widgets/ui.dart';

/// Practical prayer guide: pray along step by step, wudu, and the rakah table.
class PrayerGuideScreen extends StatefulWidget {
  const PrayerGuideScreen({super.key});
  @override
  State<PrayerGuideScreen> createState() => _PrayerGuideScreenState();
}

class _PrayerGuideScreenState extends State<PrayerGuideScreen> {
  Map<String, dynamic>? g, steps;
  String pick = 'fajr';

  @override
  void initState() {
    super.initState();
    Future.wait([Repo.prayerGuide(), Repo.prayerSteps()]).then((v) => mounted ? setState(() => (g = v[0], steps = v[1])) : null);
  }

  @override
  Widget build(BuildContext context) {
    final data = g, st = steps;
    if (data == null || st == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    final prayers = data['PRAYERS'] as List;
    final p = prayers.firstWhere((x) => x['key'] == pick);
    final count = (st[pick] as List).length;
    final wudu = data['WUDU'] as List;
    return AppPage(title: 'دليل الصلاة', children: [
      const HeroBanner(kicker: 'المرشد العملي', title: 'تعلّم الصلاة خطوة بخطوة', subtitle: 'بالأذكار والأحكام، من الوضوء حتى التسليم', icon: Icons.mosque_rounded),
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('صلِّ معي', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 18)),
          const SizedBox(height: S.sm),
          ChipBar<String>(items: [for (final x in prayers) (x['key'] as String, '${x['name']} ${toAr(x['rakahs'])}')], value: pick, onChanged: (v) => setState(() => pick = v)),
          const SizedBox(height: S.md),
          Text('صلاة ${p['name']}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 20, color: C.primary)),
          Text('${arCount(p['rakahs'], rakahsN)} · ${arCount(count, const Noun('خطوة واحدة', 'خطوتان', 'خطوات', 'خطوة'))}${(p['loud'] as List?)?.isNotEmpty == true ? ' · جهرية' : ' · سرية'}', style: mutedStyle),
          const SizedBox(height: S.md),
          AppButton('ابدأ خطوة بخطوة', icon: Icons.play_arrow_rounded, onPressed: () => go(context, StepsScreen(title: 'صلاة ${p['name']}', steps: st[pick]))),
        ]),
      ),
      AppCard(
        onTap: () => go(context, StepsScreen(title: 'الوضوء', steps: wudu, wudu: true, note: data['WUDU_NOTE'])),
        child: Row(children: [
          const IconCircle(Icons.water_drop_rounded, color: C.sky, bg: C.skySoft),
          const SizedBox(width: S.md),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('الوضوء خطوة بخطوة', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 17)),
              Text('${arCount(wudu.length, const Noun('خطوة واحدة', 'خطوتان', 'خطوات', 'خطوة'))} بالترتيب، مع الفرائض والسنن والذكر بعده', style: mutedStyle),
            ]),
          ),
          const Icon(Icons.chevron_left_rounded, color: C.muted),
        ]),
      ),
      const SectionTitle('عدد الركعات والسنن الرواتب'),
      AppCard(
        padding: EdgeInsets.zero,
        child: Table(
          columnWidths: const {0: FlexColumnWidth(1.1), 1: FlexColumnWidth(0.7), 2: FlexColumnWidth(1.4), 3: FlexColumnWidth(1.2)},
          children: [
            TableRow(decoration: const BoxDecoration(color: C.primary, borderRadius: BorderRadius.vertical(top: Radius.circular(R.lg))), children: [
              for (final h in ['الصلاة', 'الفرض', 'قبلها', 'بعدها']) _cell(h, header: true),
            ]),
            for (var i = 0; i < prayers.length; i++)
              if (prayers[i]['key'] != 'nafl')
                TableRow(decoration: BoxDecoration(color: i.isOdd ? C.paper : C.card), children: [
                  _cell(prayers[i]['name'], bold: true),
                  _cell(toAr(prayers[i]['rakahs']), bold: true),
                  _cell(prayers[i]['before'] ?? '—'),
                  _cell(prayers[i]['after'] ?? '—'),
                ]),
          ],
        ),
      ),
      Text('في صحيح مسلم: من صلّى ثنتي عشرة ركعة تطوعًا في يومه وليلته بنى الله له بيتًا في الجنة — وهي السنن الرواتب في هذا الجدول.', style: mutedStyle),
    ]);
  }

  Widget _cell(String t, {bool header = false, bool bold = false}) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
        child: Text(t, textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, fontWeight: header || bold ? FontWeight.w700 : FontWeight.w400, color: header ? Colors.white : (bold ? C.primary : C.text))),
      );
}

/// One step per page: posture, what to do, what to say, and its ruling.
class StepsScreen extends StatefulWidget {
  final String title;
  final List<dynamic> steps;
  final bool wudu;
  final String? note;
  const StepsScreen({super.key, required this.title, required this.steps, this.wudu = false, this.note});
  @override
  State<StepsScreen> createState() => _StepsScreenState();
}

class _StepsScreenState extends State<StepsScreen> {
  final ctl = PageController();
  int i = 0;

  static const _postureIcon = {
    'takbir': Icons.front_hand_rounded,
    'qiyam': Icons.accessibility_new_rounded,
    'ruku': Icons.airline_seat_flat_angled_rounded,
    'itidal': Icons.accessibility_rounded,
    'sujud': Icons.self_improvement_rounded,
    'jalsa': Icons.event_seat_rounded,
    'tashahhud': Icons.event_seat_rounded,
    'salamRight': Icons.arrow_forward_rounded,
    'salamLeft': Icons.arrow_back_rounded,
  };

  @override
  void dispose() {
    ctl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final steps = widget.steps;
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: S.lg),
          child: LinearProgressIndicator(value: (i + 1) / steps.length, color: C.gold, backgroundColor: C.goldSoft, minHeight: 6, borderRadius: BorderRadius.circular(99)),
        ),
        Padding(padding: const EdgeInsets.only(top: 6), child: Text('الخطوة ${toAr(i + 1)} من ${toAr(steps.length)}', style: mutedStyle)),
        Expanded(
          child: PageView.builder(
            controller: ctl,
            itemCount: steps.length,
            onPageChanged: (v) => setState(() => i = v),
            itemBuilder: (_, k) {
              final s = steps[k];
              final say = (s['say'] as List?) ?? [];
              final how = (s['how'] as List?) ?? [];
              return ListView(padding: const EdgeInsets.all(S.lg), children: [
                Center(
                  child: Container(
                    width: 120,
                    height: 120,
                    decoration: const BoxDecoration(color: C.primarySoft, shape: BoxShape.circle),
                    child: TweenAnimationBuilder<double>(
                      key: ValueKey(k),
                      tween: Tween(begin: 0, end: 1),
                      duration: const Duration(milliseconds: 420),
                      curve: Curves.easeOutBack,
                      builder: (_, v, child) => Opacity(opacity: v.clamp(0, 1), child: Transform.scale(scale: 0.6 + 0.4 * v, child: child)),
                      child: Icon(widget.wudu ? iconFor(s['icon']) : (_postureIcon[s['posture']] ?? Icons.mosque_rounded), size: 60, color: C.primary),
                    ),
                  ),
                ),
                const SizedBox(height: S.md),
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  if ((s['rakah'] ?? 0) > 0) _pill('الركعة ${toAr(s['rakah'])}', C.goldSoft, C.primary),
                  if (s['ruling'] != null) _pill(s['ruling'], C.primarySoft, C.primary),
                ]),
                const SizedBox(height: S.sm),
                Text(s['title'], textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 22, color: C.primary)),
                const SizedBox(height: S.md),
                for (final h in how)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const Padding(padding: EdgeInsets.only(top: 10), child: Icon(Icons.circle, size: 7, color: C.gold)),
                      const SizedBox(width: 8),
                      Expanded(child: Text(h, style: bodyStyle)),
                    ]),
                  ),
                for (final x in say)
                  Container(
                    margin: const EdgeInsets.only(top: S.sm),
                    padding: const EdgeInsets.all(S.md),
                    decoration: BoxDecoration(color: C.paper, borderRadius: BorderRadius.circular(R.md), border: Border.all(color: C.border)),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Text(x['text'], textAlign: TextAlign.center, style: serifStyle),
                      if (x['times'] != null) Text('(${arCount(x['times'], timesN)})', textAlign: TextAlign.center, style: mutedStyle.copyWith(color: C.gold)),
                      if (x['source'] != null) Text(x['source'], textAlign: TextAlign.center, style: mutedStyle),
                    ]),
                  ),
                if (s['rulingNote'] != null) Padding(padding: const EdgeInsets.only(top: S.md), child: Text(s['rulingNote'], style: mutedStyle)),
                if (k == steps.length - 1 && widget.note != null) Padding(padding: const EdgeInsets.only(top: S.md), child: Text(widget.note!, style: mutedStyle)),
              ]);
            },
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.all(S.lg),
            child: Row(children: [
              Expanded(child: AppButton('السابقة', outline: true, onPressed: i == 0 ? null : () => ctl.previousPage(duration: const Duration(milliseconds: 280), curve: Curves.easeOut))),
              const SizedBox(width: S.sm),
              Expanded(
                child: AppButton(
                  i == steps.length - 1 ? 'تمّ بحمد الله' : 'التالية',
                  onPressed: () => i == steps.length - 1 ? Navigator.pop(context) : ctl.nextPage(duration: const Duration(milliseconds: 280), curve: Curves.easeOut),
                ),
              ),
            ]),
          ),
        ),
      ]),
    );
  }

  Widget _pill(String t, Color bg, Color fg) => Container(
        margin: const EdgeInsets.symmetric(horizontal: 3),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(99)),
        child: Text(t, style: TextStyle(color: fg, fontWeight: FontWeight.w700, fontSize: 12.5)),
      );
}
