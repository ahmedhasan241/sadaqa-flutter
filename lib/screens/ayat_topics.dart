import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../data/quran_text.dart';
import '../data/repo.dart';
import '../routes.dart';
import '../services/store.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../widgets/ui.dart';
import 'mushaf.dart';
import 'prophets.dart' show surahName;

/// A book of topics anchored in ayat: «أمثال القرآن» (assets/data/amthal.json), «أماكن في القرآن» (amakin.json),
/// «نداءات المؤمنين» (nidaa.json) and «سجدات التلاوة» (sajdat.json).
/// Each item names its ayat as [surah, from, to]; their text comes from the bundled
/// mushaf, so what is shown is always the mushaf's own text.
class AyatTopics {
  final String data, title, search, readKey, bodyTitle;
  final String? lessonTitle;
  final List<Color> colors;
  final IconData icon;
  final Noun noun;
  const AyatTopics({
    required this.data,
    required this.title,
    required this.search,
    required this.readKey,
    required this.bodyTitle,
    this.lessonTitle,
    required this.colors,
    required this.icon,
    required this.noun,
  });
}

const amthalBook = AyatTopics(
  data: 'amthal',
  title: 'أمثال القرآن',
  search: 'ابحث في الأمثال',
  readKey: 'amthalRead',
  bodyTitle: 'معنى المثل',
  lessonTitle: 'الفائدة',
  colors: [Color(0xFF6B4E8A), Color(0xFF3B2A52)],
  icon: Icons.emoji_objects_rounded,
  noun: Noun('مثل واحد', 'مثلان', 'أمثال', 'مثلًا'),
);

const amakinBook = AyatTopics(
  data: 'amakin',
  title: 'أماكن في القرآن',
  search: 'ابحث في الأماكن',
  readKey: 'amakinRead',
  bodyTitle: 'عن المكان',
  colors: [Color(0xFF8A6A2E), Color(0xFF4F3B14)],
  icon: Icons.place_rounded,
  noun: Noun('مكان واحد', 'مكانان', 'أماكن', 'مكانًا'),
);

const nidaaBook = AyatTopics(
  data: 'nidaa',
  title: 'نداءات المؤمنين',
  search: 'ابحث في النداءات',
  readKey: 'nidaaRead',
  bodyTitle: 'ما يطلبه النداء',
  colors: [Color(0xFF2E6B5E), Color(0xFF163B33)],
  icon: Icons.campaign_rounded,
  noun: Noun('نداء واحد', 'نداءان', 'نداءات', 'نداءً'),
);

const sajdatBook = AyatTopics(
  data: 'sajdat',
  title: 'سجدات التلاوة',
  search: 'ابحث في السجدات',
  readKey: 'sajdatRead',
  bodyTitle: 'معنى الآية',
  lessonTitle: 'فائدة',
  colors: [Color(0xFF3F5E8C), Color(0xFF1F3354)],
  icon: Icons.mosque_rounded,
  noun: Noun('سجدة واحدة', 'سجدتان', 'سجدات', 'سجدة'),
);

/// Every book, in the order the search lists them.
const ayatTopicBooks = [amthalBook, amakinBook, nidaaBook, sajdatBook];

List<Map> topicItems(Map d) => ((d['items'] as List?) ?? const []).cast<Map>();
Map<String, String> topicGroups(Map d) => {for (final g in (d['groups'] as List?) ?? const []) '${g['id']}': '${g['title']}'};

/// The ayat of an item, each followed by its number: «… ﴿١٧﴾ … ﴿١٨﴾».
String topicAyatText(Map item, Map<String, String> text) {
  final r = (item['ayat'] as List).cast<int>();
  return [for (var a = r[1]; a <= r[2]; a++) '${text['${r[0]}:$a'] ?? ''} ﴿${toAr(a)}﴾'].join(' ');
}

/// «[البقرة: ١٧–١٨]».
String topicRef(Map item) {
  final r = (item['ayat'] as List).cast<int>();
  return '[${surahName(r[0])}: ${toAr(r[1])}${r[2] > r[1] ? '–${toAr(r[2])}' : ''}]';
}

class AyatTopicsScreen extends StatefulWidget {
  final AyatTopics book;
  const AyatTopicsScreen({super.key, required this.book});
  @override
  State<AyatTopicsScreen> createState() => _AyatTopicsScreenState();
}

