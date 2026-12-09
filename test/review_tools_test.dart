import 'dart:math' as math;
import 'package:flutter_localizations/flutter_localizations.dart' hide GlobalMaterialLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sadaqa_flutter/data/repo.dart';
import 'package:sadaqa_flutter/routes.dart';
import 'package:sadaqa_flutter/screens/duas.dart' show searchPlaces;
import 'package:sadaqa_flutter/screens/review_tools.dart';
import 'package:sadaqa_flutter/screens/surah_tools.dart' show SurahData;
import 'package:sadaqa_flutter/services/prayer.dart' show gregMonths;
import 'package:sadaqa_flutter/services/store.dart';
import 'package:sadaqa_flutter/theme.dart';
import 'package:sadaqa_flutter/util/ar.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// v1.50.0: «حصاد الشهر», «رتّب أحداث السيرة» and «الكلمة الناقصة».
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
  late List<SeerahEvent> events;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    d = await SurahData.load();
    events = seerahEvents(await Repo.load('seerah') as Map);
  });

  group('«حصاد الشهر»', () {
    final now = DateTime(2026, 12, 9, 15);
    final all = <String, dynamic>{
      '2026-12-01': {
        'prayers': {'Fajr': 1, 'Dhuhr': 2, 'Asr': 1, 'Maghrib': 1, 'Isha': 2},
        'habits': {'quran': true, 'duha': true},
      },
      '2026-12-02': {
        'prayers': {'Fajr': 0, 'Dhuhr': 1},
        'habits': {'quran': true, 'duha': false},
      },
      // Later than today: not counted yet.
      '2026-12-20': {
        'prayers': {'Fajr': 1},
      },
      '2026-11-30': {
        'prayers': {'Fajr': 1, 'Dhuhr': 1, 'Asr': 1, 'Maghrib': 1, 'Isha': 1},
      },
    };
    const pages = {'2026-12-01': 4, '2026-12-02': 3, '2026-11-30': 10};

    test('the month we are in is counted up to today', () {
      final m = monthReport(all, pages, 2026, 12, now);
      expect(m.days, 9);
      expect([m.prayers, m.fullDays, m.jamaah, m.pages], [6, 1, 2, 7]);
      expect(m.perPrayer, {'Fajr': 1, 'Dhuhr': 2, 'Asr': 1, 'Maghrib': 1, 'Isha': 1});
      expect(m.perHabit['quran'], 2);
      expect(m.perHabit['duha'], 1);
      expect(m.perHabit['witr'], 0);
      // 6 of 45.
      expect(m.percent, 13);
    });

    test('a past month is counted whole, a coming one not at all', () {
      final nov = monthReport(all, pages, 2026, 11, now);
      expect([nov.days, nov.prayers, nov.fullDays, nov.pages], [30, 5, 1, 10]);
      expect(nov.percent, 3);
      final jan = monthReport(all, pages, 2027, 1, now);
      expect([jan.days, jan.prayers, jan.percent], [0, 0, 0]);
      // February of a leap year.
      expect(monthReport({}, {}, 2024, 2, now).days, 29);
    });

    test('the first logged month', () {
      expect(firstLoggedMonth(all, now), (2026, 11));
      expect(firstLoggedMonth({}, now), (2026, 12));
    });
  });

  group('«رتّب أحداث السيرة»', () {
    test('the timeline is read whole and in order', () {
      expect(events, hasLength(64));
      expect([for (final e in events) e.at], List.generate(64, (i) => i));
      expect(events.every((e) => e.title.isNotEmpty), isTrue);
    });

    test('four different events, in order and never side by side', () {
      final r = math.Random(2);
      for (var k = 0; k < 300; k++) {
        final x = pickEvents(events, r);
        expect(x, hasLength(4));
        expect({for (final e in x) e.title}, hasLength(4));
        for (var i = 1; i < 4; i++) {
          expect(x[i].at - x[i - 1].at, greaterThanOrEqualTo(2));
        }
      }
    });
  });

  group('«الكلمة الناقصة»', () {
    test('ten ayahs with one word out, a hundred times', () {
      final r = math.Random(6);
      for (var k = 0; k < 100; k++) {
        final amma = k.isEven;
        final qs = missingWordQuestions(d, r, juzAmma: amma);
        expect(qs, hasLength(10));
        for (final q in qs) {
          expect(q.options, hasLength(4), reason: q.ask);
          expect(q.options.toSet(), hasLength(4), reason: q.ask);
          expect(q.options, contains(q.answer), reason: q.ask);
          expect('.....'.allMatches(q.quran!), hasLength(1), reason: q.quran);
          // Put back, the word gives the ayah as it is in the mushaf.
          final whole = q.quran!.replaceFirst('.....', q.answer);
          expect(q.note, '﴿$whole﴾');
          final s = d.surahs.firstWhere((s) => q.ask.endsWith('من سورة ${s.short}؟'));
          if (amma) expect(s.n, greaterThanOrEqualTo(78));
          expect([for (var a = 1; a <= s.ayahs; a++) d.ayah(s.n, a)!.$2], contains(whole));
          // No other option is a word of that ayah.
          for (final o in q.options.where((o) => o != q.answer)) {
            expect(whole.split(' '), isNot(contains(o)), reason: q.ask);
          }
        }
      }
    });
  });

  test('the three screens have routes and search entries', () {
    for (final p in ['/month-report', '/seerah-order', '/missing-word']) {
      expect(routeFor(p), isNotNull, reason: p);
      expect(searchPlaces.where((x) => x.$4 == p), hasLength(1), reason: p);
    }
  });

  for (final dark in [false, true]) {
    final look = dark ? 'dark' : 'light';

    testWidgets('$look: «حصاد الشهر» shows this month and goes back one', (t) async {
      SharedPreferences.setMockInitialValues({});
      C.dark = dark;
      final now = DateTime.now();
      final before = DateTime(now.year, now.month, 0);
      await Store.set('tracker', {
        dateKey(DateTime(now.year, now.month, 1)): {
          'prayers': {'Fajr': 1, 'Dhuhr': 2, 'Asr': 1, 'Maghrib': 1, 'Isha': 1},
          'habits': {'quran': true},
        },
        dateKey(before): {
          'prayers': {'Fajr': 1},
          'habits': {},
        },
      });
      await t.binding.setSurfaceSize(const Size(390, 2600));
      await t.pumpWidget(_app(const MonthReportScreen()));
      await _settle(t);
      expect(find.text('${gregMonths[now.month - 1]} ${toAr(now.year)}'), findsOneWidget);
      expect(find.text('${toAr(1)} من ${toAr(now.day)}'), findsNWidgets(5));
      expect(find.text('يوم واحد'), findsOneWidget);
      await t.tap(find.text('الشهر السابق'));
      await _settle(t);
      expect(find.text('${gregMonths[before.month - 1]} ${toAr(before.year)}'), findsOneWidget);
      expect(find.text('${toAr(1)} من ${toAr(before.day)}'), findsOneWidget);
      // That is the first logged month: no way further back.
      expect(_errors(t), isEmpty);
      await _close(t);
    });

    testWidgets('$look: «رتّب أحداث السيرة» counts a mistake, then finishes the round', (t) async {
      SharedPreferences.setMockInitialValues({});
      C.dark = dark;
      await t.binding.setSurfaceSize(const Size(390, 2600));
      await t.pumpWidget(_app(SeerahOrderScreen(random: math.Random(4))));
      await _settle(t);
      final state = t.state<SeerahOrderScreenState>(find.byType(SeerahOrderScreen));
      final x = state.run;
      await t.tap(find.text(x[3].title));
      await _settle(t);
      expect(find.text('الأخطاء: ١'), findsOneWidget);
      for (final e in x) {
        await t.tap(find.text(e.title));
        await _settle(t);
      }
      expect(find.textContaining('تم الترتيب.'), findsOneWidget);
      expect(find.text('الترتيب الصحيح'), findsOneWidget);
      await t.tap(find.text('جولة جديدة'));
      await _settle(t);
      for (final e in state.run) {
        await t.tap(find.text(e.title));
        await _settle(t);
      }
      expect(find.text('أحسنت! رتّبتها بلا خطأ.'), findsOneWidget);
      expect(await Store.get<int>('seerahOrderBest', 0), 1);
      expect(_errors(t), isEmpty);
      await _close(t);
    });

    testWidgets('$look: «الكلمة الناقصة» asks, and switches to the whole mushaf', (t) async {
      SharedPreferences.setMockInitialValues({});
      C.dark = dark;
      await t.binding.setSurfaceSize(const Size(390, 2600));
      await t.pumpWidget(_app(const MissingWordScreen()));
      await _settle(t);
      expect(find.text('السؤال ١ من ١٠'), findsOneWidget);
      expect(find.textContaining('ما الكلمة الناقصة من الآية'), findsOneWidget);
      expect(find.textContaining('.....'), findsOneWidget);
      await t.tap(find.text('كل المصحف'));
      await _settle(t);
      expect(await Store.get<bool>('missingWordAmma', true), isFalse);
      expect(find.text('السؤال ١ من ١٠'), findsOneWidget);
      expect(_errors(t), isEmpty);
      await _close(t);
    });
  }
}
