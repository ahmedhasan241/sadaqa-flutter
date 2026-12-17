import 'package:flutter_test/flutter_test.dart';
import 'package:sadaqa_flutter/services/quran_tools.dart';
import 'package:sadaqa_flutter/services/schedule.dart';
import 'package:sadaqa_flutter/services/seasons.dart' as seasons;
import 'package:sadaqa_flutter/util/days.dart';

/// Calendar days across the clock changes. In Cairo the clock goes forward at midnight before the last Friday of
/// April (30 April 2027) and back at midnight after the last Thursday of October (28 October 2027). Counting with
/// `.inDays` on local times lost a day over the spring change. These pass in any time zone; on a machine set to
/// Cairo they are the cases that failed before.
void main() {
  test('days over the spring and autumn changes', () {
    expect(daysBetween(DateTime(2026, 12, 17), DateTime(2027, 5, 16)), 150);
    expect(daysBetween(DateTime(2027, 4, 29), DateTime(2027, 4, 30)), 1);
    expect(daysBetween(DateTime(2027, 4, 30), DateTime(2027, 5, 1)), 1);
    expect(daysBetween(DateTime(2027, 4, 29, 23, 59), DateTime(2027, 5, 1, 0, 1)), 2);
    expect(daysBetween(DateTime(2027, 10, 27), DateTime(2027, 10, 29)), 2);
    expect(daysBetween(DateTime(2027, 5, 16), DateTime(2026, 12, 17)), -150);
    expect(seasons.daysBetween(DateTime(2026, 12, 17), DateTime(2027, 5, 16)), 150);
  });

  test('the day of the year, also in the first hour of a summer day', () {
    expect(dayOfYear(DateTime(2027, 1, 1)), 0);
    expect(dayOfYear(DateTime(2027, 5, 1, 0, 30)), 120);
    expect(dayOfYear(DateTime(2027, 5, 1, 23, 30)), 120);
    expect(dayOfYear(DateTime(2028, 12, 31)), 365);
  });

  test('two days of prayer alerts never share an id', () {
    final days = [for (var d = DateTime(2027, 4, 25); d.isBefore(DateTime(2027, 5, 5)); d = DateTime(d.year, d.month, d.day + 1)) d];
    String key(DateTime d) => '${d.year}-${'${d.month}'.padLeft(2, '0')}-${'${d.day}'.padLeft(2, '0')}';
    final ids = [for (final d in days) prayerAlertId(key(d), 'Isha')];
    expect(ids.toSet(), hasLength(days.length));
    for (var i = 1; i < ids.length; i++) {
      expect(ids[i] - ids[i - 1], 100, reason: key(days[i]));
    }
  });

  test('a khatma over the spring change counts every day', () {
    expect(QuranTools.khatmaDays({'startedAt': '2027-04-20T10:00:00', 'finishedAt': '2027-05-10T09:00:00'}), 21);
  });
}
