import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';
import '../data/repo.dart';
import '../routes.dart';
import '../services/store.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../widgets/share_card.dart';
import '../widgets/ui.dart';
import 'prayer_guide.dart';

/// The Islamic encyclopedia: 278 topics in 26 sections, searchable, works offline.
class LearnScreen extends StatefulWidget {
  const LearnScreen({super.key});
  @override
  State<LearnScreen> createState() => _LearnScreenState();
}

class _LearnScreenState extends State<LearnScreen> {
  List<dynamic> cats = [];
  String q = '';
  List<String> saved = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final c = await Repo.learnCategories();
    final s = List<String>.from(await Store.get<List>('savedTopics', []));
    if (mounted) setState(() => (cats = c, saved = s));
  }

  @override
  Widget build(BuildContext context) {
    final topics = [for (final c in cats) for (final t in c['topics'] as List) (c, t)];
    final pq = plain(q);
    final results = q.length < 2
        ? <(dynamic, dynamic)>[]
        : topics.where((x) => plain(x.$2['title']).contains(pq) || plain(x.$2['summary']).contains(pq)).take(40).toList();
    return AppPage(title: 'المرجع الديني', children: [
      HeroBanner(
        kicker: 'يعمل بدون إنترنت',
        title: 'مرجعك في الدين',
        subtitle: 'العقيدة والعبادات والمعاملات والآداب والسيرة، بأسلوب مبسّط',
        icon: Icons.local_library_rounded,
        stats: [(topics.length, 'موضوعًا'), (cats.length, 'قسمًا')],
      ),
      TextField(
        onChanged: (v) => setState(() => q = v.trim()),
        decoration: InputDecoration(
          hintText: 'ابحث: الوضوء، سجود السهو، زكاة الذهب…',
          prefixIcon: const Icon(Icons.search_rounded),
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(R.md), borderSide: const BorderSide(color: C.border)),
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(R.md), borderSide: const BorderSide(color: C.border)),
        ),
      ),
      if (q.length >= 2) ...[
        if (results.isEmpty) const Text('لا توجد نتائج — جرّب كلمة أخرى', textAlign: TextAlign.center, style: mutedStyle),
        for (final (c, t) in results)
          AppCard(
            onTap: () => go(context, TopicScreen(topic: t)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(c['title'], style: const TextStyle(color: C.gold, fontWeight: FontWeight.w700, fontSize: 12)),
              Text(t['title'], style: const TextStyle(color: C.primary, fontWeight: FontWeight.w700, fontSize: 17)),
              Text(t['summary'], maxLines: 2, overflow: TextOverflow.ellipsis, style: mutedStyle),
            ]),
          ),
      ] else ...[
        AppCard(
          onTap: () => go(context, const PrayerGuideScreen()),
          child: const Row(children: [
            IconCircle(Icons.accessibility_new_rounded, size: 52),
            SizedBox(width: S.md),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('دليل الصلاة العملي', style: TextStyle(color: C.primary, fontWeight: FontWeight.w700, fontSize: 17)),
                Text('صلِّ معي خطوة بخطوة، والوضوء، وعدد الركعات', style: mutedStyle),
              ]),
            ),
            Icon(Icons.chevron_left_rounded, color: C.muted),
          ]),
        ),
        if (saved.isNotEmpty) ...[
          const SectionTitle('⭐ محفوظاتي'),
          for (final id in saved)
            if (topics.where((x) => x.$2['id'] == id).firstOrNull case final x?)
              AppCard(
                padding: const EdgeInsets.symmetric(horizontal: S.md, vertical: S.md),
                onTap: () async {
                  await go(context, TopicScreen(topic: x.$2));
                  _load();
                },
                child: Row(children: [const Icon(Icons.star_rounded, color: C.gold), const SizedBox(width: 8), Expanded(child: Text(x.$2['title'], style: const TextStyle(fontWeight: FontWeight.w700)))]),
              ),
        ],
        const SectionTitle('الأقسام'),
        TileGrid(columns: 2, [
          for (final c in cats)
            AppCard(
              padding: const EdgeInsets.symmetric(horizontal: S.md, vertical: S.sm),
              onTap: () async {
                await go(context, LearnCategoryScreen(cat: c));
                _load();
              },
              child: SizedBox(
                height: 60,
                child: Row(children: [
                  IconCircle(iconFor(c['icon']), size: 38, bg: C.goldSoft),
                  const SizedBox(width: S.sm),
                  Expanded(
                    child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(c['title'], maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, height: 1.5)),
                      Text(arCount((c['topics'] as List).length, topicsN), style: mutedStyle.copyWith(fontSize: 12)),
                    ]),
                  ),
                ]),
              ),
            ),
        ]),
        AppCard(
          color: C.goldSoft,
          child: const Text(
            'المحتوى مبسّط للتعلم العام وفق ما عليه جمهور العلماء، مع الإشارة إلى الخلاف المعتبر. وللمسائل الشخصية اسأل عالمًا موثوقًا أو دار الإفتاء في بلدك.',
            style: TextStyle(fontSize: 13, height: 1.8),
          ),
        ),
      ],
    ]);
  }
}

