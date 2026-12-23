import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sadaqa_flutter/screens/about.dart' show appVersion;
import 'package:sadaqa_flutter/services/app_update.dart';

void main() {
  // 1.65.0 went out saying 1.64.0: «الإصدار» in the app, the version on every error report, and on
  // the iPhone a «تحديث متاح» each day once 1.65.0 is on the App Store, since the store's is newer.
  test('the version the app says is the one it is built as', () {
    final pub = RegExp(r'^version:\s*([0-9.]+)', multiLine: true).firstMatch(File('pubspec.yaml').readAsStringSync())!.group(1);
    expect(appVersion, pub);
  });

  test('newer compares dotted versions', () {
    expect(AppUpdate.newer('1.63.0', '1.62.6'), isTrue);
    expect(AppUpdate.newer('1.62.10', '1.62.6'), isTrue);
    expect(AppUpdate.newer('2.0', '1.99.9'), isTrue);
    expect(AppUpdate.newer('1.63.0', '1.63.0'), isFalse);
    expect(AppUpdate.newer('1.62.6', '1.63.0'), isFalse);
  });
}
