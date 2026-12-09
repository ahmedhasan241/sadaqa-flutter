import 'dart:math' as math;
import 'package:flutter_localizations/flutter_localizations.dart' hide GlobalMaterialLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sadaqa_flutter/data/repo.dart';
import 'package:sadaqa_flutter/routes.dart';
import 'package:sadaqa_flutter/screens/duas.dart' show searchPlaces;
import 'package:sadaqa_flutter/screens/life_tools.dart' show namesClose;
import 'package:sadaqa_flutter/screens/record_tools.dart';
import 'package:sadaqa_flutter/screens/surah_tools.dart' show SurahData;
import 'package:sadaqa_flutter/services/store.dart';
import 'package:sadaqa_flutter/theme.dart';
import 'package:sadaqa_flutter/util/ar.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// v1.51.0: «أرقامي القياسية», «وصّل» and «اختباراتي».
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

const _five = {'Fajr': 1, 'Dhuhr': 2, 'Asr': 1, 'Maghrib': 1, 'Isha': 1};

void main() {
  late SurahData d;
  late Map<String, List<MatchPair>> pools;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    d = await SurahData.load();
    final asma = await Repo.load('asma') as Map;
    pools = {
      'names': namePairs((asma['ASMA'] as List).cast<String>(), (asma['MEANINGS'] as List).cast<String>()),
      'surahs': surahPairs(d),
      'people': peoplePairs(await Repo.load('prophets') as Map, await Repo.load('sahaba') as Map),
    };
  });

  group('«أرقامي القياسية»', () {
    final now = DateTime(2026, 12, 9, 15);
    // Five full days (1–5 November), a gap, then three full days up to yesterday; today has Fajr only.
    final all = <String, dynamic>{
      for (var day = 1; day <= 5; day++)
        '2026-11-0$day': {
          'prayers': _five,
          'habits': {'quran': true, 'duha': day <= 2},
        },
      '2026-11-06': {
        'prayers': {'Fajr': 1},
        'habits': {'quran': true},
      },
      for (var day = 6; day <= 8; day++)
        '2026-12-0$day': {
          'prayers': _five,
          'habits': {'witr': true},
        },
      '2026-12-09': {
        'prayers': {'Fajr': 1},
        'habits': {},
      },
      // Later than today, and a day with nothing in it: neither counts.
      '2026-12-25': {'prayers': _five},
      '2026-10-01': {'prayers': {'Fajr': 0}, 'habits': {'quran': false}},
    };
    const pages = {'2026-11-02': 7, '2026-12-07': 12, '2026-12-08': 12, '2026-12-30': 40};

    test('the totals start at the first day with something logged', () {
      final r = records(all, pages, now);
      expect(r.first, DateTime(2026, 11, 1));
      expect(r.days, 10);
      expect(r.prayers, 5 * 5 + 1 + 3 * 5 + 1);
      expect(r.jamaah, 8);
    });

    test('the longest runs and the run up to today', () {
      final r = records(all, pages, now);
      expect(r.full, (length: 5, end: DateTime(2026, 11, 5)));
      // Today is not complete yet, which does not break the run.
      expect(r.current, 3);
      expect(r.fajr, (length: 6, end: DateTime(2026, 11, 6)));
      expect(r.habitRun, ('quran', (length: 6, end: DateTime(2026, 11, 6))));
      expect(r.topHabit, ('quran', 6));
    });

    test('the best reading day and the best month', () {
      final r = records(all, pages, now);
      // Two days with twelve pages: the later one. The day after today is not counted.
      expect(r.topPages, (DateTime(2026, 12, 8), 12));
      // November: 26 of 150 (17٪). December so far: 16 of 45 (35٪).
      expect(r.bestMonth, (2026, 12, 35));
    });

    test('an empty log has no records', () {
      final r = records({}, {}, now);
      expect(r.first, isNull);
      expect([r.days, r.prayers, r.full.length, r.current, r.fajr.length], [0, 0, 0, 0, 0]);
      expect([r.habitRun, r.topHabit, r.topPages, r.bestMonth], [null, null, null, null]);
    });

    test('of two equal runs the later one is kept', () {
      final two = <String, dynamic>{
        '2026-12-01': {'prayers': _five},
        '2026-12-02': {'prayers': _five},
        '2026-12-05': {'prayers': _five},
        '2026-12-06': {'prayers': _five},
      };
      expect(records(two, {}, now).full, (length: 2, end: DateTime(2026, 12, 6)));
      expect(records(two, {}, now).current, 0);
    });
  });

  group('«وصّل»', () {
    test('the three sets are large enough', () {
      expect(pools['names']!.length, greaterThan(60));
      expect(pools['surahs']!.length, greaterThan(40));
      expect(pools['people']!.length, greaterThan(25));
      for (final p in pools.values.expand((x) => x)) {
        expect(p.a, isNotEmpty);
        expect(p.b.length, inInclusiveRange(1, 60), reason: p.a);
      }
    });

    test('the first ayahs offered belong to one surah only', () {
      for (final p in pools['surahs']!) {
        expect(d.surahs.where((s) => s.first == p.b), hasLength(1), reason: p.a);
      }
      // «الٓمٓ» opens six surahs, and «طه» is the name of its surah.
      expect(pools['surahs']!.where((p) => p.a == 'سورة ${d.surahs[1].short}' || p.a == 'سورة ${d.surahs[19].short}'), isEmpty);
    });

    test('five different pairs, three hundred times', () {
      final r = math.Random(7);
      for (var k = 0; k < 300; k++) {
        for (final e in pools.entries) {
          final x = matchRound(e.value, r, apart: e.key == 'names' ? namesClose : null);
          expect(x, hasLength(5));
          expect({for (final p in x) p.a}, hasLength(5));
          expect({for (final p in x) p.b}, hasLength(5));
          if (e.key == 'names') {
            for (final p in x) {
              for (final o in x) {
                if (p != o) expect(namesClose(p.a, o.a), isFalse, reason: '${p.a} / ${o.a}');
              }
            }
          }
        }
      }
    });
  });

  group('«اختباراتي»', () {
    test('every quiz opens, and no store key is listed twice', () {
      final keys = [for (final q in quizEntries) ...q.keys];
      expect(keys.toSet(), hasLength(keys.length));
      for (final q in quizEntries) {
        expect(routeFor(q.route), isNotNull, reason: q.route);
      }
    });

    test('the words for a best score', () {
      expect(bestLabel(BestKind.ofTen, 0), 'لم تجرّبه بعد');
      expect(bestLabel(BestKind.ofTen, 8), 'أفضل نتيجة: ٨ من ١٠');
      expect(bestLabel(BestKind.rounds, 3), 'أفضل سلسلة بلا خطأ: ٣');
      expect(bestLabel(BestKind.plain, 12), 'أفضل نتيجة: ١٢');
    });
  });

  test('the three screens have routes and search entries', () {
    for (final p in ['/records', '/match', '/my-quizzes']) {
      expect(routeFor(p), isNotNull, reason: p);
      expect(searchPlaces.where((x) => x.$4 == p), hasLength(1), reason: p);
    }
  });

  for (final dark in [false, true]) {
    final look = dark ? 'dark' : 'light';

    testWidgets('$look: «أرقامي القياسية» shows the runs, and an empty log', (t) async {
      SharedPreferences.setMockInitialValues({});
      C.dark = dark;
      await t.binding.setSurfaceSize(const Size(390, 2800));
      await t.pumpWidget(_app(const RecordsScreen()));
      await _settle(t);
      expect(find.textContaining('سجّل صلواتك وأعمالك'), findsOneWidget);
      expect(find.text('متابعة العبادات'), findsOneWidget);
      expect(_errors(t), isEmpty);
      await _close(t);

      final now = DateTime.now();
      await Store.set('tracker', {
        for (var i = 1; i <= 3; i++)
          dateKey(DateTime(now.year, now.month, now.day - i)): {
            'prayers': _five,
            'habits': {'quran': true},
          },
      });
      await t.pumpWidget(_app(const RecordsScreen()));
      await _settle(t);
      // The longest run, the run now and the Fajr run are all three days.
      expect(find.text('٣ أيام'), findsNWidgets(3));
      expect(find.text('هذا رقمك القياسي، واصل!'), findsOneWidget);
      expect(find.text('مستمرة حتى الآن'), findsNWidgets(3));
      expect(find.textContaining('ورد القرآن: ٣ أيام'), findsNWidgets(2));
      expect(_errors(t), isEmpty);
      await _close(t);
    });

    testWidgets('$look: «وصّل» counts a mistake, then finishes the round', (t) async {
      SharedPreferences.setMockInitialValues({});
      C.dark = dark;
      await t.binding.setSurfaceSize(const Size(390, 2800));
      await t.pumpWidget(_app(MatchScreen(random: math.Random(5))));
      await _settle(t);
      final state = t.state<MatchScreenState>(find.byType(MatchScreen));
      var x = state.round;
      await t.tap(find.text(x[0].a));
      await t.pump();
      await t.tap(find.text(x[1].b));
      await _settle(t);
      expect(find.text('الأخطاء: ١'), findsOneWidget);
      for (final p in x) {
        await t.tap(find.text(p.b));
        await t.pump();
        await t.tap(find.text(p.a));
        await _settle(t);
      }
      expect(find.text('أحسنت، اكتملت الجولة'), findsOneWidget);
      await t.tap(find.text('جولة جديدة'));
      await _settle(t);
      x = state.round;
      for (final p in x) {
        await t.tap(find.text(p.a));
        await t.pump();
        await t.tap(find.text(p.b));
        await _settle(t);
      }
      expect(await Store.get<int>('matchBest', 0), 1);
      await t.tap(find.text('أوائل السور'));
      await _settle(t);
      expect(await Store.get<String>('matchSet', ''), 'surahs');
      expect(find.text(state.round[0].a), findsOneWidget);
      expect(state.round[0].a, startsWith('سورة '));
      expect(_errors(t), isEmpty);
      await _close(t);
    });

    testWidgets('$look: «اختباراتي» lists the quizzes with their best scores', (t) async {
      SharedPreferences.setMockInitialValues({});
      C.dark = dark;
      await Store.set('surahQuizBest', 10);
      await Store.set('missingWordBestAmma', 7);
      await Store.set('missingWordBest', 4);
      await Store.set('seerahOrderBest', 2);
      await t.binding.setSurfaceSize(const Size(390, 2800));
      await t.pumpWidget(_app(const MyQuizzesScreen()));
      await _settle(t);
      for (final q in quizEntries) {
        expect(find.text(q.title), findsOneWidget);
      }
      expect(find.text('أفضل نتيجة: ١٠ من ١٠'), findsOneWidget);
      expect(find.text('أفضل نتيجة: ٧ من ١٠'), findsOneWidget);
      expect(find.text('أفضل سلسلة بلا خطأ: ٢'), findsOneWidget);
      expect(find.text('لم تجرّبه بعد'), findsNWidgets(quizEntries.length - 3));
      await t.tap(find.text('وصّل'));
      await _settle(t);
      expect(find.byType(MatchScreen), findsOneWidget);
      expect(_errors(t), isEmpty);
      await _close(t);
    });
  }
}
