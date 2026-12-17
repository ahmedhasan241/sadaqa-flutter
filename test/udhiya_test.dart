import 'dart:convert';
import 'dart:io';

import 'package:flutter_localizations/flutter_localizations.dart' hide GlobalMaterialLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sadaqa_flutter/routes.dart';
import 'package:sadaqa_flutter/screens/duas.dart' show searchPlaces;
import 'package:sadaqa_flutter/screens/udhiya.dart';
import 'package:sadaqa_flutter/theme.dart';
import 'package:sadaqa_flutter/widgets/feature_glyph.dart';
import 'package:sadaqa_flutter/widgets/ui.dart' show ChipBar, HeroBanner;
import 'package:shared_preferences/shared_preferences.dart';

/// v1.62.3 «أضحيتي».
void main() {
  final d = jsonDecode(File('assets/data/udhiya.json').readAsStringSync()) as Map;
  final learn = File('assets/data/learn.json').readAsStringSync();

  test('every ruling is word for word in the five articles', () {
    final texts = <String>[];
    void walk(Object? o, String key) {
      if (key == 'ARTICLES' || key == 'src') return;
      if (o is String) texts.add(o);
      if (o is List) {
        for (final x in o) {
          walk(x, '');
        }
      }
      if (o is Map) o.forEach((k, v) => walk(v, '$k'));
    }

    walk(d, '');
    expect(texts, hasLength(61));
    for (final t in texts) {
      final j = jsonEncode(t);
      expect(learn.contains(j.substring(1, j.length - 1)), isTrue, reason: t);
    }
    expect((d['ARTICLES'] as Map).values, hasLength(5));
    for (final id in (d['ARTICLES'] as Map).values) {
      expect(learn.contains('"id": "$id"') || learn.contains('"id":"$id"'), isTrue, reason: '$id');
    }
    expect([d['RULING']['kawthar']['src'], d['RULING']['hajj37']['src'], d['DIST']['ayah']['src']], ['الكوثر: ٢', 'الحج: ٣٧', 'الحج: ٢٨']);
    expect((d['COND']['ages'] as List), hasLength(4));
    expect((d['COND']['share'] as List), hasLength(3));
    expect(File('../sadaqa/src/data/udhiya.json').readAsStringSync(), File('assets/data/udhiya.json').readAsStringSync());
  });

  test('the year turns after the 13th of Dhu al-Hijjah, and the dates of 1448', () {
    expect(udhiyaYear((d: 8, m: 7, y: 1448)), 1448);
    expect(udhiyaYear((d: 13, m: 12, y: 1447)), 1447);
    expect(udhiyaYear((d: 14, m: 12, y: 1447)), 1448);
    final dt = udhiyaDates(1448, 0);
    expect(dt.start, DateTime(2027, 5, 6));
    expect(dt.days, [DateTime(2027, 5, 16), DateTime(2027, 5, 17), DateTime(2027, 5, 18), DateTime(2027, 5, 19)]);
    expect(udhiyaDates(1448, 1).days.first, DateTime(2027, 5, 15));
  });

  test('numbers typed either way, shown in Arabic digits', () {
    expect(udhiyaParse('١٢٫٥'), 12.5);
    expect(udhiyaParse(' 12,5 '), 12.5);
    expect(udhiyaParse('3500'), 3500);
    for (final bad in ['', '0', '-3', 'abc']) {
      expect(udhiyaParse(bad), isNull, reason: bad);
    }
    expect(udhiyaNum(3000 / 7), '٤٢٨٫٦');
    expect(udhiyaNum(12 / 3), '٤');
    expect(udhiyaNum(10 / 3), '٣٫٣');
    expect([for (final k in udhiyaKinds) (k.$3, k.$4)], [(0, 0), (1, 0), (2, 1), (3, 1)]);
  });

  test('it is in the menu, in search, and has its shape', () {
    expect(routeFor('/udhiya'), isA<UdhiyaScreen>());
    expect(searchPlaces.any((p) => p.$4 == '/udhiya' && p.$2.contains('خروف')), isTrue);
    expect(glyphFor(label: 'أضحيتي'), 'kaaba');
  });

  Future<void> pick(WidgetTester tt, String label, {bool last = false}) async {
    final bars = find.byType(ChipBar<String>);
    final bar = last ? bars.last : bars.first;
    final chip = find.descendant(of: bar, matching: find.text(label));
    await tt.scrollUntilVisible(chip, 100, scrollable: find.descendant(of: bar, matching: find.byType(Scrollable)).first);
    await tt.ensureVisible(chip);
    await tt.pump(const Duration(milliseconds: 300));
    await tt.tap(chip);
    await tt.pump(const Duration(milliseconds: 400));
  }

  for (final dark in [false, true]) {
    testWidgets('${dark ? 'dark' : 'light'}: the dates, a cow split between partners, the meat in thirds', (tt) async {
      SharedPreferences.setMockInitialValues({});
      C.dark = dark;
      await tt.binding.setSurfaceSize(const Size(390, 4200));
      await tt.pumpWidget(MaterialApp(
        theme: buildTheme(),
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar')],
        localizationsDelegates: const [GlobalMaterialLocalizations.delegate, GlobalWidgetsLocalizations.delegate],
        home: UdhiyaScreen(today: DateTime(2026, 12, 17)),
      ));
      for (var i = 0; i < 8; i++) {
        await tt.pump(const Duration(milliseconds: 250));
      }
      final e = tt.takeException();
      expect(e == null || '$e'.contains('is not supported by all of its localization'), isTrue, reason: '$e');
      expect(find.text('مواعيد أضحية ١٤٤٨ هـ'), findsOneWidget);
      expect(find.text('مساء الخميس ٦ مايو ٢٠٢٧'), findsOneWidget);
      expect(find.text('الأحد ١٦ مايو ٢٠٢٧'), findsOneWidget);
      expect(tt.widget<HeroBanner>(find.byType(HeroBanner)).stats, [(150, 'الأيام حتى العيد')]);
      expect(find.text('${(d['ABST']['rules'] as List).first}'), findsOneWidget);

      await pick(tt, 'شروطها');
      expect(find.text('${(d['COND']['ages'] as List)[0]}'), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
      await pick(tt, 'بقر أو جاموس', last: true);
      expect(find.text('${(d['COND']['ages'] as List)[2]}'), findsOneWidget);
      await tt.enterText(find.byType(TextField), '3500');
      await tt.pump(const Duration(milliseconds: 300));
      expect(find.text('نصيب كل شريك: ٥٠٠'), findsOneWidget);
      await tt.tap(find.byTooltip('شريك أقل'));
      await tt.pump(const Duration(milliseconds: 300));
      expect(find.text('عدد الشركاء: ٦'), findsOneWidget);
      expect(find.text('نصيب كل شريك: ٥٨٣٫٣'), findsOneWidget);
      final saved = jsonDecode((await SharedPreferences.getInstance()).getString('udhiya') ?? '{}') as Map;
      expect([saved['kind'], saved['price'], saved['partners']], ['cow', '3500', 6]);

      await pick(tt, 'التوزيع');
      await tt.enterText(find.byType(TextField), '١٢');
      await tt.pump(const Duration(milliseconds: 300));
      expect(find.text('٤ كجم'), findsNWidgets(3));
      await pick(tt, 'حكمها');
      expect(find.text('${d['RULING']['deceased']}'), findsOneWidget);
      expect(tt.takeException(), isNull);
      await tt.pumpWidget(const SizedBox());
      C.dark = false;
    });
  }
}
