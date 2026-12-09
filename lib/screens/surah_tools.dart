import 'dart:math' as math;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../data/prayer_surahs.dart';
import '../data/repo.dart';
import '../routes.dart';
import '../services/mistakes.dart';
import '../services/quiz_log.dart';
import 'progress_tools.dart' show SurahTestScreen;
import '../services/store.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../widgets/ui.dart';
import 'mushaf.dart';

/// Every number on these screens is counted from the mushaf text the app reads (quran.json), never typed by
/// hand: a surah's pages, its juz', its rank by length, its first ayah and its sajdas.
class SurahFacts {
  final int n, ayahs, firstPage, lastPage, fromJuz, toJuz, lengthRank;
  final String name, short, first;
  final bool makki;
  final List<int> sajdas;
  const SurahFacts({
    required this.n,
    required this.ayahs,
    required this.firstPage,
    required this.lastPage,
    required this.fromJuz,
    required this.toJuz,
    required this.lengthRank,
    required this.name,
    required this.short,
    required this.first,
    required this.makki,
    required this.sajdas,
  });
  int get pages => lastPage - firstPage + 1;
}

/// The 240 quarters (أرباع الأحزاب): number 1–240, the hizb it belongs to, its place in the hizb, and its first words.
class Quarter {
  final int n, page, s, a;
  final String text;
  const Quarter(this.n, this.page, this.s, this.a, this.text);
  int get hizb => (n - 1) ~/ 4 + 1;
  int get juz => (n - 1) ~/ 8 + 1;
  String get label => '${const ['الحزب', 'ربع الحزب', 'نصف الحزب', 'ثلاثة أرباع الحزب'][(n - 1) % 4]} ${toAr(hizb)}';
  /// The words without the «۞» that opens a quarter in the mushaf.
  String get words => text.replaceFirst(RegExp(r'^۞\s*'), '');
}

class SurahData {
  final List<SurahFacts> surahs;
  final List<Quarter> quarters;
  /// Where each juz' starts: (n, page, s, a).
  final List<(int, int, int, int)> juzStarts;
  /// Every ayah's page and text, keyed s * 1000 + a.
  final Map<int, (int, String)> _ayahs;
  const SurahData(this.surahs, this.quarters, this.juzStarts, this._ayahs);

  static bool _upTo(int s, int a, int s2, int a2) => s < s2 || (s == s2 && a <= a2);

  /// The juz' that holds surah [s] ayah [a].
  int juzOf(int s, int a) => juzStarts.lastWhere((j) => _upTo(j.$3, j.$4, s, a)).$1;

  /// The quarter that holds surah [s] ayah [a].
  Quarter quarterOf(int s, int a) => quarters.lastWhere((x) => _upTo(x.s, x.a, s, a));

  /// The juz' a page belongs to (a page shared by two goes to the later one).
  int juzOfPage(int page) => juzStarts.lastWhere((j) => j.$2 <= page).$1;

  /// (page, text) of surah [s] ayah [a], or null when there is no such ayah.
  (int, String)? ayah(int s, int a) => _ayahs[s * 1000 + a];

  static SurahData? _cache;
  static Future<SurahData> load() async {
    if (_cache != null) return _cache!;
    final q = await Repo.quran();
    final list = (q['surahs'] as List).cast<Map>();
    final juz = (q['juz'] as List).cast<Map>();
    final first = <int, int>{}, last = <int, int>{}, opening = <int, String>{};
    final ayahs = <int, (int, String)>{};
    final pages = q['pages'] as List;
    for (var p = 0; p < pages.length; p++) {
      for (final a in pages[p] as List) {
        final s = a[0] as int;
        first.putIfAbsent(s, () => p + 1);
        last[s] = p + 1;
        if (a[1] == 1) opening[s] = '${a[2]}';
        ayahs[s * 1000 + (a[1] as int)] = (p + 1, '${a[2]}');
      }
    }
    int juzOf(int s, int a) {
      var j = 1;
      for (final x in juz) {
        final js = x['s'] as int, ja = x['a'] as int;
        if (js < s || (js == s && ja <= a)) j = x['n'] as int;
      }
      return j;
    }
    final sajdas = <int, List<int>>{};
    for (final k in (q['sajdas'] as List).cast<String>()) {
      final p = k.split(':');
      sajdas.putIfAbsent(int.parse(p[0]), () => []).add(int.parse(p[1]));
    }
    final counts = [for (final s in list) s['ayahs'] as int];
    final surahs = [
      for (final s in list)
        SurahFacts(
          n: s['n'] as int,
          ayahs: s['ayahs'] as int,
          firstPage: first[s['n']] ?? (s['page'] as int),
          lastPage: last[s['n']] ?? (s['page'] as int),
          fromJuz: juzOf(s['n'] as int, 1),
          toJuz: juzOf(s['n'] as int, s['ayahs'] as int),
          lengthRank: 1 + counts.where((c) => c > (s['ayahs'] as int)).length,
          name: '${s['name']}',
          short: '${s['name']}'.replaceFirst(RegExp(r'^سُورَةُ\s*'), ''),
          first: opening[s['n']] ?? '',
          makki: s['type'] == 'm',
          sajdas: sajdas[s['n']] ?? const [],
        ),
    ];
    final quarters = [for (final x in (q['quarters'] as List).cast<Map>()) Quarter(x['n'] as int, x['page'] as int, x['s'] as int, x['a'] as int, '${x['text']}')];
    final starts = [for (final x in juz) (x['n'] as int, x['page'] as int, x['s'] as int, x['a'] as int)];
    return _cache = SurahData(surahs, quarters, starts, ayahs);
  }
}

