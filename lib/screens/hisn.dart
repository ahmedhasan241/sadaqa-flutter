import 'package:material_ui/material_ui.dart';
import '../data/repo.dart';
import '../services/player.dart';
import '../services/store.dart';
import '../routes.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../widgets/ui.dart';
import '../widgets/share_card.dart';

/// Hisn al-Muslim: groups → chapters → adhkar, each with its recording.
class HisnScreen extends StatefulWidget {
  const HisnScreen({super.key});
  @override
  State<HisnScreen> createState() => _HisnScreenState();
}

class _HisnScreenState extends State<HisnScreen> {
  Map<String, dynamic>? h;
  String q = '';

  @override
  void initState() {
    super.initState();
    Repo.hisn().then((v) => mounted ? setState(() => h = v) : null);
  }

  @override
  Widget build(BuildContext context) {
    final data = h;
    if (data == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    final groups = data['groups'] as List;
    final chapters = [for (final g in groups) ...g['chapters'] as List];
    final items = [for (final c in chapters) ...c['items'] as List];
    final results = q.length < 2 ? <dynamic>[] : chapters.where((c) => plain(c['title']).contains(plain(q)) || (c['items'] as List).any((i) => plain(i['text']).contains(plain(q)))).toList();
    return AppPage(title: 'حصن المسلم', children: [
      HeroBanner(
        title: 'حصن المسلم كاملًا',
        subtitle: data['source'],
        icon: Icons.shield_rounded,
        stats: [(chapters.length, 'بابًا'), (items.length, 'ذكرًا ودعاءً')],
      ),
      TextField(
        onChanged: (v) => setState(() => q = v.trim()),
        decoration: InputDecoration(
          hintText: 'ابحث: دعاء السفر، الكرب، المطر…',
          prefixIcon: const Icon(Icons.search_rounded),
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(R.md), borderSide: const BorderSide(color: C.border)),
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(R.md), borderSide: const BorderSide(color: C.border)),
        ),
      ),
      if (q.length >= 2)
        for (final c in results) _chapterRow(context, c)
      else
        TileGrid([
          for (final g in groups)
            Tile(icon: iconFor(g['icon']), label: '${g['title']}\n${arCount((g['chapters'] as List).length, chaptersN)}', onTap: () => go(context, HisnGroupScreen(group: g))),
        ]),
    ]);
  }
}

Widget _chapterRow(BuildContext context, dynamic c) => AppCard(
      padding: const EdgeInsets.symmetric(horizontal: S.md, vertical: S.md),
      onTap: () => go(context, HisnChapterScreen(chapter: c)),
      child: Row(children: [
        Expanded(child: Text(c['title'], style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16))),
        Text(arCount((c['items'] as List).length, dhikrsN), style: mutedStyle),
        const Icon(Icons.chevron_left_rounded, color: C.muted),
      ]),
    );

class HisnGroupScreen extends StatelessWidget {
  final dynamic group;
  const HisnGroupScreen({super.key, required this.group});
  @override
  Widget build(BuildContext context) => AppPage(title: group['title'], children: [for (final c in group['chapters']) _chapterRow(context, c)]);
}

class HisnChapterScreen extends StatefulWidget {
  final dynamic chapter;
  const HisnChapterScreen({super.key, required this.chapter});
  @override
  State<HisnChapterScreen> createState() => _HisnChapterScreenState();
}

class _HisnChapterScreenState extends State<HisnChapterScreen> {
  int? playing;
  List<int> favs = [];

  @override
  void initState() {
    super.initState();
    Store.get<List>('favDuas', []).then((l) => mounted ? setState(() => favs = [for (final x in l) (x as num).toInt()]) : null);
  }

  Future<void> _fav(int id) async {
    favs.contains(id) ? favs.remove(id) : favs.insert(0, id);
    await Store.set('favDuas', favs);
    setState(() {});
  }

  Future<void> _play(int id, String url) async {
    if (playing == id) {
      await Player.stop();
      setState(() => playing = null);
      return;
    }
    setState(() => playing = id);
    try {
      await Player.playOnce(Track(id: 'hisn-$id', title: widget.chapter['title'], subtitle: 'حصن المسلم', url: url));
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تعذّر تشغيل الصوت — تحقق من الاتصال')));
    }
    if (mounted && playing == id) setState(() => playing = null);
  }

  @override
  Widget build(BuildContext context) {
    final items = widget.chapter['items'] as List;
    return AppPage(title: widget.chapter['title'], children: [
      for (final it in items)
        AppCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(it['text'], style: serifStyle),
            const SizedBox(height: S.sm),
            Row(children: [
              if ((it['repeat'] ?? 1) > 1)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  decoration: BoxDecoration(color: C.goldSoft, borderRadius: BorderRadius.circular(99)),
                  child: Text('يُكرَّر ${arCount(it['repeat'], timesN)}', style: const TextStyle(color: C.primary, fontWeight: FontWeight.w700, fontSize: 12.5)),
                ),
              const Spacer(),
              ShareCardButton(ShareContent(label: widget.chapter['title'], text: it['text'], source: 'حصن المسلم')),
              IconButton(onPressed: () => _fav(it['id']), icon: Icon(favs.contains(it['id']) ? Icons.star_rounded : Icons.star_border_rounded, color: C.gold)),
              if (it['audio'] != null)
                IconButton.filledTonal(
                  onPressed: () => _play(it['id'], it['audio']),
                  icon: Icon(playing == it['id'] ? Icons.stop_rounded : Icons.volume_up_rounded),
                ),
            ]),
          ]),
        ),
    ]);
  }
}
