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
