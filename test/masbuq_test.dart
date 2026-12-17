import 'dart:convert';
import 'dart:io';

import 'package:flutter_localizations/flutter_localizations.dart' hide GlobalMaterialLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sadaqa_flutter/routes.dart';
import 'package:sadaqa_flutter/screens/duas.dart' show searchPlaces;
import 'package:sadaqa_flutter/screens/masbuq.dart';
import 'package:sadaqa_flutter/theme.dart';
import 'package:sadaqa_flutter/widgets/feature_glyph.dart';
import 'package:sadaqa_flutter/widgets/ui.dart' show ChipBar;
import 'package:shared_preferences/shared_preferences.dart';

/// v1.62.5 «فاتتني ركعة».
void main() {
  final d = jsonDecode(File('assets/data/masbuq.json').readAsStringSync()) as Map;
  final learn = File('assets/data/learn.json').readAsStringSync();
  final examples = (d['EXAMPLES'] as List).cast<String>();
  final catches = (d['CATCH'] as List).cast<String>();

  test('every text is word for word in the article', () {
    final texts = <String>[];
    void walk(Object? o, String key) {
      if (key == 'ARTICLE' || key == 'src') return;
      if (o is String) texts.add(o);
      if (o is List) {
        for (final x in o) {
          walk(x, '');
        }
      }
      if (o is Map) o.forEach((k, v) => walk(v, '$k'));
    }

    walk(d, '');
    expect(texts, hasLength(26));
    for (final t in texts) {
      final j = jsonEncode(t);
      expect(learn.contains(j.substring(1, j.length - 1)), isTrue, reason: t);
    }
    expect(learn.contains('"id": "${d['ARTICLE']}"') || learn.contains('"id":"${d['ARTICLE']}"'), isTrue);
    expect(File('../sadaqa/src/data/masbuq.json').readAsStringSync(), File('assets/data/masbuq.json').readAsStringSync());
  });

  test('each case shows the example the article gives for it', () {
    expect(masbuqExample('fajr', 1), 0);
    expect(masbuqExample('fajr', 0), 1);
    expect(masbuqExample('maghrib', 1), 2);
    expect(masbuqExample('maghrib', 2), 3);
    for (final p in ['dhuhr', 'asr', 'isha']) {
      expect([masbuqExample(p, 0), masbuqExample(p, 1), masbuqExample(p, 2), masbuqExample(p, 3)], [6, 5, 4, null], reason: p);
    }
    expect(masbuqExample('maghrib', 0), 6);
    expect([masbuqExample('jumuah', 0), masbuqExample('jumuah', 1)], [null, null]);
    // The examples are in the order the mapping assumes.
    expect([examples[0].contains('من الفجر'), examples[2].contains('من المغرب'), examples[3].contains('ركعتين من المغرب')], [true, true, true]);
    expect([examples[4].contains('العشاء أو الظهر أو العصر'), examples[5].contains('من الرباعية'), examples[6].contains('التشهد الأخير')], [true, true, true]);
    expect(catches[3].startsWith('الجمعة'), isTrue);
  });

  test('the row of rak\'ahs follows the article\'s rule', () {
    expect(masbuqPlan(3, 1), [(imam: true, sit: null), (imam: false, sit: 'التشهد الأول'), (imam: false, sit: 'التشهد الأخير')]);
    expect(masbuqPlan(4, 2).map((r) => r.sit), [null, 'التشهد الأول', null, 'التشهد الأخير']);
    expect(masbuqPlan(4, 2).where((r) => r.imam), hasLength(2));
    expect(masbuqPlan(2, 1).map((r) => r.sit), [null, 'التشهد الأخير']);
    expect(masbuqPlan(4, 0).where((r) => r.imam), isEmpty);
  });

  test('it is in the menu, in search, and has its shape', () {
    expect(routeFor('/masbuq'), isA<MasbuqScreen>());
    expect(searchPlaces.any((p) => p.$4 == '/masbuq' && p.$2.contains('مسبوق')), isTrue);
    expect(glyphFor(label: 'فاتتني ركعة'), 'rug');
  });

  Future<void> pick<T>(WidgetTester tt, String label) async {
    final bar = find.byType(ChipBar<T>);
    final chip = find.descendant(of: bar, matching: find.text(label));
    await tt.scrollUntilVisible(chip, 100, scrollable: find.descendant(of: bar, matching: find.byType(Scrollable)).first);
    await Scrollable.ensureVisible(tt.element(chip), alignment: 0.5);
    await tt.pump(const Duration(milliseconds: 300));
    await tt.tap(chip);
    await tt.pump(const Duration(milliseconds: 400));
  }

  for (final dark in [false, true]) {
    testWidgets('${dark ? 'dark' : 'light'}: a rak\'ah of Dhuhr, two of Maghrib, then Jumu\'ah', (tt) async {
      SharedPreferences.setMockInitialValues({});
      C.dark = dark;
      await tt.binding.setSurfaceSize(const Size(390, 4200));
      await tt.pumpWidget(MaterialApp(
        theme: buildTheme(),
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar')],
        localizationsDelegates: const [GlobalMaterialLocalizations.delegate, GlobalWidgetsLocalizations.delegate],
        home: const MasbuqScreen(),
      ));
      for (var i = 0; i < 8; i++) {
        await tt.pump(const Duration(milliseconds: 250));
      }
      final e = tt.takeException();
      expect(e == null || '$e'.contains('is not supported by all of its localization'), isTrue, reason: '$e');
      expect(find.text(examples[5]), findsOneWidget);
      expect(find.text('٣ ركعات'), findsOneWidget);
      expect(find.text('مع الإمام'), findsOneWidget);
      expect(find.text('تقضيها'), findsNWidgets(3));
      expect(find.text('التشهد الأول'), findsOneWidget);

      await pick<String>(tt, 'المغرب');
      await pick<int>(tt, 'ركعتين');
      expect(find.text(examples[3]), findsOneWidget);
      expect(find.text('ركعة واحدة'), findsOneWidget);
      expect(find.text('مع الإمام'), findsNWidgets(2));

      await pick<String>(tt, 'الجمعة');
      expect(find.descendant(of: find.byType(ChipBar<int>), matching: find.text('ركعتين')), findsNothing);
      expect(find.text(catches[3]), findsNWidgets(2));
      expect(find.text('ما تقضيه'), findsNothing);
      await pick<int>(tt, 'لم أدرك ركعة');
      expect(find.text('مع الإمام'), findsNothing);
      expect(tt.takeException(), isNull);
      await tt.pumpWidget(const SizedBox());
      C.dark = false;
    });
  }
}
