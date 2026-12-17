import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sadaqa_flutter/data/repo.dart';
import 'package:sadaqa_flutter/screens/quiz.dart';
import 'package:sadaqa_flutter/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// v1.62.3: «تحدَّ أصدقاءك» after a quiz round shares the score and a link to the same quiz on the website.
void main() {
  test('the challenge has the score, the quiz and its link', () {
    final s = quizChallengeText('السيرة النبوية', 8, 10, 'seerah');
    expect(s, contains('أجبتُ ٨ من ١٠ في اختبار «السيرة النبوية»'));
    expect(s, contains('هل تستطيع أن تتفوّق عليّ؟'));
    expect(s.split('\n').last, 'https://sadaqa-zeta.vercel.app/quiz/play?topic=seerah');
    expect(quizChallengeText('جولة متنوعة', 3, 10, 'all'), endsWith('?topic=all'));
  });

  test('«اسأل صديقًا» sends the question and its choices, not the answer', () {
    final q = {'id': 'seerah-5', 'q': 'كم كان عمر النبي ﷺ حين بُعث بالرسالة؟', 'options': ['٣٠ سنة', '٣٥ سنة', '٤٠ سنة', '٤٥ سنة'], 'answer': 2, 'explain': 'بُعث وهو ابن أربعين'};
    final s = quizAskText(q);
    expect(s, contains('كم كان عمر النبي ﷺ'));
    expect(s, contains('أ) ٣٠ سنة'));
    expect(s, contains('د) ٤٥ سنة'));
    expect(s, isNot(contains('أربعين')), reason: 'no answer and no explanation');
    expect(s.split('\n').last, 'https://sadaqa-zeta.vercel.app/quiz?q=seerah-5');
  });

  test('«سؤال اليوم» is the one the website asks on the same day', () {
    final all = [for (var i = 0; i < 490; i++) {'id': 'q$i'}];
    // The website: (days since 1 January 1970 by the local date) × 13, over the 490 questions.
    expect(Quiz.questionOfDay(all, DateTime(2026, 12, 17, 23, 30))['id'], 'q${(20804 * 13) % 490}');
    expect(Quiz.questionOfDay(all, DateTime(2026, 12, 17, 0, 5)), same(Quiz.questionOfDay(all, DateTime(2026, 12, 17, 23, 59))));
    expect(Quiz.questionOfDay(all, DateTime(2026, 12, 18)), isNot(same(Quiz.questionOfDay(all, DateTime(2026, 12, 17)))));
  });

  testWidgets('the end of a round has «تحدَّ أصدقاءك»', (t) async {
    SharedPreferences.setMockInitialValues({});
    // Tall, so every answer and button fits: the test font draws each letter as a wide square.
    t.view.physicalSize = const Size(390 * 3, 3000 * 3);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    final keep = FlutterError.onError;
    FlutterError.onError = (_) {};
    try {
      // The questions are read for real first (the test clock does not run file reads); the screen then finds them kept.
      await t.runAsync(Repo.quiz);
      await t.pumpWidget(MaterialApp(theme: buildTheme(), home: const QuizPlayScreen(topic: 'quran', title: 'القرآن الكريم')));
      Future<void> settle() async {
        for (var i = 0; i < 6; i++) {
          await t.pump(const Duration(milliseconds: 200));
        }
      }

      await settle();
      final options = find.byWidgetPredicate((w) => w.runtimeType.toString() == '_Option');
      for (var q = 0; q < 30 && find.text('تحدَّ أصدقاءك').evaluate().isEmpty; q++) {
        if (find.text('الحمد لله').evaluate().isNotEmpty) {
          await t.tap(find.text('الحمد لله'));
        } else if (find.text('التالي').evaluate().isNotEmpty || find.text('النتيجة').evaluate().isNotEmpty) {
          await t.tap(find.text(find.text('التالي').evaluate().isNotEmpty ? 'التالي' : 'النتيجة'));
        } else {
          await t.tap(options.first);
        }
        await settle();
      }
      expect(find.text('تحدَّ أصدقاءك'), findsOneWidget);
      expect(find.textContaining('أجبت '), findsOneWidget);
    } finally {
      FlutterError.onError = keep;
    }
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(minutes: 5));
  });
}
