import 'dart:async';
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
import 'extra_tools.dart' show glossaryQuestions;
import 'life_tools.dart' show namesQuestions;
import 'progress_tools.dart' show MixedData, loadMixedData;
import 'study_tools.dart' show whoQuestions;
import 'surah_tools.dart' show QuizPage, SurahData, SurahFacts, SurahQuestion, surahQuestions;

// ───────────────────────────── صح أم خطأ ─────────────────────────────

const sayTrue = 'صح', sayFalse = 'خطأ';

/// A statement to judge: [shown] puts one of the options of [from] forward as its answer; it is true when
/// that option is the answer.
typedef Claim = ({SurahQuestion shown, SurahQuestion from});

/// Makes a statement out of a question: its answer (true) or one of its wrong options (false), by chance.
Claim claimOf(SurahQuestion q, math.Random r) {
  final wrong = q.options.where((o) => o != q.answer).toList();
  final said = r.nextBool() || wrong.isEmpty ? q.answer : wrong[r.nextInt(wrong.length)];
  final ok = said == q.answer;
  return (
    shown: SurahQuestion(
      ask: q.ask,
      quran: q.quran,
      claim: said,
      answer: ok ? sayTrue : sayFalse,
      options: const [sayTrue, sayFalse],
      note: ok ? q.note : 'الصحيح: ${q.answer}',
    ),
    from: q,
  );
}

/// The questions statements are made from. They are the app's own quiz questions, so a wrong option here is
/// one those quizzes already hold to be wrong. With [glossary] (definitions are long to read) there are ten:
/// four on the surahs, two on the names, two on the glossary, one prophet, one companion. Without it there
/// are forty, for «سباق الدقيقة».
List<SurahQuestion> claimSources(MixedData m, math.Random r, {required bool glossary}) {
  final surahs = surahQuestions(m.d, r), names = namesQuestions(m.names, m.meanings, m.evidence, r);
  final prophets = whoQuestions(m.prophets, r, prophets: true), sahaba = whoQuestions(m.sahaba, r, prophets: false);
  return [
    if (glossary) ...[...surahs.take(4), ...names.take(2), ...glossaryQuestions(m.terms, m.cats, r).take(2), ...prophets.take(1), ...sahaba.take(1)] else ...[...surahs, ...names, ...prophets, ...sahaba],
  ]..shuffle(r);
}

/// «صح أم خطأ»: ten statements made from the app's quiz questions, each to be judged true or false. A wrong
/// judgement keeps the question behind the statement for «أخطائي».
class TrueFalseScreen extends StatefulWidget {
  const TrueFalseScreen({super.key});
  @override
  State<TrueFalseScreen> createState() => _TrueFalseScreenState();
}

class _TrueFalseScreenState extends State<TrueFalseScreen> {
  MixedData? data;
  /// The question behind each statement of the round.
  final _from = <SurahQuestion, SurahQuestion>{};

  @override
  void initState() {
    super.initState();
    loadMixedData().then((v) => mounted ? setState(() => data = v) : null);
  }

  @override
  Widget build(BuildContext context) {
    final m = data;
    if (m == null) return const LoadingPage(title: 'صح أم خطأ');
    return QuizPage(
      title: 'صح أم خطأ',
      bestKey: 'trueFalseBest',
      onWrong: (q) {
        final from = _from[q];
        if (from != null) Mistakes.add(from.toJson('صح أم خطأ'));
      },
      make: (r) {
        final claims = [for (final q in claimSources(m, r, glossary: true)) claimOf(q, r)];
        _from
          ..clear()
          ..addEntries([for (final c in claims) MapEntry(c.shown, c.from)]);
        return [for (final c in claims) c.shown];
      },
      top: Text('تحت كل سؤال جواب معروض: احكم عليه، صحيح هو أم خطأ.', style: mutedStyle.copyWith(fontSize: 12.5)),
    );
  }
}

// ───────────────────────────── سباق الدقيقة ─────────────────────────────

