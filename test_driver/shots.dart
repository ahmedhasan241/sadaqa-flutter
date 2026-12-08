import 'package:flutter_driver/driver_extension.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sadaqa_flutter/main.dart';
import 'package:sadaqa_flutter/services/appearance.dart';
import 'package:sadaqa_flutter/services/notify.dart';
import 'package:sadaqa_flutter/services/player.dart';
import 'package:sadaqa_flutter/services/prayer.dart';
import 'package:sadaqa_flutter/services/store.dart';
import 'package:sadaqa_flutter/widgets/ui.dart' show loadRecentTiles;

/// The app as the App Store screenshots show it, driven by test_driver/shots_test.dart on an
/// iPhone simulator (.github/workflows/ios-screenshots.yml). It starts like main() but never asks
/// for the location or for notifications, whose system alerts would cover the pictures. Its
/// prayer times are Makkah's; the workflow puts the simulator on Makkah's clock too.
Future<void> main() async {
  // The driver sends a path; the app opens that screen (a tab or a page) and answers once it has
  // had time to load and settle.
  enableFlutterDriverExtension(handler: _open);
  await Notify.init();
  await Player.init();
  Player.wire();
  await Appearance.load();
  await Store.set('lastPage', 293); // the end of al-Isra and the start of al-Kahf: a full page with a surah title
  await Prayer.setCity(const City('مكة المكرمة', 'SA', 21.4225, 39.8262));
  await loadRecentTiles();
  runApp(const SadaqaApp());
}

Future<String> _open(String? route) async {
  navKey.currentState?.popUntil((r) => r.isFirst);
  await Future<void>.delayed(const Duration(milliseconds: 800));
  pendingRoute.value = route;
  await Future<void>.delayed(const Duration(seconds: 7));
  return 'ok';
}
