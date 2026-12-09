import 'dart:math' as math;
import 'package:flutter_localizations/flutter_localizations.dart' hide GlobalMaterialLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sadaqa_flutter/routes.dart';
import 'package:sadaqa_flutter/screens/duas.dart' show searchPlaces;
import 'package:sadaqa_flutter/screens/progress_tools.dart' show loadMixedData;
import 'package:sadaqa_flutter/screens/record_tools.dart' show quizEntries;
import 'package:sadaqa_flutter/screens/routine_tools.dart';
import 'package:sadaqa_flutter/screens/surah_tools.dart' show SurahData;
import 'package:sadaqa_flutter/services/mistakes.dart';
import 'package:sadaqa_flutter/services/quiz_log.dart';
import 'package:sadaqa_flutter/services/store.dart';
import 'package:sadaqa_flutter/theme.dart';
import 'package:sadaqa_flutter/util/ar.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// v1.51.0: «خاتمة الآية», «سجلّ الاختبارات» and «مراجعتي اليوم».
Widget _app(Widget home) => MaterialApp(
      theme: buildTheme(),
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar')],
      localizationsDelegates: const [GlobalMaterialLocalizations.delegate, GlobalWidgetsLocalizations.delegate],
      home: home,
    );

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 8; i++) {
    await t.pump(const Duration(milliseconds: 250));
  }
}

/// Exceptions a screen threw, minus the note that Cupertino has no Arabic strings (the app ships none either).
List<Object> _errors(WidgetTester t) {
  final out = <Object>[];
  for (Object? e = t.takeException(); e != null; e = t.takeException()) {
    if (!'$e'.contains('is not supported by all of its localization')) out.add(e);
  }
  return out;
}

Future<void> _close(WidgetTester t) async {
  await t.pumpWidget(const SizedBox());
  await t.pump(const Duration(minutes: 5));
}

String _bare(String s) => s.replaceAll(RegExp('[^ء-يٱ]'), '').replaceAll('ٱ', 'ا');

