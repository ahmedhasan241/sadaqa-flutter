import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../data/repo.dart';
import '../routes.dart' show go, routeFor;
import '../services/store.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../widgets/ui.dart';
import 'learn.dart' show TopicScreen;

// v1.62.3 «صلاة الجنازة»: the funeral prayer to follow along, step by step: four dots for the four takbirat,
// what to say after each (the du'a for the deceased after the third, and the short du'a after the fourth), then
// the madhhab note and the rulings. Below that: the funeral from the deathbed to the grave as the reference
// articles, a small personal record of funerals prayed and burials attended (Store 'janazah'), and a way to
// «الدعاء للمتوفين». Every ruling and du'a is copied word for word from «المرجع الديني» (janazah.json, built
// from learn.json; a test checks each text is there).

/// How many of the four takbirat have been said at [step] (0 before the first, 4 from the fourth on).
int janazahTakbirat(int step) => step.clamp(0, 4);

/// The record with [key] ('prayed' or 'buried') moved by [d], never below zero.
Map<String, dynamic> janazahBump(Map s, String key, int d) => {...s, key: math.max(0, ((s[key] as num?) ?? 0).toInt() + d)};

class JanazahScreen extends StatefulWidget {
  const JanazahScreen({super.key});
  @override
  State<JanazahScreen> createState() => _JanazahScreenState();
}

class _JanazahScreenState extends State<JanazahScreen> {
  Map? data;
  Map<String, dynamic> rec = {};
  int step = 0;

  @override
  void initState() {
    super.initState();
    () async {
      final d = await Repo.load('janazah');
      final r = Map<String, dynamic>.from(await Store.get<Map>('janazah', const {}));
      if (!mounted) return;
      setState(() {
        data = d as Map;
        rec = r;
      });
    }();
  }

  Future<void> _bump(String key, int d) async {
    HapticFeedback.selectionClick();
    final r = janazahBump(rec, key, d);
    setState(() => rec = r);
    await Store.set('janazah', r);
  }

  void _go(int i) {
    HapticFeedback.selectionClick();
    setState(() => step = i);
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

  Widget _dua(Map x) => Container(
        margin: const EdgeInsets.only(top: S.sm),
        padding: const EdgeInsets.all(S.md),
        decoration: BoxDecoration(color: C.primarySoft, borderRadius: BorderRadius.circular(R.md)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('«${x['text']}»', textAlign: TextAlign.center, style: serifStyle.copyWith(fontSize: 18, height: 1.9)),
          const SizedBox(height: 4),
          Text('${x['src']}', textAlign: TextAlign.center, style: mutedStyle.copyWith(fontSize: 12)),
        ]),
      );

