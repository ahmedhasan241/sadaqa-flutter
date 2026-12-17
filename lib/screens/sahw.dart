import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../data/repo.dart';
import '../routes.dart' show go;
import '../theme.dart';
import '../widgets/ui.dart';
import 'learn.dart' show TopicScreen;

// v1.62.3 «سجود السهو»: «ماذا حدث في صلاتك؟». Pick what happened (added, left something out, gave the salam
// early, doubted the count, or praying behind an imam) and see what to do, then how the two prostrations are
// made and whether they come before or after the salam in each school. Every ruling is copied word for word from
// the article «سجود السهو: متى وكيف» in «المرجع الديني» (sahw.json, built from learn.json; a test checks it).

/// What can happen, in the order shown, with the question as the person would put it.
const sahwCases = [
  ('extra', 'زدت ركوعًا أو سجودًا أو ركعة'),
  ('missed', 'نسيت التشهد الأول أو تركت شيئًا'),
  ('salam', 'سلّمت قبل أن أتمّ الصلاة'),
  ('doubt', 'شككت كم ركعة صليت'),
  ('follower', 'سهوت وأنا خلف الإمام'),
];

/// The rulings for a case, in order.
List<String> sahwAnswer(Map data, String id) => [for (final t in ((data['CASES'] as Map)[id] as List? ?? const [])) '$t'];

class SahwScreen extends StatefulWidget {
  const SahwScreen({super.key});
  @override
  State<SahwScreen> createState() => _SahwScreenState();
}

class _SahwScreenState extends State<SahwScreen> {
  Map? data;
  String? picked;

  @override
  void initState() {
    super.initState();
    Repo.load('sahw').then((d) {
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

  Widget _quote(Map x) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('«${x['text']}»', textAlign: TextAlign.center, style: serifStyle.copyWith(fontSize: 17.5, height: 1.9)),
        const SizedBox(height: 4),
        Text('${x['src']}', textAlign: TextAlign.center, style: mutedStyle.copyWith(fontSize: 12)),
      ]);

  Widget _bullet(String t) => Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(padding: const EdgeInsets.only(top: 9), child: Container(width: 6, height: 6, decoration: BoxDecoration(color: C.primary, shape: BoxShape.circle))),
          const SizedBox(width: S.sm),
          Expanded(child: Text(t, style: _body)),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final d = data;
    if (d == null) return const LoadingPage(title: 'سجود السهو');
    final answer = picked == null ? const <String>[] : sahwAnswer(d, picked!);
    final label = picked == null ? '' : sahwCases.firstWhere((c) => c.$1 == picked).$2;
    return AppPage(title: 'سجود السهو', children: [
      HeroBanner(
        colors: G.dusk,
        icon: Icons.replay_rounded,
        kicker: 'سجدتان تجبران الخلل',
        title: 'سهوت في صلاتك؟',
        subtitle: 'اختر ما حدث، لترى ما تفعله',
      ),
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('ماذا حدث في صلاتك؟', style: _title),
          const SizedBox(height: S.xs),
          for (final (id, q) in sahwCases)
            Padding(
              padding: const EdgeInsets.only(top: S.xs),
              child: Material(
                color: picked == id ? C.primarySoft : C.paper,
                borderRadius: BorderRadius.circular(R.md),
                child: InkWell(
                  borderRadius: BorderRadius.circular(R.md),
                  onTap: () {
                    HapticFeedback.selectionClick();
                    setState(() => picked = picked == id ? null : id);
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: S.sm + 2, vertical: 12),
                    decoration: BoxDecoration(borderRadius: BorderRadius.circular(R.md), border: Border.all(color: picked == id ? C.primary : C.hairline)),
                    child: Row(children: [
                      Icon(picked == id ? Icons.radio_button_checked_rounded : Icons.radio_button_unchecked_rounded, color: picked == id ? C.primary : C.muted, size: 20),
                      const SizedBox(width: S.sm),
                      Expanded(child: Text(q, style: TextStyle(fontSize: 15, color: C.text, fontWeight: picked == id ? FontWeight.w800 : FontWeight.w600))),
                    ]),
                  ),
                ),
              ),
            ),
        ]),
      ),
      if (picked != null)
        AppCard(
          child: AnimatedSize(
            duration: const Duration(milliseconds: 220),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(label, style: TextStyle(fontWeight: FontWeight.w900, fontSize: 17, color: C.primary)),
              if (picked == 'doubt') ...[const SizedBox(height: S.sm), _quote(d['DOUBT_HADITH'] as Map), const SizedBox(height: S.xs)],
              for (final t in answer) _bullet(t),
            ]),
          ),
        ),
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('كيف أسجد؟', style: _title),
          const SizedBox(height: 4),
          Text('${d['HOW']}', style: _body),
          Divider(height: S.lg, color: C.hairline),
          Text('قبل السلام أم بعده؟', style: _title),
          const SizedBox(height: 4),
          Text('${d['PLACE']}', style: _body),
        ]),
      ),
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _quote(d['HADITH'] as Map),
          Divider(height: S.lg, color: C.hairline),
          Text('${d['INTRO']}', style: _body),
          const SizedBox(height: S.sm),
          AppButton('اقرأ المقال كاملًا', icon: Icons.menu_book_rounded, outline: true, onPressed: () => _open('${d['ARTICLE']}')),
        ]),
      ),
      Text('الأحكام منقولة كما هي من «المرجع الديني» في غَرْس.', textAlign: TextAlign.center, style: mutedStyle.copyWith(fontSize: 12.5)),
    ]);
  }
}
