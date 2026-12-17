import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import '../data/repo.dart';
import '../routes.dart';
import '../services/api.dart';
import '../services/store.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../widgets/share_card.dart';
import '../widgets/ui.dart';
import 'hadith_reader.dart';
import 'saved.dart';

const hadithBooks = [
  ('nawawi', 'الأربعون النووية', '٤٢ حديثًا جامعًا'),
  ('qudsi', 'الأحاديث القدسية', '٤٠ حديثًا قدسيًا'),
  ('bukhari', 'صحيح البخاري', 'الإمام البخاري'),
  ('muslim', 'صحيح مسلم', 'الإمام مسلم'),
  ('abudawud', 'سنن أبي داود', 'الإمام أبو داود'),
  ('tirmidhi', 'جامع الترمذي', 'الإمام الترمذي'),
  ('nasai', 'سنن النسائي', 'الإمام النسائي'),
  ('ibnmajah', 'سنن ابن ماجه', 'الإمام ابن ماجه'),
  ('malik', 'موطأ مالك', 'الإمام مالك'),
];

const _grades = {
  'sahih': 'صحيح',
  'hasan': 'حسن',
  'hasan sahih': 'حسن صحيح',
  'sahih lighairihi': 'صحيح لغيره',
  'hasan lighairihi': 'حسن لغيره',
  'daif': 'ضعيف',
  "da'if": 'ضعيف',
  'daif jiddan': 'ضعيف جدًا',
  'maudu': 'موضوع',
  'munkar': 'منكر',
  'shadh': 'شاذ',
};
String? _gradeAr(String? g) => g == null ? null : (_grades[g.trim().toLowerCase()] ?? g);

Color gradeColor(String? g) {
  if (g == null) return C.muted;
  if (RegExp('موضوع|منكر|ضعيف').hasMatch(g)) return C.danger;
  if (g.contains('صحيح')) return C.primary;
  if (g.contains('حسن')) return const Color(0xFF2C7A7B);
  return C.gold;
}

const _cdn = 'https://cdn.jsdelivr.net/gh/fawazahmed0/hadith-api@1/editions';

/// One chapter of a book (fetched once, then kept on the phone).
Future<List<Map<String, dynamic>>> hadithSection(String book, int section) async {
  final key = 'hadith-$book-$section';
  final cached = await Store.get<List?>(key, null);
  if (cached != null) return [for (final h in cached) Map<String, dynamic>.from(h)];
  final r = await http.get(Uri.parse('$_cdn/ara-$book/sections/$section.min.json')).timeout(const Duration(seconds: 25));
  final j = jsonDecode(utf8.decode(r.bodyBytes));
  final list = [
    for (final h in j['hadiths'])
      if ((h['text'] as String?)?.trim().isNotEmpty == true)
        {
          'number': h['hadithnumber'],
          'text': (h['text'] as String).trim(),
          'grade': _gradeAr(((h['grades'] as List?) ?? []).where((x) => x['name'] == 'Al-Albani').firstOrNull?['grade']),
        },
  ];
  await Store.set(key, list);
  return list;
}

/// «كتب الحديث»: the check, where you stopped, and every book on the server to read in order.
class HadithBooksScreen extends StatefulWidget {
  const HadithBooksScreen({super.key});
  @override
  State<HadithBooksScreen> createState() => _HadithBooksScreenState();
}

