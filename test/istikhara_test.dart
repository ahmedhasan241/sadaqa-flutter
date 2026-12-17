import 'dart:convert';
import 'dart:io';

import 'package:flutter_localizations/flutter_localizations.dart' hide GlobalMaterialLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sadaqa_flutter/routes.dart';
import 'package:sadaqa_flutter/screens/duas.dart' show searchPlaces;
import 'package:sadaqa_flutter/screens/istikhara.dart';
import 'package:sadaqa_flutter/services/store.dart';
import 'package:sadaqa_flutter/theme.dart';
import 'package:sadaqa_flutter/widgets/feature_glyph.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// v1.62.6 «صلاة الاستخارة».
void main() {
  final d = jsonDecode(File('assets/data/istikhara.json').readAsStringSync()) as Map;
  final learn = File('assets/data/learn.json').readAsStringSync();

  test('every text is word for word in the article', () {
    final texts = <String>[];
    void walk(Object? o, String key) {
      if (key == 'ARTICLE') return;
      if (o is String) texts.add(o);
      if (o is List) {
        for (final x in o) {
          walk(x, '');
        }
      }
      if (o is Map) o.forEach((k, v) => walk(v, '$k'));
    }

    walk(d, '');
    expect(texts, hasLength(18));
    for (final t in texts) {
      final j = jsonEncode(t);
      expect(learn.contains(j.substring(1, j.length - 1)), isTrue, reason: t);
    }
    expect(learn.contains('"id": "${d['ARTICLE']}"') || learn.contains('"id":"${d['ARTICLE']}"'), isTrue);
    expect(File('../sadaqa/src/data/istikhara.json').readAsStringSync(), File('assets/data/istikhara.json').readAsStringSync());
  });

  test('the dua names the matter at its two «هذا الأمر», as the article says', () {
    final parts = istikharaParts('${(d['DUA'] as Map)['text']}');
    expect(parts, hasLength(3));
    expect(parts.first.startsWith('اللَّهُمَّ إِنِّي أَسْتَخِيرُكَ'), isTrue);
    expect((d['HOW'] as List)[2], contains('وسمِّ حاجتك عند قولك: «هذا الأمر»'));
  });

  test('«استخاراتي» keeps the newest first, the last 50, and how each went', () {
    var l = <Istikhara>[];
    for (var i = 0; i < 52; i++) {
      l = istikharaAdd(l, ' أمر $i ', DateTime(2026, 12, 17));
    }
    expect(l, hasLength(50));
    expect(l.first, (matter: 'أمر 51', day: '2026-12-17', outcome: null));
    l = [(matter: 'سفري', day: '2026-12-17', outcome: 'easy'), ...l.skip(1)];
    final back = istikharaRead(jsonDecode(jsonEncode(istikharaWrite(l))));
    expect(back.first, (matter: 'سفري', day: '2026-12-17', outcome: 'easy'));
    expect(back[1].outcome, isNull);
    expect(istikharaRead('not a list'), isEmpty);
  });

  test('it is in the menu, in search, and has its picture', () {
    expect(routeFor('/istikhara'), isA<IstikharaScreen>());
    expect(searchPlaces.any((p) => p.$4 == '/istikhara' && p.$2.contains('استخاره')), isTrue);
    expect(glyphFor(label: 'صلاة الاستخارة'), 'hands');
  });

  for (final dark in [false, true]) {
    testWidgets('${dark ? 'dark' : 'light'}: name the matter, see it in the dua, keep it, mark how it went', (tt) async {
      SharedPreferences.setMockInitialValues({});
      C.dark = dark;
      await tt.binding.setSurfaceSize(const Size(390, 4200));
      await tt.pumpWidget(MaterialApp(
        theme: buildTheme(),
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar')],
        localizationsDelegates: const [GlobalMaterialLocalizations.delegate, GlobalWidgetsLocalizations.delegate],
        home: const IstikharaScreen(),
      ));
      for (var i = 0; i < 8; i++) {
        await tt.pump(const Duration(milliseconds: 250));
      }
      final e = tt.takeException();
      expect(e == null || '$e'.contains('is not supported by all of its localization'), isTrue, reason: '$e');
      String dua() => find.byType(RichText).evaluate().map((x) => (x.widget as RichText).text.toPlainText()).firstWhere((t) => t.contains('أَسْتَخِيرُكَ'));
      expect(RegExp('وتسمّي حاجتك').allMatches(dua()), hasLength(2));
      expect(find.text('استخاراتي'), findsNothing);

      await tt.enterText(find.byType(TextField), 'سفري إلى مكة');
      await tt.pump();
      expect(RegExp(r'هَذَا الْأَمْرَ \(سفري إلى مكة\)').allMatches(dua()), hasLength(2));

      await tt.tap(find.text('سجّل استخارتي'));
      await tt.pump(const Duration(milliseconds: 400));
      expect(find.text('استخاراتي'), findsOneWidget);
      expect(find.text('سفري إلى مكة'), findsOneWidget);
      expect((tt.widget(find.byType(TextField)) as TextField).controller!.text, isEmpty);

      await tt.tap(find.text('تيسّر لي'));
      await tt.pump(const Duration(milliseconds: 300));
      final kept = istikharaRead(await Store.get<List>('istikhara', const []));
      expect(kept.single.matter, 'سفري إلى مكة');
      expect(kept.single.outcome, 'easy');
      expect(tt.takeException(), isNull);
      await tt.pumpWidget(const SizedBox());
      await tt.pump(const Duration(seconds: 5));
      C.dark = false;
    });
  }
}
