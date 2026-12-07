import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../data/repo.dart';
import '../routes.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../widgets/ui.dart';
import 'my_duas.dart';
import 'prophets.dart';

/// Gradient for a feeling's `color` key in assets/data/feelings.json.
List<Color> feelColors(Object? key) => switch ('$key') {
      'gold' => G.gold,
      'sky' => G.sky,
      'rose' => G.rose,
      'night' => G.night,
      'dusk' => G.dusk,
      _ => G.primary,
    };

/// «آيات لمشاعرك»: pick how you feel, and read comforting ayat, authentic hadith, du'as and
/// practical steps from the Sunnah for that state (assets/data/feelings.json).
class FeelingsScreen extends StatefulWidget {
  /// Opens straight on this feeling (from the home strip).
  final String? initial;
  const FeelingsScreen({super.key, this.initial});
  @override
  State<FeelingsScreen> createState() => _FeelingsScreenState();
}

class _FeelingsScreenState extends State<FeelingsScreen> {
  Map? data;

  @override
  void initState() {
    super.initState();
    Repo.load('feelings').then((v) {
      if (!mounted) return;
      setState(() => data = v);
      final list = ((v['feelings'] as List?) ?? const []).cast<Map>();
      final i = list.indexWhere((f) => f['id'] == widget.initial);
      if (i >= 0) WidgetsBinding.instance.addPostFrameCallback((_) => go(context, FeelingScreen(all: list, index: i)));
    });
  }

  @override
  Widget build(BuildContext context) {
    final d = data;
    if (d == null) return const LoadingPage(title: 'آيات لمشاعرك');
    final list = ((d['feelings'] as List?) ?? const []).cast<Map>();
    return AppPage(title: 'آيات لمشاعرك', children: [
      HeroBanner(
        kicker: 'كيف حالك الآن؟',
        title: 'آيات وأدعية لمشاعرك',
        subtitle: '﴿أَلَا بِذِكْرِ ٱللَّهِ تَطْمَئِنُّ ٱلْقُلُوبُ﴾ [الرعد: ٢٨]\n${d['intro'] ?? ''}'.trim(),
        icon: Icons.favorite_rounded,
        colors: G.dusk,
        stats: [(list.length, 'حالة'), (list.fold<int>(0, (n, f) => n + ((f['ayat'] as List?)?.length ?? 0)), 'آية')],
      ),
      const SectionTitle('اختر ما تشعر به'),
      FeelingGrid(list: list, onTap: (i) => go(context, FeelingScreen(all: list, index: i))),
      Text('ليست بديلًا عن الطبيب ولا عن طلب المساعدة؛ إن ثقل عليك الحزن أو القلق فتحدّث مع من تثق به أو مع مختص.', textAlign: TextAlign.center, style: mutedStyle.copyWith(fontSize: 12)),
    ]);
  }
}

/// The feelings as soft, colourful squares (emoji + name), three per row.
class FeelingGrid extends StatelessWidget {
  final List<Map> list;
  final ValueChanged<int> onTap;
  const FeelingGrid({super.key, required this.list, required this.onTap});
  @override
  Widget build(BuildContext context) => TileGrid([
        for (final (i, f) in list.indexed)
          Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(R.lg),
              onTap: () => onTap(i),
              child: Ink(
                height: 96,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(R.lg),
                  color: C.card,
                  border: Border.all(color: feelColors(f['color']).first.withValues(alpha: C.dark ? 0.45 : 0.25)),
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [feelColors(f['color']).first.withValues(alpha: C.dark ? 0.28 : 0.12), C.card],
                  ),
                ),
                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Text('${f['emoji'] ?? '🤍'}', style: const TextStyle(fontSize: 30)),
                  const SizedBox(height: 4),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Text('${f['title'] ?? ''}', maxLines: 2, textAlign: TextAlign.center, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, height: 1.3)),
                  ),
                ]),
              ),
            ),
          ),
      ]);
}

/// One feeling: a gentle word, ayat, hadith, du'as (copy / add to «دعواتي») and practical steps.
class FeelingScreen extends StatefulWidget {
  final List<Map> all;
  final int index;
  const FeelingScreen({super.key, required this.all, required this.index});
  @override
  State<FeelingScreen> createState() => _FeelingScreenState();
}

class _FeelingScreenState extends State<FeelingScreen> {
  late int i = widget.index;
  final scroll = ScrollController();

  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  void _copy(String text) {
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم النسخ')));
  }

