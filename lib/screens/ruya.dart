import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../data/repo.dart';
import '../routes.dart' show go, routeFor;
import '../theme.dart';
import '../util/ar.dart';
import '../widgets/ui.dart';
import 'learn.dart' show TopicScreen;

// v1.62.3 «رأيت رؤيا»: for the moment one wakes from a dream. Pick «رؤيا حسنة» or «حلم أكرهه» to see what the
// Sunnah says to do, as steps to tick off (a step said three times takes three taps), with the hadith behind them;
// then the three kinds of dream, the limits of interpreting dreams, the warnings and the note to see a doctor for
// repeated nightmares. Nothing is stored. Every text is copied word for word from the article «الرؤى والأحلام» in
// «المرجع الديني» (ruya.json, built from learn.json; a test checks it).

/// Taps a step needs: three when it is done three times, else one.
int ruyaTaps(String step) => step.contains('ثلاثًا') ? 3 : 1;

/// How many of the steps are fully done.
int ruyaDone(List<String> steps, Map<int, int> taps) => [for (final (i, s) in steps.indexed) (taps[i] ?? 0) >= ruyaTaps(s)].where((x) => x).length;

class RuyaScreen extends StatefulWidget {
  const RuyaScreen({super.key});
  @override
  State<RuyaScreen> createState() => _RuyaScreenState();
}

class _RuyaScreenState extends State<RuyaScreen> {
  Map? data;
  bool good = false;
  Map<int, int> taps = {};

  @override
  void initState() {
    super.initState();
    Repo.load('ruya').then((d) {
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

  Widget _step(int i, String s) {
    final need = ruyaTaps(s);
    final n = taps[i] ?? 0;
    final done = n >= need;
    return Semantics(
      button: true,
      checked: done,
      child: InkWell(
        borderRadius: BorderRadius.circular(R.md),
        onTap: () {
          HapticFeedback.selectionClick();
          setState(() => taps = {...taps, i: done ? 0 : n + 1});
        },
        child: Container(
          margin: const EdgeInsets.only(top: S.sm),
          padding: const EdgeInsets.all(S.sm + 2),
          decoration: BoxDecoration(
            color: done ? C.primarySoft : C.paper,
            borderRadius: BorderRadius.circular(R.md),
            border: Border.all(color: done ? C.primary : C.hairline),
          ),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(done ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded, color: done ? C.primary : C.muted, size: 22),
            const SizedBox(width: S.sm),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(s, style: _body),
                if (need > 1)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Row(children: [
                      for (var k = 0; k < need; k++)
                        Container(
                          width: 10,
                          height: 10,
                          margin: const EdgeInsetsDirectional.only(end: 6),
                          decoration: BoxDecoration(shape: BoxShape.circle, color: k < n ? C.primary : Colors.transparent, border: Border.all(color: C.primary, width: 1.5)),
                        ),
                      Text('${toAr(n > need ? need : n)} من ${toAr(need)}', style: mutedStyle.copyWith(fontSize: 12)),
                    ]),
                  ),
              ]),
            ),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final d = data;
    if (d == null) return const LoadingPage(title: 'رأيت رؤيا');
    final steps = ((good ? d['GOOD'] : d['BAD']) as List).cast<String>();
    final done = ruyaDone(steps, taps);
    return AppPage(title: 'رأيت رؤيا', children: [
      HeroBanner(
        colors: const [Color(0xFF24486B), Color(0xFF12273D)],
        icon: Icons.nights_stay_rounded,
        kicker: 'الرؤيا الصالحة من الله',
        title: 'رأيت رؤيا',
        subtitle: 'ماذا تفعل إذا استيقظت من رؤيا حسنة أو من حلم تكرهه',
      ),
      ChipBar<bool>(
        items: const [(false, 'حلم أكرهه'), (true, 'رؤيا حسنة')],
        value: good,
        onChanged: (v) => setState(() {
          good = v;
          taps = {};
        }),
      ),
      _card([
        Row(children: [
          Expanded(child: Text(good ? 'إذا رأيت رؤيا حسنة' : 'إذا رأيت ما تكره', style: _title)),
          Text('${toAr(done)} من ${toAr(steps.length)}', style: TextStyle(fontWeight: FontWeight.w800, color: done == steps.length ? C.primary : C.muted)),
        ]),
        for (final (i, s) in steps.indexed) _step(i, s),
        if (done == steps.length) ...[
          const SizedBox(height: S.sm),
          Text('أتممت الخطوات', textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w800, color: C.primary)),
        ],
      ]),
      _card([
        if (good) ...[
          _quote(d['MAIN'] as Map),
          Divider(height: S.lg, color: C.hairline),
          _quote(d['MUBASHSHIRAT'] as Map),
        ] else ...[
          _quote(d['BAD_HADITH'] as Map),
          const SizedBox(height: S.xs),
          Text('${d['BAD_STORY']}', style: _body),
        ],
      ]),
      _card([
        Text('أنواع ما يراه النائم', style: _title),
        Text('${d['INTRO']}', style: _body),
        _quote(d['THREE'] as Map),
        for (final t in (d['KINDS'] as List).cast<String>()) _bullet(t),
      ]),
      _card([
        Text('ضوابط تعبير الرؤى', style: _title),
        for (final t in (d['TABIR'] as List).cast<String>()) _bullet(t),
      ]),
      _card([
        Text('تنبيهات', style: _title),
        for (final t in (d['NOTES'] as List).cast<String>()) _bullet(t),
        const SizedBox(height: S.sm),
        Text('${d['DOCTOR']}', style: mutedStyle.copyWith(fontSize: 13.5)),
      ]),
      AppButton('سنن النوم', icon: Icons.bedtime_rounded, outline: true, onPressed: () => go(context, routeFor('/sleep-sunnah')!)),
      AppButton('اقرأ المقال كاملًا', icon: Icons.menu_book_rounded, outline: true, onPressed: () => _open('${d['ARTICLE']}')),
      Text('النصوص منقولة كما هي من مقال «الرؤى والأحلام» في «المرجع الديني» في غَرْس.', textAlign: TextAlign.center, style: mutedStyle.copyWith(fontSize: 12.5)),
    ]);
  }
}
