import 'dart:convert';
import 'dart:io';

import 'package:flutter_localizations/flutter_localizations.dart' hide GlobalMaterialLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sadaqa_flutter/routes.dart';
import 'package:sadaqa_flutter/screens/duas.dart' show searchPlaces;
import 'package:sadaqa_flutter/screens/janazah.dart';
import 'package:sadaqa_flutter/services/store.dart';
import 'package:sadaqa_flutter/theme.dart';
import 'package:sadaqa_flutter/widgets/feature_glyph.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// v1.62.3 «صلاة الجنازة».
void main() {
  final d = jsonDecode(File('assets/data/janazah.json').readAsStringSync()) as Map;
  final learn = File('assets/data/learn.json').readAsStringSync();

  test('every ruling and du\'a is word for word in «المرجع الديني»', () {
    final texts = <String>[
      d['INTRO'],
      d['QIRAT']['text'],
      d['DUA3']['text'],
      d['DUA3_NOTE'],
      d['DUA4']['text'],
      d['MADHHAB'],
      ...(d['RULINGS'] as List).cast<String>(),
      for (final s in (d['STEPS'] as List).cast<Map>()) s['body'],
    ];
    expect(texts, hasLength(16));
    for (final t in texts) {
      final j = jsonEncode(t);
      expect(learn.contains(j.substring(1, j.length - 1)), isTrue, reason: t);
    }
    expect([d['QIRAT']['src'], d['DUA3']['src']], ['متفق عليه', 'رواه مسلم']);
    expect((d['STEPS'] as List).map((s) => s['title']), ['قبل التكبير', 'التكبيرة الأولى', 'التكبيرة الثانية', 'التكبيرة الثالثة', 'التكبيرة الرابعة', 'التسليم']);
  });

  test('the articles it links to are there, with these titles', () {
    for (final x in [...(d['JOURNEY'] as List).cast<Map>(), {'id': d['PRAYER_ARTICLE'], 'title': 'صلاة الجنازة خطوة بخطوة'}]) {
      expect(learn.contains('"id": "${x['id']}"') || learn.contains('"id":"${x['id']}"'), isTrue, reason: '${x['id']}');
      expect(learn.contains(jsonEncode(x['title'])), isTrue, reason: '${x['title']}');
    }
    expect((d['JOURNEY'] as List).length, 8);
  });

  test('the same data in the app and on the site', () {
    expect(File('../sadaqa/src/data/janazah.json').readAsStringSync(), File('assets/data/janazah.json').readAsStringSync());
  });

  test('takbirat said, and the record never goes below zero', () {
    expect([for (var i = 0; i < 6; i++) janazahTakbirat(i)], [0, 1, 2, 3, 4, 4]);
    var r = janazahBump({}, 'prayed', 1);
    r = janazahBump(r, 'prayed', 1);
    r = janazahBump(r, 'buried', -1);
    expect(r, {'prayed': 2, 'buried': 0});
  });

  test('it is in the menu, in search, and has its shape', () {
    expect(routeFor('/janazah'), isA<JanazahScreen>());
    expect(searchPlaces.any((p) => p.$4 == '/janazah' && p.$2.contains('تكبيرات')), isTrue);
    expect(glyphFor(label: 'صلاة الجنازة'), 'rug');
  });

  for (final dark in [false, true]) {
    testWidgets('${dark ? 'dark' : 'light'}: follow the prayer to the end and back, and keep the record', (tt) async {
      SharedPreferences.setMockInitialValues({});
      C.dark = dark;
      await tt.binding.setSurfaceSize(const Size(390, 4200));
      await tt.pumpWidget(MaterialApp(
        theme: buildTheme(),
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar')],
        localizationsDelegates: const [GlobalMaterialLocalizations.delegate, GlobalWidgetsLocalizations.delegate],
        home: const JanazahScreen(),
      ));
      for (var i = 0; i < 8; i++) {
        await tt.pump(const Duration(milliseconds: 250));
      }
      final e = tt.takeException();
      expect(e == null || '$e'.contains('is not supported by all of its localization'), isTrue, reason: '$e');
      expect(find.text('قبل التكبير'), findsOneWidget);
      expect(find.text('الخطوة ١ من ٦'), findsOneWidget);
      Future<void> next() async {
        await tt.tap(find.text('التالي'));
        await tt.pump(const Duration(milliseconds: 400));
      }

      for (var i = 0; i < 3; i++) {
        await next();
      }
      expect(find.text('التكبيرة الثالثة'), findsWidgets);
      expect(find.text('«${d['DUA3']['text']}»'), findsOneWidget);
      await next();
      expect(find.text('«${d['DUA4']['text']}»'), findsOneWidget);
      await tt.tap(find.text('السابق'));
      await tt.pump(const Duration(milliseconds: 400));
      expect(find.text('الخطوة ٤ من ٦'), findsOneWidget);
      await next();
      await next();
      expect(find.text('الخطوة ٦ من ٦'), findsOneWidget);
      await tt.tap(find.text('أعد'));
      await tt.pump(const Duration(milliseconds: 400));
      expect(find.text('الخطوة ١ من ٦'), findsOneWidget);
      // The record.
      await tt.tap(find.byTooltip('صلّيت على جنازة'));
      await tt.tap(find.byTooltip('صلّيت على جنازة'));
      await tt.tap(find.byTooltip('شهدت دفن جنازة'));
      await tt.pump(const Duration(milliseconds: 300));
      await tt.tap(find.byTooltip('تراجع').first);
      await tt.pump(const Duration(milliseconds: 300));
      expect(await Store.get<Map>('janazah', const {}), {'prayed': 1, 'buried': 1});
      expect(find.text('ادعُ لمن فقدت'), findsOneWidget);
      expect(find.text('من الاحتضار إلى ما بعد الدفن'), findsOneWidget);
      expect(tt.takeException(), isNull);
      await tt.pumpWidget(const SizedBox());
      C.dark = false;
    });
  }
}
