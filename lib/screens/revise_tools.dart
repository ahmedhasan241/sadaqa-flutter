import 'dart:math' as math;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../data/repo.dart';
import '../routes.dart';
import '../services/mistakes.dart';
import '../services/store.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../widgets/ui.dart';
import 'review_tools.dart' show missingWordAt;
import 'study_tools.dart' show nextAyahAt, people;
import 'surah_tools.dart' show QuizPage, SurahData, SurahFacts, SurahQuestion;

// ───────────────────────────── بطاقات المراجعة ─────────────────────────────

/// A card to learn: [front] is what is asked, [back] what it means; [label] says what kind of thing it is.
typedef FlashCard = ({String id, String front, String back, String label});

List<FlashCard> nameCards(List<String> names, List<String> meanings) => [
      for (var i = 0; i < names.length; i++) (id: '$i', front: names[i], back: meanings[i], label: 'من أسماء الله الحسنى'),
    ];

List<FlashCard> glossaryCards(List terms, List cats) {
  final title = {for (final c in cats.cast<Map>()) c['id']: '${c['title']}'};
  return [
    for (final t in terms.cast<Map>()) (id: '${t['t']}', front: '${t['t']}', back: '${t['d']}', label: title[t['c']] ?? 'مصطلح'),
  ];
}

List<FlashCard> peopleCards(Map prophets, Map sahaba) => [
      for (final p in people(prophets, 'prophets'))
        if (p.title.isNotEmpty) (id: p.id, front: p.name, back: '${p.title}.\n${p.summary}', label: 'من الأنبياء'),
      for (final p in people(sahaba, 'sahaba'))
        if (p.title.isNotEmpty) (id: p.id, front: p.name, back: '${p.title}.\n${p.summary}', label: 'من الصحابة'),
    ];

/// The cards of [deck] not known yet, shuffled.
List<FlashCard> flashQueue(List<FlashCard> deck, Set<String> known, math.Random r) => deck.where((c) => !known.contains(c.id)).toList()..shuffle(r);

/// «بطاقات المراجعة»: a card shows a name or a term; turn it to see what it means or who it is, then say whether you knew
/// it. The cards known are kept on the device (`flashKnown`), so a deck is picked up where it was left.
class FlashcardsScreen extends StatefulWidget {
  /// A fixed source of chance, for tests.
  final math.Random? random;
  const FlashcardsScreen({super.key, this.random});
  @override
  State<FlashcardsScreen> createState() => FlashcardsScreenState();
}

class FlashcardsScreenState extends State<FlashcardsScreen> {
  late final math.Random _r = widget.random ?? math.Random();
  Map<String, List<FlashCard>>? decks;
  Map<String, Set<String>> known = {};
  String deck = 'names';
  List<FlashCard> queue = [];
  bool flipped = false;

  @override
  void initState() {
    super.initState();
    Future.wait([Repo.load('asma'), Repo.load('glossary'), Repo.load('prophets'), Repo.load('sahaba'), Store.get<Map>('flashKnown', {}), Store.get<String>('flashDeck', 'names')]).then((v) {
      if (!mounted) return;
      final asma = v[0] as Map, g = v[1] as Map;
      setState(() {
        decks = {
          'names': nameCards((asma['ASMA'] as List).cast<String>(), (asma['MEANINGS'] as List).cast<String>()),
          'glossary': glossaryCards(g['TERMS'] as List, g['CATEGORIES'] as List),
          'people': peopleCards(v[2] as Map, v[3] as Map),
        };
        known = {for (final e in (v[4] as Map).entries) '${e.key}': {for (final x in (e.value as List)) '$x'}};
        final d = v[5] as String;
        deck = decks!.containsKey(d) ? d : 'names';
        _deal();
      });
    });
  }

  void _deal() {
    queue = flashQueue(decks![deck]!, known[deck] ?? {}, _r);
    flipped = false;
  }

  void _save() => Store.set('flashKnown', {for (final e in known.entries) e.key: e.value.toList()});

  void _know() {
    HapticFeedback.selectionClick();
    setState(() {
      (known[deck] ??= {}).add(queue.removeAt(0).id);
      flipped = false;
    });
    _save();
  }

  void _later() => setState(() {
        queue.add(queue.removeAt(0));
        flipped = false;
      });

  void _restart() {
    setState(() {
      known[deck] = {};
      _deal();
    });
    _save();
  }