String _plain(String s) => s
    .replaceAll(RegExp('[ً-ٰٟۖ-ۭ]'), '')
    .replaceAll('ٱ', 'ا')
    .replaceAll(RegExp('[أإآ]'), 'ا')
    .replaceAll('ة', 'ه')
    .replaceAll('ى', 'ي')
    .replaceAllMapped(RegExp('[٠-٩]'), (m) => '${'٠١٢٣٤٥٦٧٨٩'.indexOf(m[0]!)}');

const _source = 'كل الأرقام هنا محسوبة من نص المصحف الذي يعرضه التطبيق (رواية حفص عن عاصم)، وتصنيف المكي والمدني كما في فهرس المصحف.';

// ───────────────────────────── بطاقات السور ─────────────────────────────

/// «بطاقات السور»: each surah's order, ayahs, pages, juz', rank by length, sajdas and first ayah.
class SurahCardsScreen extends StatefulWidget {
  const SurahCardsScreen({super.key});
  @override
  State<SurahCardsScreen> createState() => _SurahCardsScreenState();
}

class _SurahCardsScreenState extends State<SurahCardsScreen> {
  SurahData? data;
  String q = '', kind = 'all';

  @override
  void initState() {
    super.initState();
    SurahData.load().then((d) => mounted ? setState(() => data = d) : null);
  }

  @override
  Widget build(BuildContext context) {
    final d = data;
    if (d == null) return const LoadingPage(title: 'بطاقات السور');
    final t = _plain(q);
    final shown = d.surahs.where((s) {
      if (kind == 'm' && !s.makki) return false;
      if (kind == 'd' && s.makki) return false;
      if (kind == 'sajda' && s.sajdas.isEmpty) return false;
      return t.isEmpty || _plain(s.name).contains(t) || '${s.n}' == t;
    }).toList();
    final makki = d.surahs.where((s) => s.makki).length;
    return Scaffold(
      appBar: AppBar(title: const Text('بطاقات السور')),
      body: ListView.builder(
        padding: const EdgeInsets.fromLTRB(S.lg, S.sm, S.lg, 48),
        itemCount: shown.length + 1,
        itemBuilder: (_, i) {
          if (i == 0) {
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              HeroBanner(
                kicker: 'سور القرآن',
                title: 'بطاقات السور',
                subtitle: 'ترتيب كل سورة وعدد آياتها وصفحاتها وأجزائها، وأول آية فيها.',
                icon: Icons.style_rounded,
                stats: [(d.surahs.length, 'سورة'), (makki, 'مكية'), (d.surahs.length - makki, 'مدنية')],
              ),
              const SizedBox(height: S.md),
              TextField(
                onChanged: (v) => setState(() => q = v.trim()),
                decoration: InputDecoration(hintText: 'اسم السورة أو رقمها', prefixIcon: const Icon(Icons.search_rounded), isDense: true, filled: true, fillColor: C.card, border: OutlineInputBorder(borderRadius: BorderRadius.circular(R.md))),
              ),
              const SizedBox(height: S.sm),
              ChipBar<String>(
                items: [('all', 'الكل'), ('m', 'المكية'), ('d', 'المدنية'), ('sajda', 'فيها سجدة')],
                value: kind,
                onChanged: (v) => setState(() => kind = v),
              ),
              const SizedBox(height: S.sm),
              if (shown.isEmpty) Padding(padding: const EdgeInsets.all(S.lg), child: Text('لا سورة بهذا الاسم.', textAlign: TextAlign.center, style: mutedStyle)),
            ]);
          }
          final s = shown[i - 1];
          return Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: AppCard(
              onTap: () => _open(s),
              padding: const EdgeInsets.symmetric(horizontal: S.md, vertical: 10),
              child: Row(children: [
                _Num(s.n),
                const SizedBox(width: S.md),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(s.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontFamily: F.serif, fontWeight: FontWeight.w700, fontSize: 17)),
                    Text('${s.makki ? 'مكية' : 'مدنية'}، ${arCount(s.ayahs, ayahsN)}، ${arCount(s.pages, pagesN)}', maxLines: 1, overflow: TextOverflow.ellipsis, style: mutedStyle.copyWith(fontSize: 12.5)),
                  ]),
                ),
                if (s.sajdas.isNotEmpty) Padding(padding: const EdgeInsetsDirectional.only(end: 6), child: Text('۩', style: TextStyle(color: C.gold, fontSize: 18))),
                Icon(Icons.chevron_right_rounded, color: C.muted),
              ]),
            ),
          );
        },
      ),
    );
  }

  void _open(SurahFacts s) {
    HapticFeedback.selectionClick();
    final total = data!.surahs.length;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: C.bg,
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.8,
        maxChildSize: 0.95,
        builder: (_, sc) => ListView(controller: sc, padding: const EdgeInsets.fromLTRB(S.lg, 0, S.lg, S.xl), children: [
          Text(s.name, textAlign: TextAlign.center, style: TextStyle(fontFamily: F.serif, fontWeight: FontWeight.w700, fontSize: 26, color: C.primary)),
          Text('سورة ${s.makki ? 'مكية' : 'مدنية'}', textAlign: TextAlign.center, style: mutedStyle),
          const SizedBox(height: S.md),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: S.sm,
            crossAxisSpacing: S.sm,
            childAspectRatio: 2.1,
            children: [
              _Fact('ترتيبها في المصحف', toAr(s.n)),
              _Fact('عدد آياتها', toAr(s.ayahs)),
              _Fact('صفحاتها', s.pages == 1 ? 'صفحة ${toAr(s.firstPage)}' : 'من ${toAr(s.firstPage)} إلى ${toAr(s.lastPage)}'),
              _Fact(s.fromJuz == s.toJuz ? 'الجزء' : 'الأجزاء', s.fromJuz == s.toJuz ? toAr(s.fromJuz) : 'من ${toAr(s.fromJuz)} إلى ${toAr(s.toJuz)}'),
              _Fact('ترتيبها بعدد الآيات', '${toAr(s.lengthRank)} من ${toAr(total)}'),
              _Fact('سجدة التلاوة', s.sajdas.isEmpty ? 'لا سجدة فيها' : s.sajdas.map((a) => 'آية ${toAr(a)}').join('، ')),
            ],
          ),
          const SizedBox(height: S.md),
          Container(
            padding: const EdgeInsets.all(S.md),
            decoration: BoxDecoration(color: C.paper, borderRadius: BorderRadius.circular(R.lg), border: Border.all(color: C.border)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('أول آية فيها', textAlign: TextAlign.center, style: TextStyle(color: C.muted, fontWeight: FontWeight.w700, fontSize: 13)),
              const SizedBox(height: 6),
              Text(s.first, textAlign: TextAlign.center, style: quranStyle.copyWith(fontSize: 21)),
            ]),
          ),
          const SizedBox(height: S.md),
          AppButton('اقرأها في المصحف', icon: Icons.menu_book_rounded, onPressed: () {
            Navigator.pop(ctx);
            go(context, MushafScreen(page: s.firstPage));
          }),
          const SizedBox(height: S.sm),
          AppButton('اختبرني في هذه السورة', icon: Icons.quiz_rounded, outline: true, onPressed: () {
            Navigator.pop(ctx);
            go(context, SurahTestScreen(surah: s.n));
          }),
          const SizedBox(height: S.sm),
          Text(_source, style: mutedStyle.copyWith(fontSize: 12)),
        ]),
      ),
    );
  }
}

