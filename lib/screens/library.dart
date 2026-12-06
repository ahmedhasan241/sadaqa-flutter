import 'dart:async';
import 'dart:math';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';
import '../routes.dart';
import '../services/api.dart';
import '../services/store.dart';
import '../services/tracker.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../util/search_match.dart';
import '../widgets/highlight.dart';
import '../widgets/share_card.dart';
import '../widgets/ui.dart';

/// «المكتبة الإسلامية»: 4,000+ classical books (OpenITI, CC BY-NC-SA 4.0) served chapter by chapter.
const libraryCredit =
    'النصوص من مشروع OpenITI (نصوص التراث الإسلامي المقروءة آليًا)، الإصدار 2025.1.9، برخصة المشاع الإبداعي CC BY-NC-SA 4.0 — للاستخدام غير التجاري مع نسبة المصدر.';
const _featured = ['صحيح البخاري', 'رياض الصالحين', 'تفسير الطبري', 'الموطأ', 'إحياء علوم الدين', 'سير أعلام النبلاء', 'البداية والنهاية', 'زاد المعاد'];
const _icons = {
  'quran': Icons.menu_book_rounded,
  'hadith': Icons.local_library_rounded,
  'aqeedah': Icons.auto_awesome_rounded,
  'fiqh': Icons.balance_rounded,
  'seerah': Icons.people_alt_rounded,
  'raqaiq': Icons.favorite_rounded,
  'history': Icons.schedule_rounded,
  'lugha': Icons.school_rounded,
};

const _ordinals = ['الأول', 'الثاني', 'الثالث', 'الرابع', 'الخامس', 'السادس', 'السابع', 'الثامن', 'التاسع', 'العاشر', 'الحادي عشر', 'الثاني عشر', 'الثالث عشر', 'الرابع عشر', 'الخامس عشر'];

/// «القرن الثالث» for 3 (Hijri century of the author's death); unknown dates get their own group.
String centuryName(int c) => c <= 0 ? 'غير محدد العصر' : c <= _ordinals.length ? 'القرن ${_ordinals[c - 1]}' : 'القرن ${toAr(c)}';

String _death(Map b) => (b['d'] ?? 0) > 0 ? 'ت ${toAr(b['d'])}هـ' : '';

Future<List<Map<String, dynamic>>> _recent() async => [for (final x in await Store.get<List>('libRecent', [])) Map<String, dynamic>.from(x)];

Future<void> _remember(Map book, int part) async {
  final l = (await _recent()).where((x) => x['book']['id'] != book['id']).toList();
  await Store.set('libRecent', [
    {'book': book, 'part': part, 'at': DateTime.now().millisecondsSinceEpoch},
    ...l,
  ].take(30).toList());
}

