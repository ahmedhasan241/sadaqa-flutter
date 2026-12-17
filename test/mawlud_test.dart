import 'dart:convert';
import 'dart:io';

import 'package:flutter_localizations/flutter_localizations.dart' hide GlobalMaterialLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sadaqa_flutter/routes.dart';
import 'package:sadaqa_flutter/screens/duas.dart' show searchPlaces;
import 'package:sadaqa_flutter/screens/mawlud.dart';
import 'package:sadaqa_flutter/services/store.dart';
import 'package:sadaqa_flutter/theme.dart';
import 'package:sadaqa_flutter/widgets/feature_glyph.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// v1.62.3 «مولودي».
void main() {
  final d = jsonDecode(File('assets/data/mawlud.json').readAsStringSync()) as Map;
  final learn = File('assets/data/learn.json').readAsStringSync();

  test('every ruling is word for word in the aqiqah article', () {
    final texts = <String>[
      d['INTRO'],
      d['HADITH']['text'],
      d['AMOUNT']['text'],
      d['AMOUNT_NOTE'],
      d['MALIKI'],
      d['SHARING'],
      ...(d['TIMES'] as List).cast<String>(),
      ...(d['SUNAN'] as List).cast<String>(),
    ];
    expect(texts, hasLength(13));
    for (final t in texts) {
      final j = jsonEncode(t);
      expect(learn.contains(j.substring(1, j.length - 1)), isTrue, reason: t);
    }
    expect(learn.contains('"id": "${d['ARTICLE']}"') || learn.contains('"id":"${d['ARTICLE']}"'), isTrue);
    expect(File('../sadaqa/src/data/mawlud.json').readAsStringSync(), File('assets/data/mawlud.json').readAsStringSync());
  });

  test('the seventh day counts the day of birth', () {
    final days = mawludDays(DateTime(2026, 12, 17));
    expect(days, [DateTime(2026, 12, 23), DateTime(2026, 12, 30), DateTime(2027, 1, 6)]);
    expect(mawludDate(days.first), 'الأربعاء ٢٣ ديسمبر ٢٠٢٦');
    expect(mawludHijri(days.first, 0), '١٤ رجب ١٤٤٨ هـ');
    expect(mawludHijri(DateTime(2026, 12, 17), 0), '٨ رجب ١٤٤٨ هـ');
    expect(mawludHijri(days.last, 1), '٢٩ رجب ١٤٤٨ هـ');
    expect(mawludDayNo(DateTime(2026, 12, 17), DateTime(2026, 12, 17)), 1);
    expect(mawludDayNo(DateTime(2026, 12, 17), DateTime(2026, 12, 23)), 7);
  });

  test('how far away a day is', () {
    final t = DateTime(2026, 12, 20);
    expect([for (final n in [-1, 0, 1, 2, 3, 11]) mawludWhen(DateTime(2026, 12, 20 + n), t)], ['مضى', 'اليوم', 'غدًا', 'بعد يومين', 'بعد ٣ أيام', 'بعد ١١ يومًا']);
  });

  test('the note to share', () {
    final s = mawludShareText(name: ' عمر ', boy: true, seventh: DateTime(2026, 12, 23), offset: 0);
    expect(s, 'رزقنا الله بـ«عمر»، والحمد لله.\nالعقيقة إن شاء الله يوم الأربعاء ٢٣ ديسمبر ٢٠٢٦، الموافق ١٤ رجب ١٤٤٨ هـ.');
    expect(mawludShareText(name: '', boy: false, seventh: DateTime(2026, 12, 23), offset: 0), startsWith('رزقنا الله بمولودة،'));
  });

  test('it is in the menu, in search, and has its shape', () {
    expect(routeFor('/mawlud'), isA<MawludScreen>());
    expect(searchPlaces.any((p) => p.$4 == '/mawlud' && p.$2.contains('عقيقه')), isTrue);
    expect(glyphFor(label: 'مولودي'), 'house');
  });

  for (final dark in [false, true]) {
    testWidgets('${dark ? 'dark' : 'light'}: a girl born three days ago, her days and her sunan', (tt) async {
      SharedPreferences.setMockInitialValues({});
      await Store.set('mawlud', {'birth': '2026-12-17', 'boy': true, 'name': 'مريم'});
      C.dark = dark;
      await tt.binding.setSurfaceSize(const Size(390, 4200));
      await tt.pumpWidget(MaterialApp(
        theme: buildTheme(),
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar')],
        localizationsDelegates: const [GlobalMaterialLocalizations.delegate, GlobalWidgetsLocalizations.delegate],
        home: MawludScreen(today: DateTime(2026, 12, 20)),
      ));
      for (var i = 0; i < 8; i++) {
        await tt.pump(const Duration(milliseconds: 250));
      }
      final e = tt.takeException();
      expect(e == null || '$e'.contains('is not supported by all of its localization'), isTrue, reason: '$e');
      expect(find.text('اليوم السابع'), findsOneWidget);
      expect(find.text('الأربعاء ٢٣ ديسمبر ٢٠٢٦'), findsOneWidget);
      expect(find.text('بعد ٣ أيام'), findsOneWidget);
      expect(find.text('عن الولد: شاتان مكافئتان'), findsOneWidget);
      await tt.tap(find.text('بنت'));
      await tt.pump(const Duration(milliseconds: 400));
      expect(find.text('عن البنت: شاة'), findsOneWidget);
      await tt.tap(find.text((d['SUNAN'] as List).first as String));
      await tt.pump(const Duration(milliseconds: 300));
      expect(find.text('١ من ٤'), findsOneWidget);
      final v = await Store.get<Map>('mawlud', const {});
      expect([v['boy'], v['done'], v['name']], [false, [0], 'مريم']);
      await tt.tap(find.text('ابدأ لمولود آخر'));
      await tt.pump(const Duration(milliseconds: 300));
      expect(find.text('اختر تاريخ الولادة'), findsOneWidget);
      expect(await Store.get<Map>('mawlud', const {}), isEmpty);
      expect(tt.takeException(), isNull);
      await tt.pumpWidget(const SizedBox());
      C.dark = false;
    });
  }
}
