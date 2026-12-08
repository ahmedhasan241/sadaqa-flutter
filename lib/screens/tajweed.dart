import 'dart:math' as math;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../data/repo.dart';
import '../routes.dart';
import '../services/store.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../widgets/ui.dart';
import 'mushaf.dart';
import 'prophets.dart' show surahName;

const tajweedColors = [Color(0xFF2E6B5E), Color(0xFF173D35)];

/// The rule a quiz question asks for: the example's own (e.g. «قلقلة كبرى») or its lesson's title.
String tajweedAnswer(Map lesson, Map example) => '${example['answer'] ?? lesson['title']}';

/// One «ما الحكم؟» question: an example, its right answer and four choices.
class TajweedQuestion {
  final Map lesson, example;
  final String answer;
  final List<String> options;
  const TajweedQuestion(this.lesson, this.example, this.answer, this.options);
}

/// [n] questions from different examples of the lessons that have a rule to name. The three wrong
/// choices come first from the same chapter (so «إخفاء» is weighed against «إقلاب», not against «مد بدل»).
List<TajweedQuestion> tajweedQuestions(List<Map> lessons, math.Random rnd, {int n = 10}) {
  final quizzable = [for (final l in lessons) if (l['quiz'] != false) l];
  final all = <(Map, Map)>[for (final l in quizzable) for (final e in (l['examples'] as List? ?? const []).cast<Map>()) (l, e)]..shuffle(rnd);
  final every = {for (final (l, e) in all) tajweedAnswer(l, e)}.toList();
  return [
    for (final (l, e) in all.take(n))
      () {
        final right = tajweedAnswer(l, e);
        final near = {for (final (l2, e2) in all) if (l2['g'] == l['g']) tajweedAnswer(l2, e2)}..remove(right);
        final far = every.where((a) => a != right && !near.contains(a)).toList()..shuffle(rnd);
        final wrong = (near.toList()..shuffle(rnd)).followedBy(far).take(3).toList();
        return TajweedQuestion(l, e, right, ([right, ...wrong])..shuffle(rnd));
      }(),
  ];
}

/// The ayah with the example's word marked.
Widget markedAyah(String text, String w, {double size = 22}) {
  final at = text.indexOf(w);
  final base = quranStyle.copyWith(fontSize: size);
  if (at < 0) return Text(text, textAlign: TextAlign.center, style: base);
  return Text.rich(
    TextSpan(style: base, children: [
      TextSpan(text: text.substring(0, at)),
      TextSpan(text: w, style: base.copyWith(color: C.gold, backgroundColor: C.goldSoft, fontWeight: FontWeight.w700)),
      TextSpan(text: text.substring(at + w.length)),
    ]),
    textAlign: TextAlign.center,
  );
}

/// The ayat and their Mushaf pages, from the bundled Quran.
class _Quran {
  static Map<String, String>? text;
  static Map<String, int>? page;
  static Future<void> load() async {
    if (text != null) return;
    final q = await Repo.quran();
    final t = <String, String>{}, p = <String, int>{};
    for (final (i, pg) in (q['pages'] as List).indexed) {
      for (final x in pg as List) {
        t['${x[0]}:${x[1]}'] = '${x[2]}';
        p['${x[0]}:${x[1]}'] = i + 1;
      }
    }
    text = t;
    page = p;
  }
}

/// «أحكام التجويد»: short lessons for reading Hafs 'an 'Asim (assets/data/tajweed.json) — each rule
/// with its letters, lines from «تحفة الأطفال» and «الجزرية», and examples marked inside their ayah
/// (opening in the Mushaf); plus «ما الحكم؟» practice. Read ticks: Store `tajweedRead`.
class TajweedScreen extends StatefulWidget {
  const TajweedScreen({super.key});
  @override
  State<TajweedScreen> createState() => _TajweedScreenState();
}

