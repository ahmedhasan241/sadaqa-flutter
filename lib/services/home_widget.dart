import 'package:flutter/services.dart';
import '../util/ar.dart';
import 'prayer.dart';
import 'store.dart';

/// Feeds the Android home-screen widget (PrayerWidget.kt): the next 30 days of prayer times, worked
/// out here with the user's own method, Asr and minute adjustments, then asks it to redraw.
class HomeWidget {
  static const _ch = MethodChannel('sadaqa/widget');
  static const _six = ['Fajr', 'Sunrise', 'Dhuhr', 'Asr', 'Maghrib', 'Isha'];

  /// A prayer was ticked: the widget reads the tracker itself, so it only has to draw again.
  static Future<void> redraw() async {
    try {
      await _ch.invokeMethod('update');
    } catch (_) {
      // Not on Android, or in the background: the widget's own timer catches up within minutes.
    }
  }

  static Future<void> update() async {
    try {
      final c = await Prayer.city();
      final off = await Prayer.hijriOffset();
      final now = DateTime.now();
      final days = [for (var i = 0; i < 30; i++) Prayer.dayFor(c, now.add(Duration(days: i)), hijriOffset: off)];
      await Store.set('widgetData', {
        'city': c.name,
        'days': [
          for (final d in days)
            {
              't': [for (final k in _six) d.t[k]!.millisecondsSinceEpoch],
              'h': '${weekdays[d.weekday]} ${toAr(d.hijriDay)} ${hijriMonths[d.hijriMonth - 1]}',
            },
        ],
      });
      await redraw();
    } catch (_) {
      // Not on Android, or no widget on the home screen: nothing to do.
    }
  }
}
