import 'dart:math' as math;
import 'package:flutter_localizations/flutter_localizations.dart' hide GlobalMaterialLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sadaqa_flutter/data/repo.dart';
import 'package:sadaqa_flutter/routes.dart';
import 'package:sadaqa_flutter/screens/duas.dart' show searchPlaces;
import 'package:sadaqa_flutter/screens/life_tools.dart';
import 'package:sadaqa_flutter/services/prayer.dart' show prayerKeys, weekdays, gregMonths;
import 'package:sadaqa_flutter/services/seasons.dart' show hijriOf;
import 'package:sadaqa_flutter/services/store.dart';
import 'package:sadaqa_flutter/theme.dart';
import 'package:sadaqa_flutter/util/ar.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// v1.50.0: «خريطة صلاتي», «عمري بالهجري» and «اختبار الأسماء الحسنى».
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

String _bare(String s) => s.replaceAll(RegExp('[ً-ٰٟـ]'), '');

void main() {
  late List<String> names, meanings;
  late List<dynamic> evidence;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final a = await Repo.load('asma') as Map;
    names = (a['ASMA'] as List).cast<String>();
    meanings = (a['MEANINGS'] as List).cast<String>();
    evidence = a['EVIDENCE'] as List;
  });

  group('«خريطة صلاتي»', () {
    // Wednesday 9 December 2026.
    final now = DateTime(2026, 12, 9, 15, 30);
    Map<String, dynamic> day(List<int> states) => {
          'prayers': {for (var i = 0; i < 5; i++) prayerKeys[i]: states[i]},
        };

    test('whole weeks from a Saturday up to today', () {
      final m = prayerMap({}, now);
      expect(m.days.first.weekday, DateTime.saturday);
      expect(m.days.last, DateTime(2026, 12, 9));
      expect(m.days, hasLength(17 * 7 + 5));
      expect(weekRow(DateTime(2026, 12, 5)), 0); // Saturday
      expect(weekRow(DateTime(2026, 12, 11)), 6); // Friday
      expect([m.fullDays, m.total, m.jamaah, m.span], [0, 0, 0, 0]);
      expect(m.weakest, isNull);
    });

    test('counts, congregation, shares and the prayer behind', () {
      final m = prayerMap({
        '2026-12-01': day([1, 2, 1, 1, 1]),
        '2026-12-02': day([0, 1, 1, 2, 1]),
        '2026-12-09': day([0, 1, 0, 0, 0]),
        // Outside the eighteen weeks: not counted.
        '2026-01-01': day([1, 1, 1, 1, 1]),
      }, now);
      expect(m.count['2026-12-01'], 5);
      expect(m.count['2026-12-02'], 4);
      expect(m.count['2026-12-03'], 0);
      expect([m.fullDays, m.total, m.jamaah], [1, 10, 2]);
      // From 1 December to today.
      expect(m.span, 9);
      expect(m.perPrayer, {'Fajr': 1, 'Dhuhr': 3, 'Asr': 2, 'Maghrib': 2, 'Isha': 2});
      expect(m.weakest, 'Fajr');
    });

    test('no prayer is singled out in the first week, or when all are equal', () {
      expect(prayerMap({'2026-12-05': day([0, 1, 1, 1, 1])}, now).weakest, isNull);
      expect(prayerMap({'2026-11-01': day([1, 1, 1, 1, 1])}, now).weakest, isNull);
    });
  });

  group('«عمري بالهجري»', () {
    test('born 1 January 2000, seen on 9 December 2026', () {
      final a = hijriAge(DateTime(2000, 1, 1), DateTime(2026, 12, 9, 10));
      expect((a.born.d, a.born.m, a.born.y), (24, 9, 1420));
      expect(a.greg, (26, 11, 8));
      expect(a.days, 9839);
      // Ramadan 1420 began before the birth; 1421 to 1447 began after it.
      expect(a.ramadans, 27);
      // Born on a Saturday: the first Friday is six days later.
      expect(a.fridays, 1405);
      expect([a.hijri.$1, a.hijri.$2], [27, 9]);
      expect(a.hijri.$3, inInclusiveRange(4, 7));
      // The next Hijri year is complete on 24 Ramadan 1448.
      final n = hijriOf(a.nextYear);
      expect((n.d, n.m, n.y), (24, 9, 1448));
      expect(a.toNext, inInclusiveRange(60, 110));
    });

    test('born today', () {
      final t = DateTime(2026, 12, 9);
      final a = hijriAge(t, t);
      expect(a.hijri, (0, 0, 0));
      expect(a.greg, (0, 0, 0));
      // The first Hijri year is complete a Hijri year from now, not today.
      expect(a.days, 0);
      expect(a.toNext, inInclusiveRange(353, 355));
      expect(a.fridays, 0);
    });

    test('a year old today by the Hijri count', () {
      final a = hijriAge(DateTime(2025, 12, 20), DateTime(2026, 12, 9));
      expect(a.hijri, (1, 0, 0));
      expect(a.greg.$1, 0);
      expect(a.toNext, 0);
    });

    test('the Hijri age is never behind the Gregorian one, and its parts stay in range', () {
      final today = DateTime(2026, 12, 9);
      final r = math.Random(5);
      for (var i = 0; i < 300; i++) {
        final birth = DateTime(1940 + r.nextInt(86), 1 + r.nextInt(12), 1 + r.nextInt(28));
        if (birth.isAfter(today)) continue;
        final a = hijriAge(birth, today);
        expect(a.hijri.$1, greaterThanOrEqualTo(a.greg.$1), reason: '$birth');
        expect(a.hijri.$2, inInclusiveRange(0, 11), reason: '$birth');
        expect(a.hijri.$3, inInclusiveRange(0, 29), reason: '$birth');
        expect(a.greg.$3, inInclusiveRange(0, 30), reason: '$birth');
        expect(a.toNext, inInclusiveRange(0, 355), reason: '$birth');
        expect(a.ramadans, inInclusiveRange(a.hijri.$1, a.hijri.$1 + 1), reason: '$birth');
      }
    });
  });

  group('«اختبار الأسماء الحسنى»', () {
    String name(String bare) => names.firstWhere((n) => _bare(n) == bare);

    test('names of one root are close', () {
      expect(namesClose(name('الغفار'), name('الغفور')), isTrue);
      expect(namesClose(name('القادر'), name('المقتدر')), isTrue);
      expect(namesClose(name('الرحمن'), name('الرحيم')), isTrue);
      expect(namesClose(name('الملك'), name('الرزاق')), isFalse);
    });

    test('ten clear questions, a hundred times', () {
      final r = math.Random(11);
      for (var k = 0; k < 100; k++) {
        final qs = namesQuestions(names, meanings, evidence, r);
        expect(qs, hasLength(10));
        expect({for (final q in qs) q.ask}, hasLength(10));
        for (final q in qs) {
          expect(q.options, hasLength(4), reason: q.ask);
          expect(q.options.toSet(), hasLength(4), reason: q.ask);
          expect(q.options, contains(q.answer), reason: q.ask);
          final i = q.wrapOptions ? meanings.indexOf(q.answer) : names.indexOf(q.answer);
          expect(i, greaterThanOrEqualTo(0), reason: q.ask);
          // The question is about that same name, and no other option is a name of its root.
          expect(q.ask, contains(q.wrapOptions ? names[i] : meanings[i]));
          for (final o in q.options.where((o) => o != q.answer)) {
            final j = q.wrapOptions ? meanings.indexOf(o) : names.indexOf(o);
            expect(namesClose(names[i], names[j]), isFalse, reason: '${names[i]} / ${names[j]}');
          }
        }
      }
    });
  });

  test('the three screens have routes and search entries', () {
    for (final p in ['/prayer-map', '/hijri-age', '/names-quiz']) {
      expect(routeFor(p), isNotNull, reason: p);
      expect(searchPlaces.where((x) => x.$4 == p), hasLength(1), reason: p);
    }
  });

  for (final dark in [false, true]) {
    final look = dark ? 'dark' : 'light';

    testWidgets('$look: «خريطة صلاتي» shows today and its prayers', (t) async {
      SharedPreferences.setMockInitialValues({});
      C.dark = dark;
      final now = DateTime.now();
      final days = [for (var i = 0; i < 8; i++) DateTime(now.year, now.month, now.day - i)];
      await Store.set('tracker', {
        for (final d in days)
          dateKey(d): {
            'prayers': {'Fajr': d == days.first ? 0 : 1, 'Dhuhr': 2, 'Asr': 1, 'Maghrib': 1, 'Isha': 1},
          },
      });
      await t.binding.setSurfaceSize(const Size(390, 2200));
      await t.pumpWidget(_app(const PrayerMapScreen()));
      await _settle(t);
      final today = '${weekdays[now.weekday % 7]} ${toAr(now.day)} ${gregMonths[now.month - 1]}';
      expect(find.bySemanticsLabel('$today: ٤ من ٥'), findsOneWidget);
      expect(find.text(today), findsOneWidget);
      expect(find.text('الظهر، جماعة'), findsOneWidget);
      expect(find.textContaining('أكثر صلاة تحتاج عنايتك: الفجر'), findsOneWidget);
      expect(_errors(t), isEmpty);
      await _close(t);
    });

    testWidgets('$look: «عمري بالهجري» reads the saved birth date', (t) async {
      SharedPreferences.setMockInitialValues({});
      C.dark = dark;
      await Store.set('birthDate', '2000-01-01');
      await t.binding.setSurfaceSize(const Size(390, 2200));
      await t.pumpWidget(_app(const HijriAgeScreen()));
      await _settle(t);
      expect(find.text('٢٤ رمضان ١٤٢٠ هـ'), findsOneWidget);
      expect(find.text('السبت ١ يناير ٢٠٠٠ م'), findsOneWidget);
      expect(find.textContaining('تتم سنة هجرية جديدة من عمرك'), findsOneWidget);
      await t.tap(find.text('امسح تاريخ ميلادي'));
      await _settle(t);
      expect(find.text('اضغط لتختاره'), findsOneWidget);
      expect(await Store.get<String>('birthDate', 'x'), '');
      expect(_errors(t), isEmpty);
      await _close(t);
    });

    testWidgets('$look: «اختبار الأسماء الحسنى» counts a right answer', (t) async {
      SharedPreferences.setMockInitialValues({});
      C.dark = dark;
      await t.binding.setSurfaceSize(const Size(390, 2200));
      await t.pumpWidget(_app(const NamesQuizScreen()));
      await _settle(t);
      expect(find.text('السؤال ١ من ١٠'), findsOneWidget);
      // The first question asks for the meaning of a name: tap that name's meaning.
      final i = List.generate(names.length, (i) => i).firstWhere((i) => find.text('ما معنى اسم الله «${names[i]}»؟').evaluate().isNotEmpty);
      await t.tap(find.text(meanings[i]));
      await _settle(t);
      expect(find.text('صحيح: ١'), findsOneWidget);
      expect(find.text('السؤال التالي'), findsOneWidget);
      expect(_errors(t), isEmpty);
      await _close(t);
    });
  }
}