class _AyatTopicsScreenState extends State<AyatTopicsScreen> {
  Map? data;
  Set<String> read = {};
  String q = '';
  String group = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final v = await Future.wait([Repo.load(widget.book.data), Store.get<List>(widget.book.readKey, []), QuranText.load()]);
    if (!mounted) return;
    setState(() {
      data = v[0] as Map;
      read = {for (final x in v[1] as List) '$x'};
    });
  }

  @override
  Widget build(BuildContext context) {
    final b = widget.book;
    final d = data;
    if (d == null) return LoadingPage(title: b.title);
    final items = topicItems(d);
    final groups = topicGroups(d);
    final kick = (d['kicker'] as Map?) ?? const {};
    final words = plain(q).split(' ').where((w) => w.isNotEmpty).toList();
    final shown = [
      for (var i = 0; i < items.length; i++)
        if ((group.isEmpty || items[i]['g'] == group) &&
            (words.isEmpty || words.every(plain('${items[i]['title']} ${items[i]['body']} ${items[i]['lesson'] ?? ''} ${groups[items[i]['g']] ?? ''} ${topicAyatText(items[i], QuranText.text!)}').contains)))
          i,
    ];
    return AppPage(title: b.title, children: [
      HeroBanner(
        kicker: '﴿${kick['text'] ?? ''}﴾ [${surahName((kick['s'] as int?) ?? 1)}: ${toAr(kick['a'] ?? 1)}]',
        title: b.title,
        subtitle: '${d['intro'] ?? ''}',
        icon: b.icon,
        colors: b.colors,
        stats: [(items.length, b.noun.many), (read.length, 'قرأتها')],
      ),
      TextField(
        decoration: InputDecoration(hintText: b.search, prefixIcon: const Icon(Icons.search_rounded)),
        onChanged: (v) => setState(() => q = v.trim()),
      ),
      if (groups.isNotEmpty)
        ChipBar<String>(items: [('', 'الكل'), for (final e in groups.entries) (e.key, e.value)], value: group, onChanged: (v) => setState(() => group = v)),
      if (shown.isEmpty) Text('لا يوجد شيء بهذه الكلمات', textAlign: TextAlign.center, style: mutedStyle),
      for (final i in shown)
        AppCard(
          padding: const EdgeInsets.all(S.md),
          onTap: () => go(context, AyatTopicScreen(book: b, items: items, index: i, groups: groups, sources: '${d['sources'] ?? ''}', onRead: _load)),
          child: Row(children: [
            Container(
              width: 44,
              height: 44,
              alignment: Alignment.center,
              decoration: BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(colors: read.contains(items[i]['id']) ? G.primary : b.colors)),
              child: read.contains(items[i]['id'])
                  ? const Icon(Icons.check_rounded, color: Colors.white)
                  : Text(toAr(i + 1), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16)),
            ),
            const SizedBox(width: S.md),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${items[i]['title'] ?? ''}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                Text([if (groups[items[i]['g']] != null) groups[items[i]['g']], topicRef(items[i])].join(' · '), style: TextStyle(color: C.gold, fontWeight: FontWeight.w700, fontSize: 12.5)),
                Text('${items[i]['body'] ?? ''}', maxLines: 2, overflow: TextOverflow.ellipsis, style: mutedStyle),
              ]),
            ),
            Icon(Icons.chevron_right_rounded, color: C.muted),
          ]),
        ),
      Text('${d['sources'] ?? ''}', style: mutedStyle.copyWith(fontSize: 11.5), textAlign: TextAlign.center),
    ]);
  }
}

/// One item: its ayat from the mushaf (copy, open the page), what it means, and its lesson. Opening it ticks it
/// as read (then [onRead]); previous and next open in its place.
class AyatTopicScreen extends StatefulWidget {
  final AyatTopics book;
  final List<Map> items;
  final int index;
  final Map<String, String> groups;
  final String sources;
  final VoidCallback? onRead;
  const AyatTopicScreen({super.key, required this.book, required this.items, required this.index, this.groups = const {}, this.sources = '', this.onRead});
  @override
  State<AyatTopicScreen> createState() => _AyatTopicScreenState();
}

