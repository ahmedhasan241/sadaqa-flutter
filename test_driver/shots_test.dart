import 'dart:io';
import 'package:flutter_driver/flutter_driver.dart';

/// The App Store screenshots: opens each screen in test_driver/shots.dart on the booted iPhone
/// simulator and saves what the simulator shows, status bar included, at the phone's own size
/// (1320×2868 on a 6.9-inch iPhone). Run by .github/workflows/ios-screenshots.yml with
/// `flutter drive --target=test_driver/shots.dart --driver=test_driver/shots_test.dart -d UDID`.
const shots = [
  ('01-home', '/'),
  ('02-mushaf', '/mushaf'),
  ('03-quran', '/quran'),
  ('04-listen', '/listen'),
  ('05-prayer-times', '/prayer-times'),
  ('06-azkar-morning', '/azkar/morning'),
  ('07-hadith', '/hadith'),
  ('08-deceased', '/deceased'),
  ('09-kids', '/kids'),
  ('10-tasbih', '/tasbih'),
  ('11-kin', '/kin'),
  ('12-calm', '/calm'),
];

/// On Android (the Google Play pictures) set ADB_SERIAL to the emulator's serial, e.g.
/// `ADB_SERIAL=emulator-5554 flutter drive ... -d emulator-5554`; the shots are taken with adb.
Future<void> _adbShot(String serial, String file) async {
  final r = await Process.run('adb', ['-s', serial, 'exec-out', 'screencap', '-p'], stdoutEncoding: null);
  if (r.exitCode != 0) throw Exception('screencap failed: ${r.stderr}');
  File(file).writeAsBytesSync(r.stdout as List<int>);
}

Future<void> main() async {
  final adb = Platform.environment['ADB_SERIAL'];
  final udid = Platform.environment['SIM_UDID'] ?? 'booted';
  final out = Directory(Platform.environment['SHOTS_DIR'] ?? 'screenshots')..createSync(recursive: true);
  final driver = await FlutterDriver.connect();
  try {
    await driver.waitUntilFirstFrameRasterized();
    // The welcome animation plays for about 2.3 s.
    await Future<void>.delayed(const Duration(seconds: 6));
    // SHOTS="name=/route,name=/route" takes other screens, e.g. for the promo video.
    final only = Platform.environment['SHOTS'];
    final list = only == null
        ? shots
        : [for (final s in only.split(',')) (s.split('=').first, s.split('=').last)];
    for (final (name, route) in list) {
      await driver.requestData(route);
      if (adb != null) {
        await _adbShot(adb, '${out.path}/$name.png');
        stdout.writeln('saved $name ($route)');
        continue;
      }
      final r = await Process.run('xcrun', ['simctl', 'io', udid, 'screenshot', '--type=png', '${out.path}/$name.png']);
      if (r.exitCode != 0) throw Exception('screenshot $name failed: ${r.stderr}');
      stdout.writeln('saved $name ($route)');
    }
  } finally {
    await driver.close();
  }
}
