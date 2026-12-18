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

/// TUTORIAL=features: for every feature in FEATURES_FILE (promo/tools/features/features.json),
/// where it sits (a), the screen it opens (b) and the same screen scrolled down (c), plus where to
/// tap and the screen's words in `<id>.json`. Features already captured are skipped, so a stopped
/// run can carry on.
Future<void> _features(FlutterDriver driver, String adb, Directory out, List<Map<String, Object?>> list) async {
  Future<Map<String, double>> box(SerializableFinder f) async {
    final tl = await driver.getTopLeft(f);
    final br = await driver.getBottomRight(f);
    return {'x': tl.dx, 'y': tl.dy, 'w': br.dx - tl.dx, 'h': br.dy - tl.dy};
  }

  Future<void> shot(String name) async {
    await _adbShot(adb, '${out.path}/$name.png');
    stdout.writeln('saved $name');
  }

  Future<void> wait(int ms) => Future<void>.delayed(Duration(milliseconds: ms));
  // «المساجد القريبة» would otherwise stop on the system's location question.
  for (final perm in ['ACCESS_FINE_LOCATION', 'ACCESS_COARSE_LOCATION']) {
    await Process.run('adb', ['-s', adb, 'shell', 'pm', 'grant', 'com.sadaqa.ghars', 'android.permission.$perm']);
  }
  final screen = await box(find.byType('SadaqaApp'));
  final dpr = 1080 / screen['w']!;
  Future<void> adbTap(Map<String, double> b) => Process.run('adb', ['-s', adb, 'shell', 'input', 'tap', '${((b['x']! + b['w']! / 2) * dpr).round()}', '${((b['y']! + b['h']! / 2) * dpr).round()}']);
  Future<void> swipe() => Process.run('adb', ['-s', adb, 'shell', 'input', 'swipe', '540', '1750', '540', '850', '600']);

  // The folded sections of «المزيد» open once and stay open while the app runs.
  // Its button reads «عرض المزيد (٥٧)»: the number of tiles it hides.
  await driver.requestData('/more#2500');
  final hidden = <String, int>{};
  for (final f in list) {
    if (f['folded'] == true) hidden[f['section']! as String] = (hidden[f['section']] ?? 0) + 1;
  }
  String ar(int n) => '$n'.split('').map((d) => '٠١٢٣٤٥٦٧٨٩'[int.parse(d)]).join();
  for (final n in hidden.values) {
    final more = find.text('عرض المزيد (${ar(n)})');
    try {
      await driver.scrollIntoView(more, alignment: 0.5, timeout: const Duration(seconds: 20));
      await driver.tap(more, timeout: const Duration(seconds: 20));
      await wait(900);
    } catch (e) {
      stdout.writeln('could not unfold $n: $e');
    }
  }

  for (final f in list) {
    final id = f['id']! as String;
    if (File('${out.path}/$id.json').existsSync()) continue;
    final label = f['label']! as String;
    final kind = f['kind']! as String;
    final slow = f['slow'] == true;
    try {
      await driver.requestData('reset-recent');
      Map<String, double>? tap;
      if (kind == 'home') {
        await driver.requestData('/#2500');
        await shot('$id-a');
      } else if (kind == 'tab') {
        await driver.requestData('/#2000');
        // the home screen keeps where it was scrolled to: back to its top
        for (var i = 0; i < 3; i++) {
          await Process.run('adb', ['-s', adb, 'shell', 'input', 'swipe', '540', '700', '540', '1900', '250']);
        }
        await wait(1200);
        // The five tabs share the bar equally, from «الرئيسية» (right) to «المزيد» (left).
        final home = await box(find.text('الرئيسية'));
        final more = await box(find.text('المزيد'));
        final k = (f['tab']! as int) / 4;
        tap = {'x': home['x']! + (more['x']! - home['x']!) * k, 'y': home['y']!, 'w': home['w']!, 'h': home['h']!};
        await shot('$id-a');
        await adbTap(tap);
      } else {
        await driver.requestData('/more#1800');
        final target = kind == 'tile'
            ? find.ancestor(of: find.text(label), matching: find.byType('Tile'), firstMatchOnly: true)
            : find.text(label);
        await driver.scrollIntoView(target, alignment: 0.5, timeout: const Duration(seconds: 10));
        await wait(900);
        await shot('$id-a');
        tap = await box(target);
        await driver.tap(target, timeout: const Duration(seconds: 10));
      }
      await wait(kind == 'home' ? 200 : (f['wait'] as int? ?? (slow ? 7000 : 3800)));
      if (kind != 'home') await shot('$id-b');
      final texts = jsonDecode(await driver.requestData('texts'));
      await swipe();
      await wait(1600);
      await shot('$id-c');
      if (kind == 'home') {
        await swipe();
        await wait(1600);
        await shot('$id-b'); // home: a = top, c = once down, b = twice down
      }
      File('${out.path}/$id.json').writeAsStringSync(const JsonEncoder.withIndent(' ').convert({...f, 'screen': screen, 'tap': tap, 'texts': texts}));
    } catch (e) {
      stdout.writeln('FAILED $id $label: $e');
    }
  }
}

