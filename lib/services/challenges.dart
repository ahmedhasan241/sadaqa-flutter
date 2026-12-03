import '../util/ar.dart';
import 'store.dart';
import 'tracker.dart';

/// Faith challenges (same rules as RN `challenges.ts`): joined challenges, days done, today's
/// counter, and progress that also reads the worship tracker (prayers / azkar / habits).
class Challenges {
  static Future<Map<String, dynamic>> store() async => Map<String, dynamic>.from(await Store.get<Map>('challenges', {}));
  static Future<void> _save(Map s) => Store.set('challenges', s);

  static Future<void> join(String id) async {
    final s = await store();
    s[id] = {'start': dateKey(), 'done': <String>[]};
    await _save(s);
  }

  static Future<void> leave(String id) async {
    final s = await store();
    s.remove(id);
    await _save(s);
  }

  static Future<void> setTodayDone(Map ch, bool done) async {
    final today = dateKey();
    if (ch['habit'] != null) {
      final d = await Tracker.day(today);
      if (((d['habits'] as Map)[ch['habit']] == true) != done) await Tracker.toggleHabit(today, ch['habit']);
    }
    final s = await store();
    final st = s[ch['id']];
    if (st == null) return;
    final rest = List<String>.from(st['done']).where((d) => d != today).toList();
    st['done'] = done ? [...rest, today] : rest;
    await _save(s);
  }

  static int counterToday(Map? st) => st?['counter']?['date'] == dateKey() ? (st!['counter']['n'] as num).toInt() : 0;

  static Future<void> addToCounter(Map ch, [int by = 1]) async {
    await Tracker.markActive();
    final today = dateKey();
    final s = await store();
    final st = s[ch['id']];
    if (st == null || ch['count'] == null) return;
    final n = (counterToday(st) + by).clamp(0, (ch['count'] as num).toInt());
    st['counter'] = {'date': today, 'n': n};
    final done = List<String>.from(st['done']);
    if (n >= ch['count'] && !done.contains(today)) done.add(today);
    st['done'] = done;
    await _save(s);
  }

  static bool _trackerSays(Map ch, Map? r) {
    if (r == null) return false;
    final prayers = (r['prayers'] as Map?) ?? {};
    final habits = (r['habits'] as Map?) ?? {};
    if (ch['auto'] == 'prayers') return prayers.values.where((v) => (v as num) > 0).length == 5;
    if (ch['auto'] == 'azkar') return habits['morningAzkar'] == true && habits['eveningAzkar'] == true;
    return ch['habit'] != null && habits[ch['habit']] == true;
  }

  static bool _counts(Map ch, DateTime d) => ch['weekdays'] == null || (ch['weekdays'] as List).contains(d.weekday % 7);

  static ({int doneDays, bool finished, bool todayCounts, bool todayDone, int streak, List<(String, bool)> days}) progress(Map ch, Map st, Map tracker) {
    final doneSet = Set<String>.from(st['done']);
    final days = <(String, bool)>[];
    final today = DateTime.now();
    var d = DateTime.parse('${st['start']}T12:00:00');
    while (dateKey(d).compareTo(dateKey(today)) <= 0 && days.length < 400) {
      if (_counts(ch, d)) {
        final k = dateKey(d);
        days.add((k, doneSet.contains(k) || _trackerSays(ch, tracker[k])));
      }
      d = d.add(const Duration(days: 1));
    }
    final doneDays = days.where((x) => x.$2).length;
    final tk = dateKey(today);
    final todayCounts = _counts(ch, today);
    final todayDone = days.any((x) => x.$1 == tk && x.$2);
    var streak = 0;
    final list = todayCounts && !todayDone ? days.sublist(0, days.isEmpty ? 0 : days.length - 1) : days;
    for (var i = list.length - 1; i >= 0 && list[i].$2; i--) {
      streak++;
    }
    return (doneDays: doneDays, finished: doneDays >= (ch['target'] as num), todayCounts: todayCounts, todayDone: todayDone, streak: streak, days: days.length > 30 ? days.sublist(days.length - 30) : days);
  }
}
