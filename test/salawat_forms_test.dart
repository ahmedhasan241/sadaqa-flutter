import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sadaqa_flutter/services/schedule.dart';
import 'package:sadaqa_flutter/services/settings.dart';

void main() {
  final forms = (jsonDecode(File('assets/data/salawat_forms.json').readAsStringSync())['SALAWAT_FORMS'] as List).cast<Map>();

  test('every phrasing of the salawat is word for word from the app\'s own data', () {
    final others = [
      for (final f in Directory('assets/data').listSync().whereType<File>())
        if (f.path.endsWith('.json') && !f.path.endsWith('salawat_forms.json')) f.readAsStringSync(),
    ].join('\n');
    expect(forms.length, greaterThanOrEqualTo(8));
    for (final f in forms.where((f) => f['short'] != true)) {
      expect(others.contains(jsonEncode(f['text']).replaceAll('"', '')), isTrue, reason: f['id'] as String);
    }
    expect({for (final f in forms) f['id']}.length, forms.length);
    // The short reminders are reminders, not a phrasing of the salawat: short, and no source.
    for (final f in forms.where((f) => f['short'] == true)) {
      expect((f['text'] as String).length, lessThan(40));
      expect(f['source'], isNull);
    }
    // The sheikh says only the phrasing his recording has.
    expect(forms.where((f) => f['voice'] != null && f['short'] != true).map((f) => f['text']), ['اللَّهُمَّ صَلِّ وَسَلِّمْ عَلَى نَبِيِّنَا مُحَمَّدٍ']);
  });

  test('the salawat keeps the sound it had with the adhkar before v1.64', () {
    expect(NotifySettings.fromJson({'dhikrSound': 'silent'}).salawatSound, 'silent');
    expect(NotifySettings.fromJson({'dhikrSound': 'chime'}).salawatSound, 'chime');
    expect(NotifySettings.fromJson({'dhikrSound': 'voice'}).salawatSound, 'voice');
    expect(NotifySettings.fromJson({'dhikrSound': 'silent', 'salawatSound': 'voice'}).salawatSound, 'voice');
    final s = NotifySettings.fromJson({});
    expect((s.salawatForms, s.salawatVolume, s.busyMode, s.quietHeadphones), (null, 100, 'silent', true));
    final back = NotifySettings.fromJson(s.toJson()..addAll({'salawatForms': ['short'], 'reminderVolume': 25}));
    expect(back.salawatForms, ['short']);
    expect(back.reminderVolume, 25);
  });

  test('no salawat or adhkar while paused, at prayer time, or at night when so chosen', () {
    final now = DateTime(2026, 12, 18, 10, 0);
    ({List<Planned> plan, List<FillerSlot> filler}) plan({bool night = true, List<(DateTime, DateTime)> hush = const []}) =>
        spaceOut(const [], salawatEvery: 15, dhikrEvery: 30, dhikrNight: true, now: now, dhikrCount: 5, dayOffset: 0, budget: 400, salawatNight: night, hush: hush);
    final all = plan().filler;
    expect(all.any((f) => f.at.hour == 10), isTrue);
    final paused = plan(hush: [(now, now.add(const Duration(hours: 1)))]).filler;
    expect(paused.any((f) => f.at.isBefore(DateTime(2026, 12, 18, 11))), isFalse);
    expect(paused.any((f) => f.at.hour == 11), isTrue);
    final quietNight = plan(night: false).filler.where((f) => f.salawat);
    expect(quietNight.any((f) => f.at.hour >= 23 || f.at.hour < 6), isFalse);
    expect(all.where((f) => f.salawat).any((f) => f.at.hour >= 23 || f.at.hour < 6), isTrue);
  });
}
