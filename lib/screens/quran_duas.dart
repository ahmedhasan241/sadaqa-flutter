import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../data/repo.dart';
import '../services/player.dart';
import '../services/quran_tools.dart';
import '../services/store.dart';
import '../theme.dart';
import '../widgets/share_card.dart';
import '../widgets/ui.dart';

/// «أدعية القرآن»: the prophets' duas and the comprehensive «ربّنا» duas. The text comes from the
/// app's own Quran data (generated into quran_duas.json), each with recitation, sharing and favourites.
class QuranDuasScreen extends StatefulWidget {
  const QuranDuasScreen({super.key});
  @override
  State<QuranDuasScreen> createState() => _QuranDuasScreenState();
}

class _QuranDuasScreenState extends State<QuranDuasScreen> {
  List<Map> sections = [];
  String tab = 'prophets';
  Set<String> favs = {};
  String? playing;

  @override
  void initState() {
    super.initState();
    Repo.load('quran_duas').then((d) => mounted ? setState(() => sections = (d['sections'] as List).cast<Map>()) : null);
    Store.get<List>('quranDuaFavs', []).then((l) => mounted ? setState(() => favs = l.cast<String>().toSet()) : null);
  }

  @override
  void dispose() {
    if (playing != null) Player.stop();
    super.dispose();
  }

  String _id(Map d) => '${d['s']}:${d['a']}';

  Future<void> _toggleFav(Map d) async {
    HapticFeedback.selectionClick();
    setState(() => favs.contains(_id(d)) ? favs.remove(_id(d)) : favs.add(_id(d)));
    await Store.set('quranDuaFavs', favs.toList());
  }

  Future<void> _listen(Map d) async {
    final id = _id(d);
    if (playing == id) {
      await Player.stop();
      setState(() => playing = null);
      return;
    }
    setState(() => playing = id);
    final s = d['s'] as int;
    for (var a = d['a'] as int; a <= (d['b'] as int) && playing == id; a++) {
      try {
        await Player.playOnce(Track(id: 'qdua-$s-$a', title: d['title'], subtitle: 'مشاري العفاسي', url: await QuranTools.ayahAudioUrl(s, a)));
      } catch (_) {
        break;
      }
      if (Player.current.value?.id != 'qdua-$s-$a') break;
    }
    if (mounted && playing == id) setState(() => playing = null);
  }

  List<Map> get _items {
    if (tab == 'favs') return [for (final s in sections) for (final d in (s['items'] as List).cast<Map>()) if (favs.contains(_id(d))) d];
    final s = sections.where((x) => x['id'] == tab);
    return s.isEmpty ? [] : (s.first['items'] as List).cast<Map>();
  }

  @override
  Widget build(BuildContext context) {
    final total = sections.fold<int>(0, (n, s) => n + (s['items'] as List).length);
    return AppPage(title: 'أدعية القرآن', children: [
      HeroBanner(
        kicker: 'من كتاب الله',
        title: 'أدعية القرآن والأنبياء',
        subtitle: 'دعوات الأنبياء والصالحين كما وردت في القرآن الكريم — استمع إليها واحفظها وادعُ بها',
        icon: Icons.volunteer_activism_rounded,
        colors: G.dusk,
        stats: [(total, 'دعاء'), (favs.length, 'في المفضلة')],
      ),
      ChipBar<String>(
        items: [for (final s in sections) (s['id'] as String, s['title'] as String), ('favs', 'المفضلة ★')],
        value: tab,
        onChanged: (v) => setState(() => tab = v),
      ),
      if (tab == 'favs' && _items.isEmpty)
        const AppCard(child: Text('اضغط ☆ على أي دعاء ليظهر هنا', textAlign: TextAlign.center, style: mutedStyle)),
      for (final d in _items)
        AppCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Expanded(child: Text(d['title'], style: const TextStyle(color: C.primary, fontWeight: FontWeight.w700, fontSize: 15.5))),
              IconButton(
                tooltip: 'المفضلة',
                visualDensity: VisualDensity.compact,
                onPressed: () => _toggleFav(d),
                icon: Icon(favs.contains(_id(d)) ? Icons.star_rounded : Icons.star_border_rounded, color: C.gold),
              ),
            ]),
            const SizedBox(height: 4),
            Text(d['text'], textAlign: TextAlign.center, style: quranStyle.copyWith(fontSize: 21)),
            const SizedBox(height: 4),
            Text('﴿${d['source']}﴾', textAlign: TextAlign.center, style: mutedStyle.copyWith(fontSize: 12)),
            const Divider(color: C.border),
            Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
              TextButton.icon(
                onPressed: () => _listen(d),
                icon: Icon(playing == _id(d) ? Icons.stop_circle_rounded : Icons.play_circle_rounded),
                label: Text(playing == _id(d) ? 'إيقاف' : 'استماع'),
              ),
              TextButton.icon(
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: '${d['text']}\n[${d['source']}]'));
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('نُسخ الدعاء')));
                },
                icon: const Icon(Icons.copy_rounded),
                label: const Text('نسخ'),
              ),
              TextButton.icon(
                onPressed: () => shareCard(context, ShareContent(label: 'دعاء من القرآن', text: d['text'], source: d['source'], font: CardFont.quran)),
                icon: const Icon(Icons.image_rounded),
                label: const Text('صورة'),
              ),
            ]),
          ]),
        ),
    ]);
  }
}
