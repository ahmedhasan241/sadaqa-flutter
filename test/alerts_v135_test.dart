import 'package:flutter_test/flutter_test.dart';
import 'package:sadaqa_flutter/services/prayer.dart';
import 'package:sadaqa_flutter/services/schedule.dart';
import 'package:sadaqa_flutter/services/settings.dart';
import 'package:sadaqa_flutter/services/sounds.dart';

/// v1.35: the iqama per prayer, the iftar on the Maghrib minute, the app's own alerts keeping their
/// minute, quiet hours, and the Fajr wake-up task.
void main() {
  PrayerDay day(DateTime d, {int hm = 6}) {
    DateTime t(int h, int m) => DateTime(d.year, d.month, d.day, h, m);
    return PrayerDay(DateTime(d.year, d.month, d.day), {'Fajr': t(4, 55), 'Sunrise': t(6, 20), 'Dhuhr': t(11, 50), 'Asr': t(14, 40), 'Maghrib': t(17, 0), 'Isha': t(18, 25)}, 23, hm, 1448);
  }

  int minute(DateTime d) => d.millisecondsSinceEpoch ~/ 60000;

  test('each prayer has its own iqama wait', () {
    final s = NotifySettings()
      ..iqamaAlert = true
      ..iqamaBy = {'Fajr': 25, 'Maghrib': 7, 'Isha': 2};
    expect(s.iqamaMinutes('Asr'), s.iqama);
    final plan = buildSchedule(s, [day(DateTime(2026, 12, 3))], DateTime(2026, 12, 3, 0, 30), const Ctx());
    final iq = {for (final p in plan.where((p) => p.kind == 'iqama')) p.title: p.at};
    DateTime of(String name) => iq.entries.firstWhere((e) => e.key.contains(name)).value;
    expect(of('الفجر'), DateTime(2026, 12, 3, 5, 18), reason: '25 min after the adhan, alert 2 min before');
    expect(of('المغرب'), DateTime(2026, 12, 3, 17, 5));
    expect(of('العصر'), DateTime(2026, 12, 3, 14, 40 + s.iqama - 2), reason: 'a prayer without its own wait uses the general one');
    expect(iq.keys.where((k) => k.contains('العشاء')), isEmpty, reason: '2 minutes or less: no alert');
  });

  test('in Ramadan the Maghrib adhan is the iftar, on the minute, once', () {
    final s = NotifySettings()..fasting = true;
    final ramadan = day(DateTime(2026, 12, 3), hm: 9);
    final plan = buildSchedule(s, [ramadan], DateTime(2026, 12, 3, 12, 0), const Ctx());
    final maghrib = plan.firstWhere((p) => p.prayerKey == 'Maghrib' && p.kind == 'adhan');
    expect(maghrib.at, DateTime(2026, 12, 3, 17, 0));
    expect(maghrib.title, contains('الإفطار'));
    expect(plan.where((p) => p.title.contains('الإفطار')).length, 1, reason: 'no second iftar alert beside the adhan');
    // Without prayer alerts there is still an iftar alert, on the minute.
    final off = buildSchedule(NotifySettings()
      ..fasting = true
      ..prayers = false, [ramadan], DateTime(2026, 12, 3, 12, 0), const Ctx());
    expect(off.where((p) => p.title.contains('الإفطار')).map((p) => p.at), [DateTime(2026, 12, 3, 17, 0)]);
    // Outside Ramadan: the plain adhan.
    final shawwal = buildSchedule(s, [day(DateTime(2026, 12, 3), hm: 10)], DateTime(2026, 12, 3, 12, 0), const Ctx());
    expect(shawwal.where((p) => p.title.contains('الإفطار')), isEmpty);
  });

  test('alerts the app plays itself keep their exact minute; nothing else shares it', () {
    final s = NotifySettings()
      ..alarms = false
      ..preReminder = 10
      ..iqamaAlert = true;
    final now = DateTime(2026, 12, 3, 0, 30);
    final plan = buildSchedule(s, [day(DateTime(2026, 12, 3)), day(DateTime(2026, 12, 4))], now, const Ctx());
    final own = plan.where((p) => p.kind != null).toList();
    expect(own.where((p) => p.kind == 'pre').length, greaterThanOrEqualTo(5));
    final r = spaceOut(plan, salawatEvery: 2, dhikrEvery: 15, dhikrNight: true, now: now, dhikrCount: 10, dayOffset: 0, budget: 400, keepKinds: true);
    expect(r.plan.where((p) => p.kind != null).map((p) => p.at).toList(), own.map((p) => p.at).toList(), reason: 'adhan, before-adhan and iqama on their minute');
    final ownMin = {for (final p in own) minute(p.at)};
    for (final p in r.plan.where((p) => p.kind == null)) {
      expect(ownMin.contains(minute(p.at)), isFalse, reason: '${p.title} at ${p.at} shares a minute with a sounding alert');
    }
    for (final f in r.filler) {
      expect(ownMin.contains(minute(f.at)), isFalse, reason: 'filler at ${f.at} shares a minute with a sounding alert');
    }
  });

  test('quiet hours: nothing but the prayer alerts in them; near their end a reminder waits', () {
    final s = NotifySettings()
      ..qiyam = true
      ..sleepTime = '23:30'
      ..iqamaAlert = true
      ..quietHours = true
      ..quietFrom = '23:00'
      ..quietTo = '06:00';
    final now = DateTime(2026, 12, 3, 12, 0);
    final plan = buildSchedule(s, [day(DateTime(2026, 12, 3)), day(DateTime(2026, 12, 4))], now, const Ctx());
    for (final keep in [false, true]) {
      final r = spaceOut(plan, salawatEvery: 2, dhikrEvery: 15, dhikrNight: true, now: now, dhikrCount: 10, dayOffset: 0, budget: 600, horizonHours: 30, keepKinds: keep, quiet: (s.quietFrom, s.quietTo));
      bool quiet(DateTime d) => d.hour >= 23 || d.hour < 6;
      final night = r.plan.where((p) => quiet(p.at)).toList();
      expect(night.every((p) => p.prayerKey != null || p.kind != null), isTrue, reason: 'only prayer alerts at night: ${night.where((p) => p.prayerKey == null && p.kind == null).map((p) => '${p.title} ${p.at}')}');
      expect(r.filler.where((f) => quiet(f.at)), isEmpty, reason: 'no salawat or adhkar at night');
      // The prayer's alerts stay: Fajr adhan, its alarm, its iqama, «هل صلّيت؟».
      expect(r.plan.any((p) => p.kind == 'adhan' && p.at == DateTime(2026, 12, 4, 4, 55)), isTrue);
      expect(r.plan.any((p) => p.kind == 'alarm' && p.prayerKey == 'Fajr' && p.at.day == 4), isTrue);
      final iq = r.plan.firstWhere((p) => p.kind == 'iqama' && p.title.contains('الفجر') && p.at.day == 4);
      expect(iq.at.difference(DateTime(2026, 12, 4, 4, 55 + s.iqama - 2)).inMinutes.abs(), lessThanOrEqualTo(3), reason: 'the iqama is not held to the morning');
      expect(r.plan.any((p) => p.title.contains('هل صلّيت الفجر') && quiet(p.at)), isTrue);
      // Morning adhkar (5:15) wait until 6:00; sleep adhkar (23:30) and the last third (≈0:57) are skipped.
      final morning = r.plan.firstWhere((p) => p.route == '/azkar/morning' && p.at.day == 4);
      expect(morning.at.hour, 6);
      expect(morning.at.minute, lessThan(10));
      expect(r.plan.where((p) => p.route == '/azkar/sleep'), isEmpty);
      expect(r.plan.where((p) => p.title.contains('الثلث الأخير')), isEmpty);
    }
    // Off: they stay where they were.
    final r = spaceOut(plan, salawatEvery: 2, dhikrEvery: 15, dhikrNight: true, now: now, dhikrCount: 10, dayOffset: 0, budget: 600, horizonHours: 30);
    expect(r.plan.where((p) => p.route == '/azkar/sleep'), isNotEmpty);
  });

  test('quiet hours that do not cross midnight', () {
    final s = NotifySettings()
      ..duha = true
      ..morningAzkar = false;
    final now = DateTime(2026, 12, 3, 0, 30);
    final plan = buildSchedule(s, [day(DateTime(2026, 12, 3))], now, const Ctx());
    final r = spaceOut(plan, salawatEvery: 0, dhikrEvery: 15, dhikrNight: true, now: now, dhikrCount: 10, dayOffset: 0, budget: 400, quiet: ('06:00', '07:30'));
    final duha = r.plan.firstWhere((p) => p.title.contains('الضحى'));
    expect(duha.at.hour * 60 + duha.at.minute, inInclusiveRange(7 * 60 + 30, 7 * 60 + 35), reason: 'Duha at 6:40 waits for 7:30');
    expect(r.filler.where((f) => f.at.hour * 60 + f.at.minute >= 360 && f.at.hour * 60 + f.at.minute < 450), isEmpty);
  });

  test('the Fajr alarm carries the wake-up task; it then stops only in the app', () {
    Planned alarm(String prayer) => Planned(DateTime(2026, 12, 4, 4, 25), 't', 'b', Ch.alarm, route: '/alarm?p=$prayer&d=2026-12-04', prayerKey: prayer, until: DateTime(2026, 12, 4, 4, 54), kind: 'alarm');
    final a = AlertSounds()..fajrMission = 'tasbih';
    final fajr = a.eventFor(alarm('Fajr'))!;
    expect(fajr['mission'], 'tasbih');
    expect(fajr['flip'], isFalse, reason: 'turning the phone over must not skip the task');
    final dhuhr = a.eventFor(alarm('Dhuhr'))!;
    expect(dhuhr.containsKey('mission'), isFalse);
    expect(dhuhr['flip'], a.flipToStop);
    expect(AlertSounds().eventFor(alarm('Fajr'))!.containsKey('mission'), isFalse, reason: 'none by default');
    expect(a.sample('alarm', DateTime(2026, 12, 4, 4, 25))!['mission'], 'tasbih', reason: '«جرّب المنبه» shows the task too');
    expect(AlertSounds.fromJson(a.toJson()).fajrMission, 'tasbih');
  });

  test('a re-plan seconds before the adhan keeps it (it used to be dropped and never rang)', () {
    final s = NotifySettings()..iqamaAlert = true;
    final now = DateTime(2026, 12, 3, 11, 49, 40); // 20 s before Dhuhr
    final plan = buildSchedule(s, [day(DateTime(2026, 12, 3))], now, const Ctx());
    expect(plan.any((p) => p.kind == 'adhan' && p.at == DateTime(2026, 12, 3, 11, 50)), isTrue);
    for (final keep in [true, false]) {
      final r = spaceOut(plan, salawatEvery: 2, dhikrEvery: 15, dhikrNight: true, now: now, dhikrCount: 10, dayOffset: 0, budget: 400, keepKinds: keep);
      expect(r.plan.any((p) => p.kind == 'adhan' && p.at == DateTime(2026, 12, 3, 11, 50)), isTrue);
    }
    // A plain notification still needs half a minute to be written.
    final pre = buildSchedule(NotifySettings()..duha = true, [day(DateTime(2026, 12, 3))], DateTime(2026, 12, 3, 6, 39, 45), const Ctx());
    expect(pre.where((p) => p.title.contains('الضحى')), isEmpty);
  });

  test('the new settings survive saving', () {
    final s = NotifySettings()
      ..iqamaBy = {'Fajr': 25}
      ..quietHours = true
      ..quietFrom = '22:30'
      ..quietTo = '05:45';
    final back = NotifySettings.fromJson(Map<String, dynamic>.from(s.toJson()));
    expect(back.iqamaBy, {'Fajr': 25});
    expect(back.iqamaMinutes('Fajr'), 25);
    expect((back.quietHours, back.quietFrom, back.quietTo), (true, '22:30', '05:45'));
    expect(NotifySettings.minuteOfDay('05:45'), 345);
  });
}
