import '../util/ar.dart';
import 'store.dart';
import 'tracker.dart';

/// «غِراس الجنة»: a dhikr counter that plants a garden, kept on this phone only. Each
/// «سبحان الله العظيم وبحمده» plants a palm (Tirmidhi 3464) and each of «سبحان الله»، «الحمد لله»،
/// «لا إله إلا الله»، «الله أكبر» a plant (Tirmidhi 3462). See screens/garden.dart.
///
/// Store `garden` (same shape as the web app, src/garden.ts), the last 400 days only:
/// {'YYYY-MM-DD': {'palm': n, 'four': n}}

const gardenKey = 'garden';
const gardenKeepDays = 400;

const treesN = Noun('شجرة واحدة', 'شجرتان', 'أشجار', 'شجرة');
const palmsN = Noun('نخلة واحدة', 'نخلتان', 'نخلات', 'نخلة');
const plantsN = Noun('غرسة واحدة', 'غرستان', 'غرسات', 'غرسة');

/// {day: {kind: count}}.
typedef GardenLog = Map<String, Map<String, int>>;

class Garden {
  /// What a planting is stored as.
  static const palm = 'palm', four = 'four';
  static const kinds = [palm, four];
  static final _day = RegExp(r'^\d{4}-\d{2}-\d{2}$');

  static Future<GardenLog> load() async {
    final v = await Store.get<Map>(gardenKey, {});
    final out = <String, Map<String, int>>{};
    for (final e in v.entries) {
      final k = '${e.key}', day = e.value;
      if (!_day.hasMatch(k) || day is! Map) continue;
      final counts = <String, int>{
        for (final kind in kinds)
          if (day[kind] case final num n when n > 0) kind: n.toInt(),
      };
      if (counts.isNotEmpty) out[k] = counts;
    }
    return tidy(out);
  }

  static Future<void> save(GardenLog log) => Store.set(gardenKey, tidy(log));

  /// Without the days older than [gardenKeepDays] (today counts as the first of them).
  static GardenLog tidy(GardenLog log) {
    final now = DateTime.now();
    final gone = dateKey(DateTime(now.year, now.month, now.day - gardenKeepDays));
    return {
      for (final e in log.entries)
        if (e.key.compareTo(gone) > 0) e.key: e.value,
    };
  }

  /// A new log with [n] more plantings of [kind] today.
  static GardenLog plant(GardenLog log, String kind, [int n = 1]) {
    final k = dateKey();
    final day = {...?log[k]};
    day[kind] = (day[kind] ?? 0) + n;
    return tidy({...log, k: day});
  }

  static int _sum(Map<String, int>? day, String? kind) {
    if (day == null) return 0;
    if (kind != null) return day[kind] ?? 0;
    return day.values.fold(0, (a, b) => a + b);
  }

  /// Planted today: [kind] is [palm] or [four], both when null.
  static int today(GardenLog log, [String? kind]) => _sum(log[dateKey()], kind);

  /// Planted in the last 7 days, today included.
  static int week(GardenLog log, [String? kind]) {
    final now = DateTime.now();
    var n = 0;
    for (var i = 0; i < 7; i++) {
      n += _sum(log[dateKey(DateTime(now.year, now.month, now.day - i))], kind);
    }
    return n;
  }

  /// Everything planted in the days kept (the last 400).
  static int total(GardenLog log, [String? kind]) => log.values.fold(0, (a, d) => a + _sum(d, kind));

  /// Counts the day toward the app's activity streak (once a day is enough).
  static Future<void> markActive() => Tracker.markActive();
}
