import 'dart:math' as math;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../routes.dart';
import '../services/mistakes.dart';
import '../services/quiz_log.dart';
import '../services/store.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../widgets/ui.dart';
import 'progress_tools.dart' show MixedData, loadMixedData, mixedQuestions;
import 'review_tools.dart' show ScopedAyahQuiz;
import 'surah_tools.dart' show QuestionView, SurahData, SurahFacts, SurahQuestion;

// ───────────────────────────── مِن أي سورة؟ ─────────────────────────────

final _notLetters = RegExp('[^ء-يٱ]');
String _bare(String s) => s.replaceAll(_notLetters, '').replaceAll('ٱ', 'ا');

final _counts = Expando<Map<String, int>>();

/// The ayah's words (letters only) come once in the mushaf.
bool onceInMushaf(SurahData d, String text) => ayahCounts(d)[_bare(text)] == 1;

/// How many ayahs of the mushaf have each text (letters only).
Map<String, int> ayahCounts(SurahData d) => _counts[d] ??= () {
      final out = <String, int>{};
      for (final s in d.surahs) {
        for (var a = 1; a <= s.ayahs; a++) {
          final b = _bare(d.ayah(s.n, a)?.$2 ?? '');
          out[b] = (out[b] ?? 0) + 1;
        }
      }
      return out;
    }();

/// Three surahs to offer against [s]: of the eight nearest to it in the mushaf ([from] is the first surah
/// that may be offered).
List<SurahFacts> nearSurahs(List<SurahFacts> all, math.Random r, SurahFacts s, {int from = 1}) {
  final near = all.where((o) => o.n != s.n && o.n >= from).toList()..sort((x, y) => (x.n - s.n).abs().compareTo((y.n - s.n).abs()));
  return (near.take(8).toList()..shuffle(r)).take(3).toList();
}

/// The ayah, asking which surah it is from, or null when it does not suit: too long, or found more than once
/// in the mushaf (the same words in two surahs have two answers).
SurahQuestion? whichSurahAt(SurahData d, math.Random r, SurahFacts s, int a, {required bool juzAmma}) {
  final text = d.ayah(s.n, a)?.$2;
  if (text == null || text.isEmpty || text.length > 140 || ayahCounts(d)[_bare(text)] != 1) return null;
  return SurahQuestion(
    ask: 'من أي سورة هذه الآية؟',
    quran: text,
    answer: s.short,
    options: [s.short, for (final o in nearSurahs(d.surahs, r, s, from: juzAmma ? 78 : 1)) o.short]..shuffle(r),
    note: 'سورة ${s.short}، آية ${toAr(a)}',
  );
}

/// «مِن أي سورة؟»: ten ayahs of ten surahs, each asking which surah it is from, with four surahs that are near
/// each other in the mushaf to choose from. With [juzAmma] all of it is from the last juz'.
List<SurahQuestion> whichSurahQuestions(SurahData d, math.Random r, {required bool juzAmma}) {
  final out = <SurahQuestion>[];
  for (final s in d.surahs.where((s) => !juzAmma || s.n >= 78).toList()..shuffle(r)) {
    if (out.length == 10) break;
    for (final a in List.generate(s.ayahs, (i) => i + 1)..shuffle(r)) {
      final q = whichSurahAt(d, r, s, a, juzAmma: juzAmma);
      if (q != null) {
        out.add(q);
        break;
      }
    }
  }
  return out;
}

class WhichSurahScreen extends StatelessWidget {
  const WhichSurahScreen({super.key});
  @override
  Widget build(BuildContext context) => ScopedAyahQuiz(
        title: 'مِن أي سورة؟',
        scopeKey: 'whichSurahAmma',
        bestKey: 'whichSurahBest',
        make: (d, r, amma) => whichSurahQuestions(d, r, juzAmma: amma),
      );
}

// ───────────────────────────── تحدي اليوم ─────────────────────────────

/// How many questions a day's challenge has.
const challengeSize = 5;

/// The days «تحدي اليوم» was done on: the last one, the run of days in a row that ends on it, the longest run
/// ever, and how many days in all.
typedef ChallengeRun = ({String last, int run, int best, int days});

ChallengeRun challengeRunOf(Map m) => (
      last: '${m['last'] ?? ''}',
      run: (m['run'] as num?)?.toInt() ?? 0,
      best: (m['best'] as num?)?.toInt() ?? 0,
      days: (m['days'] as num?)?.toInt() ?? 0,
    );

String _dayBefore(String day) {
  final d = DateTime.parse(day);
  return dateKey(DateTime(d.year, d.month, d.day - 1));
}