  @override
  Widget build(BuildContext context) {
    final f = widget.all[i];
    final colors = feelColors(f['color']);
    final ayat = ((f['ayat'] as List?) ?? const []).cast<Map>();
    final hadith = ((f['hadith'] as List?) ?? const []).cast<Map>();
    final duas = ((f['duas'] as List?) ?? const []).cast<Map>();
    final actions = ((f['actions'] as List?) ?? const []).map((e) => '$e').toList();
    Widget head(String t, IconData icon) => Padding(
          padding: const EdgeInsets.only(top: S.sm),
          child: Row(children: [Icon(icon, color: colors.first, size: 20), const SizedBox(width: S.sm), Text(t, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17))]),
        );
    final children = <Widget>[
      HeroBanner(
        kicker: 'آيات وأدعية',
        title: '${f['emoji'] ?? ''} ${f['title'] ?? ''}'.trim(),
        subtitle: (f['lead'] ?? '').toString(),
        icon: Icons.favorite_rounded,
        colors: colors,
      ),
      if (ayat.isNotEmpty) head('آيات تطمئن قلبك', Icons.menu_book_rounded),
      for (final a in ayat)
        Container(
          padding: const EdgeInsets.fromLTRB(S.lg, S.md, S.lg, S.xs),
          decoration: BoxDecoration(color: C.paper, borderRadius: BorderRadius.circular(R.lg), border: Border.all(color: C.border)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('﴿${a['text']}﴾', textAlign: TextAlign.center, style: quranStyle.copyWith(fontSize: 21.5)),
            if ((a['note'] ?? '').toString().isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text('${a['note']}', style: const TextStyle(fontSize: 13.5, height: 1.7))),
            Row(children: [
              Expanded(child: Text('[${surahName(a['s'])}: ${toAr(a['a'])}]', style: mutedStyle.copyWith(fontSize: 12))),
              IconButton(
                tooltip: 'نسخ',
                visualDensity: VisualDensity.compact,
                onPressed: () => _copy('﴿${a['text']}﴾ [${surahName(a['s'])}: ${a['a']}]'),
                icon: Icon(Icons.copy_rounded, size: 18, color: C.muted),
              ),
            ]),
          ]),
        ),
      if (hadith.isNotEmpty) head('من هدي النبي ﷺ', Icons.format_quote_rounded),
      for (final h in hadith)
        AppCard(
          padding: const EdgeInsets.all(S.md),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('${h['text'] ?? ''}', style: serifStyle.copyWith(fontSize: 18.5)),
            Text('${h['source'] ?? ''}', style: mutedStyle.copyWith(fontSize: 12)),
          ]),
        ),
      if (duas.isNotEmpty) head('ادعُ بهذا', Icons.back_hand_rounded),
      for (final d in duas)
        AppCard(
          padding: const EdgeInsets.fromLTRB(S.md, S.md, S.md, S.xs),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('${d['text'] ?? ''}', textAlign: TextAlign.center, style: serifStyle.copyWith(fontSize: 19.5)),
            Text('${d['source'] ?? ''}', textAlign: TextAlign.center, style: mutedStyle.copyWith(fontSize: 12)),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              TextButton.icon(
                onPressed: () async {
                  final added = await addToMyDuas('${d['text']}', kind: f['id'] == 'sick' ? 'sick' : 'self', source: '${d['source'] ?? ''}');
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(added ? 'أُضيف إلى «دعواتي»' : 'موجود في «دعواتي» من قبل')));
                  }
                },
                icon: const Icon(Icons.playlist_add_rounded, size: 19),
                label: const Text('أضف إلى دعواتي'),
              ),
              TextButton.icon(onPressed: () => _copy('${d['text']}\n${d['source'] ?? ''}'), icon: const Icon(Icons.copy_rounded, size: 17), label: const Text('نسخ')),
            ]),
          ]),
        ),
      if (actions.isNotEmpty) head('خطوات من السنة', Icons.directions_walk_rounded),
      if (actions.isNotEmpty)
        AppCard(
          padding: const EdgeInsets.all(S.md),
          color: C.goldSoft,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (final (k, a) in actions.indexed)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Container(
                    width: 22,
                    height: 22,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: C.goldFill, shape: BoxShape.circle),
                    child: Text(toAr(k + 1), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 12)),
                  ),
                  const SizedBox(width: S.sm),
                  Expanded(child: Text(a, style: const TextStyle(fontSize: 14.5, height: 1.7))),
                ]),
              ),
          ]),
        ),
      const SectionTitle('مشاعر أخرى'),
      Wrap(spacing: 6, runSpacing: 6, children: [
        for (final (k, o) in widget.all.indexed)
          if (k != i)
            ActionChip(
              label: Text('${o['emoji'] ?? ''} ${o['title'] ?? ''}'),
              backgroundColor: C.card,
              side: BorderSide(color: C.border),
              onPressed: () {
                setState(() => i = k);
                scroll.jumpTo(0);
              },
            ),
      ]),
    ];
    return Scaffold(
      appBar: AppBar(title: Text('${f['title'] ?? ''}')),
      body: ListView.separated(
        controller: scroll,
        padding: const EdgeInsets.fromLTRB(S.lg, S.sm, S.lg, 48),
        itemCount: children.length,
        separatorBuilder: (_, _) => const SizedBox(height: S.md),
        itemBuilder: (_, k) => children[k],
      ),
    );
  }
}
