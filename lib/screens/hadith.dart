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

class HadithBooksScreen extends StatelessWidget {
  const HadithBooksScreen({super.key});
  @override
  Widget build(BuildContext context) => AppPage(title: 'كتب الحديث', children: [
        AppCard(
          color: C.goldSoft,
          onTap: () => go(context, const HadithCheckScreen()),
          child: const Row(children: [
            IconCircle(Icons.verified_rounded, bg: Colors.white),
            SizedBox(width: S.md),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('هل هذا الحديث صحيح؟', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                Text('ابحث بكلمات من الحديث لتعرف درجته قبل أن تنشره', style: mutedStyle),
              ]),
            ),
          ]),
        ),
        for (final (id, name, about) in hadithBooks)
          AppCard(
            onTap: () => go(context, HadithBookScreen(book: id, name: name)),
            child: Row(children: [
              const IconCircle(Icons.local_library_rounded, bg: C.goldSoft),
              const SizedBox(width: S.md),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 17)),
                  Text(about, style: mutedStyle),
                ]),
              ),
              const Icon(Icons.chevron_left_rounded, color: C.muted),
            ]),
          ),
      ]);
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
    if (sections.isEmpty) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    final sec = sections[idx];
    return Scaffold(
      appBar: AppBar(title: Text(widget.name)),
      body: Column(children: [
        if (sections.length > 1)
          Container(
            color: C.primary,
            padding: const EdgeInsets.symmetric(horizontal: S.sm, vertical: 6),
            child: Row(children: [
              IconButton(onPressed: idx == 0 ? null : () => _go(-1), icon: const Icon(Icons.chevron_right_rounded, color: Colors.white)),
              Expanded(
                child: Column(children: [
                  Text('الكتاب ${toAr(idx + 1)} من ${toAr(sections.length)}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                  Text('الأحاديث ${toAr(sec[1])} – ${toAr(sec[2])}', style: const TextStyle(color: C.onPrimaryMuted, fontSize: 12)),
                ]),
              ),
              IconButton(onPressed: idx == sections.length - 1 ? null : () => _go(1), icon: const Icon(Icons.chevron_left_rounded, color: Colors.white)),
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
                      separatorBuilder: (_, _) => const SizedBox(height: S.sm),
                      itemBuilder: (_, i) {
                        if (i == list!.length) return idx < sections.length - 1 ? AppButton('الكتاب التالي', onPressed: () => _go(1)) : const SizedBox();
                        final h = list![i];
                        return AppCard(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                            Row(children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                                decoration: BoxDecoration(color: C.goldSoft, borderRadius: BorderRadius.circular(99)),
                                child: Text(toAr(h['number']), style: const TextStyle(color: C.primary, fontWeight: FontWeight.w700)),
                              ),
                              const SizedBox(width: 6),
                              if (h['grade'] != null) Text(h['grade'], style: TextStyle(color: gradeColor(h['grade']), fontWeight: FontWeight.w700, fontSize: 12.5)),
                              const Spacer(),
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                onPressed: () => shareCard(context, ShareContent(label: 'حديث شريف', text: h['text'], source: '${widget.name} (${toAr(h['number'])})${h['grade'] != null ? ' · ${h['grade']}' : ''}')),
                                icon: const Icon(Icons.ios_share_rounded, size: 20, color: C.muted),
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

/// «هل هذا الحديث صحيح؟» — finds a hadith in the nine books by words from it and shows its grade.
class HadithCheckScreen extends StatefulWidget {
  const HadithCheckScreen({super.key});
  @override
  State<HadithCheckScreen> createState() => _HadithCheckScreenState();
}

class _HadithCheckScreenState extends State<HadithCheckScreen> {
  final ctl = TextEditingController();
  Map? res;
  bool loading = false;
  String error = '';
  final open = <String>{};

  Future<void> _search() async {
    final term = ctl.text.trim();
    if (term.split(RegExp(r'\s+')).length < 2) return setState(() => error = 'اكتب كلمتين على الأقل من نص الحديث');
    setState(() => (loading = true, error = ''));
    try {
      final r = await Api.hadithSearch(term);
      setState(() => res = r);
    } catch (e) {
      setState(() => (res = null, error = e is ApiError && e.code == 'loading' ? 'يتم تجهيز كتب الحديث على الخادم لأول مرة، حاول بعد دقائق' : apiErrorMessage(e)));
    }
    setState(() => loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final items = (res?['items'] as List?) ?? [];
    return AppPage(title: 'التحقق من حديث', children: [
      const HeroBanner(
        kicker: 'قبل أن تنشر',
        title: 'هل هذا الحديث صحيح؟',
        subtitle: 'ابحث بكلمات من نص الحديث في الكتب التسعة، مع حكم الشيخ الألباني حيث وُجد',
        icon: Icons.verified_rounded,
      ),
      TextField(
        controller: ctl,
        minLines: 2,
        maxLines: 4,
        decoration: InputDecoration(hintText: 'الصق نص الحديث أو اكتب كلمات منه…', filled: true, fillColor: Colors.white, border: OutlineInputBorder(borderRadius: BorderRadius.circular(R.md))),
      ),
      AppButton(loading ? 'جارٍ البحث…' : 'ابحث', icon: Icons.search_rounded, onPressed: loading ? null : _search),
      if (error.isNotEmpty) Text(error, textAlign: TextAlign.center, style: const TextStyle(color: C.danger)),
      if (res != null) Text((res!['total'] ?? 0) == 0 ? 'لم يُعثر على الحديث في الكتب التسعة — تثبّت قبل نشره' : '${toAr(res!['total'])} نتيجة', style: mutedStyle),
      for (final h in items)
        Builder(builder: (_) {
          final k = '${h['book']}-${h['number']}';
          final isOpen = open.contains(k);
          return AppCard(
            onTap: () => setState(() => isOpen ? open.remove(k) : open.add(k)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                Expanded(child: Text('${h['bookName']} (${toAr(h['number'])})', style: const TextStyle(fontWeight: FontWeight.w700, color: C.primary))),
                if (h['grade'] != null)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                    decoration: BoxDecoration(color: gradeColor(h['grade']).withValues(alpha: 0.12), borderRadius: BorderRadius.circular(99)),
                    child: Text('${h['grade']}${h['gradeBy'] != null ? ' — ${h['gradeBy']}' : ''}', style: TextStyle(color: gradeColor(h['grade']), fontWeight: FontWeight.w700, fontSize: 12)),
                  ),
              ]),
              const SizedBox(height: 6),
              Text(h['text'], maxLines: isOpen ? null : 4, overflow: isOpen ? null : TextOverflow.ellipsis, style: serifStyle.copyWith(fontSize: 18)),
              if (h['grade'] != null && !RegExp('ضعيف|موضوع|منكر|لم يُحكم').hasMatch(h['grade']))
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: ShareCardButton(ShareContent(label: 'حديث شريف', text: h['text'], source: '${h['bookName']} (${toAr(h['number'])}) · ${h['grade']}')),
                ),
            ]),
          );
        }),
      if (res != null) const Text('مسند أحمد وسنن الدارمي من مشروع Open-Hadith-Data (رخصة ODbL) ولا يصحبهما حكم على الأحاديث — «لم يُحكم عليه» يعني: اسأل أهل العلم قبل النشر.', textAlign: TextAlign.center, style: TextStyle(fontSize: 11.5, color: C.muted)),
    ]);
  }
}
