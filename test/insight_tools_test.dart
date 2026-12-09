import 'package:flutter_localizations/flutter_localizations.dart' hide GlobalMaterialLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sadaqa_flutter/routes.dart';
import 'package:sadaqa_flutter/screens/duas.dart' show searchPlaces;
import 'package:sadaqa_flutter/screens/insight_tools.dart';
import 'package:sadaqa_flutter/screens/surah_tools.dart' show SurahData;
import 'package:sadaqa_flutter/services/store.dart';
import 'package:sadaqa_flutter/theme.dart';
import 'package:sadaqa_flutter/util/ar.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// v1.51.0: «متى أختم؟», «قراءتي بالسور» and «أيامي في الأسبوع».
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
  // A Wednesday.
  final now = DateTime(2026, 12, 9, 15);

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    d = await SurahData.load();
  });

  test('the reading log keeps mushaf pages only, each once a day', () {
    final log = readLog({
      '2026-12-09': [1, 2, 2, 0, 605, 'x', 604],
      '2026-12-08': 'junk',
      '2026-12-07': [3.0],
    });
    expect(log, {
      '2026-12-09': {1, 2, 604},
      '2026-12-07': {3},
    });
    expect([oneDecimal(2), oneDecimal(2.44), oneDecimal(0.14), oneDecimal(12.96), oneDecimal(0)], ['٢', '٢٫٤', '٠٫١', '١٣', '٠']);
    expect(dateLabel(DateTime(2027, 9, 22)), '٢٢ سبتمبر ٢٠٢٧');
  });

  group('«متى أختم؟»', () {
    test('pages read and left, and the pace of the week and the month', () {
      final f = forecastOf({
        '2026-12-09': {1, 2, 3},
        '2026-12-03': {3, 4},
        '2026-12-02': {5},
        '2026-11-10': {6, 7, 8, 9},
        '2026-11-09': {10},
        '2026-09-01': {600},
      }, now);
      // Page 3 was read twice: once in the pages read, twice in the pace.
      expect((f.read, f.left, f.week, f.month), (11, 593, 5, 10));
      final none = forecastOf({}, now);
      expect((none.read, none.left, none.week, none.month), (0, 604, 0, 0));
    });

    test('days are rounded up, and no pace gives no date', () {
      expect(daysToFinish(30, 3, 7), 70);
      expect(daysToFinish(10, 3, 7), 24);
      expect(daysToFinish(10, 7, 7), 10);
      expect(daysToFinish(1, 300, 30), 1);
      expect(daysToFinish(604, 0, 7), isNull);
      // A pace that would be shown as nothing.
      expect([paceLabel(1, 30), paceLabel(2, 30), paceLabel(1, 7), paceLabel(14, 7), paceLabel(17, 7)], ['أقل من ٠٫١', '٠٫١', '٠٫١', '٢', '٢٫٤']);
      expect([pagesPerDay(604, 30), pagesPerDay(30, 30), pagesPerDay(31, 30), pagesPerDay(1, 90)], [21, 1, 2, 1]);
    });
  });

  test('«قراءتي بالسور»: a surah is done when all its pages were read', () {
    final baqara = d.surahs[1];
    expect((baqara.firstPage, baqara.lastPage), (2, 49));
    final p = surahProgress(d.surahs, {1, 2, 3, 5, 604});
    expect(p, hasLength(114));
    expect((p[0].read, p[0].next, progressKind(p[0])), (1, null, 'done'));
    expect((p[1].read, p[1].next, progressKind(p[1])), (3, 4, 'part'));
    expect((p[2].read, p[2].next, progressKind(p[2])), (0, d.surahs[2].firstPage, 'none'));
    // The last three surahs are on one page.
    expect([for (final x in p.skip(111)) progressKind(x)], ['done', 'done', 'done']);
    expect(p.where((x) => progressKind(x) == 'done').length, 4);
    final all = surahProgress(d.surahs, {for (var i = 1; i <= mushafPages; i++) i});
    expect(all.every((x) => progressKind(x) == 'done' && x.next == null), isTrue);
    // Every surah lies on a page at least.
    expect(d.surahs.every((s) => s.pages >= 1 && s.firstPage >= 1 && s.lastPage <= mushafPages), isTrue);
  });

  group('«أيامي في الأسبوع»', () {
    test('eight weeks, Saturday first', () {
      final ones = weekdayPattern((_) => 1, now);
      expect([for (final x in ones) x.weekday], [6, 0, 1, 2, 3, 4, 5]);
      expect(ones.every((x) => x.total == 8 && x.days == 8), isTrue);
      expect(weekdayEnds(ones)!.low, isNull);
      // Only the days asked about are the fifty-six that end today.
      final asked = <String>[];
      weekdayPattern((day) {
        asked.add(day);
        return 0;
      }, now);
      expect(asked, hasLength(56));
      expect((asked.first, asked.last), ('2026-12-09', '2026-10-15'));
      expect(weekdayEnds(weekdayPattern((_) => 0, now)), isNull);
      // Fridays count five, Wednesdays two.
      final some = weekdayPattern((day) => switch (DateTime.parse(day).weekday) { DateTime.friday => 5, DateTime.wednesday => 2, _ => 0 }, now);
      final ends = weekdayEnds(some)!;
      expect((ends.best.weekday, ends.best.total, ends.low!.weekday, ends.low!.total), (5, 40, 6, 0));
      expect(some[4].total, 16);
    });

    test('what a day counts for each measure', () {
      final tracker = {
        '2026-12-09': {
          'prayers': {'Fajr': 1, 'Dhuhr': 2, 'Asr': 0},
          'habits': {'duha': true, 'witr': false, 'quran': true, 'sadaqa': true},
        },
        '2026-12-08': 'junk',
      };
      final pages = {'2026-12-09': {1, 2, 3}};
      final quiz = {
        '2026-12-09': {'n': 2, 'q': 15, 'r': 9, 't': []},
      };
      int v(String m, String day) => weekValue(m, day, tracker: tracker, pages: pages, quiz: quiz);
      expect([v('prayers', '2026-12-09'), v('habits', '2026-12-09'), v('pages', '2026-12-09'), v('quiz', '2026-12-09')], [2, 3, 3, 15]);
      expect([for (final m in weekMeasures) v(m.$1, '2026-12-08')], [0, 0, 0, 0]);
      expect([for (final m in weekMeasures) m.$1], ['prayers', 'pages', 'habits', 'quiz']);
    });
  });

  test('the three screens have routes and search entries', () {
    for (final p in ['/khatma-forecast', '/surah-progress', '/week-pattern']) {
      expect(routeFor(p), isNotNull, reason: p);
      expect(searchPlaces.where((x) => x.$4 == p), hasLength(1), reason: p);
    }
  });

  for (final dark in [false, true]) {
    final look = dark ? 'dark' : 'light';

    testWidgets('$look: «متى أختم؟» shows the pace, the days left and the date', (t) async {
      SharedPreferences.setMockInitialValues({});
      C.dark = dark;
      await t.binding.setSurfaceSize(const Size(390, 2800));
      // Nothing read yet.
      await t.pumpWidget(_app(KhatmaForecastScreen(key: UniqueKey(), now: now)));
      await _settle(t);
      expect(find.text('قرأت ٠ من ٦٠٤ صفحة، والباقي ٦٠٤.'), findsOneWidget);
      expect(find.text('لم تسجّل قراءة في هذه الأيام.'), findsNWidgets(2));
      expect(find.text('٢١'), findsOneWidget);
      expect(_errors(t), isEmpty);
      // Fourteen pages today and sixteen ten days ago.
      await Store.set('pagesRead', {
        '2026-12-09': [for (var p = 1; p <= 14; p++) p],
        '2026-11-29': [for (var p = 15; p <= 30; p++) p],
      });
      await t.pumpWidget(_app(KhatmaForecastScreen(key: UniqueKey(), now: now)));
      await _settle(t);
      expect(find.text('قرأت ٣٠ من ٦٠٤ صفحة، والباقي ٥٧٤.'), findsOneWidget);
      expect(find.text('لم تسجّل قراءة في هذه الأيام.'), findsNothing);
      // Two pages a day: 287 days; one page a day: 574.
      expect(find.text('٢'), findsOneWidget);
      expect(find.text('٢٨٧'), findsOneWidget);
      expect(find.text(dateLabel(DateTime(2026, 12, 9 + 287))), findsOneWidget);
      expect(find.text('١'), findsOneWidget);
      expect(find.text('٥٧٤'), findsOneWidget);
      expect(find.text(dateLabel(DateTime(2026, 12, 9 + 574))), findsOneWidget);
      // In 30, 60 and 90 days.
      expect([find.text('٢٠'), find.text('١٠'), find.text('٧')].every((f) => f.evaluate().length == 1), isTrue);
      expect(_errors(t), isEmpty);
      // A page only: the end is years away, so no date is given.
      await Store.set('pagesRead', {
        '2026-12-09': [1],
      });
      await t.pumpWidget(_app(KhatmaForecastScreen(key: UniqueKey(), now: now)));
      await _settle(t);
      expect(find.text('بهذا المعدّل يحتاج الختم أكثر من ثلاث سنوات.'), findsNWidgets(2));
      expect(find.text('أقل من ٠٫١'), findsOneWidget);
      expect(find.text('تاريخ الختم المتوقع'), findsNothing);
      expect(_errors(t), isEmpty);
      // Every page read.
      await Store.set('pagesRead', {
        '2026-12-09': [for (var p = 1; p <= mushafPages; p++) p],
      });
      await t.pumpWidget(_app(KhatmaForecastScreen(key: UniqueKey(), now: now)));
      await _settle(t);
      expect(find.text('قرأت صفحات المصحف كلها في الأيام المحفوظة. تقبّل الله منك.'), findsOneWidget);
      expect(find.text('بمعدّلك الحالي'), findsNothing);
      expect(_errors(t), isEmpty);
      await _close(t);
    });

    testWidgets('$look: «قراءتي بالسور» lists the surahs and filters them', (t) async {
      SharedPreferences.setMockInitialValues({});
      C.dark = dark;
      await Store.set('pagesRead', {
        '2026-12-09': [1, 2, 3],
        '2026-12-01': [604],
      });
      await t.binding.setSurfaceSize(const Size(390, 12000));
      await t.pumpWidget(_app(const SurahProgressScreen()));
      await _settle(t);
      final state = t.state<SurahProgressScreenState>(find.byType(SurahProgressScreen));
      expect(state.all, hasLength(114));
      expect(find.text('سورة ${d.surahs[0].short}'), findsOneWidget);
      expect(find.text('٢ من ٤٨'), findsOneWidget);
      await t.tap(find.text('مكتملة').last);
      await _settle(t);
      expect(state.filter, 'done');
      expect(find.textContaining(RegExp('^سورة ')), findsNWidgets(4));
      expect(find.text('سورة ${d.surahs[113].short}'), findsOneWidget);
      expect(find.text('سورة ${d.surahs[1].short}'), findsNothing);
      await t.tap(find.text('ناقصة').last);
      await _settle(t);
      expect(find.textContaining(RegExp('^سورة ')), findsOneWidget);
      expect(find.text('سورة ${d.surahs[1].short}'), findsOneWidget);
      expect(_errors(t), isEmpty);
      await _close(t);
    });

    testWidgets('$look: «أيامي في الأسبوع» names the best day of each measure', (t) async {
      SharedPreferences.setMockInitialValues({});
      C.dark = dark;
      final five = {'Fajr': 1, 'Dhuhr': 1, 'Asr': 2, 'Maghrib': 1, 'Isha': 1};
      await Store.set('tracker', {
        // The eight Fridays up to 4 December, and two Wednesdays.
        for (var i = 0; i < 8; i++) dateKey(DateTime(2026, 12, 4 - 7 * i)): {'prayers': five, 'habits': {}},
        '2026-12-09': {'prayers': {'Fajr': 1, 'Dhuhr': 1, 'Asr': 1, 'Maghrib': 1}, 'habits': {'duha': true}},
        '2026-12-02': {'prayers': {'Fajr': 1, 'Dhuhr': 1, 'Asr': 1, 'Maghrib': 1}, 'habits': {}},
      });
      await t.binding.setSurfaceSize(const Size(390, 2800));
      await t.pumpWidget(_app(WeekPatternScreen(now: now)));
      await _settle(t);
      expect(find.text('أعلى أيامك في الصلوات: الجمعة'), findsOneWidget);
      expect(find.text('الجمعة (٥)'), findsOneWidget);
      expect(find.text('السبت (٠)'), findsOneWidget);
      // Wednesday: eight prayers over eight Wednesdays.
      expect(find.text('١'), findsOneWidget);
      await t.tap(find.text('العادات').last);
      await _settle(t);
      expect(find.text('أعلى أيامك في العادات: الأربعاء'), findsOneWidget);
      expect(find.text('الأربعاء (٠٫١)'), findsOneWidget);
      await t.tap(find.text('القراءة').last);
      await _settle(t);
      expect(find.text('لا شيء مسجّل من القراءة في هذه الأسابيع بعد.'), findsOneWidget);
      expect(find.text('الأعلى'), findsNothing);
      expect(_errors(t), isEmpty);
      await _close(t);
    });
  }
}
