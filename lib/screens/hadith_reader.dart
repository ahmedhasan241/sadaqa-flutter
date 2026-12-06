import 'dart:async';
import 'dart:math';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';
import '../data/repo.dart';
import '../routes.dart';
import '../services/api.dart';
import '../services/store.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../widgets/share_card.dart';
import '../widgets/ui.dart';
import 'hadith.dart';

const hadithN = Noun('حديث واحد', 'حديثان', 'أحاديث', 'حديثًا');

/// A grade that may be shared as an image: graded, and neither weak nor fabricated.
bool hadithShareable(String? grade) => grade != null && !RegExp('ضعيف|موضوع|منكر|لم يُحكم').hasMatch(grade);

/// «صحيح مسلم · رقم ٦٧٨٤»
String hadithRef(Map h) => '${h['bookName'] ?? ''} · رقم ${toAr(h['number'] ?? '')}';

/// A hadith's number; a few books have sub-numbers such as 402.2.
num _n(Map h) => h['number'] as num;

/// The server's hadith books with their counts; the built-in list if it was never reached.
Future<List<Map>> loadHadithBooks() async {
  try {
    final items = ((await Api.hadithBooks())['items'] as List).cast<Map>();
    if (items.isNotEmpty) return items;
  } catch (_) {}
  return [for (final (id, name, _) in hadithBooks) {'id': id, 'name': name, 'count': 0, 'graded': true}];
}

/// Today's hadith — the same for everyone on a date — kept on the phone for the last week, so it
/// shows offline too. Null when it was never loaded today and the server can't be reached.
Future<Map<String, dynamic>?> dailyHadith() async {
  final date = dateKey();
  final kept = Map<String, dynamic>.from(await Store.get<Map>('dailyHadith', {}));
  if (kept[date] is Map) return Map<String, dynamic>.from(kept[date]);
  try {
    final item = (await Api.hadithDaily(date))['item'];
    if (item is! Map || item['text'] == null) return null;
    kept[date] = item;
    final dates = kept.keys.toList()..sort();
    for (final d in dates.take(max(0, dates.length - 7))) {
      kept.remove(d);
    }
    await Store.set('dailyHadith', kept);
    return Map<String, dynamic>.from(item);
  } catch (_) {
    return null;
  }
}

/// Hadiths starred in the reader, search or home; kept whole so they open offline.
class SavedHadith {
  static final keys = ValueNotifier<Set<String>>({});
  static bool _loaded = false;

  static String keyOf(Map h) => '${h['book']}:${h['number']}';

  static Future<List<Map<String, dynamic>>> all() async {
    final l = [for (final x in await Store.get<List>('savedHadith', [])) Map<String, dynamic>.from(x)];
    keys.value = {for (final h in l) keyOf(h)};
    _loaded = true;
    return l;
  }

  static Future<void> ensure() async {
    if (!_loaded) await all();
  }

  static Future<void> toggle(Map h) async {
    final l = await all();
    final k = keyOf(h);
    if (l.any((x) => keyOf(x) == k)) {
      l.removeWhere((x) => keyOf(x) == k);
    } else {
      l.insert(0, {for (final f in const ['book', 'number', 'text', 'grade', 'gradeBy', 'bookName']) f: h[f]});
    }
    await Store.set('savedHadith', l);
    keys.value = {for (final x in l) keyOf(x)};
  }
}

