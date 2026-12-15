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
  log.add('${r.method} ${r.url.path}');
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
      await _openAdd(t, 'اسامه يوسف');
      expect(find.text(nameAlreadyPublished), findsOneWidget);
      expect(find.byType(AlertDialog), findsOneWidget, reason: 'the window stays open');
      expect(log, contains('GET /api/deceased/check'));

      // Not published: it only goes to your own list, and nothing is sent.
      await t.tap(find.text('انشره ليدعو له المسلمون'));
      await _settle(t);
      expect(find.text(nameAlreadyPublished), findsNothing);
      await t.tap(find.text('إضافة'));
      await _settle(t);
      expect(find.byType(AlertDialog), findsNothing);
      final saved = await Store.get<List>('deceased', []);
      expect(saved.single['name'], 'اسامه يوسف');
      expect(saved.single['serverId'], isNull);
      expect(log, isNot(contains('POST /api/deceased')));
      await _close(t);
    }, () => _server((name) => 'approved', log));
  });

  testWidgets('waiting for review from this phone: refused', (t) async {
    await http.runWithClient(() async {
      await _openAdd(t, 'هدى ابراهيم');
      expect(find.text(nameAlreadyPending), findsOneWidget);
      expect(find.byType(AlertDialog), findsOneWidget);
      await _close(t);
    }, () => _server((name) => 'pending', []));
  });

  testWidgets('already in your own list: refused without asking the server', (t) async {
    final log = <String>[];
    await http.runWithClient(() async {
      await Store.set('deceased', [
        {'id': '1', 'name': 'محمد علي', 'gender': 'm', 'prayers': 0},
        {'id': '2', 'name': 'فاطمة حسن', 'gender': 'f', 'prayers': 0, 'serverId': 4, 'publicStatus': 'pending'},
      ]);
      await _openAdd(t, 'مُحمد  علي');
      expect(find.text('هذا الاسم موجود في «أحبابي» من قبل'), findsOneWidget);
      expect(log, isNot(contains('GET /api/deceased/check')));
      await _close(t);
    }, () => _server((name) => null, log));
  });

  testWidgets('a new name is added and sent', (t) async {
    final log = <String>[];
    await http.runWithClient(() async {
      await _openAdd(t, 'خديجة محمود');
      expect(find.byType(AlertDialog), findsNothing);
      expect(log, containsAll(['GET /api/deceased/check', 'POST /api/deceased']));
      final saved = await Store.get<List>('deceased', []);
      expect(saved.single['serverId'], 9);
      await _close(t);
    }, () => _server((name) => null, log));
  });
}