/// TUTORIAL=guide: the screens of an explainer video (GUIDE_FILE, e.g. promo/tools/guides/notifications.json).
/// Each step opens a screen, scrolls its page to the item to circle, saves the picture, and writes
/// where the item is to steps.json (logical pixels).
Future<void> _guide(FlutterDriver driver, String adb, Directory out, List<Map<String, Object?>> list) async {
  Future<Map<String, double>> box(SerializableFinder f) async {
    final tl = await driver.getTopLeft(f, timeout: const Duration(seconds: 15));
    final br = await driver.getBottomRight(f, timeout: const Duration(seconds: 15));
    return {'x': tl.dx, 'y': tl.dy, 'w': br.dx - tl.dx, 'h': br.dy - tl.dy};
  }

  Future<void> wait(int ms) => Future<void>.delayed(Duration(milliseconds: ms));
  await Process.run('adb', ['-s', adb, 'shell', 'pm', 'grant', 'com.sadaqa.ghars', 'android.permission.POST_NOTIFICATIONS']);
  final screen = await box(find.byType('SadaqaApp'));
  final steps = <Map<String, Object?>>[];
  for (final s in list) {
    final name = s['shot']! as String;
    final ring = s['ring'] as String?;
    try {
      if (s['open'] != null) await driver.requestData('${s['open']}#3500');
      if (ring != null && s['open'] != '/') {
        final target = find.text(ring);
        // The pages build their rows as they come into view: scroll until the row is there.
        try {
          final page = find.descendant(of: find.byType('AppPage'), matching: find.byType('Scrollable'), firstMatchOnly: true);
          await driver.scrollUntilVisible(page, target, dyScroll: -250, timeout: const Duration(seconds: 25));
        } catch (_) {}
        await driver.scrollIntoView(target, alignment: (s['align'] as num?)?.toDouble() ?? 0.45, timeout: const Duration(seconds: 15));
        await wait(1200);
      }
      await _adbShot(adb, '${out.path}/$name.png');
      steps.add({'shot': name, if (ring != null) 'ring': await box(find.text(ring))});
      stdout.writeln('saved $name');
    } catch (e) {
      stdout.writeln('FAILED $name $ring: $e');
    }
  }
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
    if (Platform.environment['TUTORIAL'] == 'features' && adb != null) {
      final list = (jsonDecode(File(Platform.environment['FEATURES_FILE']!).readAsStringSync()) as List).cast<Map<String, Object?>>();
      await driver.runUnsynchronized(() => _features(driver, adb, out, list));
      return;
    }
    if (Platform.environment['TUTORIAL'] == 'guide' && adb != null) {
      final list = ((jsonDecode(File(Platform.environment['GUIDE_FILE']!).readAsStringSync()) as Map)['steps'] as List).cast<Map<String, Object?>>();
      await driver.runUnsynchronized(() => _guide(driver, adb, out, list));
      return;
    }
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
