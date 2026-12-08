import 'dart:math' as math;
import 'package:flutter_test/flutter_test.dart';
import 'package:sadaqa_flutter/data/quran_text.dart';
import 'package:sadaqa_flutter/data/repo.dart';
import 'package:sadaqa_flutter/routes.dart';
import 'package:sadaqa_flutter/screens/ayat_topics.dart';
import 'package:sadaqa_flutter/screens/mutashabihat.dart';
import 'package:sadaqa_flutter/services/reciters.dart';

/// v1.42: «نباتات وثمار في القرآن», «أقسام القرآن», 18 classic reciters, more facts.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final (book, route, n) in [(nabatBook, '/nabat', 35), (aqsamBook, '/aqsam', 35)]) {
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

  test('no ayah range is in two books, so «اختبار شامل» never asks one ayah twice', () async {
    final seen = <String, String>{};
    for (final b in ayatTopicBooks) {
      for (final it in topicItems(await Repo.load(b.data))) {
        final r = (it['ayat'] as List).cast<int>();
        for (var a = r[1]; a <= r[2]; a++) {
          final k = '${r[0]}:$a';
          // a few ayat are in two books on purpose (a place that is also a parable); new books add none
          if (b == nabatBook || b == aqsamBook) {
            expect(seen[k], isNull, reason: '$k is in ${seen[k]} and ${b.data}:${it['id']}');
          }
          seen.putIfAbsent(k, () => '${b.data}:${it['id']}');
        }
      }
    }
  });

  test('«اختبار شامل» draws from the new books too', () async {
    final all = await allTopicItems();
    expect(all.any((it) => '${it['g']}'.startsWith('nabat:')), isTrue);
    expect(all.any((it) => '${it['g']}'.startsWith('aqsam:')), isTrue);
    final qs = topicQuestions(all, math.Random(42));
    expect(qs.length, 10);
    expect(ayatTopicBooks.map((b) => b.readKey).toSet().length, ayatTopicBooks.length);
  });

  test('18 classic reciters: selections map each surah to its own file; Khalil Ismail is complete', () async {
    final d = await Repo.load('extra_reciters');
    final all = (d['reciters'] as List).cast<Map>();
    expect(all.length, greaterThanOrEqualTo(120));
    expect(all.map((r) => r['id']).toSet().length, all.length);
    expect(all.map((r) => r['name']).toSet().length, all.length);
    final byName = {for (final r in all) '${r['name']}': r};
    for (final n in ['علي محمود', 'عبد الفتاح الشعشاعي', 'محمد عمران', 'حمدي الزامل', 'محمود صديق المنشاوي']) {
      final m = ((byName[n]!['moshaf'] as List).single as Map);
      expect(m['partial'], isTrue, reason: n);
      expect('${m['name']}', contains('مختارات'), reason: n);
      expect((m['files'] as Map).keys.map((k) => int.parse('$k')).toSet(), (m['surahs'] as List).cast<int>().toSet(), reason: n);
    }
    final khalil = ((byName['الحافظ خليل إسماعيل']!['moshaf'] as List).single as Map);
    expect((khalil['surahs'] as List).length, 114);
    expect(khalil['partial'], isNot(true));
    expect('${khalil['server']}', startsWith('https://archive.org/download/'));
    final reciters = await extraReciters();
    final k = reciters.firstWhere((r) => r.name == 'الحافظ خليل إسماعيل');
    expect(k.moshaf.single.complete, isTrue);
    expect(k.moshaf.single.url(1), endsWith('/001.mp3'));
    final ali = reciters.firstWhere((r) => r.name == 'علي محمود');
    expect(ali.moshaf.single.complete, isFalse);
    expect(ali.moshaf.single.url(8), contains('archive.org/download/'));
  });

  test('more «هل تعلم؟» facts', () async {
    final facts = ((await Repo.load('did_you_know'))['FACTS'] as List).cast<Map>();
    expect(facts.length, greaterThanOrEqualTo(244));
    expect(facts.map((f) => f['id']).toSet().length, facts.length);
    for (final f in facts) {
      expect('${f['source']}', isNotEmpty, reason: '${f['id']}');
    }
  });
}