class _HadithBooksScreenState extends State<HadithBooksScreen> {
  List<Map> books = [];
  Map? last;
  int saved = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final b = await loadHadithBooks();
    final l = await lastHadithPlace();
    final s = await SavedHadith.all();
    if (mounted) setState(() => (books = b, last = l, saved = s.length));
  }

  Future<void> _open(Widget page) async {
    await go(context, page);
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final total = books.fold<int>(0, (n, b) => n + ((b['count'] ?? 0) as num).toInt());
    return AppPage(title: 'كتب الحديث', children: [
      HeroBanner(
        kicker: 'السنة النبوية',
        title: 'كتب الحديث',
        subtitle: 'اقرأ الصحيحين والسنن والموطأ والمسند كاملة، حديثًا بعد حديث',
        icon: Icons.local_library_rounded,
        colors: G.sky,
        stats: [if (books.isNotEmpty) (books.length, 'كتابًا'), if (total > 0) (total, 'حديثًا')],
      ),
      AppCard(
        color: C.goldSoft,
        onTap: () => go(context, const HadithCheckScreen()),
        child: Row(children: [
          IconCircle(Icons.verified_rounded, bg: Colors.white),
          SizedBox(width: S.md),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('هل هذا الحديث صحيح؟', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
              Text('ابحث بكلمات من الحديث في كل الكتب أو في كتاب واحد، وتعرّف على درجته قبل أن تنشره', style: mutedStyle),
            ]),
          ),
        ]),
      ),
      if (last != null)
        AppCard(
          onTap: () => _open(HadithReaderScreen(book: last!['book'], name: last!['name'], number: last!['number'] as num)),
          child: Row(children: [
            Icon(Icons.bookmark_rounded, color: C.gold),
            const SizedBox(width: S.sm),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('تابع القراءة', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                Text('${last!['name']} · من الحديث رقم ${toAr(last!['number'])}', style: mutedStyle),
              ]),
            ),
            Icon(Icons.chevron_right_rounded, color: C.muted),
          ]),
        ),
      if (saved > 0)
        AppCard(
          onTap: () => _open(const SavedScreen(tab: 'hadith')),
          child: Row(children: [
            Icon(Icons.bookmarks_rounded, color: C.primary),
            const SizedBox(width: S.sm),
            Expanded(child: Text('أحاديثك المحفوظة (${toAr(saved)})', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5))),
            Icon(Icons.chevron_right_rounded, color: C.muted),
          ]),
        ),
      AppCard(
        gradient: const LinearGradient(colors: [Color(0xFF7A4E9C), Color(0xFF4A2C66)]),
        padding: const EdgeInsets.symmetric(horizontal: S.lg, vertical: S.md),
        onTap: () => go(context, routeFor('/nawawi')!),
        child: const Row(children: [
          Icon(Icons.format_list_numbered_rtl_rounded, color: Colors.white, size: 26),
          SizedBox(width: S.md),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('الأربعون النووية مع شرح ميسّر', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 15.5)),
              Text('معاني الكلمات والشرح والفوائد، وتابِع حفظك', style: TextStyle(color: C.onPrimaryMuted, fontSize: 12.5)),
            ]),
          ),
          Icon(Icons.chevron_right_rounded, color: Colors.white70),
        ]),
      ),
      AppCard(
        gradient: const LinearGradient(colors: [Color(0xFF2E6B8A), Color(0xFF173F55)]),
        padding: const EdgeInsets.symmetric(horizontal: S.lg, vertical: S.md),
        onTap: () => go(context, routeFor('/qudsi')!),
        child: const Row(children: [
          Icon(Icons.auto_awesome_rounded, color: Colors.white, size: 26),
          SizedBox(width: S.md),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('الأحاديث القدسية مع شرح ميسّر', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 15.5)),
              Text('«يقول الله تعالى…» من الصحيحين وغيرهما، بشرح وفوائد', style: TextStyle(color: C.onPrimaryMuted, fontSize: 12.5)),
            ]),
          ),
          Icon(Icons.chevron_right_rounded, color: Colors.white70),
        ]),
      ),
      const SectionTitle('تصفّح الكتب'),
      if (books.isEmpty) const Center(child: CircularProgressIndicator()),
      for (final b in books)
        AppCard(
          onTap: () => _open(HadithReaderScreen(book: b['id'], name: b['name'])),
          child: Row(children: [
            IconCircle(Icons.menu_book_rounded, glyph: 'books', bg: b['graded'] == false ? C.paper : C.goldSoft),
            const SizedBox(width: S.md),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${b['name']}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 17)),
                Text(
                  [if (((b['count'] ?? 0) as num) > 0) arCount((b['count'] as num).toInt(), hadithN), if (b['graded'] == false) 'بلا حكم على الأحاديث'].join(' · '),
                  style: mutedStyle,
                ),
              ]),
            ),
            Icon(Icons.chevron_right_rounded, color: C.muted),
          ]),
        ),
      Text('نصوص الكتب التسعة والأربعينات من مشروع hadith-api مع حكم الشيخ الألباني حيث وُجد، ومسند أحمد وسنن الدارمي من Open-Hadith-Data (رخصة ODbL).', textAlign: TextAlign.center, style: TextStyle(fontSize: 11.5, color: C.muted)),
    ]);
  }
}

