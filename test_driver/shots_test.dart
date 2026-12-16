import 'dart:convert';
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

/// TUTORIAL=prayer-off: the steps of the «turn off prayer alerts» video, on Android. Each step
/// is saved as a picture, and where to tap is written to steps.json (logical pixels).
Future<void> _prayerOff(FlutterDriver driver, Future<void> Function(String) shot, Directory out) async {
  final steps = <Map<String, Object?>>[];
  Future<Map<String, double>> box(SerializableFinder f) async {
    final tl = await driver.getTopLeft(f);
    final br = await driver.getBottomRight(f);
    return {'x': tl.dx, 'y': tl.dy, 'w': br.dx - tl.dx, 'h': br.dy - tl.dy};
  }

  final screen = await box(find.byType('SadaqaApp'));
  await driver.requestData('/');
  await shot('t1-home');
  steps.add({'shot': 't1-home', 'tap': await box(find.text('المزيد'))});

  await driver.requestData('/more');
  final settingsRow = find.text('الإعدادات والتنبيهات');
  await driver.scrollIntoView(settingsRow, alignment: 0.4);
  await Future<void>.delayed(const Duration(seconds: 1));
  await shot('t2-more');
  steps.add({'shot': 't2-more', 'tap': await box(settingsRow)});

  await driver.tap(settingsRow);
  await Future<void>.delayed(const Duration(seconds: 3));
  await shot('t3-settings');
  final label = find.text('تنبيه عند دخول وقت كل صلاة');
  // The page builds its rows as they come into view: scroll the page itself until the row is there.
  final page = find.descendant(of: find.byType('AppPage'), matching: find.byType('ListView'), firstMatchOnly: true);
  await driver.scrollUntilVisible(page, label, dyScroll: -300, timeout: const Duration(seconds: 30));
  await driver.scrollIntoView(label, alignment: 0.35);
  await Future<void>.delayed(const Duration(seconds: 1));
  final sw = find.descendant(of: find.ancestor(of: label, matching: find.byType('SwitchRow')), matching: find.byType('Switch'));
  await shot('t4-switch-on');
  steps.add({'shot': 't4-switch-on', 'tap': await box(sw), 'row': await box(find.ancestor(of: label, matching: find.byType('SwitchRow')))});

  await driver.tap(sw);
  await Future<void>.delayed(const Duration(seconds: 2));
  await shot('t5-switch-off');
  steps.add({'shot': 't5-switch-off', 'tap': await box(sw), 'row': await box(find.ancestor(of: label, matching: find.byType('SwitchRow')))});
  // The alarms before each prayer (Android, on by default) sit just above: open them and turn them off.
  final alarmsCard = find.text('منبهات قبل الصلاة');
  steps.add({'shot': 't5-switch-off', 'next': await box(alarmsCard)});
  await driver.tap(alarmsCard);
  await Future<void>.delayed(const Duration(seconds: 3));
  final alarmsLabel = find.text('تشغيل المنبهات');
  final alarmsSwitch = find.descendant(of: find.ancestor(of: alarmsLabel, matching: find.byType('Row'), firstMatchOnly: true), matching: find.byType('Switch'));
  await shot('t6-alarms-on');
  steps.add({'shot': 't6-alarms-on', 'tap': await box(alarmsSwitch), 'row': await box(find.ancestor(of: alarmsLabel, matching: find.byType('Row'), firstMatchOnly: true))});
  await driver.tap(alarmsSwitch);
  await Future<void>.delayed(const Duration(seconds: 2));
  await shot('t7-alarms-off');
  steps.add({'shot': 't7-alarms-off', 'tap': await box(alarmsSwitch)});
  File('${out.path}/steps.json').writeAsStringSync(const JsonEncoder.withIndent('  ').convert({'screen': screen, 'steps': steps}));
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
    if (Platform.environment['TUTORIAL'] == 'prayer-off' && adb != null) {
      // The home screen keeps animating, so the steps never wait for the app to be idle.
      await driver.runUnsynchronized(() => _prayerOff(driver, (name) async {
        await _adbShot(adb, '${out.path}/$name.png');
        stdout.writeln('saved $name');
      }, out));
      return;
    }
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