class _Num extends StatelessWidget {
  final int n;
  const _Num(this.n);
  @override
  Widget build(BuildContext context) => Container(
        width: 38,
        height: 38,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: C.primarySoft, borderRadius: BorderRadius.circular(R.sm)),
        child: Text(toAr(n), style: TextStyle(color: C.primary, fontWeight: FontWeight.w800)),
      );
}

class _Fact extends StatelessWidget {
  final String label, value;
  const _Fact(this.label, this.value);
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: S.sm, vertical: 6),
        decoration: BoxDecoration(color: C.card, borderRadius: BorderRadius.circular(R.md), border: Border.all(color: C.border)),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          FittedBox(fit: BoxFit.scaleDown, child: Text(value, maxLines: 1, style: TextStyle(color: C.primary, fontWeight: FontWeight.w900, fontSize: 17))),
          FittedBox(fit: BoxFit.scaleDown, child: Text(label, maxLines: 1, style: mutedStyle.copyWith(fontSize: 12))),
        ]),
      );
}

// ───────────────────────────── أوائل الأرباع ─────────────────────────────

/// «أوائل الأرباع»: the first words of each of the 240 quarters, juz' by juz', with a tick for the ones you
/// know by heart (Store arbaaKnown) and a quiz: given a quarter, pick its first words.
class ArbaaScreen extends StatefulWidget {
  const ArbaaScreen({super.key});
  @override
  State<ArbaaScreen> createState() => _ArbaaScreenState();
}

class _ArbaaScreenState extends State<ArbaaScreen> {
  SurahData? data;
  Set<int> known = {};
  int juz = 1;

  @override
  void initState() {
    super.initState();
    Future.wait([SurahData.load(), Store.get<List>('arbaaKnown', [])]).then((v) {
      if (!mounted) return;
      setState(() {
        data = v[0] as SurahData;
        known = {for (final x in v[1] as List) (x as num).toInt()};
      });
    });
  }

  Future<void> _toggle(int n) async {
    HapticFeedback.selectionClick();
    setState(() => known.contains(n) ? known.remove(n) : known.add(n));
    await Store.set('arbaaKnown', known.toList()..sort());
  }

  @override
  Widget build(BuildContext context) {
    final d = data;
    if (d == null) return const LoadingPage(title: 'أوائل الأرباع');
    final inJuz = d.quarters.where((x) => x.juz == juz).toList();
    final knownHere = inJuz.where((x) => known.contains(x.n)).length;
    return AppPage(title: 'أوائل الأرباع', children: [
      HeroBanner(
        kicker: 'ثبّت حفظك',
        title: 'أوائل الأرباع',
        subtitle: 'يقسم المصحف إلى ستين حزبًا، في كل حزب أربعة أرباع. من حفظ أول كل ربع عرف أين هو من المصحف.',
        icon: Icons.segment_rounded,
        stats: [(known.length, 'في حفظك'), (d.quarters.length, 'ربعًا')],
      ),
      AppButton('اختبر نفسك', icon: Icons.quiz_rounded, onPressed: () => go(context, ArbaaQuizScreen(data: d, juz: juz))),
      // Bare numbers: ChipBar draws a label ending in a number («الجزء ٥») as a label and a count badge.
      ChipBar<int>(items: [for (var j = 1; j <= 30; j++) (j, toAr(j))], value: juz, onChanged: (v) => setState(() => juz = v)),
      Text('الجزء ${toAr(juz)}: حفظت ${toAr(knownHere)} من ${toAr(inJuz.length)}. علِّم ما تحفظه، واضغط الربع لتفتحه في المصحف.', style: mutedStyle.copyWith(fontSize: 12.5)),
      for (final x in inJuz)
        AppCard(
          onTap: () => go(context, MushafScreen(page: x.page)),
          padding: const EdgeInsets.fromLTRB(S.md, 10, 6, 10),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(x.label, style: TextStyle(color: C.gold, fontWeight: FontWeight.w800, fontSize: 12.5)),
                const SizedBox(height: 2),
                Text(x.words, style: quranStyle.copyWith(fontSize: 19, height: 1.7)),
                Text('${d.surahs[x.s - 1].short}، آية ${toAr(x.a)}، ص ${toAr(x.page)}', style: mutedStyle.copyWith(fontSize: 12)),
              ]),
            ),
            IconButton(
              tooltip: known.contains(x.n) ? 'أحفظه' : 'لم أحفظه بعد',
              onPressed: () => _toggle(x.n),
              icon: Icon(known.contains(x.n) ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded, color: known.contains(x.n) ? C.primary : C.muted),
            ),
          ]),
        ),
      Text(_source, style: mutedStyle.copyWith(fontSize: 12)),
    ]);
  }
}

