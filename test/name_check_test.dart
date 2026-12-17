import 'dart:convert';

import 'package:flutter_localizations/flutter_localizations.dart' hide GlobalMaterialLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sadaqa_flutter/data/repo.dart';
import 'package:sadaqa_flutter/screens/deceased.dart';
import 'package:sadaqa_flutter/services/api.dart';
import 'package:sadaqa_flutter/services/store.dart';
import 'package:sadaqa_flutter/theme.dart';
import 'package:sadaqa_flutter/util/names.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// v1.60.0: a name already in «ادع للجميع», or already waiting from this phone, can't be added again.
Widget _app(Widget home) => MaterialApp(
  theme: buildTheme(),
  locale: const Locale('ar'),
  supportedLocales: const [Locale('ar')],
  localizationsDelegates: const [GlobalMaterialLocalizations.delegate, GlobalWidgetsLocalizations.delegate],
  home: home,
);

/// Pumps for two seconds; any error other than the test app's missing Cupertino Arabic fails the test.
Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 8; i++) {
    await t.pump(const Duration(milliseconds: 250));
  }
  for (Object? e = t.takeException(); e != null; e = t.takeException()) {
    if (!'$e'.contains('is not supported by all of its localization')) fail('$e');
  }
}

/// A fake server: [match] answers the name check; every request is written to [log].
MockClient _server(String? Function(String name) match, List<String> log) => MockClient((r) async {
  log.add('${r.method} ${r.url.path}${r.method == 'POST' ? ' ${r.body}' : ''}');
  final json = switch (r.url.path) {
    '/api/deceased/check' => {'match': match(r.url.queryParameters['name']!), 'id': 5},
    '/api/deceased' when r.method == 'POST' => {'id': 9, 'status': 'pending'},
    '/api/deceased/status' => {'items': []},
    '/api/deceased' => {'items': [], 'total': 0},
    _ => <String, dynamic>{},
  };
  return http.Response(jsonEncode(json), 200, headers: {'content-type': 'application/json; charset=utf-8'});
});

Future<void> _openAdd(WidgetTester t, String name) async {
  await t.pumpWidget(_app(const DeceasedScreen()));
  await _settle(t);
  await t.tap(find.text('+ إضافة اسم للدعاء له'));
  await _settle(t);
  await t.enterText(find.descendant(of: find.byType(AlertDialog), matching: find.byType(TextField)), name);
  await t.tap(find.text('إضافة'));
  await _settle(t);
}

/// The death date (v1.61): opens the picker and keeps the day it opens on, today.
Future<void> _pickDate(WidgetTester t) async {
  await t.tap(find.text('اختر تاريخ الوفاة').first);
  await _settle(t);
  await t.tap(find.descendant(of: find.byType(DatePickerDialog), matching: find.byType(TextButton)).last);
  await _settle(t);
}

String _today() {
  final now = DateTime.now();
  return '${now.year}-${'${now.month}'.padLeft(2, '0')}-${'${now.day}'.padLeft(2, '0')}';
}