class _AyatTopicScreenState extends State<AyatTopicScreen> {
  bool ready = QuranText.text != null;

  @override
  void initState() {
    super.initState();
    _markRead();
    if (!ready) QuranText.load().then((_) => mounted ? setState(() => ready = true) : null);
  }

  Future<void> _markRead() async {
    final id = '${widget.items[widget.index]['id']}';
    final read = {for (final x in await Store.get<List>(widget.book.readKey, [])) '$x'};
    if (!read.add(id)) return;
    await Store.set(widget.book.readKey, read.toList());
    widget.onRead?.call();
  }

  void _goTo(int k) => Navigator.of(context).pushReplacement(MaterialPageRoute(
        builder: (_) => AyatTopicScreen(book: widget.book, items: widget.items, index: k, groups: widget.groups, sources: widget.sources, onRead: widget.onRead),
      ));

  Widget _head(String t, IconData icon) => Row(children: [
        Icon(icon, size: 20, color: C.gold),
        const SizedBox(width: S.sm),
        Text(t, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
      ]);

  @override
  Widget build(BuildContext context) {
    final b = widget.book;
    final it = widget.items[widget.index];
    final i = widget.index, n = widget.items.length;
    if (!ready) return LoadingPage(title: '${it['title'] ?? ''}');
    final r = (it['ayat'] as List).cast<int>();
    final ayat = topicAyatText(it, QuranText.text!);
    final page = QuranText.page!['${r[0]}:${r[1]}'] ?? 1;
    String short(Object? t) {
      final s = '$t';
      return s.length > 22 ? '${s.substring(0, 21)}…' : s;
    }

    return AppPage(title: short(it['title']), children: [
      HeroBanner(
        kicker: '${widget.groups[it['g']] ?? b.title} — ${toAr(i + 1)} من ${toAr(n)}',
        title: '${it['title'] ?? ''}',
        subtitle: topicRef(it),
        icon: b.icon,
        colors: b.colors,
      ),
      Container(
        padding: const EdgeInsets.fromLTRB(S.lg, S.md, S.lg, S.xs),
        decoration: BoxDecoration(color: C.paper, borderRadius: BorderRadius.circular(R.lg), border: Border.all(color: C.border)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(ayat, textAlign: TextAlign.center, style: quranStyle.copyWith(fontSize: 21)),
          Row(children: [
            Expanded(child: Text(topicRef(it), style: mutedStyle.copyWith(fontSize: 12))),
            IconButton(
              tooltip: 'نسخ',
              visualDensity: VisualDensity.compact,
              onPressed: () {
                Clipboard.setData(ClipboardData(text: '﴿$ayat﴾ ${topicRef(it)}'));
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم النسخ')));
              },
              icon: Icon(Icons.copy_rounded, size: 18, color: C.muted),
            ),
            TextButton.icon(
              onPressed: () => go(context, MushafScreen(page: page)),
              icon: const Icon(Icons.menu_book_rounded, size: 18),
              label: Text('في المصحف (ص ${toAr(page)})'),
            ),
          ]),
        ]),
      ),
      _head(b.bodyTitle, Icons.auto_stories_rounded),
      AppCard(padding: const EdgeInsets.all(S.lg), child: Text('${it['body'] ?? ''}', style: bodyStyle.copyWith(fontSize: 16, height: 1.95))),
      if ('${it['lesson'] ?? ''}'.isNotEmpty) ...[
        _head(b.lessonTitle ?? 'الفائدة', Icons.lightbulb_rounded),
        AppCard(padding: const EdgeInsets.all(S.md), color: C.goldSoft, child: Text('${it['lesson']}', style: const TextStyle(fontSize: 15, height: 1.8, fontWeight: FontWeight.w600))),
      ],
      PrevNextBar(
        prevTitle: i > 0 ? '${widget.items[i - 1]['title'] ?? ''}' : null,
        onPrev: i > 0 ? () => _goTo(i - 1) : null,
        nextTitle: i < n - 1 ? '${widget.items[i + 1]['title'] ?? ''}' : null,
        onNext: i < n - 1 ? () => _goTo(i + 1) : null,
      ),
      if (widget.sources.isNotEmpty) Text(widget.sources, style: mutedStyle.copyWith(fontSize: 11.5), textAlign: TextAlign.center),
    ]);
  }
}
