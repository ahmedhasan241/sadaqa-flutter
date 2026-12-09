import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import '../routes.dart';
import '../services/mistakes.dart';
import '../services/prayer.dart' show gregMonths, weekdays;
import '../services/quiz_log.dart';
import '../services/store.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../widgets/ui.dart';
import 'review_tools.dart' show ScopedAyahQuiz;
import 'surah_tools.dart' show SurahData, SurahFacts, SurahQuestion;

// ───────────────────────────── خاتمة الآية ─────────────────────────────

final _letters = RegExp('[ء-يٱ]');
final _notLetters = RegExp('[^ء-يٱ]');
String _bare(String s) => s.replaceAll(_notLetters, '').replaceAll('ٱ', 'ا');

/// The ayah cut in two at a word, its opening and its ending, or null when it has fewer than four words. With
/// an odd number of words the opening has the one more. A stop mark between the two stays with the opening.
(String, String)? ayahHalves(String text) {
  final tokens = text.split(' ');
  final words = [
    for (var i = 0; i < tokens.length; i++)
      if (_letters.hasMatch(tokens[i])) i,
  ];
  if (words.length < 4) return null;
  final cut = words[(words.length + 1) ~/ 2];
  return (tokens.take(cut).join(' '), tokens.skip(cut).join(' '));
}

/// The opening of the ayah, asking how it ends, with the endings of three ayahs near it in the surah to choose
/// from; or null when the ayah does not suit: too short or too long, or another ayah of the surah opens with
/// the same words (it would have two endings).
SurahQuestion? ayahEndingAt(SurahData d, math.Random r, SurahFacts s, int a) {
  final texts = [for (var x = 1; x <= s.ayahs; x++) d.ayah(s.n, x)?.$2 ?? ''];
  if (a < 1 || a > s.ayahs) return null;
  final text = texts[a - 1];
  final halves = text.isEmpty || text.length > 140 ? null : ayahHalves(text);
  if (halves == null) return null;
  final opening = _bare(halves.$1), ending = _bare(halves.$2);
  for (var x = 1; x <= s.ayahs; x++) {
    if (x != a && _bare(texts[x - 1]).startsWith(opening)) return null;
  }
  // Wrong options: the endings of the nearest other ayahs, which is where a slip of memory lands.
  final near = List.generate(s.ayahs, (i) => i + 1)..sort((x, y) => (x - a).abs().compareTo((y - a).abs()));
  final others = <String, String>{};
  for (final x in near) {
    if (x == a || others.length == 6) continue;
    final h = texts[x - 1].length > 140 ? null : ayahHalves(texts[x - 1]);
    if (h != null && _bare(h.$2) != ending) others.putIfAbsent(_bare(h.$2), () => h.$2);
  }
  if (others.length < 3) return null;
  final wrong = (others.values.toList()..shuffle(r)).take(3);
  return SurahQuestion(
    ask: 'بماذا تنتهي هذه الآية من سورة ${s.short}؟',
    quran: '${halves.$1} …',
    answer: halves.$2,
    options: [halves.$2, ...wrong]..shuffle(r),
    note: 'هي الآية ${toAr(a)} من سورة ${s.short}.',
    quranOptions: true,
    wrapOptions: true,
  );
}

/// «خاتمة الآية»: ten ayahs, each shown without its ending, with four endings of its surah to choose from. With
/// [juzAmma] the ayahs come from the last juz' only.
List<SurahQuestion> ayahEndingQuestions(SurahData d, math.Random r, {required bool juzAmma}) {
  final pool = d.surahs.where((s) => !juzAmma || s.n >= 78).toList();
  final out = <SurahQuestion>[];
  final seen = <int>{};
  for (var tries = 0; out.length < 10 && tries < 3000; tries++) {
    final s = pool[r.nextInt(pool.length)];
    final a = 1 + r.nextInt(s.ayahs);
    if (seen.contains(s.n * 1000 + a)) continue;
    final q = ayahEndingAt(d, r, s, a);
    if (q == null) continue;
    seen.add(s.n * 1000 + a);
    out.add(q);
  }
  return out;
}

class AyahEndingScreen extends StatelessWidget {
  const AyahEndingScreen({super.key});
  @override
  Widget build(BuildContext context) => ScopedAyahQuiz(
        title: 'خاتمة الآية',
        scopeKey: 'ayahEndingAmma',
        bestKey: 'ayahEndingBest',
        make: (d, r, amma) => ayahEndingQuestions(d, r, juzAmma: amma),
      );
}

