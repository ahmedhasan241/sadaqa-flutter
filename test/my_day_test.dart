import 'package:flutter_localizations/flutter_localizations.dart' hide GlobalMaterialLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sadaqa_flutter/routes.dart';
import 'package:sadaqa_flutter/screens/duas.dart' show searchPlaces;
import 'package:sadaqa_flutter/screens/my_day.dart';
import 'package:sadaqa_flutter/services/store.dart';
import 'package:sadaqa_flutter/theme.dart';
import 'package:sadaqa_flutter/widgets/feature_glyph.dart';
import 'package:sadaqa_flutter/widgets/ui.dart' show ChipBar;
import 'package:shared_preferences/shared_preferences.dart';

/// v1.62.3 «يومي مع الصلاة».
void main() {
  const t = {'Fajr': 300, 'Sunrise': 390, 'Dhuhr': 700, 'Asr': 900, 'Maghrib': 1020, 'Isha': 1110};

  test('the span of the day, and the night after Isha until Fajr', () {
    expect([for (final n in [0, 299, 300, 389, 390, 699, 700, 1000, 1050, 1110, 1439]) myDaySlotAt(t, n)],
        ['isha', 'isha', 'fajr', 'fajr', 'duha', 'duha', 'dhuhr', 'asr', 'maghrib', 'isha', 'isha']);
  });

  test('the day starts at Fajr', () {
    expect(myDayKey(DateTime(2026, 12, 17), 200, 300), '2026-12-16');
    expect(myDayKey(DateTime(2026, 12, 17), 300, 300), '2026-12-17');
    expect(myDayKey(DateTime(2027, 1, 1), 10, 330), '2026-12-31');
  });

  test('add, tick, remove', () {
    var s = myDayAdd({}, '2026-12-17', 'duha', ' صلاة الضحى ', 'a');
    s = myDayAdd(s, '2026-12-17', 'isha', 'الوتر', 'b');
    expect(myDayTasks(s, '2026-12-17').map((x) => x['text']), ['صلاة الضحى', 'الوتر']);
    s = myDayToggle(s, '2026-12-17', 'a');
    expect(myDayTasks(s, '2026-12-17').first['done'], isTrue);
    expect(myDayTasks(myDayToggle(s, '2026-12-17', 'a'), '2026-12-17').first['done'], isFalse);
    s = myDayRemove(s, '2026-12-17', 'b');
    expect(myDayTasks(s, '2026-12-17'), hasLength(1));
    // A day left empty is dropped.
    expect((myDayRemove(s, '2026-12-17', 'a')['plans'] as Map), isEmpty);
  });

  test('what was left undone moves to today, in the same spans', () {
    var s = myDayAdd({}, '2026-12-15', 'fajr', 'قديم', 'o');
    s = myDayAdd(s, '2026-12-16', 'asr', 'مراجعة', 'x');
    s = myDayAdd(s, '2026-12-16', 'duha', 'تم', 'y');
    s = myDayToggle(s, '2026-12-16', 'y');
    expect(myDayLeftover(s, '2026-12-17'), '2026-12-16');
    s = myDayCarry(s, '2026-12-16', '2026-12-17');
    expect(myDayTasks(s, '2026-12-17').map((x) => '${x['slot']} ${x['text']}'), ['asr مراجعة']);
    expect(myDayTasks(s, '2026-12-16').map((x) => x['text']), ['تم']);
    // The day before still has one.
    expect(myDayLeftover(s, '2026-12-17'), '2026-12-15');
  });

  test('only the last seven days are kept', () {
    Map s = {};
    for (var d = 1; d <= 10; d++) {
      s = myDayAdd(s, '2026-12-${d.toString().padLeft(2, '0')}', 'fajr', 'x', '$d');
    }
    expect((s['plans'] as Map).keys.toList()..sort(), ['2026-12-04', '2026-12-05', '2026-12-06', '2026-12-07', '2026-12-08', '2026-12-09', '2026-12-10']);
  });

  test('times read as a 12-hour clock', () {
    expect([myDayClock(300), myDayClock(780), myDayClock(0), myDayClock(1439)], ['٥:٠٠ ص', '١:٠٠ م', '١٢:٠٠ ص', '١١:٥٩ م']);
  });

  test('it is in «المزيد», in search, and has its shape', () {
    expect(routeFor('/my-day'), isA<MyDayScreen>());
    expect(searchPlaces.any((p) => p.$4 == '/my-day' && p.$2.contains('تنظيم')), isTrue);
    expect(glyphFor(label: 'يومي مع الصلاة'), 'hourglass');
  });

  for (final dark in [false, true]) {
    testWidgets('${dark ? 'dark' : 'light'}: Cairo at 10 am is in «الضحى»; add, tick, and bring yesterday\'s over', (tt) async {
      SharedPreferences.setMockInitialValues({});
      await Store.set('myDay', myDayAdd({}, '2026-12-16', 'asr', 'مراجعة الدرس', 'old'));
      C.dark = dark;
      await tt.binding.setSurfaceSize(const Size(390, 3200));
      await tt.pumpWidget(MaterialApp(
        theme: buildTheme(),
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar')],
        localizationsDelegates: const [GlobalMaterialLocalizations.delegate, GlobalWidgetsLocalizations.delegate],
        home: MyDayScreen(now: DateTime(2026, 12, 17, 10)),
      ));
      for (var i = 0; i < 8; i++) {
        await tt.pump(const Duration(milliseconds: 250));
      }
      final e = tt.takeException();
      expect(e == null || '$e'.contains('is not supported by all of its localization'), isTrue, reason: '$e');
      expect(find.text('الآن'), findsOneWidget);
      expect(find.text('بقي من أمس ما لم يتم: ١'), findsOneWidget);
      // A suggestion of the span, then ticked.
      await tt.tap(find.text('صلاة الضحى'));
      await tt.pump(const Duration(milliseconds: 300));
      expect(myDayTasks(await Store.get<Map>('myDay', const {}), '2026-12-17').single['slot'], 'duha');
      await tt.tap(find.byTooltip('تمّ').first);
      await tt.pump(const Duration(milliseconds: 300));
      expect(myDayTasks(await Store.get<Map>('myDay', const {}), '2026-12-17').single['done'], isTrue);
      // Something of one's own, in the span picked.
      await tt.enterText(find.byType(TextField), 'زيارة أمي');
      final chip = find.descendant(of: find.byType(ChipBar<String>), matching: find.text('بعد المغرب'));
      await tt.scrollUntilVisible(chip, 120, scrollable: find.descendant(of: find.byType(ChipBar<String>), matching: find.byType(Scrollable)).first);
      await tt.ensureVisible(chip);
      await tt.pump(const Duration(milliseconds: 300));
      await tt.tap(chip);
      await tt.pump(const Duration(milliseconds: 400));
      expect(tt.widget<ChipBar<String>>(find.byType(ChipBar<String>)).value, 'maghrib');
      await tt.tap(find.text('أضف'));
      await tt.pump(const Duration(milliseconds: 300));
      expect(find.text('زيارة أمي'), findsOneWidget);
      // Yesterday's undone task comes over.
      await tt.tap(find.text('انقلها إلى اليوم'));
      await tt.pump(const Duration(milliseconds: 300));
      expect(find.text('مراجعة الدرس'), findsOneWidget);
      expect(find.textContaining('بقي من أمس'), findsNothing);
      final today = myDayTasks(await Store.get<Map>('myDay', const {}), '2026-12-17');
      expect(today.map((x) => '${x['slot']} ${x['text']}'), ['duha صلاة الضحى', 'maghrib زيارة أمي', 'asr مراجعة الدرس']);
      expect(tt.takeException(), isNull);
      await tt.pumpWidget(const SizedBox());
      C.dark = false;
    });
  }
}
