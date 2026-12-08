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

const mutashColors = [Color(0xFF35577A), Color(0xFF1B2F44)];

/// A word as it is compared: without tashkeel, pause marks or tatweel, with the alef, hamza-seat, ya and
/// ta-marbuta forms unified (the same key the groups in assets/data/mutashabihat.json were found with).
String mutashKey(String w) => w
    .replaceAll(RegExp('[ؐ-ًؚ-ٰٟۖ-ۭـ࣓-ࣿ]'), '')
    .replaceAll(RegExp('[ٱأإآ]'), 'ا')
    .replaceAll('ى', 'ي')
    .replaceAll('ة', 'ه')
    .replaceAll('ؤ', 'و')
    .replaceAll('ئ', 'ي')
    .replaceAll(RegExp('[^ء-ي]'), '');

/// The words [a] and [b] share in order (their longest common run): pairs of word indexes in
/// `a.split(' ')` and `b.split(' ')`. Pause marks are not words.
List<(int, int)> _common(List<String> ta, List<String> tb) {
  final ia = [for (var i = 0; i < ta.length; i++) if (mutashKey(ta[i]).isNotEmpty) i];
  final ib = [for (var j = 0; j < tb.length; j++) if (mutashKey(tb[j]).isNotEmpty) j];
  final ka = [for (final i in ia) mutashKey(ta[i])], kb = [for (final j in ib) mutashKey(tb[j])];
  final n = ka.length, m = kb.length;
  final dp = List.generate(n + 1, (_) => List.filled(m + 1, 0));
  for (var i = n - 1; i >= 0; i--) {
    for (var j = m - 1; j >= 0; j--) {
      dp[i][j] = ka[i] == kb[j] ? dp[i + 1][j + 1] + 1 : math.max(dp[i + 1][j], dp[i][j + 1]);
    }
  }
  final out = <(int, int)>[];
  var i = 0, j = 0;
  while (i < n && j < m) {
    if (ka[i] == kb[j]) {
      out.add((ia[i], ib[j]));
      i++;
      j++;
    } else if (dp[i + 1][j] >= dp[i][j + 1]) {
      i++;
    } else {
      j++;
    }
  }
  return out;
}

/// For each word of [a]: true when it is not among the words it shares with [b] — the word to watch.
List<bool> mutashMarks(String a, String b) {
  final ta = a.split(' '), tb = b.split(' ');
  final same = {for (final (i, _) in _common(ta, tb)) i};
  return [for (var i = 0; i < ta.length; i++) mutashKey(ta[i]).isNotEmpty && !same.contains(i)];
}

/// How many words [a] and [b] share in order.
int mutashShared(String a, String b) => _common(a.split(' '), b.split(' ')).length;

/// Words of [a] that [b] has another word in place of: (index in `a.split(' ')`, a's word, b's word).
List<(int, String, String)> mutashSwaps(String a, String b) {
  final ta = a.split(' '), tb = b.split(' ');
  final anchors = [(-1, -1), ..._common(ta, tb), (ta.length, tb.length)];
  final out = <(int, String, String)>[];
  for (var k = 0; k + 1 < anchors.length; k++) {
    final ga = [for (var i = anchors[k].$1 + 1; i < anchors[k + 1].$1; i++) if (mutashKey(ta[i]).isNotEmpty) i];
    final gb = [for (var j = anchors[k].$2 + 1; j < anchors[k + 1].$2; j++) if (mutashKey(tb[j]).isNotEmpty) j];
    if (ga.length == 1 && gb.length == 1) out.add((ga.first, ta[ga.first], tb[gb.first]));
  }
  return out;
}

/// A group member: surah, ayah, and the ayat of the same surah that repeat it word for word.
typedef MutashAyah = ({int s, int a, List<int> again});

List<List<MutashAyah>> mutashGroups(Map data) => [
      for (final g in data['groups'] as List)
        [
          for (final x in g as List)
            (s: (x as List)[0] as int, a: x[1] as int, again: x.length > 2 ? (x[2] as List).cast<int>() : const <int>[]),
        ],
    ];

/// «أين الفرق؟»: an ayah with one word hidden, and the words its look-alikes have in that place.
class MutashQuestion {
  final MutashAyah ayah;
  final int blank;
  final String answer;
  final List<String> options;
  /// Where each other choice comes from: word → «[الأعراف: ١٤١]».
  final Map<String, String> from;
  const MutashQuestion(this.ayah, this.blank, this.answer, this.options, this.from);
}

