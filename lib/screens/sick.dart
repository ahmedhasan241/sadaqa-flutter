import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';
import '../data/repo.dart';
import '../routes.dart' show go, routeFor;
import '../theme.dart';
import '../util/ar.dart';
import '../widgets/ui.dart';
import 'learn.dart' show TopicScreen;

// v1.62.3 «رفيق المريض», in two parts. «أزور مريضًا»: the reward of visiting, what the visitor says (the three
// du'as, each to share, and a counter for the one said seven times) and the manners of the visit. «أنا مريض»:
// how to pray by what one can do (standing, sitting, on the side, lying down: pick it and see those steps), the
// chair, purity and joining, and what is recommended for the sick, with a way to «وصيتي وحقوقي». Every ruling
// and du'a is copied word for word from the two articles in «المرجع الديني» (sick.json, built from learn.json; a
// test checks it).

/// How the sick person can pray, and the steps of the article that apply.
const sickPositions = [
  ('stand', 'قائمًا', [0]),
  ('sit', 'جالسًا', [1, 2]),
  ('side', 'على جنبي', [3]),
  ('back', 'مستلقيًا', [4, 5]),
];

/// The steps for a position.
List<int> sickSteps(String pos) => sickPositions.firstWhere((p) => p.$1 == pos, orElse: () => sickPositions.first).$3;

/// The share text of a du'a: the words and where they come from.
String sickShareText(Map dua) => '«${dua['text']}»\n(${dua['src']})';

class SickScreen extends StatefulWidget {
  const SickScreen({super.key});
  @override
  State<SickScreen> createState() => _SickScreenState();
}

class _SickScreenState extends State<SickScreen> {
  Map? data;
  bool visitor = true;
  String pos = 'stand';
  int seven = 0;

  @override
  void initState() {
    super.initState();
    Repo.load('sick').then((d) {
      if (mounted) setState(() => data = d as Map);
    });
  }

  Future<void> _open(String id) async {
    Map? found;
    void walk(Object? o) {
      if (found != null) return;
      if (o is List) o.forEach(walk);
      if (o is Map) {
        if (o['id'] == id && o['blocks'] != null) {
          found = o;
          return;
        }
        o.values.forEach(walk);
      }
    }

    walk(await Repo.learnCategories());
    if (found != null && mounted) await go(context, TopicScreen(topic: found));
  }

