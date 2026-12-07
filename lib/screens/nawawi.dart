import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../data/repo.dart';
import '../routes.dart';
import '../services/store.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../widgets/share_card.dart';
import '../widgets/ui.dart';

/// One of the hadith collections shown with words, explanation, lessons and a memorisation tick.
class HadithSet {
  final String file, store, title, heroTitle, kicker, footer;
  final List<Color> colors;
  final IconData icon;
  const HadithSet({required this.file, required this.store, required this.title, required this.heroTitle, required this.kicker, required this.footer, required this.colors, required this.icon});
}

const nawawiSet = HadithSet(
  file: 'nawawi_sharh',
  store: 'nawawiHifz',
  title: 'الأربعون النووية',
  heroTitle: 'الأربعون النووية مع شرح ميسّر',
  kicker: 'للإمام النووي رحمه الله',
  footer: 'الشرح ملخّص بتصرّف من شروح أهل العلم: ابن دقيق العيد، وابن رجب في «جامع العلوم والحكم»، وابن عثيمين.',
  colors: [Color(0xFF7A4E9C), Color(0xFF4A2C66)],
  icon: Icons.menu_book_rounded,
);

const qudsiSet = HadithSet(
  file: 'qudsi',
  store: 'qudsiHifz',
  title: 'الأحاديث القدسية',
  heroTitle: 'الأحاديث القدسية مع شرح ميسّر',
  kicker: 'يقول الله تعالى',
  footer: 'الحديث القدسي: معناه من الله تعالى ولفظه من النبي ﷺ. الشرح ملخّص بتصرّف من شروح ابن حجر والنووي وابن رجب وابن عثيمين.',
  colors: [Color(0xFF2E6B8A), Color(0xFF173F55)],
  icon: Icons.auto_awesome_rounded,
);

/// «الأربعون النووية مع شرح ميسّر»: the 42 hadith, each with difficult words, a short explanation and
/// lessons (assets/data/nawawi_sharh.json); the user ticks the ones memorised (Store `nawawiHifz`).
class NawawiScreen extends StatefulWidget {
  /// Shows «الأحاديث القدسية» (assets/data/qudsi.json, Store `qudsiHifz`) instead.
  final bool qudsi;
  const NawawiScreen({super.key, this.qudsi = false});
  @override
  State<NawawiScreen> createState() => _NawawiScreenState();
}

class _NawawiScreenState extends State<NawawiScreen> {
  HadithSet get set => widget.qudsi ? qudsiSet : nawawiSet;
  Map? data;
  Set<int> hifz = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final List v;
    try {
      v = await Future.wait([Repo.load(set.file), Store.get<List>(set.store, [])]);
    } catch (_) {
      if (mounted) setState(() => data = {'intro': 'تعذّر تحميل الأحاديث، أعد فتح التطبيق.', 'hadith': []});
      return;
    }
    if (!mounted) return;
    setState(() {
      data = v[0] as Map;
      hifz = {for (final x in v[1] as List) (x as num).toInt()};
    });
  }

  @override
  Widget build(BuildContext context) {
    final d = data;
    if (d == null) return LoadingPage(title: set.title);
    final list = ((d['hadith'] as List?) ?? const []).cast<Map>();
    return AppPage(title: set.title, children: [
      HeroBanner(
        kicker: set.kicker,
        title: set.heroTitle,
        subtitle: (d['intro'] ?? '').toString(),
        icon: set.icon,
        colors: set.colors,
        stats: [(list.length, 'حديثًا'), (hifz.length, 'حفظتها')],
        child: ClipRRect(
          borderRadius: BorderRadius.circular(99),
          child: LinearProgressIndicator(value: list.isEmpty ? 0 : hifz.length / list.length, minHeight: 6, backgroundColor: Colors.white24, color: C.goldOnDark),
        ),
      ),
      for (var i = 0; i < list.length; i++)
        AppCard(
          padding: const EdgeInsets.all(S.md),
          onTap: () async {
            await go(context, NawawiHadithScreen(all: list, index: i, set: set));
            _load();
          },
          child: Row(children: [
            Container(
              width: 42,
              height: 42,
              alignment: Alignment.center,
              decoration: BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(colors: hifz.contains(list[i]['n']) ? G.primary : set.colors)),
              child: hifz.contains(list[i]['n'])
                  ? const Icon(Icons.check_rounded, color: Colors.white)
                  : Text(toAr(list[i]['n'] ?? i + 1), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 15)),
            ),
            const SizedBox(width: S.md),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${list[i]['title'] ?? ''}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5)),
                Text(plain('${list[i]['text'] ?? ''}'), maxLines: 1, overflow: TextOverflow.ellipsis, style: mutedStyle),
              ]),
            ),
            Icon(Icons.chevron_right_rounded, color: C.muted),
          ]),
        ),
    ]);
  }
}