/// «سباق الدقيقة»: as many true-or-false statements as can be judged in sixty seconds. The best count is
/// kept (`minuteRaceBest`); what was judged wrongly is listed at the end and kept for «أخطائي».
class MinuteRaceScreen extends StatefulWidget {
  /// The length of the race in seconds.
  final int seconds;
  /// A fixed source of chance, for tests.
  final math.Random? random;
  const MinuteRaceScreen({super.key, this.seconds = 60, this.random});
  @override
  State<MinuteRaceScreen> createState() => MinuteRaceScreenState();
}

class MinuteRaceScreenState extends State<MinuteRaceScreen> {
  late final math.Random _r = widget.random ?? math.Random();
  MixedData? data;
  Timer? _timer;
  final _queue = <Claim>[];
  /// The statement on screen, while the race runs.
  Claim? now;
  bool running = false, over = false;
  int left = 0, score = 0, answered = 0, best = 0;
  /// Whether the last judgement was right, shown until the next one.
  bool? lastRight;
  final wrongs = <Claim>[];

  @override
  void initState() {
    super.initState();
    Future.wait([loadMixedData(), Store.get<int>('minuteRaceBest', 0)]).then((v) {
      if (!mounted) return;
      setState(() {
        data = v[0] as MixedData;
        best = v[1] as int;
      });
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Claim _nextClaim() {
    if (_queue.isEmpty) _queue.addAll([for (final q in claimSources(data!, _r, glossary: false)) claimOf(q, _r)]);
    return _queue.removeLast();
  }

  void start() {
    _timer?.cancel();
    setState(() {
      _queue.clear();
      wrongs.clear();
      running = true;
      over = false;
      left = widget.seconds;
      score = 0;
      answered = 0;
      lastRight = null;
      now = _nextClaim();
    });
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      if (left <= 1) {
        _finish();
      } else {
        setState(() => left--);
      }
    });
  }

  void _finish() {
    _timer?.cancel();
    QuizLog.add('سباق الدقيقة', answered, score);
    setState(() {
      left = 0;
      running = false;
      over = true;
      now = null;
      if (score > best) {
        best = score;
        Store.set('minuteRaceBest', best);
      }
    });
  }

  void judge(String a) {
    final c = now;
    if (!running || c == null) return;
    final right = a == c.shown.answer;
    right ? HapticFeedback.lightImpact() : HapticFeedback.mediumImpact();
    if (!right) Mistakes.add(c.from.toJson('سباق الدقيقة'));
    setState(() {
      answered++;
      if (right) {
        score++;
      } else {
        wrongs.add(c);
      }
      lastRight = right;
      now = _nextClaim();
    });
  }

  @override
  Widget build(BuildContext context) {
    if (data == null) return const LoadingPage(title: 'سباق الدقيقة');
    final c = now;
    return AppPage(title: 'سباق الدقيقة', children: [
      if (running && c != null) ...[
        Row(children: [
          Icon(Icons.timer_rounded, size: 18, color: left <= 10 ? C.danger : C.primary),
          const SizedBox(width: 6),
          Text('باقٍ ${toAr(left)} ث', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: left <= 10 ? C.danger : C.text)),
          const Spacer(),
          Text('صحيح: ${toAr(score)}', style: TextStyle(color: C.primary, fontWeight: FontWeight.w800)),
        ]),
        LinearProgressIndicator(value: left / widget.seconds, minHeight: 8, borderRadius: BorderRadius.circular(9), backgroundColor: C.border, color: left <= 10 ? C.danger : null),
        Container(
          constraints: const BoxConstraints(minHeight: 190),
          padding: const EdgeInsets.all(S.md),
          decoration: BoxDecoration(color: C.paper, borderRadius: BorderRadius.circular(R.lg), border: Border.all(color: C.border)),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(c.shown.ask, textAlign: TextAlign.center, style: TextStyle(color: C.text, fontWeight: FontWeight.w800, fontSize: 16.5)),
            if (c.shown.quran != null) ...[
              const SizedBox(height: S.sm),
              Text(c.shown.quran!, textAlign: TextAlign.center, style: quranStyle.copyWith(fontSize: 20)),
            ],
            const SizedBox(height: S.sm),
            Text('الجواب المعروض', textAlign: TextAlign.center, style: mutedStyle.copyWith(fontSize: 12)),
            Text(c.shown.claim ?? '', textAlign: TextAlign.center, style: TextStyle(color: C.primary, fontWeight: FontWeight.w800, fontSize: 16, height: 1.7)),
          ]),
        ),
        Row(children: [
          Expanded(child: AppButton(sayTrue, icon: Icons.check_rounded, onPressed: () => judge(sayTrue))),
          const SizedBox(width: S.sm),
          Expanded(child: AppButton(sayFalse, icon: Icons.close_rounded, outline: true, onPressed: () => judge(sayFalse))),
        ]),
        if (lastRight != null)
          Text(
            lastRight! ? 'إجابتك السابقة صحيحة' : 'إجابتك السابقة خطأ',
            textAlign: TextAlign.center,
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: lastRight! ? C.primary : C.danger),
          ),
      ] else ...[
        HeroBanner(
          kicker: over ? 'انتهى الوقت' : 'ستون ثانية',
          title: over ? '${toAr(score)} من ${toAr(answered)}' : 'سباق الدقيقة',
          subtitle: over
              ? (answered == 0 ? 'لم تُجب عن شيء. جرّب مرة أخرى.' : (score == answered ? 'ما شاء الله! كل إجاباتك صحيحة.' : 'راجع ما أخطأت فيه، ثم أعد السباق.'))
              : 'احكم على أكبر عدد من الأجوبة المعروضة، صح أم خطأ، قبل أن تنتهي الدقيقة.',
          icon: Icons.timer_rounded,
          colors: G.gold,
          stats: [if (over) (score, 'إجابة صحيحة'), (best, 'أفضل نتيجة')],
        ),
        AppButton(over ? 'سباق جديد' : 'ابدأ', icon: over ? Icons.refresh_rounded : Icons.play_arrow_rounded, onPressed: start),
        if (over && wrongs.isNotEmpty) ...[
          const SectionTitle('ما أخطأت فيه'),
          for (final w in wrongs)
            AppCard(
              padding: const EdgeInsets.all(S.md),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(w.from.ask, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5, color: C.text, height: 1.6)),
                if (w.from.quran != null) Text(w.from.quran!, style: quranStyle.copyWith(fontSize: 18, height: 1.9)),
                const SizedBox(height: 4),
                // A true answer judged false needs one line; a false one judged true, the answer beside it.
                if (w.shown.claim == w.from.answer)
                  Text('الجواب المعروض صحيح: ${w.from.answer}', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: C.primary, height: 1.6))
                else ...[
                  Text('الجواب المعروض: ${w.shown.claim}', style: mutedStyle.copyWith(fontSize: 12.5)),
                  Text('الصحيح: ${w.from.answer}', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: C.primary, height: 1.6)),
                ],
              ]),
            ),
        ],
        Text('الأسئلة من اختبارات التطبيق: السور، والأسماء الحسنى، والأنبياء والصحابة.', style: mutedStyle.copyWith(fontSize: 12)),
      ],
    ]);
  }
}