class SurahQuestion {
  final String ask, answer;
  final String? quran, note;
  /// An answer put forward for «صح أم خطأ»: shown under the question, to be judged true or false.
  final String? claim;
  final List<String> options;
  /// The options are words of the Quran, drawn in the mushaf font.
  final bool quranOptions;
  /// The options are sentences: let them wrap instead of shrinking onto one line.
  final bool wrapOptions;
  const SurahQuestion({required this.ask, required this.answer, required this.options, this.quran, this.note, this.claim, this.quranOptions = false, this.wrapOptions = false});

  /// As «أخطائي» keeps it: [title] is the quiz it was asked in.
  Map<String, dynamic> toJson(String title) => {'t': title, 'ask': ask, 'quran': quran, 'answer': answer, 'options': options, 'note': note, 'qo': quranOptions, 'wo': wrapOptions};

  factory SurahQuestion.fromJson(Map m) => SurahQuestion(
        ask: '${m['ask'] ?? ''}',
        answer: '${m['answer'] ?? ''}',
        options: [for (final o in (m['options'] as List? ?? const [])) '$o'],
        quran: m['quran'] as String?,
        note: m['note'] as String?,
        quranOptions: m['qo'] == true,
        wrapOptions: m['wo'] == true,
      );
}

/// Four options: the answer and three others, shuffled.
List<String> _options(String answer, Iterable<String> pool, math.Random r) {
  final others = pool.where((x) => x != answer).toSet().toList()..shuffle(r);
  return [answer, ...others.take(3)]..shuffle(r);
}

/// The quiz page shared by «اختبار السور», the quarters quiz and «اختبار الأسماء الحسنى».
class QuizPage extends StatefulWidget {
  final String title, bestKey;
  final List<SurahQuestion> Function(math.Random) make;
  /// Shown above the questions, e.g. chips that choose what is asked about.
  final Widget? top;
  /// A wrong answer is kept for «أخطائي».
  final bool logMistakes;
  /// Called with a question answered right (the review of «أخطائي» drops it from the list).
  final void Function(SurahQuestion q)? onRight;
  /// Called with a question answered wrongly, in place of keeping it for «أخطائي» («صح أم خطأ» keeps the
  /// question its statement was made from).
  final void Function(SurahQuestion q)? onWrong;
  const QuizPage({super.key, required this.title, required this.bestKey, required this.make, this.top, this.logMistakes = true, this.onRight, this.onWrong});
  @override
  State<QuizPage> createState() => _QuizPageState();
}

class _QuizPageState extends State<QuizPage> {
  late List<SurahQuestion> qs;
  int at = 0, score = 0, best = 0;
  String? picked;

  @override
  void initState() {
    super.initState();
    _start();
    Store.get<int>(widget.bestKey, 0).then((b) => mounted ? setState(() => best = b) : null);
  }

  void _start() {
    qs = widget.make(math.Random());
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
    if (right) {
      widget.onRight?.call(qs[at]);
    } else if (widget.onWrong != null) {
      widget.onWrong!(qs[at]);
    } else if (widget.logMistakes) {
      Mistakes.add(qs[at].toJson(widget.title));
    }
    if (at == qs.length - 1) {
      // The round is over: count it for «سجلّ الاختبارات».
      QuizLog.add(widget.title, qs.length, score);
      if (score > best) {
        best = score;
        await Store.set(widget.bestKey, score);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final done = at >= qs.length;
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: ListView(padding: const EdgeInsets.fromLTRB(S.lg, S.sm, S.lg, 48), children: [
        if (widget.top != null) ...[widget.top!, const SizedBox(height: S.md)],
        if (done) ...[
          HeroBanner(
            kicker: 'النتيجة',
            title: '${toAr(score)} من ${toAr(qs.length)}',
            subtitle: score >= qs.length * 0.8 ? 'ما شاء الله! بارك الله في حفظك.' : 'راجع ما أخطأت فيه، ثم أعد المحاولة.',
            icon: Icons.emoji_events_rounded,
            stats: [(best, 'أفضل نتيجة')],
          ),
          const SizedBox(height: S.md),
          AppButton('اختبار جديد', icon: Icons.refresh_rounded, onPressed: () => setState(_start)),
        ] else
          ..._question(qs[at]),
      ]),
    );
  }

  List<Widget> _question(SurahQuestion q) => [
        Row(children: [
          Text('السؤال ${toAr(at + 1)} من ${toAr(qs.length)}', style: mutedStyle),
          const Spacer(),
          Text('صحيح: ${toAr(score)}', style: TextStyle(color: C.primary, fontWeight: FontWeight.w800)),
        ]),
        const SizedBox(height: S.sm),
        LinearProgressIndicator(value: (at + (picked == null ? 0 : 1)) / qs.length, minHeight: 6, borderRadius: BorderRadius.circular(9)),
        const SizedBox(height: S.md),
        QuestionView(q: q, picked: picked, onPick: _pick),
        if (picked != null) ...[
          const SizedBox(height: S.sm),
          AppButton(at == qs.length - 1 ? 'النتيجة' : 'السؤال التالي', icon: Icons.arrow_forward_rounded, iconEnd: true, onPressed: () => setState(() {
                at++;
                picked = null;
              })),
        ],
      ];
}

/// A question in its box and its options under it. Once [picked] is set the right option turns green, a wrong
/// pick red, and the question's note is shown.
class QuestionView extends StatelessWidget {
  final SurahQuestion q;
  final String? picked;
  final void Function(String option) onPick;
  const QuestionView({super.key, required this.q, required this.picked, required this.onPick});

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Container(
          padding: const EdgeInsets.all(S.md),
          decoration: BoxDecoration(color: C.paper, borderRadius: BorderRadius.circular(R.lg), border: Border.all(color: C.border)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(q.ask, textAlign: TextAlign.center, style: TextStyle(color: C.text, fontWeight: FontWeight.w800, fontSize: 16.5)),
            if (q.quran != null) ...[
              const SizedBox(height: S.sm),
              Text(q.quran!, textAlign: TextAlign.center, style: quranStyle.copyWith(fontSize: 20)),
            ],
            if (q.claim != null) ...[
              const SizedBox(height: S.sm),
              Text('الجواب المعروض', textAlign: TextAlign.center, style: mutedStyle.copyWith(fontSize: 12)),
              Text(q.claim!, textAlign: TextAlign.center, style: TextStyle(color: C.primary, fontWeight: FontWeight.w800, fontSize: 16, height: 1.7)),
            ],
            if (picked != null && q.note != null) ...[
              const SizedBox(height: S.sm),
              Text(q.note!, textAlign: TextAlign.center, style: TextStyle(color: C.gold, fontWeight: FontWeight.w700, fontSize: 13)),
            ],
          ]),
        ),
        const SizedBox(height: S.md),
        for (final o in q.options)
          Padding(
            padding: const EdgeInsets.only(bottom: S.sm),
            child: AppCard(
              onTap: picked == null ? () => onPick(o) : null,
              color: picked == null
                  ? null
                  : o == q.answer
                      ? C.primarySoft
                      : o == picked
                          ? C.roseSoft
                          : null,
              padding: const EdgeInsets.symmetric(horizontal: S.md, vertical: S.md),
              child: Row(children: [
                Expanded(
                  child: q.wrapOptions
                      ? Text(o, style: q.quranOptions ? quranStyle.copyWith(fontSize: 19, height: 1.9) : const TextStyle(fontWeight: FontWeight.w600, fontSize: 15, height: 1.6))
                      : FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: AlignmentDirectional.centerStart,
                          child: Text(o, maxLines: 1, style: q.quranOptions ? quranStyle.copyWith(fontSize: 19, height: 1.6) : const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                        ),
                ),
                if (picked != null && o == q.answer) Icon(Icons.check_circle_rounded, color: C.primary),
                if (picked == o && o != q.answer) Icon(Icons.cancel_rounded, color: C.danger),
              ]),
            ),
          ),
      ]);
}