/// Read a book chapter by chapter; remembers where you stopped.
class HadithBookScreen extends StatefulWidget {
  final String book, name;
  const HadithBookScreen({super.key, required this.book, required this.name});
  @override
  State<HadithBookScreen> createState() => _HadithBookScreenState();
}

class _HadithBookScreenState extends State<HadithBookScreen> {
  List sections = [];
  int idx = 0;
  List<Map<String, dynamic>>? list;
  bool error = false;
  final scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    final s = (await Repo.load('hadith_sections'))[widget.book] as List;
    final pos = (await Store.get<num>('hadithPos-${widget.book}', 0)).toInt();
    setState(() => (sections = s, idx = pos.clamp(0, s.length - 1)));
    _fetch();
  }

  Future<void> _fetch() async {
    setState(() => (list = null, error = false));
    Store.set('hadithPos-${widget.book}', idx);
    try {
      final l = await hadithSection(widget.book, sections[idx][0]);
      if (mounted) setState(() => list = l);
      if (scroll.hasClients) scroll.jumpTo(0);
    } catch (_) {
      if (mounted) setState(() => error = true);
    }
  }

  void _go(int d) {
    final n = (idx + d).clamp(0, sections.length - 1);
    if (n == idx) return;
    idx = n;
    _fetch();
  }

  @override
  Widget build(BuildContext context) {
    if (sections.isEmpty) return const LoadingPage();
    final sec = sections[idx];
    return Scaffold(
      appBar: AppBar(title: Text(widget.name)),
      body: Column(children: [
        if (sections.length > 1)
          Container(
            color: C.primaryFill,
            padding: const EdgeInsets.symmetric(horizontal: S.sm, vertical: 6),
            child: Row(children: [
              IconButton(onPressed: idx == 0 ? null : () => _go(-1), icon: const Icon(Icons.chevron_left_rounded, color: Colors.white)),
              Expanded(
                child: Column(children: [
                  Text('الكتاب ${toAr(idx + 1)} من ${toAr(sections.length)}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                  Text('الأحاديث ${toAr(sec[1])} – ${toAr(sec[2])}', style: const TextStyle(color: C.onPrimaryMuted, fontSize: 12)),
                ]),
              ),
              IconButton(onPressed: idx == sections.length - 1 ? null : () => _go(1), icon: const Icon(Icons.chevron_right_rounded, color: Colors.white)),
            ]),
          ),
        Expanded(
          child: error
              ? Center(child: Column(mainAxisSize: MainAxisSize.min, children: [const Text('تعذر التحميل، تحقق من الاتصال'), const SizedBox(height: 8), SizedBox(width: 200, child: AppButton('إعادة المحاولة', onPressed: _fetch))]))
              : list == null
                  ? const Center(child: CircularProgressIndicator())
                  : ListView.separated(
                      controller: scroll,
                      padding: const EdgeInsets.fromLTRB(S.lg, S.lg, S.lg, 100),
                      itemCount: list!.length + 1,
                      separatorBuilder: (_, _) => const SizedBox(height: S.md),
                      itemBuilder: (_, i) {
                        if (i == list!.length) return idx < sections.length - 1 ? AppButton('الكتاب التالي', onPressed: () => _go(1)) : const SizedBox();
                        final h = list![i];
                        return AppCard(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                            Row(children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                                decoration: BoxDecoration(color: C.goldSoft, borderRadius: BorderRadius.circular(99)),
                                child: Text(toAr(h['number']), style: TextStyle(color: C.primary, fontWeight: FontWeight.w700)),
                              ),
                              const SizedBox(width: 6),
                              if (h['grade'] != null) Text(h['grade'], style: TextStyle(color: gradeColor(h['grade']), fontWeight: FontWeight.w700, fontSize: 12.5)),
                              const Spacer(),
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                onPressed: () => shareCard(context, ShareContent(label: 'حديث شريف', text: h['text'], source: '${widget.name} (${toAr(h['number'])})${h['grade'] != null ? ' · ${h['grade']}' : ''}')),
                                icon: Icon(Icons.ios_share_rounded, size: 20, color: C.muted),
                              ),
                            ]),
                            Text(h['text'], style: serifStyle.copyWith(fontSize: 19)),
                          ]),
                        );
                      },
                    ),
        ),
      ]),
    );
  }
}

