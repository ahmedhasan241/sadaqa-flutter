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
  await Store.set('lastPage', 562); // al-Mulk, its title at the top of the page
  // «صلة الرحم» with a few sample relatives, so its picture shows what the page does.
  String ago(int days) => DateTime.now().subtract(Duration(days: days)).toIso8601String().substring(0, 10);
  await Store.set('kin', [
    {'id': 's1', 'name': 'أمي', 'rel': 'أم', 'every': 7, 'log': [ago(9), ago(1)]},
    {'id': 's2', 'name': 'جدتي', 'rel': 'جدة', 'every': 7, 'log': [ago(16), ago(9)]},
    {'id': 's3', 'name': 'خالتي فاطمة', 'rel': 'خالة', 'every': 14, 'log': [ago(17)]},
    {'id': 's4', 'name': 'أخي محمد', 'rel': 'أخ', 'every': 7, 'log': [ago(10), ago(3)]},
    {'id': 's5', 'name': 'عمي محمود', 'rel': 'عم', 'every': 30, 'log': [ago(12)]},
  ]);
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