/// The record once [today]'s challenge is done: the run goes on from yesterday, or starts again at one.
ChallengeRun runAfter(ChallengeRun p, String today) {
  if (p.last == today) return p;
  final run = p.last == _dayBefore(today) ? p.run + 1 : 1;
  return (last: today, run: run, best: math.max(p.best, run), days: p.days + 1);
}

/// The run of days as it stands on [today]: it still counts when yesterday was done and today is not yet.
int runNow(ChallengeRun p, String today) => p.last == today || p.last == _dayBefore(today) ? p.run : 0;

/// «تحدي اليوم»: five questions from the app's quizzes, the same all day (kept in `dailyChallenge` with the
/// answers given so far), and new ones the next day. Days done in a row are counted (`dailyChallengeRun`).
class DailyChallengeScreen extends StatefulWidget {
  /// The day it is, for tests.
  final DateTime? now;
  /// A fixed source of chance, for tests.
  final math.Random? random;
  const DailyChallengeScreen({super.key, this.now, this.random});
  @override
  State<DailyChallengeScreen> createState() => DailyChallengeScreenState();
}

class DailyChallengeScreenState extends State<DailyChallengeScreen> {
  late final String today = dateKey(widget.now ?? DateTime.now());
  List<SurahQuestion> qs = [];
  /// The answers given so far, in the order of [qs].
  List<String> picks = [];
  /// The question on screen; past the last one, the day's result.
  int at = 0;
  ChallengeRun run = (last: '', run: 0, best: 0, days: 0);

  int get score => [for (var i = 0; i < picks.length; i++) if (picks[i] == qs[i].answer) 1].length;

  @override
  void initState() {
    super.initState();
    Future.wait([Store.get<Map>('dailyChallenge', {}), Store.get<Map>('dailyChallengeRun', {}), loadMixedData()]).then((v) {
      if (!mounted) return;
      final saved = v[0] as Map;
      setState(() {
        run = challengeRunOf(v[1] as Map);
        final kept = saved['d'] == today ? [for (final q in (saved['qs'] as List? ?? const [])) SurahQuestion.fromJson(q as Map)] : <SurahQuestion>[];
        if (kept.isNotEmpty) {
          qs = kept;
          picks = [for (final p in (saved['picks'] as List? ?? const [])) '$p'].take(qs.length).toList();
        } else {
          qs = mixedQuestions(v[2] as MixedData, widget.random ?? math.Random()).take(challengeSize).toList();
          picks = [];
          _save();
        }
        at = picks.length;
      });
    });
  }

  void _save() => Store.set('dailyChallenge', {'d': today, 'qs': [for (final q in qs) q.toJson('تحدي اليوم')], 'picks': picks});

  void pick(String a) {
    if (at != picks.length || at >= qs.length) return;
    final right = a == qs[at].answer;
    right ? HapticFeedback.lightImpact() : HapticFeedback.mediumImpact();
    if (!right) Mistakes.add(qs[at].toJson('تحدي اليوم'));
    setState(() {
      picks.add(a);
      if (picks.length == qs.length) {
        run = runAfter(run, today);
        Store.set('dailyChallengeRun', {'last': run.last, 'run': run.run, 'best': run.best, 'days': run.days});
        Store.set('dailyChallengeBest', run.best);
        QuizLog.add('تحدي اليوم', qs.length, score, now: widget.now);
      }
    });
    _save();
  }

