import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
// The plugin's own way of writing a notification down, so what Android stores stays what the plugin reads.
// ignore: implementation_imports
import 'package:flutter_local_notifications/src/platform_specifics/android/method_channel_mappers.dart';
// ignore: implementation_imports
import 'package:flutter_local_notifications/src/tz_datetime_mapper.dart';
import 'package:timezone/timezone.dart' as tz;

/// The reminders' plan handed to Android in one go and written there on a background thread (NotifPlan.kt).
///
/// One by one through the plugin, hundreds of alarms were taken down and set on the main thread, and slow
/// phones showed «التطبيق لا يستجيب» (Google Play's ANRs up to v1.66). Android with the app open only:
/// elsewhere [begin] is null and [cancel] false, and the plugin does it as before.
class PlanBatch {
  static const _ch = MethodChannel('sadaqa/plan');
  static bool get _android => defaultTargetPlatform == TargetPlatform.android;

  /// Sent in parts, so writing them never holds the screen for long.
  static const part = 40;
  final _items = <Map<String, Object?>>[];

  static Future<PlanBatch?> begin() async {
    if (!_android) return null;
    try {
      await _ch.invokeMethod<void>('begin');
      return PlanBatch();
    } catch (_) {
      return null;
    }
  }

  /// What the plugin's `zonedSchedule` sends for this notification.
  static Map<String, Object?> args(int id, tz.TZDateTime at, AndroidNotificationDetails d, AndroidScheduleMode mode, String? title, String? body, String payload) => {
        'id': id,
        'title': title,
        'body': body,
        'platformSpecifics': <String, Object?>{...d.toMap(), 'scheduleMode': mode.name},
        'payload': payload,
        ...at.toMap(),
      };

  Future<void> add(int id, tz.TZDateTime at, AndroidNotificationDetails d, AndroidScheduleMode mode, String? title, String? body, String payload) async {
    _items.add(args(id, at, d, mode, title, body, payload));
    if (_items.length >= part) await _send();
  }

  Future<void> _send() async {
    if (_items.isEmpty) return;
    final items = [..._items];
    _items.clear();
    await _ch.invokeMethod<void>('add', {'items': items});
  }

  /// Replaces everything planned with what was added. Returns how many are set.
  Future<int> commit() async {
    await _send();
    return await _ch.invokeMethod<int>('commit') ?? 0;
  }

  static Future<bool> cancel(List<int> ids) async {
    if (!_android) return false;
    try {
      await _ch.invokeMethod<void>('cancel', {'ids': ids});
      return true;
    } catch (_) {
      return false;
    }
  }

  /// The sounding alerts' plan (AdhanAlarm.kt), on the same thread. False where Android doesn't answer.
  static Future<bool> adhan(List<Map<String, dynamic>> events) async {
    if (!_android) return false;
    try {
      return await _ch.invokeMethod<bool>('adhan', {'items': events}) != null;
    } catch (e) {
      debugPrint('adhan plan failed: $e');
      return false;
    }
  }
}