void main() {
  late SurahData d;
  /// Where each ayah text is: (surah, ayah), one entry for each time it is found.
  final where = <String, List<(int, int)>>{};

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    d = await SurahData.load();
    // The screens read their data in the widget tests' fake time: load it here first, in real time.
    await loadMixedData();
    for (final s in d.surahs) {
      for (var a = 1; a <= s.ayahs; a++) {
        where.putIfAbsent(d.ayah(s.n, a)!.$2, () => []).add((s.n, a));
      }
    }
  });

  group('«خاتمة الآية»', () {
    test('an ayah is cut at a word, the opening taking the odd one', () {
      expect(ayahHalves('قال ربي انه هو'), ('قال ربي', 'انه هو'));
      expect(ayahHalves('قال ربي انه هو السميع'), ('قال ربي انه', 'هو السميع'));
      // A stop mark is not a word, and stays with the opening.
      expect(ayahHalves('قال ربي ۚ انه هو'), ('قال ربي ۚ', 'انه هو'));
      expect(ayahHalves('قال ربي انه'), isNull);
      final fatiha2 = d.ayah(1, 2)!.$2;
      final h = ayahHalves(fatiha2)!;
      expect('${h.$1} ${h.$2}', fatiha2);
      expect(h.$1.split(' '), hasLength(2));
    });

    for (final amma in [true, false]) {
      test('${amma ? 'the last juz' : 'the whole mushaf'}: the opening and the answer make the ayah, a hundred times', () {
        final r = math.Random(amma ? 31 : 32);
        for (var k = 0; k < 100; k++) {
          final qs = ayahEndingQuestions(d, r, juzAmma: amma);
          expect(qs, hasLength(10));
          expect({for (final q in qs) '${q.ask}|${q.quran}'}, hasLength(10));
          for (final q in qs) {
            expect(q.quran, endsWith(' …'));
            final opening = q.quran!.substring(0, q.quran!.length - 2);
            // The ayah the two halves make, in the surah the question names.
            final at = where['$opening ${q.answer}']!.where((x) => q.ask == 'بماذا تنتهي هذه الآية من سورة ${d.surahs[x.$1 - 1].short}؟').toList();
            expect(at, hasLength(1), reason: q.quran);
            final s = d.surahs[at.single.$1 - 1], a = at.single.$2;
            if (amma) expect(s.n, greaterThanOrEqualTo(78));
            expect(q.note, 'هي الآية ${toAr(a)} من سورة ${s.short}.');
            final texts = [for (var x = 1; x <= s.ayahs; x++) d.ayah(s.n, x)!.$2];
            // No other ayah of the surah opens with the same words.
            expect(texts.where((x) => _bare(x).startsWith(_bare(opening))), hasLength(1), reason: q.quran);
            expect(q.options, hasLength(4));
            expect({for (final o in q.options) _bare(o)}, hasLength(4));
            expect(q.options, contains(q.answer));
            for (final o in q.options.where((o) => o != q.answer)) {
              expect(texts.any((x) => x.endsWith(o)), isTrue, reason: o);
            }
            expect([q.quranOptions, q.wrapOptions], [true, true]);
          }
        }
      });
    }

    test('an ayah that opens as another of its surah does is never asked', () {
      final r = math.Random(33);
      // «فَبِأَيِّ ءَالَآءِ رَبِّكُمَا تُكَذِّبَانِ» is in الرحمن thirty-one times.
      expect(ayahEndingAt(d, r, d.surahs[54], 13), isNull);
      // Three words only.
      expect(ayahEndingAt(d, r, d.surahs[111], 1), isNull);
      expect(ayahEndingAt(d, r, d.surahs[77], 40), isNotNull);
    });
  });

  group('the quiz log', () {
    test('a finished quiz is counted in its day', () async {
      SharedPreferences.setMockInitialValues({});
      final day = DateTime(2026, 12, 9, 14);
      await QuizLog.add('اختبار السور', 10, 7, now: day);
      await QuizLog.add('اختبار السور', 10, 9, now: day);
      await QuizLog.add('تحدي اليوم', 5, 5, now: day);
      await QuizLog.add('سباق الدقيقة', 0, 0, now: day);
      await QuizLog.add('مَن هو؟', 10, 4, now: DateTime(2026, 12, 10));
      final log = await QuizLog.all();
      expect(log['2026-12-09'], {'n': 3, 'q': 25, 'r': 21, 't': ['اختبار السور', 'تحدي اليوم']});
      expect(log['2026-12-10'], {'n': 1, 'q': 10, 'r': 4, 't': ['مَن هو؟']});
      final a = dayActivity(log, '2026-12-09'), none = dayActivity(log, '2026-12-08');
      expect([a.day, a.quizzes, a.asked, a.right, a.titles], ['2026-12-09', 3, 25, 21, ['اختبار السور', 'تحدي اليوم']]);
      expect([none.day, none.quizzes, none.asked, none.right, none.titles], ['2026-12-08', 0, 0, 0, <String>[]]);
    });

    test('only the newest ninety days are kept', () async {
      SharedPreferences.setMockInitialValues({});
      for (var i = 0; i < 95; i++) {
        await QuizLog.add('اختبار', 1, 1, now: DateTime(2026, 6, 1 + i));
      }
      final days = (await QuizLog.all()).keys.toList()..sort();
      expect(days, hasLength(QuizLog.keepDays));
      expect(days.first, '2026-06-06');
      expect(days.last, '2026-09-03');
    });

    test('the week, the totals and the best day', () {
      final log = {
        '2026-12-09': {'n': 2, 'q': 15, 'r': 12, 't': ['تحدي اليوم', 'اختبار السور']},
        '2026-12-07': {'n': 1, 'q': 10, 'r': 5, 't': ['مَن هو؟']},
        '2026-12-03': {'n': 1, 'q': 30, 'r': 20, 't': ['سباق الدقيقة']},
        '2026-11-20': {'n': 3, 'q': 30, 'r': 30, 't': ['اختبار السور']},
        '2026-11-19': {'n': 0, 'q': 0, 'r': 0, 't': []},
      };
      final a = activityOf(log, DateTime(2026, 12, 9, 8));
      expect([for (final x in a.week) x.day], ['2026-12-03', '2026-12-04', '2026-12-05', '2026-12-06', '2026-12-07', '2026-12-08', '2026-12-09']);
      expect([for (final x in a.week) x.asked], [30, 0, 0, 0, 10, 0, 15]);
      expect([a.quizzes, a.asked, a.right, a.activeDays], [7, 85, 67, 4]);
      // Of two equal days the later one is the best.
      expect(a.best!.day, '2026-12-03');
      expect(activityOf({}, DateTime(2026, 12, 9)).best, isNull);
      expect([percent(67, 85), percent(0, 0), percent(1, 3), percent(5, 5)], [79, 0, 33, 100]);
      expect(dayLabel('2026-12-03'), '٣ ديسمبر');
    });
  });

  test('«مراجعتي اليوم»: what makes each step done', () {
    const day = '2026-12-09';
    DayActivity today(List<String> titles) => (day: day, quizzes: titles.length, asked: 10, right: 5, titles: titles);
    final qs = [for (var i = 0; i < 5; i++) {'ask': 'س$i', 'answer': 'ج$i', 'options': ['ج$i', 'x']}];
    // Nothing done, nothing waiting.
    var s = reviewSteps(today: today([]), challenge: {}, mistakes: 0, pagesToday: 0);
    expect([for (final x in s) x.route], ['/daily-challenge', '/mistakes', '/read-quiz', '/mixed-quiz']);
    expect([for (final x in s) x.done], [false, true, false, false]);
    expect([for (final x in s) x.note], ['خمسة أسئلة تتجدد كل يوم', 'لا أخطاء محفوظة', 'لم تسجّل قراءة في المصحف اليوم', 'عشرة أسئلة من اختبارات التطبيق كلها']);
    // A challenge half done, or done on another day, is not done.
    expect(reviewSteps(today: today([]), challenge: {'d': day, 'qs': qs, 'picks': ['ج0', 'x']}, mistakes: 0, pagesToday: 0).first.done, isFalse);
    expect(reviewSteps(today: today([]), challenge: {'d': '2026-12-08', 'qs': qs, 'picks': ['ج0', 'ج1', 'ج2', 'ج3', 'ج4']}, mistakes: 0, pagesToday: 0).first.done, isFalse);
    // Everything done.
    s = reviewSteps(
      today: today(['مراجعة أخطائي', 'اختبر ما قرأت', 'الاختبار المنوّع']),
      challenge: {'d': day, 'qs': qs, 'picks': ['ج0', 'x', 'ج2', 'ج3', 'ج4']},
      mistakes: 4,
      pagesToday: 3,
    );
    expect([for (final x in s) x.done], [true, true, true, true]);
    expect([for (final x in s) x.note], ['أنجزته: ٤ من ٥', 'راجعتها اليوم، والباقي: ٤', 'اختبرت نفسك فيما قرأت', 'أنهيته اليوم']);
    // Mistakes and pages waiting.
    s = reviewSteps(today: today([]), challenge: {}, mistakes: 4, pagesToday: 3);
    expect([s[1].done, s[1].note, s[2].done, s[2].note], [false, 'أسئلة تنتظر المراجعة: ٤', false, 'صفحات قرأتها اليوم: ٣']);
  });

  test('the three screens have routes and search entries; the quiz is in «اختباراتي»', () {
    for (final p in ['/ayah-ending', '/today-review', '/quiz-activity']) {
      expect(routeFor(p), isNotNull, reason: p);
      expect(searchPlaces.where((x) => x.$4 == p), hasLength(1), reason: p);
    }
    expect(quizEntries.where((q) => q.route == '/ayah-ending'), hasLength(1));
    expect({for (final q in quizEntries) q.route}, hasLength(quizEntries.length));
  });

  for (final dark in [false, true]) {
    final look = dark ? 'dark' : 'light';

    testWidgets('$look: «خاتمة الآية» counts right answers, and a finished quiz goes into the log', (t) async {
      SharedPreferences.setMockInitialValues({});
      C.dark = dark;
      await t.binding.setSurfaceSize(const Size(390, 2800));
      await t.pumpWidget(_app(const AyahEndingScreen()));
      await _settle(t);
      expect(find.text('السؤال ١ من ١٠'), findsOneWidget);
      // The openings of the last juz', to find the ayah on screen by.
      final openings = [
        for (final e in where.entries)
          for (final at in e.value)
            if (at.$1 >= 78 && ayahHalves(e.key) != null) (ayahHalves(e.key)!, d.surahs[at.$1 - 1].short),
      ];
      for (var i = 0; i < 10; i++) {
        final shown = openings.firstWhere((o) => find.text('${o.$1.$1} …').evaluate().isNotEmpty && find.text('بماذا تنتهي هذه الآية من سورة ${o.$2}؟').evaluate().isNotEmpty);
        await t.tap(find.text(shown.$1.$2).last);
        await _settle(t);
        expect(find.text('صحيح: ${toAr(i + 1)}'), findsOneWidget);
        await t.tap(find.text(i == 9 ? 'النتيجة' : 'السؤال التالي'));
        await _settle(t);
      }
      expect(find.text('١٠ من ١٠'), findsOneWidget);
      expect(await Store.get<int>('ayahEndingBestAmma', 0), 10);
      expect((await QuizLog.all())[dateKey()], {'n': 1, 'q': 10, 'r': 10, 't': ['خاتمة الآية']});
      expect(_errors(t), isEmpty);
      await _close(t);
    });

    testWidgets('$look: «سجلّ الاختبارات» shows the week and the totals', (t) async {
      SharedPreferences.setMockInitialValues({});
      C.dark = dark;
      await t.binding.setSurfaceSize(const Size(390, 2800));
      // An empty log first.
      await t.pumpWidget(_app(QuizActivityScreen(key: UniqueKey(), now: DateTime(2026, 12, 9))));
      await _settle(t);
      expect(find.text('لم تُجب عن أسئلة في هذه الأيام السبعة. ابدأ بتحدي اليوم.'), findsOneWidget);
      expect(find.text('لم تُنهِ اختبارًا اليوم بعد.'), findsOneWidget);
      expect(find.text('أنشط يوم'), findsNothing);
      expect(_errors(t), isEmpty);
      await Store.set('quizLog', {
        '2026-12-09': {'n': 2, 'q': 15, 'r': 12, 't': ['تحدي اليوم', 'اختبار السور']},
        '2026-12-07': {'n': 1, 'q': 10, 'r': 5, 't': ['مَن هو؟']},
        '2026-11-20': {'n': 3, 'q': 30, 'r': 30, 't': ['اختبار السور']},
      });
      await t.pumpWidget(_app(QuizActivityScreen(key: UniqueKey(), now: DateTime(2026, 12, 9))));
      await _settle(t);
      expect(find.text('الأسئلة: ٢٥، الصحيح منها: ١٧ (٦٨٪)'), findsOneWidget);
      expect(find.text('تحدي اليوم، اختبار السور'), findsOneWidget);
      // Seven day names under the bars; 9 December 2026 is a Wednesday.
      expect(find.text('الأربعاء'), findsOneWidget);
      expect(find.text('الخميس'), findsOneWidget);
      expect(find.text('٥٥'), findsOneWidget);
      expect(find.text('٤٧ (٨٥٪)'), findsOneWidget);
      expect(find.text('٢٠ نوفمبر (٣٠)'), findsOneWidget);
      expect(_errors(t), isEmpty);
      await _close(t);
    });

    testWidgets('$look: «مراجعتي اليوم» ticks what is done and reads the day again on return', (t) async {
      SharedPreferences.setMockInitialValues({});
      C.dark = dark;
      final qs = [for (var i = 0; i < 5; i++) {'t': 'تحدي اليوم', 'ask': 'س$i', 'answer': 'ج$i', 'options': ['ج$i', 'x']}];
      await Store.set('quizLog', {
        '2026-12-09': {'n': 1, 'q': 10, 'r': 7, 't': ['الاختبار المنوّع']},
      });
      await Store.set('dailyChallenge', {'d': '2026-12-09', 'qs': qs, 'picks': ['ج0', 'x', 'ج2', 'ج3', 'ج4']});
      await Store.set('pagesRead', {
        '2026-12-09': [1, 2, 2],
        '2026-12-08': [3],
      });
      for (var i = 0; i < 3; i++) {
        await Mistakes.add({'t': 'اختبار السور', 'ask': 'سؤال $i', 'quran': null, 'answer': 'أ', 'options': ['أ', 'ب', 'ج', 'د'], 'note': null, 'qo': false, 'wo': false});
      }
      await t.binding.setSurfaceSize(const Size(390, 2800));
      await t.pumpWidget(_app(TodayReviewScreen(now: DateTime(2026, 12, 9, 20))));
      await _settle(t);
      final state = t.state<TodayReviewScreenState>(find.byType(TodayReviewScreen));
      expect([for (final x in state.steps!) x.done], [true, false, false, true]);
      expect(find.text('أنجزته: ٤ من ٥'), findsOneWidget);
      expect(find.text('أسئلة تنتظر المراجعة: ٣'), findsOneWidget);
      expect(find.text('صفحات قرأتها اليوم: ٢'), findsOneWidget);
      expect(find.text('أنهيته اليوم'), findsOneWidget);
      expect(find.textContaining('خطوات أنجزتها'), findsOneWidget);
      // Open «أخطائي», empty it there, and come back: the step is done.
      await t.tap(find.text('أخطائي'));
      await _settle(t);
      expect(find.text('اختبرني فيها'), findsOneWidget);
      await Mistakes.clear();
      t.state<NavigatorState>(find.byType(Navigator)).pop();
      await _settle(t);
      expect(find.text('لا أخطاء محفوظة'), findsOneWidget);
      expect([for (final x in state.steps!) x.done], [true, true, false, true]);
      expect(_errors(t), isEmpty);
      await _close(t);
    });
  }
}
