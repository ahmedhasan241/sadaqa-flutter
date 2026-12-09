import 'dart:math' as math;
import 'package:flutter_localizations/flutter_localizations.dart' hide GlobalMaterialLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sadaqa_flutter/data/repo.dart';
import 'package:sadaqa_flutter/routes.dart';
import 'package:sadaqa_flutter/screens/duas.dart' show searchPlaces;
import 'package:sadaqa_flutter/screens/extra_tools.dart';
import 'package:sadaqa_flutter/screens/surah_tools.dart' show SurahData;
import 'package:sadaqa_flutter/services/prayer.dart' show weekdays, gregMonths;
import 'package:sadaqa_flutter/services/store.dart';
import 'package:sadaqa_flutter/services/tracker.dart' show habits;
import 'package:sadaqa_flutter/theme.dart';
import 'package:sadaqa_flutter/util/ar.dart';
import 'package:sadaqa_flutter/widgets/ui.dart' show ChipBar;
import 'package:shared_preferences/shared_preferences.dart';

/// v1.50.0: «خريطة عاداتي», «اختبار المصطلحات» and «رتّب الآيات».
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
  late List<dynamic> terms, cats;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    d = await SurahData.load();
    final g = await Repo.load('glossary') as Map;
    terms = g['TERMS'] as List;
    cats = g['CATEGORIES'] as List;
  });

  group('«خريطة عاداتي»', () {
    // Wednesday 9 December 2026.
    final now = DateTime(2026, 12, 9, 15, 30);
    Map<String, dynamic> on(List<String> hs) => {
          'habits': {for (final h in hs) h: true},
        };

    test('nothing logged', () {
      final m = habitMap({}, now, 'quran');
      expect(m.days.first.weekday, DateTime.saturday);
      expect(m.days.last, DateTime(2026, 12, 9));
      expect(m.done, isEmpty);
      expect([m.streak, m.longest], [0, 0]);
      expect(m.perHabit.keys, [for (final h in habits) h.$1]);
      expect(m.perHabit.values.toSet(), {0});
    });

    test('days, the run up to today, and the longest run', () {
      final all = {
        // Five days in a row long before the window: they count for the longest run only.
        for (var i = 1; i <= 5; i++) '2026-01-0$i': on(['quran']),
        '2026-12-05': on(['quran', 'duha']),
        '2026-12-07': on(['quran']),
        '2026-12-08': on(['quran', 'witr']),
        '2026-12-09': on(['quran']),
        // A habit set back to false is not done.
        '2026-12-06': {
          'habits': {'quran': false, 'duha': true},
        },
      };
      final m = habitMap(all, now, 'quran');
      expect(m.done, {'2026-12-05', '2026-12-07', '2026-12-08', '2026-12-09'});
      expect([m.streak, m.longest], [3, 5]);
      expect(m.perHabit['quran'], 4);
      expect(m.perHabit['duha'], 2);
      expect(m.perHabit['witr'], 1);
      expect(m.perHabit['sadaqa'], 0);
    });

    test('a day not over yet does not break the run', () {
      final all = {'2026-12-06': on(['duha']), '2026-12-07': on(['duha']), '2026-12-08': on(['duha'])};
      expect(habitMap(all, now, 'duha').streak, 3);
      // Two days missed: the run is over.
      expect(habitMap(all, DateTime(2026, 12, 10), 'duha').streak, 0);
    });
  });

  group('«اختبار المصطلحات»', () {
    test('terms that hold each other are close', () {
      expect(termsClose('التوحيد', 'توحيد الربوبية'), isTrue);
      expect(termsClose('توحيد الربوبية', 'التوحيد'), isTrue);
      expect(termsClose('التوحيد', 'القياس'), isFalse);
    });

    test('ten clear questions, a hundred times', () {
      final r = math.Random(3);
      final ts = [for (final t in terms) t['t'] as String], ds = [for (final t in terms) t['d'] as String];
      for (var k = 0; k < 100; k++) {
        final qs = glossaryQuestions(terms, cats, r);
        expect(qs, hasLength(10));
        expect({for (final q in qs) q.ask}, hasLength(10));
        for (final q in qs) {
          expect(q.options, hasLength(4), reason: q.ask);
          expect(q.options.toSet(), hasLength(4), reason: q.ask);
          expect(q.options, contains(q.answer), reason: q.ask);
          final i = q.wrapOptions ? ds.indexOf(q.answer) : ts.indexOf(q.answer);
          expect(i, greaterThanOrEqualTo(0), reason: q.ask);
          expect(q.ask, contains(q.wrapOptions ? ts[i] : ds[i]));
          expect(q.note, startsWith('من باب: '));
          expect(q.note!.length, greaterThan('من باب: '.length));
          for (final o in q.options.where((o) => o != q.answer)) {
            final j = q.wrapOptions ? ds.indexOf(o) : ts.indexOf(o);
            expect(termsClose(ts[i], ts[j]), isFalse, reason: '${ts[i]} / ${ts[j]}');
          }
        }
      }
    });
  });

  group('«رتّب الآيات»', () {
    test('four different ayahs that follow each other', () {
      final r = math.Random(8);
      for (var k = 0; k < 300; k++) {
        final amma = k.isEven;
        final x = pickRun(d, r, juzAmma: amma);
        expect(x.texts, hasLength(4));
        expect(x.texts.toSet(), hasLength(4));
        if (amma) expect(x.surah, greaterThanOrEqualTo(78));
        expect(x.from + 3, lessThanOrEqualTo(d.surahs[x.surah - 1].ayahs));
        for (var i = 0; i < 4; i++) {
          expect(d.ayah(x.surah, x.from + i)!.$2, x.texts[i]);
        }
        expect(d.ayah(x.surah, x.from)!.$1, x.page);
      }
    });
  });

  test('the three screens have routes and search entries', () {
    for (final p in ['/habit-map', '/glossary-quiz', '/ayah-order']) {
      expect(routeFor(p), isNotNull, reason: p);
      expect(searchPlaces.where((x) => x.$4 == p), hasLength(1), reason: p);
    }
  });

  for (final dark in [false, true]) {
    final look = dark ? 'dark' : 'light';

    testWidgets('$look: «خريطة عاداتي» shows a habit and switches to another', (t) async {
      SharedPreferences.setMockInitialValues({});
      C.dark = dark;
      final now = DateTime.now();
      final days = [for (var i = 0; i < 6; i++) DateTime(now.year, now.month, now.day - i)];
      await Store.set('tracker', {
        for (final x in days)
          dateKey(x): {
            'prayers': {},
            'habits': {'morningAzkar': true, if (x != days.first) 'quran': true},
          },
      });
      await t.binding.setSurfaceSize(const Size(390, 2400));
      await t.pumpWidget(_app(const HabitMapScreen()));
      await _settle(t);
      final today = '${weekdays[now.weekday % 7]} ${toAr(now.day)} ${gregMonths[now.month - 1]}';
      expect(find.bySemanticsLabel('$today: تم'), findsOneWidget);
      expect(find.text(today), findsOneWidget);
      // The other habit was not logged today.
      final bar = find.descendant(of: find.byType(ChipBar<String>), matching: find.byType(Scrollable));
      await t.scrollUntilVisible(find.descendant(of: find.byType(ChipBar<String>), matching: find.text('ورد القرآن')), 80, scrollable: bar);
      await t.ensureVisible(find.descendant(of: find.byType(ChipBar<String>), matching: find.text('ورد القرآن')));
      await _settle(t);
      await t.tap(find.descendant(of: find.byType(ChipBar<String>), matching: find.text('ورد القرآن')));
      await _settle(t);
      expect(find.bySemanticsLabel('$today: لم يُسجَّل'), findsOneWidget);
      expect(await Store.get<String>('habitMapHabit', ''), 'quran');
      // A row of «عاداتك كلها» picks its habit too.
      await t.tap(find.text('أذكار المساء').last);
      await _settle(t);
      expect(await Store.get<String>('habitMapHabit', ''), 'eveningAzkar');
      expect(_errors(t), isEmpty);
      await _close(t);
    });

    testWidgets('$look: «اختبار المصطلحات» counts a right answer', (t) async {
      SharedPreferences.setMockInitialValues({});
      C.dark = dark;
      await t.binding.setSurfaceSize(const Size(390, 2400));
      await t.pumpWidget(_app(const GlossaryQuizScreen()));
      await _settle(t);
      expect(find.text('السؤال ١ من ١٠'), findsOneWidget);
      final i = List.generate(terms.length, (i) => i).firstWhere((i) => find.text('ما معنى «${terms[i]['t']}»؟').evaluate().isNotEmpty);
      await t.tap(find.text(terms[i]['d'] as String));
      await _settle(t);
      expect(find.text('صحيح: ١'), findsOneWidget);
      expect(find.textContaining('من باب: '), findsOneWidget);
      expect(_errors(t), isEmpty);
      await _close(t);
    });

    testWidgets('$look: «رتّب الآيات» counts a mistake, then finishes the round', (t) async {
      SharedPreferences.setMockInitialValues({});
      C.dark = dark;
      await t.binding.setSurfaceSize(const Size(390, 2400));
      await t.pumpWidget(_app(AyahOrderScreen(random: math.Random(4))));
      await _settle(t);
      final state = t.state<AyahOrderScreenState>(find.byType(AyahOrderScreen));
      final x = state.run!;
      expect(x.surah, greaterThanOrEqualTo(78));
      expect(find.text('الأخطاء: ٠'), findsOneWidget);
      // The last ayah first: a mistake.
      await t.tap(find.text(x.texts[3]));
      await _settle(t);
      expect(find.text('الأخطاء: ١'), findsOneWidget);
      for (final text in x.texts) {
        await t.tap(find.text(text));
        await _settle(t);
      }
      expect(find.textContaining('تم الترتيب.'), findsOneWidget);
      expect(find.textContaining('الآيات ${toAr(x.from)} إلى ${toAr(x.from + 3)}'), findsOneWidget);
      // A new round, this time without a mistake.
      await t.tap(find.text('جولة جديدة'));
      await _settle(t);
      final y = state.run!;
      for (final text in y.texts) {
        await t.tap(find.text(text));
        await _settle(t);
      }
      expect(find.textContaining('أحسنت! رتّبتها بلا خطأ.'), findsOneWidget);
      expect(await Store.get<int>('ayahOrderBest', 0), 1);
      expect(_errors(t), isEmpty);
      await _close(t);
    });
  }
}
