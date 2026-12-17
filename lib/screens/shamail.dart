import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../data/repo.dart';
import '../routes.dart';
import '../services/store.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../widgets/share_card.dart';
import '../widgets/ui.dart';
import 'hadith_reader.dart';

/// v1.62.2: a hadith of «الشمائل المحمدية» as a designed image card (the chapter as its label).
ShareContent shamailShare(Map item, String? chapter) =>
    ShareContent(label: chapter == null ? 'من شمائله ﷺ' : 'من شمائله ﷺ · $chapter', text: '${item['text'] ?? ''}', source: '${item['src'] ?? ''}');

const shamailColors = [Color(0xFF2E6B5E), Color(0xFF173B33)];
const hadithsN = Noun('حديث واحد', 'حديثان', 'أحاديث', 'حديثًا');

IconData shamailIcon(Object? id) => switch (id) {
      'face' => Icons.face_rounded,
      'hair' => Icons.spa_rounded,
      'talk' => Icons.record_voice_over_rounded,
      'food' => Icons.restaurant_rounded,
      'cloth' => Icons.checkroom_rounded,
      'sleep' => Icons.bedtime_rounded,
      'pray' => Icons.mosque_rounded,
      'fast' => Icons.dark_mode_rounded,
      'humble' => Icons.handshake_rounded,
      'mercy' => Icons.favorite_rounded,
      'give' => Icons.volunteer_activism_rounded,
      'brave' => Icons.shield_rounded,
      'kids' => Icons.child_care_rounded,
      'sign' => Icons.auto_awesome_rounded,
      _ => Icons.star_rounded,
    };

List<Map> shamailChapters(Map data) => ((data['chapters'] as List?) ?? const []).cast<Map>();
List<Map> shamailItems(Map chapter) => ((chapter['items'] as List?) ?? const []).cast<Map>();

/// The hadith of the day from «الشمائل»: the same one all day, the next one tomorrow.
(Map chapter, Map item) shamailOfDay(List<Map> chapters, DateTime day) {
  final all = [for (final c in chapters) for (final it in shamailItems(c)) (c, it)];
  final n = DateTime.utc(day.year, day.month, day.day).difference(DateTime.utc(2026)).inDays;
  return all[n % all.length];
}

/// One hadith: its words, its book and number, copy, and al-Bukhari's whole hadith in the reader.
class ShamailHadithCard extends StatelessWidget {
  final Map item;

  /// Shown above the hadith (in search results); [shareChapter] only names it on the shared card.
  final String? chapter, shareChapter;
  const ShamailHadithCard({super.key, required this.item, this.chapter, this.shareChapter});

  @override
  Widget build(BuildContext context) {
    final b = item['b'];
    return AppCard(
      padding: const EdgeInsets.fromLTRB(S.md, S.md, S.md, S.xs),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (chapter != null) Text(chapter!, style: TextStyle(color: C.gold, fontWeight: FontWeight.w800, fontSize: 12.5)),
        Text('${item['text'] ?? ''}', style: serifStyle.copyWith(fontSize: 18.5)),
        Row(children: [
          Expanded(child: Text('${item['src'] ?? ''}', style: mutedStyle.copyWith(fontSize: 12))),
          ShareCardButton(shamailShare(item, chapter ?? shareChapter)),
          IconButton(
            tooltip: 'نسخ',
            visualDensity: VisualDensity.compact,
            onPressed: () {
              Clipboard.setData(ClipboardData(text: '${item['text']}\n${item['src']}'));
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم النسخ')));
            },
            icon: Icon(Icons.copy_rounded, size: 18, color: C.muted),
          ),
        ]),
        if (b is int)
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: TextButton.icon(
              onPressed: () => go(context, HadithReaderScreen(book: 'bukhari', name: 'صحيح البخاري', number: b)),
              icon: const Icon(Icons.menu_book_rounded, size: 18),
              label: Text('الحديث كاملًا في صحيح البخاري (${toAr(b)})'),
            ),
          ),
      ]),
    );
  }
}

/// «الشمائل المحمدية»: his ﷺ looks, manners and ways — appearance, speech, food, clothes, sleep, worship,
/// humility, mercy, generosity, courage, children, and signs of prophethood — from assets/data/shamail.json.
/// Every quote carries its book and number; read chapters are ticked (Store `shamailRead`).
class ShamailScreen extends StatefulWidget {
  const ShamailScreen({super.key});
  @override
  State<ShamailScreen> createState() => _ShamailScreenState();
}