  Widget _dots(int said) => Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        for (var i = 1; i <= 4; i++) ...[
          if (i > 1) Container(width: 18, height: 2, color: i <= said ? C.primary : C.hairline),
          AnimatedContainer(
            duration: const Duration(milliseconds: 260),
            width: 34,
            height: 34,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: i <= said ? C.primary : C.card,
              border: Border.all(color: i <= said ? C.primary : C.hairline, width: 2),
            ),
            child: Text(toAr(i), style: TextStyle(fontWeight: FontWeight.w800, color: i <= said ? (C.dark ? C.bg : Colors.white) : C.muted)),
          ),
        ],
      ]);

  Widget _count(String label, String key, String addTip) {
    final n = ((rec[key] as num?) ?? 0).toInt();
    return Row(children: [
      Expanded(child: Text(label, style: _body)),
      IconButton(onPressed: n == 0 ? null : () => _bump(key, -1), icon: Icon(Icons.remove_circle_outline_rounded, color: n == 0 ? C.hairline : C.muted), tooltip: 'تراجع'),
      SizedBox(width: 34, child: Text(toAr(n), textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18, color: C.text))),
      IconButton(onPressed: () => _bump(key, 1), icon: Icon(Icons.add_circle_rounded, color: C.primary), tooltip: addTip),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final d = data;
    if (d == null) return const LoadingPage(title: 'صلاة الجنازة');
    final steps = (d['STEPS'] as List).cast<Map>();
    final s = steps[step];
    final qirat = d['QIRAT'] as Map;
    return AppPage(title: 'صلاة الجنازة', children: [
      HeroBanner(
        colors: G.night,
        icon: Icons.mosque_rounded,
        kicker: 'أربع تكبيرات بلا ركوع ولا سجود',
        title: 'صلاة الجنازة خطوة بخطوة',
        subtitle: 'تابعها معنا تكبيرةً تكبيرة، بما يُقال بعد كل واحدة',
        stats: [(((rec['prayed'] as num?) ?? 0).toInt(), 'صلّيت عليها'), (((rec['buried'] as num?) ?? 0).toInt(), 'شهدت دفنها')],
      ),
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('${d['INTRO']}', style: _body),
          Divider(height: S.lg, color: C.hairline),
          Text('«${qirat['text']}»', textAlign: TextAlign.center, style: serifStyle.copyWith(fontSize: 17, height: 1.9)),
          const SizedBox(height: 4),
          Text('${qirat['src']}', textAlign: TextAlign.center, style: mutedStyle.copyWith(fontSize: 12)),
        ]),
      ),
      AppCard(
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 220),
          child: Column(key: ValueKey(step), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _dots(janazahTakbirat(step)),
            const SizedBox(height: S.md),
            Text('الخطوة ${toAr(step + 1)} من ${toAr(steps.length)}', textAlign: TextAlign.center, style: mutedStyle.copyWith(fontSize: 12.5)),
            Text('${s['title']}', textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w900, fontSize: 20, color: C.primary)),
            const SizedBox(height: S.sm),
            Text('${s['body']}', style: _body),
            if (step == 3) ...[_dua(d['DUA3'] as Map), const SizedBox(height: S.sm), Text('${d['DUA3_NOTE']}', style: mutedStyle.copyWith(fontSize: 13.5))],
            if (step == 4) _dua(d['DUA4'] as Map),
          ]),
        ),
      ),
      PrevNextBar(
        prevTitle: step > 0 ? '${steps[step - 1]['title']}' : null,
        onPrev: step > 0 ? () => _go(step - 1) : null,
        nextTitle: step < steps.length - 1 ? '${steps[step + 1]['title']}' : 'من البداية',
        nextLabel: step < steps.length - 1 ? 'التالي' : 'أعد',
        onNext: () => _go(step < steps.length - 1 ? step + 1 : 0),
      ),
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('اختلاف المذاهب', style: _title),
          const SizedBox(height: 4),
          Text('${d['MADHHAB']}', style: _body),
          Divider(height: S.lg, color: C.hairline),
          Text('أحكام متفرقة', style: _title),
          for (final t in (d['RULINGS'] as List).cast<String>()) _bullet(t),
          const SizedBox(height: S.sm),
          AppButton('اقرأ المقال كاملًا', icon: Icons.menu_book_rounded, outline: true, onPressed: () => _open('${d['PRAYER_ARTICLE']}')),
        ]),
      ),
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('سجلّي', style: _title),
          Text('سجّل كل جنازة تصلّي عليها أو تشهد دفنها، تذكيرًا لنفسك بالأجر.', style: mutedStyle),
          const SizedBox(height: 4),
          _count('جنائز صلّيت عليها', 'prayed', 'صلّيت على جنازة'),
          _count('جنائز شهدت دفنها', 'buried', 'شهدت دفن جنازة'),
        ]),
      ),
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('من الاحتضار إلى ما بعد الدفن', style: _title),
          const SizedBox(height: 4),
          for (final (i, x) in (d['JOURNEY'] as List).cast<Map>().indexed)
            InkWell(
              onTap: () => _open('${x['id']}'),
              borderRadius: BorderRadius.circular(R.sm),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(children: [
                  Container(
                    width: 26,
                    height: 26,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: C.primarySoft, shape: BoxShape.circle),
                    child: Text(toAr(i + 1), style: TextStyle(color: C.primary, fontWeight: FontWeight.w800, fontSize: 13)),
                  ),
                  const SizedBox(width: S.sm),
                  Expanded(child: Text('${x['title']}', style: TextStyle(fontSize: 15, color: C.text, fontWeight: FontWeight.w600))),
                  Icon(Icons.chevron_left_rounded, color: C.muted),
                ]),
              ),
            ),
        ]),
      ),
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('ادعُ لمن فقدت', style: _title),
          Text('أضف اسمه في «الدعاء للمتوفين» ليدعو له من يستخدم غَرْس.', style: _body),
          const SizedBox(height: S.sm),
          AppButton('الدعاء للمتوفين', icon: Icons.volunteer_activism_rounded, onPressed: () => go(context, routeFor('/deceased')!)),
        ]),
      ),
      Text('الأحكام والأدعية منقولة كما هي من «المرجع الديني» في غَرْس.', textAlign: TextAlign.center, style: mutedStyle.copyWith(fontSize: 12.5)),
    ]);
  }
}