// ───────────────────────────── سجلّ الاختبارات ─────────────────────────────

/// A day of the quiz log: quizzes finished, questions answered, answered right, and the quizzes' titles.
typedef DayActivity = ({String day, int quizzes, int asked, int right, List<String> titles});

DayActivity dayActivity(Map log, String day) {
  final d = log[day] is Map ? log[day] as Map : const {};
  int n(String k) => (d[k] as num?)?.toInt() ?? 0;
  return (day: day, quizzes: n('n'), asked: n('q'), right: n('r'), titles: [for (final t in (d['t'] as List? ?? const [])) '$t']);
}

/// The quiz log summed up: the seven days that end today (oldest first), the totals of every day kept, the
/// days with something answered, and the day with most questions (the later of two equal days).
typedef Activity = ({List<DayActivity> week, int quizzes, int asked, int right, int activeDays, DayActivity? best});

Activity activityOf(Map log, DateTime now) {
  final week = [for (var i = 6; i >= 0; i--) dayActivity(log, dateKey(DateTime(now.year, now.month, now.day - i)))];
  var quizzes = 0, asked = 0, right = 0, active = 0;
  DayActivity? best;
  for (final k in log.keys.map((k) => '$k').toList()..sort()) {
    final d = dayActivity(log, k);
    if (d.asked <= 0) continue;
    quizzes += d.quizzes;
    asked += d.asked;
    right += d.right;
    active++;
    if (best == null || d.asked >= best.asked) best = d;
  }
  return (week: week, quizzes: quizzes, asked: asked, right: right, activeDays: active, best: best);
}

/// The share of [asked] that is [right], as a whole percent.
int percent(int right, int asked) => asked <= 0 ? 0 : (right * 100 / asked).round();

/// "2026-12-09" → «٩ ديسمبر».
String dayLabel(String day) {
  final d = DateTime.parse(day);
  return '${toAr(d.day)} ${gregMonths[d.month - 1]}';
}

/// «سجلّ الاختبارات»: what was answered in the quizzes in the last seven days and in all the days kept.
class QuizActivityScreen extends StatefulWidget {
  /// The day it is, for tests.
  final DateTime? now;
  const QuizActivityScreen({super.key, this.now});
  @override
  State<QuizActivityScreen> createState() => _QuizActivityScreenState();
}

class _QuizActivityScreenState extends State<QuizActivityScreen> {
  Activity? data;

  @override
  void initState() {
    super.initState();
    QuizLog.all().then((log) => mounted ? setState(() => data = activityOf(log, widget.now ?? DateTime.now())) : null);
  }