class LearnCategoryScreen extends StatelessWidget {
  final dynamic cat;
  const LearnCategoryScreen({super.key, required this.cat});
  @override
  Widget build(BuildContext context) {
    final topics = cat['topics'] as List;
    return AppPage(title: cat['title'], children: [
      HeroBanner(kicker: arCount(topics.length, topicsN), title: cat['title'], subtitle: cat['description'], icon: iconFor(cat['icon'])),
      for (var i = 0; i < topics.length; i++)
        AppCard(
          padding: const EdgeInsets.symmetric(horizontal: S.md, vertical: S.md),
          onTap: () => go(context, TopicScreen(topic: topics[i])),
          child: Row(children: [
            Container(
              width: 32,
              height: 32,
              alignment: Alignment.center,
              decoration: const BoxDecoration(color: C.goldSoft, shape: BoxShape.circle),
              child: Text(toAr(i + 1), style: const TextStyle(color: C.primary, fontWeight: FontWeight.w700, fontSize: 13)),
            ),
            const SizedBox(width: S.md),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(topics[i]['title'], style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                Text(topics[i]['summary'], maxLines: 2, overflow: TextOverflow.ellipsis, style: mutedStyle),
              ]),
            ),
            const Icon(Icons.chevron_left_rounded, color: C.muted),
          ]),
        ),
    ]);
  }
}

class TopicScreen extends StatefulWidget {
  final dynamic topic;
  const TopicScreen({super.key, required this.topic});
  @override
  State<TopicScreen> createState() => _TopicScreenState();
}

class _TopicScreenState extends State<TopicScreen> {
  bool saved = false;

  @override
  void initState() {
    super.initState();
    Store.get<List>('savedTopics', []).then((l) => mounted ? setState(() => saved = l.contains(widget.topic['id'])) : null);
  }

  Future<void> _toggle() async {
    final l = List<String>.from(await Store.get<List>('savedTopics', []));
    saved ? l.remove(widget.topic['id']) : l.add(widget.topic['id']);
    await Store.set('savedTopics', l);
    setState(() => saved = !saved);
  }

  String _asText() {
    final b = StringBuffer('${widget.topic['title']}\n\n');
    for (final x in widget.topic['blocks'] as List) {
      switch (x['t']) {
        case 'list' || 'steps':
          for (final i in x['items']) {
            b.writeln('• $i');
          }
        case 'quote':
          b.writeln('«${x['text']}» (${x['source']})');
        default:
          b.writeln(x['text']);
      }
      b.writeln();
    }
    b.write('— من تطبيق «صدقة جارية»');
    return b.toString();
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.topic;
    return AppPage(
      title: t['title'],
      actions: [
        IconButton(onPressed: () => SharePlus.instance.share(ShareParams(text: _asText())), icon: const Icon(Icons.share_rounded)),
        IconButton(onPressed: _toggle, icon: Icon(saved ? Icons.star_rounded : Icons.star_border_rounded, color: C.gold)),
      ],
      children: [
        Text(t['title'], style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 22, color: C.primary, height: 1.6)),
        Text(t['summary'], style: mutedStyle.copyWith(fontSize: 14)),
        for (final b in t['blocks'] as List) _block(b),
      ],
    );
  }

  Widget _block(dynamic b) {
    switch (b['t']) {
      case 'h':
        return Padding(padding: const EdgeInsets.only(top: S.sm), child: Text(b['text'], style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 18, color: C.primary)));
      case 'list':
      case 'steps':
        final items = b['items'] as List;
        return AppCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (var i = 0; i < items.length; i++)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  b['t'] == 'steps'
                      ? Container(
                          width: 24,
                          height: 24,
                          margin: const EdgeInsets.only(top: 4),
                          alignment: Alignment.center,
                          decoration: const BoxDecoration(color: C.primary, shape: BoxShape.circle),
                          child: Text(toAr(i + 1), style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700)),
                        )
                      : const Padding(padding: EdgeInsets.only(top: 10), child: Icon(Icons.circle, size: 7, color: C.gold)),
                  const SizedBox(width: S.sm),
                  Expanded(child: Text(items[i], style: bodyStyle)),
                ]),
              ),
          ]),
        );
      case 'quote':
        return Container(
          padding: const EdgeInsets.all(S.lg),
          decoration: BoxDecoration(color: C.paper, borderRadius: BorderRadius.circular(R.lg), border: const BorderDirectional(start: BorderSide(color: C.gold, width: 4))),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(b['text'], style: serifStyle.copyWith(fontSize: 20)),
            const SizedBox(height: 4),
            Row(children: [
              Expanded(child: Text(b['source'] ?? '', style: mutedStyle.copyWith(color: C.gold))),
              ShareCardButton(ShareContent(
                label: (b['text'] as String).startsWith('﴿') ? 'آية قرآنية' : 'من المرجع الديني',
                text: b['text'],
                source: b['source'] ?? '',
                font: (b['text'] as String).startsWith('﴿') ? CardFont.quran : CardFont.serif,
              )),
            ]),
          ]),
        );
      case 'note':
        return Container(
          padding: const EdgeInsets.all(S.md),
          decoration: BoxDecoration(color: C.skySoft, borderRadius: BorderRadius.circular(R.md)),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Icon(Icons.info_outline_rounded, color: C.sky, size: 20),
            const SizedBox(width: S.sm),
            Expanded(child: Text(b['text'], style: bodyStyle.copyWith(fontSize: 14.5))),
          ]),
        );
      default:
        return Text(b['text'] ?? '', style: bodyStyle);
    }
  }
}