/// Finds where hadith [number] sits in a book that can only be read by position ([page] reads
/// from a position). Numbers rise with the position: mostly by one, sometimes skipping some, and a
/// few books add sub-numbers (402.2). Each page read narrows the range, and the next guess follows
/// the numbers' pace between the closest known neighbours. Returns the position of [number] — or of
/// the first number after it — with the page read from there; null when nothing is at or after it.
Future<({int offset, List<Map> items})?> locateHadith(num number, int count, Future<List<Map>> Function(int offset) page, {int limit = 30}) async {
  if (count <= 0) return null;
  // Known neighbours: position pL holds nL < number; position pH holds nH > number (pH = count: unknown).
  var pL = -1, pH = count;
  num nL = 0, nH = 0;
  for (var tries = 0; tries < 24; tries++) {
    // Whole numbers rise by at least one a step; [limit] spare places allow for sub-numbers.
    final lower = max(pL + 1, pH < count ? pH - (nH - number).ceil() - limit : 0);
    final upper = min(pH - 1, pL + (number - nL).ceil());
    if (lower >= count) return null;
    final guess = pH < count ? pL + ((number - nL) * (pH - pL) / max(1, nH - nL)).round() : upper;
    final o = max(lower, min(min(max(guess, lower), max(lower, upper)) - limit ~/ 2, count - 1));
    final items = await page(o);
    if (items.isEmpty) return null;
    final i = items.indexWhere((h) => _n(h) >= number);
    if (i < 0) {
      pL = o + items.length - 1;
      nL = _n(items.last);
      if (pL >= count - 1) return null;
      continue;
    }
    if (i > 0 || _n(items[i]) == number || o == pL + 1) return (offset: o + i, items: items.sublist(i));
    pH = o;
    nH = _n(items.first);
  }
  return null;
}

/// One hadith: number (or book and number), grade, text, and save / copy / share.
class HadithCard extends StatefulWidget {
  final Map h;
  /// «صحيح البخاري · رقم ١» on top (search, saved, home) instead of the number alone (reader).
  final bool showBook;
  /// Lines shown before the text opens on a tap; null shows it all.
  final int? clamp;
  /// The hadith that was asked for (search result, «انتقل إلى رقم», today's hadith).
  final bool marked;
  /// «اقرأه في الكتاب» — opens the reader there.
  final VoidCallback? onContext;
  const HadithCard(this.h, {super.key, this.showBook = false, this.clamp, this.marked = false, this.onContext});
  @override
  State<HadithCard> createState() => _HadithCardState();
}

class _HadithCardState extends State<HadithCard> {
  bool open = false;

  @override
  void initState() {
    super.initState();
    SavedHadith.ensure();
  }

  @override
  Widget build(BuildContext context) {
    final h = widget.h;
    final grade = h['grade'] as String?;
    final text = '${h['text']}';
    final shareable = hadithShareable(grade);
    final clamp = widget.clamp != null && !open ? widget.clamp : null;
    return AppCard(
      color: widget.marked ? C.paper : C.card,
      onTap: widget.clamp == null ? null : () => setState(() => open = !open),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          if (widget.showBook)
            Expanded(child: Text(hadithRef(h), style: const TextStyle(fontWeight: FontWeight.w700, color: C.primary, fontSize: 14.5)))
          else ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
              decoration: BoxDecoration(color: widget.marked ? C.gold : C.goldSoft, borderRadius: BorderRadius.circular(99)),
              child: Text(toAr(h['number']), style: TextStyle(color: widget.marked ? Colors.white : C.primary, fontWeight: FontWeight.w700)),
            ),
            const Spacer(),
          ],
          if (grade != null) gradePill(grade, h['gradeBy'] as String?),
        ]),
        const SizedBox(height: 6),
        Text(text, maxLines: clamp, overflow: clamp == null ? null : TextOverflow.ellipsis, style: serifStyle.copyWith(fontSize: 19)),
        Row(children: [
          ValueListenableBuilder(
            valueListenable: SavedHadith.keys,
            builder: (_, keys, _) {
              final saved = keys.contains(SavedHadith.keyOf(h));
              return IconButton(
                tooltip: saved ? 'إزالة من المحفوظات' : 'احفظه',
                visualDensity: VisualDensity.compact,
                onPressed: () => SavedHadith.toggle(h),
                icon: Icon(saved ? Icons.bookmark_rounded : Icons.bookmark_border_rounded, size: 21, color: saved ? C.gold : C.muted),
              );
            },
          ),
          IconButton(
            tooltip: 'نسخ',
            visualDensity: VisualDensity.compact,
            onPressed: () {
              Clipboard.setData(ClipboardData(text: '$text\n(${hadithRef(h)}${grade != null ? ' · $grade' : ''})'));
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('نُسخ الحديث')));
            },
            icon: const Icon(Icons.copy_rounded, size: 19, color: C.muted),
          ),
          // Only graded, accepted hadiths become images; the rest can still go out as text.
          if (shareable)
            ShareCardButton(ShareContent(label: 'حديث شريف', text: text, source: '${hadithRef(h)} · $grade'))
          else
            IconButton(
              tooltip: 'مشاركة كنص',
              visualDensity: VisualDensity.compact,
              onPressed: () => SharePlus.instance.share(ShareParams(text: '$text\n(${hadithRef(h)}${grade != null ? ' · $grade' : ''})\n— من تطبيق «صدقة جارية» · $appLink')),
              icon: const Icon(Icons.share_rounded, size: 20, color: C.muted),
            ),
          const Spacer(),
          if (widget.onContext != null) TextButton.icon(onPressed: widget.onContext, icon: const Icon(Icons.menu_book_rounded, size: 18), label: const Text('في الكتاب')),
        ]),
      ]),
    );
  }
}