  @override
  Widget build(BuildContext context) {
    final a = data;
    if (a == null) return const LoadingPage(title: 'سجلّ الاختبارات');
    final today = a.week.last;
    final weekAsked = a.week.fold<int>(0, (s, d) => s + d.asked), weekRight = a.week.fold<int>(0, (s, d) => s + d.right);
    final most = a.week.fold<int>(1, (m, d) => math.max(m, d.asked));
    return AppPage(title: 'سجلّ الاختبارات', children: [
      HeroBanner(
        kicker: 'آخر سبعة أيام',
        title: 'سجلّ الاختبارات',
        subtitle: weekAsked == 0
            ? 'لم تُجب عن أسئلة في هذه الأيام السبعة. ابدأ بتحدي اليوم.'
            : 'الأسئلة: ${toAr(weekAsked)}، الصحيح منها: ${toAr(weekRight)} (${toAr(percent(weekRight, weekAsked))}٪)',
        icon: Icons.insights_rounded,
        colors: G.dusk,
        stats: [(today.asked, 'أسئلة اليوم'), (weekAsked, 'أسئلة الأسبوع'), (a.week.where((d) => d.asked > 0).length, 'أيام نشطة')],
      ),
      const SectionTitle('الأسبوع'),
      AppCard(
        padding: const EdgeInsets.fromLTRB(S.sm, S.md, S.sm, S.sm),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            for (final d in a.week)
              Expanded(
                child: Semantics(
                  label: '${dayLabel(d.day)}: الأسئلة ${toAr(d.asked)}، الصحيح ${toAr(d.right)}',
                  child: ExcludeSemantics(
                    child: Column(children: [
                      Text(d.asked > 0 ? toAr(d.asked) : '', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 11.5, color: C.text)),
                      const SizedBox(height: 4),
                      // The whole bar is the questions answered; its filled part, those answered right.
                      Container(
                        width: 22,
                        height: d.asked > 0 ? math.max(8, 84 * d.asked / most) : 4,
                        clipBehavior: Clip.antiAlias,
                        alignment: Alignment.bottomCenter,
                        decoration: BoxDecoration(color: C.border, borderRadius: BorderRadius.circular(6)),
                        child: FractionallySizedBox(heightFactor: d.asked > 0 ? d.right / d.asked : 0, widthFactor: 1, child: const ColoredBox(color: C.primaryFill)),
                      ),
                      const SizedBox(height: 6),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          weekdays[DateTime.parse(d.day).weekday % 7],
                          maxLines: 1,
                          style: TextStyle(fontSize: 10.5, fontWeight: d.day == today.day ? FontWeight.w800 : FontWeight.w500, color: d.day == today.day ? C.primary : C.muted),
                        ),
                      ),
                    ]),
                  ),
                ),
              ),
          ]),
          const SizedBox(height: S.sm),
          Text('طول العمود عدد الأسئلة، والجزء الملوّن منه ما أصبت فيه.', style: mutedStyle.copyWith(fontSize: 12)),
        ]),
      ),
      const SectionTitle('اليوم'),
      AppCard(
        padding: const EdgeInsets.all(S.md),
        child: Text(
          today.titles.isEmpty ? 'لم تُنهِ اختبارًا اليوم بعد.' : today.titles.join('، '),
          style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5, color: C.text, height: 1.7),
        ),
      ),
      const SectionTitle('المجموع'),
      AppCard(
        padding: const EdgeInsets.all(S.md),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _line('اختبارات أنهيتها', toAr(a.quizzes)),
          _line('أسئلة أجبت عنها', toAr(a.asked)),
          _line('إجابات صحيحة', a.asked == 0 ? toAr(0) : '${toAr(a.right)} (${toAr(percent(a.right, a.asked))}٪)'),
          _line('أيام أجبت فيها', toAr(a.activeDays)),
          if (a.best != null) _line('أنشط يوم', '${dayLabel(a.best!.day)} (${toAr(a.best!.asked)})'),
        ]),
      ),
      AppButton('مراجعتي اليوم', icon: Icons.checklist_rounded, onPressed: () => go(context, routeFor('/today-review')!)),
      AppButton('اختباراتي', icon: Icons.school_rounded, outline: true, onPressed: () => go(context, routeFor('/my-quizzes')!)),
      Text('يُحسب ما تُنهيه من الاختبارات ذات الأسئلة، وتحدي اليوم، وسباق الدقيقة. السجل يحفظ آخر ٩٠ يومًا على هاتفك فقط.', style: mutedStyle.copyWith(fontSize: 12)),
    ]);
  }

  Widget _line(String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(children: [
          Expanded(child: Text(label, style: TextStyle(fontSize: 14.5, color: C.text, height: 1.6))),
          Text(value, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5, color: C.primary)),
        ]),
      );
}

// ───────────────────────────── مراجعتي اليوم ─────────────────────────────

/// A step of the day's review: where it opens, whether it is done today, and a line about it.
typedef ReviewStep = ({String title, String route, IconData icon, bool done, String note});