/// «هل هذا الحديث صحيح؟» — finds a hadith by words from it, in every book or in one, and shows its grade.
class HadithCheckScreen extends StatefulWidget {
  /// Search inside this book only (e.g. from its reader).
  final String? book;
  const HadithCheckScreen({super.key, this.book});
  @override
  State<HadithCheckScreen> createState() => _HadithCheckScreenState();
}

class _HadithCheckScreenState extends State<HadithCheckScreen> {
  final ctl = TextEditingController();
  Map? res;
  bool loading = false, accepted = false, more = false;
  String error = '';
  late String? book = widget.book;
  List<Map> books = [];

  @override
  void initState() {
    super.initState();
    loadHadithBooks().then((b) => mounted ? setState(() => books = b) : null);
  }

  Future<void> _search() async {
    final term = ctl.text.trim();
    final words = term.split(RegExp(r'\s+')).where((w) => w.length > 1).toList();
    if (words.isEmpty || (words.length == 1 && words.first.length < 3)) return setState(() => error = 'اكتب كلمة من ثلاثة أحرف على الأقل، والأفضل كلمتان أو أكثر من نص الحديث');
    FocusScope.of(context).unfocus();
    setState(() => (loading = true, error = ''));
    try {
      final r = await Api.hadithSearch(term, book: book, accepted: accepted, limit: 50);
      setState(() => res = r);
    } catch (e) {
      setState(() => (res = null, error = e is ApiError && e.code == 'loading' ? 'يتم تجهيز كتب الحديث على الخادم لأول مرة، حاول بعد دقائق' : apiErrorMessage(e)));
    }
    setState(() => loading = false);
  }

