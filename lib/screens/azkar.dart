import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../data/repo.dart';
import '../routes.dart';
import '../services/store.dart';
import '../services/tracker.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../widgets/ui.dart';
import '../widgets/motion.dart';
import '../widgets/share_card.dart';
import 'hisn.dart';
import 'tasbih.dart';

/// Adhkar tab: morning/evening cards, the other collections, and Hisn al-Muslim.
class AzkarScreen extends StatefulWidget {
  const AzkarScreen({super.key});
  @override
  State<AzkarScreen> createState() => _AzkarScreenState();
}

class _AzkarScreenState extends State<AzkarScreen> {
  List<dynamic> cats = [];

  @override
  void initState() {
    super.initState();
    Repo.azkar().then((c) => mounted ? setState(() => cats = c) : null);
  }

  @override
  Widget build(BuildContext context) {
    final morning = cats.where((c) => c['id'] == 'morning').firstOrNull;
    final evening = cats.where((c) => c['id'] == 'evening').firstOrNull;
    final rest = cats.where((c) => c['id'] != 'morning' && c['id'] != 'evening').toList();
    return Scaffold(
      appBar: AppBar(title: const Text('الأذكار')),
      body: ListView(padding: const EdgeInsets.fromLTRB(S.lg, S.sm, S.lg, 40), children: [
        GestureDetector(
          onTap: () => go(context, const AzkarSearchScreen()),
          child: Container(
            margin: const EdgeInsets.only(bottom: S.md),
            padding: const EdgeInsets.symmetric(horizontal: S.md, vertical: 12),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(R.md), border: Border.all(color: C.border)),
            child: const Row(children: [Icon(Icons.search_rounded, color: C.muted), SizedBox(width: 8), Text('ابحث في الأذكار والأدعية…', style: mutedStyle)]),
          ),
        ),
        if (morning != null && evening != null)
          Row(children: [
            Expanded(child: _BigCard(cat: morning, colors: G.gold, icon: Icons.wb_sunny_rounded)),
            const SizedBox(width: S.sm),
            Expanded(child: _BigCard(cat: evening, colors: G.night, icon: Icons.nightlight_round)),
          ]),
        const SizedBox(height: S.md),
        TileGrid([
          for (final c in rest) Tile(icon: iconFor(c['icon']), label: c['title'], onTap: () => go(context, AzkarReader(id: c['id']))),
          Tile(icon: Icons.fingerprint_rounded, label: 'المسبحة', tint: C.gold, bg: C.goldSoft, onTap: () => go(context, const TasbihScreen())),
          Tile(icon: Icons.star_rounded, label: 'المفضلة', tint: C.gold, bg: C.goldSoft, onTap: () => go(context, const AzkarFavoritesScreen())),
        ]),
        const SectionTitle('حصن المسلم كاملًا'),
        const SizedBox(height: S.sm),
        AppCard(
          onTap: () => go(context, const HisnScreen()),
          child: Row(children: [
            const Float(distance: 2.5, ms: 2600, child: GradientIcon(Icons.shield_rounded, G.primary, size: 46)),
            const SizedBox(width: S.md),
            const Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('حصن المسلم', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 17)),
                Text('أذكار اليوم والليلة وكل المناسبات، مع الاستماع لكل ذكر', style: mutedStyle),
              ]),
            ),
            const Icon(Icons.chevron_left_rounded, color: C.muted),
          ]),
        ),
      ]),
    );
  }
}

