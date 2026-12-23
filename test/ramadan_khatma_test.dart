import 'dart:io';
import 'package:flutter_localizations/flutter_localizations.dart' hide GlobalMaterialLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sadaqa_flutter/data/repo.dart';
import 'package:sadaqa_flutter/screens/quran_extra.dart';
import 'package:sadaqa_flutter/screens/seasons.dart';
import 'package:sadaqa_flutter/services/quran_tools.dart';
import 'package:sadaqa_flutter/services/seasons.dart';
import 'package:sadaqa_flutter/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// v1.66: the khatma stays on the Ramadan page during Ramadan, where the App Store event opens the app.
void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    for (final f in Directory('assets/data').listSync().whereType<File>().where((f) => f.path.endsWith('.json'))) {
      await Repo.load(f.uri.pathSegments.last.replaceAll('.json', ''));
    }
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    C.dark = false;
  });

  // The test app has no Arabic Cupertino strings, which Flutter reports; anything else is a real error.
  void onlyLocaleWarning(WidgetTester t) {
    for (Object? e = t.takeException(); e != null; e = t.takeException()) {
      expect('$e', anyOf(contains('is not supported by all of its localization'), contains('Multiple exceptions')));
    }
  }

  Future<void> show(WidgetTester t, int day) async {
    await t.binding.setSurfaceSize(const Size(390, 844));
    await t.pumpWidget(MaterialApp(
      key: UniqueKey(),
      theme: buildTheme(),
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar')],
      localizationsDelegates: const [GlobalMaterialLocalizations.delegate, GlobalWidgetsLocalizations.delegate],
      home: Scaffold(body: RamadanKhatmaCard(day: day)),
    ));
    await t.pump(const Duration(milliseconds: 100));
    await t.pump(const Duration(milliseconds: 100));
    onlyLocaleWarning(t);
  }

  test('a khatma started in Ramadan ends with it, even a month of 29 days', () {
    expect(ramadanKhatmaDays(1), 29);
    expect(ramadanKhatmaDays(20), 10);
    expect(ramadanKhatmaDays(27), 3);
    expect(ramadanKhatmaDays(28), isNull, reason: 'the Quran is not to be read in less than three days');
    for (var d = 1; d <= 27; d++) {
      expect(d + ramadanKhatmaDays(d)! - 1, 29);
    }
  });

  testWidgets('before Ramadan it offers the thirty-day plan', (t) async {
    await show(t, 0);
    expect(find.text('خطة ختمة في رمضان'), findsOneWidget);
  });

  testWidgets('in Ramadan it says the pages a day, and starts a khatma that ends with the month', (t) async {
    await show(t, 1);
    expect(find.text('نحو ٢١ صفحة يوميًا لتختم قبل العيد بإذن الله'), findsOneWidget);
    await show(t, 10);
    expect(find.text('نحو ٣١ صفحة يوميًا لتختم قبل العيد بإذن الله'), findsOneWidget);
    await t.tap(find.text('ابدأ'));
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 250));
    }
    expect(find.byType(KhatmaScreen), findsOneWidget);
    final k = await QuranTools.khatma();
    expect(k!['days'], 20);
  });

  testWidgets('a khatma being read is shown, not replaced', (t) async {
    await QuranTools.saveKhatma({'startedAt': DateTime.now().toIso8601String(), 'days': 30, 'readTo': 5, 'completed': 1});
    for (final day in [0, 5, 29]) {
      await show(t, day);
      expect(find.text('ختمتك'), findsOneWidget);
      expect(find.text('وِرد اليوم: صفحة ١ – ٢١'), findsOneWidget);
      expect(find.text('ابدأ'), findsNothing);
    }
    await QuranTools.saveKhatma({'startedAt': DateTime.now().toIso8601String(), 'days': 30, 'readTo': 21, 'completed': 1});
    await show(t, 5);
    expect(find.textContaining('أتممت ورد اليوم'), findsOneWidget);
  });

  testWidgets('in the last two days no new khatma is offered', (t) async {
    await show(t, 28);
    expect(find.text('ابدأ'), findsNothing);
  });
}