class LibraryScreen extends StatefulWidget {
  const LibraryScreen({super.key});
  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  Map? cats;
  List featured = [];
  List<Map<String, dynamic>> recent = [];
  Object? error;
  final q = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final c = await Api.call('/api/books/categories');
      if (mounted) setState(() => (cats = c, error = null));
    } catch (e) {
      if (mounted) setState(() => error = e);
    }
    final f = await Future.wait(_featured.map((t) => Api.call('/api/books?q=${Uri.encodeComponent(t)}').then((r) => (r['items'] as List).firstOrNull).catchError((_) => null)));
    final r = await _recent();
    if (mounted) setState(() => (featured = f.whereType<Map>().toList(), recent = r));
  }

  void _search() {
    if (q.text.trim().length >= 2) go(context, LibraryListScreen(q: q.text.trim()));
  }

  @override
  Widget build(BuildContext context) {
    final c = cats;
    return AppPage(title: 'المكتبة الإسلامية', children: [
      HeroBanner(
        kicker: 'كتب التراث على مرّ العصور',
        title: 'المكتبة الإسلامية',
        subtitle: 'التفسير والحديث والعقيدة والفقه والسيرة والرقائق والتاريخ — اقرأها كاملة',
        icon: Icons.auto_stories_rounded,
        stats: c == null ? [] : [((c['total'] as num).toInt(), 'كتابًا'), ((c['categories'] as List).length, 'قسمًا')],
        child: TextField(
          controller: q,
          onSubmitted: (_) => _search(),
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            hintText: 'ابحث باسم الكتاب أو المؤلف…',
            prefixIcon: const Icon(Icons.search_rounded),
            suffixIcon: IconButton(onPressed: _search, icon: const Icon(Icons.arrow_back_rounded, color: C.primary)),
            filled: true,
            fillColor: Colors.white,
            contentPadding: const EdgeInsets.symmetric(vertical: 6),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(99), borderSide: BorderSide.none),
          ),
        ),
      ),
      if (recent.isNotEmpty) ...[
        const SectionTitle('تابع القراءة'),
        for (final r in recent.take(3))
          AppCard(
            padding: const EdgeInsets.symmetric(horizontal: S.md, vertical: S.md),
            onTap: () async {
              await go(context, ReaderScreen(book: r['book'], part: (r['part'] as num).toInt()));
              _load();
            },
            child: Row(children: [
              const Icon(Icons.bookmark_rounded, color: C.gold),
              const SizedBox(width: S.sm),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(r['book']['t'], maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                  Text('${r['book']['a']} · الجزء ${toAr((r['part'] as num).toInt() + 1)}', style: mutedStyle),
                ]),
              ),
              const Icon(Icons.chevron_left_rounded, color: C.muted),
            ]),
          ),
      ],
      if (featured.isNotEmpty) ...[
        const SectionTitle('من أمهات الكتب'),
        TileGrid([
          for (final b in featured)
            GestureDetector(
              onTap: () => go(context, BookScreen(book: b)),
              child: Container(
                height: 132,
                padding: const EdgeInsetsDirectional.fromSTEB(S.md, S.sm, S.sm, S.sm),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(colors: G.primary, begin: Alignment.topRight, end: Alignment.bottomLeft),
                  borderRadius: BorderRadius.circular(12),
                  border: const BorderDirectional(start: BorderSide(color: C.gold, width: 6)),
                  boxShadow: cardShadow,
                ),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                  Text(b['t'], maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(fontFamily: F.serif, fontWeight: FontWeight.w700, color: Colors.white, fontSize: 15, height: 1.6)),
                  Text(b['a'], maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: C.goldSoft, fontSize: 11.5)),
                ]),
              ),
            ),
        ]),
      ],
      const SectionTitle('الأقسام'),
      if (error != null && c == null) ...[Text(apiErrorMessage(error!), textAlign: TextAlign.center), AppButton('إعادة المحاولة', onPressed: _load)],
      if (c == null && error == null) const Center(child: CircularProgressIndicator()),
      if (c != null)
        TileGrid(columns: 2, [
          for (final cat in c['categories'] as List)
            AppCard(
              padding: const EdgeInsets.symmetric(horizontal: S.md, vertical: S.sm),
              onTap: () => go(context, LibraryListScreen(cat: cat['id'], title: cat['title'])),
              child: SizedBox(
                height: 60,
                child: Row(children: [
                  IconCircle(_icons[cat['id']] ?? Icons.book_rounded, size: 38, bg: C.goldSoft),
                  const SizedBox(width: S.sm),
                  Expanded(
                    child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(cat['title'], maxLines: 2, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, height: 1.5)),
                      Text('${toAr(cat['count'])} كتابًا', style: mutedStyle.copyWith(fontSize: 12)),
                    ]),
                  ),
                ]),
              ),
            ),
        ]),
      AppCard(color: C.goldSoft, child: const Text(libraryCredit, style: TextStyle(fontSize: 12, height: 1.8))),
    ]);
  }
}

class LibraryListScreen extends StatefulWidget {
  final String? cat, q, title;
  const LibraryListScreen({super.key, this.cat, this.q, this.title});
  @override
  State<LibraryListScreen> createState() => _LibraryListScreenState();
}

class _LibraryListScreenState extends State<LibraryListScreen> {
  List items = [];
  int total = 0;
  bool loading = false;
  List eras = [];
  int? era; // Hijri century of the author's death; null = all
  late String q = widget.q ?? '';
  late final ctl = TextEditingController(text: q);
  Timer? t;

