import 'dart:convert';
import 'dart:io';

import 'package:flutter_localizations/flutter_localizations.dart' hide GlobalMaterialLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sadaqa_flutter/routes.dart';
import 'package:sadaqa_flutter/screens/duas.dart' show searchPlaces;
import 'package:sadaqa_flutter/screens/ruya.dart';
import 'package:sadaqa_flutter/theme.dart';
import 'package:sadaqa_flutter/widgets/feature_glyph.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// v1.62.3 «رأيت رؤيا».
void main() {
  final d = jsonDecode(File('assets/data/ruya.json').readAsStringSync()) as Map;
  final learn = File('assets/data/learn.json').readAsStringSync();
  final bad = (d['BAD'] as List).cast<String>();
  final good = (d['GOOD'] as List).cast<String>();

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
    expect(texts, hasLength(27));
    for (final t in texts) {
      final j = jsonEncode(t);
      expect(learn.contains(j.substring(1, j.length - 1)), isTrue, reason: t);
    }
    expect(learn.contains('"id": "${d['ARTICLE']}"') || learn.contains('"id":"${d['ARTICLE']}"'), isTrue);
    expect([d['MAIN']['src'], d['THREE']['src'], d['BAD_HADITH']['src']], ['متفق عليه', 'رواه مسلم', 'رواه البخاري']);
    expect(File('../sadaqa/src/data/ruya.json').readAsStringSync(), File('assets/data/ruya.json').readAsStringSync());
  });

  test('a step said three times takes three taps', () {
    expect([for (final s in bad) ruyaTaps(s)], [3, 3, 1, 1, 1]);
    expect([for (final s in good) ruyaTaps(s)], [1, 1, 1]);
    expect(ruyaDone(bad, {}), 0);
    expect(ruyaDone(bad, {0: 2, 2: 1}), 1);
    expect(ruyaDone(bad, {0: 3, 1: 3, 2: 1, 3: 1, 4: 1}), 5);
  });

  test('it is in the menu, in search, and has its shape', () {
    expect(routeFor('/ruya'), isA<RuyaScreen>());
    expect(searchPlaces.any((p) => p.$4 == '/ruya' && p.$2.contains('كابوس')), isTrue);
    expect(glyphFor(label: 'رأيت رؤيا'), 'crescent');
  });

  for (final dark in [false, true]) {
    testWidgets('${dark ? 'dark' : 'light'}: tick off what to do after a bad dream, then a good one', (tt) async {
      SharedPreferences.setMockInitialValues({});
      C.dark = dark;
      await tt.binding.setSurfaceSize(const Size(390, 4200));
      await tt.pumpWidget(MaterialApp(
        theme: buildTheme(),
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar')],
        localizationsDelegates: const [GlobalMaterialLocalizations.delegate, GlobalWidgetsLocalizations.delegate],
        home: const RuyaScreen(),
      ));
      for (var i = 0; i < 8; i++) {
        await tt.pump(const Duration(milliseconds: 250));
      }
      final e = tt.takeException();
      expect(e == null || '$e'.contains('is not supported by all of its localization'), isTrue, reason: '$e');
      expect(find.text('إذا رأيت ما تكره'), findsOneWidget);
      expect(find.text('٠ من ٥'), findsOneWidget);
      for (final (i, s) in bad.indexed) {
        for (var k = 0; k < ruyaTaps(s); k++) {
          await tt.tap(find.text(s));
          await tt.pump(const Duration(milliseconds: 100));
        }
        if (i == 0) expect(find.text('٣ من ٣'), findsOneWidget);
      }
      expect(find.text('٥ من ٥'), findsOneWidget);
      expect(find.text('أتممت الخطوات'), findsOneWidget);
      expect(find.text('${d['BAD_STORY']}'), findsOneWidget);

      await tt.tap(find.text('رؤيا حسنة'));
      await tt.pump(const Duration(milliseconds: 400));
      expect(find.text('إذا رأيت رؤيا حسنة'), findsOneWidget);
      expect(find.text('٠ من ٣'), findsOneWidget);
      expect(find.text(bad.first), findsNothing);
      await tt.tap(find.text(good.first));
      await tt.pump(const Duration(milliseconds: 100));
      expect(find.text('١ من ٣'), findsOneWidget);
      expect(find.text('أتممت الخطوات'), findsNothing);
      expect(find.text('${d['DOCTOR']}'), findsOneWidget);
      expect(tt.takeException(), isNull);
      await tt.pumpWidget(const SizedBox());
      C.dark = false;
    });
  }
}
