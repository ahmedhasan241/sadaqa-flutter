import 'package:material_ui/material_ui.dart';
import '../data/repo.dart';
import '../routes.dart';
import '../services/api.dart';
import '../services/favs.dart';
import '../services/player.dart';
import '../services/quran_tools.dart';
import '../services/reciters.dart';
import '../services/store.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../widgets/ui.dart';
import 'duas.dart';
import 'hadith_reader.dart';
import 'hisn.dart';
import 'learn.dart';
import 'library.dart';
import 'listen.dart';
import 'misc.dart';
import 'mushaf.dart';
import 'podcasts.dart';
import 'quran_duas.dart';
import 'quran_extra.dart' show shortSurah;
import 'watch.dart';

enum _Look { quran, serif, plain, media }

/// «القارئ · بقي ١٢ دقيقة» for a long one heard part of the way.
String _left(Map h, String sub) {
  final pos = (h['pos'] as num? ?? 0).toInt(), dur = (h['dur'] as num? ?? 0).toInt();
  if (dur < 180000 || pos < 15000) return sub;
  final m = ((dur - pos) / 60000).ceil();
  return [sub, 'بقي ${arCount(m, minutesN)}'].where((x) => x.isNotEmpty).join(' · ');
}

/// [page] gives the screen to open; null when tapping only plays it (a saved surah or episode).
typedef _Item = ({String title, String sub, _Look look, Widget? Function() page});
typedef _Section = ({String id, String title, IconData icon, String hint, List<_Item> items});

/// «المحفوظات»: everything the person starred or saved across the app, in one place — Quran
/// bookmarks, favourite adhkar and du'as, encyclopedia topics, advice, books, reciters and podcasts.
class SavedScreen extends StatefulWidget {
  /// Section to open on (e.g. 'hadith' from the hadith books).
  final String? tab;
  const SavedScreen({super.key, this.tab});
  @override
  State<SavedScreen> createState() => _SavedScreenState();
}

class _SavedScreenState extends State<SavedScreen> {
  List<_Section> sections = [];
  bool loaded = false;
  late String? tab = widget.tab;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final out = <_Section>[];
    Future<void> add(String id, String title, IconData icon, String hint, Future<List<_Item>> Function() f) async {
      try {
        out.add((id: id, title: title, icon: icon, hint: hint, items: await f()));
      } catch (_) {
        out.add((id: id, title: title, icon: icon, hint: 'تعذّر التحميل الآن — تحقق من الاتصال', items: const []));
      }
    }

