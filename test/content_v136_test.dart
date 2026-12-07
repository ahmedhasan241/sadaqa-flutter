import 'package:flutter_test/flutter_test.dart';
import 'package:sadaqa_flutter/data/repo.dart';
import 'package:sadaqa_flutter/routes.dart';
import 'package:sadaqa_flutter/screens/misc.dart' show nasihaTopics;
import 'package:sadaqa_flutter/services/blessed.dart';
import 'package:sadaqa_flutter/services/prayer.dart';
import 'package:sadaqa_flutter/widgets/daily_cards.dart';

/// v1.36: more advice, «هل تعلم؟», and «أوقات الفضل» with the home cards built on them.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('every advice is complete, sourced and in a named topic', () async {
    final all = (await Repo.nasiha()).cast<Map>();
    expect(all.length, greaterThanOrEqualTo(195));
    expect(all.map((n) => n['id']).toSet().length, all.length, reason: 'unique ids');
    final byTopic = <String, int>{};
    for (final n in all) {
      final id = n['id'];
      expect(nasihaTopics.containsKey(n['topic']), isTrue, reason: '$id: its topic has a name');
      byTopic[n['topic']] = (byTopic[n['topic']] ?? 0) + 1;
      for (final k in ['title', 'body', 'action']) {
        expect('${n[k] ?? ''}'.trim(), isNotEmpty, reason: '$id: $k');
      }
      expect('${n['title']}'.contains('\n'), isFalse, reason: '$id: a title is one line');
      final q = n['quote'] as Map;
      final text = '${q['text']}', source = '${q['source'] ?? ''}';
      expect(source.trim(), isNotEmpty, reason: '$id: the quote has its source');
      if (text.startsWith('﴿')) {
        expect(text.endsWith('﴾'), isTrue, reason: '$id: an ayah is closed');
        expect(source, matches(RegExp(r'^[^\d]+: [٠-٩]+(-[٠-٩]+)?$')), reason: '$id: «السورة: الآية» — $source');
      } else {
        expect(text.contains('«') && text.endsWith('»'), isTrue, reason: '$id: a hadith is quoted');
      }
    }
    for (final t in ['time', 'lisan', 'phone', 'hamm', 'suhba', 'amal', 'ilm', 'sadaqa']) {
      expect(byTopic[t] ?? 0, greaterThanOrEqualTo(8), reason: 'new topic $t');
    }
  });

  test('«هل تعلم؟» facts are sourced and three different ones come each day', () async {
    final d = await Repo.load('did_you_know');
    final cats = {for (final c in d['CATEGORIES'] as List) c['id']};
    final facts = (d['FACTS'] as List).cast<Map>();
    expect(facts.length, greaterThanOrEqualTo(130));
    expect(facts.map((f) => f['id']).toSet().length, facts.length, reason: 'unique ids');
    for (final f in facts) {
      expect(cats.contains(f['c']), isTrue, reason: '${f['id']}: category');
      expect('${f['text']}'.trim().length, greaterThan(20), reason: '${f['id']}: text');
      expect('${f['source'] ?? ''}'.trim(), isNotEmpty, reason: '${f['id']}: source');
    }
    final seen = <Object?>{};
    for (var i = 0; i < 365; i++) {
      final day = DateTime(2027, 1, 1).add(Duration(days: i));
      final three = factsOfDay(facts, day);
      expect(three.length, 3);
      expect(three.map((f) => f['id']).toSet().length, 3, reason: '$day: three different facts');
      seen.addAll(three.map((f) => f['id']));
    }
    expect(seen.length, facts.length, reason: 'a year shows every fact');
  });

  test('every blessed time has its text, evidence and an existing screen', () async {
    final t = await blessedTexts();
    for (final id in blessedIds) {
      final x = t[id];
      expect(x, isNotNull, reason: id);
      for (final k in ['title', 'what', 'text', 'source', 'label']) {
        expect('${x![k] ?? ''}'.trim(), isNotEmpty, reason: '$id: $k');
      }
      expect(routeFor('${x!['route']}'), isNotNull, reason: '$id: ${x['route']}');
      expect((x['colors'] as List).map((c) => hexColor('$c')).length, 2);
      expect('${x['title']}'.contains('\n'), isFalse);
    }
  });

  group('the parts of the day', () {
    const cairoCity = City('القاهرة', 'EG', 30.0444, 31.2357);
    int iq(String k) => k == 'Fajr' ? 25 : 12;

    test('cover Fajr to the next Fajr with no gap, in order, and Friday has its own', () {
      for (var i = 0; i < 7; i++) {
        final day = Prayer.dayFor(cairoCity, DateTime(2026, 12, 7 + i));
        final next = Prayer.dayFor(cairoCity, DateTime(2026, 12, 8 + i));
        final parts = blessedDay(day, next, iqama: iq);
        expect(parts.first.start, day.t['Fajr']);
        expect(parts.last.end, next.t['Fajr']);
        for (var k = 0; k < parts.length; k++) {
          expect(parts[k].end.isAfter(parts[k].start), isTrue, reason: '${parts[k]}');
          if (k > 0) expect(parts[k].start, parts[k - 1].end, reason: 'no gap before ${parts[k]}');
          expect(blessedIds.contains(parts[k].id), isTrue);
        }
        final ids = parts.map((b) => b.id).toSet();
        final friday = day.date.weekday == DateTime.friday;
        expect(ids.contains('jumuahHour'), friday);
        expect(ids.contains('duha'), !friday);
        expect(parts.where((b) => b.id == 'iqama').length, friday ? 4 : 5);
        // The Fajr iqama is the user's 25 minutes; the last third is a third of Maghrib → Fajr.
        expect(parts.first.end.difference(parts.first.start), const Duration(minutes: 25));
        final night = next.t['Fajr']!.difference(day.t['Maghrib']!);
        final third = parts.firstWhere((b) => b.id == 'lastThird');
        expect((third.end.difference(third.start).inSeconds - night.inSeconds / 3).abs(), lessThan(2));
      }
    });

    test('the cycle at a moment holds that moment, also before Fajr', () {
      for (final at in [DateTime(2026, 12, 9, 3, 0), DateTime(2026, 12, 9, 12, 30), DateTime(2026, 12, 9, 23, 59)]) {
        final parts = blessedCycle(cairoCity, at, iqama: iq);
        expect(parts.where((b) => b.covers(at)).length, 1, reason: '$at');
      }
      final night = blessedCycle(cairoCity, DateTime(2026, 12, 9, 3, 30));
      expect(night.firstWhere((b) => b.covers(DateTime(2026, 12, 9, 3, 30))).id, 'lastThird');
    });

    test('never overlap, even with the short summer nights of the north', () {
      const oslo = City('Oslo', 'NO', 59.91, 10.75);
      for (final date in [DateTime(2026, 6, 21), DateTime(2026, 12, 21)]) {
        final day = Prayer.dayFor(oslo, date), next = Prayer.dayFor(oslo, date.add(const Duration(days: 1)));
        final parts = blessedDay(day, next, iqama: (_) => 45);
        for (var k = 1; k < parts.length; k++) {
          expect(parts[k].start.isBefore(parts[k - 1].end), isFalse, reason: '${parts[k]}');
        }
        for (final b in parts) {
          expect(b.end.isAfter(b.start), isTrue);
        }
      }
    });
  });

  test('the countdown reads naturally', () {
    expect(leftLabel(const Duration(seconds: 30)), 'يبقى أقل من دقيقة');
    expect(leftLabel(const Duration(minutes: 12)), 'يبقى ١٢ د');
    expect(leftLabel(const Duration(minutes: 11, seconds: 10)), 'يبقى ١٢ د');
    expect(leftLabel(const Duration(hours: 2)), 'يبقى ٢ س');
    expect(leftLabel(const Duration(hours: 1, minutes: 20)), 'يبقى ١ س ٢٠ د');
  });
}