class _BigCard extends StatelessWidget {
  final dynamic cat;
  final List<Color> colors;
  final IconData icon;
  const _BigCard({required this.cat, required this.colors, required this.icon});
  @override
  Widget build(BuildContext context) {
    final hour = DateTime.now().hour;
    final now = (cat['id'] == 'morning' && hour < 12) || (cat['id'] == 'evening' && hour >= 12);
    return PressScale(
      onTap: () => go(context, AzkarReader(id: cat['id'])),
      haptic: true,
      child: Container(
        height: 130,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(gradient: LinearGradient(colors: colors, begin: Alignment.topRight, end: Alignment.bottomLeft), borderRadius: BorderRadius.circular(R.lg), boxShadow: raisedShadow),
        child: Stack(children: [
          Positioned.fill(child: CustomPaint(painter: StarPattern(Colors.white.withValues(alpha: 0.08), step: 38, radius: 10))),
          if (now) const Shine(everyMs: 4000, opacity: 0.4),
          Padding(
            padding: const EdgeInsets.all(S.lg),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Float(distance: 3, ms: 2800, child: Icon(icon, color: Colors.white, size: 30)),
                const Spacer(),
                if (now)
                  Pulse(
                    scale: 1.08,
                    ms: 1400,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
                      decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.22), borderRadius: BorderRadius.circular(99)),
                      child: const Text('وقتها الآن', style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700)),
                    ),
                  ),
              ]),
              const Spacer(),
              Text(cat['title'], style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 18)),
              Text(arCount((cat['items'] as List).length, dhikrsN), style: const TextStyle(color: Colors.white70, fontSize: 12.5)),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// One collection, read dhikr by dhikr with a counter (tap the card to count).
class AzkarReader extends StatefulWidget {
  final String id;
  const AzkarReader({super.key, required this.id});
  @override
  State<AzkarReader> createState() => _AzkarReaderState();
}

class _AzkarReaderState extends State<AzkarReader> {
  dynamic cat;
  List<int> left = [];

  @override
  void initState() {
    super.initState();
    Repo.azkar().then((all) {
      final c = all.firstWhere((x) => x['id'] == widget.id, orElse: () => all.first);
      if (mounted) setState(() => (cat = c, left = [for (final i in c['items']) (i['count'] ?? 1) as int]));
    });
  }

  void _tap(int i) {
    if (left[i] == 0) return;
    HapticFeedback.selectionClick();
    setState(() => left[i]--);
    if (left.every((x) => x == 0)) {
      if (widget.id == 'morning' || widget.id == 'evening') Tracker.toggleHabit(dateKey(), '${widget.id}Azkar');
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('أتممت الأذكار — تقبّل الله منك 🤍')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = cat;
    if (c == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    final items = c['items'] as List;
    final done = left.where((x) => x == 0).length;
    return AppPage(
      title: c['title'],
      children: [
        LinearProgressIndicator(value: items.isEmpty ? 0 : done / items.length, color: C.gold, backgroundColor: C.goldSoft, minHeight: 6, borderRadius: BorderRadius.circular(99)),
        for (var i = 0; i < items.length; i++)
          AppCard(
            onTap: () => _tap(i),
            color: left[i] == 0 ? C.primarySoft : C.card,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(items[i]['text'], style: serifStyle),
              if (items[i]['note'] != null) Padding(padding: const EdgeInsets.only(top: 4), child: Text(items[i]['note'], style: mutedStyle)),
              Align(alignment: AlignmentDirectional.centerEnd, child: ShareCardButton(ShareContent(label: c['title'], text: items[i]['text'], source: items[i]['note'] ?? ''))),
              const SizedBox(height: S.sm),
              Row(children: [
                if (items[i]['fadl'] != null) Expanded(child: Text(items[i]['fadl'], style: mutedStyle.copyWith(color: C.gold))) else const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  decoration: BoxDecoration(color: left[i] == 0 ? C.primary : C.goldSoft, borderRadius: BorderRadius.circular(99)),
                  child: Text(
                    left[i] == 0 ? '✓ تم' : 'متبقٍ ${toAr(left[i])}',
                    style: TextStyle(fontWeight: FontWeight.w700, color: left[i] == 0 ? Colors.white : C.primary),
                  ),
                ),
              ]),
            ]),
          ),
      ],
    );
  }
}

