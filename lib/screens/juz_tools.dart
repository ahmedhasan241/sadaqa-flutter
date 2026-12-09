import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import '../routes.dart';
import '../services/mistakes.dart';
import '../services/store.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../widgets/ui.dart';
import 'daily_tools.dart' show onceInMushaf;
import 'record_tools.dart' show quizEntries;
import 'revise_tools.dart' show ayahQuestions;
import 'surah_tools.dart' show QuizPage, SurahData, SurahFacts, SurahQuestion;

/// v1.51.0: «اختبر جزءًا», «في أي جزء؟» and «أين أخطئ؟».

// ───────────────────────────── اختبر جزءًا ─────────────────────────────

/// The ayahs of juz' [j] (1 to 30), in the mushaf's order.
List<(SurahFacts, int)> juzAyahs(SurahData d, int j) {
  final from = d.juzStarts.firstWhere((x) => x.$1 == j);
  final to = j < 30 ? d.juzStarts.firstWhere((x) => x.$1 == j + 1) : null;
  final out = <(SurahFacts, int)>[];
  for (final s in d.surahs) {
    if (s.n < from.$3 || (to != null && s.n > to.$3)) continue;
    for (var a = 1; a <= s.ayahs; a++) {
      if (s.n == from.$3 && a < from.$4) continue;
      if (to != null && s.n == to.$3 && a >= to.$4) break;
      out.add((s, a));
    }
  }
  return out;
}

/// Up to ten questions from the ayahs of juz' [j]: a word left out, or the ayah that follows.
List<SurahQuestion> juzTestQuestions(SurahData d, math.Random r, int j) => ayahQuestions(d, r, juzAyahs(d, j));

/// «اختبر جزءًا»: questions from one juz', chosen from the chips or by going to the one before or after. The
/// juz' is remembered (`juzTestJuz`; the last one to begin with).
class JuzTestScreen extends StatefulWidget {
  /// Opens on this juz' (1 to 30) instead of the one remembered.
  final int? juz;
  const JuzTestScreen({super.key, this.juz});
  @override
  State<JuzTestScreen> createState() => JuzTestScreenState();
}

class JuzTestScreenState extends State<JuzTestScreen> {
  SurahData? data;
  int n = 30;

  @override
  void initState() {
    super.initState();
    Future.wait([SurahData.load(), Store.get<num>('juzTestJuz', 30)]).then((v) {
      if (!mounted) return;
      setState(() {
        data = v[0] as SurahData;
        n = (widget.juz ?? (v[1] as num).toInt()).clamp(1, 30);
      });
    });
  }

  void pick(int v) {
    Store.set('juzTestJuz', v);
    setState(() => n = v);
  }

  @override
  Widget build(BuildContext context) {
    final d = data;
    if (d == null) return const LoadingPage(title: 'اختبر جزءًا');
    final start = d.juzStarts.firstWhere((x) => x.$1 == n);
    return QuizPage(
      key: ValueKey(n),
      title: 'اختبر جزءًا',
      bestKey: 'juzTestBest',
      make: (r) => juzTestQuestions(d, r, n),
      top: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        PrevNextBar(
          prevLabel: 'الجزء السابق',
          prevTitle: n > 1 ? 'الجزء ${toAr(n - 1)}' : null,
          onPrev: n > 1 ? () => pick(n - 1) : null,
          nextLabel: 'الجزء التالي',
          nextTitle: n < 30 ? 'الجزء ${toAr(n + 1)}' : null,
          onNext: n < 30 ? () => pick(n + 1) : null,
        ),
        const SizedBox(height: S.sm),
        ChipBar<int>(items: [for (var j = 1; j <= 30; j++) (j, toAr(j))], value: n, onChanged: pick),
        const SizedBox(height: S.sm),
        Text(
          'الأسئلة من الجزء ${toAr(n)}، ويبدأ من سورة ${d.surahs[start.$3 - 1].short}، آية ${toAr(start.$4)} (ص ${toAr(start.$2)}): كلمة ناقصة من آية، أو الآية التي تليها.',
          style: mutedStyle.copyWith(fontSize: 12.5),
        ),
      ]),
    );
  }
}

// ───────────────────────────── في أي جزء؟ ─────────────────────────────

/// The shortest and longest ayah (in letters and marks) «في أي جزء؟» shows.
const whichJuzShortest = 40, whichJuzLongest = 160;

/// The ayahs «في أي جزء؟» may show: of a fitting length, and whose words come once only in the mushaf (an
/// ayah repeated letter for letter, like «وَيَقُولُونَ مَتَىٰ هَٰذَا ٱلْوَعْدُ…», would have more than one right answer).
List<(SurahFacts, int)> whichJuzPool(SurahData d) => [
      for (final s in d.surahs)
        for (var a = 1; a <= s.ayahs; a++)
          if (d.ayah(s.n, a)?.$2 case final text? when text.length >= whichJuzShortest && text.length <= whichJuzLongest && onceInMushaf(d, text)) (s, a),
    ];

/// The answer and three juz' near it (up to four away), in the mushaf's order.
List<int> juzChoices(int answer, math.Random r) {
  final near = [for (var j = answer - 4; j <= answer + 4; j++) if (j >= 1 && j <= 30 && j != answer) j]..shuffle(r);
  return [answer, ...near.take(3)]..sort();
}

String juzLabel(int j) => 'الجزء ${toAr(j)}';