Widget gradePill(String grade, String? by) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      decoration: BoxDecoration(color: gradeColor(grade).withValues(alpha: 0.12), borderRadius: BorderRadius.circular(99)),
      child: Text('$grade${by != null && by != grade ? ' — $by' : ''}', style: TextStyle(color: gradeColor(grade), fontWeight: FontWeight.w700, fontSize: 12)),
    );

/// Reads a whole hadith book in order, page after page as you scroll; jumps to a number,
/// remembers where you stopped, and stars hadiths into «المحفوظات».
class HadithReaderScreen extends StatefulWidget {
  final String book, name;
  /// Open at this hadith (or the first one after it); otherwise where you stopped, or the start.
  final num? number;
  const HadithReaderScreen({super.key, required this.book, required this.name, this.number});
  @override
  State<HadithReaderScreen> createState() => _HadithReaderScreenState();
}

class _HadithReaderScreenState extends State<HadithReaderScreen> {
  static const _limit = 30;
  List<Map> items = [];
  int start = 0; // position of items.first in the book
  int count = 0;
  bool graded = true, loading = false, loadingPrev = false, done = false, hasSections = false;
  Object? error;
  num? marked;
  String note = '';
  final scroll = ScrollController();
  final _keys = <num, GlobalKey>{};

  @override
  void initState() {
    super.initState();
    _init();
  }

  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  Future<List<Map>> _page(int offset) async {
    final r = await Api.hadithPage(widget.book, offset, limit: _limit);
    count = ((r['book']?['count'] ?? count) as num).toInt();
    return (r['items'] as List).cast<Map>();
  }

  Future<void> _init() async {
    final books = await loadHadithBooks();
    final b = books.where((x) => x['id'] == widget.book).firstOrNull;
    count = ((b?['count'] ?? 0) as num).toInt();
    graded = b?['graded'] != false;
    hasSections = ((await Repo.load('hadith_sections'))[widget.book] as List?)?.isNotEmpty == true;
    final resume = widget.number ?? await Store.get<num?>('hadithAt-${widget.book}', null);
    if (resume != null && resume > 1) {
      await _jump(resume, mark: widget.number != null);
    } else {
      await _reset(0);
    }
  }

  /// Starts the list at [offset].
  Future<void> _reset(int offset) async {
    setState(() => (loading = true, error = null, note = ''));
    try {
      final l = await _page(offset);
      if (!mounted) return;
      setState(() => (items = l, start = offset, done = l.length < _limit, marked = null));
      if (scroll.hasClients) scroll.jumpTo(0);
    } catch (e) {
      if (mounted) setState(() => error = e);
    }
    if (mounted) setState(() => loading = false);
  }

