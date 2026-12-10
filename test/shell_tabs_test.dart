import 'dart:io';
import 'package:flutter_localizations/flutter_localizations.dart' hide GlobalMaterialLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sadaqa_flutter/data/repo.dart';
import 'package:sadaqa_flutter/main.dart';
import 'package:sadaqa_flutter/screens/home.dart';
import 'package:sadaqa_flutter/screens/more.dart';
import 'package:sadaqa_flutter/screens/quran.dart';
import 'package:sadaqa_flutter/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// v1.57: until v1.56 the tab fade was keyed by the tab, so every tap on the dock rebuilt all five
/// tabs from scratch (each reloading its data), which made switching tabs lag.
void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    for (final f in Directory('assets/data').listSync().whereType<File>().where((f) => f.path.endsWith('.json'))) {
      await Repo.load(f.uri.pathSegments.last.replaceAll('.json', ''));
    }
  });

  Future<void> settle(WidgetTester t) async {
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 250));
    }
  }

  // The dock is built after the page, so its label is the last match.
  Finder dock(String label) => find.text(label).last;

  testWidgets('a tab is built when first opened and kept, state and all, when switching', (t) async {
    SharedPreferences.setMockInitialValues({});
    C.dark = false;
    await t.binding.setSurfaceSize(const Size(390, 844));
    await t.pumpWidget(MaterialApp(
      theme: buildTheme(),
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar')],
      localizationsDelegates: const [GlobalMaterialLocalizations.delegate, GlobalWidgetsLocalizations.delegate],
      home: const Shell(),
    ));
    await settle(t);
    while (t.takeException() != null) {}

    // Only the home tab is built at start.
    expect(find.byType(QuranScreen, skipOffstage: false), findsNothing);
    expect(find.byType(MoreScreen, skipOffstage: false), findsNothing);
    final home = t.state(find.byType(HomeScreen));

    await t.tap(dock('القرآن'));
    await settle(t);
    expect(find.byType(QuranScreen), findsOneWidget);
    final quran = t.state(find.byType(QuranScreen));

    await t.tap(dock('المزيد'));
    await settle(t);
    await t.tap(dock('الرئيسية'));
    await settle(t);
    await t.tap(dock('القرآن'));
    await settle(t);
    while (t.takeException() != null) {}

    // The same State objects: nothing was rebuilt from scratch.
    expect(identical(t.state(find.byType(HomeScreen, skipOffstage: false)), home), isTrue);
    expect(identical(t.state(find.byType(QuranScreen)), quran), isTrue);

    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(minutes: 20));
    while (t.takeException() != null) {}
  });
}
