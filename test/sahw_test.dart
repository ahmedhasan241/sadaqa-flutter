import 'dart:convert';
import 'dart:io';

import 'package:flutter_localizations/flutter_localizations.dart' hide GlobalMaterialLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sadaqa_flutter/routes.dart';
import 'package:sadaqa_flutter/screens/duas.dart' show searchPlaces;
import 'package:sadaqa_flutter/screens/sahw.dart';
import 'package:sadaqa_flutter/theme.dart';
import 'package:sadaqa_flutter/widgets/feature_glyph.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// v1.62.3 «سجود السهو».
void main() {
  final d = jsonDecode(File('assets/data/sahw.json').readAsStringSync()) as Map;
  final learn = File('assets/data/learn.json').readAsStringSync();

  test('every ruling is word for word in the article', () {
    final texts = <String>[
      d['INTRO'],
      d['HADITH']['text'],
      d['HOW'],
      d['DOUBT_HADITH']['text'],
      d['PLACE'],
      for (final v in (d['CASES'] as Map).values) ...(v as List).cast<String>(),
    ];
    expect(texts, hasLength(13));
    for (final t in texts) {
      final j = jsonEncode(t);
      expect(learn.contains(j.substring(1, j.length - 1)), isTrue, reason: t);
    }
    expect([d['HADITH']['src'], d['DOUBT_HADITH']['src']], ['رواه البخاري ومسلم', 'رواه مسلم']);
    expect(learn.contains('"id": "${d['ARTICLE']}"') || learn.contains('"id":"${d['ARTICLE']}"'), isTrue);
    expect(File('../sadaqa/src/data/sahw.json').readAsStringSync(), File('assets/data/sahw.json').readAsStringSync());
  });

  test('every case has its answer', () {
    expect(sahwCases.map((c) => c.$1), (d['CASES'] as Map).keys);
    expect([for (final c in sahwCases) sahwAnswer(d, c.$1).length], [1, 1, 1, 4, 1]);
    expect(sahwAnswer(d, 'missed').single, contains('التشهد الأول'));
    expect(sahwAnswer(d, 'nothing'), isEmpty);
  });

  test('it is in the menu, in search, and has its shape', () {
    expect(routeFor('/sahw'), isA<SahwScreen>());
    expect(searchPlaces.any((p) => p.$4 == '/sahw' && p.$2.contains('شككت')), isTrue);
    expect(glyphFor(label: 'سجود السهو'), 'rug');
  });

  for (final dark in [false, true]) {
    testWidgets('${dark ? 'dark' : 'light'}: pick what happened and see what to do', (tt) async {
      SharedPreferences.setMockInitialValues({});
      C.dark = dark;
      await tt.binding.setSurfaceSize(const Size(390, 3600));
      await tt.pumpWidget(MaterialApp(
        theme: buildTheme(),
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar')],
        localizationsDelegates: const [GlobalMaterialLocalizations.delegate, GlobalWidgetsLocalizations.delegate],
        home: const SahwScreen(),
      ));
      for (var i = 0; i < 8; i++) {
        await tt.pump(const Duration(milliseconds: 250));
      }
      final e = tt.takeException();
      expect(e == null || '$e'.contains('is not supported by all of its localization'), isTrue, reason: '$e');
      final doubt = (d['CASES'] as Map)['doubt'] as List;
      expect(find.text(doubt[1] as String), findsNothing);
      await tt.tap(find.text('شككت كم ركعة صليت'));
      await tt.pump(const Duration(milliseconds: 400));
      expect(find.text('«${d['DOUBT_HADITH']['text']}»'), findsOneWidget);
      for (final t in doubt) {
        expect(find.text(t as String), findsOneWidget);
      }
      await tt.tap(find.text('سهوت وأنا خلف الإمام').first);
      await tt.pump(const Duration(milliseconds: 400));
      expect(find.text(((d['CASES'] as Map)['follower'] as List).single as String), findsOneWidget);
      expect(find.text(doubt[1] as String), findsNothing);
      // A second tap closes it.
      await tt.tap(find.text('سهوت وأنا خلف الإمام').first);
      await tt.pump(const Duration(milliseconds: 400));
      expect(find.text(((d['CASES'] as Map)['follower'] as List).single as String), findsNothing);
      expect(find.text('قبل السلام أم بعده؟'), findsOneWidget);
      expect(tt.takeException(), isNull);
      await tt.pumpWidget(const SizedBox());
      C.dark = false;
    });
  }
}
