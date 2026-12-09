import 'dart:math' as math;
import 'package:flutter_localizations/flutter_localizations.dart' hide GlobalMaterialLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sadaqa_flutter/data/repo.dart';
import 'package:sadaqa_flutter/routes.dart';
import 'package:sadaqa_flutter/screens/duas.dart' show searchPlaces;
import 'package:sadaqa_flutter/screens/review_tools.dart' show MonthReportScreen;
import 'package:sadaqa_flutter/screens/study_tools.dart';
import 'package:sadaqa_flutter/screens/surah_tools.dart' show SurahData;
import 'package:sadaqa_flutter/services/prayer.dart' show gregMonths;
import 'package:sadaqa_flutter/services/store.dart';
import 'package:sadaqa_flutter/theme.dart';
import 'package:sadaqa_flutter/util/ar.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// v1.51.0: «الآية التالية», «مَن هو؟» and «حصاد السنة».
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

String _bare(String s) => s.replaceAll(RegExp('[^\u0621-\u064A\u0671]'), '');

void main() {
  late SurahData d;
  late List<Person> prophets, sahaba;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    d = await SurahData.load();
    prophets = people(await Repo.load('prophets') as Map, 'prophets');
    sahaba = people(await Repo.load('sahaba') as Map, 'sahaba');
  });

  group('«الآية التالية»', () {
    test('the answer is the ayah after it in the mushaf, a hundred times', () {
      final r = math.Random(3);
      for (var k = 0; k < 100; k++) {
        final amma = k.isEven;
        final qs = nextAyahQuestions(d, r, juzAmma: amma);
        expect(qs, hasLength(10));
        for (final q in qs) {
          expect(q.options, hasLength(4), reason: q.ask);
          expect({for (final o in q.options) _bare(o)}, hasLength(4), reason: q.ask);
          expect(q.options, contains(q.answer));
          final s = d.surahs.firstWhere((s) => q.ask.endsWith('من سورة ${s.short}؟'));
          if (amma) expect(s.n, greaterThanOrEqualTo(78));
          final texts = [for (var a = 1; a <= s.ayahs; a++) d.ayah(s.n, a)!.$2];
          // The ayah asked about is found once in its surah, so only one ayah follows it.
          expect(texts.where((t) => _bare(t) == _bare(q.quran!)), hasLength(1), reason: q.quran);
          final at = texts.indexOf(q.quran!);
          expect(texts[at + 1], q.answer);
          expect(q.note, 'هي الآية ${toAr(at + 2)} من سورة ${s.short}.');
          // Every option is an ayah of that surah, and none repeats the ayah asked about.
          for (final o in q.options) {
            expect(texts, contains(o));
            expect(_bare(o), isNot(_bare(q.quran!)));
          }
        }
      }
    });
  });

  group('«مَن هو؟»', () {
    test('the lists are read whole', () {
      expect(prophets, hasLength(25));
      expect(sahaba, hasLength(32));
      expect(sahaba.where((p) => p.woman), hasLength(5));
      // Every id set aside is one of them.
      final ids = {for (final p in [...prophets, ...sahaba]) p.id};
      expect(ids.containsAll(whoSkip), isTrue);
      expect(ids.containsAll(whoApart.keys) && ids.containsAll(whoApart.values), isTrue);
    });

    test('no description asked about is shared, or names its own answer', () {
      for (final list in [prophets, sahaba]) {
        final asked = list.where((p) => !whoSkip.contains(p.id)).toList();
        expect({for (final p in asked) p.title}, hasLength(asked.length));
        for (final p in asked) {
          expect(p.title, isNotEmpty, reason: p.name);
          expect(p.summary, isNotEmpty, reason: p.name);
          // The first word of the name that is not «أبو», «عبد», «أم»…
          final own = p.name.split(' ').firstWhere((w) => !['أبو', 'عبد', 'أم', 'ذو'].contains(w));
          expect(p.title.split(RegExp('[ ،]')), isNot(contains(own)), reason: '${p.name}: ${p.title}');
        }
      }
    });

    test('ten questions, a hundred times', () {
      final r = math.Random(9);
      for (var k = 0; k < 100; k++) {
        for (final isProphets in [true, false]) {
          final list = isProphets ? prophets : sahaba;
          final qs = whoQuestions(list, r, prophets: isProphets);
          expect(qs, hasLength(10));
          expect({for (final q in qs) q.answer}, hasLength(10));
          for (final q in qs) {
            expect(q.options.toSet(), hasLength(4), reason: q.ask);
            final p = list.firstWhere((p) => p.name == q.answer);
            expect(whoSkip, isNot(contains(p.id)));
            expect(q.ask, contains('«${p.title}»'));
            expect(q.ask, startsWith(isProphets ? 'مَن النبي:' : (p.woman ? 'مَن الصحابية:' : 'مَن الصحابي:')));
            final others = [for (final o in q.options.where((o) => o != q.answer)) list.firstWhere((x) => x.name == o)];
            // Women are offered against women, men against men.
            expect(others.every((o) => o.woman == p.woman), isTrue, reason: q.ask);
            for (final o in others) {
              expect(whoApart[p.id] == o.id || whoApart[o.id] == p.id, isFalse, reason: q.ask);
            }
          }
        }
      }
    });
  });

  group('«حصاد السنة»', () {
    final now = DateTime(2026, 12, 9, 15);
    final all = <String, dynamic>{
      '2026-12-01': {
        'prayers': {'Fajr': 1, 'Dhuhr': 2, 'Asr': 1, 'Maghrib': 1, 'Isha': 2},
        'habits': {'quran': true},
      },
      '2026-11-30': {
        'prayers': {'Fajr': 1, 'Dhuhr': 1},
        'habits': {'quran': true, 'witr': true},
      },
      '2025-06-10': {
        'prayers': {'Fajr': 1},
      },
    };

    test('the year we are in is counted up to today', () {
      final y = yearReport(all, const {}, 2026, now);
      expect(y.months, hasLength(12));
      // 2026 is not a leap year: 365 days, less the 22 left of December.
      expect(y.days, 343);
      expect([y.prayers, y.fullDays, y.jamaah], [7, 1, 2]);
      expect(y.habit('quran'), 2);
      expect(y.habit('witr'), 1);
      expect(y.habit('duha'), 0);
      expect(y.percent, 0);
      // December: 5 of 45. November: 2 of 150.
      expect(y.bestMonth, 12);
    });

    test('a past year is counted whole, an empty one has no best month', () {
      final y = yearReport(all, const {}, 2025, now);
      expect([y.days, y.prayers, y.bestMonth], [365, 1, 6]);
      expect(yearReport(all, const {}, 2024, now).days, 366);
      expect(yearReport(all, const {}, 2024, now).bestMonth, isNull);
      expect(yearReport(all, const {}, 2027, now).days, 0);
    });
  });

  test('the three screens have routes and search entries', () {
    for (final p in ['/next-ayah', '/who-is', '/year-report']) {
      expect(routeFor(p), isNotNull, reason: p);
      expect(searchPlaces.where((x) => x.$4 == p), hasLength(1), reason: p);
    }
  });

  for (final dark in [false, true]) {
    final look = dark ? 'dark' : 'light';

    testWidgets('$look: «الآية التالية» asks, and takes an answer', (t) async {
      SharedPreferences.setMockInitialValues({});
      C.dark = dark;
      await t.binding.setSurfaceSize(const Size(390, 2800));
      await t.pumpWidget(_app(const NextAyahScreen()));
      await _settle(t);
      expect(find.text('السؤال ١ من ١٠'), findsOneWidget);
      expect(find.textContaining('ما الآية التي تأتي بعد هذه الآية من سورة'), findsOneWidget);
      await t.tap(find.text('كل المصحف'));
      await _settle(t);
      expect(await Store.get<bool>('nextAyahAmma', true), isFalse);
      expect(find.text('السؤال ١ من ١٠'), findsOneWidget);
      expect(_errors(t), isEmpty);
      await _close(t);
    });

    testWidgets('$look: «مَن هو؟» asks about the prophets, then the companions', (t) async {
      SharedPreferences.setMockInitialValues({});
      C.dark = dark;
      await t.binding.setSurfaceSize(const Size(390, 2800));
      await t.pumpWidget(_app(const WhoIsScreen()));
      await _settle(t);
      expect(find.textContaining('مَن النبي: «'), findsOneWidget);
      await t.tap(find.text('الصحابة'));
      await _settle(t);
      expect(find.textContaining(RegExp('مَن الصحابي(ة)?: «')), findsOneWidget);
      expect(find.text('السؤال ١ من ١٠'), findsOneWidget);
      expect(_errors(t), isEmpty);
      await _close(t);
    });

    testWidgets('$look: «حصاد السنة» lists the months and opens one', (t) async {
      SharedPreferences.setMockInitialValues({});
      C.dark = dark;
      final now = DateTime.now();
      await Store.set('tracker', {
        dateKey(DateTime(now.year, 1, 1)): {
          'prayers': {'Fajr': 1, 'Dhuhr': 2, 'Asr': 1, 'Maghrib': 1, 'Isha': 1},
          'habits': {'quran': true},
        },
        dateKey(DateTime(now.year - 1, 3, 5)): {
          'prayers': {'Fajr': 1},
          'habits': {},
        },
      });
      await t.binding.setSurfaceSize(const Size(390, 2800));
      await t.pumpWidget(_app(const YearReportScreen()));
      await _settle(t);
      expect(find.text('سنة ${toAr(now.year)}'), findsOneWidget);
      for (final m in gregMonths) {
        expect(find.text(m), findsOneWidget);
      }
      expect(find.text('يوم واحد'), findsOneWidget);
      expect(find.text('سنة ${toAr(now.year - 1)}'), findsOneWidget);
      await t.tap(find.text(gregMonths[0]));
      await _settle(t);
      expect(find.byType(MonthReportScreen), findsOneWidget);
      expect(find.text('${gregMonths[0]} ${toAr(now.year)}'), findsOneWidget);
      expect(_errors(t), isEmpty);
      await _close(t);
    });
  }
}
