import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';
import '../data/repo.dart';
import '../routes.dart';
import '../services/store.dart';
import '../services/tracker.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../widgets/kids_ui.dart';
import '../widgets/ui.dart';
import 'family_quiz.dart';

/// v1.62.3 (as on the web): «اسأل صديقًا» sends a question with its four choices, not the answer, and a link that
/// opens that very question on the website.
String quizAskText(Map q) => [
      'سؤال من تطبيق «غَرْس» 🌱',
      q['q'],
      for (var i = 0; i < (q['options'] as List).length; i++) '${'أبجد'[i]}) ${q['options'][i]}',
      'تعرف الإجابة؟ جاوب هنا:',
      'https://sadaqa-zeta.vercel.app/quiz?q=${Uri.encodeComponent('${q['id']}')}',
    ].join('\n');

/// v1.62.3 (as on the web): «تحدَّ أصدقاءك» after a round: the score, and a link that opens the same quiz on the
/// website, where a friend can play it without the app.
String quizChallengeText(String title, int score, int total, String topic) => [
      'أجبتُ ${toAr(score)} من ${toAr(total)} في اختبار «$title» على تطبيق «غَرْس» 🌱',
      'هل تستطيع أن تتفوّق عليّ؟ جرّب الاختبار هنا:',
      'https://sadaqa-zeta.vercel.app/quiz/play?topic=${Uri.encodeComponent(topic)}',
    ].join('\n');

const quizTopics = [
  ('quran', 'القرآن الكريم', Icons.menu_book_rounded),
  ('seerah', 'السيرة النبوية', Icons.nightlight_round),
  ('prophets', 'قصص الأنبياء', Icons.star_rounded),
  ('aqeedah', 'العقيدة', Icons.auto_awesome_rounded),
  ('fiqh', 'العبادات', Icons.water_drop_rounded),
  ('sahaba', 'الصحابة', Icons.people_alt_rounded),
  ('history', 'التاريخ الإسلامي', Icons.schedule_rounded),
  ('adhkar', 'الأذكار والأدعية', Icons.favorite_rounded),
  ('akhlaq', 'الآداب والأخلاق', Icons.local_florist_rounded),
  ('hadith', 'الأربعون النووية', Icons.format_quote_rounded),
  ('qstories', 'قصص القرآن', Icons.auto_stories_rounded),
];

/// Same rules as RN `quiz.ts`: 10 points for a right first answer, 2 for trying; answers remembered.
class Quiz {
  static Future<Map<String, dynamic>> stats() async {
    final s = Map<String, dynamic>.from(await Store.get<Map>('quizStats', {'answers': {}, 'points': 0}));
    s['answers'] = Map<String, dynamic>.from(s['answers'] ?? {});
    return s;
  }

  static int correct(Map s) => (s['answers'] as Map).values.where((v) => v == true).length;

  static Future<(bool right, Map<String, dynamic> stats)> record(Map q, int choice, {bool daily = false}) async {
    await Tracker.markActive();
    final s = await stats();
    final right = choice == q['answer'];
    final answers = s['answers'] as Map<String, dynamic>;
    final first = !answers.containsKey(q['id']);
    answers[q['id']] = answers[q['id']] == true || right;
    s['points'] = (s['points'] as num) + (first ? (right ? 10 : 2) : 0);
    if (daily) s['lastDaily'] = dateKey();
    await Store.set('quizStats', s);
    await Store.set('quizCorrect', correct(s)); // read by the journey badges
    return (right, s);
  }

  /// v1.62.3: days counted as the website counts them (from 1 January 1970, by this device's date), so the app and the
  /// site ask the same «سؤال اليوم» and a friend sent there finds the same one.
  static Map questionOfDay(List all, [DateTime? now]) {
    final d = now ?? DateTime.now();
    final day = DateTime.utc(d.year, d.month, d.day).difference(DateTime.utc(1970)).inDays;
    return all[(day * 13) % all.length];
  }

  static List round(List all, String topic, Map s, [int n = 10]) {
    final pool = [for (final q in all) if (topic == 'all' || q['topic'] == topic) q]..shuffle();
    final answers = s['answers'] as Map;
    return [...pool.where((q) => !answers.containsKey(q['id'])), ...pool.where((q) => answers.containsKey(q['id']))].take(n).toList();
  }
}