/// Ten questions on the quarters of [juz] and the juz' around it: given a quarter, pick its first words, or
/// given the first words, pick the quarter.
class ArbaaQuizScreen extends StatelessWidget {
  final SurahData data;
  final int juz;
  const ArbaaQuizScreen({super.key, required this.data, required this.juz});

  @override
  Widget build(BuildContext context) => QuizPage(
        title: 'اختبار أوائل الأرباع',
        bestKey: 'arbaaQuizBest',
        make: (r) => arbaaQuestions(data, juz, r),
      );
}

// ───────────────────────────── اختبار السور ─────────────────────────────

/// «اختبار السور»: ten questions made from the mushaf itself: which surah opens (or closes) with this ayah,
/// which comes next, how many ayahs, which juz' it starts in, its order.
class SurahQuizScreen extends StatefulWidget {
  const SurahQuizScreen({super.key});
  @override
  State<SurahQuizScreen> createState() => _SurahQuizScreenState();
}

class _SurahQuizScreenState extends State<SurahQuizScreen> {
  SurahData? data;

  @override
  void initState() {
    super.initState();
    SurahData.load().then((d) => mounted ? setState(() => data = d) : null);
  }

  @override
  Widget build(BuildContext context) {
    final d = data;
    if (d == null) return const LoadingPage(title: 'اختبار السور');
    return QuizPage(title: 'اختبار السور', bestKey: 'surahQuizBest', make: (r) => surahQuestions(d, r));
  }
}

/// «اختبار السور»: ten questions made from the mushaf itself.
List<SurahQuestion> surahQuestions(SurahData d, math.Random r) {
  final all = d.surahs;
  final names = all.map((s) => s.short);
  // Several surahs open with the same ayah («الٓمٓ», «حمٓ»…): ask only about the ones whose first (or last) ayah is
  // theirs alone.
  final firstCount = <String, int>{}, lastCount = <String, int>{};
  String lastOf(SurahFacts s) => d.ayah(s.n, s.ayahs)?.$2 ?? '';
  for (final s in all) {
    firstCount[s.first] = (firstCount[s.first] ?? 0) + 1;
    lastCount[lastOf(s)] = (lastCount[lastOf(s)] ?? 0) + 1;
  }
  Iterable<String> around(int v, int lo, int hi) => [for (var k = math.max(lo, v - 6); k <= math.min(hi, v + 6); k++) toAr(k)];
  final used = <int>{};
  SurahFacts pick(bool Function(SurahFacts) ok) {
    final pool = all.where((s) => ok(s) && !used.contains(s.n)).toList();
    final s = pool[r.nextInt(pool.length)];
    used.add(s.n);
    return s;
  }
  return [
    for (var i = 0; i < 10; i++)
      switch (i % 6) {
        0 => () {
            final s = pick((s) => firstCount[s.first] == 1 && s.first.isNotEmpty);
            return SurahQuestion(ask: 'هذه أول آية في أي سورة؟', quran: s.first, answer: s.short, options: _options(s.short, names, r), note: 'سورة ${s.short}، آية ١');
          }(),
        1 => () {
            final s = pick((s) => s.n < all.length);
            final next = all[s.n].short;
            return SurahQuestion(ask: 'ما السورة التي بعد سورة ${s.short} في المصحف؟', answer: next, options: _options(next, names, r));
          }(),
        2 => () {
            final s = pick((_) => true);
            return SurahQuestion(ask: 'كم عدد آيات سورة ${s.short}؟', answer: toAr(s.ayahs), options: _options(toAr(s.ayahs), around(s.ayahs, 3, 286), r));
          }(),
        3 => () {
            final s = pick((_) => true);
            final a = 'الجزء ${toAr(s.fromJuz)}';
            return SurahQuestion(ask: 'في أي جزء تبدأ سورة ${s.short}؟', answer: a, options: _options(a, [for (var k = math.max(1, s.fromJuz - 3); k <= math.min(30, s.fromJuz + 3); k++) 'الجزء ${toAr(k)}'], r), note: 'تبدأ في صفحة ${toAr(s.firstPage)}');
          }(),
        4 => () {
            final s = pick((_) => true);
            return SurahQuestion(ask: 'ما ترتيب سورة ${s.short} في المصحف؟', answer: toAr(s.n), options: _options(toAr(s.n), around(s.n, 1, 114), r));
          }(),
        _ => () {
            final s = pick((s) => lastCount[lastOf(s)] == 1 && s.ayahs > 1);
            return SurahQuestion(ask: 'هذه آخر آية في أي سورة؟', quran: lastOf(s), answer: s.short, options: _options(s.short, names, r), note: 'سورة ${s.short}، آية ${toAr(s.ayahs)}');
          }(),
      },
  ];
}

