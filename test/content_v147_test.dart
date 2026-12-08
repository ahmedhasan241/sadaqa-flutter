import 'package:flutter_test/flutter_test.dart';
import 'package:sadaqa_flutter/data/quran_text.dart';
import 'package:sadaqa_flutter/data/repo.dart';
import 'package:sadaqa_flutter/routes.dart';
import 'package:sadaqa_flutter/screens/ayat_topics.dart';
import 'package:sadaqa_flutter/screens/duas.dart' show searchPlaces;
import 'package:sadaqa_flutter/screens/kaffarat.dart';
import 'package:sadaqa_flutter/screens/mutashabihat.dart';
import 'package:sadaqa_flutter/services/muezzins.dart';
import 'package:sadaqa_flutter/services/reciters.dart';

/// v1.47: «النار في القرآن», «التوبة في القرآن», «العلم في القرآن», «الكفارات» and 10 more «هل تعلم؟» facts.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final fresh = [narBook, tawbaBook, ilmBook];

  for (final (book, route, n) in [(narBook, '/nar', 59), (tawbaBook, '/tawba', 58), (ilmBook, '/ilm', 60)]) {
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
      expect('${kick['text']}', isNot(startsWith('۞')));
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
        expect('${it['body']}', isNot(matches(RegExp('[0-9]'))), reason: '$id: Arabic digits only');
        expect('${it['title']}'.length, lessThanOrEqualTo(28), reason: '$id: one line');
        final r = (it['ayat'] as List).cast<int>();
        expect(r[2] - r[1], inInclusiveRange(0, 4), reason: '$id');
        final all = [for (var a = r[1]; a <= r[2]; a++) text['${r[0]}:$a']];
        expect(all, everyElement(isNotNull), reason: '$id');
        expect(mutashKey(all.join(' ')), contains(mutashKey('${it['w']}')), reason: '$id');
        final inside = r[0] == kick['s'] && (kick['a'] as int) >= r[1] && (kick['a'] as int) <= r[2];
        expect(inside, isFalse, reason: '$id holds the kicker');
        // Every hadith is al-Bukhari's, cited by its number.
        for (final m in RegExp(r'\(رواه ([^)]+)\)').allMatches('${it['body']}')) {
          expect(m.group(1), matches(RegExp(r'^البخاري [٠-٩]+$')), reason: '$id');
        }
      }
      expect((routeFor(route) as AyatTopicsScreen).book, book);
      expect(ayatTopicBooks, contains(book));
      expect(searchPlaces.where((p) => p.$4 == route), hasLength(1));
    });
  }

  test('no ayah of the new books is in any other book', () async {
    final seen = <String, String>{};
    for (final b in [...ayatTopicBooks.where((b) => !fresh.contains(b)), ...fresh]) {
      for (final it in topicItems(await Repo.load(b.data))) {
        final r = (it['ayat'] as List).cast<int>();
        for (var a = r[1]; a <= r[2]; a++) {
          final k = '${r[0]}:$a';
          if (fresh.contains(b)) expect(seen[k], isNull, reason: '$k is in ${seen[k]} and ${b.data}:${it['id']}');
          seen.putIfAbsent(k, () => '${b.data}:${it['id']}');
        }
      }
    }
  });

  test('22 books, and «اختبار شامل» draws from the new ones too', () async {
    expect(ayatTopicBooks.length, greaterThanOrEqualTo(22));
    expect(ayatTopicBooks.map((b) => b.data).toSet().length, ayatTopicBooks.length);
    expect(ayatTopicBooks.map((b) => b.readKey).toSet().length, ayatTopicBooks.length);
    final all = await allTopicItems();
    for (final b in ['nar', 'tawba', 'ilm']) {
      expect(all.any((it) => '${it['g']}'.startsWith('$b:')), isTrue, reason: b);
    }
    final quiz = searchPlaces.firstWhere((p) => p.$4 == '/ayat-quiz');
    expect(quiz.$2, allOf(contains('النار'), contains('التوبه'), contains('العلم')));
  });

  test('«الكفارات»: each expiation is whole and its proof is real', () async {
    expect(routeFor('/kaffarat'), isA<KaffaratScreen>());
    final p = searchPlaces.where((p) => p.$4 == '/kaffarat');
    expect(p, hasLength(1));
    expect(p.single.$2, allOf(contains('كفاره'), contains('يمين'), contains('فديه')));

    final d = await Repo.load('kaffarat') as Map;
    await QuranText.load();
    final text = QuranText.text!;
    final items = (d['items'] as List).cast<Map>();
    expect(items.map((x) => x['id']), ['yamin', 'nadhr', 'ramadan', 'zihar', 'qatl', 'adha', 'fidya']);
    for (final it in items) {
      final id = it['id'];
      for (final k in ['title', 'summary', 'when']) {
        expect('${it[k]}', isNotEmpty, reason: '$id $k');
        expect('${it[k]}', isNot(contains('·')), reason: '$id $k');
      }
      expect('${it['summary']}'.length, lessThanOrEqualTo(40), reason: '$id: one line');
      expect(['tartib', 'takhyir', 'one'], contains(it['kind']), reason: '$id');
      expect(it['steps'] as List, isNotEmpty, reason: '$id');
      final ayat = it['ayat'] as List?;
      final hadith = (it['hadith'] as List).cast<Map>();
      expect(ayat != null || hadith.isNotEmpty, isTrue, reason: '$id has a proof');
      if (ayat != null) {
        for (var a = ayat[1] as int; a <= (ayat[2] as int); a++) {
          expect(text['${ayat[0]}:$a'], isNotNull, reason: '$id ${ayat[0]}:$a');
        }
      }
      for (final h in hadith) {
        expect('${h['ref']}', matches(RegExp(r'^رواه (البخاري|مسلم) [٠-٩]+$')), reason: '$id');
      }
      final poor = it['poor'] as int;
      expect(poor, greaterThanOrEqualTo(0));
      if (poor > 0) expect('${it['countLabel']}', isNotEmpty, reason: '$id');
    }
    int poorOf(String id) => items.firstWhere((x) => x['id'] == id)['poor'] as int;
    expect([poorOf('yamin'), poorOf('nadhr'), poorOf('ramadan'), poorOf('zihar'), poorOf('qatl'), poorOf('adha'), poorOf('fidya')], [10, 10, 60, 60, 0, 6, 1]);
    // The ayat that name the expiations.
    final key = mutashKey;
    String ayah(int s, int a) => key(text['$s:$a']!);
    expect(ayah(5, 89), allOf(contains(key('إطعام عشرة مسكين')), contains(key('فصيام ثلثة أيام'))));
    expect(ayah(58, 4), contains(key('فإطعام ستين مسكينا')));
    expect(ayah(4, 92), contains(key('فصيام شهرين متتابعين')));
    expect(ayah(2, 196), contains(key('ففدية من صيام أو صدقة أو نسك')));
    expect(ayah(2, 184), contains(key('فدية طعام مسكين')));
  });

  test('12 more channels, none twice', () async {
    final groups = ((await Repo.load('channels'))['CHANNEL_GROUPS'] as List).cast<Map>();
    final ids = [for (final g in groups) for (final c in (g['channels'] as List).cast<Map>()) '${c['id']}'];
    expect(ids.length, greaterThanOrEqualTo(349));
    expect(ids.toSet().length, ids.length);
    for (final id in [
      'UCMGDLFraL8ysEwI0ohEohNg', 'UCx3cPEqZe5CX7E1XAbmNFHQ', 'UCDlHNz7RAK0vAl5eIKNxrjg', 'UCXlvqzHcw8MmobI_z1HFArg',
      'UCEtkkIrATwWC_YV9XIGDWCw', 'UCwNtr_FdmLNWvZc8TOjahbA', 'UCEVCWxhbJVRx1ZHTI0NhKKg', 'UCR9xpxWO8Qi_qmrylL9p1PA',
      'UC3MZhcYeLI-jTWhsy4ktuVQ', 'UCdQJqSVq5tROpWBEwFKQa8Q', 'UCkZd6pP1enwJMazWH-bxFKA', 'UC0ejPCR_yMqnFUt43rXSGcQ',
    ]) {
      expect(ids, contains(id));
    }
    // Left out: a kids channel with a sectarian lean and clickbait titles, and a channel run by a student, not the sheikh.
    expect(ids, isNot(anyOf(contains('UCF_3yXu5rVcWPrRggtlocJw'), contains('UCp0ivuQ95dmTrkElsOkiBUQ'))));
  });

  test('12 more reciters in 18 sets, every set nearly whole', () async {
    final reciters = await extraReciters();
    expect(reciters.length, greaterThanOrEqualTo(159));
    expect(reciters.map((r) => r.name).toSet().length, reciters.length);
    expect(reciters.map((r) => r.id).toSet().length, reciters.length);
    List<String> riwayat(String name) => reciters.firstWhere((r) => r.name == name).moshaf.map((m) => m.name.split(' - ').first).toList();
    expect(riwayat('هاني رضوان'), unorderedEquals(['حفص عن عاصم', 'الدوري عن الكسائي', 'البزي عن ابن كثير']));
    expect(riwayat('أحمد نصر الله'), unorderedEquals(['حفص عن عاصم', 'الدوري عن الكسائي']));
    expect(riwayat('إسلام عاطف'), ['ابن وردان عن أبي جعفر']);
    expect(riwayat('السعيد حسن غانم'), unorderedEquals(['الدوري عن أبي عمرو', 'رويس وروح عن يعقوب']));
    expect(riwayat('كمال المروش المغربي'), ['خلاد عن حمزة']);
    expect(riwayat('محمد عقبة الأزهري'), ['خلف عن حمزة']);
    expect(riwayat('إسماعيل بن إبراهيم الزكي'), unorderedEquals(['حفص عن عاصم', 'ورش عن نافع من طريق أبي بكر الأصبهاني']));
    expect(riwayat('عبد العزيز محمد سويلم'), ['ورش عن نافع']);
    expect(riwayat('حمزة محمد الحبشي'), ['قالون عن نافع']);
    expect(riwayat('أبو بكر علي أحمد الظبي'), unorderedEquals(['حفص عن عاصم', 'ورش عن نافع']));
    expect(riwayat('أحمد الهادي العالم'), ['قالون عن نافع']);
    expect(riwayat('أبو بكر عطية عبد المتعال حجاجي'), ['البزي عن ابن كثير']);
    final fresh = reciters.skip(147).toList();
    expect(fresh, hasLength(greaterThanOrEqualTo(12)));
    for (final r in fresh) {
      expect(r.id, startsWith('x-'), reason: r.name);
      for (final m in r.moshaf) {
        expect(m.surahs.length, greaterThanOrEqualTo(110), reason: '${r.name} ${m.name}');
        expect(m.url(m.surahs.first), startsWith('https://archive.org/download/'), reason: '${r.name} ${m.name}');
      }
    }
    // Left out: a Taraweeh recording and a set whose riwaya conflicts with the catalogue.
    expect(reciters.where((r) => r.name.contains('الأطرش')), isEmpty);
  });

  test('18 more muezzins, none twice, each in a known region', () async {
    final muezzins = await Muezzins.all();
    expect(muezzins.length, greaterThanOrEqualTo(129), reason: 'the built-in adhan + 128');
    expect(muezzins.map((m) => m.id).toSet().length, muezzins.length);
    expect(muezzins.map((m) => m.url).toSet().length, muezzins.length);
    final fajr = muezzins.map((m) => m.fajrUrl).whereType<String>().toList();
    expect(fajr.toSet().length, fajr.length);
    for (final m in muezzins.where((m) => !m.bundled)) {
      expect(['haramain', 'gulf', 'egypt', 'sham', 'turkey', 'maghreb', 'other'], contains(m.region), reason: m.id);
      expect(m.url, startsWith('https://'), reason: m.id);
      expect(m.seconds, inInclusiveRange(60, 420), reason: m.id);
    }
    Muezzin by(String id) => muezzins.firstWhere((m) => m.id == id);
    for (final id in [
      'omar-sunbul', 'mohammed-al-omari', 'turki-al-hasani', 'abdullah-al-haneeni', 'osama-al-akhdar', 'ahmad-afifi',
      'muhammad-majid-hakim', 'ahmad-basnawi', 'taha-al-fashni', 'abdel-fattah-al-shashai', 'ragheb-ghalwash',
      'shahat-muhammad-anwar', 'mahmoud-abdel-hakam', 'ibrahim-jabr', 'bilal-abu-al-dhabaat', 'hassan-salah-baalul',
      'anwar-duman', 'muhammad-hamoud',
    ]) {
      expect(by(id).nameAr, isNotEmpty, reason: id);
    }
    expect(by('omar-sunbul').fajrUrl, isNotNull);
    expect(by('ragheb-ghalwash').low, isTrue);
    // Left out: a 63-second narrow-band recording, and a first-Fajr copy saved through a video downloader.
    expect(muezzins.where((m) => m.id == 'abdullah-al-ghoriri'), isEmpty);
    expect(by('osama-al-akhdar').fajrUrl, isNull);
  });

  test('10 more «هل تعلم؟» facts, and the counts they give hold', () async {
    final d = await Repo.load('did_you_know');
    final facts = (d['FACTS'] as List).cast<Map>();
    expect(facts.length, greaterThanOrEqualTo(297));
    expect(facts.map((f) => f['id']).toSet().length, facts.length);
    for (var k = 115; k <= 124; k++) {
      final f = facts.where((f) => f['id'] == 'q$k');
      expect(f, hasLength(1), reason: 'q$k');
      expect(f.single['c'], 'quran');
      expect('${f.single['source']}', isNotEmpty);
      expect('${f.single['text']}', isNot(contains('·')));
    }
    await QuranText.load();
    final ayat = [
      for (final t in QuranText.text!.values) [for (final w in t.split(' ')) mutashKey(w)]..removeWhere((w) => w.isEmpty),
    ];
    final all = ayat.expand((w) => w).toList();
    int run(List<RegExp> rs) => [
          for (final w in ayat)
            for (var i = 0; i + rs.length <= w.length; i++)
              if ([for (var k = 0; k < rs.length; k++) rs[k].hasMatch(w[i + k])].every((x) => x)) 1,
        ].length;
    int count(RegExp r) => all.where(r.hasMatch).length;
    expect(count(RegExp(r'^[وفبل]?جهنم$')), 77);
    expect(count(RegExp(r'^[وفبل]?سقر$')), 4);
    expect(count(RegExp(r'^[وفبل]?لظي$')), 1);
    expect(count(RegExp(r'^[وفبل]?(ال)?حطمه$')), 2);
    expect(count(RegExp(r'^[وفبل]?(ال)?هاويه$')), 1);
    expect(run([RegExp(r'^سبعه$'), RegExp(r'^ابوب$')]), 1);
    expect(run([RegExp(r'^[وف]?ادخلوا$'), RegExp(r'^ابوب$'), RegExp(r'^جهنم$')]), 3);
    expect(count(RegExp(r'^[وفبل]?(ال)?تواب(ا)?$')), 11);
    expect(run([RegExp(r'^(ال)?تواب(ا)?$'), RegExp(r'^(ال)?رحيم(ا)?$')]), 9);
    expect(count(RegExp(r'^(ال)?توبين$')), 1);
    expect(run([RegExp(r'^[وف]?توبوا$'), RegExp(r'^الي$'), RegExp(r'^الله$')]), 2);
    expect(run([RegExp(r'^انما$'), RegExp(r'^يخشي$'), RegExp(r'^الله$'), RegExp(r'^من$'), RegExp(r'^عباده$'), RegExp(r'^العلموا$')]), 1);
    expect(count(RegExp(r'^(ال)?علموا$')), 3); // العلماء، علماء بني إسرائيل، and the verb «علموا» in al-Baqara 102
    expect(run([RegExp(r'^زدني$'), RegExp(r'^علما$')]), 1);
    expect(run([RegExp(r'^اكثر$'), RegExp(r'^الناس$'), RegExp(r'^لا$'), RegExp(r'^يعلمون$')]), 11);
    expect(run([RegExp(r'^اكثرهم$'), RegExp(r'^لا$'), RegExp(r'^يعلمون$')]), 15);
  });
}
