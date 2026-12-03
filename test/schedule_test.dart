import 'package:flutter_test/flutter_test.dart';
import 'package:sadaqa_flutter/services/prayer.dart';
import 'package:sadaqa_flutter/services/schedule.dart';
import 'package:sadaqa_flutter/services/settings.dart';
import 'package:sadaqa_flutter/util/ar.dart';

/// Same cases as the React Native planner tests, so both apps behave alike.
void main() {
  PrayerDay day(DateTime d, {int hd = 23, int hm = 6}) {
    DateTime t(int h, int m) => DateTime(d.year, d.month, d.day, h, m);
    return PrayerDay(DateTime(d.year, d.month, d.day), {'Fajr': t(4, 55), 'Sunrise': t(6, 20), 'Dhuhr': t(11, 50), 'Asr': t(14, 40), 'Maghrib': t(17, 0), 'Isha': t(18, 25)}, hd, hm, 1448);
  }

  final days = [for (var i = 0; i < 4; i++) day(DateTime(2026, 12, 3 + i), hd: 23 + i)];
  final now = DateTime(2026, 12, 3, 12, 0); // Thursday noon
  final s = NotifySettings();

  test('nothing in the past, sorted', () {
    final p = buildSchedule(s, days, now, const Ctx());
    expect(p.every((x) => x.at.isAfter(now)), isTrue);
    for (var i = 1; i < p.length; i++) {
      expect(!p[i].at.isBefore(p[i - 1].at), isTrue);
    }
  });

  test('adhan alert is sticky with a stable id', () {
    final p = buildSchedule(s, days, now, const Ctx());
    final asr = p.firstWhere((x) => x.id == prayerAlertId('2026-12-03', 'Asr'));
    expect(asr.sticky, isTrue);
    expect(asr.channel, Ch.prayer);
  });

  test('nudges at +15 and +30 on the nudge channel', () {
    final f = buildSchedule(s, days, now, const Ctx()).where((x) => x.prayerKey == 'Asr' && x.prayerDay == '2026-12-03' && x.channel == Ch.nudge).toList();
    expect(f.length, 2);
    expect(f[0].at, DateTime(2026, 12, 3, 14, 55));
    expect(f[1].at, DateTime(2026, 12, 3, 15, 10));
    expect(f[0].title, contains('هل صلّيت العصر'));
  });

  test('logged prayer → no nudges today, still tomorrow', () {
    final p = buildSchedule(s, days, now, const Ctx(prayedToday: ['Asr']));
    expect(p.any((x) => x.prayerKey == 'Asr' && x.prayerDay == '2026-12-03' && x.channel == Ch.nudge), isFalse);
    expect(p.any((x) => x.prayerKey == 'Asr' && x.prayerDay == '2026-12-04' && x.channel == Ch.nudge), isTrue);
  });

  test('Friday Dhuhr is Jumuah and al-Kahf at 09:00', () {
    final p = buildSchedule(s, days, now, const Ctx());
    expect(p.firstWhere((x) => x.id == prayerAlertId('2026-12-04', 'Dhuhr')).title, contains('الجمعة'));
    expect(p.any((x) => x.title.contains('الكهف') && x.at == DateTime(2026, 12, 4, 9)), isTrue);
  });

  test('morning azkar = Fajr + 20', () {
    final m = buildSchedule(s, days, now, const Ctx()).firstWhere((x) => x.title.contains('الصباح'));
    expect(m.at, DateTime(2026, 12, 4, 5, 15));
  });

  test('Ramadan suhoor and iftar; no Mon/Thu nudge in Ramadan', () {
    final r = [for (var i = 0; i < 3; i++) day(DateTime(2027, 2, 10 + i), hd: 2 + i, hm: 9)];
    final p = buildSchedule(s, r, DateTime(2027, 2, 9), const Ctx());
    expect(p.any((x) => x.title.contains('السحور') && x.at.hour == 4 && x.at.minute == 10), isTrue);
    expect(p.any((x) => x.title.contains('الإفطار') && x.at.hour == 17), isTrue);
    expect(p.any((x) => x.title.contains('تذكير بالصيام')), isFalse);
  });

  test('all ids unique', () {
    final ids = [for (final x in buildSchedule(s, days, now, const Ctx())) if (x.id != null) x.id];
    expect(ids.toSet().length, ids.length);
  });

  test('spoken adhkar slots', () {
    final d10 = dhikrSlots(10, true, 13);
    expect(d10.length, 144);
    for (var i = 1; i < d10.length; i++) {
      expect(d10[i].index != d10[i - 1].index, isTrue);
    }
    final quiet = dhikrSlots(10, false, 13);
    expect(quiet.every((x) => x.hour * 60 + x.minute >= 360 && x.hour * 60 + x.minute < 1380), isTrue);
    expect(dhikrSlots(0, true, 13), isEmpty);
    expect(dhikrSlots(5, true, 13).length + 180 + 1 <= 500, isTrue);
  });

  test('Arabic counts', () {
    expect(arCount(1, daysN), 'يوم واحد');
    expect(arCount(2, daysN), 'يومين');
    expect(arCount(5, daysN), '٥ أيام');
    expect(arCount(15, daysN), '١٥ يومًا');
    expect(arCount(278, topicsN), '٢٧٨ موضوعًا');
    expect(arCount(9, topicsN), '٩ مواضيع');
  });

  test('prayer times compute offline for Cairo', () {
    final d = Prayer.dayFor(cairo, DateTime(2026, 12, 3));
    expect(d.t['Fajr']!.isBefore(d.t['Dhuhr']!), isTrue);
    expect(d.t['Maghrib']!.isBefore(d.t['Isha']!), isTrue);
    expect(d.hijriMonth, inInclusiveRange(1, 12));
  });
}