/// Ten questions on the quarters of [juz] and the juz' around it: given a quarter, pick its first words, or
/// given the first words, pick the quarter.
List<SurahQuestion> arbaaQuestions(SurahData data, int juz, math.Random r) {
  final near = data.quarters.where((x) => (x.juz - juz).abs() <= 1).toList();
  final picks = [...near]..shuffle(r);
  // A few quarters open with the same words («الٓمٓ», «حمٓ»…): for those, ask only for the words.
  final same = <String, int>{};
  for (final y in near) {
    same[y.words] = (same[y.words] ?? 0) + 1;
  }
  return [
    for (final (i, x) in picks.take(10).indexed)
      i.isEven || same[x.words]! > 1
          ? SurahQuestion(
              ask: 'بماذا يبدأ ${x.label}؟',
              answer: x.words,
              options: _options(x.words, near.map((y) => y.words), r),
              quranOptions: true,
              note: '${data.surahs[x.s - 1].short}، آية ${toAr(x.a)}',
            )
          : SurahQuestion(
              ask: 'أي ربع يبدأ بهذه الكلمات؟',
              quran: x.words,
              answer: x.label,
              options: _options(x.label, near.map((y) => y.label), r),
              note: '${data.surahs[x.s - 1].short}، آية ${toAr(x.a)}، ص ${toAr(x.page)}',
            ),
  ];
}

// ───────────────────────────── خريطة قراءتي ─────────────────────────────

/// «خريطة قراءتي»: the 604 pages, juz' by juz', with the ones read in the kept log (Store pagesRead, the last
/// 120 days; a page counts after ten seconds on screen) filled in. Tap a juz' to go on from its first unread page.
class ReadingMapScreen extends StatefulWidget {
  const ReadingMapScreen({super.key});
  @override
  State<ReadingMapScreen> createState() => _ReadingMapScreenState();
}

class _ReadingMapScreenState extends State<ReadingMapScreen> {
  SurahData? data;
  Set<int> read = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final v = await Future.wait([SurahData.load(), Store.get<Map>('pagesRead', {})]);
    if (!mounted) return;
    setState(() {
      data = v[0] as SurahData;
      read = {for (final l in (v[1] as Map).values) for (final p in l as List) (p as num).toInt()};
    });
  }

  @override
  Widget build(BuildContext context) {
    final d = data;
    if (d == null) return const LoadingPage(title: 'خريطة قراءتي');
    final byJuz = <int, List<int>>{};
    for (var p = 1; p <= 604; p++) {
      byJuz.putIfAbsent(d.juzOfPage(p), () => []).add(p);
    }
    final whole = byJuz.values.where((ps) => ps.every(read.contains)).length;
    return AppPage(title: 'خريطة قراءتي', children: [
      HeroBanner(
        kicker: 'آخر ١٢٠ يومًا',
        title: 'قرأت ${toAr(read.length)} من ${toAr(604)} صفحة',
        subtitle: 'كل مربع صفحة من المصحف، والملوّن منها ما قرأته. اضغط جزءًا لتكمل من أول صفحة لم تقرأها فيه.',
        icon: Icons.grid_view_rounded,
        stats: [(read.length * 100 ~/ 604, 'في المئة'), (whole, 'جزءًا كاملًا')],
      ),
      Row(children: [
        _Swatch(color: C.primary, label: 'قرأتها'),
        const SizedBox(width: S.lg),
        _Swatch(color: C.border, label: 'لم أقرأها بعد'),
      ]),
      AppCard(
        padding: const EdgeInsets.symmetric(horizontal: S.sm, vertical: S.sm),
        child: Column(children: [
          for (final e in byJuz.entries) _JuzRow(juz: e.key, pages: e.value, read: read, onTap: () => _open(e.value)),
        ]),
      ),
      Text('تُحسب الصفحة بعد بقائها أمامك عشر ثوانٍ في المصحف، ويحفظ التطبيق قراءتك لآخر ١٢٠ يومًا.', style: mutedStyle.copyWith(fontSize: 12)),
    ]);
  }

  Future<void> _open(List<int> pages) async {
    HapticFeedback.selectionClick();
    final next = pages.firstWhere((p) => !read.contains(p), orElse: () => pages.first);
    await go(context, MushafScreen(page: next));
    _load();
  }
}

class _Swatch extends StatelessWidget {
  final Color color;
  final String label;
  const _Swatch({required this.color, required this.label});
  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 14, height: 14, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3))),
        const SizedBox(width: 6),
        Text(label, style: mutedStyle.copyWith(fontSize: 12.5)),
      ]);
}