  @override
  void initState() {
    super.initState();
    _fetch();
    if (widget.cat != null) {
      Api.call('/api/books/eras?cat=${widget.cat}').then((r) {
        if (mounted) setState(() => eras = r['eras'] as List);
      }).catchError((_) {});
    }
  }

  int _c(Map b) => ((b['d'] ?? 0) as num) > 0 ? (((b['d'] as num).toInt() + 99) ~/ 100) : 0;

  Widget _eraHeader(int c) => Padding(
        padding: const EdgeInsets.only(top: S.sm, bottom: S.sm),
        child: Row(children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
            decoration: BoxDecoration(gradient: const LinearGradient(colors: G.primary), borderRadius: BorderRadius.circular(99)),
            child: Text(c > 0 ? '${centuryName(c)} الهجري' : centuryName(c), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13)),
          ),
          const SizedBox(width: S.sm),
          const Expanded(child: Divider(color: C.border, thickness: 1.2)),
        ]),
      );

  Future<void> _fetch({bool more = false}) async {
    if (loading) return;
    setState(() => loading = true);
    try {
      final r = await Api.call(
          '/api/books?limit=30&offset=${more ? items.length : 0}${widget.cat != null ? '&cat=${widget.cat}' : ''}${q.length >= 2 ? '&q=${Uri.encodeComponent(q)}' : ''}${era != null ? '&era=$era' : ''}',
          cache: false);
      if (mounted) setState(() => (items = more ? [...items, ...r['items']] : r['items'], total = r['total']));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(apiErrorMessage(e))));
    }
    if (mounted) setState(() => loading = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.title ?? 'البحث في المكتبة')),
      body: NotificationListener<ScrollNotification>(
        onNotification: (n) {
          if (!loading && items.length < total && n.metrics.pixels > n.metrics.maxScrollExtent - 300) _fetch(more: true);
          return false;
        },
        child: ListView(padding: const EdgeInsets.fromLTRB(S.lg, S.sm, S.lg, 100), children: [
          TextField(
            controller: ctl,
            onChanged: (v) {
              q = v.trim();
              t?.cancel();
              t = Timer(const Duration(milliseconds: 350), _fetch);
            },
            decoration: InputDecoration(hintText: 'ابحث باسم الكتاب أو المؤلف', prefixIcon: const Icon(Icons.search_rounded), filled: true, fillColor: Colors.white, border: OutlineInputBorder(borderRadius: BorderRadius.circular(R.md))),
          ),
          if (eras.length > 1) ...[
            const SizedBox(height: S.sm),
            ChipBar<int?>(
              items: [(null, 'كل العصور'), for (final e in eras) (e['century'] as int, '${centuryName(e['century'] as int)} (${toAr(e['count'])})')],
              value: era,
              onChanged: (v) {
                era = v;
                _fetch();
              },
            ),
          ],
          const SizedBox(height: S.sm),
          if (!loading) Text(total > 0 ? '${toAr(total)} كتابًا' : 'لا توجد نتائج — جرّب كلمة أخرى', style: mutedStyle),
          const SizedBox(height: S.sm),
          for (final (i, b) in items.indexed) ...[
            if (q.length < 2 && era == null && widget.cat != null && (i == 0 || _c(items[i - 1]) != _c(b))) _eraHeader(_c(b)),
            AppCard(
              padding: const EdgeInsets.symmetric(horizontal: S.md, vertical: S.md),
              onTap: () => go(context, BookScreen(book: b)),
              child: Row(children: [
                Container(width: 40, height: 52, decoration: BoxDecoration(color: C.primary, borderRadius: BorderRadius.circular(6)), child: const Icon(Icons.menu_book_rounded, color: C.gold, size: 20)),
                const SizedBox(width: S.md),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(b['t'], maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5, height: 1.6)),
                    Text([b['a'], _death(b)].where((x) => x.isNotEmpty).join(' · '), maxLines: 1, overflow: TextOverflow.ellipsis, style: mutedStyle),
                  ]),
                ),
                const Icon(Icons.chevron_left_rounded, color: C.muted),
              ]),
            ),
            const SizedBox(height: S.sm),
          ],
          if (loading) const Center(child: Padding(padding: EdgeInsets.all(S.lg), child: CircularProgressIndicator())),
        ]),
      ),
    );
  }
}