class _TajweedScreenState extends State<TajweedScreen> {
  Map? data;
  String? group;
  Set<String> read = {};
  int best = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final v = await Future.wait([Repo.load('tajweed'), Store.get<List>('tajweedRead', []), Store.get<int>('tajweedBest', 0)]);
    if (!mounted) return;
    setState(() {
      data = v[0] as Map;
      read = {for (final x in v[1] as List) '$x'};
      best = v[2] as int;
    });
  }

  @override
  Widget build(BuildContext context) {
    final d = data;
    if (d == null) return const LoadingPage(title: 'أحكام التجويد');
    final lessons = (d['lessons'] as List).cast<Map>();
    final groups = (d['groups'] as List).cast<Map>();
    final examples = lessons.fold<int>(0, (n, l) => n + (l['examples'] as List? ?? const []).length);
    String gTitle(Object? id) => '${groups.where((g) => g['id'] == id).firstOrNull?['title'] ?? ''}';
    final shown = [for (var i = 0; i < lessons.length; i++) if (group == null || lessons[i]['g'] == group) i];
    return AppPage(title: 'أحكام التجويد', children: [
      HeroBanner(
        kicker: '﴿وَرَتِّلِ ٱلْقُرْءَانَ تَرْتِيلًا﴾ [المزمل: ٤]',
        title: 'أحكام التجويد',
        subtitle: '${d['intro'] ?? ''}',
        icon: Icons.record_voice_over_rounded,
        colors: tajweedColors,
        stats: [(lessons.length, 'درسًا'), (examples, 'مثالًا'), (read.length, 'قرأتها')],
        child: AppButton(
          best > 0 ? 'ما الحكم؟ · أفضل نتيجة ${toAr(best)}/١٠' : 'ما الحكم؟ اختبر نفسك',
          icon: Icons.quiz_rounded,
          color: C.gold,
          onPressed: () async {
            await go(context, TajweedQuizScreen(lessons: lessons));
            _load();
          },
        ),
      ),
      ChipBar<String?>(items: [(null, 'الكل'), for (final g in groups) ('${g['id']}', '${g['title']}')], value: group, onChanged: (v) => setState(() => group = v)),
      for (final i in shown)
        AppCard(
          padding: const EdgeInsets.all(S.md),
          onTap: () async {
            await go(context, TajweedLessonScreen(lessons: lessons, index: i, groupTitle: gTitle));
            _load();
          },
          child: Row(children: [
            Container(
              width: 44,
              height: 44,
              alignment: Alignment.center,
              decoration: BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(colors: read.contains(lessons[i]['id']) ? G.primary : tajweedColors)),
              child: read.contains(lessons[i]['id'])
                  ? const Icon(Icons.check_rounded, color: Colors.white)
                  : Text(toAr(i + 1), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16)),
            ),
            const SizedBox(width: S.md),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${lessons[i]['title']}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                Text(
                  [gTitle(lessons[i]['g']), if (lessons[i]['letters'] != null) 'حروفه: ${lessons[i]['letters']}'].join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: C.gold, fontWeight: FontWeight.w700, fontSize: 12.5),
                ),
                Text('${lessons[i]['body']}', maxLines: 2, overflow: TextOverflow.ellipsis, style: mutedStyle),
              ]),
            ),
            Icon(Icons.chevron_right_rounded, color: C.muted),
          ]),
        ),
      Text('المصادر: ${d['sources'] ?? ''}', textAlign: TextAlign.center, style: mutedStyle.copyWith(fontSize: 11.5)),
    ]);
  }
}

/// One lesson, with «السابق / التالي».
class TajweedLessonScreen extends StatefulWidget {
  final List<Map> lessons;
  final int index;
  final String Function(Object?) groupTitle;
  const TajweedLessonScreen({super.key, required this.lessons, required this.index, required this.groupTitle});
  @override
  State<TajweedLessonScreen> createState() => _TajweedLessonScreenState();
}

class _TajweedLessonScreenState extends State<TajweedLessonScreen> {
  late int i = widget.index;
  final scroll = ScrollController();
  bool ready = _Quran.text != null;

  @override
  void initState() {
    super.initState();
    _markRead();
    if (!ready) _Quran.load().then((_) => mounted ? setState(() => ready = true) : null);
  }

  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  Future<void> _markRead() async {
    final read = {for (final x in await Store.get<List>('tajweedRead', [])) '$x'}..add('${widget.lessons[i]['id']}');
    await Store.set('tajweedRead', read.toList());
  }

  void _goTo(int n) {
    setState(() => i = n);
    _markRead();
    scroll.jumpTo(0);
  }

