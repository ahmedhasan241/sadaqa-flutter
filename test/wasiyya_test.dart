import 'dart:convert';
import 'dart:io';
import 'package:flutter_localizations/flutter_localizations.dart' hide GlobalMaterialLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sadaqa_flutter/data/repo.dart';
import 'package:sadaqa_flutter/routes.dart';
import 'package:sadaqa_flutter/screens/duas.dart' show searchPlaces;
import 'package:sadaqa_flutter/screens/wasiyya.dart';
import 'package:sadaqa_flutter/services/store.dart';
import 'package:sadaqa_flutter/theme.dart';
import 'package:sadaqa_flutter/widgets/feature_glyph.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// v1.62.3 «وصيتي وحقوقي».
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

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 8; i++) {
    await t.pump(const Duration(milliseconds: 250));
  }
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await Repo.load('wasiyya');
  });

  group('the lists', () {
    Map s = {};
    setUp(() {
      s = wasiyyaAdd({}, kind: 'owe', who: ' أحمد ', what: '٥٠٠ جنيه', day: '2026-12-01', id: 'a');
      s = wasiyyaAdd(s, kind: 'owed', who: 'سعيد', what: 'كتاب', day: '2026-12-02', id: 'b');
      s = wasiyyaAdd(s, kind: 'owed', who: 'خالد', what: '٢٠٠ جنيه', day: '2026-12-03', id: 'c');
      s = wasiyyaAdd(s, kind: 'trust', who: 'أم محمد', what: 'سلسلة ذهب', day: '2026-12-04', id: 'd');
    });

    test('an entry is trimmed and starts open', () {
      expect(wasiyyaOpen(s, 'owe').single, {'id': 'a', 'kind': 'owe', 'who': 'أحمد', 'what': '٥٠٠ جنيه', 'at': '2026-12-01', 'done': false, 'forgiven': false});
      expect(wasiyyaOpen(s, 'owed').map((x) => x['id']), ['b', 'c']);
      expect(wasiyyaClosed(s, 'owed'), isEmpty);
    });

    test('paid, received, returned or forgiven closes it; undo opens it again', () {
      var t = wasiyyaMark(s, 'a', done: true);
      expect(wasiyyaOpen(t, 'owe'), isEmpty);
      expect(wasiyyaClosed(t, 'owe').single['done'], isTrue);
      t = wasiyyaMark(t, 'c', forgiven: true);
      expect(wasiyyaOpen(t, 'owed').map((x) => x['id']), ['b']);
      expect(wasiyyaClosed(t, 'owed').single['forgiven'], isTrue);
      // Marking one field leaves the other as it was.
      expect(wasiyyaClosed(t, 'owed').single['done'], isFalse);
      t = wasiyyaMark(t, 'c', done: false, forgiven: false);
      expect(wasiyyaOpen(t, 'owed').map((x) => x['id']), ['b', 'c']);
      expect(wasiyyaItems(wasiyyaRemove(t, 'd')).map((x) => x['id']), ['a', 'b', 'c']);
      // The original is untouched.
      expect(wasiyyaOpen(s, 'owe'), hasLength(1));
    });

    test('the text to share has only what is still open, by part', () {
      var t = wasiyyaSetWill(s, '  أوصي أهلي بتقوى الله.  ', '2026-12-17');
      t = wasiyyaMark(t, 'c', forgiven: true);
      expect(
        wasiyyaText(t),
        'وصيتي وحقوقي\n'
        'آخر تعديل للوصية: ١٧ ديسمبر ٢٠٢٦\n'
        '\n'
        'الوصية:\nأوصي أهلي بتقوى الله.\n'
        '\n'
        'ديون عليّ لم تُسدَّد:\n• أحمد: ٥٠٠ جنيه\n'
        '\n'
        'ديون لي عند الناس:\n• سعيد: كتاب\n'
        '\n'
        'أمانات عندي لأصحابها:\n• سلسلة ذهب، لـأم محمد\n'
        '\n'
        '— كُتبت في تطبيق «غَرْس»',
      );
      expect(wasiyyaText({}), '');
      expect(wasiyyaText(wasiyyaMark(wasiyyaAdd({}, kind: 'owe', who: 'x', what: 'y', day: '2026-12-01', id: 'z'), 'z', done: true)), '');
    });
  });

  group('the words', () {
    final data = jsonDecode(File('assets/data/wasiyya.json').readAsStringSync()) as Map;
    final learn = jsonDecode(File('assets/data/learn.json').readAsStringSync());
    final quotes = <String, String>{};
    final articles = <String>{};
    void walk(Object? o) {
      if (o is List) o.forEach(walk);
      if (o is Map) {
        if (o['t'] == 'quote') quotes['${o['text']}'] = '${o['source']}';
        if (o['blocks'] != null) articles.add('${o['id']}');
        o.values.forEach(walk);
      }
    }

    walk(learn);

    test('every hadith and verse is the reference articles\' own, with the same source', () {
      final all = [for (final l in (data['QUOTES'] as Map).values) ...(l as List).cast<Map>()];
      expect(all, hasLength(7));
      for (final q in all) {
        expect(quotes[q['text']], q['src'], reason: '${q['text']}');
      }
    });

    test('the linked articles exist', () {
      for (final id in (data['ARTICLES'] as Map).values) {
        expect(articles, contains(id));
      }
    });

    test('the app and the website carry the same file', () {
      expect(File('../sadaqa/src/data/wasiyya.json').readAsStringSync(), File('assets/data/wasiyya.json').readAsStringSync());
    });

    test('it is in «المزيد», in search, and has its shape', () {
      expect(routeFor('/wasiyya'), isA<WasiyyaScreen>());
      expect(searchPlaces.any((p) => p.$4 == '/wasiyya' && p.$2.contains('ديون')), isTrue);
      expect(glyphFor(label: 'وصيتي وحقوقي'), 'inkwell');
    });
  });

  for (final dark in [false, true]) {
    testWidgets('${dark ? 'dark' : 'light'}: write the will, add a debt and settle it, forgive one owed', (t) async {
      SharedPreferences.setMockInitialValues({});
      C.dark = dark;
      await t.binding.setSurfaceSize(const Size(390, 2400));
      await t.pumpWidget(_app(const WasiyyaScreen()));
      await _settle(t);
      expect(find.text('محفوظة'), findsOneWidget);
      // The will: a prompt adds its line, then save.
      await t.tap(find.text('من يتولّى سداد ديونك وتنفيذ وصيتك'));
      await t.pump();
      expect(find.text('احفظ الوصية'), findsOneWidget);
      await t.tap(find.text('احفظ الوصية'));
      await _settle(t);
      expect(((await Store.get<Map>('wasiyya', const {}))['will']), 'من يتولّى سداد ديونك وتنفيذ وصيتك:');
      expect(find.textContaining('آخر تعديل:'), findsOneWidget);
      // A debt you owe, then paid.
      await t.tap(find.text('ديون عليّ'));
      await _settle(t);
      expect(find.text('لم تسجّل دينًا عليك.'), findsOneWidget);
      await t.enterText(find.byType(TextField).at(0), 'أحمد');
      await t.enterText(find.byType(TextField).at(1), '٥٠٠ جنيه');
      await t.tap(find.text('أضف').last);
      await _settle(t);
      expect(find.text('أحمد'), findsOneWidget);
      await t.tap(find.text('سدّدته'));
      await _settle(t);
      expect(find.text('ما تمّ'), findsOneWidget);
      expect(find.text('سُدِّد'), findsOneWidget);
      // A debt owed to you, forgiven.
      await t.tap(find.text('ديون لي'));
      await _settle(t);
      await t.enterText(find.byType(TextField).at(0), 'سعيد');
      await t.enterText(find.byType(TextField).at(1), 'كتاب');
      await t.tap(find.text('أضف').last);
      await _settle(t);
      await t.tap(find.text('سامحته'));
      await _settle(t);
      expect(find.text('سامحتَ فيه'), findsOneWidget);
      final saved = await Store.get<Map>('wasiyya', const {});
      expect(wasiyyaClosed(saved, 'owe').single['who'], 'أحمد');
      expect(wasiyyaClosed(saved, 'owed').single['forgiven'], isTrue);
      // The verse of the owed list is shown in Quran brackets with its reference.
      expect(find.text('البقرة: ٢٨٠'), findsOneWidget);
      expect(_errors(t), isEmpty);
      await t.pumpWidget(const SizedBox());
      C.dark = false;
    });
  }
}