  /// The next 50 of the same answer (the server keeps up to 400 per search).
  Future<void> _more() async {
    final r = res;
    if (r == null || more) return;
    final have = ((r['items'] as List?) ?? []).length;
    setState(() => more = true);
    try {
      final n = await Api.hadithSearch(ctl.text.trim(), book: book, accepted: accepted, limit: 50, offset: have);
      final next = ((n['items'] as List?) ?? []).cast<Map>();
      // An older server ignores offset and answers the first page again: stop there.
      final seen = {for (final h in (r['items'] as List).cast<Map>()) '${h['book']}-${h['number']}'};
      final fresh = [for (final h in next) if (!seen.contains('${h['book']}-${h['number']}')) h];
      setState(() => res = {...r, 'items': [...(r['items'] as List), ...fresh], 'noMore': fresh.isEmpty});
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(apiErrorMessage(e))));
    }
    if (mounted) setState(() => more = false);
  }

  String get _where => book == null ? 'في كتب الحديث' : 'في «${books.where((b) => b['id'] == book).firstOrNull?['name'] ?? ''}»';

  @override
  Widget build(BuildContext context) {
    final items = ((res?['items'] as List?) ?? []).cast<Map>();
    final total = ((res?['total'] ?? 0) as num).toInt();
    return AppPage(title: 'التحقق من حديث', children: [
      const HeroBanner(
        kicker: 'قبل أن تنشر',
        title: 'هل هذا الحديث صحيح؟',
        subtitle: 'ابحث بكلمات من نص الحديث في الكتب التسعة والمسند، مع حكم الشيخ الألباني حيث وُجد',
        icon: Icons.verified_rounded,
      ),
      TextField(
        controller: ctl,
        minLines: 2,
        maxLines: 4,
        decoration: InputDecoration(hintText: 'الصق نص الحديث أو اكتب كلمات منه…', filled: true, fillColor: C.card, border: OutlineInputBorder(borderRadius: BorderRadius.circular(R.md))),
      ),
      if (books.isNotEmpty)
        DropdownButtonFormField<String?>(
          key: ValueKey(book),
          initialValue: book,
          isExpanded: true,
          decoration: InputDecoration(labelText: 'ابحث في', filled: true, fillColor: C.card, contentPadding: const EdgeInsets.symmetric(horizontal: S.md, vertical: 6), border: OutlineInputBorder(borderRadius: BorderRadius.circular(R.md))),
          items: [
            const DropdownMenuItem(value: null, child: Text('كل الكتب')),
            for (final b in books) DropdownMenuItem(value: b['id'] as String, child: Text('${b['name']}${b['graded'] == false ? ' (بلا حكم)' : ''}')),
          ],
          onChanged: (v) {
            setState(() => book = v);
            if (res != null) _search();
          },
        ),
      AppCard(
        padding: const EdgeInsets.symmetric(horizontal: S.md, vertical: 2),
        child: SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: accepted,
          onChanged: (v) {
            setState(() => accepted = v);
            if (res != null) _search();
          },
          title: const Text('الصحيح والحسن فقط', style: TextStyle(fontWeight: FontWeight.w700)),
          subtitle: const Text('يخفي الضعيف وما لم يُحكم عليه', style: TextStyle(fontSize: 12.5)),
        ),
      ),
      AppButton(loading ? 'جارٍ البحث…' : 'ابحث', icon: Icons.search_rounded, onPressed: loading ? null : _search),
      if (error.isNotEmpty) Text(error, textAlign: TextAlign.center, style: TextStyle(color: C.danger)),
      if (res != null)
        Text(
          total == 0
              ? 'لم يُعثر عليه $_where${accepted ? ' بين الصحيح والحسن' : ''} — تثبّت قبل نشره'
              : res!['capped'] == true
                  ? 'أكثر من ${toAr(total)} نتيجة — يظهر ${toAr(items.length)}؛ أضف كلمات أو اختر كتابًا لتضييق البحث'
                  : total > items.length
                      ? '${toAr(total)} نتيجة — يظهر ${toAr(items.length)}'
                      : '${toAr(total)} نتيجة $_where',
          style: mutedStyle,
        ),
      for (final h in items)
        HadithCard(
          h,
          key: ValueKey('${h['book']}-${h['number']}'),
          showBook: true,
          clamp: 4,
          onContext: () => go(context, HadithReaderScreen(book: h['book'], name: h['bookName'] ?? '', number: h['number'] as num)),
        ),
      if (res != null && items.length < total && res!['noMore'] != true)
        AppButton(more ? 'جارٍ التحميل…' : 'عرض المزيد من النتائج', outline: true, icon: Icons.expand_more_rounded, onPressed: more ? null : _more),
      if (res != null) Text('مسند أحمد وسنن الدارمي من مشروع Open-Hadith-Data (رخصة ODbL) ولا يصحبهما حكم على الأحاديث — «لم يُحكم عليه» يعني: اسأل أهل العلم قبل النشر.', textAlign: TextAlign.center, style: TextStyle(fontSize: 11.5, color: C.muted)),
    ]);
  }
}
