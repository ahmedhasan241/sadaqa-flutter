import 'dart:async';
import 'package:material_ui/material_ui.dart';
import '../routes.dart';
import '../services/blessed.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../widgets/daily_cards.dart';
import '../widgets/share_card.dart';
import '../widgets/ui.dart';

/// «أوقات الفضل اليوم»: today's day, Fajr to Fajr, as a timeline of what each part is for, with its
/// evidence. The part we are in is open and marked «الآن»; tap any other to read it.
class BlessedTimesScreen extends StatefulWidget {
  const BlessedTimesScreen({super.key});
  @override
  State<BlessedTimesScreen> createState() => _BlessedTimesScreenState();
}

class _BlessedTimesScreenState extends State<BlessedTimesScreen> {
  List<Blessed> cycle = [];
  Map<String, Map> texts = {};
  String city = '';
  Timer? tick;
  final open = <int>{};

  @override
  void initState() {
    super.initState();
    _load();
    tick = Timer.periodic(const Duration(seconds: 30), (_) {
      if (!mounted) return;
      if (cycle.isNotEmpty && !DateTime.now().isBefore(cycle.last.end)) {
        open.clear();
        _load();
      } else {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    tick?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    final (c, iq) = await blessedInputs();
    final t = await blessedTexts();
    if (!mounted) return;
    setState(() {
      city = c.name;
      // «استعد للصلاة» is a few minutes before each prayer: the home card shows it, the list doesn't.
      cycle = blessedCycle(c, DateTime.now(), iqama: iq).where((b) => b.id != 'prep').toList();
      texts = t;
    });
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final cur = cycle.indexWhere((b) => b.covers(now));
    final b = cur < 0 ? null : cycle[cur];
    final t = b == null ? null : texts[b.id];
    return AppPage(title: 'أوقات الفضل اليوم', children: [
      HeroBanner(
        kicker: b == null ? 'من الفجر إلى الفجر' : 'الآن · ${leftLabel(b.end.difference(now))}',
        title: b == null || t == null ? 'أوقات الفضل اليوم' : blessedTitle(b, t),
        subtitle: t == null ? 'لكل وقت من يومك عبادة تناسبه، بدليلها من القرآن والسنة الصحيحة' : '${t['what']}',
        icon: blessedIcon(t?['icon'] as String?),
        colors: t == null ? G.night : [for (final c in t['colors'] as List) deepForWhite(hexColor('$c'))],
      ),
      Text(
        'لكل جزء من يومك سنة تُحيا أو دعاء يُرجى قبوله. المواقيت حسب ${city.isEmpty ? 'مدينتك' : city}، ومدة الإقامة كما ضبطتها في إعدادات التنبيهات.',
        style: mutedStyle,
      ),
      Column(children: [
        for (var i = 0; i < cycle.length; i++)
          _Row(
            b: cycle[i],
            t: texts[cycle[i].id] ?? const {},
            now: now,
            first: i == 0,
            last: i == cycle.length - 1,
            open: i == cur || open.contains(i),
            onTap: i == cur ? null : () => setState(() => open.contains(i) ? open.remove(i) : open.add(i)),
          ),
      ]),
    ]);
  }
}

class _Row extends StatelessWidget {
  final Blessed b;
  final Map t;
  final DateTime now;
  final bool first, last, open;
  final VoidCallback? onTap;
  const _Row({required this.b, required this.t, required this.now, required this.first, required this.last, required this.open, this.onTap});

  @override
  Widget build(BuildContext context) {
    final current = b.covers(now), past = !now.isBefore(b.end);
    final colors = [for (final c in (t['colors'] as List? ?? const ['#536729', '#2F3C17'])) deepForWhite(hexColor('$c'))];
    final text = '${t['text'] ?? ''}';
    final route = routeFor('${t['route'] ?? ''}');
    final dot = current ? colors.first : (past ? C.border : C.gold);
    return Opacity(
      opacity: past ? 0.55 : 1,
      child: IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SizedBox(
            width: 58,
            child: Padding(
              padding: const EdgeInsets.only(top: 14),
              child: Text(clock(b.start), textAlign: TextAlign.center, style: TextStyle(fontWeight: current ? FontWeight.w900 : FontWeight.w600, fontSize: 12.5, color: current ? C.ink(colors.first) : C.muted)),
            ),
          ),
          // The line of the day with a dot for each part.
          SizedBox(
            width: 22,
            child: Column(children: [
              Container(width: 2, height: 16, color: first ? Colors.transparent : C.border),
              Container(
                width: current ? 14 : 10,
                height: current ? 14 : 10,
                decoration: BoxDecoration(color: dot, shape: BoxShape.circle, border: current ? Border.all(color: C.goldSoft, width: 3) : null),
              ),
              Expanded(child: Container(width: 2, color: last ? Colors.transparent : C.border)),
            ]),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: S.sm),
              child: AppCard(
                onTap: onTap,
                padding: const EdgeInsets.all(S.md),
                color: current ? C.goldSoft : null,
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Row(children: [
                    Icon(blessedIcon(t['icon'] as String?), size: 19, color: current ? colors.first : C.gold),
                    const SizedBox(width: 6),
                    Expanded(child: Text(blessedTitle(b, t), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: C.text))),
                    if (current)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
                        decoration: BoxDecoration(color: C.deep(colors.first), borderRadius: BorderRadius.circular(99)),
                        child: const Text('الآن', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 11.5)),
                      )
                    else
                      Icon(open ? Icons.expand_less_rounded : Icons.expand_more_rounded, color: C.muted, size: 20),
                  ]),
                  Text('${t['what'] ?? ''}', style: mutedStyle.copyWith(fontSize: 13)),
                  Text('حتى ${clock(b.end)}${current ? ' · ${leftLabel(b.end.difference(now))}' : ''}', style: mutedStyle.copyWith(fontSize: 11.5, color: current ? C.ink(colors.first) : null)),
                  if (open) ...[
                    const SizedBox(height: S.sm),
                    Container(
                      padding: const EdgeInsets.all(S.md),
                      decoration: BoxDecoration(color: C.paper, borderRadius: BorderRadius.circular(R.md), border: BorderDirectional(start: BorderSide(color: C.gold, width: 3))),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        Text(text, style: evidenceStyle(text, color: C.text, size: 15.5)),
                        Row(children: [
                          Expanded(child: Text('${t['source'] ?? ''}', style: mutedStyle.copyWith(fontSize: 12, color: C.gold))),
                          ShareCardButton(ShareContent(label: blessedTitle(b, t), text: text, source: '${t['source'] ?? ''}', font: text.startsWith('﴿') ? CardFont.quran : CardFont.serif), color: C.gold),
                        ]),
                      ]),
                    ),
                    if (route != null) ...[
                      const SizedBox(height: S.sm),
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: FilledButton.tonalIcon(
                          style: FilledButton.styleFrom(backgroundColor: C.primarySoft, foregroundColor: C.primary),
                          onPressed: () => go(context, route),
                          icon: const Icon(Icons.open_in_new_rounded, size: 18),
                          label: Text('${t['label'] ?? 'افتح'}'),
                        ),
                      ),
                    ],
                  ],
                ]),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}
