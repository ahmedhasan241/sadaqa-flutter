import 'dart:math' as math;
import 'package:flutter_test/flutter_test.dart';
import 'package:sadaqa_flutter/data/quran_text.dart';
import 'package:sadaqa_flutter/data/repo.dart';
import 'package:sadaqa_flutter/routes.dart';
import 'package:sadaqa_flutter/screens/ayat_topics.dart';
import 'package:sadaqa_flutter/screens/mutashabihat.dart';
import 'package:sadaqa_flutter/services/reciters.dart';
import 'package:sadaqa_flutter/widgets/daily_cards.dart' show wasiyyaOfDay;

/// v1.43: «أسئلة في القرآن», «وصايا القرآن», «نساء في القرآن», «وصية اليوم», 10 reciters and 15 riwayat, 20 channels, more facts.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final (book, route, n) in [(asilaBook, '/asila', 43), (wasayaBook, '/wasaya', 44), (nisaaBook, '/nisaa', 42)]) {
    test('«${book.title}»: every item names real ayat that hold its words', () async {
      final d = await Repo.load(book.data);
      await QuranText.load();
      final text = QuranText.text!;
      final items = topicItems(d);
      final groups = topicGroups(d);
      expect(items.length, greaterThanOrEqualTo(n));
      expect(items.map((x) => x['id']).toSet().length, items.length);
      final kick = d['kicker'] as Map;
      expect(kick['text'], text['${kick['s']}:${kick['a']}']);
      for (final g in groups.keys) {
        expect(items.where((x) => x['g'] == g), isNotEmpty, reason: 'group $g has items');
      }
      for (final it in items) {
        final id = it['id'];
        expect(groups.keys, contains(it['g']), reason: '$id');
        expect('${it['body']}'.length, greaterThan(40), reason: '$id');
        expect('${it['body']}', isNot(contains('﴿')), reason: '$id');
        final r = (it['ayat'] as List).cast<int>();
        expect(r[2] - r[1], inInclusiveRange(0, 4), reason: '$id');
        final all = [for (var a = r[1]; a <= r[2]; a++) text['${r[0]}:$a']];
        expect(all, everyElement(isNotNull), reason: '$id');
        expect(mutashKey(all.join(' ')), contains(mutashKey('${it['w']}')), reason: '$id');
      }
      expect((routeFor(route) as AyatTopicsScreen).book, book);
      expect(ayatTopicBooks, contains(book));
    });
  }

  test('the new books share no ayah with any other book', () async {
    final seen = <String, String>{};
    for (final b in ayatTopicBooks) {
      for (final it in topicItems(await Repo.load(b.data))) {
        final r = (it['ayat'] as List).cast<int>();
        for (var a = r[1]; a <= r[2]; a++) {
          final k = '${r[0]}:$a';
          if (b == asilaBook || b == wasayaBook || b == nisaaBook) {
            expect(seen[k], isNull, reason: '$k is in ${seen[k]} and ${b.data}:${it['id']}');
          }
          seen.putIfAbsent(k, () => '${b.data}:${it['id']}');
        }
      }
    }
  });

  test('«اختبار شامل» draws from the new books too', () async {
    final all = await allTopicItems();
    expect(all.any((it) => '${it['g']}'.startsWith('asila:')), isTrue);
    expect(all.any((it) => '${it['g']}'.startsWith('wasaya:')), isTrue);
    expect(all.any((it) => '${it['g']}'.startsWith('nisaa:')), isTrue);
    expect(topicQuestions(all, math.Random(7)).length, 10);
    expect(ayatTopicBooks.map((b) => b.readKey).toSet().length, ayatTopicBooks.length);
    expect(ayatTopicBooks.map((b) => b.data).toSet().length, ayatTopicBooks.length);
  });

  test('«وصية اليوم» changes every day and shows every commandment before repeating', () async {
    final n = topicItems(await Repo.load(wasayaBook.data)).length;
    final start = DateTime(2027, 2, 1);
    final seen = {for (var k = 0; k < n; k++) wasiyyaOfDay(n, start.add(Duration(days: k)))};
    expect(seen.length, n);
    expect(seen.every((i) => i >= 0 && i < n), isTrue);
    expect(wasiyyaOfDay(0, start), 0);
  });

  test('10 more reciters and 15 more riwayat for mp3quran reciters, each set complete or nearly', () async {
    final reciters = await extraReciters();
    expect(reciters.length, greaterThanOrEqualTo(130));
    expect(reciters.map((r) => r.name).toSet().length, reciters.length);
    final collak = reciters.firstWhere((r) => r.name == 'فاتح تشولاك');
    expect(collak.moshaf.single.url(2), contains('archive.org/download/fatihcollakk/'));
    expect(collak.moshaf.single.surahs.length, 114);
    expect(reciters.firstWhere((r) => r.name == 'يحفظ الشنقيطي').moshaf.single.complete, isTrue);
    final harbawi = reciters.firstWhere((r) => r.name == 'محمد عوض الحرباوي');
    expect(harbawi.moshaf.map((m) => m.name.split(' - ').first), containsAll(['حفص عن عاصم', 'الدوري عن الكسائي']));
    for (final n in ['عبد الحميد احساين', 'سالم ولد محمد الأمين', 'يحفظ الشنقيطي']) {
      expect(reciters.where((r) => r.name == n), hasLength(1), reason: n);
    }
    final attached = await attachedRecitations();
    expect(attached.length, greaterThanOrEqualTo(55));
    final sultani = attached.where((a) => a.$1 == '129').map((a) => a.$3.name.split(' - ').first).toSet();
    expect(sultani, containsAll(['البزي عن ابن كثير', 'أبو الحارث عن الكسائي', 'رويس عن يعقوب', 'روح عن يعقوب']));
    expect(attached.where((a) => a.$1 == '80' && a.$3.name.startsWith('قالون')), hasLength(1));
    // a 113-surah set keeps its exact list, so the missing surah is never offered
    final shimy = attached.firstWhere((a) => a.$1 == '151' && a.$3.name.startsWith('حفص')).$3;
    expect(shimy.surahs.length, 113);
    expect(shimy.surahs, isNot(contains(4)));
  });

  test('290 lesson channels, each once, with a name and what it offers', () async {
    final groups = ((await Repo.load('channels'))['CHANNEL_GROUPS'] as List).cast<Map>();
    final all = [for (final g in groups) ...((g['channels'] as List).cast<Map>())];
    expect(all.length, greaterThanOrEqualTo(290));
    expect(all.map((c) => c['id']).toSet().length, all.length);
    for (final c in all) {
      expect('${c['id']}', matches(RegExp(r'^UC[\w-]{22}$')), reason: '${c['name']}');
      expect('${c['name']}', isNotEmpty);
      expect('${c['about']}', isNotEmpty, reason: '${c['name']}');
    }
  });

  test('more «هل تعلم؟» facts, each with a source', () async {
    final facts = ((await Repo.load('did_you_know'))['FACTS'] as List).cast<Map>();
    expect(facts.length, greaterThanOrEqualTo(257));
    expect(facts.map((f) => f['id']).toSet().length, facts.length);
    for (final id in ['q72', 'q75', 'q79', 'q80', 'q84']) {
      expect(facts.where((f) => f['id'] == id), hasLength(1), reason: id);
    }
    for (final f in facts) {
      expect('${f['source']}', isNotEmpty, reason: '${f['id']}');
    }
  });
}