/// «المفضلة»: the Hisn adhkar starred by the person.
class AzkarFavoritesScreen extends StatefulWidget {
  const AzkarFavoritesScreen({super.key});
  @override
  State<AzkarFavoritesScreen> createState() => _AzkarFavoritesScreenState();
}

class _AzkarFavoritesScreenState extends State<AzkarFavoritesScreen> {
  List<(Map, Map)> items = []; // (chapter, item)
  bool loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final ids = [for (final x in await Store.get<List>('favDuas', [])) (x as num).toInt()];
    final h = await Repo.hisn();
    final all = <int, (Map, Map)>{
      for (final g in h['groups'] as List)
        for (final c in g['chapters'] as List)
          for (final it in c['items'] as List) it['id'] as int: (c as Map, it as Map),
    };
    if (mounted) setState(() => (items = [for (final id in ids) if (all[id] != null) all[id]!], loaded = true));
  }

  @override
  Widget build(BuildContext context) => AppPage(title: 'المفضلة', children: [
        if (loaded && items.isEmpty) const Text('لا توجد أذكار في المفضلة بعد — اضغط النجمة بجانب أي ذكر في حصن المسلم.', textAlign: TextAlign.center, style: mutedStyle),
        for (final (c, it) in items)
          AppCard(
            onTap: () => go(context, HisnChapterScreen(chapter: c)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(c['title'], style: const TextStyle(color: C.gold, fontWeight: FontWeight.w700, fontSize: 12.5)),
              Text(it['text'], style: serifStyle.copyWith(fontSize: 19)),
            ]),
          ),
      ]);
}

/// Search every dhikr: the daily collections and the whole Hisn al-Muslim.
class AzkarSearchScreen extends StatefulWidget {
  const AzkarSearchScreen({super.key});
  @override
  State<AzkarSearchScreen> createState() => _AzkarSearchScreenState();
}

class _AzkarSearchScreenState extends State<AzkarSearchScreen> {
  List<(String where, String text, VoidCallback open)> all = [];
  String q = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final out = <(String, String, VoidCallback)>[];
    for (final c in await Repo.azkar()) {
      for (final it in c['items'] as List) {
        out.add((c['title'], it['text'], () => go(context, AzkarReader(id: c['id']))));
      }
    }
    final h = await Repo.hisn();
    for (final g in h['groups'] as List) {
      for (final c in g['chapters'] as List) {
        for (final it in c['items'] as List) {
          out.add(('حصن المسلم · ${c['title']}', it['text'], () => go(context, HisnChapterScreen(chapter: c))));
        }
      }
    }
    if (mounted) setState(() => all = out);
  }

  @override
  Widget build(BuildContext context) {
    final pq = plain(q);
    final res = q.length < 2 ? <(String, String, VoidCallback)>[] : all.where((x) => plain(x.$2).contains(pq) || plain(x.$1).contains(pq)).take(60).toList();
    return AppPage(title: 'ابحث في الأذكار', children: [
      TextField(
        autofocus: true,
        onChanged: (v) => setState(() => q = v.trim()),
        decoration: InputDecoration(hintText: 'ابحث في ${toAr(all.length)} ذكرًا ودعاءً…', prefixIcon: const Icon(Icons.search_rounded), filled: true, fillColor: Colors.white, border: OutlineInputBorder(borderRadius: BorderRadius.circular(R.md))),
      ),
      if (q.length >= 2 && res.isEmpty) const Text('لا توجد نتائج — جرّب كلمة أخرى', textAlign: TextAlign.center, style: mutedStyle),
      for (final (where, text, open) in res)
        AppCard(
          onTap: open,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(where, style: const TextStyle(color: C.gold, fontWeight: FontWeight.w700, fontSize: 12.5)),
            Text(text, maxLines: 4, overflow: TextOverflow.ellipsis, style: serifStyle.copyWith(fontSize: 18)),
          ]),
        ),
    ]);
  }
}