  @override
  Widget build(BuildContext context) {
    final all = decks;
    if (all == null) return const LoadingPage(title: 'بطاقات المراجعة');
    final total = all[deck]!.length, done = total - queue.length;
    final card = queue.isEmpty ? null : queue.first;
    return AppPage(title: 'بطاقات المراجعة', children: [
      HeroBanner(
        kicker: 'احفظ وراجع',
        title: 'بطاقات المراجعة',
        subtitle: 'اقرأ البطاقة وتذكّر ما خلفها، ثم اقلبها وتحقق.',
        icon: Icons.style_rounded,
        colors: G.rose,
        stats: [(done, 'أعرفها'), (queue.length, 'باقية'), (total, 'بطاقة')],
      ),
      ChipBar<String>(
        items: const [('names', 'الأسماء الحسنى'), ('glossary', 'المصطلحات'), ('people', 'الأنبياء والصحابة')],
        value: deck,
        onChanged: (v) {
          Store.set('flashDeck', v);
          setState(() {
            deck = v;
            _deal();
          });
        },
      ),
      LinearProgressIndicator(value: total == 0 ? 0 : done / total, minHeight: 8, borderRadius: BorderRadius.circular(9), backgroundColor: C.border),
      if (card == null) ...[
        AppCard(
          color: C.primarySoft,
          padding: const EdgeInsets.all(S.lg),
          child: Text('أتممت بطاقات هذه المجموعة، ما شاء الله!', textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: C.text, height: 1.7)),
        ),
        AppButton('ابدأ من جديد', icon: Icons.refresh_rounded, onPressed: _restart),
      ] else ...[
        Semantics(
          button: !flipped,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: flipped ? null : () => setState(() => flipped = true),
            child: Container(
              constraints: const BoxConstraints(minHeight: 230),
              padding: const EdgeInsets.all(S.lg),
              decoration: BoxDecoration(
                color: flipped ? C.primarySoft : C.card,
                borderRadius: BorderRadius.circular(R.lg),
                border: Border.all(color: flipped ? C.primary : C.border, width: 1.5),
              ),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Text(card.label, style: mutedStyle.copyWith(fontSize: 12.5)),
                const SizedBox(height: S.sm),
                Text(card.front, textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w900, fontSize: flipped ? 19 : 26, color: C.text, height: 1.6)),
                const SizedBox(height: S.md),
                if (flipped)
                  Text(card.back, textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w600, fontSize: 15.5, color: C.text, height: 1.9))
                else
                  Text('اضغط البطاقة لتقلبها', style: mutedStyle.copyWith(fontSize: 13)),
              ]),
            ),
          ),
        ),
        if (flipped) ...[
          AppButton('أعرفها', icon: Icons.check_circle_rounded, onPressed: _know),
          AppButton('أراجعها لاحقًا', icon: Icons.replay_rounded, outline: true, onPressed: _later),
        ] else
          AppButton('اقلب البطاقة', icon: Icons.flip_rounded, onPressed: () => setState(() => flipped = true)),
        if (done > 0) AppButton('ابدأ من جديد', icon: Icons.refresh_rounded, outline: true, onPressed: _restart),
      ],
      Text('البطاقات من «أسماء الله الحسنى» و«معجم المصطلحات» و«قصص الأنبياء» و«قصص الصحابة» في التطبيق.', style: mutedStyle.copyWith(fontSize: 12)),
    ]);
  }
}

// ───────────────────────────── اختبر ما قرأت ─────────────────────────────

/// The pages of the reading log (date key → pages) read today, or in the last seven days.
Set<int> pagesInScope(Map log, DateTime now, {required bool week}) => {
      for (var i = 0; i < (week ? 7 : 1); i++)
        for (final p in (log[dateKey(DateTime(now.year, now.month, now.day - i))] as List? ?? const []))
          if (p is num) p.toInt(),
    };

/// The ayahs that lie on [pages], as (surah, ayah).
List<(SurahFacts, int)> ayahsOnPages(SurahData d, Set<int> pages) => [
      for (final s in d.surahs)
        if (pages.any((p) => p >= s.firstPage && p <= s.lastPage))
          for (var a = 1; a <= s.ayahs; a++)
            if (pages.contains(d.ayah(s.n, a)?.$1)) (s, a),
    ];