class _JuzRow extends StatelessWidget {
  final int juz;
  final List<int> pages;
  final Set<int> read;
  final VoidCallback onTap;
  const _JuzRow({required this.juz, required this.pages, required this.read, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final n = pages.where(read.contains).length;
    return Semantics(
      button: true,
      label: 'الجزء ${toAr(juz)}: قرأت ${toAr(n)} من ${toAr(pages.length)} صفحة',
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(R.sm),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
          child: Row(children: [
            SizedBox(width: 28, child: Text(toAr(juz), textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w800, color: n == pages.length ? C.primary : C.text))),
            Expanded(
              child: Row(children: [
                for (final p in pages)
                  Expanded(
                    child: Container(
                      height: 16,
                      margin: const EdgeInsets.symmetric(horizontal: 0.8),
                      decoration: BoxDecoration(color: read.contains(p) ? C.primary : C.border, borderRadius: BorderRadius.circular(3)),
                    ),
                  ),
              ]),
            ),
            SizedBox(width: 52, child: Text('${toAr(n)} من ${toAr(pages.length)}', textAlign: TextAlign.end, maxLines: 1, style: mutedStyle.copyWith(fontSize: 11))),
          ]),
        ),
      ),
    );
  }
}

// ───────────────────────────── موضع آية ─────────────────────────────

/// «موضع آية»: pick a surah and an ayah number (or type «٢:٢٥٥» or «البقرة ٢٥٥») to see the ayah with its page,
/// juz', quarter and sajda, step to the ayah before or after, and open it in the mushaf.
class AyahFinderScreen extends StatefulWidget {
  const AyahFinderScreen({super.key});
  @override
  State<AyahFinderScreen> createState() => _AyahFinderScreenState();
}

class _AyahFinderScreenState extends State<AyahFinderScreen> {
  SurahData? data;
  int s = 1, a = 1;
  String q = '';
  final _q = TextEditingController(), _a = TextEditingController(text: '١');

  @override
  void initState() {
    super.initState();
    SurahData.load().then((d) => mounted ? setState(() => data = d) : null);
  }

  @override
  void dispose() {
    _q.dispose();
    _a.dispose();
    super.dispose();
  }

  void _set(int ns, int na) {
    final d = data!;
    ns = ns.clamp(1, d.surahs.length);
    na = na.clamp(1, d.surahs[ns - 1].ayahs);
    setState(() {
      s = ns;
      a = na;
    });
    _a.text = toAr(na);
  }

  void _search(String v) {
    final d = data!;
    final t = _plain(v.trim()).replaceFirst(RegExp(r'^سوره\s+'), '');
    setState(() => q = v.trim());
    // «٢:٢٥٥», «2/255», «2 255»
    final m = RegExp(r'^(\d{1,3})\s*[:/.\-\s]\s*(\d{1,3})$').firstMatch(t);
    if (m != null) {
      final ns = int.parse(m[1]!), na = int.parse(m[2]!);
      if (ns >= 1 && ns <= d.surahs.length && na >= 1 && na <= d.surahs[ns - 1].ayahs) _set(ns, na);
      return;
    }
    // «البقرة ٢٥٥»
    final n = RegExp(r'^(.*\D)\s+(\d{1,3})$').firstMatch(t);
    if (n != null) {
      final hit = d.surahs.where((x) => _plain(x.short).contains(n[1]!.trim())).toList();
      if (hit.length == 1) _set(hit.first.n, int.parse(n[2]!));
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = data;
    if (d == null) return const LoadingPage(title: 'موضع آية');
    final sf = d.surahs[s - 1];
    final at = d.ayah(s, a)!;
    final quarter = d.quarterOf(s, a);
    final t = _plain(q);
    final picks = t.isEmpty || RegExp(r'\d').hasMatch(t) ? const <SurahFacts>[] : d.surahs.where((x) => _plain(x.short).contains(t)).take(8).toList();
    final prev = a > 1 ? (s, a - 1) : (s > 1 ? (s - 1, d.surahs[s - 2].ayahs) : null);
    final next = a < sf.ayahs ? (s, a + 1) : (s < d.surahs.length ? (s + 1, 1) : null);
    String name((int, int) x) => x.$1 == s ? 'الآية ${toAr(x.$2)}' : '${d.surahs[x.$1 - 1].short} ${toAr(x.$2)}';
    return AppPage(title: 'موضع آية', children: [
      TextField(
        controller: _q,
        onChanged: _search,
        decoration: InputDecoration(hintText: 'اسم السورة، أو ٢:٢٥٥', prefixIcon: const Icon(Icons.search_rounded), isDense: true, filled: true, fillColor: C.card, border: OutlineInputBorder(borderRadius: BorderRadius.circular(R.md))),
      ),
      if (picks.isNotEmpty)
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final x in picks)
            ActionChip(
              label: Text(x.short, style: const TextStyle(fontFamily: F.serif, fontWeight: FontWeight.w700)),
              onPressed: () {
                _q.clear();
                setState(() => q = '');
                _set(x.n, 1);
              },
            ),
        ]),
      Row(children: [
        Expanded(
          child: AppCard(
            padding: const EdgeInsets.symmetric(horizontal: S.md, vertical: 10),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('السورة', style: mutedStyle.copyWith(fontSize: 12)),
              const SizedBox(height: 6),
              Text(sf.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: F.serif, fontWeight: FontWeight.w700, fontSize: 18, height: 1.5, color: C.primary)),
            ]),
          ),
        ),
        const SizedBox(width: S.sm),
        SizedBox(
          width: 118,
          child: TextField(
            controller: _a,
            keyboardType: TextInputType.number,
            textAlign: TextAlign.center,
            onChanged: (v) {
              final n = int.tryParse(_plain(v));
              if (n != null && n >= 1 && n <= sf.ayahs) setState(() => a = n);
            },
            decoration: InputDecoration(labelText: 'الآية (١–${toAr(sf.ayahs)})', isDense: true, filled: true, fillColor: C.card, border: OutlineInputBorder(borderRadius: BorderRadius.circular(R.md))),
          ),
        ),
      ]),
      Container(
        padding: const EdgeInsets.all(S.md),
        decoration: BoxDecoration(color: C.paper, borderRadius: BorderRadius.circular(R.lg), border: Border.all(color: C.border)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(at.$2, textAlign: TextAlign.center, style: quranStyle.copyWith(fontSize: 22)),
          const SizedBox(height: S.sm),
          Text('${sf.name}، الآية ${toAr(a)}${sf.sajdas.contains(a) ? '، آية سجدة ۩' : ''}', textAlign: TextAlign.center, style: TextStyle(color: C.gold, fontWeight: FontWeight.w700, fontSize: 13)),
        ]),
      ),
      GridView.count(
        crossAxisCount: 3,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: S.sm,
        crossAxisSpacing: S.sm,
        childAspectRatio: 1.45,
        children: [
          _Fact('الصفحة', toAr(at.$1)),
          _Fact('الجزء', toAr(d.juzOf(s, a))),
          _Fact('الحزب', toAr(quarter.hizb)),
        ],
      ),
      Text('في ${quarter.label}، الذي يبدأ بـ«${quarter.words}».', style: mutedStyle.copyWith(fontSize: 13)),
      PrevNextBar(
        prevLabel: 'السابقة',
        nextLabel: 'التالية',
        prevTitle: prev == null ? null : name(prev),
        onPrev: prev == null ? null : () => _set(prev.$1, prev.$2),
        nextTitle: next == null ? null : name(next),
        onNext: next == null ? null : () => _set(next.$1, next.$2),
      ),
      AppButton('افتحها في المصحف', icon: Icons.menu_book_rounded, onPressed: () => go(context, MushafScreen(page: at.$1))),
      AppButton('آية عشوائية', icon: Icons.shuffle_rounded, outline: true, onPressed: () {
        final r = math.Random();
        final x = d.surahs[r.nextInt(d.surahs.length)];
        _set(x.n, 1 + r.nextInt(x.ayahs));
      }),
      Text(_source, style: mutedStyle.copyWith(fontSize: 12)),
    ]);
  }
}