class QuizScreen extends StatefulWidget {
  const QuizScreen({super.key});
  @override
  State<QuizScreen> createState() => _QuizScreenState();
}

class _QuizScreenState extends State<QuizScreen> {
  List all = [];
  Map<String, dynamic>? s;
  int? picked;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final a = await Repo.quiz();
    final st = await Quiz.stats();
    if (mounted) setState(() => (all = a, s = st, picked = st['lastDaily'] == dateKey() ? -1 : null));
  }

  @override
  Widget build(BuildContext context) {
    final st = s;
    if (st == null || all.isEmpty) return const LoadingPage();
    final q = Quiz.questionOfDay(all);
    final opts = q['options'] as List;
    final answered = picked != null;
    return AppPage(title: 'سؤال اليوم', children: [
      HeroBanner(
        kicker: 'تعلّم وأنت تلعب',
        title: arCount((st['points'] as num).toInt(), pointsN),
        icon: Icons.local_library_rounded,
        stats: [(Quiz.correct(st), 'صحيحة'), ((st['answers'] as Map).length, 'إجابة'), (all.length, 'سؤال')],
      ),
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('✨ سؤال اليوم', style: TextStyle(color: C.gold, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text(q['q'], style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 17, height: 1.7)),
          const SizedBox(height: S.sm),
          for (var k = 0; k < opts.length; k++)
            _Option(
              label: 'أبجد'[k],
              text: opts[k],
              state: !answered ? 0 : (k == q['answer'] ? 1 : (k == picked ? 2 : 0)),
              onTap: answered
                  ? null
                  : () async {
                      final r = await Quiz.record(q, k, daily: true);
                      HapticFeedback.mediumImpact();
                      setState(() => (picked = k, s = r.$2));
                    },
            ),
          if (answered && q['explain'] != null) Padding(padding: const EdgeInsets.only(top: S.sm), child: Text(q['explain'], style: mutedStyle.copyWith(fontSize: 14))),
          if (picked == -1) Text('أجبت عن سؤال اليوم — عُد غدًا لسؤال جديد', style: mutedStyle),
          if (answered) ...[
            const SizedBox(height: S.sm),
            AppButton('اسأل صديقًا', icon: Icons.share_rounded, outline: true, onPressed: () => SharePlus.instance.share(ShareParams(text: quizAskText(q)))),
          ],
        ]),
      ),
      const SectionTitle('اختبر نفسك'),
      AppCard(
        color: C.primaryFill,
        onTap: () async {
          await go(context, QuizPlayScreen(topic: 'all', title: 'جولة متنوعة'));
          _load();
        },
        child: Row(children: [
          const Icon(Icons.shuffle_rounded, color: Colors.white),
          const SizedBox(width: S.md),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('جولة متنوعة', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 17)), Text('${toAr(10)} أسئلة من كل الأبواب', style: const TextStyle(color: C.onPrimaryMuted))])),
          const Icon(Icons.chevron_right_rounded, color: Colors.white),
        ]),
      ),
      AppCard(
        color: const Color(0xFF5468C4),
        onTap: () => go(context, const FamilyQuizScreen()),
        child: const Row(children: [
          Icon(Icons.groups_rounded, color: Colors.white),
          SizedBox(width: S.md),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('تحدي العائلة', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 17)), Text('من ٢ إلى ٤ لاعبين بالدور على هاتف واحد', style: TextStyle(color: C.onFillSoft))])),
          Icon(Icons.chevron_right_rounded, color: Colors.white),
        ]),
      ),
      TileGrid([
        for (final (id, title, icon) in quizTopics)
          Tile(
            icon: icon,
            label: title,
            onTap: () async {
              await go(context, QuizPlayScreen(topic: id, title: title));
              _load();
            },
          ),
      ]),
    ]);
  }
}

