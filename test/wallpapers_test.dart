import 'dart:convert';
import 'dart:io';
import 'package:flutter_localizations/flutter_localizations.dart' hide GlobalMaterialLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sadaqa_flutter/data/repo.dart';
import 'package:sadaqa_flutter/routes.dart';
import 'package:sadaqa_flutter/screens/duas.dart' show searchPlaces;
import 'package:sadaqa_flutter/screens/wallpapers.dart';
import 'package:sadaqa_flutter/theme.dart';
import 'package:sadaqa_flutter/widgets/feature_glyph.dart';

/// v1.62.3 «خلفيات إيمانية».
Widget _app(Widget home) => MaterialApp(
      theme: buildTheme(),
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar')],
      localizationsDelegates: const [GlobalMaterialLocalizations.delegate, GlobalWidgetsLocalizations.delegate],
      home: home,
    );

List<Object> _errors(WidgetTester t) {
  final out = <Object>[];
  for (Object? e = t.takeException(); e != null; e = t.takeException()) {
    if (!'$e'.contains('is not supported by all of its localization')) out.add(e);
  }
  return out;
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await Repo.load('wallpapers');
    await Repo.quran();
  });

  test('every verse comes whole from the Mushaf, with its surah and ayah', () async {
    final t = await loadWallTexts();
    expect(t.ayat, hasLength(27));
    final mushaf = jsonDecode(File('assets/data/quran.json').readAsStringSync()) as Map;
    final first = [for (final p in mushaf['pages'] as List) ...(p as List)].firstWhere((a) => a[0] == 13 && a[1] == 28)[2];
    expect(t.ayat.first.text, first);
    expect(t.ayat.first.source, 'الرعد: ٢٨');
    expect(t.ayat[1].source, 'الشرح: ٥');
    expect(t.ayat.last.source, 'الزمر: ٥٣');
    // The rub' al-hizb mark that opens some verses is left out of a wallpaper.
    expect(t.ayat.last.text.startsWith('قُلْ'), isTrue);
    for (final a in t.ayat) {
      expect(a.quran, isTrue);
      expect(a.source, matches(RegExp(r'^[ء-ي ]+: [٠-٩]+$')));
    }
  });

  test('every dhikr is one the app already carries, and every one has its source', () async {
    final t = await loadWallTexts();
    final known = <String>{};
    for (final f in ['azkar', 'hourly']) {
      void walk(Object? v) {
        if (v is String) known.add(v);
        if (v is List) v.forEach(walk);
        if (v is Map) v.values.forEach(walk);
      }

      walk(jsonDecode(File('assets/data/$f.json').readAsStringSync()));
    }
    expect(t.duas, hasLength(13));
    for (final d in t.duas) {
      expect(d.source, isNotEmpty);
      expect(known.any((k) => k.contains(d.text)), isTrue, reason: d.text);
    }
  });

  test('the app and the website carry the same list', () {
    expect(File('../sadaqa/src/data/wallpapers.json').readAsStringSync(), File('assets/data/wallpapers.json').readAsStringSync());
  });

  test('the text gets smaller as it gets longer', () {
    expect(wallFontSize('إِنَّ مَعَ ٱلْعُسْرِ يُسْرًۭا'), 34);
    expect(wallFontSize('x' * 60), 27);
    expect(wallFontSize('x' * 110), 23);
    expect(wallFontSize('x' * 180), 20);
  });

  test('it is in «المزيد», in search, and has its shape', () {
    expect(routeFor('/wallpapers'), isA<WallpapersScreen>());
    expect(searchPlaces.any((p) => p.$4 == '/wallpapers' && p.$2.contains('شاشه القفل')), isTrue);
    expect(glyphFor(label: 'خلفيات إيمانية'), 'sunrise');
  });

  for (final dark in [false, true]) {
    testWidgets('${dark ? 'dark' : 'light'}: pick words and a scene, and every wallpaper fits', (t) async {
      C.dark = dark;
      await t.binding.setSurfaceSize(const Size(390, 1500));
      await t.pumpWidget(_app(const WallpapersScreen()));
      for (var i = 0; i < 8; i++) {
        await t.pump(const Duration(milliseconds: 250));
      }
      expect(find.text('الرعد: ٢٨'), findsOneWidget);
      expect(find.text('١ من ٢٧'), findsOneWidget);
      // Back from the first goes round to the last.
      await t.tap(find.text('السابق'));
      await t.pump(const Duration(milliseconds: 300));
      expect(find.text('الزمر: ٥٣'), findsOneWidget);
      expect(find.text('٢٧ من ٢٧'), findsOneWidget);
      await t.tap(find.text('أذكار وأدعية'));
      await t.pump(const Duration(milliseconds: 300));
      expect(find.text('متفق عليه'), findsOneWidget);
      expect(find.text('١ من ١٣'), findsOneWidget);
      // Every wallpaper, on every scene, without the text overflowing.
      for (var s = 0; s < wallScenes.length; s++) {
        await t.tap(find.text(wallScenes[s].name));
        await t.pump(const Duration(milliseconds: 100));
        for (var k = 0; k < 13; k++) {
          await t.tap(find.text('التالي'));
          await t.pump(const Duration(milliseconds: 50));
        }
      }
      await t.tap(find.text('آيات'));
      await t.pump(const Duration(milliseconds: 100));
      for (var s = 0; s < wallScenes.length; s++) {
        await t.tap(find.text(wallScenes[s].name));
        await t.pump(const Duration(milliseconds: 100));
        for (var k = 0; k < 27; k++) {
          await t.tap(find.text('التالي'));
          await t.pump(const Duration(milliseconds: 50));
        }
      }
      expect(find.byType(FeatureGlyph), findsWidgets);
      expect(_errors(t), isEmpty);
      await t.pumpWidget(const SizedBox());
      C.dark = false;
    });
  }
}
