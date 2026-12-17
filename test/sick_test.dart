import 'dart:convert';
import 'dart:io';

import 'package:flutter_localizations/flutter_localizations.dart' hide GlobalMaterialLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sadaqa_flutter/routes.dart';
import 'package:sadaqa_flutter/screens/duas.dart' show searchPlaces;
import 'package:sadaqa_flutter/screens/sick.dart';
import 'package:sadaqa_flutter/theme.dart';
import 'package:sadaqa_flutter/widgets/feature_glyph.dart';
import 'package:sadaqa_flutter/widgets/ui.dart' show ChipBar;
import 'package:shared_preferences/shared_preferences.dart';

/// v1.62.3 «رفيق المريض».
void main() {
  final d = jsonDecode(File('assets/data/sick.json').readAsStringSync()) as Map;
  final learn = File('assets/data/learn.json').readAsStringSync();
  final steps = (d['STEPS'] as List).cast<String>();

  test('every ruling and du\'a is word for word in the two articles', () {
    String q(String k) => (d[k] as Map)['text'] as String;
    final texts = <String>[
      q('RIGHTS'),
      q('KHURFA'),
      d['VISIT_INTRO'],
      for (final x in (d['SAY'] as List).cast<Map>()) x['text'],
      ...(d['VISIT_ADAB'] as List).cast<String>(),
      ...(d['FOR_SICK'] as List).cast<String>(),
      d['PRAYER_INTRO'],
      q('AYAH_ISTITAA'),
      q('HADITH_STAND'),
      ...steps,
      d['HANAFI'],
      d['CHAIR'],
      ...(d['TAHARA'] as List).cast<String>(),
      q('AYAH_HARAJ'),
    ];
    expect(texts, hasLength(33));
    for (final t in texts) {
      final j = jsonEncode(t);
      expect(learn.contains(j.substring(1, j.length - 1)), isTrue, reason: t);
    }
    expect([for (final x in (d['SAY'] as List).cast<Map>()) x['src']], ['رواه البخاري', 'رواه أبو داود والترمذي', 'رواه البخاري']);
    expect([d['AYAH_ISTITAA']['src'], d['AYAH_HARAJ']['src']], ['التغابن: ١٦', 'الحج: ٧٨']);
    for (final id in [d['PRAYER_ARTICLE'], d['VISIT_ARTICLE']]) {
      expect(learn.contains('"id": "$id"') || learn.contains('"id":"$id"'), isTrue, reason: '$id');
    }
    expect(File('../sadaqa/src/data/sick.json').readAsStringSync(), File('assets/data/sick.json').readAsStringSync());
  });

  test('each way of praying shows its steps, all six covered once', () {
    expect([for (final p in sickPositions) sickSteps(p.$1)], [
      [0],
      [1, 2],
      [3],
      [4, 5],
    ]);
    expect(sickPositions.expand((p) => p.$3).toList(), [0, 1, 2, 3, 4, 5]);
    expect(steps, hasLength(6));
    expect(sickShareText({'text': 'لَا بَأْسَ', 'src': 'رواه البخاري'}), '«لَا بَأْسَ»\n(رواه البخاري)');
  });

  test('it is in the menu, in search, and has its shape', () {
    expect(routeFor('/sick'), isA<SickScreen>());
    expect(searchPlaces.any((p) => p.$4 == '/sick' && p.$2.contains('كرسي')), isTrue);
    expect(glyphFor(label: 'رفيق المريض'), 'honey');
  });

  for (final dark in [false, true]) {
    testWidgets('${dark ? 'dark' : 'light'}: say it seven times, then how to pray lying down', (tt) async {
      SharedPreferences.setMockInitialValues({});
      C.dark = dark;
      await tt.binding.setSurfaceSize(const Size(390, 4200));
      await tt.pumpWidget(MaterialApp(
        theme: buildTheme(),
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar')],
        localizationsDelegates: const [GlobalMaterialLocalizations.delegate, GlobalWidgetsLocalizations.delegate],
        home: const SickScreen(),
      ));
      for (var i = 0; i < 8; i++) {
        await tt.pump(const Duration(milliseconds: 250));
      }
      final e = tt.takeException();
      expect(e == null || '$e'.contains('is not supported by all of its localization'), isTrue, reason: '$e');
      expect(find.byTooltip('أرسله لمريض'), findsNWidgets(3));
      for (var i = 0; i < 7; i++) {
        await tt.tap(find.textContaining('قلتها'));
        await tt.pump(const Duration(milliseconds: 100));
      }
      expect(find.text('تمّت سبعًا، ابدأ من جديد'), findsOneWidget);
      await tt.tap(find.text('أنا مريض'));
      await tt.pump(const Duration(milliseconds: 400));
      expect(find.text(steps[0]), findsOneWidget);
      expect(find.text('${d['CHAIR']}'), findsOneWidget);
      final chip = find.descendant(of: find.byType(ChipBar<String>), matching: find.text('مستلقيًا'));
      await tt.scrollUntilVisible(chip, 100, scrollable: find.descendant(of: find.byType(ChipBar<String>), matching: find.byType(Scrollable)).first);
      await tt.ensureVisible(chip);
      await tt.pump(const Duration(milliseconds: 300));
      await tt.tap(chip);
      await tt.pump(const Duration(milliseconds: 400));
      expect(find.text(steps[0]), findsNothing);
      expect(find.text(steps[4]), findsOneWidget);
      expect(find.text(steps[5]), findsOneWidget);
      expect(find.text('${d['CHAIR']}'), findsNothing);
      expect(find.text('وصيتي وحقوقي'), findsOneWidget);
      expect(tt.takeException(), isNull);
      await tt.pumpWidget(const SizedBox());
      C.dark = false;
    });
  }
}
