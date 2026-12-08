import 'package:flutter_test/flutter_test.dart';
import 'package:sadaqa_flutter/data/quran_text.dart';
import 'package:sadaqa_flutter/data/repo.dart';
import 'package:sadaqa_flutter/routes.dart';
import 'package:sadaqa_flutter/screens/ayat_topics.dart';
import 'package:sadaqa_flutter/screens/duas.dart' show searchPlaces;
import 'package:sadaqa_flutter/screens/mawarith.dart';
import 'package:sadaqa_flutter/screens/mutashabihat.dart';
import 'package:sadaqa_flutter/services/reciters.dart';

/// v1.46: «محمد ﷺ في القرآن», «القلوب في القرآن», «الشيطان في القرآن», «حاسبة المواريث» and 10 more
/// «هل تعلم؟» facts. (The inheritance rules themselves are in test/mawarith_test.dart.)
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final (book, route, n) in [(rasulBook, '/rasul', 59), (qulubBook, '/qulub', 60), (shaytanBook, '/shaytan', 55)]) {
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
        expect('${it['body']}', isNot(contains('·')), reason: '$id');
        expect('${it['title']}'.length, lessThanOrEqualTo(28), reason: '$id: one line');
        final r = (it['ayat'] as List).cast<int>();
        expect(r[2] - r[1], inInclusiveRange(0, 4), reason: '$id');
        final all = [for (var a = r[1]; a <= r[2]; a++) text['${r[0]}:$a']];
        expect(all, everyElement(isNotNull), reason: '$id');
        expect(mutashKey(all.join(' ')), contains(mutashKey('${it['w']}')), reason: '$id');
        final inside = r[0] == kick['s'] && (kick['a'] as int) >= r[1] && (kick['a'] as int) <= r[2];
        expect(inside, isFalse, reason: '$id holds the kicker');
      }
      expect((routeFor(route) as AyatTopicsScreen).book, book);
      expect(ayatTopicBooks, contains(book));
      expect(searchPlaces.where((p) => p.$4 == route), hasLength(1));
    });
  }

  test('no ayah of the new books is in any other book', () async {
    final seen = <String, String>{};
    for (final b in ayatTopicBooks) {
      for (final it in topicItems(await Repo.load(b.data))) {
        final r = (it['ayat'] as List).cast<int>();
        for (var a = r[1]; a <= r[2]; a++) {
          final k = '${r[0]}:$a';
          if (b == rasulBook || b == qulubBook || b == shaytanBook) {
            expect(seen[k], isNull, reason: '$k is in ${seen[k]} and ${b.data}:${it['id']}');
          }
          seen.putIfAbsent(k, () => '${b.data}:${it['id']}');
        }
      }
    }
  });

  test('19 books, and «اختبار شامل» draws from the new ones too', () async {
    expect(ayatTopicBooks.length, greaterThanOrEqualTo(19));
    final all = await allTopicItems();
    for (final b in ['rasul', 'qulub', 'shaytan']) {
      expect(all.any((it) => '${it['g']}'.startsWith('$b:')), isTrue, reason: b);
    }
    final quiz = searchPlaces.firstWhere((p) => p.$4 == '/ayat-quiz');
    expect(quiz.$2, allOf(contains('النبي'), contains('القلوب'), contains('الشيطان')));
  });

  test('«حاسبة المواريث» has its route and a place in the search', () {
    expect(routeFor('/mawarith'), isA<MawarithScreen>());
    final p = searchPlaces.where((p) => p.$4 == '/mawarith');
    expect(p, hasLength(1));
    expect(p.single.$2, allOf(contains('ميراث'), contains('تركه'), contains('فرائض')));
  });

  test('10 more «هل تعلم؟» facts, and the counts they give hold', () async {
    final d = await Repo.load('did_you_know');
    final facts = (d['FACTS'] as List).cast<Map>();
    expect(facts.length, greaterThanOrEqualTo(287));
    expect(facts.map((f) => f['id']).toSet().length, facts.length);
    for (var k = 105; k <= 114; k++) {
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
    int pairs(RegExp a, RegExp b) => [for (final w in ayat) for (var i = 0; i + 1 < w.length; i++) if (a.hasMatch(w[i]) && b.hasMatch(w[i + 1])) 1].length;
    int count(RegExp r) => all.where(r.hasMatch).length;
    expect(count(RegExp(r'^محمد$')), 4);
    expect(count(RegExp(r'^احمد$')), 1);
    expect(pairs(RegExp(r'^يايها$'), RegExp(r'^النبي$')), 13);
    expect(pairs(RegExp(r'^يايها$'), RegExp(r'^الرسول$')), 2);
    expect(count(RegExp(r'^و?سرا?جا$')), 4);
    expect(count(RegExp(r'^[وفبل]?(ال|لل)?(قلب|قلوب|قلبين)(ه|ها|هم|هن|هما|كم|كما|نا|ي|ك)?$')), 132);
    expect(pairs(RegExp(r'^بقلب$'), RegExp(r'^سليم$')), 2);
    expect(pairs(RegExp(r'^عليم$'), RegExp(r'^بذات$')), 12);
    expect(count(RegExp(r'ابليس$')), 11);
    expect(count(RegExp(r'^[وفبل]?(ال|لل)?شيطن(ا)?$')), 70);
    expect(count(RegExp(r'^[وفبل]?(ال|لل)?شيطين(هم)?$')), 18);
    expect(pairs(RegExp(r'^خطوت$'), RegExp(r'^الشيطن$')), 5);
    expect(count(RegExp(r'وسوس|وسواس')), 5);
  });

  test('14 more channels, none twice', () async {
    final groups = ((await Repo.load('channels'))['CHANNEL_GROUPS'] as List).cast<Map>();
    final ids = [for (final g in groups) for (final c in (g['channels'] as List).cast<Map>()) '${c['id']}'];
    expect(ids.length, greaterThanOrEqualTo(337));
    expect(ids.toSet().length, ids.length);
    for (final id in [
      'UCwxlxjgxh-qBnAUC-83xY8w', 'UCi4gVEWMnMYSpVWHPZ7kp8w', 'UCkEkLwYu2oiX-ypX0p58m9w', 'UCleHL3J-q13VVmy7_WwFLCw',
      'UCCPE_NXA5wwiLcd3viaNsEg', 'UCaldr_cv_uY7UKfUiRY3l-A', 'UCUUjxYmnm2w81j37dS4OJ2Q', 'UC3e_VIxh-80nkQVnQX4QQtA',
      'UCadTqmOD0_Zj5eMwxHJzsOA', 'UCO3EmdRW24ffSmHOTaPwhhA', 'UCoETJxkpBpS1WP2c2HRnoPQ', 'UCKg2dp4g9Y0VOmciYlwsR7g',
      'UCh6H-0auieN5ItUuOXkMUpA', 'UCa9qP2KdOiWsBzWe6YD2ILw',
    ]) {
      expect(ids, contains(id));
    }
    // Left out: a kids channel whose songs could not be checked, and a channel with sung poetry.
    expect(ids, isNot(anyOf(contains('UC9XCleqguul7HALIYMdE6xw'), contains('UCP5hDyVvdKl1yX3FpfKs55g'))));
  });

  test('9 more reciters in 24 riwayat, every set nearly whole', () async {
    final reciters = await extraReciters();
    expect(reciters.length, greaterThanOrEqualTo(147));
    expect(reciters.map((r) => r.name).toSet().length, reciters.length);
    List<String> riwayat(String name) => reciters.firstWhere((r) => r.name == name).moshaf.map((m) => m.name.split(' - ').first).toList();
    expect(riwayat('عدين شهزاد رحمن'), unorderedEquals(['شعبة عن عاصم', 'ورش عن نافع من طريق الأزرق', 'البزي عن ابن كثير', 'الدوري عن أبي عمرو', 'خلف عن حمزة', 'خلاد عن حمزة']));
    expect(riwayat('محمد بن عمر الجنايني'), unorderedEquals(['حفص عن عاصم', 'قالون عن نافع', 'ورش عن نافع', 'الدوري عن أبي عمرو']));
    expect(riwayat('عبد الله بن صالح العبيد'), unorderedEquals(['ورش عن نافع', 'خلف عن حمزة']));
    expect(riwayat('عثمان الصديقي'), unorderedEquals(['حفص عن عاصم', 'السوسي عن أبي عمرو']));
    expect(riwayat('حازم خليل غريب'), unorderedEquals(['البزي عن ابن كثير', 'قنبل عن ابن كثير']));
    expect(riwayat('ياسر العتبي'), unorderedEquals(['السوسي عن أبي عمرو', 'رويس عن يعقوب']));
    expect(riwayat('أحمد بن مهيوب المجيدي'), unorderedEquals(['حفص عن عاصم', 'قالون عن نافع']));
    expect(riwayat('محمد بن يحيى الطاهر'), unorderedEquals(['قالون عن نافع', 'ابن ذكوان عن ابن عامر']));
    expect(riwayat('رياض عدنان الصعب'), unorderedEquals(['قالون عن نافع', 'البزي عن ابن كثير']));
    final fresh = reciters.where((r) => r.id.startsWith('x-') && reciters.indexOf(r) >= 138).toList();
    expect(fresh, hasLength(greaterThanOrEqualTo(9)));
    for (final r in fresh) {
      for (final m in r.moshaf) {
        expect(m.surahs.length, greaterThanOrEqualTo(110), reason: '${r.name} ${m.name}');
        expect(m.url(m.surahs.first), startsWith('https://archive.org/download/'), reason: '${r.name} ${m.name}');
      }
    }
    // Left out: his Hafs and al-Duri from al-Kisa'i share the same files.
    expect(riwayat('محمد بن يحيى الطاهر'), isNot(contains('حفص عن عاصم')));
    expect(reciters.where((r) => r.name.contains('أحمد عيسى الحبيب')), isEmpty);
  });
}
