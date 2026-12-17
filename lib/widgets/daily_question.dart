import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../data/repo.dart';
import '../routes.dart';
import '../services/store.dart';
import '../theme.dart';
import '../util/ar.dart';
import 'motion.dart';
import 'ui.dart';
import '../util/days.dart';

/// «سؤال اليوم» on the home screen: one question from the quiz bank per day (the same all day),
/// answered in place; the answer and a running score are kept (Store `dailyQ`).
class DailyQuestion extends StatefulWidget {
  const DailyQuestion({super.key});
  @override
  State<DailyQuestion> createState() => _DailyQuestionState();
}

class _DailyQuestionState extends State<DailyQuestion> {
  Map? q;
  List<int> order = []; // option indexes in the order shown
  int? picked;
  int cheer = 0;
  Map<String, dynamic> log = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final all = ((await Repo.load('quiz'))['QUIZ'] as List).cast<Map>();
    final saved = Map<String, dynamic>.from(await Store.get<Map>('dailyQ', {}));
    if (!mounted || all.isEmpty) return;
    final now = DateTime.now();
    final doy = dayOfYear(now);
    // A stride that is prime to the bank size walks through every question before repeating.
    final i = (doy * 97 + now.year) % all.length;
    final opts = ((all[i]['options'] as List?) ?? const []).length;
    setState(() {
      q = all[i];
      order = List.generate(opts, (k) => k)..shuffle(Random(now.year * 1000 + doy));
      log = saved;
      picked = (saved[dateKey()] as num?)?.toInt();
    });
  }

  void _pick(int k) {
    if (picked != null) return;
    final right = k == (q!['answer'] as num).toInt();
    right ? HapticFeedback.mediumImpact() : HapticFeedback.heavyImpact();
    setState(() {
      picked = k;
      log[dateKey()] = k;
      log['right'] = ((log['right'] as num?) ?? 0) + (right ? 1 : 0);
      log['answered'] = ((log['answered'] as num?) ?? 0) + 1;
      // Keep only the last few days' answers.
      final days = log.keys.where((x) => x.contains('-')).toList()..sort();
      for (final d in days.take((days.length - 14).clamp(0, days.length))) {
        log.remove(d);
      }
    });
    Store.set('dailyQ', log);
    // Right answers also count toward the quiz badges in «رحلتي».
    if (right) Store.get<num>('quizCorrect', 0).then((n) => Store.set('quizCorrect', n + 1));
    if (right) cheer++;
  }

  @override
  Widget build(BuildContext context) {
    final x = q;
    if (x == null) return const SizedBox.shrink();
    final options = ((x['options'] as List?) ?? const []).map((e) => '$e').toList();
    final answer = (x['answer'] as num).toInt();
    final right = (log['right'] as num?)?.toInt() ?? 0, answered = (log['answered'] as num?)?.toInt() ?? 0;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        AppCard(
          padding: const EdgeInsets.all(S.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  IconCircle(Icons.quiz_rounded, size: 36, bg: C.skySoft, color: C.sky),
                  const SizedBox(width: S.sm),
                  Expanded(
                    child: Text(
                      'سؤال اليوم',
                      style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: C.sky),
                    ),
                  ),
                  if (answered > 0) Text('أجبت صحيحًا ${toAr(right)} من ${toAr(answered)}', style: mutedStyle.copyWith(fontSize: 11.5)),
                ],
              ),
              const SizedBox(height: S.sm),
              Text('${x['q'] ?? ''}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5, height: 1.7)),
              const SizedBox(height: 4),
              for (final k in order)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Material(
                    color: picked == null
                        ? C.paper
                        : k == answer
                        ? C.doneTint
                        : (k == picked ? C.roseSoft : C.paper),
                    borderRadius: BorderRadius.circular(R.sm),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(R.sm),
                      onTap: picked == null ? () => _pick(k) : null,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: S.md, vertical: 10),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(R.sm),
                          border: Border.all(color: C.border),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(options[k], style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600)),
                            ),
                            if (picked != null && k == answer) Icon(Icons.check_circle_rounded, color: C.primary, size: 20),
                            if (picked == k && k != answer) Icon(Icons.cancel_rounded, color: C.rose, size: 20),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              if (picked != null) ...[
                if ((x['explain'] ?? '').toString().isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: S.sm),
                    child: Text('${picked == answer ? 'أحسنت! ' : ''}${x['explain']}', style: const TextStyle(fontSize: 13.5, height: 1.7)),
                  ),
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: TextButton(onPressed: () => go(context, routeFor('/quiz')!), child: const Text('اختبر نفسك بأسئلة أكثر ←')),
                ),
              ],
            ],
          ),
        ),
        Celebration(trigger: cheer, spread: 170),
      ],
    );
  }
}
