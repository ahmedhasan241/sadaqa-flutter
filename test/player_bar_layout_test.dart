import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart' hide GlobalMaterialLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sadaqa_flutter/data/repo.dart';
import 'package:sadaqa_flutter/main.dart';
import 'package:sadaqa_flutter/screens/listen.dart';
import 'package:sadaqa_flutter/services/player.dart';
import 'package:sadaqa_flutter/services/store.dart';
import 'package:sadaqa_flutter/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// v1.60.1: with something playing, the tab dock still kept room for the iPhone's home bar, and the
/// player under it kept that room again, so a wide empty band sat between the dock and the player.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const ch = MethodChannel('com.ryanheise.just_audio.methods');
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(ch, (_) async => {});
  const kahf = Track(id: 'r7-18', title: 'الكهف', subtitle: 'القارئ', url: 'https://x/018.mp3', route: '/reciter?id=7');

  setUpAll(() async {
    for (final f in Directory('assets/data').listSync().whereType<File>().where((f) => f.path.endsWith('.json'))) {
      await Repo.load(f.uri.pathSegments.last.replaceAll('.json', ''));
    }
  });

  Future<void> settle(WidgetTester t) async {
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 250));
    }
  }

  /// The dock's card (rounded 28).
  Rect dockCard(WidgetTester t) => t.getRect(find.ancestor(of: find.text('المزيد').last, matching: find.byWidgetPredicate((w) => w is Container && w.decoration is BoxDecoration && (w.decoration as BoxDecoration).borderRadius == BorderRadius.circular(28))).first);

  /// The player's card (the bar's gradient box).
  Rect playerCard(WidgetTester t) => t.getRect(find.ancestor(of: find.text('الكهف'), matching: find.byWidgetPredicate((w) => w is Container && w.decoration is BoxDecoration && (w.decoration as BoxDecoration).gradient != null)).first);

  for (final dark in [false, true]) {
    testWidgets('${dark ? 'dark' : 'light'}: on an iPhone, the dock and the player sit close, and line up', (t) async {
      SharedPreferences.setMockInitialValues({});
      C.dark = dark;
      // An iPhone 15 (390 × 844 points) with a home bar: 34 points at the bottom, 47 at the top.
      final dpr = t.view.devicePixelRatio;
      t.view.physicalSize = Size(390 * dpr, 844 * dpr);
      t.view.padding = FakeViewPadding(top: 47 * dpr, bottom: 34 * dpr);
      t.view.viewPadding = FakeViewPadding(top: 47 * dpr, bottom: 34 * dpr);
      addTearDown(t.view.reset);
      await t.runAsync(Player.stop);
      await t.pumpWidget(MaterialApp(
        navigatorKey: navKey,
        theme: buildTheme(),
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar')],
        localizationsDelegates: const [GlobalMaterialLocalizations.delegate, GlobalWidgetsLocalizations.delegate],
        builder: (_, child) => AppFrame(child: child!),
        home: const Shell(),
      ));
      await settle(t);
      while (t.takeException() != null) {}

      // Nothing playing: the dock keeps clear of the home bar (10 + 34).
      expect(find.byType(MiniPlayer), findsOneWidget);
      expect(844 - dockCard(t).bottom, 44);

      // Playing: the player keeps clear of the home bar, and the dock sits just above it.
      await t.runAsync(() async {
        await Store.set('lastPlayed', {'track': kahf.toJson(), 'queue': [kahf.toJson()], 'pos': 0, 'at': 0});
        await Player.restore();
      });
      await settle(t);
      while (t.takeException() != null) {}
      final dock = dockCard(t), bar = playerCard(t);
      expect(bar.top - dock.bottom, 14, reason: 'it was 48: the home bar\'s room twice');
      expect(844 - bar.bottom, 44, reason: 'the same room under the player as under the dock alone');
      expect((bar.left, bar.right), (dock.left, dock.right), reason: 'the same width as the dock');

      await t.runAsync(Player.stop);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(minutes: 20));
      while (t.takeException() != null) {}
      C.dark = false;
    });
  }
}
