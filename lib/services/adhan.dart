import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// The adhan, played to its end by the app itself: a foreground service on the alarm stream
/// (`AdhanService.kt`), armed by an alarm clock (`AdhanAlarm.kt`).
///
/// It used to be the prayer notification's sound, which Android plays and cuts by itself the moment
/// the user touches the phone, opens the notification shade or swipes the alert, and which went with
/// the alert whenever the reminders were re-planned. Now only «إيقاف الأذان» (or a phone call) stops it.
class Adhan {
  static const _ch = MethodChannel('sadaqa/adhan');

  /// The native side answers (Android, main isolate)?
  static Future<bool> available() async {
    if (defaultTargetPlatform != TargetPlatform.android) return false;
    try {
      await _ch.invokeMethod<bool>('playing');
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Hands the coming adhans to Android (only the next one holds an alarm); an empty list turns them off.
  static Future<bool> plan(List<({DateTime at, String title, String body})> items) async {
    if (defaultTargetPlatform != TargetPlatform.android) return false;
    try {
      await _ch.invokeMethod('plan', {
        'items': [for (final i in items) {'at': i.at.millisecondsSinceEpoch, 'title': i.title, 'body': i.body}],
      });
      return true;
    } catch (e) {
      debugPrint('adhan plan failed: $e');
      return false;
    }
  }

  /// One adhan at [at], outside the plan (the settings' «جرّب»).
  static Future<bool> test(DateTime at, String title, String body) async {
    try {
      return await _ch.invokeMethod<bool>('test', {'at': at.millisecondsSinceEpoch, 'title': title, 'body': body}) ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> stop() async {
    try {
      await _ch.invokeMethod('stop');
    } catch (_) {}
  }

  static Future<bool> playing() async {
    try {
      return await _ch.invokeMethod<bool>('playing') ?? false;
    } catch (_) {
      return false;
    }
  }
}
