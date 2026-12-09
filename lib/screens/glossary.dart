import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';
import '../data/repo.dart';
import '../routes.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../util/search_match.dart';
import '../widgets/share_card.dart';
import '../widgets/ui.dart';

const termsN = Noun('مصطلح واحد', 'مصطلحان', 'مصطلحات', 'مصطلحًا');

/// «معجم المصطلحات الشرعية»: short, standard definitions by field, searchable, offline.
class GlossaryScreen extends StatefulWidget {
  /// A term to show first (when opened from the search).
  final String? focus;
  const GlossaryScreen({super.key, this.focus});
  @override
  State<GlossaryScreen> createState() => _GlossaryScreenState();
}

class _GlossaryScreenState extends State<GlossaryScreen> {
  List cats = [];
  List<({Map t, String key, String tkey})> terms = [];
  String? cat;
  String q = '';
  final ctl = TextEditingController();

  @override
  void initState() {
    super.initState();
    if (widget.focus != null) ctl.text = q = widget.focus!;
    Repo.load('glossary').then((g) {
      if (!mounted) return;
      setState(() {
        cats = g['CATEGORIES'] as List;
        terms = [for (final t in g['TERMS'] as List) (t: t as Map, key: searchKey('${t['t']} ${t['d']}'), tkey: searchKey(t['t']))];
      });
    });
  }

  @override
  void dispose() {
    ctl.dispose();
    super.dispose();
  }

  String _catTitle(String id) => (cats.where((c) => c['id'] == id).firstOrNull?['title'] ?? '') as String;

  @override
  Widget build(BuildContext context) {
    final words = searchWords(q);
    final inCat = cat == null ? terms : terms.where((x) => x.t['c'] == cat).toList();
    final list = words.isEmpty ? inCat : findIn(inCat, words, key: (x) => x.key, title: (x) => x.tkey, phrase: searchKey(q), limit: 400).items;
    return Scaffold(
      appBar: AppBar(title: const Text('معجم المصطلحات الشرعية')),
      body: ListView.separated(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.fromLTRB(S.lg, S.sm, S.lg, 48),
        itemCount: list.length + 1,
        separatorBuilder: (_, _) => const SizedBox(height: S.md),
        itemBuilder: (_, i) {
          if (i == 0) {
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              HeroBanner(
                kicker: 'يعمل بدون إنترنت',
                title: 'معجم المصطلحات',
                subtitle: 'تعريفات مختصرة للمصطلحات الشرعية في العقيدة والفقه والحديث والقرآن والسيرة والأخلاق',
                icon: Icons.translate_rounded,
                colors: G.sky,
                stats: [(terms.length, 'مصطلحًا'), (cats.length, 'أقسام')],
              ),
              const SizedBox(height: S.md),
              AppButton('اختبر نفسك في المصطلحات', icon: Icons.fact_check_rounded, outline: true, onPressed: () => go(context, routeFor('/glossary-quiz')!)),
              const SizedBox(height: S.md),
              TextField(
                controller: ctl,
                onChanged: (v) => setState(() => q = v),
                decoration: InputDecoration(
                  hintText: 'ابحث: الإحسان، المتواتر، الإدغام، القياس…',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: q.isEmpty
                      ? null
                      : IconButton(
                          onPressed: () => setState(() {
                                ctl.clear();
                                q = '';
                              }),
                          icon: const Icon(Icons.close_rounded)),
                  filled: true,
                  fillColor: C.card,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(R.md), borderSide: BorderSide(color: C.border)),
                  enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(R.md), borderSide: BorderSide(color: C.border)),
                ),
              ),
              const SizedBox(height: S.sm),
              ChipBar<String?>(
                items: [(null, 'الكل'), for (final c in cats) (c['id'] as String, c['title'] as String)],
                value: cat,
                onChanged: (v) => setState(() => cat = v),
              ),
              const SizedBox(height: S.sm),
              Text(list.isEmpty && terms.isNotEmpty ? 'لا توجد نتائج — جرّب كلمة أخرى' : arCount(list.length, termsN), style: mutedStyle),
            ]);
          }
          final t = list[i - 1].t;
          return _TermCard(term: t, category: cat == null ? _catTitle(t['c']) : null, open: widget.focus != null && t['t'] == widget.focus);
        },
      ),
    );
  }
}

class _TermCard extends StatelessWidget {
  final Map term;
  final String? category;
  final bool open;
  const _TermCard({required this.term, this.category, this.open = false});

  @override
  Widget build(BuildContext context) => AppCard(
        color: open ? C.paper : C.card,
        padding: const EdgeInsets.fromLTRB(S.md, S.md, S.md, S.xs),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (category != null) Text(category!, style: TextStyle(color: C.gold, fontWeight: FontWeight.w700, fontSize: 12)),
          Text(term['t'], style: TextStyle(fontFamily: F.serif, fontWeight: FontWeight.w700, fontSize: 21, color: C.primary, height: 1.6)),
          Text(term['d'], style: bodyStyle.copyWith(fontSize: 15)),
          Row(mainAxisAlignment: MainAxisAlignment.end, children: [
            IconButton(
              tooltip: 'مشاركة نصًا',
              onPressed: () => SharePlus.instance.share(ShareParams(text: '${term['t']}: ${term['d']}\n\n— من «معجم المصطلحات» في تطبيق «غَرْس» · $appLink')),
              icon: Icon(Icons.share_rounded, color: C.muted, size: 20),
            ),
            ShareCardButton(ShareContent(label: 'من معجم المصطلحات', text: '${term['t']}\n${term['d']}', source: 'معجم المصطلحات الشرعية')),
          ]),
        ]),
      );
}