class BookScreen extends StatefulWidget {
  final Map book;
  const BookScreen({super.key, required this.book});
  @override
  State<BookScreen> createState() => _BookScreenState();
}

class _BookScreenState extends State<BookScreen> {
  Map? info;
  Object? error;
  int? resume;
  bool saved = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final i = await Api.call('/api/books/${Uri.encodeComponent(widget.book['id'])}');
      if (mounted) setState(() => (info = i, error = null));
    } catch (e) {
      if (mounted) setState(() => error = e);
    }
    final r = (await _recent()).where((x) => x['book']['id'] == widget.book['id']).firstOrNull;
    final s = await Store.get<List>('libSaved', []);
    if (mounted) setState(() => (resume = (r?['part'] as num?)?.toInt(), saved = s.any((b) => b['id'] == widget.book['id'])));
  }

  Future<void> _open(int part) async {
    await go(context, ReaderScreen(book: widget.book, part: part));
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final b = widget.book;
    final i = info;
    return AppPage(title: b['t'], children: [
      HeroBanner(kicker: _death(b).isEmpty ? 'كتاب' : _death(b), title: b['t'], subtitle: b['a'], stats: i == null ? [] : [((i['parts'] as num).toInt(), 'جزءًا للقراءة'), (((b['w'] ?? 0) as num).toInt(), 'كلمة')]),
      if (error != null && i == null) ...[Text(apiErrorMessage(error!), textAlign: TextAlign.center), AppButton('إعادة المحاولة', onPressed: _load)],
      if (i == null && error == null) const Center(child: Column(children: [CircularProgressIndicator(), SizedBox(height: 8), Text('يُجهَّز الكتاب للقراءة…', style: mutedStyle)])),
      if (i != null) ...[
        Row(children: [
          Expanded(flex: 2, child: AppButton(resume != null ? 'تابع من الجزء ${toAr(resume! + 1)}' : 'ابدأ القراءة', icon: Icons.menu_book_rounded, onPressed: () => _open(resume ?? 0))),
          const SizedBox(width: S.sm),
          Expanded(
            child: AppButton(saved ? 'محفوظ' : 'احفظه', outline: true, icon: saved ? Icons.bookmark_rounded : Icons.bookmark_border_rounded, onPressed: () async {
              final l = [for (final x in await Store.get<List>('libSaved', [])) Map<String, dynamic>.from(x)];
              saved ? l.removeWhere((x) => x['id'] == b['id']) : l.insert(0, Map<String, dynamic>.from(b));
              await Store.set('libSaved', l);
              setState(() => saved = !saved);
            }),
          ),
          IconButton(onPressed: () => SharePlus.instance.share(ShareParams(text: '📖 «${b['t']}» — ${b['a']}\nاقرأه كاملًا في المكتبة الإسلامية بتطبيق «صدقة جارية» · $appLink')), icon: const Icon(Icons.share_rounded, color: C.primary)),
        ]),
        AppCard(
          padding: const EdgeInsets.symmetric(horizontal: S.md, vertical: 12),
          onTap: () => go(context, BookSearchScreen(book: b)),
          child: const Row(children: [
            Icon(Icons.manage_search_rounded, color: C.primary),
            SizedBox(width: S.sm),
            Expanded(child: Text('ابحث في نص الكتاب…', style: mutedStyle)),
          ]),
        ),
        if ((i['toc'] as List).isNotEmpty) const SectionTitle('الفهرس'),
        for (final t in i['toc'] as List)
          InkWell(
            onTap: () => _open((t['part'] as num).toInt()),
            child: Container(
              padding: EdgeInsetsDirectional.fromSTEB(12.0 + ((t['l'] as num) - 1) * 14, 10, 12, 10),
              decoration: BoxDecoration(color: C.card, borderRadius: BorderRadius.circular(12)),
              child: Row(children: [
                Expanded(child: Text(t['t'], maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14.5, fontWeight: t['l'] == 1 ? FontWeight.w700 : FontWeight.w400, color: t['l'] == 1 ? C.primary : C.text))),
                Text(toAr((t['part'] as num).toInt() + 1), style: mutedStyle),
              ]),
            ),
          ),
        const Text(libraryCredit, style: mutedStyle),
      ],
    ]);
  }
}

