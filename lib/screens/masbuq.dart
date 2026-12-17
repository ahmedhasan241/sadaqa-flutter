import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../data/repo.dart';
import '../routes.dart' show go, routeFor;
import '../theme.dart';
import '../util/ar.dart';
import '../widgets/ui.dart';
import 'learn.dart' show TopicScreen;

// v1.62.5 «فاتتني ركعة»: for the latecomer to a prayer in congregation. Pick the prayer and how many rak'ahs you
// caught with the imam to see the article's worked example for that case, and a row of the prayer's rak'ahs: those
// with the imam, those to make up, and where you sit for the tashahhud, by the article's rule (what you caught
// counts, the first tashahhud once you have two, the last at the end). Then how to join the imam, what catches a
// rak'ah, the congregation and Jumu'ah, what to recite and the warnings. Nothing is stored. Every text is copied word
// for word from «المسبوق: إدراك الركعة وقضاء ما فاته» in «المرجع الديني» (masbuq.json, built from learn.json; a
// test checks it).

/// The prayers: id, name on the chip, rak'ahs.
const masbuqPrayers = [
  ('fajr', 'الفجر', 2),
  ('dhuhr', 'الظهر', 4),
  ('asr', 'العصر', 4),
  ('maghrib', 'المغرب', 3),
  ('isha', 'العشاء', 4),
  ('jumuah', 'الجمعة', 2),
];

/// «لم أدرك ركعة», «ركعة», «ركعتين», «ثلاث ركعات».
const masbuqCaughtLabels = ['لم أدرك ركعة', 'ركعة', 'ركعتين', 'ثلاث ركعات'];

/// The article's worked example for the case (an index into EXAMPLES), or null when it has none.
int? masbuqExample(String prayer, int caught) => switch ((prayer, caught)) {
      ('fajr', 1) => 0,
      ('fajr', 0) => 1,
      ('maghrib', 1) => 2,
      ('maghrib', 2) => 3,
      ('dhuhr' || 'asr' || 'isha', 2) => 4,
      ('dhuhr' || 'asr' || 'isha', 1) => 5,
      ('jumuah', _) => null,
      (_, 0) => 6,
      _ => null,
    };

/// The prayer's rak'ahs in order: whether it was with the imam, and the sitting after it (the first tashahhud once
/// you have two, when the prayer has more than two; the last at the end).
List<({bool imam, String? sit})> masbuqPlan(int total, int caught) => [
      for (var r = 1; r <= total; r++) (imam: r <= caught, sit: r == total ? 'التشهد الأخير' : (r == 2 && total > 2 ? 'التشهد الأول' : null)),
    ];

class MasbuqScreen extends StatefulWidget {
  const MasbuqScreen({super.key});
  @override
  State<MasbuqScreen> createState() => _MasbuqScreenState();
}

class _MasbuqScreenState extends State<MasbuqScreen> {
  Map? data;
  String prayer = 'dhuhr';
  int caught = 1;

  @override
  void initState() {
    super.initState();
    Repo.load('masbuq').then((d) {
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

  Widget _quote(Map x) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('«${x['text']}»', textAlign: TextAlign.center, style: serifStyle.copyWith(fontSize: 17, height: 1.9)),
          const SizedBox(height: 4),
          Text('${x['src']}', textAlign: TextAlign.center, style: mutedStyle.copyWith(fontSize: 12)),
        ]),
      );

