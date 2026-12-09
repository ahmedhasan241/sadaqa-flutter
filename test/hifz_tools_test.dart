import 'dart:math' as math;
import 'package:flutter_localizations/flutter_localizations.dart' hide GlobalMaterialLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sadaqa_flutter/routes.dart';
import 'package:sadaqa_flutter/screens/duas.dart' show searchPlaces;
import 'package:sadaqa_flutter/screens/hifz_tools.dart';
import 'package:sadaqa_flutter/screens/juz_tools.dart' show JuzTestScreen, JuzTestScreenState;
import 'package:sadaqa_flutter/screens/record_tools.dart' show quizEntries;
import 'package:sadaqa_flutter/screens/surah_tools.dart' show SurahData;
import 'package:sadaqa_flutter/services/quiz_log.dart';
import 'package:sadaqa_flutter/services/store.dart';
import 'package:sadaqa_flutter/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// v1.51.0: «اختبر محفوظي», «حفظي بالأجزاء» and «دقّتي في الاختبارات».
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

List<int> _upTo(int n) => [for (var a = 1; a <= n; a++) a];

void main() {
  late SurahData d;
  /// The last juz' whole, and the first ten ayahs of Al-Baqarah.
  late Map<String, dynamic> lastJuz;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    // The screens read the mushaf in the widget tests' fake time: load it here first, in real time.
    d = await SurahData.load();
    lastJuz = {
      'memorized': {for (var s = 78; s <= 114; s++) '$s': _upTo(d.surahs[s - 1].ayahs), '2': _upTo(10)},
      'reviewed': {},
    };
  });

  group('«اختبر محفوظي»', () {
    test('the memorized ayahs, without what is not in the mushaf', () {
      final m = memorizedSet(d, {
        'memorized': {'1': [1, 2, 7, 8, 0], '112': [1, 2, 3, 4], 'x': [1], '115': [1], '2': 'bad', '3': [5.0, 'six']},
      });
      expect(m, {1001, 1002, 1007, 112001, 112002, 112003, 112004, 3005});
      expect(memorizedSurahs(m), 3);
      expect(memorizedSet(d, {}), isEmpty);
      expect(memorizedSet(d, {'memorized': []}), isEmpty);
      expect(memorizedSet(d, lastJuz), hasLength(574));
    });

    test('ten questions from what is memorized; the ayah that follows is asked only when memorized too', () {
      final r = math.Random(61);
      final naba = d.surahs[77];
      final some = memorizedSet(d, {'memorized': {'78': _upTo(5)}});
      final shown = {for (var a = 1; a <= 4; a++) d.ayah(78, a)!.$2: d.ayah(78, a + 1)!.$2};
      var next = 0;
      for (var round = 0; round < 80; round++) {
        for (final q in hifzQuestions(d, r, some)) {
          expect(q.options, contains(q.answer));
          if (q.ask.startsWith('ما الكلمة الناقصة')) {
            expect(q.ask, contains(naba.short));
            continue;
          }
          // The ayah shown is one of the first four, and the answer is the memorized one after it.
          next++;
          expect(shown[q.quran], q.answer, reason: q.ask);
        }
      }
      expect(next, greaterThan(0));
      final all = memorizedSet(d, lastJuz);
      for (var round = 0; round < 10; round++) {
        final qs = hifzQuestions(d, r, all);
        expect(qs, hasLength(10));
        expect({for (final q in qs) '${q.ask}|${q.quran}'}, hasLength(10));
      }
      expect(hifzQuestions(d, r, {}), isEmpty);
    });
  });

  test('«حفظي بالأجزاء»: how much of each juz\' is memorized', () {
    final l = juzHifz(d, memorizedSet(d, lastJuz));
    expect(l, hasLength(30));
    expect(l.fold<int>(0, (n, x) => n + x.total), 6236);
    expect((l.first.juz, l.first.total, l.first.done), (1, 148, 10));
    expect((l.last.juz, l.last.total, l.last.done), (30, 564, 564));
    expect([for (final x in l.sublist(1, 29)) x.done], everyElement(0));
    expect(juzHifz(d, {}).every((x) => x.done == 0), isTrue);
  });

  test('«دقّتي في الاختبارات»: the totals of each quiz, the weakest first or the most asked', () async {
    SharedPreferences.setMockInitialValues({});
    expect(await QuizLog.totals(), isEmpty);
    await QuizLog.add('اختبار السور', 10, 7);
    await QuizLog.add('اختبار السور', 10, 9);
    await QuizLog.add('مَن هو؟', 5, 5);
    await QuizLog.add('قديم', 10, 2);
    await QuizLog.add('فارغ', 0, 0);
    final t = await QuizLog.totals();
    expect(t, {
      'اختبار السور': {'n': 2, 'q': 20, 'r': 16},
      'مَن هو؟': {'n': 1, 'q': 5, 'r': 5},
      'قديم': {'n': 1, 'q': 10, 'r': 2},
    });
    // The day's log is still kept beside the totals.
    expect((await QuizLog.all()).values.single['q'], 35);
    final weak = quizAccuracy(t);
    expect([for (final x in weak) x.title], ['قديم', 'اختبار السور', 'مَن هو؟']);
    expect([for (final x in weak) x.pct], [20, 80, 100]);
    expect([for (final x in weak) x.route], [null, '/surah-quiz', '/who-is']);
    expect([for (final x in weak) (x.rounds, x.asked, x.right)], [(1, 10, 2), (2, 20, 16), (1, 5, 5)]);
    expect([for (final x in quizAccuracy(t, weakFirst: false)) x.title], ['اختبار السور', 'قديم', 'مَن هو؟']);
    expect(quizAccuracy({'x': 'bad', 'y': {'n': 1, 'q': 0, 'r': 0}}), isEmpty);
  });

  test('the three screens have routes and search entries; the quiz is in «اختباراتي»', () {
    for (final p in ['/hifz-quiz', '/hifz-juz', '/quiz-accuracy']) {
      expect(routeFor(p), isNotNull, reason: p);
      expect(searchPlaces.where((x) => x.$4 == p), hasLength(1), reason: p);
    }
    expect(quizEntries.where((q) => q.route == '/hifz-quiz'), hasLength(1));
    expect({for (final q in quizEntries) q.route}, hasLength(quizEntries.length));
    expect({for (final q in quizEntries) q.title}, hasLength(quizEntries.length));
  });

  for (final dark in [false, true]) {
    final look = dark ? 'dark' : 'light';

    testWidgets('$look: «اختبر محفوظي» asks from what is memorized, or says where to mark it', (t) async {
      SharedPreferences.setMockInitialValues({});
      C.dark = dark;
      await t.binding.setSurfaceSize(const Size(390, 2800));
      await t.pumpWidget(_app(HifzQuizScreen(key: UniqueKey())));
      await _settle(t);
      expect(find.text('لم تسجّل حفظًا بعد. علّم ما تحفظه في «الحفظ والمراجعة» لتُسأل عنه هنا.'), findsOneWidget);
      expect(find.text('الحفظ والمراجعة'), findsOneWidget);
      expect(find.textContaining('السؤال ١ من'), findsNothing);
      expect(_errors(t), isEmpty);
      await Store.set('hifz', {
        'memorized': {'78': _upTo(40)},
        'reviewed': {},
      });
      await t.pumpWidget(_app(HifzQuizScreen(key: UniqueKey())));
      await _settle(t);
      expect(find.text('السؤال ١ من ١٠'), findsOneWidget);
      expect(find.textContaining('٤٠ آية، وعدد سورها ١.'), findsOneWidget);
      expect(_errors(t), isEmpty);
      await _close(t);
    });

    testWidgets('$look: «حفظي بالأجزاء» shows each juz\' and opens its test', (t) async {
      SharedPreferences.setMockInitialValues({});
      C.dark = dark;
      await Store.set('hifz', lastJuz);
      await t.binding.setSurfaceSize(const Size(390, 3400));
      await t.pumpWidget(_app(const HifzJuzScreen()));
      await _settle(t);
      expect(find.textContaining('١ مكتمل من الأجزاء'), findsOneWidget);
      expect(find.textContaining('٢ بدأته من الأجزاء'), findsOneWidget);
      expect(find.text('مكتمل'), findsOneWidget);
      expect(find.text('١٠ من ١٤٨'), findsOneWidget);
      expect(find.text('الجزء ١٥'), findsOneWidget);
      await t.tap(find.text('ما بدأته'));
      await _settle(t);
      expect(find.text('الجزء ١٥'), findsNothing);
      expect(find.text('الجزء ١'), findsOneWidget);
      await t.tap(find.text('الجزء ٣٠'));
      await _settle(t);
      expect(t.state<JuzTestScreenState>(find.byType(JuzTestScreen)).n, 30);
      expect(_errors(t), isEmpty);
      await _close(t);
    });

    testWidgets('$look: «دقّتي في الاختبارات» lists the quizzes, the weakest first', (t) async {
      SharedPreferences.setMockInitialValues({});
      C.dark = dark;
      await t.binding.setSurfaceSize(const Size(390, 2800));
      await t.pumpWidget(_app(QuizAccuracyScreen(key: UniqueKey())));
      await _settle(t);
      expect(find.text('يبدأ العدّ من أول اختبار تنهيه بعد الآن.'), findsOneWidget);
      expect(find.text('الأضعف أولًا'), findsNothing);
      expect(_errors(t), isEmpty);
      await Store.set('quizTotals', {
        'اختبار السور': {'n': 2, 'q': 20, 'r': 16},
        'مَن هو؟': {'n': 1, 'q': 5, 'r': 5},
        'قديم': {'n': 1, 'q': 10, 'r': 2},
      });
      await t.pumpWidget(_app(QuizAccuracyScreen(key: UniqueKey())));
      await _settle(t);
      expect(find.text('نسبة إصابتك في كل ما أجبت عنه: ٦٦٪'), findsOneWidget);
      expect(find.text('٢٠٪'), findsOneWidget);
      expect(find.text('٨٠٪'), findsOneWidget);
      expect(find.text('١٠٠٪'), findsOneWidget);
      expect(find.text('الأسئلة: ٢٠، الصحيح منها: ١٦، الجولات: ٢'), findsOneWidget);
      double y(String s) => t.getTopLeft(find.text(s)).dy;
      expect(y('قديم') < y('اختبار السور') && y('اختبار السور') < y('مَن هو؟'), isTrue);
      // A quiz that is no longer in «اختباراتي» has no arrow.
      expect(find.byIcon(Icons.chevron_left_rounded), findsNWidgets(2));
      await t.tap(find.text('الأكثر أسئلة'));
      await _settle(t);
      expect(y('اختبار السور') < y('قديم') && y('قديم') < y('مَن هو؟'), isTrue);
      expect(_errors(t), isEmpty);
      await _close(t);
    });
  }
}
