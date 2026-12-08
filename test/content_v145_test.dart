import 'package:flutter_test/flutter_test.dart';
import 'package:sadaqa_flutter/data/quran_text.dart';
import 'package:sadaqa_flutter/data/repo.dart';
import 'package:sadaqa_flutter/routes.dart';
import 'package:sadaqa_flutter/screens/ayat_topics.dart';
import 'package:sadaqa_flutter/screens/duas.dart' show searchPlaces;
import 'package:sadaqa_flutter/screens/mutashabihat.dart';
import 'package:sadaqa_flutter/services/reciters.dart';

/// v1.45: «يوم القيامة في القرآن», «آيات الكون في القرآن», «موضوعات القرآن» (every ayat book in one list), more
/// «هل تعلم؟» facts, 17 more channels, 6 more reciters and more riwayat, and three duplicate sets taken out.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final (book, route, n) in [(qiyamaBook, '/qiyama', 90), (kawnBook, '/kawn', 62)]) {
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
        expect('$id', matches(RegExp(r'^[a-z0-9_]+$')), reason: '$id');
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
      expect(searchPlaces.where((p) => p.$4 == route), hasLength(1));
    });
  }

  test('the kicker of each new book is not one of its items', () async {
    for (final b in [qiyamaBook, kawnBook]) {
      final d = await Repo.load(b.data);
      final kick = d['kicker'] as Map;
      for (final it in topicItems(d)) {
        final r = (it['ayat'] as List).cast<int>();
        final inside = r[0] == kick['s'] && (kick['a'] as int) >= r[1] && (kick['a'] as int) <= r[2];
        expect(inside, isFalse, reason: '${b.data}:${it['id']}');
      }
    }
  });

  test('the new books share no ayah with any other book', () async {
    final seen = <String, String>{};
    for (final b in ayatTopicBooks) {
      for (final it in topicItems(await Repo.load(b.data))) {
        final r = (it['ayat'] as List).cast<int>();
        for (var a = r[1]; a <= r[2]; a++) {
          final k = '${r[0]}:$a';
          if (b == qiyamaBook || b == kawnBook) {
            expect(seen[k], isNull, reason: '$k is in ${seen[k]} and ${b.data}:${it['id']}');
          }
          seen.putIfAbsent(k, () => '${b.data}:${it['id']}');
        }
      }
    }
  });

  test('«موضوعات القرآن» lists every book (16 at least), each with its own data, ticks and icon', () async {
    final n = ayatTopicBooks.length;
    expect(n, greaterThanOrEqualTo(16));
    expect(ayatTopicBooks.map((b) => b.readKey).toSet().length, n);
    expect(ayatTopicBooks.map((b) => b.data).toSet().length, n);
    expect(ayatTopicBooks.map((b) => b.icon).toSet().length, n);
    expect(routeFor('/quran-topics'), isA<AyatBooksScreen>());
    expect(searchPlaces.where((p) => p.$4 == '/quran-topics'), hasLength(1));
    for (final b in ayatTopicBooks) {
      expect(topicItems(await Repo.load(b.data)), isNotEmpty, reason: b.data);
    }
  });

  test('«اختبار شامل» draws from the new books too', () async {
    final all = await allTopicItems();
    expect(all.any((it) => '${it['g']}'.startsWith('qiyama:')), isTrue);
    expect(all.any((it) => '${it['g']}'.startsWith('kawn:')), isTrue);
    final quiz = searchPlaces.firstWhere((p) => p.$4 == '/ayat-quiz');
    expect(quiz.$2, allOf(contains('القيامه'), contains('الكون')));
  });
  test('10 more «هل تعلم؟» facts on the Day and the universe, and the counts they give hold', () async {
    final d = await Repo.load('did_you_know');
    final facts = (d['FACTS'] as List).cast<Map>();
    expect(facts.length, greaterThanOrEqualTo(277));
    expect(facts.map((f) => f['id']).toSet().length, facts.length);
    for (var k = 95; k <= 104; k++) {
      final f = facts.where((f) => f['id'] == 'q$k');
      expect(f, hasLength(1), reason: 'q$k');
      expect(f.single['c'], 'quran');
      expect('${f.single['source']}', isNotEmpty);
    }
    await QuranText.load();
    final ayat = [
      for (final t in QuranText.text!.values) [for (final w in t.split(' ')) mutashKey(w)]..removeWhere((w) => w.isEmpty),
    ];
    final all = ayat.expand((w) => w).toList();
    int pairs(RegExp a, String b) => [for (final w in ayat) for (var i = 0; i + 1 < w.length; i++) if (a.hasMatch(w[i]) && w[i + 1] == b) 1].length;
    int count(RegExp r) => all.where(r.hasMatch).length;
    expect(pairs(RegExp(r'^[وفبل]?يوم$'), 'القيمه'), 70);
    expect(count(RegExp(r'^[وف]?يوميذ$')), 70);
    expect(pairs(RegExp(r'^[وفبل]?يوم$'), 'الدين'), 13);
    expect(count(RegExp(r'^[وفبل]?(ال|لل)ساعه$')), 40);
    expect(count(RegExp(r'^[وفب]?(ال)?صور$')), 10);
    expect(count(RegExp(r'موزينه$')), 6);
    expect(count(RegExp(r'^[وفبل]?(ال|لل)?شمس(ا)?$')), 33);
    expect(count(RegExp(r'^[وفبل]?(ال|لل)?قمر(ا)?$')), 27);
    expect(count(RegExp(r'^[و]?(ال)?برزخ(ا)?$')), 3);
    expect(pairs(RegExp(r'^لقوم$'), 'يتفكرون'), 7);
  });
  test('17 more channels, each listed once, and «زاد الحروف» taken out (its cartoons have music)', () async {
    final groups = ((await Repo.load('channels'))['CHANNEL_GROUPS'] as List).cast<Map>();
    final ids = [for (final g in groups) for (final c in (g['channels'] as List).cast<Map>()) '${c['id']}'];
    expect(ids.length, greaterThanOrEqualTo(323));
    expect(ids.toSet().length, ids.length);
    for (final id in [
      'UCyR3fgQzMSftmk_sRsDW3HA', 'UCmOJom_9RLFdwcMqnjYHk2g', 'UCaUx_S01aE6a2e-r0vNpkow', 'UCUrGLC7DvWv5cd0ukegqpjQ',
      'UCNrj2eBHc9kLm1lqJMqdVUA', 'UC59DZiAMakzyJYjED2seg4A', 'UCuzLMz8IVGv3Ma8ZneJYM8g', 'UCrz_EfVlbSfiiLHDrqy_xQA',
      'UCPOhf2e8duW6czbZVW43LVQ', 'UCyNp1005jr4tGglwISPRn4g', 'UCzEyjtHLNQ4goW1dHl7olMA', 'UCMaz_pSsVQsoRYJ2QzLio3w',
      'UC-OmnF8B-amQgTzppOVc5sw', 'UCEghLqhUyMVTe3kjJ1oJ3jA', 'UCTAkYJEo98gRfj4Wpzui95Q', 'UCeBpXTeI3saYTEZBqMIimrA',
      'UCtpe5A1kbvPj_38x-fP0ozw',
    ]) {
      expect(ids, contains(id));
    }
    expect(ids, isNot(contains('UCvr9YT7AwMTxKDqou3e_OUQ')));
  });
  test('6 more reciters, 6 more riwayat, 4 whole sets for يوسف بن نوح, and 3 duplicates of QuranicAudio taken out', () async {
    final reciters = await extraReciters();
    expect(reciters.length, greaterThanOrEqualTo(138));
    expect(reciters.map((r) => r.name).toSet().length, reciters.length);
    List<String> riwayat(String name) => reciters.firstWhere((r) => r.name == name).moshaf.map((m) => m.name.split(' - ').first).toList();
    expect(riwayat('حمزة الجزائري'), ['ورش عن نافع']);
    expect(riwayat('خليل الصغير'), ['حفص عن عاصم']);
    expect(riwayat('أبو يوسف الخرخاشي'), ['قالون عن نافع']);
    expect(riwayat('نبيل حتيم'), containsAll(['حفص عن عاصم', 'شعبة عن عاصم', 'قالون عن نافع', 'هشام عن ابن عامر', 'البزي عن ابن كثير']));
    // Tariq al-Masri's Hafs and Shu'ba are 32 kbps, so only his three clearer sets are in.
    expect(riwayat('طارق محمد المصري'), unorderedEquals(['قالون عن نافع', 'ورش عن نافع من طريق أبي بكر الأصبهاني', 'السوسي عن أبي عمرو']));
    expect(riwayat('شايع التميمي'), unorderedEquals(['حفص عن عاصم', 'شعبة عن عاصم', 'قالون عن نافع']));
    expect(reciters.where((r) => r.name.contains('السوداني')), isEmpty);
    expect(reciters.where((r) => r.name.contains('ختمة الحرم المكي ١٤٤٧')), isEmpty);
    for (final r in reciters.where((r) => ['حمزة الجزائري', 'خليل الصغير', 'أبو يوسف الخرخاشي', 'نبيل حتيم', 'طارق محمد المصري', 'شايع التميمي'].contains(r.name))) {
      for (final m in r.moshaf) {
        expect(m.surahs.length, greaterThanOrEqualTo(100), reason: '${r.name} ${m.name}');
      }
    }

    final attached = await attachedRecitations();
    expect(attached.length, greaterThanOrEqualTo(61));
    Set<String> of(String to) => attached.where((a) => a.$1 == to).map((a) => a.$3.name.split(' - ').first).toSet();
    expect(of('129'), containsAll(['هشام عن ابن عامر', 'ابن وردان عن أبي جعفر', 'ابن جماز عن أبي جعفر']));
    expect(of('11'), contains('حفص عن عاصم'));
    expect(of('286'), containsAll(['ورش عن نافع من طريق الأزرق', 'السوسي عن أبي عمرو']));
    expect(of('64'), isNot(anyOf(contains('أبو الحارث عن الكسائي'), contains('شعبة عن عاصم'))));
    Moshaf yousef(String r) => attached.firstWhere((a) => a.$1 == '193' && a.$3.name.startsWith(r)).$3;
    expect(yousef('روح').surahs.length, 114);
    expect(yousef('روح').url(1), isNot(contains('Ibn_Nouh_14')));
    expect(yousef('السوسي').url(78), isNot(contains('YousefBinNoahAhmad_elsoussi')));
    expect(yousef('الدوري عن أبي عمرو').url(78), isNot(contains('YousefBinNoahAhmad_eldouribnamrou')));
    expect(yousef('الدوري عن الكسائي').url(3), contains('yna-quran.net/14003.mp3'));
  });
}
