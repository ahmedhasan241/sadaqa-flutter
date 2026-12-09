import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sadaqa_flutter/routes.dart';
import 'package:sadaqa_flutter/services/muezzins.dart';
import 'package:sadaqa_flutter/util/platform.dart';

/// The iPhone build: what is hidden there, and what the App Store build needs from ios/.
void main() {
  test('iPhone: the muezzin screens are offered, and a muezzin becomes an alert sound under 30 s', () {
    expect(androidOnlyRoutes, isNot(contains('/adhan')));
    expect(androidOnlyRoutes, isNot(contains('/muezzins')));
    expect(routeFor('/adhan'), isNotNull);
    // Not downloaded (or the app's own): the bundled adhan.caf.
    expect(Muezzins.alertSound(Muezzins.bundledId), 'adhan.caf');
    expect(Muezzins.alertSound('ali-ahmed-mulla'), 'adhan.caf');
    final swift = File('ios/Runner/AppDelegate.swift').readAsStringSync();
    expect(swift, contains('FlutterMethodChannel(name: "sadaqa/adhan"'));
    expect(swift, contains('AdhanPlugin.register(with: registrar)'));
    for (final m in ['preview', 'stopPreview', 'makeSound']) {
      expect(swift, contains('case "$m":'), reason: m);
    }
    final adhan = File('lib/services/adhan.dart').readAsStringSync();
    final seconds = double.parse(RegExp(r"'seconds': ([\d.]+)").firstMatch(adhan)![1]!);
    expect(seconds, lessThan(30), reason: 'iOS plays its default sound for an alert sound of 30 s or more');
  });

  test('Android-only alert screens are real routes, hidden on iPhone only', () {
    for (final r in androidOnlyRoutes) {
      expect(routeFor(r), isNotNull, reason: r);
    }
    expect(androidAlerts, isTrue);
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    try {
      expect(androidAlerts, isFalse);
      expect(onIOS, isTrue);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  test('the notification sounds named in notify.dart are bundled in the iOS app', () {
    final notify = File('lib/services/notify.dart').readAsStringSync();
    final pbx = File('ios/Runner.xcodeproj/project.pbxproj').readAsStringSync();
    final named = RegExp(r"'(\w+)\.caf'").allMatches(notify).map((m) => m[1]!).toSet();
    expect(named, {'adhan', 'chime', 'salawat'});
    for (final n in named) {
      final f = File('ios/Runner/$n.caf');
      expect(f.existsSync(), isTrue, reason: n);
      // 22,050 Hz, 16-bit mono: iOS plays at most 30 s of a notification sound.
      expect(f.lengthSync(), lessThan(30 * 22050 * 2 + 4096), reason: '$n is longer than 30 s');
      expect(pbx, contains('$n.caf in Resources'), reason: n);
    }
  });

  test('Info.plist has a reason for every permission the plugins ask for', () {
    final plist = File('ios/Runner/Info.plist').readAsStringSync();
    for (final k in ['NSLocationWhenInUseUsageDescription', 'NSMicrophoneUsageDescription', 'NSPhotoLibraryAddUsageDescription', 'ITSAppUsesNonExemptEncryption', 'UIBackgroundModes']) {
      expect(plist, contains('<key>$k</key>'), reason: k);
    }
    expect(plist, contains('<string>غَرْس</string>'));
    final pbx = File('ios/Runner.xcodeproj/project.pbxproj').readAsStringSync();
    expect(pbx, contains('PRODUCT_BUNDLE_IDENTIFIER = com.sadaqa.ghars;'));
    expect(pbx, isNot(contains('TARGETED_DEVICE_FAMILY = "1,2"')));
  });
}
