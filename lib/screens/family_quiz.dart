import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../data/repo.dart';
import '../services/store.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../widgets/kids_ui.dart';
import '../widgets/motion.dart';
import '../widgets/ui.dart';
import 'quiz.dart' show quizTopics;

/// «تحدي العائلة»: 2–4 players (parents and children) take turns answering questions on one phone;
/// a live scoreboard, then a podium. Questions come from the children's quiz (kids.json) or the
/// main bank (quiz.json, any topic). Player names are remembered (Store `familyNames`).

const _playerColors = [Color(0xFF3A86A8), Color(0xFFD45D79), Color(0xFF3FA37A), Color(0xFFE0893A)];
const _playerIcons = [Icons.face_rounded, Icons.face_3_rounded, Icons.face_6_rounded, Icons.face_4_rounded];

class FamilyQuizScreen extends StatefulWidget {
  final bool kids;
  const FamilyQuizScreen({super.key, this.kids = false});
  @override
  State<FamilyQuizScreen> createState() => _FamilyQuizScreenState();
}

class _FamilyQuizScreenState extends State<FamilyQuizScreen> {
  final names = List.generate(4, (_) => TextEditingController());
  int players = 2, perPlayer = 5;
  late String source = widget.kids ? 'kids' : 'all';

  // Game state: stage 0 = setup, 1 = playing, 2 = results.
  int stage = 0;
  List<Map> qs = [];
  int t = 0;
  List<int> scores = [];
  int? picked;
  bool loading = false;

  @override
  void initState() {
    super.initState();
    Store.get<List>('familyNames', []).then((v) {
      if (!mounted) return;
      for (final (i, n) in v.indexed) {
        if (i < names.length) names[i].text = '$n';
      }
      setState(() => players = v.length.clamp(2, 4));
    });
  }

  @override
  void dispose() {
    for (final c in names) {
      c.dispose();
    }
    super.dispose();
  }

  String _name(int i) => names[i].text.trim().isEmpty ? 'اللاعب ${toAr(i + 1)}' : names[i].text.trim();

  Future<void> _start() async {
    setState(() => loading = true);
    List<Map> pool;
    if (source == 'kids') {
      final k = await Repo.load('kids') as Map;
      pool = ((k['quiz'] as List?) ?? const []).cast<Map>().toList();
    } else {
      final all = await Repo.quiz();
      pool = [for (final q in all) if (source == 'all' || q['topic'] == source) q as Map];
    }
    pool.shuffle();
    final each = (pool.length ~/ players).clamp(1, perPlayer);
    await Store.set('familyNames', [for (var i = 0; i < players; i++) names[i].text.trim()]);
    if (!mounted) return;
    setState(() {
      qs = pool.take(each * players).toList();
      t = 0;
      scores = List.filled(players, 0);
      picked = null;
      stage = 1;
      loading = false;
    });
  }

  void _pick(int k) {
    if (picked != null) return;
    final right = k == ((qs[t]['answer'] as num?)?.toInt() ?? 0);
    right ? HapticFeedback.mediumImpact() : HapticFeedback.heavyImpact();
    setState(() {
      picked = k;
      if (right) scores[t % players]++;
    });
  }

  Future<void> _next() async {
    if (t + 1 < qs.length) {
      setState(() {
        t++;
        picked = null;
      });
      return;
    }
    setState(() => stage = 2);
    final best = scores.reduce((a, b) => a > b ? a : b);
    final winners = [for (var i = 0; i < players; i++) if (scores[i] == best) _name(i)];
    await Future.delayed(const Duration(milliseconds: 300));
    if (!mounted) return;
    await celebrate(context,
        title: winners.length == 1 ? 'الفائز: ${winners.first}!' : 'تعادل! ما شاء الله',
        message: winners.length == 1 ? 'بـ${arCount(best, const Noun('إجابة صحيحة', 'إجابتين صحيحتين', 'إجابات صحيحة', 'إجابة صحيحة'))}. أحسنتم جميعًا!' : '${winners.join(' و')} بنفس النتيجة. أحسنتم جميعًا!',
        stars: 3,
        button: 'رائع!');
  }

  @override
  Widget build(BuildContext context) => switch (stage) {
        1 => _play(),
        2 => _results(),
        _ => _setup(),
      };

