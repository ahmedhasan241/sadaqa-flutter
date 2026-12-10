import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

/// Small JSON key-value store on the phone (settings, tracker, favourites…).
class Store {
  // getInstance is cached by the plugin itself (and renewed when tests reset the values).
  static Future<SharedPreferences> get _prefs => SharedPreferences.getInstance();

  /// A background isolate (the notification buttons) may write while the app is away, so the values
  /// are read again from the phone — but at most every few seconds. Reloading on every read sent the
  /// whole settings file over the platform channel hundreds of times when a screen opened (iPhone lag).
  static DateTime _reloaded = DateTime.fromMillisecondsSinceEpoch(0);
  static Future<void>? _reloading;

  /// Writes made while a reload is on its way: the reload brings back the values from before them, so they
  /// are put back once it lands (a score saved as the quiz log was read showed the old one for seconds).
  static final _during = <String, String>{};
  static const _fresh = Duration(seconds: 3);

  /// Read everything again on the next [get] (the app came back to the front).
  static void invalidate() => _reloaded = DateTime.fromMillisecondsSinceEpoch(0);

  static Future<SharedPreferences> _fresher() async {
    final p = await _prefs;
    if (DateTime.now().difference(_reloaded) > _fresh) {
      _reloading ??= p.reload().then((_) async {
        final again = Map.of(_during);
        _during.clear();
        for (final e in again.entries) {
          await p.setString(e.key, e.value);
        }
      }).whenComplete(() {
        _reloaded = DateTime.now();
        _reloading = null;
        _during.clear();
      });
      await _reloading;
    }
    return p;
  }

  static Future<T> get<T>(String key, T fallback) async {
    final p = await _fresher();
    final raw = p.getString(key);
    if (raw == null) return fallback;
    try {
      return jsonDecode(raw) as T;
    } catch (_) {
      return fallback;
    }
  }

  static Future<void> set(String key, Object? value) async {
    final raw = jsonEncode(value);
    final p = await _prefs;
    if (_reloading != null) _during[key] = raw; // checked once the store is open: a reload may have begun meanwhile
    await p.setString(key, raw);
  }
}
