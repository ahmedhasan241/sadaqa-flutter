import 'dart:convert';
import 'package:flutter/services.dart';

/// Loads the bundled JSON content (exported from the React Native app) once and keeps it in memory.
class Repo {
  static final Map<String, dynamic> _cache = {};

  static Future<dynamic> load(String name) async {
    if (_cache.containsKey(name)) return _cache[name];
    final raw = await rootBundle.loadString('assets/data/$name.json');
    return _cache[name] = jsonDecode(raw);
  }

  /// Already-loaded data (call [load] first, e.g. via [preload]).
  static dynamic get(String name) => _cache[name];

  /// Small files the home screen and notifications need right away.
  static Future<void> preload() async {
    await Future.wait([
      load('azkar'),
      load('reminders'),
      load('nasiha'),
      load('dhikr_voice'),
      load('daily_ayat'),
    ]);
  }

  // ---- Typed helpers -------------------------------------------------------

  static Future<List<dynamic>> azkar() async => (await load('azkar'))['AZKAR'] as List;
  static Future<List<String>> tasbihPhrases() async => ((await load('azkar'))['TASBIH_PHRASES'] as List).cast<String>();
  static Future<List<dynamic>> learnCategories() async => (await load('learn'))['CATEGORIES'] as List;
  static Future<Map<String, dynamic>> hisn() async => (await load('hisn')) as Map<String, dynamic>;
  static Future<Map<String, dynamic>> quran() async => (await load('quran')) as Map<String, dynamic>;
  static Future<List<dynamic>> nasiha() async => (await load('nasiha'))['NASIHA'] as List;
  static Future<List<dynamic>> quiz() async => (await load('quiz'))['QUIZ'] as List;
  static Future<List<dynamic>> asma() async => (await load('asma'))['ASMA'] as List;
  static Future<List<dynamic>> reminders() async => (await load('reminders'))['REMINDERS'] as List;
  static Future<List<dynamic>> voicedDhikr() async => (await load('dhikr_voice'))['VOICED_DHIKR'] as List;
  static Future<Map<String, dynamic>> prayerGuide() async => (await load('prayer_guide')) as Map<String, dynamic>;
  static Future<Map<String, dynamic>> prayerSteps() async => (await load('prayer_steps')) as Map<String, dynamic>;
  static Future<List<dynamic>> seasons() async => (await load('seasons'))['SEASONS'] as List;
  static Future<List<dynamic>> challenges() async => (await load('challenges'))['CHALLENGES'] as List;
  static Future<List<dynamic>> sadaqaIdeas() async => (await load('deceased'))['SADAQA_IDEAS'] as List;
}