  Widget _card(List<Widget> children) => AppCard(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children));

  Widget _plan(int total) {
    final plan = masbuqPlan(total, caught);
    // On the filled boxes: white on the light theme's olive, the deep olive on the dark theme's light one.
    final ink = C.dark ? C.primaryDark : Colors.white;
    return Wrap(spacing: 6, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
      for (final (i, r) in plan.indexed) ...[
        Container(
          width: 64,
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: r.imam ? C.primary : C.paper,
            borderRadius: BorderRadius.circular(R.sm),
            border: Border.all(color: C.primary, width: 1.5),
          ),
          child: Column(children: [
            Text(toAr(i + 1), style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18, color: r.imam ? ink : C.primary)),
            Text(r.imam ? 'مع الإمام' : 'تقضيها', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: r.imam ? ink : C.primary)),
          ]),
        ),
        if (r.sit != null)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            decoration: BoxDecoration(color: C.primarySoft, borderRadius: BorderRadius.circular(R.sm)),
            child: Text(r.sit!, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: C.primary)),
          ),
      ],
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final d = data;
    if (d == null) return const LoadingPage(title: 'فاتتني ركعة');
    final p = masbuqPrayers.firstWhere((x) => x.$1 == prayer);
    final total = p.$3;
    final c = caught.clamp(0, total - 1);
    final ex = masbuqExample(prayer, c);
    final examples = (d['EXAMPLES'] as List).cast<String>();
    final catches = (d['CATCH'] as List).cast<String>();
    final left = total - c;
    final jumuah = prayer == 'jumuah';
    return AppPage(title: 'فاتتني ركعة', children: [
      HeroBanner(
        colors: G.dusk,
        icon: Icons.directions_walk_rounded,
        kicker: 'المسبوق في الصلاة',
        title: 'فاتتني ركعة',
        subtitle: 'اختر الصلاة وكم ركعة أدركت مع الإمام، فترى ما تقضيه',
      ),
      _card([
        Text('أي صلاة؟', style: _title),
        const SizedBox(height: S.xs),
        ChipBar<String>(
          items: [for (final x in masbuqPrayers) (x.$1, x.$2)],
          value: prayer,
          onChanged: (v) {
            HapticFeedback.selectionClick();
            setState(() => prayer = v);
          },
        ),
        const SizedBox(height: S.sm),
        Text('كم ركعة أدركت مع الإمام؟', style: _title),
        const SizedBox(height: S.xs),
        ChipBar<int>(
          items: [for (var k = 0; k < total; k++) (k, masbuqCaughtLabels[k])],
          value: c,
          onChanged: (v) {
            HapticFeedback.selectionClick();
            setState(() => caught = v);
          },
        ),
      ]),
      _card([
        if (jumuah) ...[
          Text('صلاة الجمعة', style: _title),
          Text(catches[3], style: _body),
          if (c == 1) ...[
            const SizedBox(height: S.sm),
            _plan(2),
          ],
        ] else ...[
          Row(children: [
            Expanded(child: Text('ما تقضيه', style: _title)),
            Text(arCount(left, rakahsN), style: TextStyle(fontWeight: FontWeight.w800, color: C.primary)),
          ]),
          const SizedBox(height: S.sm),
          _plan(total),
          const SizedBox(height: S.sm),
          if (ex != null)
            Container(
              padding: const EdgeInsets.all(S.md),
              decoration: BoxDecoration(color: C.primarySoft, borderRadius: BorderRadius.circular(R.md)),
              child: Text(examples[ex], style: _body),
            ),
          const SizedBox(height: S.sm),
          Text('${d['RULE']}', style: mutedStyle.copyWith(fontSize: 13.5, height: 1.7)),
        ],
      ]),
      _card([
        Text('كيف تدخل مع الإمام؟', style: _title),
        Text('${d['INTRO']}', style: _body),
        for (final t in (d['ENTER'] as List).cast<String>()) _bullet(t),
        _quote(d['ENTER_HADITH'] as Map),
        Text('${d['ABU_BAKRA']}', style: _body),
      ]),
      _card([
        Text('بمَ تُدرك الركعة والجماعة والجمعة؟', style: _title),
        for (final t in catches) _bullet(t),
        _quote(d['CATCH_HADITH'] as Map),
      ]),
      _card([
        Text('ماذا تقرأ فيما تقضيه؟', style: _title),
        Text('${d['READING']}', style: _body),
        Divider(height: S.lg, color: C.hairline),
        Text('تنبيهات', style: _title),
        for (final t in (d['NOTES'] as List).cast<String>()) _bullet(t),
      ]),
      AppButton('سجود السهو', icon: Icons.replay_rounded, outline: true, onPressed: () => go(context, routeFor('/sahw')!)),
      AppButton('اقرأ المقال كاملًا', icon: Icons.menu_book_rounded, outline: true, onPressed: () => _open('${d['ARTICLE']}')),
      Text('النصوص منقولة كما هي من مقال «المسبوق» في «المرجع الديني» في غَرْس.', textAlign: TextAlign.center, style: mutedStyle.copyWith(fontSize: 12.5)),
    ]);
  }
}
