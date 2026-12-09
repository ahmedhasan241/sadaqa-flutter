import 'dart:math' as math;
import 'package:flutter_localizations/flutter_localizations.dart' hide GlobalMaterialLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sadaqa_flutter/routes.dart';
import 'package:sadaqa_flutter/screens/daily_tools.dart';
import 'package:sadaqa_flutter/screens/duas.dart' show searchPlaces;
import 'package:sadaqa_flutter/screens/progress_tools.dart' show loadMixedData;
import 'package:sadaqa_flutter/screens/record_tools.dart' show BestKind, bestLabel, quizEntries;
import 'package:sadaqa_flutter/screens/surah_tools.dart' show SurahData;
import 'package:sadaqa_flutter/services/mistakes.dart';
import 'package:sadaqa_flutter/services/store.dart';
import 'package:sadaqa_flutter/theme.dart';
import 'package:sadaqa_flutter/util/ar.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// v1.51.0: «مِن أي سورة؟», «تحدي اليوم» and «احزر السورة».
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
  late SurahData d;
  /// The surahs each ayah text is found in, one entry for each time it is found.
  final where = <String, List<int>>{};

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    d = await SurahData.load();
    // The screens read their data in the widget tests' fake time: load it here first, in real time.
    await loadMixedData();
    for (final s in d.surahs) {
      for (var a = 1; a <= s.ayahs; a++) {
        where.putIfAbsent(d.ayah(s.n, a)!.$2, () => []).add(s.n);
      }
    }
  });

  group('«مِن أي سورة؟»', () {
    test('every ayah of the mushaf is counted', () {
      expect(ayahCounts(d).values.fold<int>(0, (a, b) => a + b), 6236);
    });

    for (final amma in [true, false]) {
      test('${amma ? 'the last juz' : 'the whole mushaf'}: each ayah is in its surah and nowhere else, a hundred times', () {
        final r = math.Random(amma ? 21 : 22);
        final byShort = {for (final s in d.surahs) s.short: s};
        for (var k = 0; k < 100; k++) {
          final qs = whichSurahQuestions(d, r, juzAmma: amma);
          expect(qs, hasLength(10));
          expect({for (final q in qs) q.answer}, hasLength(10));
          for (final q in qs) {
            final s = byShort[q.answer]!;
            expect(where[q.quran], [s.n], reason: '${q.quran}');
            expect(q.quran!.length, lessThanOrEqualTo(140));
            expect(q.options, hasLength(4));
            expect(q.options.toSet(), hasLength(4));
            expect(q.options, contains(q.answer));
            for (final o in q.options) {
              final other = byShort[o]!;
              if (amma) expect(other.n, greaterThanOrEqualTo(78));
              expect((other.n - s.n).abs(), lessThanOrEqualTo(8));
            }
            expect(q.note, startsWith('سورة ${s.short}، آية '));
          }
        }
      });
    }

    test('an ayah found in two surahs, or many times in one, is never asked', () {
      final r = math.Random(23);
      // «وَيْلٌ يَوْمَئِذٍ لِّلْمُكَذِّبِينَ» is in المرسلات ten times and in المطففين once.
      expect(whichSurahAt(d, r, d.surahs[82], 10, juzAmma: true), isNull);
      expect(whichSurahAt(d, r, d.surahs[76], 15, juzAmma: true), isNull);
      // الٓمٓ opens six surahs.
      expect(whichSurahAt(d, r, d.surahs[1], 1, juzAmma: false), isNull);
      expect(whichSurahAt(d, r, d.surahs[111], 1, juzAmma: true), isNotNull);
    });
  });

  test('«تحدي اليوم»: days in a row', () {
    const none = (last: '', run: 0, best: 0, days: 0);
    final one = runAfter(none, '2026-12-09');
    expect(one, (last: '2026-12-09', run: 1, best: 1, days: 1));
    // The same day again changes nothing.
    expect(runAfter(one, '2026-12-09'), one);
    final two = runAfter(one, '2026-12-10');
    expect(two, (last: '2026-12-10', run: 2, best: 2, days: 2));
    // A day missed: the run starts again, the longest run stays.
    final again = runAfter(two, '2026-12-12');
    expect(again, (last: '2026-12-12', run: 1, best: 2, days: 3));
    // Across a month and a year.
    expect(runAfter((last: '2026-12-31', run: 5, best: 7, days: 20), '2027-01-01'), (last: '2027-01-01', run: 6, best: 7, days: 21));
    expect(runAfter((last: '2027-02-28', run: 7, best: 7, days: 9), '2027-03-01').run, 8);
    // The run still counts the day after, before that day's challenge is done; not two days after.
    expect(runNow(two, '2026-12-10'), 2);
    expect(runNow(two, '2026-12-11'), 2);
    expect(runNow(two, '2026-12-12'), 0);
    expect(runNow(none, '2026-12-09'), 0);
    expect(challengeRunOf({'last': '2026-12-09', 'run': 3, 'best': 4, 'days': 9}), (last: '2026-12-09', run: 3, best: 4, days: 9));
    expect(challengeRunOf({}), none);
  });

  group('«احزر السورة»', () {
    test('four clues for every surah, from the mushaf', () {
      for (final s in d.surahs) {
        final c = surahClues(d.surahs, s);
        expect(c, hasLength(4));
        expect(c[0], 'عدد آياتها ${toAr(s.ayahs)}');
        expect(c[1], 'تبدأ في الجزء ${toAr(s.fromJuz)}');
        expect(c[2], 'تبدأ في الصفحة ${toAr(d.ayah(s.n, 1)!.$1)} من المصحف');
        expect(c[3], s.n == 1 ? 'هي أول سورة في المصحف' : 'تأتي بعد سورة ${d.surahs[s.n - 2].short}');
      }
      expect([for (var k = 1; k <= 4; k++) guessPoints(k)], [4, 3, 2, 1]);
    });

    test('the surahs offered are three others near it', () {
      final r = math.Random(24);
      for (final s in d.surahs) {
        for (final from in [1, 78]) {
          if (s.n < from) continue;
          final near = nearSurahs(d.surahs, r, s, from: from);
          expect({for (final o in near) o.n}, hasLength(3));
          for (final o in near) {
            expect(o.n, isNot(s.n));
            expect(o.n, greaterThanOrEqualTo(from));
            expect((o.n - s.n).abs(), lessThanOrEqualTo(8));
          }
        }
      }
    });
  });

  test('the three screens have routes and search entries, and are in «اختباراتي»', () {
    for (final p in ['/which-surah', '/daily-challenge', '/guess-surah']) {
      expect(routeFor(p), isNotNull, reason: p);
      expect(searchPlaces.where((x) => x.$4 == p), hasLength(1), reason: p);
      expect(quizEntries.where((q) => q.route == p), hasLength(1), reason: p);
    }
    expect({for (final q in quizEntries) q.route}, hasLength(quizEntries.length));
    expect(bestLabel(BestKind.days, 3), 'أطول سلسلة أيام: ٣');
    expect(bestLabel(BestKind.days, 0), 'لم تجرّبه بعد');
  });

  for (final dark in [false, true]) {
    final look = dark ? 'dark' : 'light';

    testWidgets('$look: «مِن أي سورة؟» counts a right answer', (t) async {
      SharedPreferences.setMockInitialValues({});
      C.dark = dark;
      await t.binding.setSurfaceSize(const Size(390, 2800));
      await t.pumpWidget(_app(const WhichSurahScreen()));
      await _settle(t);
      expect(find.text('السؤال ١ من ١٠'), findsOneWidget);
      expect(find.text('من أي سورة هذه الآية؟'), findsOneWidget);
      expect(find.text('جزء عمّ'), findsOneWidget);
      // The ayah on screen is of the last juz': find its surah and tap it.
      final shown = where.entries.firstWhere((e) => e.value.first >= 78 && find.text(e.key).evaluate().isNotEmpty);
      final s = d.surahs[shown.value.single - 1];
      await t.tap(find.text(s.short).last);
      await _settle(t);
      expect(find.text('صحيح: ١'), findsOneWidget);
      expect(find.textContaining('سورة ${s.short}، آية '), findsOneWidget);
      expect(_errors(t), isEmpty);
      await _close(t);
    });

    testWidgets('$look: «تحدي اليوم» keeps the day\'s questions and counts the days', (t) async {
      SharedPreferences.setMockInitialValues({});
      C.dark = dark;
      await t.binding.setSurfaceSize(const Size(390, 3600));
      DailyChallengeScreenState state() => t.state<DailyChallengeScreenState>(find.byType(DailyChallengeScreen));
      Future<void> open(DateTime day) async {
        await t.pumpWidget(_app(DailyChallengeScreen(key: UniqueKey(), now: day, random: math.Random(day.day))));
        await _settle(t);
        // Each new app raises the locale note again: take it now, so that they do not add up.
        expect(_errors(t), isEmpty);
      }

      Future<void> next() async {
        await t.tap(find.text(state().at == challengeSize - 1 ? 'النتيجة' : 'السؤال التالي'));
        await _settle(t);
      }

      // The first day: the first answer by a tap, one answer wrong.
      await open(DateTime(2026, 12, 9));
      expect(state().qs, hasLength(challengeSize));
      expect(find.text('السؤال ١ من ٥'), findsOneWidget);
      expect(find.textContaining('أيامك المتتالية: ٠'), findsOneWidget);
      final asked = [for (final q in state().qs) '${q.ask}|${q.quran}'];
      await t.tap(find.text(state().qs[0].answer).last);
      await _settle(t);
      expect(find.text('صحيح: ١'), findsOneWidget);
      await next();
      final q2 = state().qs[1];
      state().pick(q2.options.firstWhere((o) => o != q2.answer));
      await _settle(t);
      await next();
      // Leaving in the middle and coming back the same day goes on from the third question.
      await open(DateTime(2026, 12, 9, 22));
      expect([for (final q in state().qs) '${q.ask}|${q.quran}'], asked);
      expect(find.text('السؤال ٣ من ٥'), findsOneWidget);
      for (var i = 2; i < challengeSize; i++) {
        state().pick(state().qs[i].answer);
        await _settle(t);
        // An answer given twice does not count twice.
        state().pick(state().qs[i].answer);
        await _settle(t);
        await next();
      }
      expect(find.text('٤ من ٥'), findsOneWidget);
      expect(find.text('أسئلة اليوم'), findsOneWidget);
      expect(find.textContaining('إجابتك: '), findsNWidgets(challengeSize));
      expect(find.textContaining('الصحيح: '), findsOneWidget);
      expect(await Store.get<Map>('dailyChallengeRun', {}), {'last': '2026-12-09', 'run': 1, 'best': 1, 'days': 1});
      expect(await Store.get<int>('dailyChallengeBest', 0), 1);
      expect([for (final m in await Mistakes.all()) '${m['t']}|${m['ask']}'], ['تحدي اليوم|${q2.ask}']);
      // Done: the same day shows the result again, not new questions.
      await open(DateTime(2026, 12, 9, 23));
      expect(find.text('٤ من ٥'), findsOneWidget);
      expect([for (final q in state().qs) '${q.ask}|${q.quran}'], asked);
      // The next day: new questions, and the run goes on.
      await open(DateTime(2026, 12, 10));
      expect(find.text('السؤال ١ من ٥'), findsOneWidget);
      expect(find.textContaining('أيامك المتتالية: ١'), findsOneWidget);
      expect(state().picks, isEmpty);
      for (var i = 0; i < challengeSize; i++) {
        state().pick(state().qs[i].answer);
        await _settle(t);
        await next();
      }
      expect(find.text('٥ من ٥'), findsOneWidget);
      expect(await Store.get<Map>('dailyChallengeRun', {}), {'last': '2026-12-10', 'run': 2, 'best': 2, 'days': 2});
      // Two days missed: the run is back at nothing until a challenge is done.
      await open(DateTime(2026, 12, 13));
      expect(find.textContaining('أيامك المتتالية: ٠'), findsOneWidget);
      expect(_errors(t), isEmpty);
      await _close(t);
    });

    testWidgets('$look: «احزر السورة» gives more points for fewer clues', (t) async {
      SharedPreferences.setMockInitialValues({});
      C.dark = dark;
      await t.binding.setSurfaceSize(const Size(390, 2800));
      await t.pumpWidget(_app(GuessSurahScreen(random: math.Random(6))));
      await _settle(t);
      final state = t.state<GuessSurahScreenState>(find.byType(GuessSurahScreen));
      expect(state.game, hasLength(guessRounds));
      expect({for (final s in state.game) s.n}, hasLength(guessRounds));
      Future<void> next() async {
        await t.tap(find.text(state.at == guessRounds - 1 ? 'النتيجة' : 'السورة التالية'));
        await _settle(t);
      }

      // The first surah: one clue on screen, a second asked for, then the right guess: three points.
      var clues = surahClues(d.surahs, state.surah);
      expect(find.text('السورة ١ من ٥'), findsOneWidget);
      expect(find.text(clues[0]), findsOneWidget);
      expect(find.text(clues[1]), findsNothing);
      expect(find.text('نقاط هذه السورة الآن: ٤'), findsOneWidget);
      await t.tap(find.text('تلميح آخر'));
      await _settle(t);
      expect(find.text(clues[1]), findsOneWidget);
      expect(find.text('نقاط هذه السورة الآن: ٣'), findsOneWidget);
      await t.tap(find.text(state.surah.short));
      await _settle(t);
      expect(state.points, 3);
      expect(find.text('أصبت! كسبت ٣ من ٤'), findsOneWidget);
      // Once guessed, every clue is shown and no more can be asked for.
      for (final c in clues) {
        expect(find.text(c), findsOneWidget);
      }
      expect(find.text('تلميح آخر'), findsNothing);
      await next();
      // The second: a wrong guess earns nothing and names the surah.
      final wrong = state.options.firstWhere((o) => o.n != state.surah.n);
      await t.tap(find.text(wrong.short));
      await _settle(t);
      expect(state.points, 3);
      expect(find.text('الصحيح: سورة ${state.surah.short}'), findsOneWidget);
      // A second guess does not count.
      state.guess(state.surah);
      expect(state.points, 3);
      await next();
      // The rest right on the first clue: four points each. All four clues can be asked for.
      for (var i = 2; i < guessRounds; i++) {
        if (i == 2) {
          for (var k = 0; k < 3; k++) {
            await t.tap(find.text('تلميح آخر'));
            await _settle(t);
          }
          clues = surahClues(d.surahs, state.surah);
          expect(find.text(clues[3]), findsOneWidget);
          expect(find.text('تلميح آخر'), findsNothing);
          expect(find.text('نقاط هذه السورة الآن: ١'), findsOneWidget);
        }
        await t.tap(find.text(state.surah.short));
        await _settle(t);
        await next();
      }
      expect(state.points, 3 + 1 + 4 + 4);
      expect(find.text('١٢ من ٢٠'), findsOneWidget);
      expect(await Store.get<int>('guessSurahBest', 0), 12);
      await t.tap(find.text('لعبة جديدة'));
      await _settle(t);
      expect([state.at, state.points, state.shown], [0, 0, 1]);
      expect(_errors(t), isEmpty);
      await _close(t);
    });
  }
}