/// Reads one part; font size remembered; long-press a paragraph to share it as an image.
class ReaderScreen extends StatefulWidget {
  final Map book;
  final int part;
  /// Words to mark (from «ابحث في نص الكتاب»); the reader scrolls to the first paragraph holding them.
  final List<String> find;
  /// The excerpt that was tapped, to pick the right paragraph when several hold the words.
  final String? hint;
  const ReaderScreen({super.key, required this.book, required this.part, this.find = const [], this.hint});
  @override
  State<ReaderScreen> createState() => _ReaderScreenState();
}

class _ReaderScreenState extends State<ReaderScreen> {
  late int part = widget.part;
  int parts = 0;
  List? blocks;
  Object? error;
  double size = 19;
  final scroll = ScrollController();
  late List<String> find = widget.find;
  int? _target; // block to scroll to
  final _targetKey = GlobalKey();
  final _built = <int>{};

  @override
  void initState() {
    super.initState();
    Store.get<num>('libFont', 19).then((v) => mounted ? setState(() => size = v.toDouble()) : null);
    _fetch();
  }

  Future<void> _fetch() async {
    setState(() => (blocks = null, error = null));
    try {
      final r = await Api.call('/api/books/${Uri.encodeComponent(widget.book['id'])}/parts/$part');
      if (mounted) setState(() => (blocks = r['blocks'], parts = r['parts'], _target = part == widget.part ? _findTarget(r['blocks'] as List) : null));
      if (scroll.hasClients) scroll.jumpTo(0);
      if (_target != null) _reveal();
      await _remember(widget.book, part);
      await Tracker.markActive();
    } catch (e) {
      if (mounted) setState(() => error = e);
    }
  }

  /// The paragraph the search pointed at: holds every word, and the tapped excerpt when there is one.
  int? _findTarget(List b) {
    if (find.isEmpty) return null;
    final hint = widget.hint == null ? '' : searchKey(widget.hint!.replaceAll('…', '').trim());
    final probe = hint.length > 40 ? hint.substring(0, 40) : hint;
    int? first;
    for (var i = 0; i < b.length; i++) {
      final key = searchKey('${b[i]['p'] ?? b[i]['t'] ?? ''}');
      if (!find.every(key.contains)) continue;
      first ??= i;
      if (probe.isEmpty || key.contains(probe)) return i;
    }
    return first;
  }

  /// Scrolls the lazily built list until the target paragraph is built, then brings it into view.
  Future<void> _reveal() async {
    final t = _target;
    if (t == null) return;
    await WidgetsBinding.instance.endOfFrame;
    var dir = 1;
    for (var i = 0; i < 60 && mounted; i++) {
      final ctx = _targetKey.currentContext;
      if (ctx != null) {
        if (ctx.mounted) await Scrollable.ensureVisible(ctx, alignment: 0.15, duration: const Duration(milliseconds: 250));
        return;
      }
      if (!scroll.hasClients) return;
      final p = scroll.position;
      if (_built.isNotEmpty) dir = _built.reduce(max) < t + 1 ? 1 : -1;
      _built.clear();
      final to = i == 0 ? p.maxScrollExtent * t / max(1, blocks?.length ?? 1) : p.pixels + dir * p.viewportDimension * 0.8;
      scroll.jumpTo(to.clamp(0.0, p.maxScrollExtent));
      await WidgetsBinding.instance.endOfFrame;
    }
  }

  void _zoom(double d) {
    setState(() => size = (size + d).clamp(15, 30));
    Store.set('libFont', size);
  }

  void _go(int d) {
    part += d;
    find = const [];
    _fetch();
  }