/// Ten ayahs, each asking which juz' it is in, with four juz' to choose from.
List<SurahQuestion> whichJuzQuestions(SurahData d, math.Random r, {List<(SurahFacts, int)>? pool}) {
  final from = [...(pool ?? whichJuzPool(d))]..shuffle(r);
  return [
    for (final (s, a) in from.take(10))
      () {
        final (page, text) = d.ayah(s.n, a)!;
        final j = d.juzOf(s.n, a);
        return SurahQuestion(
          ask: 'في أي جزء هذه الآية؟',
          quran: text,
          answer: juzLabel(j),
          options: [for (final x in juzChoices(j, r)) juzLabel(x)],
          note: '${s.short}، آية ${toAr(a)}، ص ${toAr(page)}',
        );
      }(),
  ];
}

/// «في أي جزء؟»: an ayah is shown, and the juz' it is in is picked from four.
class WhichJuzScreen extends StatefulWidget {
  const WhichJuzScreen({super.key});
  @override
  State<WhichJuzScreen> createState() => _WhichJuzScreenState();
}

class _WhichJuzScreenState extends State<WhichJuzScreen> {
  SurahData? data;
  List<(SurahFacts, int)> pool = [];

  @override
  void initState() {
    super.initState();
    SurahData.load().then((d) {
      if (!mounted) return;
      setState(() {
        data = d;
        pool = whichJuzPool(d);
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final d = data;
    if (d == null) return const LoadingPage(title: 'في أي جزء؟');
    return QuizPage(
      title: 'في أي جزء؟',
      bestKey: 'whichJuzBest',
      make: (r) => whichJuzQuestions(d, r, pool: pool),
      top: Text('تُعرض آية، وعليك أن تعرف الجزء الذي هي فيه من أربعة أجزاء متقاربة.', style: mutedStyle.copyWith(fontSize: 12.5)),
    );
  }
}

// ───────────────────────────── أين أخطئ؟ ─────────────────────────────

/// The kept mistakes of one quiz: its title, how many, and where the quiz opens (null when it is not one of
/// «اختباراتي», e.g. a quiz that was renamed).
typedef MistakeGroup = ({String title, int count, String? route});

/// The kept mistakes by the quiz they were made in, the most first (then by title).
List<MistakeGroup> mistakeGroups(List<Map> mistakes) {
  final counts = <String, int>{};
  for (final m in mistakes) {
    final t = '${m['t'] ?? ''}'.trim();
    if (t.isEmpty) continue;
    counts[t] = (counts[t] ?? 0) + 1;
  }
  final out = [
    for (final e in counts.entries)
      (title: e.key, count: e.value, route: quizEntries.where((q) => q.title == e.key).map((q) => q.route).firstOrNull),
  ];
  return out..sort((a, b) => b.count != a.count ? b.count - a.count : a.title.compareTo(b.title));
}

/// «أين أخطئ؟»: the kept mistakes counted by quiz, so the weakest one shows; a row opens its quiz.
class MistakeMapScreen extends StatefulWidget {
  const MistakeMapScreen({super.key});
  @override
  State<MistakeMapScreen> createState() => MistakeMapScreenState();
}

class MistakeMapScreenState extends State<MistakeMapScreen> {
  List<MistakeGroup>? groups;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final v = await Mistakes.all();
    if (mounted) setState(() => groups = mistakeGroups(v));
  }

  @override
  Widget build(BuildContext context) {
    final g = groups;
    if (g == null) return const LoadingPage(title: 'أين أخطئ؟');
    final total = g.fold<int>(0, (n, x) => n + x.count);
    final top = g.isEmpty ? 0 : g.first.count;
    return AppPage(title: 'أين أخطئ؟', children: [
      HeroBanner(
        kicker: 'من أخطائك المحفوظة',
        title: 'أين أخطئ؟',
        subtitle: g.isEmpty ? 'لا أخطاء محفوظة الآن. ما تخطئ فيه في الاختبارات يظهر هنا.' : 'أكثر أخطائك المحفوظة في «${g.first.title}».',
        icon: Icons.pie_chart_rounded,
        colors: G.rose,
        stats: [(total, 'خطأ محفوظ'), (g.length, 'اختبارات')],
      ),
      for (final x in g)
        AppCard(
          onTap: x.route == null ? null : () => go(context, routeFor(x.route!)!).then((_) => _load()),
          padding: const EdgeInsets.all(S.md),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Expanded(child: Text(x.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: C.text))),
              Text(toAr(x.count), style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: C.primary)),
              if (x.route != null) Icon(Icons.chevron_left_rounded, color: C.muted),
            ]),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(value: x.count / top, minHeight: 8, backgroundColor: C.border, color: x == g.first ? C.roseFill : C.primaryFill),
            ),
          ]),
        ),
      if (g.isNotEmpty) AppButton('راجع أخطائي', icon: Icons.rule_rounded, onPressed: () => go(context, routeFor('/mistakes')!).then((_) => _load())),
      AppButton('اختباراتي', icon: Icons.school_rounded, outline: true, onPressed: () => go(context, routeFor('/my-quizzes')!).then((_) => _load())),
      Text(
        'يُحفظ آخر ${toAr(Mistakes.keep)} سؤالًا أخطأت فيها، والسؤال الذي تجيب عنه صحيحًا في مراجعة «أخطائي» يخرج من القائمة. كل شيء محفوظ على هاتفك فقط.',
        style: mutedStyle.copyWith(fontSize: 12),
      ),
    ]);
  }
}