  @override
  Widget build(BuildContext context) {
    if (qs.isEmpty) return const LoadingPage(title: 'تحدي اليوم');
    final done = at >= qs.length;
    return AppPage(title: 'تحدي اليوم', children: [
      if (done) ...[
        HeroBanner(
          kicker: 'أنجزت تحدي اليوم',
          title: '${toAr(score)} من ${toAr(qs.length)}',
          subtitle: score == qs.length ? 'ما شاء الله! أجبت عنها كلها. عُد غدًا لتحدٍّ جديد.' : 'أحسنت. عُد غدًا لتحدٍّ جديد إن شاء الله.',
          icon: Icons.today_rounded,
          colors: G.primary,
          stats: [(runNow(run, today), 'أيام متتالية'), (run.best, 'أطول سلسلة'), (run.days, 'أيام أنجزتها')],
        ),
        const SectionTitle('أسئلة اليوم'),
        for (var i = 0; i < qs.length; i++) _review(qs[i], picks[i]),
        AppButton('الاختبار المنوّع', icon: Icons.shuffle_rounded, outline: true, onPressed: () => go(context, routeFor('/mixed-quiz')!)),
      ] else ...[
        Text('خمسة أسئلة لهذا اليوم، وتتجدد غدًا. أيامك المتتالية: ${toAr(runNow(run, today))}', style: mutedStyle.copyWith(fontSize: 12.5)),
        Row(children: [
          Text('السؤال ${toAr(at + 1)} من ${toAr(qs.length)}', style: mutedStyle),
          const Spacer(),
          Text('صحيح: ${toAr(score)}', style: TextStyle(color: C.primary, fontWeight: FontWeight.w800)),
        ]),
        LinearProgressIndicator(value: picks.length / qs.length, minHeight: 6, borderRadius: BorderRadius.circular(9)),
        QuestionView(q: qs[at], picked: at < picks.length ? picks[at] : null, onPick: pick),
        if (at < picks.length)
          AppButton(at == qs.length - 1 ? 'النتيجة' : 'السؤال التالي', icon: Icons.arrow_forward_rounded, iconEnd: true, onPressed: () => setState(() => at++)),
      ],
    ]);
  }

  /// A question of the day with the answer given, and the right one when that was wrong.
  Widget _review(SurahQuestion q, String picked) {
    final right = picked == q.answer;
    TextSpan said(String label, String a, Color color) => TextSpan(children: [
          TextSpan(text: label, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, color: color)),
          TextSpan(text: a, style: q.quranOptions ? quranStyle.copyWith(fontSize: 17, color: color) : TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, color: color)),
        ]);
    return AppCard(
      padding: const EdgeInsets.all(S.md),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(right ? Icons.check_circle_rounded : Icons.cancel_rounded, color: right ? C.primary : C.danger, size: 20),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(q.ask, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5, color: C.text, height: 1.6)),
            if (q.quran != null) Text(q.quran!, style: quranStyle.copyWith(fontSize: 18, height: 1.9)),
            const SizedBox(height: 4),
            Text.rich(said('إجابتك: ', picked, right ? C.primary : C.danger), style: const TextStyle(height: 1.7)),
            if (!right) Text.rich(said('الصحيح: ', q.answer, C.primary), style: const TextStyle(height: 1.7)),
          ]),
        ),
      ]),
    );
  }
}

// ───────────────────────────── احزر السورة ─────────────────────────────

/// How many surahs a game of «احزر السورة» has.
const guessRounds = 5;

/// What is told about a surah, from the least telling to the most: all of it counted from the mushaf.
List<String> surahClues(List<SurahFacts> all, SurahFacts s) => [
      'عدد آياتها ${toAr(s.ayahs)}',
      'تبدأ في الجزء ${toAr(s.fromJuz)}',
      'تبدأ في الصفحة ${toAr(s.firstPage)} من المصحف',
      s.n == 1 ? 'هي أول سورة في المصحف' : 'تأتي بعد سورة ${all[s.n - 2].short}',
    ];

/// The points a right guess earns with [shown] clues on screen: four with one clue, one with all four.
int guessPoints(int shown) => 5 - shown;

/// «احزر السورة»: a surah is described one clue at a time; guess it from four surahs that are near each other
/// in the mushaf. The fewer clues asked for, the more points. Five surahs a game; the best total is kept.
class GuessSurahScreen extends StatefulWidget {
  /// A fixed source of chance, for tests.
  final math.Random? random;
  const GuessSurahScreen({super.key, this.random});
  @override
  State<GuessSurahScreen> createState() => GuessSurahScreenState();
}

class GuessSurahScreenState extends State<GuessSurahScreen> {
  late final math.Random _r = widget.random ?? math.Random();
  List<SurahFacts> all = [];
  /// The game's surahs, and the four offered for the one on screen.
  List<SurahFacts> game = [], options = [];
  int at = 0, shown = 1, points = 0, best = 0;
  /// The number of the surah guessed, once a guess is made.
  int? picked;

  bool get over => game.isNotEmpty && at >= game.length;
  SurahFacts get surah => game[at];

  @override
  void initState() {
    super.initState();
    Future.wait([SurahData.load(), Store.get<int>('guessSurahBest', 0)]).then((v) {
      if (!mounted) return;
      setState(() {
        all = (v[0] as SurahData).surahs;
        best = v[1] as int;
        _start();
      });
    });
  }

  void _start() {
    game = (all.toList()..shuffle(_r)).take(guessRounds).toList();
    at = 0;
    points = 0;
    _round();
  }