class _Option extends StatelessWidget {
  final String label, text;
  final int state; // 0 neutral, 1 right, 2 wrong
  final VoidCallback? onTap;
  const _Option({required this.label, required this.text, required this.state, this.onTap});
  @override
  Widget build(BuildContext context) => AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        margin: const EdgeInsets.only(bottom: 8),
        decoration: BoxDecoration(
          color: state == 1 ? C.primarySoft : (state == 2 ? C.roseSoft : C.bg),
          borderRadius: BorderRadius.circular(R.md),
          border: Border.all(color: state == 1 ? C.primary : (state == 2 ? C.rose : C.border)),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(R.md),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: S.md, vertical: 12),
            child: Row(children: [
              Container(width: 28, height: 28, alignment: Alignment.center, decoration: BoxDecoration(color: C.goldSoft, shape: BoxShape.circle), child: Text(label, style: TextStyle(color: C.primary, fontWeight: FontWeight.w700))),
              const SizedBox(width: S.md),
              Expanded(child: Text(text, style: const TextStyle(fontSize: 15.5))),
              if (state == 1) Icon(Icons.check_circle_rounded, color: C.primary),
              if (state == 2) Icon(Icons.cancel_rounded, color: C.rose),
            ]),
          ),
        ),
      );
}

class QuizPlayScreen extends StatefulWidget {
  final String topic, title;
  const QuizPlayScreen({super.key, required this.topic, required this.title});
  @override
  State<QuizPlayScreen> createState() => _QuizPlayScreenState();
}

class _QuizPlayScreenState extends State<QuizPlayScreen> {
  List round = [];
  int i = 0, score = 0;
  int? picked;
  Map<String, dynamic>? s;

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    final all = await Repo.quiz();
    final st = await Quiz.stats();
    if (mounted) setState(() => (round = Quiz.round(all, widget.topic, st), s = st, i = 0, score = 0, picked = null));
  }

  @override
  Widget build(BuildContext context) {
    if (round.isEmpty) return const LoadingPage();
    if (i >= round.length) {
      return AppPage(title: widget.title, children: [
        HeroBanner(title: 'أجبت ${toAr(score)} من ${toAr(round.length)}', subtitle: 'رصيدك: ${arCount(((s?['points'] ?? 0) as num).toInt(), pointsN)}', icon: Icons.emoji_events_rounded, colors: score >= round.length * 0.7 ? G.gold : G.primary),
        AppButton('جولة جديدة', icon: Icons.refresh_rounded, onPressed: _start),
        AppButton('تحدَّ أصدقاءك', icon: Icons.share_rounded, outline: true, onPressed: () => SharePlus.instance.share(ShareParams(text: quizChallengeText(widget.title, score, round.length, widget.topic)))),
      ]);
    }
    final q = round[i];
    final opts = q['options'] as List;
    return AppPage(title: widget.title, children: [
      LinearProgressIndicator(value: (i + 1) / round.length, color: C.gold, backgroundColor: C.goldSoft, minHeight: 6, borderRadius: BorderRadius.circular(99)),
      Text('السؤال ${toAr(i + 1)} من ${toAr(round.length)}', style: mutedStyle),
      AppCard(child: Text(q['q'], style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 18, height: 1.7))),
      for (var k = 0; k < opts.length; k++)
        _Option(
          label: 'أبجد'[k],
          text: opts[k],
          state: picked == null ? 0 : (k == q['answer'] ? 1 : (k == picked ? 2 : 0)),
          onTap: picked != null
              ? null
              : () async {
                  final r = await Quiz.record(q, k);
                  HapticFeedback.mediumImpact();
                  setState(() => (picked = k, s = r.$2, score = score + (r.$1 ? 1 : 0)));
                },
        ),
      if (picked != null) ...[
        if (q['explain'] != null) AppCard(color: C.goldSoft, child: Text(q['explain'], style: bodyStyle.copyWith(fontSize: 14.5))),
        AppButton(i == round.length - 1 ? 'النتيجة' : 'التالي', onPressed: () {
          setState(() => (i++, picked = null));
          if (i >= round.length && score >= round.length * 0.7) {
            celebrate(context, title: score == round.length ? 'العلامة الكاملة!' : 'ما شاء الله!', message: 'أجبتَ ${toAr(score)} من ${toAr(round.length)} إجابات صحيحة، زادك الله علمًا.', stars: score == round.length ? 3 : 2, button: 'الحمد لله');
          }
        }),
      ],
    ]);
  }
}
