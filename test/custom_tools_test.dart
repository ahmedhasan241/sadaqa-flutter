import 'dart:math' as math;
import 'package:flutter_localizations/flutter_localizations.dart' hide GlobalMaterialLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sadaqa_flutter/routes.dart';
import 'package:sadaqa_flutter/screens/custom_tools.dart';
import 'package:sadaqa_flutter/screens/duas.dart' show searchPlaces;
import 'package:sadaqa_flutter/screens/progress_tools.dart' show MixedData, loadMixedData;
import 'package:sadaqa_flutter/screens/record_tools.dart' show quizEntries;
import 'package:sadaqa_flutter/services/store.dart';
import 'package:sadaqa_flutter/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// v1.51.0: «اختبار مخصّص», «أسابيعي الثمانية» and «أوسمة الاختبارات».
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

void main() {
  late MixedData m;
  // A Wednesday; its week began on Saturday 5 December.
  final now = DateTime(2026, 12, 9, 15);
  const five = {'Fajr': 1, 'Dhuhr': 1, 'Asr': 2, 'Maghrib': 1, 'Isha': 1};

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    // The screens read their data in the widget tests' fake time: load it here first, in real time.
    m = await loadMixedData();
  });

  group('«اختبار مخصّص»', () {
    test('the kept choices: known sources and offered lengths only', () {
      final all = {for (final s in quizSources) s.id};
      expect(all, hasLength(7));
      var c = customChoices({});
      expect(c.kinds, all);
      expect((c.count, c.amma), (10, true));
      c = customChoices({'kinds': ['names', 'x', 'next'], 'count': 15, 'amma': false});
      expect(c.kinds, {'names', 'next'});
      expect((c.count, c.amma), (15, false));
      // No source kept is the person's choice, not a missing one.
      c = customChoices({'kinds': [], 'count': 7});
      expect(c.kinds, isEmpty);
      expect((c.count, c.amma), (10, true));
    });

    test('every source gives ten questions with the answer among four options', () {
      final r = math.Random(41);
      for (final s in quizSources) {
        for (final amma in [true, false]) {
          final qs = sourceQuestions(s.id, m, r, juzAmma: amma);
          expect(qs, hasLength(10), reason: s.id);
          for (final q in qs) {
            expect(q.options, hasLength(4), reason: '${s.id}: ${q.ask}');
            expect(q.options, contains(q.answer));
          }
        }
      }
      expect(sourceQuestions('nothing', m, r, juzAmma: true), isEmpty);
    });

    test('the asked number of questions, none twice, from the picked sources', () {
      final r = math.Random(42);
      final picks = [
        ['surahs'],
        ['names', 'glossary'],
        ['prophets', 'sahaba', 'missing'],
        [for (final s in quizSources) s.id],
      ];
      for (var round = 0; round < 12; round++) {
        for (final kinds in picks) {
          for (final count in customCounts) {
            final qs = customQuestions(m, r, kinds: kinds, count: count, juzAmma: round.isEven);
            expect(qs, hasLength(count), reason: '$kinds $count');
            expect({for (final q in qs) '${q.ask}|${q.quran}'}, hasLength(count), reason: '$kinds $count');
          }
        }
      }
      expect(customQuestions(m, r, kinds: const [], count: 10, juzAmma: true), isEmpty);
      // Two sources share ten questions evenly: the same makers, in turn, with the same dice.
      final a = customQuestions(m, math.Random(7), kinds: ['names', 'glossary'], count: 10, juzAmma: true);
      final dice = math.Random(7);
      final names = sourceQuestions('names', m, dice, juzAmma: true), terms = sourceQuestions('glossary', m, dice, juzAmma: true);
      expect({for (final q in a) q.ask}, {for (final q in names.take(5)) q.ask, for (final q in terms.take(5)) q.ask});
    });
  });

  test('«أسابيعي الثمانية»: eight weeks from Saturday, the last up to today', () {
    final asked = <String>[];
    final w = weekTotals((day) {
      asked.add(day);
      return 1;
    }, now);
    expect([for (final x in w) x.total], [7, 7, 7, 7, 7, 7, 7, 5]);
    expect([for (final x in w) x.current], [false, false, false, false, false, false, false, true]);
    expect((w.first.start, w[6].start, w.last.start), (DateTime(2026, 10, 17), DateTime(2026, 11, 28), DateTime(2026, 12, 5)));
    expect(asked, hasLength(54));
    expect((asked.first, asked.last), ('2026-10-17', '2026-12-09'));
    // On a Saturday the week of today has one day.
    expect(weekTotals((_) => 2, DateTime(2026, 12, 12)).last.total, 2);
    expect(weekTotals((_) => 2, DateTime(2026, 12, 11)).last.total, 14);
  });

  group('«أوسمة الاختبارات»', () {
    final log = {
      '2026-12-09': {'n': 3, 'q': 120, 'r': 110, 't': ['اختبار السور']},
      '2026-12-08': {'n': 1, 'q': 10, 'r': 2, 't': ['مَن هو؟']},
    };

    test('what the badges are counted from', () {
      final f = badgeFacts(log: log, bests: {'/surah-quiz': 10, '/who-is': 4, '/custom-quiz': 20, '/match': 0}, challengeBest: 3, now: now);
      expect((f.quizzes, f.asked, f.activeDays, f.tried, f.perfect, f.challengeBest, f.sharpDay), (4, 130, 2, 3, true, 3, true));
      // A full score in a quiz that is not out of ten is not «العلامة الكاملة», and 17 of 20 is not nine in ten.
      final g = badgeFacts(log: {
        '2026-12-09': {'n': 2, 'q': 20, 'r': 17, 't': []},
        '2026-12-07': {'n': 1, 'q': 10, 'r': 10, 't': []},
      }, bests: {'/custom-quiz': 10}, challengeBest: 0, now: now);
      expect((g.perfect, g.sharpDay, g.tried), (false, false, 1));
      final none = badgeFacts(log: {}, bests: {}, challengeBest: 0, now: now);
      expect((none.quizzes, none.asked, none.activeDays, none.tried, none.perfect, none.sharpDay), (0, 0, 0, 0, false, false));
    });

    test('nine badges; one earned before stays', () {
      final f = badgeFacts(log: log, bests: {'/surah-quiz': 10}, challengeBest: 7, now: now);
      final all = quizBadges(f);
      expect([for (final b in all) b.id], ['start', 'hundred', 'fiveHundred', 'week', 'month', 'perfect', 'sharp', 'variety', 'challenge']);
      expect({for (final b in all) b.title}, hasLength(9));
      expect([for (final b in all) (b.have, b.need)], [(4, 1), (130, 100), (130, 500), (2, 7), (2, 30), (1, 1), (1, 1), (1, 10), (7, 7)]);
      expect(earnedBadges(all, const []), {'start', 'hundred', 'perfect', 'sharp', 'challenge'});
      final later = quizBadges(badgeFacts(log: {}, bests: {}, challengeBest: 0, now: now));
      expect(earnedBadges(later, const []), isEmpty);
      expect(earnedBadges(later, const ['hundred', 'gone']), {'hundred'});
    });
  });

  test('the three screens have routes and search entries; the quiz is in «اختباراتي»', () {
    for (final p in ['/custom-quiz', '/week-trend', '/quiz-badges']) {
      expect(routeFor(p), isNotNull, reason: p);
      expect(searchPlaces.where((x) => x.$4 == p), hasLength(1), reason: p);
    }
    expect(quizEntries.where((q) => q.route == '/custom-quiz'), hasLength(1));
    expect({for (final q in quizEntries) q.route}, hasLength(quizEntries.length));
  });

  for (final dark in [false, true]) {
    final look = dark ? 'dark' : 'light';

    testWidgets('$look: «اختبار مخصّص» keeps the choices and starts a quiz of that length', (t) async {
      SharedPreferences.setMockInitialValues({});
      C.dark = dark;
      await t.binding.setSurfaceSize(const Size(390, 2800));
      await t.pumpWidget(_app(const CustomQuizScreen()));
      await _settle(t);
      final state = t.state<CustomQuizScreenState>(find.byType(CustomQuizScreen));
      expect((state.kinds.length, state.count, state.amma), (7, 10, true));
      expect(find.text('آيات الأسئلة'), findsOneWidget);
      // Leave the surahs only.
      for (final s in quizSources.skip(1)) {
        await t.tap(find.text(s.title));
        await _settle(t);
      }
      expect(state.kinds, {'surahs'});
      // No ayah source is picked: nothing to choose the ayahs from.
      expect(find.text('آيات الأسئلة'), findsNothing);
      await t.tap(find.text('٥'));
      await _settle(t);
      expect(await Store.get<Map>('customQuiz', {}), {'kinds': ['surahs'], 'count': 5, 'amma': true});
      // Nothing picked: the quiz cannot start.
      await t.tap(find.text('السور'));
      await _settle(t);
      expect(find.text('اختر مصدرًا واحدًا على الأقل.'), findsOneWidget);
      expect(find.text('ابدأ الاختبار'), findsNothing);
      await t.tap(find.text('السور'));
      await _settle(t);
      await t.tap(find.text('ابدأ الاختبار'));
      await _settle(t);
      expect(find.text('السؤال ١ من ٥'), findsOneWidget);
      expect(_errors(t), isEmpty);
      await _close(t);
    });

    testWidgets('$look: «أسابيعي الثمانية» sets this week beside the weeks before', (t) async {
      SharedPreferences.setMockInitialValues({});
      C.dark = dark;
      await Store.set('tracker', {
        for (var d = 5; d <= 9; d++) '2026-12-0$d': {'prayers': five, 'habits': {}},
        for (var d = 28; d <= 30; d++) '2026-11-$d': {'prayers': five, 'habits': {}},
      });
      await t.binding.setSurfaceSize(const Size(390, 2800));
      await t.pumpWidget(_app(WeekTrendScreen(now: now)));
      await _settle(t);
      expect(find.text('الصلوات: هذا الأسبوع ٢٥ حتى الآن، ومتوسط السبعة قبله ٢٫١'), findsOneWidget);
      expect(find.text('هذا الأسبوع'), findsOneWidget);
      expect(find.text('٢٨ نوفمبر'), findsOneWidget);
      expect(find.text('١٧ أكتوبر'), findsOneWidget);
      expect(find.text('٢٥'), findsOneWidget);
      expect(find.text('١٥'), findsOneWidget);
      await t.tap(find.text('القراءة').last);
      await _settle(t);
      expect(find.text('لا شيء مسجّل من القراءة في هذه الأسابيع بعد.'), findsOneWidget);
      expect(_errors(t), isEmpty);
      await _close(t);
    });

    testWidgets('$look: «أوسمة الاختبارات» shows what is earned and keeps it', (t) async {
      SharedPreferences.setMockInitialValues({});
      C.dark = dark;
      await t.binding.setSurfaceSize(const Size(390, 2800));
      await t.pumpWidget(_app(QuizBadgesScreen(key: UniqueKey(), now: now)));
      await _settle(t);
      expect(find.text('تسعة أوسمة تنالها بالإجابة في اختبارات التطبيق.'), findsOneWidget);
      expect(find.text('نلته'), findsNothing);
      expect(find.text('٠ من ١٠٠'), findsOneWidget);
      expect(_errors(t), isEmpty);
      await Store.set('quizLog', {
        '2026-12-09': {'n': 3, 'q': 120, 'r': 110, 't': ['اختبار السور']},
      });
      await Store.set('surahQuizBest', 10);
      await Store.set('dailyChallengeBest', 7);
      await t.pumpWidget(_app(QuizBadgesScreen(key: UniqueKey(), now: now)));
      await _settle(t);
      expect(find.text('نلته'), findsNWidgets(5));
      expect(find.text('١٢٠ من ٥٠٠'), findsOneWidget);
      expect(find.text('١ من ٧'), findsOneWidget);
      // «اختبار السور» and «تحدي اليوم» are the two tried.
      expect(find.text('٢ من ١٠'), findsOneWidget);
      expect(await Store.get<List>('quizBadges', []), ['start', 'hundred', 'perfect', 'sharp', 'challenge']);
      expect(_errors(t), isEmpty);
      // The log is gone (older than ninety days): what was earned from it stays.
      await Store.set('quizLog', {});
      await t.pumpWidget(_app(QuizBadgesScreen(key: UniqueKey(), now: now)));
      await _settle(t);
      expect(find.text('نلته'), findsNWidgets(5));
      expect(find.text('٠ من ٥٠٠'), findsOneWidget);
      expect(_errors(t), isEmpty);
      await _close(t);
    });
  }
}
