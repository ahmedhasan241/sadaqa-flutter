import 'package:flutter_localizations/flutter_localizations.dart' hide GlobalMaterialLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sadaqa_flutter/data/repo.dart';
import 'package:sadaqa_flutter/routes.dart';
import 'package:sadaqa_flutter/screens/calm_tools.dart';
import 'package:sadaqa_flutter/screens/duas.dart' show searchPlaces;
import 'package:sadaqa_flutter/services/store.dart';
import 'package:sadaqa_flutter/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// v1.55.0: «لحظة سكينة» and «نِعَم اليوم».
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
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await Repo.load('azkar');
  });

  group('«لحظة سكينة»', () {
    test('a breath is 4 s in, 2 s held and 6 s out', () {
      expect(calmPhase(0).step, 'شهيق');
      expect(calmPhase(2000).size, closeTo(0.5, 1e-9));
      expect(calmPhase(4000).step, 'احبس نفسك');
      expect(calmPhase(5999).size, 1);
      expect(calmPhase(6000).step, 'زفير');
      expect(calmPhase(9000).size, closeTo(0.5, 1e-9));
      expect(calmPhase(12000), (step: 'شهيق', t: 0.0, size: 0.0, breath: 1));
      // Five breaths a minute.
      expect(calmPhase(60000 - 1).breath, 4);
    });

    test('sessions and minutes add up by day', () {
      var log = addCalm({}, '2026-12-10', 3);
      log = addCalm(log, '2026-12-10', 1);
      log = addCalm(log, '2026-12-11', 5);
      expect(log['2026-12-10'], {'n': 2, 'm': 4});
      expect(calmTotals(log), (sessions: 3, minutes: 9, days: 2));
    });
  });

  group('«نِعَم اليوم»', () {
    test('streaks count back from today, or from yesterday while today is empty', () {
      final log = <String, dynamic>{
        '2026-12-08': ['صحتي'],
        '2026-12-09': ['أهلي', ' '],
        '2026-12-10': <String>[],
      };
      expect(blessingsOn(log, '2026-12-09'), ['أهلي']);
      expect(blessingStreak(log, DateTime(2026, 12, 10)), 2);
      expect(blessingStreak({...log, '2026-12-10': ['بيتي']}, DateTime(2026, 12, 10)), 3);
      expect(blessingStreak(log, DateTime(2026, 12, 12)), 0);
      expect(blessingTotal(log), 2);
    });

    test('one earlier blessing to remember, never today\'s', () {
      final log = <String, dynamic>{'2026-12-09': ['أهلي'], '2026-12-10': ['اليوم']};
      expect(blessingToRecall(log, '2026-12-10', 7), ('2026-12-09', 'أهلي'));
      expect(blessingToRecall({'2026-12-10': ['اليوم']}, '2026-12-10', 7), isNull);
    });
  });

  test('both are reachable from routes and search', () {
    for (final r in ['/calm', '/blessings']) {
      expect(routeFor(r), isNotNull, reason: r);
      expect(searchPlaces.where((p) => p.$4 == r), hasLength(1), reason: r);
    }
  });

  for (final dark in [false, true]) {
    final look = dark ? 'dark' : 'light';
    testWidgets('$look: «لحظة سكينة» runs a one-minute session and logs it', (t) async {
      SharedPreferences.setMockInitialValues({});
      C.dark = dark;
      await t.binding.setSurfaceSize(const Size(390, 1800));
      await t.pumpWidget(_app(const CalmScreen()));
      await _settle(t);
      expect(find.text('ابدأ حين تكون مستعدًّا'), findsOneWidget);
      await t.tap(find.text('ابدأ'));
      await t.pump(const Duration(milliseconds: 500));
      expect(find.text('شهيق'), findsOneWidget);
      expect(find.text('سُبْحَانَ اللَّهِ'), findsOneWidget);
      await t.pump(const Duration(seconds: 5));
      expect(find.text('احبس نفسك'), findsOneWidget);
      await t.pump(const Duration(seconds: 3));
      expect(find.text('زفير'), findsOneWidget);
      await t.pump(const Duration(seconds: 6));
      expect(find.text('الْحَمْدُ لِلَّهِ'), findsOneWidget);
      await t.pump(const Duration(seconds: 50));
      await _settle(t);
      expect(find.text('تمّت جلستك، تقبّل الله'), findsOneWidget);
      expect(await Store.get<Map<String, dynamic>>('calmLog', {}), hasLength(1));
      expect(_errors(t), isEmpty);
      await _close(t);
    });

    testWidgets('$look: «نِعَم اليوم» saves today\'s blessings and shows earlier ones', (t) async {
      SharedPreferences.setMockInitialValues({});
      C.dark = dark;
      await Store.set('blessings', {
        '2026-12-09': ['كلمة طيبة من صديق'],
      });
      await t.binding.setSurfaceSize(const Size(390, 1800));
      await t.pumpWidget(_app(BlessingsScreen(now: DateTime(2026, 12, 10, 20))));
      await _settle(t);
      expect(find.text('من دفترك'), findsOneWidget);
      expect(find.text('كلمة طيبة من صديق'), findsNWidgets(2));
      await t.enterText(find.byType(TextField).first, 'صحتي اليوم');
      await t.tap(find.text('احفظ'));
      await _settle(t);
      expect(find.text('حُفظت، الحمد لله'), findsOneWidget);
      final kept = await Store.get<Map<String, dynamic>>('blessings', {});
      expect(kept['2026-12-10'], ['صحتي اليوم']);
      expect(blessingStreak(kept, DateTime(2026, 12, 10)), 2);
      expect(_errors(t), isEmpty);
      await _close(t);
    });
  }
}
