import 'package:flutter_test/flutter_test.dart';
import 'package:sadaqa_flutter/services/prayer.dart';
import 'package:sadaqa_flutter/services/schedule.dart';
import 'package:sadaqa_flutter/services/settings.dart';
import 'package:sadaqa_flutter/services/sounds.dart';
import 'package:sadaqa_flutter/services/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// «تنبيه قبل الأذان» (v1.66.1): 15 minutes by default, and it rings for the prayers with an alarm too.
void main() {
  final now = DateTime(2026, 12, 3, 0, 30);
  final day = Prayer.dayFor(const City('القاهرة', 'مصر', 30.0444, 31.2357), DateTime(2026, 12, 3));
  const recitation = 'file:/data/app/sounds/quran_7_8_1.mp3';
  int count(List<Planned> p, String kind) => p.where((x) => x.kind == kind).length;
  List<Planned> plan(NotifySettings s, {AlertSounds? sounds, bool alarmsRing = true}) => buildSchedule(s, [day], now, const Ctx(), sounds: sounds, alarmsRing: alarmsRing);

  test('on by default, 15 minutes before', () {
    expect(NotifySettings().preReminder, 15);
    expect(NotifySettings.fromJson({}).preReminder, 15);
    expect(NotifySettings.fromJson({'preReminder': 0}).preReminder, 0);
  });

  test('a recitation rings in the place of an alarm on the same minute; the Fajr alarm at 30 stays', () {
    final p = plan(NotifySettings(), sounds: AlertSounds()..preSound = recitation);
    expect(count(p, 'pre'), 5);
    expect(p.where((x) => x.kind == 'alarm').map((x) => x.prayerKey), ['Fajr']);
    for (final x in p.where((x) => x.kind == 'pre')) {
      expect(p.any((a) => a.kind == 'adhan' && a.at == x.at.add(const Duration(minutes: 15))), isTrue);
    }
  });

  test('an alarm at another time rings as well', () {
    final p = plan(NotifySettings()..alarmBefore = 30, sounds: AlertSounds()..preSound = recitation);
    expect(count(p, 'pre'), 5);
    expect(count(p, 'alarm'), 5);
  });

  test('a short chime, or no exact alarms, never takes the place of an alarm', () {
    for (final snd in [AlertSounds(), null]) {
      final p = plan(NotifySettings(), sounds: snd);
      expect(count(p, 'alarm'), 5);
      expect(count(p, 'pre'), 1);
    }
  });

  test('with the prayer alerts off, or a wake-up task, the alarm stays', () {
    final own = AlertSounds()..preSound = recitation;
    expect(count(plan(NotifySettings()..prayers = false, sounds: own), 'alarm'), 5);
    final p = plan(NotifySettings()..alarmFajrBefore = 15, sounds: AlertSounds()..preSound = recitation..fajrMission = 'dua');
    expect(p.where((x) => x.kind == 'alarm').map((x) => x.prayerKey), ['Fajr']);
  });

  test('iPhone has no alarms: every prayer gets the alert', () {
    expect(count(plan(NotifySettings(), alarmsRing: false), 'pre'), 5);
    expect(AlertSounds.recitationCaf(recitation), 'q_quran_7_8_1.caf');
    expect(AlertSounds.recitationCaf('file:/moved/quran_7_8_1.mp3'), 'q_quran_7_8_1.caf');
  });

  test('people who installed before get it once, unless they chose their own alarms', () async {
    Future<int> after(Map<String, dynamic> saved) async {
      SharedPreferences.setMockInitialValues({});
      for (final k in ['notifyV13', 'notifyV14', 'notifyV15', 'notifyV163']) {
        await Store.set(k, true);
      }
      await Store.set('notifyV1661', false);
      await Store.set('notify', saved);
      return (await NotifySettings.load()).preReminder;
    }

    expect(await after({'preReminder': 0}), 15);
    expect(await after({'preReminder': 10}), 10);
    expect(await after({'preReminder': 0, 'alarms': false}), 0);
    expect(await after({'preReminder': 0, 'alarmBefore': 5}), 0);
    // Turned off afterwards: it stays off.
    final s = await NotifySettings.load();
    s.preReminder = 0;
    await s.save();
    expect((await NotifySettings.load()).preReminder, 0);
  });
}
