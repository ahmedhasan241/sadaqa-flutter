import 'dart:convert';
import 'dart:io';
import 'package:flutter_localizations/flutter_localizations.dart' hide GlobalMaterialLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sadaqa_flutter/data/repo.dart';
import 'package:sadaqa_flutter/routes.dart';
import 'package:sadaqa_flutter/screens/duas.dart' show searchPlaces;
import 'package:sadaqa_flutter/screens/safar.dart';
import 'package:sadaqa_flutter/services/prayer.dart' show City;
import 'package:sadaqa_flutter/services/store.dart';
import 'package:sadaqa_flutter/theme.dart';
import 'package:sadaqa_flutter/util/ar.dart';
import 'package:sadaqa_flutter/widgets/feature_glyph.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// v1.62.3 «رفيق السفر».
void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await Repo.load('safar');
  });

  const alex = City('الإسكندرية', 'EG', 31.2001, 29.9187);

  test('distance, and what it says about shortening', () {
    final km = safarKm(30.0444, 31.2357, alex.lat, alex.lng);
    expect(km, inInclusiveRange(178, 182));
    expect(safarKm(30.0444, 31.2357, 30.0131, 31.2089), lessThan(10));
    expect(safarVerdict(km), contains('تبلغ مسافة القصر'));
    expect(safarVerdict(60), startsWith('المسافة بخط مستقيم أقل من ٨٠ كم'));
    expect(safarVerdict(safarQasrKm), contains('تبلغ'));
  });

  test('the prayers in travel: only the four-rak\'a ones are shortened', () {
    expect([for (final (_, f, s) in safarPrayers) safarRakaat(f, s)], ['ركعتان', '٤ ركعات ← ركعتان', '٤ ركعات ← ركعتان', '٣ ركعات', '٤ ركعات ← ركعتان']);
  });

  test('the destination and the checklist are kept', () {
    var s = safarSetDest({}, alex);
    expect(safarDest(s)!.name, 'الإسكندرية');
    s = safarToggle(safarToggle(s, 3), 0);
    expect(safarDone(s), [0, 3]);
    expect(safarDone(safarToggle(s, 3)), [0]);
    expect(safarDest(safarSetDest(s, null)), isNull);
  });

  group('the words', () {
    final data = jsonDecode(File('assets/data/safar.json').readAsStringSync()) as Map;
    final learn = File('assets/data/learn.json').readAsStringSync();

    test('every ruling and du\'a is the reference articles\' own, word for word', () {
      final texts = <String>[
        for (final q in data['QUOTES'] as List) ...['${q['text']}', '${q['src']}'],
        ...(data['QASR'] as List).cast<String>(),
        ...(data['BEFORE'] as List).cast<String>(),
        ...(data['DURING'] as List).cast<String>(),
        for (final k in ['QASR_NOTE', 'JAM', 'JAM_NOTE', 'FAREWELL', 'DUA_INTRO', 'RETURN']) '${data[k]}',
        '${data['DUA']['text']}',
        '${data['DUA']['src']}',
      ];
      expect(texts, hasLength(27));
      for (final t in texts) {
        expect(learn.contains(jsonEncode(t)), isTrue, reason: t);
      }
      for (final id in (data['ARTICLES'] as Map).values) {
        expect(learn.contains('"id": "$id"') || learn.contains('"id":"$id"'), isTrue, reason: '$id');
      }
      // The 80 km the verdict uses is the article's.
      expect((data['QASR'] as List).any((t) => '$t'.contains('ثمانين كيلومترًا')), isTrue);
    });

    test('the app and the website carry the same file', () {
      expect(File('../sadaqa/src/data/safar.json').readAsStringSync(), File('assets/data/safar.json').readAsStringSync());
    });

    test('it is in «المزيد», in search, and has its shape', () {
      expect(routeFor('/safar'), isA<SafarScreen>());
      expect(searchPlaces.any((p) => p.$4 == '/safar' && p.$2.contains('قصر')), isTrue);
      expect(glyphFor(label: 'رفيق السفر'), 'ship');
    });
  });

  for (final dark in [false, true]) {
    testWidgets('${dark ? 'dark' : 'light'}: a trip to Alexandria, the prayers, and ticking the checklist', (t) async {
      SharedPreferences.setMockInitialValues({});
      await Store.set('safar', safarSetDest({}, alex));
      C.dark = dark;
      await t.binding.setSurfaceSize(const Size(390, 5200));
      await t.pumpWidget(MaterialApp(
        theme: buildTheme(),
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar')],
        localizationsDelegates: const [GlobalMaterialLocalizations.delegate, GlobalWidgetsLocalizations.delegate],
        home: const SafarScreen(),
      ));
      for (var i = 0; i < 8; i++) {
        await t.pump(const Duration(milliseconds: 250));
      }
      final e = t.takeException();
      expect(e == null || '$e'.contains('is not supported by all of its localization'), isTrue, reason: '$e');
      final km = safarKm(30.0444, 31.2357, alex.lat, alex.lng);
      expect(find.text('الإسكندرية'), findsOneWidget);
      expect(find.text('نحو ${toAr(km)} كم بخط مستقيم'), findsOneWidget);
      expect(find.textContaining('تبلغ مسافة القصر'), findsOneWidget);
      expect(find.textContaining('القبلة هناك: '), findsOneWidget);
      expect(find.text('تُقصر'), findsNWidgets(3));
      expect(find.text('لا تُقصر'), findsNWidgets(2));
      expect(find.text('٠ من ٥'), findsOneWidget);
      await t.tap(find.textContaining('استخارة الله تعالى في السفر'));
      await t.pump(const Duration(milliseconds: 300));
      expect(find.text('١ من ٥'), findsOneWidget);
      expect(safarDone(await Store.get<Map>('safar', const {})), [0]);
      await t.tap(find.text('ابدأ من جديد لسفر آخر'));
      await t.pump(const Duration(milliseconds: 300));
      expect(find.text('٠ من ٥'), findsOneWidget);
      // Changing the destination opens the search.
      await t.tap(find.text('غيّر الوجهة'));
      await t.pump();
      expect(find.text('ابحث'), findsOneWidget);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
      C.dark = false;
    });
  }
}