// ───────────────────────────── سور الصلوات ─────────────────────────────

/// «سور الصلوات»: what the Prophet ﷺ is authentically reported to have recited in particular prayers (lib/data/
/// prayer_surahs.dart, each with its hadith reference). On a Friday it opens on «الجمعة والعيد».
class PrayerSurahsScreen extends StatefulWidget {
  const PrayerSurahsScreen({super.key});
  @override
  State<PrayerSurahsScreen> createState() => _PrayerSurahsScreenState();
}

class _PrayerSurahsScreenState extends State<PrayerSurahsScreen> {
  SurahData? data;
  String group = DateTime.now().weekday == DateTime.friday ? 'friday' : 'all';

  @override
  void initState() {
    super.initState();
    SurahData.load().then((d) => mounted ? setState(() => data = d) : null);
  }

  @override
  Widget build(BuildContext context) {
    final d = data;
    if (d == null) return const LoadingPage(title: 'سور الصلوات');
    final shown = prayerSurahs.where((e) => group == 'all' || e.group == group).toList();
    return AppPage(title: 'سور الصلوات', children: [
      const HeroBanner(
        kicker: 'من السنة',
        title: 'سور الصلوات',
        subtitle: 'ما صحّ أن النبي ﷺ قرأه في صلوات بعينها، مع مصدر كل حديث. اضغط اسم السورة لتفتحها في المصحف.',
        icon: Icons.auto_stories_rounded,
      ),
      ChipBar<String>(items: prayerSurahGroups, value: group, onChanged: (g) => setState(() => group = g)),
      for (final e in shown) _PrayerSurahCard(e: e, data: d),
      Text(
        'هذا على الاستحباب، ويجوز أن يقرأ المصلي غيره مما تيسر. الأحاديث من الصحيحين وسنن أبي داود والنسائي وابن ماجه بأرقامها المعروفة (ترقيم محمد فؤاد عبد الباقي لصحيح مسلم)، وراجعناها على sunnah.com وموقع الدرر السنية.',
        style: mutedStyle.copyWith(fontSize: 12),
      ),
    ]);
  }
}

class _PrayerSurahCard extends StatelessWidget {
  final PrayerSurah e;
  final SurahData data;
  const _PrayerSurahCard({required this.e, required this.data});

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(e.title, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: C.primary)),
        const SizedBox(height: 6),
        Text(e.text, style: TextStyle(fontSize: 15, height: 1.7, color: C.text)),
        const SizedBox(height: S.sm),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final r in e.refs)
            ActionChip(
              avatar: Icon(Icons.menu_book_rounded, size: 16, color: C.primary),
              label: Text(
                r.$2 == null ? data.surahs[r.$1 - 1].short : '${data.surahs[r.$1 - 1].short} ${toAr(r.$2!)}',
                style: TextStyle(fontFamily: F.serif, fontWeight: FontWeight.w700, color: C.text),
              ),
              onPressed: () {
                HapticFeedback.selectionClick();
                final page = r.$2 == null ? data.surahs[r.$1 - 1].firstPage : data.ayah(r.$1, r.$2!)!.$1;
                go(context, MushafScreen(page: page));
              },
            ),
        ]),
        const SizedBox(height: S.sm),
        Text(e.source, style: TextStyle(fontSize: 12.5, color: C.ink(C.gold), fontWeight: FontWeight.w600)),
      ]),
    );
  }
}
