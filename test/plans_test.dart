import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:sadaqa_flutter/services/plans.dart';
import 'package:sadaqa_flutter/services/seasons.dart';

void main() {
  final plans = {for (final p in jsonDecode(File('assets/data/plans.json').readAsStringSync())['plans'] as List) p['id']: p as Map};

  test('a plan runs by itself with its season, on the right day', () {
    final ramadan5 = gregorianOf(5, 9, 1448, 0);
    expect(planStatus(plans['ramadan-30']!, null, 0, ramadan5).day, 5);
    // 56-day preparation ends the day before Ramadan.
    final before10 = gregorianOf(1, 9, 1448, 0).subtract(const Duration(days: 10));
    final prep = planStatus(plans['prep-ramadan']!, null, 0, before10);
    expect(prep.active, isTrue);
    expect(prep.day, 47);
    expect(stageOf(plans['prep-ramadan']!, prep.day).$1, 6); // week 7
    // Sacred months plan keeps running after the first ten days of Dhul-Hijjah.
    expect(planStatus(plans['sacred-months']!, null, 0, gregorianOf(15, 12, 1447, 0)).day, 15);
    expect(planStatus(plans['sacred-months']!, null, 0, gregorianOf(3, 7, 1448, 0)).day, 3);
    // Outside its season it waits.
    final off = planStatus(plans['last10']!, null, 0, gregorianOf(5, 9, 1448, 0));
    expect(off.active, isFalse);
    expect(off.startsIn, 16);
  });

  test('started by hand, and stopped', () {
    final now = DateTime(2026, 12, 5);
    final s = planStatus(plans['after-ramadan']!, {'started': '2026-12-03', 'done': {}}, 0, now);
    expect((s.active, s.day, s.manual), (true, 3, true));
    expect(planStatus(plans['after-ramadan']!, {'stopped': true, 'done': {}}, 0, now).active, isFalse);
    expect(tasksFor(plans['ramadan-30']!, 2).length, 6 + 3);
  });

  test('year-round plans wait for a start, then run their full length', () {
    final now = DateTime(2026, 12, 5);
    for (final id in ['prayer-21', 'khatma-30', 'adhkar-21', 'deceased-40', 'juz-amma-40']) {
      final p = plans[id]!;
      final idle = planStatus(p, null, 0, now);
      expect((idle.active, idle.startsIn), (false, -1), reason: id);
      expect(planLength(p), p['length'], reason: id);
      final last = planStatus(p, {'started': '2026-12-05', 'done': {}}, 0, now.add(Duration(days: planLength(p) - 1)));
      expect((last.active, last.day), (true, planLength(p)), reason: id);
      expect(planStatus(p, {'started': '2026-12-05', 'done': {}}, 0, now.add(Duration(days: planLength(p)))).active, isFalse, reason: id);
      // Task ids are unique within each day.
      for (var d = 1; d <= planLength(p); d++) {
        final ids = tasksFor(p, d).map((t) => t['id']).toList();
        expect(ids.toSet().length, ids.length, reason: '$id day $d');
      }
    }
  });
}