  @override
  Widget build(BuildContext context) {
    final b = blocks;
    return Scaffold(
      backgroundColor: C.paper,
      appBar: AppBar(
        backgroundColor: C.paper,
        title: Text(widget.book['t'], maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(tooltip: 'ابحث في الكتاب', onPressed: () => go(context, BookSearchScreen(book: widget.book)), icon: const Icon(Icons.search_rounded)),
          TextButton(onPressed: () => _zoom(-2), child: const Text('أ-', style: TextStyle(fontWeight: FontWeight.w700))),
          TextButton(onPressed: () => _zoom(2), child: const Text('أ+', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 18))),
        ],
      ),
      body: error != null
          ? Center(child: Column(mainAxisSize: MainAxisSize.min, children: [Text(apiErrorMessage(error!)), const SizedBox(height: 8), SizedBox(width: 200, child: AppButton('إعادة المحاولة', onPressed: _fetch))]))
          : b == null
              ? const Center(child: CircularProgressIndicator())
              : ListView.builder(
                  controller: scroll,
                  padding: const EdgeInsets.fromLTRB(S.lg, S.sm, S.lg, 40),
                  itemCount: b.length + 2,
                  itemBuilder: (_, i) {
                    _built.add(i);
                    if (i == (_target ?? -2) + 1) {
                      return KeyedSubtree(key: _targetKey, child: _block(b, i));
                    }
                    return _block(b, i);
                  },
                ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: Text(find.isNotEmpty ? 'الكلمات المطلوبة مظلّلة · اضغط مطولًا على فقرة لمشاركتها' : 'اضغط مطولًا على أي فقرة لمشاركتها كصورة', textAlign: TextAlign.center, style: const TextStyle(color: C.muted, fontSize: 11.5)),
        ),
      ),
    );
  }

  Widget _block(List b, int i) {
    if (i == 0) return Text('الجزء ${toAr(part + 1)} من ${toAr(parts)}', textAlign: TextAlign.center, style: mutedStyle);
    if (i == b.length + 1) {
      return Padding(
        padding: const EdgeInsets.only(top: S.lg),
        child: Row(children: [
          Expanded(child: AppButton('السابق', outline: true, onPressed: part == 0 ? null : () => _go(-1))),
          const SizedBox(width: S.sm),
          Expanded(child: AppButton(part + 1 >= parts ? 'تمّ الكتاب' : 'التالي', onPressed: part + 1 >= parts ? null : () => _go(1))),
        ]),
      );
    }
    final x = b[i - 1];
    if (x['t'] != null) {
      return Padding(
        padding: const EdgeInsets.only(top: S.md, bottom: S.sm),
        child: Text.rich(
          highlighted(x['t'], find, TextStyle(fontFamily: F.serif, fontWeight: FontWeight.w700, color: C.primary, fontSize: x['h'] == 1 ? 22 : (x['h'] == 2 ? 19 : 17))),
          textAlign: TextAlign.center,
        ),
      );
    }
    return GestureDetector(
      onLongPress: () => shareCard(context, ShareContent(label: widget.book['t'], text: x['p'], source: widget.book['a'] ?? '')),
      child: Container(
        padding: const EdgeInsets.only(bottom: 10),
        decoration: i == (_target ?? -2) + 1 ? const BoxDecoration(border: BorderDirectional(start: BorderSide(color: C.gold, width: 3))) : null,
        child: Padding(
          padding: EdgeInsetsDirectional.only(start: i == (_target ?? -2) + 1 ? 8 : 0),
          child: Text.rich(highlighted(x['p'], find, TextStyle(fontFamily: F.serif, fontSize: size, height: 1.95, color: C.text)), textAlign: TextAlign.justify),
        ),
      ),
    );
  }
}

/// Search inside one book: every word must be in the paragraph (or chapter heading); each place
/// found opens the reader on its part, scrolled to it, with the words marked.
class BookSearchScreen extends StatefulWidget {
  final Map book;
  const BookSearchScreen({super.key, required this.book});
  @override
  State<BookSearchScreen> createState() => _BookSearchScreenState();
}

class _BookSearchScreenState extends State<BookSearchScreen> {
  final ctl = TextEditingController();
  Timer? t;
  Map? res;
  bool loading = false;
  Object? error;
  List<String> words = [];
  int _req = 0;

  @override
  void dispose() {
    t?.cancel();
    ctl.dispose();
    super.dispose();
  }

  void _changed(String v, {bool now = false}) {
    t?.cancel();
    t = Timer(Duration(milliseconds: now ? 0 : 450), _search);
  }