// ───────────────────────────── رتّب السور ─────────────────────────────

/// Four surahs for a round of «رتّب السور», in the mushaf's order.
List<SurahFacts> pickSurahs(List<SurahFacts> all, math.Random r, {int size = 4}) => ((all.toList()..shuffle(r)).take(size).toList()..sort((a, b) => a.n.compareTo(b.n)));

/// «رتّب السور»: four surahs, shuffled; tap them in the order they come in the mushaf.
class SurahOrderScreen extends StatefulWidget {
  /// A fixed source of chance, for tests.
  final math.Random? random;
  const SurahOrderScreen({super.key, this.random});
  @override
  State<SurahOrderScreen> createState() => SurahOrderScreenState();
}

class SurahOrderScreenState extends State<SurahOrderScreen> {
  late final math.Random _r = widget.random ?? math.Random();
  List<SurahFacts> all = [];
  /// The round's surahs, first in the mushaf first.
  List<SurahFacts> run = [];
  List<int> order = [];
  int placed = 0, mistakes = 0;
  int? wrong;
  int rounds = 0, streak = 0, best = 0;

  @override
  void initState() {
    super.initState();
    Future.wait([SurahData.load(), Store.get<int>('surahOrderBest', 0)]).then((v) {
      if (!mounted) return;
      setState(() {
        all = (v[0] as SurahData).surahs;
        best = v[1] as int;
        _next();
      });
    });
  }

