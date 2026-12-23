import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sadaqa_flutter/data/repo.dart';
import 'package:sadaqa_flutter/main.dart';
import 'package:sadaqa_flutter/routes.dart';
import 'package:sadaqa_flutter/screens/quran_extra.dart';
import 'package:sadaqa_flutter/services/app_link.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// v1.66: ghars://ramadan (the link of the App Store's «ختمة رمضان» card) opens the app on the Ramadan page.
void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    for (final f in Directory('assets/data').listSync().whereType<File>().where((f) => f.path.endsWith('.json'))) {
      await Repo.load(f.uri.pathSegments.last.replaceAll('.json', ''));
    }
  });

  test('a link names its screen as host or as path', () {
    expect(linkRoute(Uri.parse('ghars://khatma')), '/khatma');
    expect(linkRoute(Uri.parse('ghars://khatma/')), '/khatma');
    expect(linkRoute(Uri.parse('ghars:///khatma?from=event')), '/khatma');
    expect(linkRoute(Uri.parse('GHARS://Khatma')), '/khatma', reason: 'scheme and host are not case-sensitive');
  });

  test('only the listed screens open from a link, and all of them exist', () {
    for (final l in ['ghars://', 'ghars://alarm?k=fajr', 'ghars://settings', 'ghars://khatma/x', 'https://ghars.makkah.tech/khatma', 'other://khatma']) {
      expect(linkRoute(Uri.parse(l)), isNull, reason: l);
    }
    for (final r in linkScreens) {
      expect(routeFor(r), isNotNull, reason: r);
    }
  });

  test('Android: a tapped alert keeps its route, a link becomes its screen', () {
    expect(routeOrLink(null), isNull);
    expect(routeOrLink('/azkar/prayer'), '/azkar/prayer');
    expect(routeOrLink('/alarm?k=fajr&t=05:10'), '/alarm?k=fajr&t=05:10');
    expect(routeOrLink('ghars://ramadan'), '/ramadan');
    expect(routeOrLink('ghars://settings'), isNull);
  });

  test('both phones know the link', () {
    expect(File('ios/Runner/Info.plist').readAsStringSync(), matches(RegExp(r'CFBundleURLSchemes</key>\s*<array>\s*<string>ghars</string>')));
    expect(File('android/app/src/main/AndroidManifest.xml').readAsStringSync(), contains('<data android:scheme="ghars"/>'));
  });

  testWidgets('iPhone: the pushed link opens the khatma over the app, an unknown one just opens the app', (t) async {
    SharedPreferences.setMockInitialValues({});
    await t.binding.setSurfaceSize(const Size(390, 844));
    Future<void> settle() async {
      for (var i = 0; i < 8; i++) {
        await t.pump(const Duration(milliseconds: 250));
      }
      while (t.takeException() != null) {}
    }

    // What the iPhone side sends (FlutterEngine.mm, sendDeepLinkToFramework).
    Future<bool?> push(String link) async {
      const codec = JSONMethodCodec();
      bool? handled;
      await t.binding.defaultBinaryMessenger.handlePlatformMessage(
        'flutter/navigation',
        codec.encodeMethodCall(MethodCall('pushRouteInformation', {'location': link})),
        (reply) => handled = codec.decodeEnvelope(reply!) as bool,
      );
      await settle();
      return handled;
    }

    await t.pumpWidget(const SadaqaApp());
    await settle();
    expect(find.byType(KhatmaScreen), findsNothing);

    expect(await push('ghars://settings'), isTrue, reason: 'handled: nothing is logged as a failed link');
    expect(navKey.currentState!.canPop(), isFalse);

    expect(await push('ghars://khatma'), isTrue);
    expect(find.byType(KhatmaScreen), findsOneWidget);
    navKey.currentState!.pop();
    await settle();
    expect(find.byType(KhatmaScreen), findsNothing);
    expect(find.byType(Shell), findsOneWidget, reason: 'back leads to the app');

    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(minutes: 20));
    while (t.takeException() != null) {}
  });
}