  Future<void> _search() async {
    final q = ctl.text.trim();
    final id = ++_req;
    if (plain(q).replaceAll(RegExp(r'\s'), '').length < 2) return setState(() => (res = null, error = null, words = []));
    setState(() => (loading = true, error = null));
    try {
      final r = await Api.bookSearch(widget.book['id'], q);
      if (mounted && id == _req) setState(() => (res = r, words = highlightWords(q)));
    } catch (e) {
      if (mounted && id == _req) setState(() => (res = null, error = e));
    }
    if (mounted && id == _req) setState(() => loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final items = ((res?['items'] as List?) ?? []).cast<Map>();
    final total = ((res?['total'] ?? 0) as num).toInt();
    return Scaffold(
      appBar: AppBar(title: Text('ابحث في «${widget.book['t']}»', maxLines: 1, overflow: TextOverflow.ellipsis)),
      body: ListView(padding: const EdgeInsets.fromLTRB(S.lg, S.sm, S.lg, 60), children: [
        TextField(
          controller: ctl,
          autofocus: true,
          textInputAction: TextInputAction.search,
          onChanged: _changed,
          onSubmitted: (v) => _changed(v, now: true),
          decoration: InputDecoration(
            hintText: 'كلمة أو أكثر من نص الكتاب…',
            prefixIcon: const Icon(Icons.search_rounded),
            filled: true,
            fillColor: Colors.white,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(R.md)),
          ),
        ),
        const SizedBox(height: S.sm),
        if (loading) const LinearProgressIndicator(minHeight: 2),
        if (error != null) ...[
          Text(error is ApiError && (error as ApiError).code == 'too_short' ? 'اكتب حرفين على الأقل' : apiErrorMessage(error!), textAlign: TextAlign.center, style: const TextStyle(color: C.danger)),
          TextButton(onPressed: _search, child: const Text('إعادة المحاولة')),
        ],
        if (res == null && error == null && !loading)
          const Padding(padding: EdgeInsets.all(S.lg), child: Text('تظهر هنا المواضع التي فيها كل الكلمات التي تكتبها، بلا اعتبار للتشكيل.', textAlign: TextAlign.center, style: mutedStyle)),
        if (res != null)
          Padding(
            padding: const EdgeInsets.only(bottom: S.sm),
            child: Text(
              total == 0 ? 'لا توجد هذه الكلمات معًا في الكتاب — جرّب كلمة أخرى' : (total > items.length ? '${toAr(total)} موضعًا — تظهر أول ${toAr(items.length)}' : '${toAr(total)} ${total <= 10 ? 'مواضع' : 'موضعًا'}'),
              style: mutedStyle,
            ),
          ),
        for (final x in items) ...[
          AppCard(
            padding: const EdgeInsets.all(S.md),
            onTap: () => go(context, ReaderScreen(book: widget.book, part: (x['part'] as num).toInt(), find: words, hint: x['snippet'] as String?)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                Icon(x['chapter'] == true ? Icons.bookmark_rounded : Icons.format_quote_rounded, size: 17, color: C.gold),
                const SizedBox(width: 6),
                Expanded(
                  child: x['chapter'] == true
                      ? Text.rich(highlighted('${x['heading']}', words, const TextStyle(fontWeight: FontWeight.w700, color: C.primary, fontSize: 15)), maxLines: 2, overflow: TextOverflow.ellipsis)
                      : Text(x['heading'] != null ? '${x['heading']}' : 'الجزء ${toAr((x['part'] as num).toInt() + 1)}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, color: C.primary, fontSize: 14)),
                ),
                Text('الجزء ${toAr((x['part'] as num).toInt() + 1)}', style: mutedStyle.copyWith(fontSize: 12)),
              ]),
              if (x['snippet'] != null) ...[
                const SizedBox(height: 4),
                Text.rich(highlighted('${x['snippet']}', words, const TextStyle(fontFamily: F.serif, fontSize: 16.5, height: 1.8, color: C.text))),
              ],
            ]),
          ),
          const SizedBox(height: S.sm),
        ],
        const SizedBox(height: S.md),
        const Text(libraryCredit, style: TextStyle(fontSize: 11.5, color: C.muted, height: 1.7)),
      ]),
    );
  }
}