  void _next() {
    run = pickSurahs(all, _r);
    final o = List.generate(run.length, (i) => i);
    do {
      o.shuffle(_r);
    } while (o.indexed.every((e) => e.$1 == e.$2));
    order = o;
    placed = 0;
    mistakes = 0;
    wrong = null;
  }

  void _tap(int i) {
    if (placed >= run.length || i < placed) return;
    if (i != placed) {
      HapticFeedback.heavyImpact();
      setState(() {
        wrong = i;
        mistakes++;
      });
      return;
    }
    HapticFeedback.selectionClick();
    setState(() {
      wrong = null;
      placed++;
      if (placed == run.length) {
        rounds++;
        streak = mistakes == 0 ? streak + 1 : 0;
        if (streak > best) {
          best = streak;
          Store.set('surahOrderBest', best);
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    if (run.isEmpty) return const LoadingPage(title: 'رتّب السور');
    final done = placed == run.length;
    final cards = done ? List.generate(run.length, (i) => i) : order;
    return AppPage(title: 'رتّب السور', children: [
      HeroBanner(
        kicker: 'ترتيب المصحف',
        title: 'رتّب السور',
        subtitle: 'أربع سور. اضغطها بترتيبها في المصحف، من الأولى إلى الأخيرة.',
        icon: Icons.sort_rounded,
        colors: G.primary,
        stats: [(rounds, 'جولة'), (streak, 'بلا خطأ الآن'), (best, 'أفضل سلسلة')],
      ),
      Row(children: [
        Expanded(child: Text(done ? 'الترتيب الصحيح' : 'أي سورة تأتي أولًا؟', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5, color: C.text))),
        Text('الأخطاء: ${toAr(mistakes)}', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, color: mistakes == 0 ? C.muted : C.danger)),
      ]),
      for (final i in cards)
        Semantics(
          button: !done && i >= placed,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => _tap(i),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: S.md, vertical: 12),
              decoration: BoxDecoration(
                color: i < placed ? C.primarySoft : (wrong == i ? C.roseSoft : C.card),
                borderRadius: BorderRadius.circular(R.md),
                border: Border.all(color: i < placed ? C.primary : (wrong == i ? C.danger : C.border), width: 1.5),
              ),
              child: Row(children: [
                Container(
                  width: 28,
                  height: 28,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: i < placed ? C.primaryFill : null, border: i < placed ? null : Border.all(color: C.border, width: 1.5)),
                  child: i < placed ? Text(toAr(i + 1), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 12.5)) : null,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(run[i].name, style: TextStyle(fontFamily: F.serif, fontWeight: FontWeight.w700, fontSize: 17, color: C.text, height: 1.5)),
                    if (done) Text('السورة رقم ${toAr(run[i].n)} في المصحف', style: mutedStyle.copyWith(fontSize: 12.5, height: 1.5)),
                  ]),
                ),
              ]),
            ),
          ),
        ),
      if (done) ...[
        AppCard(
          color: C.primarySoft,
          padding: const EdgeInsets.all(S.md),
          child: Text(mistakes == 0 ? 'أحسنت! رتّبتها بلا خطأ.' : 'تم الترتيب. رقم كل سورة تحت اسمها.', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5, color: C.text, height: 1.6)),
        ),
        AppButton('جولة جديدة', icon: Icons.refresh_rounded, onPressed: () => setState(_next)),
        AppButton('بطاقات السور', icon: Icons.style_rounded, outline: true, onPressed: () => go(context, routeFor('/surah-cards')!)),
      ] else
        AppButton('سور أخرى', icon: Icons.shuffle_rounded, outline: true, onPressed: () => setState(_next)),
      Text('الترتيب هو ترتيب السور في المصحف.', style: mutedStyle.copyWith(fontSize: 12)),
    ]);
  }
}