/// [n] questions on different ayat. The choices are the word itself and the words that stand in its place
/// in the other ayat of its group.
List<MutashQuestion> mutashQuestions(List<List<MutashAyah>> groups, Map<String, String> text, math.Random rnd, {int n = 10}) {
  final cands = <MutashQuestion>[];
  for (final g in groups) {
    for (final x in g) {
      final tx = text['${x.s}:${x.a}'];
      if (tx == null) continue;
      final byIndex = <int, Map<String, String>>{};
      for (final y in g) {
        if (identical(x, y)) continue;
        final ty = text['${y.s}:${y.a}'];
        if (ty == null) continue;
        for (final (i, _, other) in mutashSwaps(tx, ty)) {
          (byIndex[i] ??= {})[other] = '[${surahName(y.s)}: ${toAr(y.a)}]';
        }
      }
      for (final e in byIndex.entries) {
        final answer = tx.split(' ')[e.key];
        final others = {for (final o in e.value.entries) if (mutashKey(o.key) != mutashKey(answer)) mutashKey(o.key): o};
        if (others.isEmpty) continue;
        final options = [answer, ...others.values.take(3).map((o) => o.key)]..shuffle(rnd);
        cands.add(MutashQuestion(x, e.key, answer, options, {for (final o in others.values) o.key: o.value}));
      }
    }
  }
  cands.shuffle(rnd);
  final seen = <String>{};
  return [for (final q in cands) if (seen.add('${q.ayah.s}:${q.ayah.a}')) q].take(n).toList();
}

/// The ayat, their Mushaf pages and juz, from the bundled Quran.
class _Quran {
  static Map<String, String>? text;
  static Map<String, int>? page;
  static List<(int, int, int)> juz = const [];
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
    juz = [for (final j in q['juz'] as List) ((j as Map)['n'] as int, j['s'] as int, j['a'] as int)];
    text = t;
    page = p;
  }

  static int juzOf(int s, int a) {
    var n = 1;
    for (final (j, js, ja) in juz) {
      if (s > js || (s == js && a >= ja)) n = j;
    }
    return n;
  }
}

const _groupsN = Noun('مجموعة واحدة', 'مجموعتان', 'مجموعات', 'مجموعة');

/// «المتشابهات اللفظية»: ayat whose wording is nearly the same, which a hafiz mixes up — found from the Mushaf
/// text (assets/data/mutashabihat.json). In each group the words that differ are marked, every ayah opens in
/// the Mushaf, and «أين الفرق؟» asks for the hidden word. Reviewed groups: Store `mutashDone`.
class MutashabihatScreen extends StatefulWidget {
  const MutashabihatScreen({super.key});
  @override
  State<MutashabihatScreen> createState() => _MutashabihatScreenState();
}

