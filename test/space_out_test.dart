import 'package:flutter_test/flutter_test.dart';
import 'package:sadaqa_flutter/services/schedule.dart';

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
}