  Widget _example(Map e) {
    final key = '${e['s']}:${e['a']}';
    final text = _Quran.text?[key];
    final page = _Quran.page?[key];
    return Container(
      padding: const EdgeInsets.fromLTRB(S.md, S.md, S.md, S.xs),
      decoration: BoxDecoration(color: C.paper, borderRadius: BorderRadius.circular(R.lg), border: Border.all(color: C.border)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('﴿${e['w']}﴾', textAlign: TextAlign.center, style: quranStyle.copyWith(fontSize: 26, color: C.gold)),
        if (text != null) markedAyah(text, '${e['w']}', size: 19),
        if ('${e['note'] ?? ''}'.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Padding(padding: const EdgeInsets.only(top: 3), child: Icon(Icons.lightbulb_rounded, size: 16, color: C.gold)),
              const SizedBox(width: 6),
              Expanded(child: Text('${e['note']}', style: const TextStyle(fontSize: 14, height: 1.7, fontWeight: FontWeight.w600))),
            ]),
          ),
        Row(children: [
          Expanded(child: Text('[${surahName(e['s'])}: ${toAr(e['a'])}]', style: mutedStyle.copyWith(fontSize: 12))),
          if (page != null)
            TextButton.icon(
              onPressed: () => go(context, MushafScreen(page: page)),
              icon: const Icon(Icons.menu_book_rounded, size: 17),
              label: Text('في المصحف · ص ${toAr(page)}'),
            ),
        ]),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = widget.lessons[i];
    final matn = ((l['matn'] as List?) ?? const []).cast<List>();
    final examples = ((l['examples'] as List?) ?? const []).cast<Map>();
    final ayah = l['ayah'] as Map?;
    final hadith = l['hadith'] as Map?;
    Widget head(String t, IconData icon) => Padding(
          padding: const EdgeInsets.only(top: S.sm),
          child: Row(children: [Icon(icon, color: C.gold, size: 20), const SizedBox(width: S.sm), Text(t, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17))]),
        );
    final children = <Widget>[
      HeroBanner(
        kicker: '${widget.groupTitle(l['g'])} · الدرس ${toAr(i + 1)} من ${toAr(widget.lessons.length)}',
        title: '${l['title']}',
        subtitle: l['letters'] == null ? '' : 'حروفه: ${l['letters']}',
        icon: Icons.record_voice_over_rounded,
        colors: tajweedColors,
      ),
      AppCard(padding: const EdgeInsets.all(S.lg), child: Text('${l['body']}', style: bodyStyle.copyWith(fontSize: 15.5, height: 1.95))),
      if (ayah != null)
        Container(
          padding: const EdgeInsets.all(S.md),
          decoration: BoxDecoration(color: C.paper, borderRadius: BorderRadius.circular(R.lg), border: Border.all(color: C.border)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('﴿${ayah['w']}﴾', textAlign: TextAlign.center, style: quranStyle.copyWith(fontSize: 24)),
            Text('[${surahName(ayah['s'])}: ${toAr(ayah['a'])}]', textAlign: TextAlign.center, style: mutedStyle.copyWith(fontSize: 12)),
          ]),
        ),
      if (hadith != null)
        AppCard(
          padding: const EdgeInsets.all(S.md),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('${hadith['text']}', style: serifStyle.copyWith(fontSize: 18.5)),
            Text('${hadith['source']}', style: mutedStyle.copyWith(fontSize: 12)),
          ]),
        ),
      if (matn.isNotEmpty) head('من ${l['matnSrc'] ?? 'المتون'}', Icons.format_quote_rounded),
      if (matn.isNotEmpty)
        AppCard(
          padding: const EdgeInsets.symmetric(horizontal: S.md, vertical: S.md),
          color: C.goldSoft,
          child: Column(children: [
            for (final b in matn)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(children: [
                  Text('${b[0]}', textAlign: TextAlign.center, style: serifStyle.copyWith(fontSize: 18.5, height: 1.7)),
                  Text('${b[1]}', textAlign: TextAlign.center, style: serifStyle.copyWith(fontSize: 18.5, height: 1.7)),
                ]),
              ),
          ]),
        ),
      if (examples.isNotEmpty) head('أمثلة من المصحف', Icons.menu_book_rounded),
      for (final e in examples) _example(e),
      Row(children: [
        if (i > 0) Expanded(child: AppButton('السابق', outline: true, onPressed: () => _goTo(i - 1))) else const Spacer(),
        const SizedBox(width: S.sm),
        if (i < widget.lessons.length - 1) Expanded(child: AppButton('التالي: ${widget.lessons[i + 1]['title']}', onPressed: () => _goTo(i + 1))) else const Spacer(),
      ]),
      Text('التجويد يُتلقّى بالمشافهة؛ اعرض قراءتك على قارئ متقن.', textAlign: TextAlign.center, style: mutedStyle.copyWith(fontSize: 11.5)),
    ];
    return Scaffold(
      appBar: AppBar(title: Text('${l['title']}')),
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

/// «ما الحكم؟»: ten examples from the Mushaf, each with four rules to choose from.
class TajweedQuizScreen extends StatefulWidget {
  final List<Map> lessons;
  const TajweedQuizScreen({super.key, required this.lessons});
  @override
  State<TajweedQuizScreen> createState() => _TajweedQuizScreenState();
}

class _TajweedQuizScreenState extends State<TajweedQuizScreen> {
  late List<TajweedQuestion> qs;
  int at = 0, score = 0;
  String? picked;
  bool ready = _Quran.text != null;

  @override
  void initState() {
    super.initState();
    _start();
    if (!ready) _Quran.load().then((_) => mounted ? setState(() => ready = true) : null);
  }

  void _start() {
    qs = tajweedQuestions(widget.lessons, math.Random());
    at = 0;
    score = 0;
    picked = null;
  }

  Future<void> _pick(String a) async {
    if (picked != null) return;
    final right = a == qs[at].answer;
    right ? HapticFeedback.lightImpact() : HapticFeedback.mediumImpact();
    setState(() {
      picked = a;
      if (right) score++;
    });
    if (at == qs.length - 1 && score > await Store.get<int>('tajweedBest', 0)) await Store.set('tajweedBest', score);
  }

  @override
  Widget build(BuildContext context) {
    final done = at >= qs.length;
    return Scaffold(
      appBar: AppBar(title: const Text('ما الحكم؟')),
      body: ListView(padding: const EdgeInsets.fromLTRB(S.lg, S.sm, S.lg, 48), children: [
        if (done) ...[
          HeroBanner(
            kicker: 'النتيجة',
            title: '${toAr(score)} من ${toAr(qs.length)}',
            subtitle: score >= 8 ? 'ما شاء الله، أحسنت! ثبّت ما تعلمت بالتلاوة على متقن.' : 'راجع الدروس ثم أعد المحاولة، فالتكرار طريق الإتقان.',
            icon: Icons.emoji_events_rounded,
            colors: tajweedColors,
          ),
          const SizedBox(height: S.md),
          AppButton('اختبار جديد', icon: Icons.refresh_rounded, onPressed: () => setState(_start)),
        ] else
          ..._question(qs[at]),
      ]),
    );
  }

  List<Widget> _question(TajweedQuestion q) {
    final e = q.example;
    final text = _Quran.text?['${e['s']}:${e['a']}'];
    return [
      Row(children: [
        Text('السؤال ${toAr(at + 1)} من ${toAr(qs.length)}', style: mutedStyle),
        const Spacer(),
        Text('صحيح: ${toAr(score)}', style: TextStyle(color: C.primary, fontWeight: FontWeight.w800)),
      ]),
      const SizedBox(height: S.sm),
      LinearProgressIndicator(value: (at + (picked == null ? 0 : 1)) / qs.length, minHeight: 6, borderRadius: BorderRadius.circular(9)),
      const SizedBox(height: S.md),
      Container(
        padding: const EdgeInsets.all(S.md),
        decoration: BoxDecoration(color: C.paper, borderRadius: BorderRadius.circular(R.lg), border: Border.all(color: C.border)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('ما حكم الموضع المُعلَّم؟', textAlign: TextAlign.center, style: TextStyle(color: C.muted, fontWeight: FontWeight.w700)),
          const SizedBox(height: S.sm),
          Text('﴿${e['w']}﴾', textAlign: TextAlign.center, style: quranStyle.copyWith(fontSize: 30, color: C.gold)),
          if (text != null) markedAyah(text, '${e['w']}', size: 19),
          Text('[${surahName(e['s'])}: ${toAr(e['a'])}]', textAlign: TextAlign.center, style: mutedStyle.copyWith(fontSize: 12)),
        ]),
      ),
      const SizedBox(height: S.md),
      for (final o in q.options)
        Padding(
          padding: const EdgeInsets.only(bottom: S.sm),
          child: AppCard(
            onTap: picked == null ? () => _pick(o) : null,
            color: picked == null
                ? null
                : o == q.answer
                    ? C.primarySoft
                    : o == picked
                        ? C.roseSoft
                        : null,
            padding: const EdgeInsets.symmetric(horizontal: S.md, vertical: S.md),
            child: Row(children: [
              Expanded(child: Text(o, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5))),
              if (picked != null && o == q.answer) Icon(Icons.check_circle_rounded, color: C.primary),
              if (picked == o && o != q.answer) Icon(Icons.cancel_rounded, color: C.danger),
            ]),
          ),
        ),
      if (picked != null) ...[
        AppCard(
          color: C.goldSoft,
          padding: const EdgeInsets.all(S.md),
          child: Text(
            '${picked == q.answer ? 'أحسنت! ' : 'الصواب: ${q.answer}. '}${e['note'] ?? ''}',
            style: const TextStyle(fontSize: 14.5, height: 1.7, fontWeight: FontWeight.w600),
          ),
        ),
        const SizedBox(height: S.md),
        AppButton(at == qs.length - 1 ? 'النتيجة' : 'السؤال التالي', icon: Icons.arrow_back_rounded, iconEnd: true, onPressed: () => setState(() {
              at++;
              picked = null;
            })),
      ],
    ];
  }
}
