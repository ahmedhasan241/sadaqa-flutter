import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

/// Small JSON key-value store on the phone (settings, tracker, favourites…).
class Store {
  static SharedPreferences? _p;
  static Future<SharedPreferences> get _prefs async => _p ??= await SharedPreferences.getInstance();

  static Future<T> get<T>(String key, T fallback) async {
    final p = await _prefs;
    await p.reload(); // a background isolate (notification buttons) may have written meanwhile
    final raw = p.getString(key);
    if (raw == null) return fallback;
    try {
      return jsonDecode(raw) as T;
    } catch (_) {
      return fallback;
    }
  }

  static Future<void> set(String key, Object? value) async => (await _prefs).setString(key, jsonEncode(value));
}
