import 'package:flutter_test/flutter_test.dart';
import 'package:sadaqa_flutter/services/prayer.dart';
import 'package:sadaqa_flutter/services/schedule.dart';
import 'package:sadaqa_flutter/services/settings.dart';

void main() {
  test('nothing sounds inside an adhan window and no two alerts share a minute', () {
    final now = DateTime(2026, 12, 5, 11, 0);
    final adhan = DateTime(2026, 12, 5, 11, 47);
    final plan = [
      Planned(adhan.subtract(const Duration(minutes: 1)), 'pre', '', Ch.prayer, route: '/'),
      Planned(adhan, 'adhan', '', Ch.prayer, prayerKey: 'dhuhr'),
      Planned(adhan.add(const Duration(minutes: 2)), 'nudge', '', Ch.nudge),
    ];
    final r = spaceOut(plan, salawatEvery: 2, dhikrEvery: 15, dhikrNight: false, now: now, dhikrCount: 10, dayOffset: 0, budget: 400);
    final mins = <int>[
      ...r.plan.map((p) => p.at.millisecondsSinceEpoch ~/ 60000),
      ...r.filler.map((f) => f.at.millisecondsSinceEpoch ~/ 60000),
    ];
    expect(mins.toSet().length, mins.length, reason: 'two alerts in one minute');
    final a = adhan.millisecondsSinceEpoch ~/ 60000;
    for (final m in mins) {
      if (m == a) continue;
      expect(m >= a - adhanQuietBefore && m <= a + adhanQuietAfter, isFalse, reason: 'alert at ${DateTime.fromMillisecondsSinceEpoch(m * 60000)} inside the adhan window');
    }
    expect(r.plan.first.at.isBefore(adhan), isTrue, reason: 'heads-up stays before the adhan');
    expect(r.filler.where((f) => f.salawat).length, greaterThan(100));
    expect(r.filler.where((f) => !f.salawat).length, greaterThan(10));
  });

  test('alarms come before every prayer by default (Fajr earlier) and nothing else sounds while one rings', () {
    final s = NotifySettings();
    final day = Prayer.dayFor(const City('القاهرة', 'مصر', 30.0444, 31.2357), DateTime(2026, 12, 6));
    final now = DateTime(2026, 12, 6, 0, 30);
    final plan = buildSchedule(s, [day], now, const Ctx());
    final alarms = plan.where(isAlarm).toList();
    expect(alarms.length, 5);
    final fajr = alarms.firstWhere((a) => a.prayerKey == 'Fajr');
    expect(day.t['Fajr']!.difference(fajr.at).inMinutes, 30);
    expect(day.t['Asr']!.difference(alarms.firstWhere((a) => a.prayerKey == 'Asr').at).inMinutes, 15);
    expect(fajr.until, day.t['Fajr']!.subtract(const Duration(minutes: adhanQuietBefore)));
    final r = spaceOut(plan, salawatEvery: 2, dhikrEvery: 15, dhikrNight: true, now: now, dhikrCount: 10, dayOffset: 0, budget: 400);
    expect(r.plan.where(isAlarm).map((a) => a.at), alarms.map((a) => a.at), reason: 'alarms keep their minute');
    for (final a in alarms) {
      final from = a.at.millisecondsSinceEpoch ~/ 60000, to = a.until!.millisecondsSinceEpoch ~/ 60000;
      for (final x in [...r.filler.map((f) => f.at), ...r.plan.where((p) => !isAlarm(p) && !isAdhan(p)).map((p) => p.at)]) {
        final m = x.millisecondsSinceEpoch ~/ 60000;
        expect(m >= from && m <= to, isFalse, reason: 'something sounds at $x while the ${a.prayerKey} alarm rings');
      }
    }
    // Turned off from the app → no alarms.
    expect(buildSchedule(NotifySettings()..qiyamAlarm = true, [day, Prayer.dayFor(const City('القاهرة', 'مصر', 30.0444, 31.2357), DateTime(2026, 12, 7))], now, const Ctx()).where((p) => p.prayerKey == 'Qiyam').length, 1);
    expect(buildSchedule(NotifySettings()..alarms = false, [day], now, const Ctx()).where(isAlarm), isEmpty);
    expect(buildSchedule(NotifySettings()..alarmFor = ['Fajr'], [day], now, const Ctx()).where(isAlarm).length, 1);
  });
}