    // What is listened to and watched: right away, from the phone.
    await Favs.load();
    await add('audio', 'الصوتيات', Icons.headphones_rounded, 'اضغط القلب في المشغّل أو بجانب أي حلقة', () async => [
          for (final m in Favs.of('audio'))
            (title: m.title, sub: m.subtitle, look: _Look.media, page: () {
              final t = m.asTrack;
              if (t != null) Player.play(t);
              return null;
            }),
        ]);
    await add('video', 'الفيديوهات', Icons.smart_display_rounded, 'اضغط القلب بجانب أي فيديو', () async => [
          for (final m in Favs.of('video')) (title: m.title, sub: m.subtitle, look: _Look.media, page: () => WatchScreen(videoId: m.id, title: m.title, channel: m.subtitle)),
        ]);
    await add('channel', 'قنوات يوتيوب', Icons.subscriptions_rounded, 'اضغط «اشترك» في صفحة أي قناة', () async => [
          for (final m in Favs.of('channel')) (title: m.title, sub: m.subtitle, look: _Look.plain, page: () => ChannelScreen(channel: {'id': m.id, 'name': m.title, 'about': m.subtitle})),
        ]);
    await add('history', 'سجل الاستماع', Icons.history_rounded, 'ما تستمع إليه يظهر هنا، وتكمله من حيث توقفت', () async => [
          for (final h in (await History.all()).take(20))
            if (Track.fromJson(h['track'] as Map) case final t)
              (title: t.title, sub: _left(h, t.subtitle), look: _Look.media, page: () {
                Player.play(t);
                return null;
              }),
        ]);
    await add('quran', 'علامات المصحف', Icons.bookmark_rounded, 'اضغط على أي آية في المصحف ثم «علامة»', () async {
      final b = await QuranTools.bookmarks();
      if (b.isEmpty) return [];
      final q = await Repo.quran();
      final names = [for (final s in q['surahs'] as List) shortSurah(s['name'] as String)];
      final text = <String, String>{};
      final want = {for (final x in b) '${x['s']}:${x['a']}'};
      for (final page in q['pages'] as List) {
        for (final a in page as List) {
          final k = '${a[0]}:${a[1]}';
          if (want.contains(k)) text[k] = a[2] as String;
        }
      }
      return [
        for (final x in b)
          (
            title: text['${x['s']}:${x['a']}'] ?? '',
            sub: 'سورة ${names[(x['s'] as num).toInt() - 1]}، آية ${toAr(x['a'])}، صفحة ${toAr(x['page'])}',
            look: _Look.quran,
            page: () => MushafScreen(page: (x['page'] as num).toInt()),
          ),
      ];
    });
    await add('adhkar', 'أذكار حصن المسلم', Icons.shield_rounded, 'اضغط النجمة بجانب أي ذكر في حصن المسلم', () async {
      final ids = [for (final x in await Store.get<List>('favDuas', [])) (x as num).toInt()];
      if (ids.isEmpty) return [];
      final h = await Repo.hisn();
      final all = <int, (Map, Map)>{
        for (final g in h['groups'] as List)
          for (final c in g['chapters'] as List)
            for (final it in c['items'] as List) it['id'] as int: (c as Map, it as Map),
      };
      return [
        for (final id in ids)
          if (all[id] case (final c, final it)) (title: it['text'] as String, sub: 'حصن المسلم · ${c['title']}', look: _Look.serif, page: () => HisnChapterScreen(chapter: c)),
      ];
    });
    await add('duas', 'الأدعية', Icons.volunteer_activism_rounded, 'اضغط النجمة بجانب أي دعاء في موسوعة الأدعية', () async {
      final lib = await DuaLibrary.favs();
      final qf = List<String>.from(await Store.get<List>('quranDuaFavs', []));
      final qd = <String, Map>{};
      if (qf.isNotEmpty) {
        for (final s in (await Repo.load('quran_duas'))['sections'] as List) {
          for (final d in s['items'] as List) {
            qd['${d['s']}:${d['a']}'] = d as Map;
          }
        }
      }
      return [
        for (final d in lib) (title: '${d['text']}', sub: [d['title'], d['source']].where((x) => x != null && '$x'.isNotEmpty).join(' · '), look: _Look.serif, page: () => const DuaShelfScreen(id: 'fav')),
        for (final id in qf)
          if (qd[id] case final d?) (title: '${d['text']}', sub: 'أدعية القرآن · ${d['title']}', look: _Look.quran, page: () => const QuranDuasScreen()),
      ];
    });
    await add('hadith', 'الأحاديث', Icons.local_library_rounded, 'اضغط علامة الحفظ تحت أي حديث في «كتب الحديث» أو نتائج البحث', () async {
      return [
        for (final h in await SavedHadith.all())
          (title: '${h['text']}', sub: [hadithRef(h), h['grade']].where((x) => x != null).join(' · '), look: _Look.serif, page: () => HadithReaderScreen(book: h['book'], name: h['bookName'] ?? '', number: h['number'] as num)),
      ];
    });
    await add('topics', 'مواضيع المرجع الديني', Icons.local_library_rounded, 'اضغط النجمة أعلى أي موضوع في المرجع الديني', () async {
      final ids = List<String>.from(await Store.get<List>('savedTopics', []));
      if (ids.isEmpty) return [];
      final topics = {for (final c in await Repo.learnCategories()) for (final t in c['topics'] as List) t['id']: (c, t)};
      return [
        for (final id in ids)
          if (topics[id] case (final c, final t)) (title: t['title'] as String, sub: '${c['title']} · ${t['summary']}', look: _Look.plain, page: () => TopicScreen(topic: t)),
      ];
    });
    await add('nasiha', 'النصائح', Icons.lightbulb_rounded, 'اضغط علامة الحفظ أعلى أي نصيحة', () async {
      final ids = List<String>.from(await Store.get<List>('savedNasiha', []));
      if (ids.isEmpty) return [];
      final all = {for (final n in await Repo.nasiha()) n['id']: n};
      return [
        for (final id in ids)
          if (all[id] case final n?) (title: n['title'] as String, sub: n['body'] as String, look: _Look.plain, page: () => NasihaDetail(item: n)),
      ];
    });
    await add('books', 'الكتب', Icons.auto_stories_rounded, 'اضغط «احفظه» في صفحة أي كتاب في المكتبة', () async {
      return [
        for (final b in await Store.get<List>('libSaved', []))
          (title: '${b['t']}', sub: '${b['a'] ?? ''}', look: _Look.plain, page: () => BookScreen(book: Map<String, dynamic>.from(b as Map))),
      ];
    });
    // What is on the phone shows right away; reciters and podcasts may need the internet.
    if (mounted) setState(() => (sections = List.of(out), loaded = true));
    await add('reciters', 'القرّاء المفضّلون', Icons.mic_rounded, 'اضغط النجمة بجانب أي قارئ في «الاستماع»', () async {
      final ids = await Reciters.favs();
      if (ids.isEmpty) return [];
      final all = {for (final r in await Reciters.all().timeout(const Duration(seconds: 20))) r.id: r};
      return [
        for (final id in ids)
          if (all[id] case final r?) (title: r.name, sub: 'قارئ', look: _Look.plain, page: () => ReciterScreen(reciter: r)),
      ];
    });
    await add('podcasts', 'البودكاست المتابَع', Icons.podcasts_rounded, 'اضغط «متابعة» في صفحة أي بودكاست', () async {
      final ids = await getFollows();
      if (ids.isEmpty) return [];
      final all = {for (final p in await Api.podcasts()) (p['id'] as num).toInt(): p};
      return [
        for (final id in ids)
          if (all[id] case final p?) (title: '${p['title']}', sub: '${p['author'] ?? p['category'] ?? ''}', look: _Look.plain, page: () => PodcastScreen(id: id)),
      ];
    });
    if (mounted) setState(() => sections = out);
  }

  Future<void> _open(_Item it) async {
    final page = it.page();
    if (page == null) return; // it plays: the player bar shows it
    await go(context, page);
    _load(); // something may have been unsaved there
  }

  @override
  Widget build(BuildContext context) {
    final total = sections.where((s) => s.id != 'history').fold<int>(0, (n, s) => n + s.items.length);
    final shown = tab == null ? sections.where((s) => s.items.isNotEmpty).toList() : sections.where((s) => s.id == tab).toList();
    return AppPage(title: 'مفضلاتي', children: [
      HeroBanner(
        kicker: 'كل ما حفظته في مكان واحد',
        title: 'مفضلاتي',
        subtitle: 'كل ما حفظته في غَرْس: الآيات والأذكار والأدعية والأحاديث والكتب والقرّاء والحلقات والفيديوهات وقنوات يوتيوب',
        icon: Icons.favorite_rounded,
        colors: G.gold,
        stats: [if (loaded) (total, 'محفوظ')],
      ),
      if (!loaded) const Center(child: Padding(padding: EdgeInsets.all(S.lg), child: CircularProgressIndicator())),
      if (loaded && total > 0)
        ChipBar<String?>(
          items: [(null, 'الكل ${toAr(total)}'), for (final s in sections) if (s.items.isNotEmpty && s.id != 'history') (s.id, '${s.title} ${toAr(s.items.length)}')],
          value: tab,
          onChanged: (v) => setState(() => tab = v),
        ),
      if (loaded && total == 0) ...[
        AppCard(
          color: C.goldSoft,
          child: const Text('لم تحفظ شيئًا بعد. اضغط النجمة أو علامة الحفظ بجانب أي آية أو ذكر أو دعاء أو موضوع أو كتاب، وستجده هنا.', textAlign: TextAlign.center, style: TextStyle(height: 1.8)),
        ),
        for (final s in sections)
          AppCard(
            padding: const EdgeInsets.all(S.md),
            child: Row(children: [
              Icon(s.icon, color: C.gold),
              const SizedBox(width: S.md),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(s.title, style: const TextStyle(fontWeight: FontWeight.w700)), Text(s.hint, style: mutedStyle.copyWith(fontSize: 12))])),
            ]),
          ),
      ],
      for (final s in shown) ...[
        if (tab == null) SectionTitle(s.title),
        if (s.items.isEmpty) Text(s.hint, textAlign: TextAlign.center, style: mutedStyle),
        for (final it in s.items) _card(it, s.icon),
      ],
    ]);
  }

  Widget _card(_Item it, IconData icon) => switch (it.look) {
        _Look.quran => AppCard(
            onTap: () => _open(it),
            color: C.paper,
            padding: const EdgeInsets.all(S.md),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(it.title, maxLines: 4, overflow: TextOverflow.ellipsis, style: quranStyle.copyWith(fontSize: 20)),
              Text(it.sub, style: TextStyle(color: C.primary, fontWeight: FontWeight.w600, fontSize: 12.5)),
            ]),
          ),
        _Look.serif => AppCard(
            onTap: () => _open(it),
            padding: const EdgeInsets.all(S.md),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(it.title, maxLines: 4, overflow: TextOverflow.ellipsis, style: serifStyle.copyWith(fontSize: 18)),
              if (it.sub.isNotEmpty) Text(it.sub, style: TextStyle(color: C.primary, fontWeight: FontWeight.w600, fontSize: 12.5)),
            ]),
          ),
        _Look.media => AppCard(
            onTap: () => _open(it),
            padding: const EdgeInsets.symmetric(horizontal: S.md, vertical: S.sm + 2),
            child: Row(children: [
              IconCircle(icon, size: 38, color: C.rose, bg: C.roseSoft),
              const SizedBox(width: S.md),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(it.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5)),
                  if (it.sub.isNotEmpty) Text(it.sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: mutedStyle),
                ]),
              ),
              Icon(icon == Icons.smart_display_rounded ? Icons.smart_display_rounded : Icons.play_circle_rounded, color: C.primary, size: 32),
            ]),
          ),
        _Look.plain => AppCard(
            onTap: () => _open(it),
            padding: const EdgeInsets.symmetric(horizontal: S.md, vertical: S.sm + 2),
            child: Row(children: [
              IconCircle(icon, size: 38, bg: C.goldSoft),
              const SizedBox(width: S.md),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(it.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5)),
                  if (it.sub.isNotEmpty) Text(it.sub, maxLines: 2, overflow: TextOverflow.ellipsis, style: mutedStyle),
                ]),
              ),
              Icon(Icons.chevron_right_rounded, color: C.muted),
            ]),
          ),
      };
}