Future<void> _close(WidgetTester t) async {
  await t.pumpWidget(const SizedBox());
  await t.pump(const Duration(minutes: 5));
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await Repo.load('deceased');
  });

  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('already in «ادع للجميع»: refused, unless kept in «أحبابي» only', (t) async {
    final log = <String>[];
    await http.runWithClient(() async {
      await _openAdd(t, 'اسامه يوسف كامل');
      expect(find.text(nameAlreadyPublished), findsOneWidget);
      expect(find.byType(AlertDialog), findsOneWidget, reason: 'the window stays open');
      expect(log, contains('GET /api/deceased/check'));

      // Not published: it only goes to your own list, and nothing is sent.
      await t.tap(find.text('انشره ليدعو له المسلمون'));
      await _settle(t);
      expect(find.text(nameAlreadyPublished), findsNothing);
      await _pickDate(t);
      await t.tap(find.text('إضافة'));
      await _settle(t);
      expect(find.byType(AlertDialog), findsNothing);
      final saved = await Store.get<List>('deceased', []);
      expect(saved.single['name'], 'اسامه يوسف كامل');
      expect(saved.single['serverId'], isNull);
      expect(saved.single['date'], _today());
      expect(log.where((l) => l.startsWith('POST /api/deceased')), isEmpty);
      await _close(t);
    }, () => _server((name) => 'approved', log));
  });

  testWidgets('waiting for review from this phone: refused', (t) async {
    await http.runWithClient(() async {
      await _openAdd(t, 'هدى ابراهيم سالم');
      expect(find.text(nameAlreadyPending), findsOneWidget);
      expect(find.byType(AlertDialog), findsOneWidget);
      await _close(t);
    }, () => _server((name) => 'pending', []));
  });

  // v1.62.6: the same rule as the server's nameParts (server/test/api.test.js has the same cases).
  test('a name has three parts: compounds, «بن», titles and a dua after it are not parts', () {
    for (final (n, parts) in const [
      ('محمد أحمد علي', 3), ('محمد عبد الله', 2), ('عبد الرحمن محمد علي', 3), ('محمد بن علي بن حسن', 3),
      ('المرحوم محمد أحمد', 2), ('المرحوم الحاج محمد أحمد علي', 3), ('نور الدين محمد علي', 3), ('محمد السيد علي', 3),
      ('أبي محمد', 1), ('أم كلثوم إبراهيم السيد', 3), ('محمد أحمد رحمه الله', 2), ('محمد أ. علي', 2),
      ('Ahmed Mohamed Ali', 3), ('Abdel-Rahman Ali', 2), ('عبدالله محمد أحمد', 3), ('فاطِمَة الزَّهراء محمد', 3),
    ]) {
      expect(nameParts(n), parts, reason: n);
    }
    expect(isFullName('محمد أحمد'), isFalse);
  });

  testWidgets('not in full: refused, saying how, without asking the server', (t) async {
    final log = <String>[];
    await http.runWithClient(() async {
      await _openAdd(t, 'محمد عبد الله');
      expect(find.text(nameNotFull), findsOneWidget);
      expect(find.byType(AlertDialog), findsOneWidget, reason: 'the window stays open');
      expect(log.where((l) => l.startsWith('GET /api/deceased/check') || l.startsWith('POST /api/deceased')), isEmpty);
      expect(await Store.get<List>('deceased', []), isEmpty);
      await _close(t);
    }, () => _server((name) => null, log));
  });

  testWidgets('already in your own list: refused without asking the server', (t) async {
    final log = <String>[];
    await http.runWithClient(() async {
      await Store.set('deceased', [
        {'id': '1', 'name': 'محمد علي حسن', 'gender': 'm', 'prayers': 0},
        {'id': '2', 'name': 'فاطمة حسن', 'gender': 'f', 'prayers': 0, 'serverId': 4, 'publicStatus': 'pending'},
      ]);
      await _openAdd(t, 'مُحمد  علي  حسن');
      expect(find.text('هذا الاسم موجود في «أحبابي» من قبل'), findsOneWidget);
      expect(log, isNot(contains('GET /api/deceased/check')));
      await _close(t);
    }, () => _server((name) => null, log));
  });

  testWidgets('a new name needs its death date, then it is added and sent with it', (t) async {
    final log = <String>[];
    await http.runWithClient(() async {
      await _openAdd(t, 'خديجة محمود سالم');
      // No date yet: the window stays, saying so, and nothing is added.
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(find.text('اختر تاريخ الوفاة'), findsNWidgets(2), reason: 'the field and its error');
      expect(await Store.get<List>('deceased', []), isEmpty);
      await _pickDate(t);
      await t.tap(find.text('إضافة'));
      await _settle(t);
      expect(find.byType(AlertDialog), findsNothing);
      expect(log, contains('GET /api/deceased/check'));
      expect(log.where((l) => l.startsWith('POST /api/deceased') && l.contains('"date":"${_today()}"')), hasLength(1));
      final saved = await Store.get<List>('deceased', []);
      expect(saved.single['serverId'], 9);
      expect(saved.single['date'], _today());
      expect(find.textContaining('تُوفّي في'), findsOneWidget, reason: 'the card says when');
      await _close(t);
    }, () => _server((name) => null, log));
  });
}
