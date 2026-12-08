import 'dart:math' as math;
import 'package:flutter_test/flutter_test.dart';
import 'package:sadaqa_flutter/data/quran_text.dart';
import 'package:sadaqa_flutter/data/repo.dart';
import 'package:sadaqa_flutter/routes.dart';
import 'package:sadaqa_flutter/screens/about.dart' show appVersion;
import 'package:sadaqa_flutter/screens/ayat_topics.dart';
import 'package:sadaqa_flutter/screens/changelog.dart';
import 'package:sadaqa_flutter/screens/mutashabihat.dart';
import 'package:sadaqa_flutter/services/reciters.dart';

/// v1.41: «الجديد في غَرْس», «حيوانات في القرآن», a quiz over every ayat book, 20 more reciters and 36 more
/// riwayat for mp3quran reciters, more channels and facts.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('«الجديد في غَرْس» lists every version since 1.33.0, newest first, starting at this one', () async {
    final versions = changelogVersions(await Repo.load('changelog'));
    expect(versions.first['v'], appVersion, reason: 'the newest entry is the version being built');
    expect(versions.last['v'], '1.33.0');
    List<int> parts(Object? v) => '$v'.split('.').map(int.parse).toList();
    for (var i = 1; i < versions.length; i++) {
      final a = parts(versions[i - 1]['v']), b = parts(versions[i]['v']);
      final newer = a[0] != b[0] ? a[0] > b[0] : (a[1] != b[1] ? a[1] > b[1] : a[2] > b[2]);
      expect(newer, isTrue, reason: '${versions[i - 1]['v']} before ${versions[i]['v']}');
      expect(versions[i - 1]['date'].compareTo(versions[i]['date']), greaterThanOrEqualTo(0));
    }
    for (final v in versions) {
      expect(DateTime.tryParse('${v['date']}'), isNotNull, reason: '${v['v']}');
      expect('${v['title']}', isNotEmpty);
      final items = (v['items'] as List).cast<Map>();
      expect(items, isNotEmpty, reason: '${v['v']}');
      for (final it in items) {
        expect('${it['text']}', isNotEmpty);
        if (it['route'] != null) expect(routeFor('${it['route']}'), isNotNull, reason: '${v['v']}: ${it['route']}');
      }
    }
    expect(changelogDate('2026-12-08'), '٨ ديسمبر ٢٠٢٦');
    expect(routeFor('/whats-new'), isA<ChangelogScreen>());
  });

  test('«حيوانات في القرآن»: every item names real ayat that hold its words', () async {
    final d = await Repo.load('hayawan');
    await QuranText.load();
    final text = QuranText.text!;
    final items = topicItems(d);
    final groups = topicGroups(d);
    expect(items.length, greaterThanOrEqualTo(33));
    expect(items.map((x) => x['id']).toSet().length, items.length);
    final kick = d['kicker'] as Map;
    expect(kick['text'], text['${kick['s']}:${kick['a']}']);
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
    final named = [for (final it in items.where((x) => x['g'] == 'suwar')) (it['ayat'] as List)[0]];
    expect(named, [2, 6, 16, 27, 29, 105], reason: 'the six surahs named after animals');
    expect((routeFor('/hayawan') as AyatTopicsScreen).book, hayawanBook);
  });

  test('«اختبار شامل» draws from every book, each group kept inside its book', () async {
    final all = await allTopicItems();
    var n = 0;
    for (final b in ayatTopicBooks) {
      n += topicItems(await Repo.load(b.data)).length;
    }
    expect(all.length, n);
    expect(all.every((it) => ayatTopicBooks.any((b) => '${it['g']}'.startsWith('${b.data}:'))), isTrue);
    final qs = topicQuestions(all, math.Random(7));
    expect(qs.length, 10);
    expect(qs.map((q) => q.item['id']).toSet().length, 10);
    expect(routeFor('/ayat-quiz'), isA<AllTopicsQuizScreen>());
    expect(ayatTopicBooks.map((b) => b.readKey).toSet().length, ayatTopicBooks.length);
    expect(ayatTopicBooks.map((b) => b.readKey), isNot(contains(allTopicsBook.readKey)));
  });

  test('20 more reciters, and 36 recitations in other riwayat for mp3quran reciters', () async {
    final all = await extraReciters();
    expect(all.length, greaterThanOrEqualTo(102));
    expect(all.map((r) => r.id).toSet().length, all.length);
    for (final id in ['x-abdelhakim-abdellatif', 'x-kamel-fashni', 'x-magdy-beltagy', 'x-hussein-khattab', 'x-osama-khayyat', 'x-mounir-modhafar']) {
      expect(all.any((r) => r.id == id), isTrue, reason: id);
    }
    final att = await attachedRecitations();
    expect(att.length, greaterThanOrEqualTo(40));
    for (final (to, name, m) in [for (final r in all) for (final m in r.moshaf) (r.id, r.name, m), ...att]) {
      final s = m.surahs;
      expect(s, isNotEmpty, reason: '$to ${m.name}');
      expect(s.toSet().length, s.length, reason: '$to ${m.name}');
      expect(s.every((n) => n >= 1 && n <= 114), isTrue, reason: '$to ${m.name}');
      if (m.files == null) {
        expect(m.server, allOf(startsWith('https://'), endsWith('/')), reason: '$to $name ${m.name}');
      } else {
        expect(m.files!.keys.toSet(), s.toSet(), reason: 'a file for every surah listed: $to ${m.name}');
        expect(m.files!.values.every((u) => u.startsWith('https://')), isTrue, reason: '$to ${m.name}');
        expect(m.url(s.first), m.files![s.first]);
      }
      expect(sourceName(m.source!), isNotNull, reason: '$to ${m.name}');
    }

    // Yusuf bin Nuh: Hafs on mp3quran, and 17 more riwayat from the archive (ad-Duri since v1.40), each once
    final list = [Reciter('193', 'يوسف بن نوح أحمد', 'mp3quran', [Moshaf(1, 'حفص عن عاصم - مرتل', 'https://x/', '1,2')])];
    attachRecitations(list, att);
    final nuh = list.firstWhere((r) => r.id == '193');
    expect(nuh.moshaf.length, 18);
    expect(nuh.moshaf.map(riwayaOf).toSet().length, nuh.moshaf.length, reason: 'every riwaya once');
    expect(nuh.moshaf.map(riwayaOf), containsAll(['قالون عن نافع', 'روح عن يعقوب', 'إسحاق عن خلف العاشر', 'الدوري عن الكسائي']));
  });

  test('more «هل تعلم؟» facts and channels', () async {
    final facts = ((await Repo.load('did_you_know'))['FACTS'] as List).cast<Map>();
    expect(facts.length, greaterThanOrEqualTo(238));
    expect(facts.map((f) => f['id']).toSet().length, facts.length);
    final groups = ((await Repo.load('channels'))['CHANNEL_GROUPS'] as List).cast<Map>();
    final all = [for (final g in groups) ...(g['channels'] as List).cast<Map>()];
    expect(all.length, greaterThanOrEqualTo(270));
    expect(all.map((c) => c['id']).toSet().length, all.length, reason: 'no channel twice');
    for (final c in all) {
      expect('${c['id']}', matches(RegExp(r'^UC[\w-]{22}$')), reason: '${c['name']}');
      expect('${c['about']}'.length, lessThan(60), reason: '${c['name']}');
    }
  });
}