/// Up to ten questions from the ayahs on [pages]: a word left out, or the ayah that follows. Each ayah is
/// asked the kind there is less of so far, and the other kind when that one does not suit it (a short ayah
/// has no word worth leaving out), so the two stay near even where the ayahs allow.
List<SurahQuestion> readQuestions(SurahData d, math.Random r, Set<int> pages) => ayahQuestions(d, r, ayahsOnPages(d, pages));

/// Up to ten questions from [ayahs], taken in a random order: see [readQuestions].
List<SurahQuestion> ayahQuestions(SurahData d, math.Random r, List<(SurahFacts, int)> ayahs) {
  final out = <SurahQuestion>[];
  var words = 0;
  for (final (s, a) in ayahs.toList()..shuffle(r)) {
    if (out.length == 10) break;
    SurahQuestion? next() => s.ayahs >= 5 ? nextAyahAt(d, r, s, a) : null;
    final wordFirst = words * 2 <= out.length;
    final word = wordFirst ? missingWordAt(d, r, s, a) : null;
    final q = word ?? next() ?? (wordFirst ? null : missingWordAt(d, r, s, a));
    if (q == null) continue;
    if (q.ask.startsWith('ما الكلمة الناقصة')) words++;
    out.add(q);
  }
  return out;
}

/// «اختبر ما قرأت»: questions from the mushaf pages the reading log says were read today or this week.
class ReadQuizScreen extends StatefulWidget {
  const ReadQuizScreen({super.key});
  @override
  State<ReadQuizScreen> createState() => _ReadQuizScreenState();
}

class _ReadQuizScreenState extends State<ReadQuizScreen> {
  SurahData? data;
  Map log = {};
  bool week = false;
  Set<int> pages = {};
  List<SurahQuestion> first = [];

  @override
  void initState() {
    super.initState();
    Future.wait([SurahData.load(), Store.get<Map>('pagesRead', {}), Store.get<bool>('readQuizWeek', false)]).then((v) {
      if (!mounted) return;
      setState(() {
        data = v[0] as SurahData;
        log = v[1] as Map;
        week = v[2] as bool;
        _prepare();
      });
    });
  }

  void _prepare() {
    pages = pagesInScope(log, DateTime.now(), week: week);
    first = readQuestions(data!, math.Random(), pages);
  }

  Widget _chips() => ChipBar<bool>(
        items: const [(false, 'اليوم'), (true, 'آخر ٧ أيام')],
        value: week,
        onChanged: (v) {
          Store.set('readQuizWeek', v);
          setState(() {
            week = v;
            _prepare();
          });
        },
      );

  @override
  Widget build(BuildContext context) {
    final d = data;
    if (d == null) return const LoadingPage(title: 'اختبر ما قرأت');
    if (first.isEmpty) {
      return AppPage(title: 'اختبر ما قرأت', children: [
        HeroBanner(
          kicker: 'من صفحات قراءتك',
          title: 'اختبر ما قرأت',
          subtitle: pages.isEmpty
              ? (week ? 'لم تُسجَّل صفحات قرأتها في آخر ٧ أيام. اقرأ من المصحف ثم عُد لتختبر نفسك.' : 'لم تُسجَّل صفحات قرأتها اليوم. اقرأ من المصحف ثم عُد لتختبر نفسك.')
              : 'ما قرأته قليل ليُسأل عنه. اقرأ صفحة أخرى ثم عُد.',
          icon: Icons.fact_check_rounded,
          colors: G.primary,
        ),
        _chips(),
        AppButton('افتح المصحف', icon: Icons.menu_book_rounded, onPressed: () => go(context, routeFor('/mushaf')!)),
        Text('الصفحات تُسجَّل وأنت تقرأ في مصحف التطبيق.', style: mutedStyle.copyWith(fontSize: 12)),
      ]);
    }
    return QuizPage(
      key: ValueKey('$week-${pages.length}'),
      title: 'اختبر ما قرأت',
      bestKey: 'readQuizBest',
      make: (r) {
        final qs = readQuestions(d, r, pages);
        return qs.isEmpty ? first : qs;
      },
      top: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _chips(),
        const SizedBox(height: S.sm),
        Text('الأسئلة من ${arCount(pages.length, pagesN)} قرأتها ${week ? 'في آخر ٧ أيام' : 'اليوم'}.', style: mutedStyle.copyWith(fontSize: 12.5)),
      ]),
    );
  }
}

