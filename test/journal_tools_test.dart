import 'package:flutter_localizations/flutter_localizations.dart' hide GlobalMaterialLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sadaqa_flutter/routes.dart';
import 'package:sadaqa_flutter/screens/duas.dart' show searchPlaces;
import 'package:sadaqa_flutter/screens/journal_tools.dart';
import 'package:sadaqa_flutter/services/store.dart';
import 'package:sadaqa_flutter/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// v1.51.0: «أهداف الأسبوع», «سجلّ يومي» and «يوميات القراءة».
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
  // A Wednesday; its week began on Saturday 5 December.
  final now = DateTime(2026, 12, 9, 15);
  const five = {'Fajr': 1, 'Dhuhr': 1, 'Asr': 2, 'Maghrib': 1, 'Isha': 1};

  setUpAll(TestWidgetsFlutterBinding.ensureInitialized);

  test('pages are told as runs of pages in a row', () {
    expect(pageRanges([3, 1, 2, 7, 10, 9, 2]), [(1, 3), (7, 7), (9, 10)]);
    expect(pageRanges([]), isEmpty);
    expect(rangesLabel([3, 1, 2, 7, 10, 9]), '١ إلى ٣، ٧، ٩ إلى ١٠');
    expect(rangesLabel([604]), '٦٠٤');
    expect(weekdayDate(now), 'الأربعاء ٩ ديسمبر');
  });

  group('«أهداف الأسبوع»', () {
    test('the week runs from Saturday to Friday', () {
      expect(weekStart(now), DateTime(2026, 12, 5));
      expect(weekStart(DateTime(2026, 12, 5, 23)), DateTime(2026, 12, 5));
      expect(weekStart(DateTime(2026, 12, 11)), DateTime(2026, 12, 5));
      expect(weekStart(DateTime(2026, 12, 12)), DateTime(2026, 12, 12));
      // Across a month's start.
      expect(weekStart(DateTime(2026, 12, 1)), DateTime(2026, 11, 28));
      expect([for (var d = 5; d <= 12; d++) weekDaysLeft(DateTime(2026, 12, d))], [7, 6, 5, 4, 3, 2, 1, 7]);
    });

    test('a kept target must be one of those offered', () {
      final pages = goalKinds[1];
      expect([for (final k in goalKinds) k.id], ['prayers', 'pages', 'habits', 'quiz']);
      expect([for (final k in goalKinds) goalTarget({}, k)], [35, 20, 14, 30]);
      expect([goalTarget({'pages': 70}, pages), goalTarget({'pages': 71}, pages), goalTarget({'pages': 'x'}, pages)], [70, 20, 20]);
      expect(goalKinds.every((k) => k.choices.contains(k.start)), isTrue);
    });

    test('the progress counts from Saturday to today, and the week before whole', () {
      final asked = <String, List<String>>{};
      final p = goalProgress({'quiz': 10}, (m, day) {
        asked.putIfAbsent(m, () => []).add(day);
        return switch (m) { 'prayers' => 5, 'pages' => 9, 'quiz' => 3, _ => 0 };
      }, now);
      expect(asked['prayers']!.take(5), ['2026-12-05', '2026-12-06', '2026-12-07', '2026-12-08', '2026-12-09']);
      expect(asked['prayers']!.skip(5).toSet(), {for (var d = 28; d <= 30; d++) '2026-11-$d', for (var d = 1; d <= 4; d++) '2026-12-0$d'});
      // Five days so far, three left (Wednesday, Thursday, Friday).
      expect([for (final x in p) (x.kind.id, x.target, x.done, x.last, x.left, x.perDay)], [
        ('prayers', 35, 25, 35, 10, 4),
        ('pages', 20, 45, 63, 0, 0),
        ('habits', 14, 0, 0, 14, 5),
        ('quiz', 10, 15, 21, 0, 0),
      ]);
      expect([for (final x in p) goalLeftLabel(x)], ['الباقي ١٠، أي ٤ في اليوم حتى الجمعة', 'تحقّق الهدف', 'الباقي ١٤، أي ٥ في اليوم حتى الجمعة', 'تحقّق الهدف']);
      // More than a day can carry is not asked of a day: 35 prayers in three days, 35 habits in one.
      final none = goalProgress({'habits': 35}, (_, _) => 0, now);
      expect((none[0].perDay, goalLeftLabel(none[0])), (12, 'الباقي ٣٥'));
      expect(goalLeftLabel(goalProgress({'habits': 35}, (_, _) => 0, DateTime(2026, 12, 11))[2]), 'الباقي ٣٥');
      expect(goalLeftLabel(none[1]), 'الباقي ٢٠، أي ٧ في اليوم حتى الجمعة');
    });
  });

  test('«سجلّ يومي»: what a day holds', () {
    final tracker = {
      '2026-12-09': {
        'prayers': {'Fajr': 1, 'Dhuhr': 2, 'Asr': 0, 'Maghrib': 7},
        'habits': {'witr': true, 'duha': true, 'quran': false, 'unknown': true},
      },
      '2026-12-08': 'junk',
    };
    final d = dayLogOf('2026-12-09', tracker: tracker, pages: {'2026-12-09': {9, 1, 2}}, quiz: {
      '2026-12-09': {'n': 2, 'q': 15, 'r': 9, 't': ['تحدي اليوم']},
    });
    expect(d.prayers, {'Fajr': 1, 'Dhuhr': 2, 'Asr': 0, 'Maghrib': 2, 'Isha': 0});
    // In the order of «متابعة العبادات», not of the log.
    expect(d.habits, ['صلاة الضحى', 'الوتر / قيام الليل']);
    expect(d.pages, [1, 2, 9]);
    expect([d.quiz.asked, d.quiz.right, d.quiz.titles], [15, 9, ['تحدي اليوم']]);
    expect(dayEmpty(d), isFalse);
    expect(dayEmpty(dayLogOf('2026-12-08', tracker: tracker, pages: const {}, quiz: const {})), isTrue);
  });

  test('«يوميات القراءة»: the days read, the newest first', () {
    final l = readDays({
      '2026-11-30': {5, 4},
      '2026-12-09': {3, 1, 2},
      '2026-12-01': <int>{},
      'junk': {1},
    });
    expect([for (final d in l) [d.day, d.pages]], [
      ['2026-12-09', [1, 2, 3]],
      ['2026-11-30', [4, 5]],
    ]);
    expect(monthLabel('2026-11-30'), 'نوفمبر ٢٠٢٦');
  });

  test('the three screens have routes and search entries', () {
    for (final p in ['/week-goals', '/day-log', '/reading-log']) {
      expect(routeFor(p), isNotNull, reason: p);
      expect(searchPlaces.where((x) => x.$4 == p), hasLength(1), reason: p);
    }
  });

  for (final dark in [false, true]) {
    final look = dark ? 'dark' : 'light';

    testWidgets('$look: «أهداف الأسبوع» counts the week and keeps the picked target', (t) async {
      SharedPreferences.setMockInitialValues({});
      C.dark = dark;
      await Store.set('tracker', {
        for (var d = 5; d <= 9; d++) '2026-12-0$d': {'prayers': five, 'habits': {}},
        // Last week: two days.
        '2026-12-01': {'prayers': five, 'habits': {'duha': true}},
        '2026-12-03': {'prayers': five, 'habits': {}},
      });
      await Store.set('pagesRead', {
        '2026-12-09': [for (var p = 1; p <= 12; p++) p],
      });
      await t.binding.setSurfaceSize(const Size(390, 2800));
      await t.pumpWidget(_app(WeekGoalsScreen(now: now)));
      await _settle(t);
      expect(find.text('٢٥ من ٣٥'), findsOneWidget);
      expect(find.text('الباقي ١٠، أي ٤ في اليوم حتى الجمعة'), findsOneWidget);
      expect(find.text('الأسبوع الماضي: ١٠'), findsOneWidget);
      expect(find.text('١٢ من ٢٠'), findsOneWidget);
      expect(find.text('الباقي ٨، أي ٣ في اليوم حتى الجمعة'), findsOneWidget);
      expect(find.text('تحقّق الهدف'), findsNothing);
      // A lower target is met at once, and is kept.
      await t.tap(find.text('٢٥'));
      await _settle(t);
      expect(find.text('٢٥ من ٢٥'), findsOneWidget);
      expect(find.text('تحقّق الهدف'), findsOneWidget);
      expect(await Store.get<Map>('weekGoals', {}), {'prayers': 25});
      expect(_errors(t), isEmpty);
      await _close(t);
    });

    testWidgets('$look: «سجلّ يومي» shows the day and moves a day back and forth', (t) async {
      SharedPreferences.setMockInitialValues({});
      C.dark = dark;
      await Store.set('tracker', {
        '2026-12-09': {'prayers': {'Fajr': 2, 'Dhuhr': 1}, 'habits': {'duha': true, 'sadaqa': true}},
      });
      await Store.set('pagesRead', {
        '2026-12-09': [1, 2, 9],
      });
      await Store.set('quizLog', {
        '2026-12-09': {'n': 2, 'q': 15, 'r': 9, 't': ['تحدي اليوم', 'خاتمة الآية']},
      });
      await t.binding.setSurfaceSize(const Size(390, 2800));
      await t.pumpWidget(_app(DayLogScreen(now: now)));
      await _settle(t);
      final state = t.state<DayLogScreenState>(find.byType(DayLogScreen));
      expect(find.text('٩ ديسمبر ٢٠٢٦'), findsOneWidget);
      expect(find.text('في جماعة'), findsOneWidget);
      expect(find.text('صلّيتها'), findsOneWidget);
      expect(find.text('لم تُسجَّل'), findsNWidgets(3));
      expect(find.text('صلاة الضحى، صدقة'), findsOneWidget);
      expect(find.text('عدد الصفحات: ٣\nالصفحات: ١ إلى ٢، ٩'), findsOneWidget);
      expect(find.text('الأسئلة: ١٥، الصحيح منها: ٩\nتحدي اليوم، خاتمة الآية'), findsOneWidget);
      // Today has no day after it.
      expect(find.text('اليوم التالي'), findsNothing);
      expect(find.text('عُد إلى اليوم'), findsNothing);
      await t.tap(find.text('اليوم السابق'));
      await _settle(t);
      expect(state.day, DateTime(2026, 12, 8));
      expect(find.text('٨ ديسمبر ٢٠٢٦'), findsOneWidget);
      expect(find.text('لا شيء مسجّل في هذا اليوم.'), findsOneWidget);
      expect(find.text('لم تُسجَّل'), findsNWidgets(5));
      await t.tap(find.text('اليوم التالي'));
      await _settle(t);
      expect(state.day, DateTime(2026, 12, 9));
      await t.tap(find.text('اليوم السابق'));
      await _settle(t);
      await t.tap(find.text('عُد إلى اليوم'));
      await _settle(t);
      expect(state.day, DateTime(2026, 12, 9));
      expect(_errors(t), isEmpty);
      await _close(t);
    });

    testWidgets('$look: «يوميات القراءة» lists the days by month and opens a day', (t) async {
      SharedPreferences.setMockInitialValues({});
      C.dark = dark;
      await t.binding.setSurfaceSize(const Size(390, 2800));
      // Nothing read yet.
      await t.pumpWidget(_app(ReadingLogScreen(key: UniqueKey(), now: now)));
      await _settle(t);
      expect(find.text('لم تُسجَّل قراءة في المصحف بعد. تُحسب الصفحة بعد بقائها أمامك عشر ثوانٍ.'), findsOneWidget);
      expect(_errors(t), isEmpty);
      await Store.set('pagesRead', {
        '2026-12-09': [1, 2, 3],
        '2026-12-02': [10, 12],
        '2026-11-30': [4, 5],
      });
      await t.pumpWidget(_app(ReadingLogScreen(key: UniqueKey(), now: now)));
      await _settle(t);
      expect(find.text('ديسمبر ٢٠٢٦ (٥)'), findsOneWidget);
      expect(find.text('نوفمبر ٢٠٢٦ (٢)'), findsOneWidget);
      expect(find.text('الأربعاء ٩ ديسمبر'), findsOneWidget);
      expect(find.text('الصفحات: ١ إلى ٣'), findsOneWidget);
      expect(find.text('الصفحات: ١٠، ١٢'), findsOneWidget);
      await t.tap(find.text('الاثنين ٣٠ نوفمبر'));
      await _settle(t);
      expect(find.byType(DayLogScreen), findsOneWidget);
      expect(find.text('٣٠ نوفمبر ٢٠٢٦'), findsOneWidget);
      expect(find.text('عدد الصفحات: ٢\nالصفحات: ٤ إلى ٥'), findsOneWidget);
      t.state<NavigatorState>(find.byType(Navigator)).pop();
      await _settle(t);
      expect(find.byType(DayLogScreen), findsNothing);
      expect(_errors(t), isEmpty);
      await _close(t);
    });
  }
}
