import 'package:flutter_localizations/flutter_localizations.dart' hide GlobalMaterialLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sadaqa_flutter/routes.dart';
import 'package:sadaqa_flutter/screens/duas.dart' show searchPlaces;
import 'package:sadaqa_flutter/screens/kin_tools.dart';
import 'package:sadaqa_flutter/services/store.dart';
import 'package:sadaqa_flutter/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// v1.56.0: «صلة الرحم» and «رسالة إلى نفسي».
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
  final today = DateTime(2026, 12, 10, 21);

  group('«صلة الرحم»', () {
    final mum = {'id': '1', 'name': 'أمي', 'rel': 'أم', 'every': 7, 'log': ['2026-12-01', '2026-12-08']};
    final uncle = {'id': '2', 'name': 'عمي', 'rel': 'عم', 'every': 30, 'log': ['2026-11-01']};
    final cousin = {'id': '3', 'name': 'سارة', 'rel': 'قريب', 'every': 14, 'log': <String>[]};
    final sister = {'id': '4', 'name': 'أختي', 'rel': 'أخت', 'every': 7, 'log': ['2026-12-01']};

    test('days since, and whose time has come', () {
      expect(kinDaysSince(mum, today), 2);
      expect(kinDue(mum, today), isFalse);
      expect(kinDaysSince(uncle, today), 39);
      expect(kinDue(uncle, today), isTrue);
      expect(kinDaysSince(cousin, today), isNull);
      expect(kinDue(cousin, today), isTrue);
      expect(kinDue(sister, today), isTrue);
    });

    test('never first, then the longest overdue, then the soonest due', () {
      expect([for (final p in kinOrder([mum, uncle, cousin, sister], today)) p['name']], ['سارة', 'عمي', 'أختي', 'أمي']);
    });

    test('a month of calls, and today marked then unmarked', () {
      expect(kinThisMonth([mum, uncle, cousin, sister], today), 3);
      final marked = kinToggleToday(mum, today);
      expect(kinLog(marked), ['2026-12-01', '2026-12-08', '2026-12-10']);
      expect(kinDaysSince(marked, today), 0);
      expect(kinLog(kinToggleToday(marked, today)), ['2026-12-01', '2026-12-08']);
      expect(kinLog(mum), ['2026-12-01', '2026-12-08'], reason: 'the original is left alone');
    });
  });

  group('«رسالة إلى نفسي»', () {
    test('the day it opens, and the days left', () {
      expect(letterOpens(today, 30), '2027-01-09');
      expect(letterOpens(DateTime(2027, 1, 31), 365), '2028-01-31');
      final l = {'opens': '2027-01-09'};
      expect(letterDaysLeft(l, today), 30);
      expect(letterReady(l, today), isFalse);
      expect(letterReady(l, DateTime(2027, 1, 9, 0, 5)), isTrue);
      expect(letterDaysLeft(l, DateTime(2027, 3, 1)), 0);
    });
  });

  test('both are reachable from routes and search', () {
    for (final r in ['/kin', '/letters']) {
      expect(routeFor(r), isNotNull, reason: r);
      expect(searchPlaces.where((p) => p.$4 == r), hasLength(1), reason: r);
    }
  });

  for (final dark in [false, true]) {
    final look = dark ? 'dark' : 'light';
    testWidgets('$look: «صلة الرحم» adds a relative and marks a call', (t) async {
      SharedPreferences.setMockInitialValues({});
      C.dark = dark;
      await t.binding.setSurfaceSize(const Size(390, 2000));
      await t.pumpWidget(_app(KinScreen(now: today)));
      await _settle(t);
      expect(find.text('لم تضف أحدًا بعد. ابدأ بوالديك وإخوتك.'), findsOneWidget);
      await t.enterText(find.byType(TextField), 'أمي');
      await t.tap(find.text('أم'));
      await t.tap(find.text('كل أسبوع'));
      await t.tap(find.text('أضف'));
      await _settle(t);
      expect(find.text('أمي'), findsOneWidget);
      expect(find.text('أم، كل أسبوع'), findsOneWidget);
      expect(find.text('لم تسجّل تواصلًا بعد، حان وقت التواصل'), findsOneWidget);
      await t.tap(find.text('تواصلت اليوم'));
      await _settle(t);
      expect(find.text('سُجّل اليوم'), findsOneWidget);
      final kept = await Store.get<List>('kin', const []);
      expect(kinLog(kept.single as Map), ['2026-12-10']);
      expect(_errors(t), isEmpty);
      await _close(t);
    });

    testWidgets('$look: «رسالة إلى نفسي» seals a letter and opens one whose day has come', (t) async {
      SharedPreferences.setMockInitialValues({});
      C.dark = dark;
      await Store.set('letters', [
        {'id': 'a', 'text': 'هل ما زلت تقوم الليل؟', 'written': '2025-12-10', 'opens': '2026-12-10', 'opened': false},
      ]);
      await t.binding.setSurfaceSize(const Size(390, 2000));
      await t.pumpWidget(_app(LettersScreen(now: today)));
      await _settle(t);
      expect(find.text('حان موعد رسالتك'), findsOneWidget);
      expect(find.text('هل ما زلت تقوم الليل؟'), findsNothing);
      await t.tap(find.text('افتح الرسالة'));
      await _settle(t);
      expect(find.text('هل ما زلت تقوم الليل؟'), findsOneWidget);
      await t.enterText(find.byType(TextField), 'أرجو أن تكون قد أتممت حفظ جزء عمّ');
      await t.tap(find.text('بعد ٣ أشهر'));
      await t.tap(find.text('اختم الرسالة'));
      await _settle(t);
      expect(find.text('خُتمت رسالتك'), findsOneWidget);
      expect(find.text('تُفتح بعد ٩٠ يومًا'), findsOneWidget);
      expect(find.text('أرجو أن تكون قد أتممت حفظ جزء عمّ'), findsNothing, reason: 'sealed letters stay hidden');
      final kept = await Store.get<List>('letters', const []);
      expect([for (final l in kept) (l as Map)['opens']], ['2026-12-10', '2027-03-10']);
      expect(_errors(t), isEmpty);
      await _close(t);
    });
  }
}