// ───────────────────────────── أخطائي ─────────────────────────────

/// «أخطائي»: the questions answered wrongly in the app's quizzes, each with its right answer, and a quiz over
/// them. A question answered right in that quiz leaves the list.
class MistakesScreen extends StatefulWidget {
  const MistakesScreen({super.key});
  @override
  State<MistakesScreen> createState() => _MistakesScreenState();
}

class _MistakesScreenState extends State<MistakesScreen> {
  List<Map<String, dynamic>>? items;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final v = await Mistakes.all();
    if (mounted) setState(() => items = v);
  }

  Future<void> _quiz() async {
    final all = [for (final m in items!) SurahQuestion.fromJson(m)];
    final left = [...all];
    await go(
      context,
      QuizPage(
        title: 'مراجعة أخطائي',
        bestKey: 'mistakesQuizBest',
        logMistakes: false,
        onRight: (q) {
          left.removeWhere((x) => Mistakes.id(x.toJson('')) == Mistakes.id(q.toJson('')));
          Mistakes.remove(q.toJson(''));
        },
        make: (r) => [
          for (final q in ((left.isEmpty ? all : left).toList()..shuffle(r)).take(10))
            SurahQuestion(ask: q.ask, answer: q.answer, options: q.options.toList()..shuffle(r), quran: q.quran, note: q.note, quranOptions: q.quranOptions, wrapOptions: q.wrapOptions),
        ],
      ),
    );
    _load();
  }

  Future<void> _clear() async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('مسح الأخطاء'),
        content: const Text('تُمسح كل الأسئلة المحفوظة هنا. نتائج الاختبارات لا تتأثر.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('امسح')),
        ],
      ),
    );
    if (yes != true) return;
    await Mistakes.clear();
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final l = items;
    if (l == null) return const LoadingPage(title: 'أخطائي');
    return AppPage(title: 'أخطائي', children: [
      HeroBanner(
        kicker: 'راجع ما فاتك',
        title: 'أخطائي',
        subtitle: l.isEmpty ? 'لا أسئلة محفوظة. كل سؤال تخطئ فيه في اختبارات التطبيق يُحفظ هنا لتراجعه.' : 'الأسئلة التي أخطأت فيها، مع الإجابة الصحيحة. أجب عنها صحيحةً في المراجعة لتخرج من القائمة.',
        icon: Icons.rule_rounded,
        colors: G.rose,
        stats: [(l.length, 'سؤال للمراجعة')],
      ),
      if (l.isEmpty)
        AppButton('اختباراتي', icon: Icons.school_rounded, onPressed: () => go(context, routeFor('/my-quizzes')!).then((_) => _load()))
      else ...[
        AppButton('اختبرني فيها', icon: Icons.play_arrow_rounded, onPressed: _quiz),
        for (final m in l)
          AppCard(
            padding: const EdgeInsets.all(S.md),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text('${m['t'] ?? ''}', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5, color: C.primary))),
                Semantics(
                  button: true,
                  label: 'احذف هذا السؤال',
                  child: InkWell(
                    onTap: () => Mistakes.remove(m).then((_) => _load()),
                    borderRadius: BorderRadius.circular(R.sm),
                    child: Padding(padding: const EdgeInsets.all(6), child: Icon(Icons.close_rounded, size: 18, color: C.muted)),
                  ),
                ),
              ]),
              Text('${m['ask'] ?? ''}', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: C.text, height: 1.6)),
              if ((m['quran'] ?? '') != '') Padding(padding: const EdgeInsets.only(top: 4), child: Text('${m['quran']}', style: quranStyle.copyWith(fontSize: 18, height: 1.9))),
              const SizedBox(height: 6),
              Text('الإجابة الصحيحة', style: mutedStyle.copyWith(fontSize: 12)),
              Text('${m['answer'] ?? ''}', style: m['qo'] == true ? quranStyle.copyWith(fontSize: 18, height: 1.9, color: C.primary) : TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5, color: C.primary, height: 1.7)),
            ]),
          ),
        AppButton('امسح الكل', icon: Icons.delete_outline_rounded, outline: true, color: C.danger, onPressed: _clear),
      ],
      Text('تُحفظ آخر ${toAr(Mistakes.keep)} سؤالًا على هاتفك فقط.', style: mutedStyle.copyWith(fontSize: 12)),
    ]);
  }
}