class _ShamailScreenState extends State<ShamailScreen> {
  Map? data;
  Set<String> read = {};
  String q = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final v = await Future.wait([Repo.load('shamail'), Store.get<List>('shamailRead', [])]);
    if (!mounted) return;
    setState(() {
      data = v[0] as Map;
      read = {for (final x in v[1] as List) '$x'};
    });
  }

  void _open(List<Map> chapters, int i) => go(context, ShamailChapterScreen(chapters: chapters, index: i, sources: '${data?['sources'] ?? ''}', onRead: _load));

  @override
  Widget build(BuildContext context) {
    final d = data;
    if (d == null) return const LoadingPage(title: 'الشمائل المحمدية');
    final chapters = shamailChapters(d);
    final total = chapters.fold<int>(0, (n, c) => n + shamailItems(c).length);
    final ayah = (d['ayah'] as Map?) ?? const {};
    final words = plain(q).split(' ').where((w) => w.isNotEmpty).toList();
    final hits = words.isEmpty
        ? const <(Map, Map)>[]
        : [
            for (final c in chapters)
              for (final it in shamailItems(c))
                if (words.every(plain('${c['title']} ${it['text']} ${it['src']}').contains)) (c, it),
          ];
    final (dayChapter, dayItem) = shamailOfDay(chapters, DateTime.now());
    return AppPage(title: 'الشمائل المحمدية', children: [
      HeroBanner(
        kicker: '﴿${ayah['text'] ?? ''}﴾ [القلم: ${toAr(ayah['a'] ?? 4)}]',
        title: 'الشمائل المحمدية',
        subtitle: '${d['intro'] ?? ''}',
        icon: Icons.light_mode_rounded,
        colors: shamailColors,
        stats: [(chapters.length, 'باب'), (total, 'حديث'), (read.length, 'قرأتها')],
      ),
      TextField(
        decoration: const InputDecoration(hintText: 'ابحث في الشمائل', prefixIcon: Icon(Icons.search_rounded)),
        onChanged: (v) => setState(() => q = v.trim()),
      ),
      if (words.isNotEmpty) ...[
        Text(hits.isEmpty ? 'لا يوجد حديث بهذه الكلمات' : arCount(hits.length, hadithsN), textAlign: TextAlign.center, style: mutedStyle),
        for (final (c, it) in hits) ShamailHadithCard(item: it, chapter: '${c['title']}'),
      ] else ...[
        AppCard(
          padding: const EdgeInsets.all(S.md),
          color: C.goldSoft,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Icon(Icons.wb_sunny_rounded, size: 18, color: C.gold),
              const SizedBox(width: S.sm),
              Expanded(child: Text('من شمائله ﷺ اليوم · ${dayChapter['title']}', style: TextStyle(color: C.gold, fontWeight: FontWeight.w800, fontSize: 13))),
            ]),
            const SizedBox(height: S.xs),
            Text('${dayItem['text'] ?? ''}', style: serifStyle.copyWith(fontSize: 18)),
            Row(children: [
              Expanded(child: Text('${dayItem['src'] ?? ''}', style: mutedStyle.copyWith(fontSize: 12))),
              ShareCardButton(shamailShare(dayItem, '${dayChapter['title']}'), color: C.gold),
            ]),
          ]),
        ),
        for (final (i, c) in chapters.indexed)
          AppCard(
            padding: const EdgeInsets.all(S.md),
            onTap: () => _open(chapters, i),
            child: Row(children: [
              Container(
                width: 44,
                height: 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(colors: read.contains(c['id']) ? G.primary : shamailColors)),
                child: Icon(read.contains(c['id']) ? Icons.check_rounded : shamailIcon(c['icon']), color: Colors.white, size: 22),
              ),
              const SizedBox(width: S.md),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${c['title'] ?? ''}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                  Text(arCount(shamailItems(c).length, hadithsN), style: TextStyle(color: C.gold, fontWeight: FontWeight.w700, fontSize: 12.5)),
                  if (shamailItems(c).isNotEmpty) Text('${shamailItems(c).first['text']}', maxLines: 2, overflow: TextOverflow.ellipsis, style: mutedStyle),
                ]),
              ),
              Icon(Icons.chevron_right_rounded, color: C.muted),
            ]),
          ),
      ],
      Text('${d['sources'] ?? ''}', style: mutedStyle.copyWith(fontSize: 11.5), textAlign: TextAlign.center),
    ]);
  }
}

/// One chapter of «الشمائل»; opening it ticks it as read (then [onRead]). Previous and next open in its place.
class ShamailChapterScreen extends StatefulWidget {
  final List<Map> chapters;
  final int index;
  final String sources;
  final VoidCallback? onRead;
  const ShamailChapterScreen({super.key, required this.chapters, required this.index, this.sources = '', this.onRead});
  @override
  State<ShamailChapterScreen> createState() => _ShamailChapterScreenState();
}

class _ShamailChapterScreenState extends State<ShamailChapterScreen> {
  int get i => widget.index;

  @override
  void initState() {
    super.initState();
    _markRead();
  }

  Future<void> _markRead() async {
    final id = '${widget.chapters[i]['id']}';
    final read = {for (final x in await Store.get<List>('shamailRead', [])) '$x'};
    if (!read.add(id)) return;
    await Store.set('shamailRead', read.toList());
    widget.onRead?.call();
  }

  void _goTo(int k) => Navigator.of(context).pushReplacement(MaterialPageRoute(
        builder: (_) => ShamailChapterScreen(chapters: widget.chapters, index: k, sources: widget.sources, onRead: widget.onRead),
      ));

  @override
  Widget build(BuildContext context) {
    final c = widget.chapters[i];
    final items = shamailItems(c);
    final n = widget.chapters.length;
    return AppPage(title: '${c['title'] ?? ''}', children: [
      HeroBanner(
        kicker: 'الباب ${toAr(i + 1)} من ${toAr(n)} · الشمائل المحمدية',
        title: '${c['title'] ?? ''}',
        subtitle: arCount(items.length, hadithsN),
        icon: shamailIcon(c['icon']),
        colors: shamailColors,
      ),
      for (final it in items) ShamailHadithCard(item: it, shareChapter: '${c['title'] ?? ''}'),
      PrevNextBar(
        prevTitle: i > 0 ? '${widget.chapters[i - 1]['title'] ?? ''}' : null,
        onPrev: i > 0 ? () => _goTo(i - 1) : null,
        nextTitle: i < n - 1 ? '${widget.chapters[i + 1]['title'] ?? ''}' : null,
        onNext: i < n - 1 ? () => _goTo(i + 1) : null,
      ),
      if (widget.sources.isNotEmpty) Text(widget.sources, style: mutedStyle.copyWith(fontSize: 11.5), textAlign: TextAlign.center),
    ]);
  }
}
