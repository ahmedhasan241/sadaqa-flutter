import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'plan_batch.dart';

/// The adhan and every alert with a sound of its own (the alarm and the reminder before the prayer,
/// the iqama, the person's own alerts), played to the end by the app itself: a foreground service on
/// the alarm stream (`AdhanService.kt`), armed by an alarm clock (`AdhanAlarm.kt`).
///
/// They used to be notification sounds, which Android plays and cuts by itself the moment the user
/// touches the phone, opens the notification shade or swipes the alert, and which went with the alert
/// whenever the reminders were re-planned. Now only «إيقاف» (or turning the phone over, if chosen, or a
/// phone call) stops them. Each event is a map; see `AdhanService.kt` for its fields.
///
/// On iPhone the same channel (ios/Runner/AppDelegate.swift) only plays «استمع» and the rest of an adhan
/// whose alert was tapped, and turns a downloaded adhan into an alert sound ([makeSound]).
class Adhan {
  static const _ch = MethodChannel('sadaqa/adhan');

  /// «استمع» in the settings: 'loading' | 'playing' | 'ended' | 'error' | null (stopped).
  static final ValueNotifier<String?> previewState = ValueNotifier(null);

  /// The sound being previewed (so only its button shows «إيقاف»).
  static final ValueNotifier<String?> previewing = ValueNotifier(null);

  static bool _listening = false;

  /// Answers from the native side: the screen a ringing alert wants opened, the preview's state.
  static void listen(void Function(String route) onRoute) {
    if (_listening || !_shares) return;
    _listening = true;
    _ch.setMethodCallHandler((call) async {
      if (call.method == 'route' && call.arguments is String) onRoute(call.arguments as String);
      if (call.method == 'preview') {
        final s = call.arguments as String?;
        previewState.value = s == 'ended' || s == 'error' ? null : s;
        if (s == 'ended' || s == 'error') previewing.value = null;
        if (s == 'error') previewError.value++;
      }
      return null;
    });
  }

  /// Bumped when a preview couldn't play (no internet for an online sound, a broken file).
  static final ValueNotifier<int> previewError = ValueNotifier(0);

  static Future<T?> _call<T>(String m, [Map<String, dynamic>? a]) async {
    if (defaultTargetPlatform != TargetPlatform.android) return null;
    try {
      return await _ch.invokeMethod<T>(m, a);
    } catch (e) {
      debugPrint('adhan $m failed: $e');
      return null;
    }
  }

  static bool get _shares => defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS;

  /// What iPhone answers too: «استمع» and [makeSound].
  static Future<T?> _shared<T>(String m, [Map<String, dynamic>? a]) async {
    if (!_shares) return null;
    try {
      return await _ch.invokeMethod<T>(m, a);
    } catch (e) {
      debugPrint('adhan $m failed: $e');
      return null;
    }
  }

  /// iPhone: the first half-minute of the recording at [src] made into an alert sound at [dst]
  /// (Library/Sounds/NAME.caf: besides the app itself, the only place iOS takes an app's alert sounds from).
  static Future<bool> makeSound(String src, String dst) async => await _shared<bool>('makeSound', {'src': src, 'dst': dst, 'seconds': 29.0}) ?? false;

  /// iPhone: a copy of the app's own [name].caf (salawat | chime) at [gain] of its loudness, for the
  /// volume chosen for the salawat and the reminders (iPhone plays a notification's sound as the file is).
  static Future<bool> makeLevel(String name, String dst, double gain) async =>
      await _shared<bool>('makeSound', {'src': 'bundle:$name', 'dst': dst, 'seconds': 29.0, 'gain': gain, 'fade': 0.05}) ?? false;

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

  /// Hands the coming events to Android (only the next one holds an alarm); an empty list turns them off.
  static Future<bool> plan(List<Map<String, dynamic>> events) async => await PlanBatch.adhan(events);

  /// One event at [at], outside the plan («جرّب»).
  static Future<bool> test(DateTime at, Map<String, dynamic> event) async => await _call<bool>('test', {'at': at.millisecondsSinceEpoch, 'event': event}) ?? false;

  /// Stops what is ringing; [how] is written in «سجل التنبيهات» ('stop', or 'mission' after a wake-up task).
  static Future<void> stop({String how = 'stop'}) => _call('stop', {'how': how});

  /// «سجل التنبيهات»: when each alert rang against its planned minute, and how it ended (oldest first).
  static Future<List<Map<String, dynamic>>> log() async {
    final s = await _call<String>('log');
    if (s == null) return const [];
    try {
      return [for (final x in jsonDecode(s) as List) Map<String, dynamic>.from(x as Map)];
    } catch (_) {
      return const [];
    }
  }

  static Future<void> clearLog() => _call('clearLog');

  /// What is ringing now (its event), or null.
  static Future<Map<String, dynamic>?> current() async {
    final s = await _call<String>('current');
    if (s == null) return null;
    try {
      return Map<String, dynamic>.from(jsonDecode(s) as Map);
    } catch (_) {
      return null;
    }
  }

  /// «غفوة» for what is ringing; false when nothing was.
  static Future<bool> snooze() async => await _call<bool>('snooze') ?? false;

  static Future<void> clearSnoozes() => _call('clearSnoozes');

  static Future<bool> playing() async => await _call<bool>('playing') ?? false;

  /// The next armed event (kind, title, at), for the check screen.
  static Future<String?> next() => _call<String>('next');

  /// The screen a ringing alert (tapped, or shown over the lock screen) opened the app with.
  static Future<String?> takeRoute() => _call<String>('takeRoute');

  /// Plays [sound]; [start] (seconds) is iPhone only, for the rest of a tapped adhan.
  static Future<void> preview(String sound, int volume, {double start = 0}) async {
    previewing.value = sound;
    previewState.value = 'loading';
    await _shared('preview', {'sound': sound, 'volume': volume, if (start > 0) 'start': start});
  }

  static Future<void> stopPreview() async {
    previewing.value = null;
    previewState.value = null;
    await _shared('stopPreview');
  }

  /// The phone's own tones (type alarm | ringtone | notification): `{ref, name}` or null.
  static Future<Map?> pickTone(String type, {String? current}) => _call<Map>('pickTone', {'type': type, 'current': current});

  /// Any audio file, copied into the app: `{ref, name}` or null.
  static Future<Map?> pickFile() => _call<Map>('pickFile');

  /// What can silence the alerts: notifications, exact alarms, full screen, battery, alarm volume, DND.
  static Future<Map> status() async => await _call<Map>('status') ?? const {};

  static Future<void> setAlarmVolume(int percent) => _call('setAlarmVolume', {'percent': percent});

  /// Opens a system settings page: battery | exact | fullScreen | notifications | channel | dnd | sound | app.
  static Future<bool> open(String what) async => await _call<bool>('open', {'what': what}) ?? false;
}