  /// Starts the list at hadith [number] (or the next one there is).
  Future<void> _jump(num number, {bool mark = true}) async {
    setState(() => (loading = true, error = null, note = ''));
    try {
      if (count == 0) await _page(0);
      final r = await locateHadith(number, count, _page, limit: _limit);
      if (!mounted) return;
      if (r == null) {
        if (items.isEmpty) await _reset(0);
        if (mounted) setState(() => note = 'لا يوجد في هذا الكتاب حديث برقم ${toAr(number)}؛ آخر أحاديثه قبل ذلك.');
      } else {
        final first = _n(r.items.first);
        setState(() {
          items = r.items;
          start = r.offset;
          done = false;
          marked = mark ? first : null;
          note = first != number ? 'لا يوجد حديث برقم ${toAr(number)} في هذا الكتاب؛ هذا أول ما بعده.' : '';
        });
        if (scroll.hasClients) scroll.jumpTo(0);
      }
    } catch (e) {
      if (mounted && items.isNotEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(apiErrorMessage(e))));
      } else if (mounted) {
        setState(() => error = e);
      }
    }
    if (mounted) setState(() => loading = false);
    if (items.isNotEmpty && items.length < 10) _more(); // near the end of the book
  }

  Future<void> _more() async {
    if (loading || done || items.isEmpty) return;
    loading = true;
    try {
      final l = await _page(start + items.length);
      if (mounted) setState(() => (items = [...items, ...l], done = l.length < _limit));
    } catch (_) {
      // Shown as a retry button at the end.
      if (mounted) setState(() => done = false);
    }
    loading = false;
    if (mounted) setState(() {});
  }

  Future<void> _prev() async {
    if (loadingPrev || start == 0) return;
    setState(() => loadingPrev = true);
    try {
      final from = max(0, start - _limit);
      final l = await _page(from);
      final keep = l.take(start - from).toList();
      if (mounted) setState(() => (items = [...keep, ...items], start = from));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(apiErrorMessage(e))));
    }
    if (mounted) setState(() => loadingPrev = false);
  }

  /// Remembers the hadith at the top of the screen, for «تابع القراءة».
  void _savePlace() {
    final top = MediaQuery.paddingOf(context).top + kToolbarHeight;
    num? best;
    double bestY = double.infinity;
    for (final e in _keys.entries) {
      final box = e.value.currentContext?.findRenderObject() as RenderBox?;
      if (box == null || !box.attached) continue;
      final y = box.localToGlobal(Offset.zero).dy;
      if (y + box.size.height > top + 8 && y < bestY) {
        bestY = y;
        best = e.key;
      }
    }
    if (best == null) return;
    Store.set('hadithAt-${widget.book}', best);
    Store.set('hadithLast', {'book': widget.book, 'name': widget.name, 'number': best});
  }

  Future<void> _askNumber() async {
    final ctl = TextEditingController();
    final n = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('انتقل إلى حديث'),
        content: TextField(
          controller: ctl,
          autofocus: true,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(hintText: count > 0 ? 'رقم الحديث (الكتاب فيه ${arCount(count, hadithN)})' : 'رقم الحديث'),
          onSubmitted: (v) => Navigator.pop(ctx, _parse(v)),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(ctx, _parse(ctl.text)), child: const Text('انتقل')),
        ],
      ),
    );
    if (n != null && n > 0) _jump(n);
  }

  static int? _parse(String v) => int.tryParse(v.trim().replaceAllMapped(RegExp('[٠-٩]'), (m) => '${m[0]!.codeUnitAt(0) - 0x0660}'));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.name),
        actions: [
          IconButton(tooltip: 'ابحث في هذا الكتاب', onPressed: () => go(context, HadithCheckScreen(book: widget.book)), icon: const Icon(Icons.search_rounded)),
          IconButton(tooltip: 'انتقل إلى رقم', onPressed: _askNumber, icon: const Icon(Icons.tag_rounded)),
          if (hasSections)
            IconButton(tooltip: 'القراءة بالأبواب', onPressed: () => go(context, HadithBookScreen(book: widget.book, name: widget.name)), icon: const Icon(Icons.view_list_rounded)),
        ],
      ),
      body: error != null && items.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(S.lg),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(error is ApiError && (error as ApiError).code == 'loading' ? 'يتم تجهيز كتب الحديث على الخادم، حاول بعد دقائق' : apiErrorMessage(error!), textAlign: TextAlign.center),
                  const SizedBox(height: 8),
                  SizedBox(width: 200, child: AppButton('إعادة المحاولة', onPressed: _init)),
                ]),
              ),
            )
          : items.isEmpty
              ? const Center(child: CircularProgressIndicator())
              : NotificationListener<ScrollNotification>(
                  onNotification: (n) {
                    if (n.metrics.pixels > n.metrics.maxScrollExtent - 600) _more();
                    if (n is ScrollEndNotification) _savePlace();
                    return false;
                  },
                  child: ListView.builder(
                    controller: scroll,
                    padding: const EdgeInsets.fromLTRB(S.lg, S.md, S.lg, 100),
                    itemCount: items.length + 2,
                    itemBuilder: (_, i) {
                      if (i == 0) return _head();
                      if (i == items.length + 1) return _tail();
                      final h = items[i - 1];
                      final n = _n(h);
                      return Padding(
                        key: _keys.putIfAbsent(n, GlobalKey.new),
                        padding: const EdgeInsets.only(bottom: S.sm),
                        child: HadithCard(h, marked: n == marked),
                      );
                    },
                  ),
                ),
    );
  }

  Widget _head() => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(
          count > 0 && items.isNotEmpty
              ? 'الأحاديث ${toAr(_n(items.first))} – ${toAr(_n(items.last))} · في الكتاب ${arCount(count, hadithN)}'
              : '',
          textAlign: TextAlign.center,
          style: mutedStyle.copyWith(fontSize: 12.5),
        ),
        if (!graded)
          AppCard(
            color: C.goldSoft,
            padding: const EdgeInsets.all(S.md),
            child: const Text('لم يُحكم على أحاديث هذا الكتاب في المصدر (Open-Hadith-Data)، ففيها الصحيح وغيره — اسأل أهل العلم قبل أن تنشر شيئًا منها.', style: TextStyle(fontSize: 13, height: 1.7)),
          ),
        if (note.isNotEmpty) Padding(padding: const EdgeInsets.symmetric(vertical: S.sm), child: Text(note, textAlign: TextAlign.center, style: const TextStyle(color: C.danger, fontSize: 13))),
        if (start > 0)
          Padding(
            padding: const EdgeInsets.only(bottom: S.sm),
            child: loadingPrev
                ? const Center(child: Padding(padding: EdgeInsets.all(S.sm), child: CircularProgressIndicator()))
                : TextButton.icon(onPressed: _prev, icon: const Icon(Icons.expand_less_rounded), label: Text('الأحاديث السابقة (قبل رقم ${toAr(_n(items.first))})')),
          ),
      ]);

  Widget _tail() {
    if (done) return const Padding(padding: EdgeInsets.all(S.lg), child: Text('تمّ الكتاب، والحمد لله', textAlign: TextAlign.center, style: mutedStyle));
    if (loading) return const Center(child: Padding(padding: EdgeInsets.all(S.lg), child: CircularProgressIndicator()));
    return Center(child: TextButton.icon(onPressed: _more, icon: const Icon(Icons.expand_more_rounded), label: const Text('المزيد')));
  }
}

/// «تابع القراءة» in the hadith books: the last book and hadith you read.
Future<Map?> lastHadithPlace() async => await Store.get<Map?>('hadithLast', null);
