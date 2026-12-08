import 'package:flutter_test/flutter_test.dart';
import 'package:sadaqa_flutter/data/quran_text.dart';
import 'package:sadaqa_flutter/data/repo.dart';
import 'package:sadaqa_flutter/routes.dart';
import 'package:sadaqa_flutter/screens/ayat_topics.dart';
import 'package:sadaqa_flutter/screens/mutashabihat.dart';
import 'package:sadaqa_flutter/services/muezzins.dart';

/// v1.39: «أمثال القرآن», «أماكن في القرآن», «نداءات المؤمنين» and «سجدات التلاوة» (ayat shown from the bundled
/// mushaf), more «هل تعلم؟» facts, muezzins and channels.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the shared Quran text has every ayah, its page and juz', () async {
    await QuranText.load();
    expect(QuranText.text!.length, 6236);
    expect(QuranText.page!['1:1'], 1);
    expect(QuranText.page!['114:6'], 604);
    expect(QuranText.juzOf(1, 1), 1);
    expect(QuranText.juzOf(2, 142), 2);
    expect(QuranText.juzOf(78, 1), 30);
    expect(mutashKey('ٱلْقُرْءَانَ'), 'القرءان', reason: 'the key keeps the letters and drops the marks');
  });

  for (final (book, min) in [(amthalBook, 40), (amakinBook, 29), (nidaaBook, 89), (sajdatBook, 15)]) {
    test('${book.title}: every item names real ayat that hold its words', () async {
      final d = await Repo.load(book.data);
      await QuranText.load();
      final text = QuranText.text!;
      final items = topicItems(d);
      final groups = topicGroups(d);
      expect(items.length, greaterThanOrEqualTo(min));
      expect(items.map((x) => x['id']).toSet().length, items.length, reason: 'ids are unique');
      final kick = d['kicker'] as Map;
      expect(kick['text'], text['${kick['s']}:${kick['a']}'], reason: 'the banner ayah is the mushaf text');
      expect('${d['sources']}', isNotEmpty);
      expect('${d['intro']}', isNot(contains('﴿')));
      for (final it in items) {
        final id = it['id'];
        if (groups.isNotEmpty) expect(groups.keys, contains(it['g']), reason: '$id');
        expect('${it['title']}', isNotEmpty, reason: '$id');
        expect('${it['body']}'.length, greaterThan(40), reason: '$id');
        expect('${it['body']} ${it['lesson'] ?? ''}', isNot(contains('﴿')), reason: '$id: ayat are shown from the mushaf, not quoted by hand');
        final r = (it['ayat'] as List).cast<int>();
        expect(r.length, 3, reason: '$id');
        expect(r[2], greaterThanOrEqualTo(r[1]), reason: '$id');
        expect(r[2] - r[1], lessThanOrEqualTo(4), reason: '$id: a few ayat, not a passage');
        final all = [for (var a = r[1]; a <= r[2]; a++) text['${r[0]}:$a']];
        expect(all, everyElement(isNotNull), reason: '$id: $r');
        expect(mutashKey(all.join(' ')), contains(mutashKey('${it['w']}')), reason: '$id: «${it['w']}» is in $r');
        final shown = topicAyatText(it, text);
        expect(shown, startsWith(text['${r[0]}:${r[1]}']!));
        expect(shown, endsWith('﴿${toArDigits(r[2])}﴾'));
      }
    });
  }

  test('«نداءات المؤمنين» are all the calls «يا أيها الذين آمنوا» in the mushaf, in its order', () async {
    final q = await Repo.quran();
    final call = mutashKey('يَٰٓأَيُّهَا ٱلَّذِينَ ءَامَنُوا۟');
    final want = [
      for (final p in q['pages'] as List)
        for (final a in p as List)
          for (var k = 0; k < call.allMatches(mutashKey('${a[2]}')).length; k++) '${a[0]}:${a[1]}',
    ];
    expect(want.length, 89);
    final items = topicItems(await Repo.load('nidaa'));
    expect([for (final it in items) '${it['ayat'][0]}:${it['ayat'][1]}'], want);
    expect(topicGroups(await Repo.load('nidaa')).length, greaterThanOrEqualTo(6));
  });

  test('«سجدات التلاوة» end at the 15 ayat marked ۩ in the mushaf', () async {
    final q = await Repo.quran();
    final items = topicItems(await Repo.load('sajdat'));
    expect([for (final it in items) '${it['ayat'][0]}:${it['ayat'][2]}'], (q['sajdas'] as List).cast<String>());
    await QuranText.load();
    for (final it in items) {
      expect(QuranText.text!['${it['ayat'][0]}:${it['ayat'][2]}'], contains('۩'), reason: '${it['id']}');
    }
    for (final it in items.where((x) => '${x['lesson'] ?? ''}'.contains('«') || '${x['lesson'] ?? ''}'.contains('ﷺ'))) {
      expect('${it['lesson']}', matches(RegExp(r'\(رواه (البخاري|الترمذي) [٠-٩]+')), reason: '${it['id']}: the hadith has its source');
    }
  });

  test('a reference names the surah and the ayat range', () {
    expect(topicRef({'ayat': [2, 17, 18]}), '[البقرة: ١٧–١٨]');
    expect(topicRef({'ayat': [29, 41, 41]}), '[العنكبوت: ٤١]');
    expect(topicAyatText({'ayat': [1, 1, 2]}, {'1:1': 'أ', '1:2': 'ب'}), 'أ ﴿١﴾ ب ﴿٢﴾');
  });

  test('the four books open from their routes', () {
    for (final (p, data) in [('/amthal', 'amthal'), ('/amakin', 'amakin'), ('/nidaa', 'nidaa'), ('/sajdat', 'sajdat')]) {
      expect(routeFor(p), isA<AyatTopicsScreen>(), reason: p);
      expect((routeFor(p) as AyatTopicsScreen).book.data, data);
    }
    expect(ayatTopicBooks.map((b) => b.readKey).toSet().length, ayatTopicBooks.length, reason: 'each keeps its own ticks');
    expect(routeFor('/mutashabihat'), isNotNull);
  });

  test('more «هل تعلم؟» facts, muezzins and channels', () async {
    final facts = ((await Repo.load('did_you_know'))['FACTS'] as List).cast<Map>();
    expect(facts.length, greaterThanOrEqualTo(225));
    expect(facts.map((f) => f['id']).toSet().length, facts.length);
    final muezzins = await Muezzins.all();
    expect(muezzins.length, greaterThanOrEqualTo(103), reason: 'the built-in adhan + 102');
    expect(muezzins.map((m) => m.url).toSet().length, muezzins.length, reason: 'no recording twice');
    final groups = ((await Repo.load('channels'))['CHANNEL_GROUPS'] as List).cast<Map>();
    final ids = [for (final g in groups) for (final c in (g['channels'] as List).cast<Map>()) '${c['id']}'];
    expect(ids.length, greaterThanOrEqualTo(239));
    expect(ids.toSet().length, ids.length);
  });
}

String toArDigits(int n) => '$n'.split('').map((c) => '٠١٢٣٤٥٦٧٨٩'[int.parse(c)]).join();