/// One hadith: text, narrator and source, difficult words, explanation, lessons; «حفظته» tick,
/// copy / share as image, previous / next.
class NawawiHadithScreen extends StatefulWidget {
  final List<Map> all;
  final int index;
  final HadithSet set;
  const NawawiHadithScreen({super.key, required this.all, required this.index, this.set = nawawiSet});
  @override
  State<NawawiHadithScreen> createState() => _NawawiHadithScreenState();
}

class _NawawiHadithScreenState extends State<NawawiHadithScreen> {
  late int i = widget.index;
  Set<int> hifz = {};
  bool recite = false; // «سمّع لنفسك»: hide the text after its opening words until revealed
  final scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    Store.get<List>(widget.set.store, []).then((v) => mounted ? setState(() => hifz = {for (final x in v) (x as num).toInt()}) : null);
  }

  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  void _toggle(int n) {
    HapticFeedback.mediumImpact();
    setState(() => hifz.contains(n) ? hifz.remove(n) : hifz.add(n));
    Store.set(widget.set.store, hifz.toList()..sort());
  }

  void _goTo(int k) {
    setState(() => (i = k, recite = false));
    scroll.jumpTo(0);
  }

  @override
  Widget build(BuildContext context) {
    final h = widget.all[i];
    final n = (h['n'] as num?)?.toInt() ?? i + 1;
    final words = ((h['words'] as List?) ?? const []).cast<Map>();
    final lessons = ((h['lessons'] as List?) ?? const []).map((e) => '$e').toList();
    final done = hifz.contains(n);
    Widget head(String t, IconData icon) => Row(children: [Icon(icon, color: C.gold, size: 20), const SizedBox(width: S.sm), Text(t, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17))]);
    final children = <Widget>[
      HeroBanner(kicker: 'الحديث ${toAr(n)} من ${toAr(widget.all.length)}', title: '${h['title'] ?? ''}', icon: widget.set.icon, colors: widget.set.colors),
      AppCard(
        padding: const EdgeInsets.fromLTRB(S.lg, S.md, S.lg, S.xs),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if ((h['narrator'] ?? '').toString().isNotEmpty) Text('${h['narrator']}', style: TextStyle(color: C.primary, fontWeight: FontWeight.w700, fontSize: 13.5)),
          const SizedBox(height: 4),
          if (recite) ...[
            Text('${'${h['text'] ?? ''}'.split(' ').take(4).join(' ')} …', style: serifStyle.copyWith(fontSize: 21)),
            Container(
              margin: const EdgeInsets.symmetric(vertical: S.sm),
              padding: const EdgeInsets.all(S.md),
              decoration: BoxDecoration(color: C.goldSoft, borderRadius: BorderRadius.circular(R.md)),
              child: Column(children: [
                const Text('أكمل الحديث من حفظك، ثم اكشفه لتتأكد', textAlign: TextAlign.center, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
                const SizedBox(height: 6),
                FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: C.goldFill, visualDensity: VisualDensity.compact),
                  onPressed: () => setState(() => recite = false),
                  icon: const Icon(Icons.visibility_rounded, size: 18),
                  label: const Text('اكشف النص'),
                ),
              ]),
            ),
          ] else
            Text('${h['text'] ?? ''}', style: serifStyle.copyWith(fontSize: 21)),
          if ((h['source'] ?? '').toString().isNotEmpty) Text('${h['source']}', style: mutedStyle.copyWith(fontSize: 12)),
          Row(children: [
            Expanded(
              child: TextButton.icon(
                style: TextButton.styleFrom(foregroundColor: done ? C.primary : C.gold),
                onPressed: () => _toggle(n),
                icon: Icon(done ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded),
                label: Text(done ? 'حفظته — بارك الله فيك' : 'علّمه محفوظًا'),
              ),
            ),
            IconButton(
              tooltip: 'سمّع لنفسك',
              onPressed: () => setState(() => recite = !recite),
              icon: Icon(recite ? Icons.visibility_rounded : Icons.visibility_off_rounded, size: 20, color: recite ? C.gold : C.muted),
            ),
            IconButton(
              tooltip: 'نسخ',
              onPressed: () {
                Clipboard.setData(ClipboardData(text: '${h['narrator'] ?? ''}\n${h['text'] ?? ''}\n${h['source'] ?? ''}'));
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم النسخ')));
              },
              icon: Icon(Icons.copy_rounded, size: 20, color: C.muted),
            ),
            ShareCardButton(ShareContent(label: '${widget.set.title} — الحديث ${toAr(n)}', text: '${h['text'] ?? ''}', source: '${h['source'] ?? ''}')),
          ]),
        ]),
      ),
      if (words.isNotEmpty) ...[
        head('معاني الكلمات', Icons.translate_rounded),
        AppCard(
          padding: const EdgeInsets.all(S.md),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (final w in words)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Text.rich(TextSpan(style: const TextStyle(fontSize: 14.5, height: 1.7), children: [
                  TextSpan(text: '${w['w'] ?? ''}: ', style: TextStyle(fontWeight: FontWeight.w800, color: C.primary)),
                  TextSpan(text: '${w['m'] ?? ''}'),
                ])),
              ),
          ]),
        ),
      ],
      if ((h['sharh'] ?? '').toString().isNotEmpty) ...[
        head('الشرح', Icons.lightbulb_rounded),
        AppCard(padding: const EdgeInsets.all(S.lg), child: Text('${h['sharh']}', style: bodyStyle.copyWith(height: 1.95))),
      ],
      if (lessons.isNotEmpty) ...[
        head('من فوائد الحديث', Icons.star_rounded),
        AppCard(
          padding: const EdgeInsets.all(S.md),
          color: C.goldSoft,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (final (k, l) in lessons.indexed)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Container(
                    width: 22,
                    height: 22,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: C.goldFill, shape: BoxShape.circle),
                    child: Text(toAr(k + 1), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 12)),
                  ),
                  const SizedBox(width: S.sm),
                  Expanded(child: Text(l, style: const TextStyle(fontSize: 14.5, height: 1.75))),
                ]),
              ),
          ]),
        ),
      ],
      Row(children: [
        if (i > 0) Expanded(child: AppButton('السابق', outline: true, icon: Icons.arrow_back_rounded, onPressed: () => _goTo(i - 1))) else const Spacer(),
        const SizedBox(width: S.sm),
        if (i < widget.all.length - 1) Expanded(child: AppButton('التالي', icon: Icons.arrow_forward_rounded, iconEnd: true, onPressed: () => _goTo(i + 1))) else const Spacer(),
      ]),
      Text(widget.set.footer, textAlign: TextAlign.center, style: mutedStyle.copyWith(fontSize: 11.5)),
    ];
    return Scaffold(
      appBar: AppBar(title: Text('الحديث ${toAr(n)}')),
      body: ListView.separated(
        controller: scroll,
        padding: const EdgeInsets.fromLTRB(S.lg, S.sm, S.lg, 48),
        itemCount: children.length,
        separatorBuilder: (_, _) => const SizedBox(height: S.md),
        itemBuilder: (_, k) => children[k],
      ),
    );
  }
}