  Widget _setup() => AppPage(title: 'تحدي العائلة', children: [
        const KidsHello('تحدي العائلة! كل لاعب يجيب في دوره، ومن يجمع أكثر إجابات صحيحة يفوز. هيا نلعب معًا!'),
        const SectionTitle('كم لاعبًا؟'),
        ChipBar<int>(items: const [(2, 'لاعبان'), (3, '٣ لاعبين'), (4, '٤ لاعبين')], value: players, onChanged: (v) => setState(() => players = v)),
        for (var i = 0; i < players; i++)
          TextField(
            controller: names[i],
            textInputAction: i == players - 1 ? TextInputAction.done : TextInputAction.next,
            maxLength: 20,
            decoration: InputDecoration(
              counterText: '',
              hintText: 'اسم اللاعب ${toAr(i + 1)}',
              filled: true,
              fillColor: C.card,
              prefixIcon: Padding(
                padding: const EdgeInsets.all(8),
                child: CircleAvatar(backgroundColor: _playerColors[i], child: Icon(_playerIcons[i], color: Colors.white)),
              ),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide(color: C.border)),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide(color: C.border)),
              focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide(color: _playerColors[i], width: 2)),
            ),
          ),
        const SectionTitle('من أي الأسئلة؟'),
        ChipBar<String>(
          items: [('kids', 'أسئلة الأطفال'), ('all', 'منوّعة'), for (final (id, title, _) in quizTopics) (id, title)],
          value: source,
          onChanged: (v) => setState(() => source = v),
        ),
        const SectionTitle('أسئلة لكل لاعب'),
        ChipBar<int>(items: [for (final n in const [3, 5, 7]) (n, toAr(n))], value: perPlayer, onChanged: (v) => setState(() => perPlayer = v)),
        const SizedBox(height: S.xs),
        loading ? const Center(child: CircularProgressIndicator()) : KidButton('ابدأ التحدي', icon: Icons.play_arrow_rounded, color: const Color(0xFF5468C4), onTap: _start),
      ]);

  Widget _scoreboard({required int? current}) => Row(children: [
        for (var i = 0; i < players; i++) ...[
          if (i > 0) const SizedBox(width: 6),
          Expanded(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
              decoration: BoxDecoration(
                color: i == current ? _playerColors[i] : _playerColors[i].withValues(alpha: C.dark ? 0.2 : 0.1),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(children: [
                Icon(_playerIcons[i], color: i == current ? Colors.white : _playerColors[i], size: 26),
                Text(_name(i), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5, color: i == current ? Colors.white : C.text)),
                Text(toAr(scores[i]), style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18, color: i == current ? Colors.white : _playerColors[i])),
              ]),
            ),
          ),
        ],
      ]);

  Widget _play() {
    final q = qs[t];
    final p = t % players;
    final color = _playerColors[p];
    final options = ((q['options'] as List?) ?? const []).map((e) => '$e').toList();
    final answer = (q['answer'] as num?)?.toInt() ?? 0;
    final round = t ~/ players + 1, rounds = qs.length ~/ players;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (did, _) async {
        if (did) return;
        final quit = await showDialog<bool>(
          context: context,
          builder: (c) => AlertDialog(
            title: const Text('إنهاء التحدي؟'),
            content: const Text('ستضيع نتيجة هذه الجولة.'),
            actions: [
              TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('نكمل')),
              TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('إنهاء')),
            ],
          ),
        );
        if (quit == true && mounted) setState(() => stage = 0);
      },
      child: AppPage(title: 'تحدي العائلة', children: [
        _scoreboard(current: p),
        Container(
          padding: const EdgeInsets.all(S.lg),
          decoration: BoxDecoration(
            gradient: LinearGradient(colors: [color, Color.lerp(color, Colors.black, 0.25)!], begin: Alignment.topRight, end: Alignment.bottomLeft),
            borderRadius: BorderRadius.circular(R.lg),
            boxShadow: raisedShadow,
          ),
          child: Column(children: [
            Text('دور: ${_name(p)}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 20)),
            Text('الجولة ${toAr(round)} من ${toAr(rounds)}', style: const TextStyle(color: Colors.white70, fontWeight: FontWeight.w600)),
            const SizedBox(height: S.md),
            Text('${q['q'] ?? ''}', textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 18.5, height: 1.7)),
          ]),
        ),
        for (final (k, o) in options.indexed)
          PressScale(
            onTap: picked == null ? () => _pick(k) : null,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              padding: const EdgeInsets.symmetric(horizontal: S.md, vertical: 14),
              decoration: BoxDecoration(
                color: picked == null ? C.card : (k == answer ? C.doneTint : (k == picked ? C.roseSoft : C.card)),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: picked == null ? C.border : (k == answer ? const Color(0xFF3FA37A) : (k == picked ? C.rose : C.border)), width: 2),
                boxShadow: cardShadow,
              ),
              child: Row(children: [
                Container(
                  width: 32,
                  height: 32,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                  child: Text('أبجد'[k % 4], style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900)),
                ),
                const SizedBox(width: S.md),
                Expanded(child: Text(o, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: C.text, height: 1.5))),
                if (picked != null && k == answer) const Icon(Icons.check_circle_rounded, color: Color(0xFF3FA37A), size: 28),
                if (picked == k && k != answer) Icon(Icons.cancel_rounded, color: C.rose, size: 28),
              ]),
            ),
          ),
        if (picked != null) ...[
          if ('${q['explain'] ?? ''}'.isNotEmpty)
            Container(
              padding: const EdgeInsets.all(S.md),
              decoration: BoxDecoration(color: C.goldSoft, borderRadius: BorderRadius.circular(R.md)),
              child: Text('${picked == answer ? 'أحسنت يا ${_name(p)}! ' : ''}${q['explain']}', style: TextStyle(fontSize: 14.5, height: 1.75, color: C.text)),
            ),
          Pop(
            child: KidButton(t + 1 < qs.length ? 'التالي: دور ${_name((t + 1) % players)}' : 'النتيجة', icon: Icons.arrow_forward_rounded, iconEnd: true, color: _playerColors[(t + 1) % players], onTap: _next),
          ),
        ],
      ]),
    );
  }

  Widget _results() {
    final order = List.generate(players, (i) => i)..sort((a, b) => scores[b].compareTo(scores[a]));
    const medals = [Color(0xFFF2B01E), Color(0xFFB0BEC5), Color(0xFFCD8B4E), Color(0xFF90A4AE)];
    // Players with the same score share a place.
    final ranks = <int>[];
    for (final (j, i) in order.indexed) {
      ranks.add(j > 0 && scores[i] == scores[order[j - 1]] ? ranks.last : j);
    }
    return AppPage(title: 'نتيجة التحدي', children: [
      const Center(child: Noor(size: 110, mood: NoorMood.cheer)),
      Text('أحسنتم جميعًا!', textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w900, fontSize: 24, color: C.primary)),
      for (final (j, i) in order.indexed)
        Pop(
          delayMs: 120 * j,
          child: Container(
            padding: const EdgeInsets.all(S.md),
            decoration: BoxDecoration(color: C.card, borderRadius: BorderRadius.circular(20), boxShadow: cardShadow, border: Border.all(color: ranks[j] == 0 ? const Color(0xFFF2B01E) : C.border, width: ranks[j] == 0 ? 2.5 : 1)),
            child: Row(children: [
              Icon(ranks[j] == 0 ? Icons.emoji_events_rounded : Icons.military_tech_rounded, color: medals[ranks[j].clamp(0, 3)], size: 36),
              const SizedBox(width: S.sm),
              CircleAvatar(backgroundColor: _playerColors[i], child: Icon(_playerIcons[i], color: Colors.white)),
              const SizedBox(width: S.sm),
              Expanded(child: Text(_name(i), style: TextStyle(fontWeight: FontWeight.w900, fontSize: 17, color: C.text))),
              Text('${toAr(scores[i])} من ${toAr(qs.length ~/ players)}', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 17, color: _playerColors[i])),
            ]),
          ),
        ),
      KidButton('جولة جديدة بنفس اللاعبين', icon: Icons.replay_rounded, color: const Color(0xFF5468C4), onTap: _start),
      TextButton(onPressed: () => setState(() => stage = 0), child: const Text('تغيير اللاعبين أو الأسئلة')),
    ]);
  }
}