  TextStyle get _title => TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: C.text);
  TextStyle get _body => TextStyle(fontSize: 14.5, height: 1.75, color: C.text);

  Widget _bullet(String t) => Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(padding: const EdgeInsets.only(top: 9), child: Container(width: 6, height: 6, decoration: BoxDecoration(color: C.primary, shape: BoxShape.circle))),
          const SizedBox(width: S.sm),
          Expanded(child: Text(t, style: _body)),
        ]),
      );

  Widget _quote(Map x, {bool quran = false}) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(quran ? '﴿${x['text']}﴾' : '«${x['text']}»', textAlign: TextAlign.center, style: quran ? quranStyle.copyWith(fontSize: 19) : serifStyle.copyWith(fontSize: 17.5, height: 1.9)),
        const SizedBox(height: 4),
        Text('${x['src']}', textAlign: TextAlign.center, style: mutedStyle.copyWith(fontSize: 12)),
      ]);

  Widget _articleButton(String label, String id) => AppButton(label, icon: Icons.menu_book_rounded, outline: true, onPressed: () => _open(id));

  List<Widget> _visitor(Map d) {
    final say = (d['SAY'] as List).cast<Map>();
    return [
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _quote(d['KHURFA'] as Map),
          Divider(height: S.lg, color: C.hairline),
          Text('${d['VISIT_INTRO']}', style: _body),
        ]),
      ),
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('ما تقوله للمريض', style: _title),
          for (final (i, x) in say.indexed) ...[
            Container(
              margin: const EdgeInsets.only(top: S.sm),
              padding: const EdgeInsets.all(S.md),
              decoration: BoxDecoration(color: C.primarySoft, borderRadius: BorderRadius.circular(R.md)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                _quote(x),
                if (i == 1) ...[
                  const SizedBox(height: S.sm),
                  Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    for (var k = 0; k < 7; k++)
                      Container(
                        width: 12,
                        height: 12,
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        decoration: BoxDecoration(shape: BoxShape.circle, color: k < seven ? C.primary : Colors.transparent, border: Border.all(color: C.primary, width: 1.5)),
                      ),
                  ]),
                  const SizedBox(height: S.xs),
                  Center(
                    child: TextButton(
                      onPressed: () {
                        HapticFeedback.selectionClick();
                        setState(() => seven = seven >= 7 ? 0 : seven + 1);
                      },
                      child: Text(seven >= 7 ? 'تمّت سبعًا، ابدأ من جديد' : 'قلتها (${toAr(seven)} من ٧)', style: TextStyle(color: C.primary, fontWeight: FontWeight.w800)),
                    ),
                  ),
                ],
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: IconButton(
                    onPressed: () => SharePlus.instance.share(ShareParams(text: sickShareText(x))),
                    icon: Icon(Icons.ios_share_rounded, color: C.primary, size: 20),
                    tooltip: 'أرسله لمريض',
                  ),
                ),
              ]),
            ),
          ],
        ]),
      ),
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('آداب العيادة', style: _title),
          for (final t in (d['VISIT_ADAB'] as List).cast<String>()) _bullet(t),
          const SizedBox(height: S.sm),
          _quote(d['RIGHTS'] as Map),
          const SizedBox(height: S.sm),
          _articleButton('اقرأ مقال عيادة المريض', '${d['VISIT_ARTICLE']}'),
        ]),
      ),
    ];
  }

  List<Widget> _patient(Map d) {
    final steps = (d['STEPS'] as List).cast<String>();
    return [
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('${d['PRAYER_INTRO']}', style: _body),
          const SizedBox(height: S.sm),
          _quote(d['AYAH_ISTITAA'] as Map, quran: true),
          Divider(height: S.lg, color: C.hairline),
          _quote(d['HADITH_STAND'] as Map),
        ]),
      ),
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('كيف أصلي؟ اختر ما تستطيعه', style: _title),
          const SizedBox(height: S.sm),
          ChipBar<String>(items: [for (final p in sickPositions) (p.$1, p.$2)], value: pos, onChanged: (v) => setState(() => pos = v)),
          const SizedBox(height: S.xs),
          for (final i in sickSteps(pos)) _bullet(steps[i]),
          if (pos == 'stand' || pos == 'sit') ...[
            const SizedBox(height: S.sm),
            Text('الصلاة على الكرسي', style: _title.copyWith(fontSize: 15)),
            Text('${d['CHAIR']}', style: _body),
          ],
          const SizedBox(height: S.sm),
          Text('${d['HANAFI']}', style: mutedStyle.copyWith(fontSize: 13.5)),
        ]),
      ),
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('الطهارة والجمع', style: _title),
          for (final t in (d['TAHARA'] as List).cast<String>()) _bullet(t),
          const SizedBox(height: S.sm),
          _quote(d['AYAH_HARAJ'] as Map, quran: true),
          const SizedBox(height: S.sm),
          _articleButton('اقرأ مقال صلاة المريض', '${d['PRAYER_ARTICLE']}'),
        ]),
      ),
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('ما يُستحب للمريض', style: _title),
          for (final t in (d['FOR_SICK'] as List).cast<String>()) _bullet(t),
          const SizedBox(height: S.sm),
          AppButton('وصيتي وحقوقي', icon: Icons.history_edu_rounded, outline: true, onPressed: () => go(context, routeFor('/wasiyya')!)),
        ]),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final d = data;
    if (d == null) return const LoadingPage(title: 'رفيق المريض');
    return AppPage(title: 'رفيق المريض', children: [
      HeroBanner(
        colors: G.sky,
        icon: Icons.healing_rounded,
        kicker: 'في خُرفة الجنة',
        title: 'رفيق المريض',
        subtitle: 'ما تقوله إذا زرت مريضًا، وكيف يصلي المريض بقدر استطاعته',
      ),
      ChipBar<bool>(items: const [(true, 'أزور مريضًا'), (false, 'أنا مريض')], value: visitor, onChanged: (v) => setState(() => visitor = v)),
      ...(visitor ? _visitor(d) : _patient(d)),
      Text('الأحكام والأدعية منقولة كما هي من «المرجع الديني» في غَرْس.', textAlign: TextAlign.center, style: mutedStyle.copyWith(fontSize: 12.5)),
    ]);
  }
}
