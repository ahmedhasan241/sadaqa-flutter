import '../util/ar.dart';
import 'home_widget.dart';
import 'store.dart';

const habits = [
  ('morningAzkar', 'أذكار الصباح'),
  ('eveningAzkar', 'أذكار المساء'),
  ('rawatib', 'السنن الرواتب'),
  ('duha', 'صلاة الضحى'),
  ('witr', 'الوتر / قيام الليل'),
  ('quran', 'ورد القرآن'),
  ('sadaqa', 'صدقة'),
  ('fasting', 'صيام'),
  ('parents', 'بر الوالدين / صلة رحم'),
];

/// Prayer + habit log per day. Prayer state: 0 = not logged, 1 = prayed, 2 = in congregation.
/// Same storage shape as the RN app: { "2026-12-03": { prayers: {Fajr: 1}, habits: {quran: true} } }.
class Tracker {
  static Future<Map<String, dynamic>> all() async => Map<String, dynamic>.from(await Store.get<Map>('tracker', {}));

  static Future<Map<String, dynamic>> day(String key) async {
    final a = await all();
    final d = Map<String, dynamic>.from(a[key] ?? {});
    d['prayers'] = Map<String, dynamic>.from(d['prayers'] ?? {});
    d['habits'] = Map<String, dynamic>.from(d['habits'] ?? {});
    return d;
  }

  static Future<void> _save(String key, Map<String, dynamic> d) async {
    final a = await all();
    a[key] = d;
    await Store.set('tracker', a);
    if (key == dateKey()) await markActive();
  }

  static Future<void> setPrayer(String day, String prayer, int state) async {
    final d = await Tracker.day(day);
    (d['prayers'] as Map)[prayer] = state;
    await _save(day, d);
    HomeWidget.redraw(); // the ticks on the home-screen widget
  }

  /// Marks a habit done (or not) without flipping it — finishing the azkar twice must not untick it.
  static Future<void> setHabit(String day, String habit, bool v) async {
    final d = await Tracker.day(day);
    (d['habits'] as Map)[habit] = v;
    await _save(day, d);
  }

  static Future<void> toggleHabit(String day, String habit) async {
    final d = await Tracker.day(day);
    final h = d['habits'] as Map;
    h[habit] = !(h[habit] == true);
    await _save(day, d);
  }

  static Future<List<String>> prayedOn(String day) async {
    final p = (await Tracker.day(day))['prayers'] as Map;
    return [for (final e in p.entries) if ((e.value as num) > 0) e.key as String];
  }

  /// Consecutive days with all five prayers (ending today, or yesterday if today isn't complete).
  static Future<int> prayerStreak() async {
    final a = await all();
    var d = DateTime.now();
    int full(DateTime x) => ((a[dateKey(x)]?['prayers'] as Map?)?.values.where((v) => (v as num) > 0).length ?? 0);
    if (full(d) < 5) d = d.subtract(const Duration(days: 1));
    var n = 0;
    while (full(d) >= 5) {
      n++;
      d = d.subtract(const Duration(days: 1));
    }
    return n;
  }

  // ---- Activity streak (any good deed logged in the app) ----
  static Future<void> markActive() async {
    final days = List<String>.from(await Store.get<List>('activeDays', []));
    final k = dateKey();
    if (!days.contains(k)) {
      days.add(k);
      await Store.set('activeDays', days.length > 400 ? days.sublist(days.length - 400) : days);
    }
  }

  static Future<(int streak, bool today)> activity() async {
    final days = Set<String>.from(await Store.get<List>('activeDays', []));
    var d = DateTime.now();
    final today = days.contains(dateKey(d));
    if (!today) d = d.subtract(const Duration(days: 1));
    var n = 0;
    while (days.contains(dateKey(d))) {
      n++;
      d = d.subtract(const Duration(days: 1));
    }
    return (n, today);
  }
}