class _MutashabihatScreenState extends State<MutashabihatScreen> {
  List<List<MutashAyah>>? groups;
  Set<String> done = {};
  int? juz;
  bool left = false;
  int best = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final v = await Future.wait([Repo.load('mutashabihat'), Store.get<List>('mutashDone', []), Store.get<int>('mutashBest', 0), _Quran.load()]);
    if (!mounted) return;
    setState(() {
      groups = mutashGroups(v[0] as Map);
      done = {for (final x in v[1] as List) '$x'};
      best = v[2] as int;
    });
  }

  String _id(List<MutashAyah> g) => '${g.first.s}:${g.first.a}';

  Future<void> _toggle(List<MutashAyah> g) async {
    HapticFeedback.selectionClick();
    final id = _id(g);
    setState(() => done.contains(id) ? done.remove(id) : done.add(id));
    await Store.set('mutashDone', done.toList());
  }

  @override
  Widget build(BuildContext context) {
    final all = groups;
    if (all == null) return const LoadingPage(title: 'المتشابهات اللفظية');
    final perJuz = <int, int>{};
    for (final g in all) {
      for (final j in {for (final x in g) _Quran.juzOf(x.s, x.a)}) {
        perJuz[j] = (perJuz[j] ?? 0) + 1;
      }
    }
    final shown = [
      for (final g in all)
        if ((juz == null || g.any((x) => _Quran.juzOf(x.s, x.a) == juz)) && (!left || !done.contains(_id(g)))) g,
    ];
    final ayat = all.fold<int>(0, (n, g) => n + g.fold<int>(0, (m, x) => m + 1 + x.again.length));
    return AppPage(title: 'المتشابهات اللفظية', children: [
      HeroBanner(
        kicker: '«تعاهدوا القرآن، فوالذي نفسي بيده لهو أشد تفصّيًا من الإبل في عُقُلها» · رواه البخاري (٥٠٣٣)',
        title: 'المتشابهات اللفظية',
        subtitle: 'آيات تتقارب ألفاظها فيخلط بينها الحافظ. في كل مجموعة تُعلَّم الكلمات التي تختلف، وتفتح كل آية في المصحف. استخرجناها من نص المصحف بمقارنة كلماته آيةً آية.',
        icon: Icons.compare_arrows_rounded,
        colors: mutashColors,
        stats: [(all.length, 'مجموعة'), (ayat, 'آية'), (done.length, 'راجعتها')],
        child: AppButton(
          best > 0 ? 'أين الفرق؟ · أفضل نتيجة ${toAr(best)}/١٠' : 'أين الفرق؟ اختبر حفظك',
          icon: Icons.quiz_rounded,
          color: C.gold,
          onPressed: () async {
            await go(context, MutashQuizScreen(groups: all));
            _load();
          },
        ),
      ),
      DropdownButtonFormField<int?>(
        key: ValueKey(juz),
        initialValue: juz,
        isExpanded: true,
        decoration: InputDecoration(labelText: 'الجزء', filled: true, fillColor: C.card, contentPadding: const EdgeInsets.symmetric(horizontal: S.md, vertical: 6), border: OutlineInputBorder(borderRadius: BorderRadius.circular(R.md))),
        items: [
          DropdownMenuItem(value: null, child: Text('كل الأجزاء — ${arCount(all.length, _groupsN)}')),
          for (var j = 1; j <= 30; j++)
            if (perJuz[j] != null) DropdownMenuItem(value: j, child: Text('الجزء ${toAr(j)} — ${arCount(perJuz[j]!, _groupsN)}')),
        ],
        onChanged: (v) => setState(() => juz = v),
      ),
      ChipBar<bool>(items: const [(false, 'الكل'), (true, 'لم أراجعها')], value: left, onChanged: (v) => setState(() => left = v)),
      if (shown.isEmpty) Text(left ? 'راجعت كل مجموعات هذا الاختيار، ما شاء الله!' : 'لا توجد مجموعات هنا', textAlign: TextAlign.center, style: mutedStyle),
      for (final g in shown) _group(all.indexOf(g), g),
      Text('تنبيه: المقارنة آلية على مستوى الكلمة، فراجع كل موضع في المصحف وعلى شيخك.', textAlign: TextAlign.center, style: mutedStyle.copyWith(fontSize: 11.5)),
    ]);
  }

  Widget _group(int i, List<MutashAyah> g) {
    final text = _Quran.text!;
    final t = [for (final x in g) text['${x.s}:${x.a}'] ?? ''];
    // Each ayah is marked against the one of its group it shares the most words with.
    final marks = [
      for (var k = 0; k < g.length; k++)
        () {
          var other = k == 0 ? 1 : 0;
          for (var o = 0; o < g.length; o++) {
            if (o != k && mutashShared(t[k], t[o]) > mutashShared(t[k], t[other])) other = o;
          }
          return mutashMarks(t[k], t[other]);
        }(),
    ];
    final same = marks.every((m) => !m.contains(true));
    final isDone = done.contains(_id(g));
    return AppCard(
      padding: const EdgeInsets.fromLTRB(S.md, S.sm, S.md, S.md),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
            decoration: BoxDecoration(gradient: const LinearGradient(colors: mutashColors), borderRadius: BorderRadius.circular(99)),
            child: Text(toAr(i + 1), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
          ),
          const SizedBox(width: S.sm),
          Text(arCount(g.length, ayahsN), style: mutedStyle),
          const Spacer(),
          TextButton.icon(
            onPressed: () => _toggle(g),
            icon: Icon(isDone ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded, size: 20, color: isDone ? C.primary : C.muted),
            label: Text(isDone ? 'راجعتها' : 'لم أراجعها', style: TextStyle(color: isDone ? C.primary : C.muted, fontWeight: FontWeight.w700)),
          ),
        ]),
        for (var k = 0; k < g.length; k++) ...[
          if (k > 0) Divider(color: C.border, height: S.lg),
          Row(children: [
            Expanded(
              child: Text.rich(
                TextSpan(children: [
                  TextSpan(text: '${surahName(g[k].s)}: ${toAr(g[k].a)}', style: TextStyle(color: C.gold, fontWeight: FontWeight.w800)),
                  if (g[k].again.isNotEmpty) TextSpan(text: ' · وبلفظها في الآيات ${g[k].again.map(toAr).join('، ')}', style: mutedStyle.copyWith(fontSize: 12)),
                ]),
              ),
            ),
            TextButton.icon(
              onPressed: () => go(context, MushafScreen(page: _Quran.page!['${g[k].s}:${g[k].a}'] ?? 1)),
              icon: const Icon(Icons.menu_book_rounded, size: 18),
              label: Text('ص ${toAr(_Quran.page!['${g[k].s}:${g[k].a}'] ?? 1)}'),
            ),
          ]),
          mutashAyahText(t[k], marks[k]),
        ],
        if (same)
          Padding(
            padding: const EdgeInsets.only(top: S.sm),
            child: Text('متطابقة في اللفظ: احفظ موضع كل منها في سورتها وما قبلها وما بعدها.', style: mutedStyle.copyWith(fontSize: 12.5)),
          ),
      ]),
    );
  }

}