  void _round() {
    shown = 1;
    picked = null;
    if (at < game.length) options = [surah, ...nearSurahs(all, _r, surah)]..shuffle(_r);
  }

  void guess(SurahFacts o) {
    if (picked != null || over) return;
    final right = o.n == surah.n;
    right ? HapticFeedback.lightImpact() : HapticFeedback.mediumImpact();
    setState(() {
      picked = o.n;
      if (right) points += guessPoints(shown);
      if (at == game.length - 1 && points > best) {
        best = points;
        Store.set('guessSurahBest', best);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    if (game.isEmpty) return const LoadingPage(title: 'احزر السورة');
    final most = guessRounds * guessPoints(1);
    if (over) {
      return AppPage(title: 'احزر السورة', children: [
        HeroBanner(
          kicker: 'النتيجة',
          title: '${toAr(points)} من ${toAr(most)}',
          subtitle: points >= most * 0.6 ? 'ما شاء الله! تعرف سور المصحف جيدًا.' : 'كلما قلّت التلميحات زادت النقاط. جرّب مرة أخرى.',
          icon: Icons.emoji_events_rounded,
          colors: G.gold,
          stats: [(best, 'أفضل نتيجة')],
        ),
        AppButton('لعبة جديدة', icon: Icons.refresh_rounded, onPressed: () => setState(_start)),
        AppButton('بطاقات السور', icon: Icons.style_rounded, outline: true, onPressed: () => go(context, routeFor('/surah-cards')!)),
      ]);
    }
    final s = surah, clues = surahClues(all, s);
    final guessed = picked != null, right = picked == s.n;
    final seen = guessed ? clues.length : shown;
    return AppPage(title: 'احزر السورة', children: [
      Row(children: [
        Text('السورة ${toAr(at + 1)} من ${toAr(game.length)}', style: mutedStyle),
        const Spacer(),
        Text('النقاط: ${toAr(points)}', style: TextStyle(color: C.primary, fontWeight: FontWeight.w800)),
      ]),
      LinearProgressIndicator(value: (at + (guessed ? 1 : 0)) / game.length, minHeight: 6, borderRadius: BorderRadius.circular(9)),
      Container(
        padding: const EdgeInsets.all(S.md),
        decoration: BoxDecoration(color: C.paper, borderRadius: BorderRadius.circular(R.lg), border: Border.all(color: C.border)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('ما السورة؟', textAlign: TextAlign.center, style: TextStyle(color: C.text, fontWeight: FontWeight.w800, fontSize: 16.5)),
          const SizedBox(height: S.sm),
          for (var i = 0; i < seen; i++)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(children: [
                Icon(Icons.lightbulb_rounded, size: 16, color: C.gold),
                const SizedBox(width: 8),
                Expanded(child: Text(clues[i], style: TextStyle(color: C.text, fontWeight: FontWeight.w700, fontSize: 15, height: 1.6))),
              ]),
            ),
          const SizedBox(height: S.sm),
          Text(
            guessed ? (right ? 'أصبت! كسبت ${toAr(guessPoints(shown))} من ٤' : 'الصحيح: سورة ${s.short}') : 'نقاط هذه السورة الآن: ${toAr(guessPoints(shown))}',
            textAlign: TextAlign.center,
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: guessed && !right ? C.danger : C.gold),
          ),
        ]),
      ),
      if (!guessed && shown < clues.length) AppButton('تلميح آخر', icon: Icons.lightbulb_rounded, outline: true, onPressed: () => setState(() => shown++)),
      for (final o in options)
        AppCard(
          onTap: guessed ? null : () => guess(o),
          color: !guessed
              ? null
              : o.n == s.n
                  ? C.primarySoft
                  : o.n == picked
                      ? C.roseSoft
                      : null,
          padding: const EdgeInsets.symmetric(horizontal: S.md, vertical: S.md),
          child: Row(children: [
            Expanded(child: Text(o.short, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16))),
            if (guessed && o.n == s.n) Icon(Icons.check_circle_rounded, color: C.primary),
            if (picked == o.n && o.n != s.n) Icon(Icons.cancel_rounded, color: C.danger),
          ]),
        ),
      if (guessed)
        AppButton(at == game.length - 1 ? 'النتيجة' : 'السورة التالية', icon: Icons.arrow_forward_rounded, iconEnd: true, onPressed: () => setState(() {
              at++;
              _round();
            })),
      Text('التلميحات من المصحف نفسه: عدد الآيات، والجزء، والصفحة، وترتيب السور.', style: mutedStyle.copyWith(fontSize: 12)),
    ]);
  }
}
