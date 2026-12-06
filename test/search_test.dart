import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sadaqa_flutter/util/search_match.dart';

typedef _E = ({String title, String body});

void main() {
  test('query words ignore tashkeel, alef forms and the article on longer words', () {
    expect(searchWords('الْمَيِّت'), ['ميت']);
    expect(searchWords('  أدعية   السفر '), ['ادعيه', 'سفر']);
    expect(searchWords('الله'), ['الله']); // short words keep «ال»
    expect(searchWords('و قل'), ['قل']); // one-letter words are dropped
    expect(searchWords('«الصبر»، والصلاة'), ['صبر', 'والصلاه']);
    expect(queryLetters('ا ب'), 2);
    expect(queryLetters('الصبر'), 5);
  });

  test('every word must match; title matches come first', () {
    final all = <_E>[
      (title: 'فضل الذكر', body: 'من فضائل الصبر على البلاء'),
      (title: 'الصبر على البلاء', body: 'نص'),
      (title: 'الشكر', body: 'لا صلة'),
      (title: 'الصبر', body: 'حبس النفس'),
    ];
    String key(_E e) => searchKey('${e.title} ${e.body}');
    final r = findIn(all, searchWords('الصبر'), key: key, title: (e) => searchKey(e.title), phrase: searchKey('الصبر'));
    expect(r.total, 3);
    expect(r.items.map((e) => e.title), ['الصبر على البلاء', 'الصبر', 'فضل الذكر']);
    final two = findIn(all, searchWords('الصبر البلاء'), key: key, title: (e) => searchKey(e.title));
    expect(two.items.map((e) => e.title), ['الصبر على البلاء', 'فضل الذكر']);
    expect(findIn(all, searchWords('زكاة'), key: key).total, 0);
    expect(findIn(all, const [], key: key).total, 0);
  });

  test('duplicates are counted once and the limit keeps the total', () {
    final all = [for (var i = 0; i < 10; i++) 'دعاء السفر $i', 'دعاء السفر 0'];
    final r = findIn(all, searchWords('السفر'), key: searchKey, dedupe: (s) => s, limit: 4);
    expect(r.total, 10);
    expect(r.items.length, 4);
  });

  test('snippets show the matched place in the original (vowelled) text', () {
    const text = 'مقدمة طويلة عن أحكام الطهارة والصلاة والزكاة وغيرها من العبادات، ثم قال: وَالصَّبْرُ ضِيَاءٌ كما في الحديث الصحيح، وبعده كلام آخر كثير.';
    final s = snippetOf(text, searchWords('ضياء'), before: 12, length: 60);
    expect(s, contains('ضِيَاءٌ'));
    expect(s.startsWith('…'), isTrue);
    expect(snippetOf('نص قصير', searchWords('غير موجود')), 'نص قصير');
  });

  test('the whole Quran can be found word by word and by phrase', () {
    final pages = jsonDecode(File('assets/data/quran_search.json').readAsStringSync()) as List;
    final ayat = [for (final p in pages) for (final a in p as List) searchKey(a as String)];
    expect(ayat.length, 6236);
    final kursi = findIn(ayat, searchWords('الحي القيوم'), key: (s) => s, title: (s) => s, phrase: searchKey('الحي القيوم'));
    expect(kursi.total, greaterThanOrEqualTo(2)); // al-Baqarah 255, Al Imran 2
    expect(kursi.items.first, startsWith('الله لا اله الا هو الحي القيوم'));
    // The exact phrase comes first even when other ayat hold the same words.
    final ikhlas = findIn(ayat, searchWords('قُلْ هُوَ ٱللَّهُ أَحَدٌ'), key: (s) => s, title: (s) => s, phrase: searchKey('قُلْ هُوَ ٱللَّهُ أَحَدٌ'));
    // (The search text of each surah's first ayah carries the basmala before it.)
    expect(ikhlas.items.first, endsWith(searchKey('قل هو الله أحد')));
  });

  test('bundled data the search indexes is well formed', () {
    final g = jsonDecode(File('assets/data/glossary.json').readAsStringSync()) as Map;
    final cats = {for (final c in g['CATEGORIES'] as List) c['id']};
    final terms = g['TERMS'] as List;
    expect(terms.length, greaterThanOrEqualTo(150));
    for (final t in terms) {
      expect(cats, contains(t['c']), reason: t['t']);
      expect((t['d'] as String).length, greaterThan(15), reason: t['t']);
    }
    expect({for (final t in terms) t['t']}.length, terms.length, reason: 'terms are unique');
    // Every verse of the day exists in the bundled Quran.
    final q = jsonDecode(File('assets/data/quran.json').readAsStringSync()) as Map;
    final refs = {for (final p in q['pages'] as List) for (final a in p as List) '${a[0]}:${a[1]}'};
    final daily = (jsonDecode(File('assets/data/daily_ayat.json').readAsStringSync()) as Map)['DAILY_AYAT'] as List;
    expect(daily.length, greaterThanOrEqualTo(180));
    for (final d in daily) {
      expect(refs, contains('${d[0]}:${d[1]}'));
    }
    expect({for (final d in daily) '${d[0]}:${d[1]}'}.length, daily.length);
  });
}