/// An ayah with its marked words in gold (and [blank] hidden as «……»).
Widget mutashAyahText(String text, List<bool> marks, {int? blank, double size = 20}) {
  final words = text.split(' ');
  final base = quranStyle.copyWith(fontSize: size, height: 2);
  return Text.rich(
    TextSpan(style: base, children: [
      for (var i = 0; i < words.length; i++) ...[
        if (i > 0) const TextSpan(text: ' '),
        if (i == blank)
          TextSpan(text: '……', style: base.copyWith(color: C.gold, fontWeight: FontWeight.w700))
        else
          TextSpan(text: words[i], style: marks[i] ? base.copyWith(color: C.gold, backgroundColor: C.goldSoft, fontWeight: FontWeight.w700) : null),
      ],
    ]),
    textAlign: TextAlign.center,
  );
}

/// «أين الفرق؟»: ten ayat each with a word hidden; the choices are the words its look-alikes have there.
class MutashQuizScreen extends StatefulWidget {
  final List<List<MutashAyah>> groups;
  const MutashQuizScreen({super.key, required this.groups});
  @override
  State<MutashQuizScreen> createState() => _MutashQuizScreenState();
}

class _MutashQuizScreenState extends State<MutashQuizScreen> {
  List<MutashQuestion> qs = const [];
  int at = 0, score = 0;
  String? picked;

  @override
  void initState() {
    super.initState();
    _Quran.load().then((_) => mounted ? setState(_start) : null);
  }

  void _start() {
    qs = mutashQuestions(widget.groups, _Quran.text!, math.Random());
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
    if (at == qs.length - 1 && score > await Store.get<int>('mutashBest', 0)) await Store.set('mutashBest', score);
  }

  @override
  Widget build(BuildContext context) {
    if (qs.isEmpty) return const LoadingPage(title: 'أين الفرق؟');
    final done = at >= qs.length;
    return Scaffold(
      appBar: AppBar(title: const Text('أين الفرق؟')),
      body: ListView(padding: const EdgeInsets.fromLTRB(S.lg, S.sm, S.lg, 48), children: [
        if (done) ...[
          HeroBanner(
            kicker: 'النتيجة',
            title: '${toAr(score)} من ${toAr(qs.length)}',
            subtitle: score >= 8 ? 'ما شاء الله، حفظ متقن! واصل مراجعة المتشابهات.' : 'راجع المجموعات التي أخطأت فيها في المصحف، ثم أعد المحاولة.',
            icon: Icons.emoji_events_rounded,
            colors: mutashColors,
          ),
          const SizedBox(height: S.md),
          AppButton('اختبار جديد', icon: Icons.refresh_rounded, onPressed: () => setState(_start)),
        ] else
          ..._question(qs[at]),
      ]),
    );
  }

  List<Widget> _question(MutashQuestion q) {
    final text = _Quran.text!['${q.ayah.s}:${q.ayah.a}']!;
    final words = text.split(' ');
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
          Text('ما الكلمة في سورة ${surahName(q.ayah.s)}؟', textAlign: TextAlign.center, style: TextStyle(color: C.muted, fontWeight: FontWeight.w700)),
          const SizedBox(height: S.sm),
          mutashAyahText(text, [for (var i = 0; i < words.length; i++) picked != null && i == q.blank], blank: picked == null ? q.blank : null, size: 21),
          Text('[${surahName(q.ayah.s)}: ${toAr(q.ayah.a)}]', textAlign: TextAlign.center, style: mutedStyle.copyWith(fontSize: 12)),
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
            padding: const EdgeInsets.symmetric(horizontal: S.md, vertical: S.sm),
            child: Row(children: [
              Expanded(child: Text(o, style: quranStyle.copyWith(fontSize: 22))),
              if (picked != null && o != q.answer && q.from[o] != null) Text('في ${q.from[o]}', style: mutedStyle.copyWith(fontSize: 12)),
              if (picked != null && o == q.answer) Icon(Icons.check_circle_rounded, color: C.primary),
              if (picked == o && o != q.answer) Icon(Icons.cancel_rounded, color: C.danger),
            ]),
          ),
        ),
      if (picked != null) ...[
        const SizedBox(height: S.sm),
        AppButton(at == qs.length - 1 ? 'النتيجة' : 'السؤال التالي', icon: Icons.arrow_back_rounded, iconEnd: true, onPressed: () => setState(() {
              at++;
              picked = null;
            })),
      ],
    ];
  }
}