/// The four steps of «مراجعتي اليوم», from what the day's quiz log ([today]), the kept daily challenge, the
/// number of questions in «أخطائي» and the mushaf pages read today say.
List<ReviewStep> reviewSteps({required DayActivity today, required Map challenge, required int mistakes, required int pagesToday}) {
  final qs = challenge['d'] == today.day ? (challenge['qs'] as List? ?? const []) : const [];
  final picks = challenge['d'] == today.day ? (challenge['picks'] as List? ?? const []) : const [];
  final challengeDone = qs.isNotEmpty && picks.length >= qs.length;
  final score = [for (var i = 0; i < qs.length && i < picks.length; i++) if (qs[i] is Map && picks[i] == (qs[i] as Map)['answer']) 1].length;
  final reviewed = today.titles.contains('مراجعة أخطائي'), read = today.titles.contains('اختبر ما قرأت'), mixed = today.titles.contains('الاختبار المنوّع');
  return [
    (
      title: 'تحدي اليوم',
      route: '/daily-challenge',
      icon: Icons.today_rounded,
      done: challengeDone,
      note: challengeDone ? 'أنجزته: ${toAr(score)} من ${toAr(qs.length)}' : 'خمسة أسئلة تتجدد كل يوم',
    ),
    (
      title: 'أخطائي',
      route: '/mistakes',
      icon: Icons.rule_rounded,
      done: mistakes == 0 || reviewed,
      note: mistakes == 0 ? 'لا أخطاء محفوظة' : (reviewed ? 'راجعتها اليوم، والباقي: ${toAr(mistakes)}' : 'أسئلة تنتظر المراجعة: ${toAr(mistakes)}'),
    ),
    (
      title: 'اختبر ما قرأت',
      route: '/read-quiz',
      icon: Icons.fact_check_rounded,
      done: read,
      note: read ? 'اختبرت نفسك فيما قرأت' : (pagesToday == 0 ? 'لم تسجّل قراءة في المصحف اليوم' : 'صفحات قرأتها اليوم: ${toAr(pagesToday)}'),
    ),
    (
      title: 'الاختبار المنوّع',
      route: '/mixed-quiz',
      icon: Icons.shuffle_rounded,
      done: mixed,
      note: mixed ? 'أنهيته اليوم' : 'عشرة أسئلة من اختبارات التطبيق كلها',
    ),
  ];
}

/// «مراجعتي اليوم»: four short steps for the day, each ticked once it is done today. Coming back from a step
/// reads the day again.
class TodayReviewScreen extends StatefulWidget {
  /// The day it is, for tests.
  final DateTime? now;
  const TodayReviewScreen({super.key, this.now});
  @override
  State<TodayReviewScreen> createState() => TodayReviewScreenState();
}

class TodayReviewScreenState extends State<TodayReviewScreen> {
  List<ReviewStep>? steps;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    final day = dateKey(widget.now ?? DateTime.now());
    final v = await Future.wait([QuizLog.all(), Store.get<Map>('dailyChallenge', {}), Mistakes.all(), Store.get<Map>('pagesRead', {})]);
    if (!mounted) return;
    setState(() => steps = reviewSteps(
          today: dayActivity(v[0] as Map, day),
          challenge: v[1] as Map,
          mistakes: (v[2] as List).length,
          pagesToday: (((v[3] as Map)[day] as List?) ?? const []).toSet().length,
        ));
  }

  @override
  Widget build(BuildContext context) {
    final s = steps;
    if (s == null) return const LoadingPage(title: 'مراجعتي اليوم');
    final done = s.where((x) => x.done).length;
    return AppPage(title: 'مراجعتي اليوم', children: [
      HeroBanner(
        kicker: 'خطوات اليوم',
        title: 'مراجعتي اليوم',
        subtitle: done == s.length ? 'ما شاء الله! أتممت خطوات اليوم كلها.' : 'أربع خطوات قصيرة تراجع بها ما تعلّمت. ابدأ بما تحب.',
        icon: Icons.checklist_rounded,
        colors: G.primary,
        stats: [(done, 'خطوات أنجزتها'), (s.length - done, 'خطوات باقية')],
      ),
      for (final x in s)
        AppCard(
          onTap: () => go(context, routeFor(x.route)!).then((_) => load()),
          padding: const EdgeInsets.symmetric(horizontal: S.md, vertical: 14),
          child: Row(children: [
            Icon(x.done ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded, color: x.done ? C.primary : C.muted, size: 24),
            const SizedBox(width: 12),
            Icon(x.icon, color: C.gold, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(x.title, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5, color: C.text)),
                Text(x.note, style: x.done ? TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5, color: C.primary, height: 1.6) : mutedStyle.copyWith(fontSize: 12.5, height: 1.6)),
              ]),
            ),
            Icon(Icons.chevron_left_rounded, color: C.muted),
          ]),
        ),
      AppButton('سجلّ الاختبارات', icon: Icons.insights_rounded, outline: true, onPressed: () => go(context, routeFor('/quiz-activity')!)),
      Text('تُحسب الخطوة منجزة حين تُنهي اختبارها اليوم. كل شيء محفوظ على هاتفك فقط.', style: mutedStyle.copyWith(fontSize: 12)),
    ]);
  }
}
