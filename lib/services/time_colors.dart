import 'dart:async';

import 'package:material_ui/material_ui.dart';
import '../theme.dart';
import 'appearance.dart';
import 'prayer.dart';
import 'store.dart';

/// v1.62.6 «ألوان حسب وقت الصلاة»: the app's colours follow the part of the day by the prayer times of
/// the user's city (dawn violet from Fajr, the olive after sunrise, teal from Dhuhr, amber from Asr,
/// rose from Maghrib, night blue from Isha). On unless turned off in «الإعدادات» (Store `timeColors`);
/// off, the app keeps the olive of «الضحى». A timer switches at the next prayer while the app is open,
/// and coming back to the app checks again.
class TimeColors {
  static final on = ValueNotifier<bool>(true);
  static Timer? _timer;

  /// The part of the day at [now] by that day's prayer times (before Fajr is still the night of Isha).
  static DayTime partAt(DateTime now, Map<String, DateTime> t) {
    if (now.isBefore(t['Fajr']!)) return DayTime.isha;
    if (now.isBefore(t['Sunrise']!)) return DayTime.fajr;
    if (now.isBefore(t['Dhuhr']!)) return DayTime.duha;
    if (now.isBefore(t['Asr']!)) return DayTime.dhuhr;
    if (now.isBefore(t['Maghrib']!)) return DayTime.asr;
    if (now.isBefore(t['Isha']!)) return DayTime.maghrib;
    return DayTime.isha;
  }

  /// When the part after [now] begins: the next of the day's times, or the next day's Fajr.
  static DateTime nextChange(DateTime now, Map<String, DateTime> today, Map<String, DateTime> tomorrow) {
    for (final k in const ['Fajr', 'Sunrise', 'Dhuhr', 'Asr', 'Maghrib', 'Isha']) {
      if (today[k]!.isAfter(now)) return today[k]!;
    }
    return tomorrow['Fajr']!;
  }

  static Future<void> load() async {
    on.value = await Store.get<bool>('timeColors', true);
    await refresh();
    Prayer.changed.addListener(refresh); // another city or method: other times
  }

  static Future<void> set(bool v) async {
    on.value = v;
    await Store.set('timeColors', v);
    await refresh();
  }

  /// Puts on the colours of the part of the day we are in, and plans the next switch.
  static Future<void> refresh({DateTime? now}) async {
    _timer?.cancel();
    final n = now ?? DateTime.now();
    var part = DayTime.duha;
    if (on.value) {
      final c = await Prayer.city();
      final today = Prayer.dayFor(c, n).t, tomorrow = Prayer.dayFor(c, n.add(const Duration(days: 1))).t;
      part = partAt(n, today);
      if (now == null) _timer = Timer(nextChange(n, today, tomorrow).difference(n) + const Duration(seconds: 1), refresh);
    }
    if (part == C.time) return;
    C.time = part;
    Appearance.changed.value++; // every screen is built again in the new colours
  }
}
