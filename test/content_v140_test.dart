import 'dart:math' as math;
import 'package:flutter_test/flutter_test.dart';
import 'package:sadaqa_flutter/data/repo.dart';
import 'package:sadaqa_flutter/routes.dart';
import 'package:sadaqa_flutter/screens/ayat_topics.dart';
import 'package:sadaqa_flutter/screens/mutashabihat.dart';
import 'package:sadaqa_flutter/screens/prophets.dart' show surahName;
import 'package:sadaqa_flutter/services/muezzins.dart';
import 'package:sadaqa_flutter/services/reciters.dart';

/// v1.40: 17 more reciters (34 recitations), among them محمد كريم راجح in nine riwayat; ad-Duri recitations for
/// four mp3quran reciters; «نداءات للناس»; a quiz on every ayat book; more muezzins and facts.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('more reciters, each recitation with a server and its surahs', () async {
    final all = await extraReciters();
    expect(all.length, greaterThanOrEqualTo(82));
    expect(all.map((r) => r.id).toSet().length, all.length);
    for (final id in ['x-mohammed-karim-rajeh', 'x-ahmed-haddad', 'x-ali-barraq', 'x-jazza-suwailih', 'x-abdulaziz-bin-saleh', 'x-ishaq-danish']) {
      expect(all.any((r) => r.id == id), isTrue, reason: id);
    }
    final rajeh = all.firstWhere((r) => r.id == 'x-mohammed-karim-rajeh');
    expect(rajeh.moshaf.length, 9);
    expect(rajeh.moshaf.map(riwayaOf).toSet().length, 9, reason: 'nine different riwayat');
    for (final r in all) {
      for (final m in r.moshaf.where((m) => m.files == null)) {
        expect(m.server, startsWith('https://'), reason: r.id);
        expect(m.server, endsWith('/'), reason: r.id);
      }
    }
  });

  test('ad-Duri recitations join their mp3quran reciters', () async {
    // v1.41 added other riwayat to `attach`; this test is about the first four ad-Duri ones
    final att = [
      for (final a in await attachedRecitations())
        if ({'62', '193', '161', '256'}.contains(a.$1) && riwayaOf(a.$3) == 'الدوري عن أبي عمرو') a,
    ];
    expect({for (final a in att) a.$1}, {'62', '193', '161', '256'});
    for (final (_, name, m) in att) {
      expect(riwayaOf(m), 'الدوري عن أبي عمرو', reason: name);
      expect(m.server, allOf(startsWith('https://archive.org/download/'), endsWith('/')), reason: name);
      expect(m.surahs.length, greaterThan(100), reason: name);
      expect(sourceName(m.source!), isNotNull, reason: name);
    }

    Reciter hafs(String id, String name) => Reciter(id, name, 'mp3quran', [Moshaf(1, 'حفص عن عاصم - مرتل', 'https://x/', '1,2')]);
    final list = [hafs('62', 'عبدالله عواد الجهني'), hafs('999', 'يوسف بن نوح أحمد')];
    attachRecitations(list, att);
    expect(list[0].moshaf.map(riwayaOf), ['حفص عن عاصم', 'الدوري عن أبي عمرو'], reason: 'by id');
    expect(list[1].moshaf.length, 2, reason: 'by name when the id changed');
    expect(list.where((r) => r.name == 'موسى بلال').single.moshaf.single.source, 'archive', reason: 'missing (offline): shown on its own');
    final n = list.length;
    attachRecitations(list, att);
    expect(list[0].moshaf.length, 2, reason: 'never twice');
    expect(list.length, n);
  });

  test('«نداءات للناس» holds every call to people, Bani Adam, man, the People of the Book and «عبادي»', () async {
    final q = await Repo.quran();
    final d = await Repo.load('nidaa_nas');
    final items = topicItems(d);
    expect(items.length, greaterThanOrEqualTo(44));
    for (final (g, callText, n) in [
      ('nas', 'يَٰٓأَيُّهَا ٱلنَّاسُ', 20),
      ('adam', 'يَٰبَنِىٓ ءَادَمَ', 5),
      ('insan', 'يَٰٓأَيُّهَا ٱلْإِنسَٰنُ', 2),
      ('kitab', 'يَٰٓأَهْلَ ٱلْكِتَٰبِ', 12),
      ('ibad', 'يَٰعِبَادِ', 5),
    ]) {
      // whole words, so «أماني أهل الكتاب» (4:123) is not a call; the last word may go on («يا عبادِيَ»)
      final call = [for (final w in callText.split(' ')) mutashKey(w)];
      final want = <String>[];
      for (final p in q['pages'] as List) {
        for (final a in p as List) {
          final w = [for (final x in '${a[2]}'.split(' ')) mutashKey(x)]..removeWhere((x) => x.isEmpty);
          for (var i = 0; i + call.length <= w.length; i++) {
            var ok = true;
            for (var k = 0; k < call.length; k++) {
              if (!(k == call.length - 1 ? w[i + k].startsWith(call[k]) : w[i + k] == call[k])) ok = false;
            }
            if (ok) want.add('${a[0]}:${a[1]}');
          }
        }
      }
      expect(want.length, n, reason: g);
      expect([for (final it in items.where((x) => x['g'] == g)) '${it['ayat'][0]}:${it['ayat'][1]}'], want, reason: g);
    }
  });

  test('a book quiz: questions on different items, four different choices, the answer among them', () {
    final items = [
      for (var i = 0; i < 12; i++) {'id': 'x$i', 'g': i.isEven ? 'a' : 'b', 'title': 'عنوان $i', 'ayat': [i + 1, 1, 1], 'body': 'معنى'},
    ];
    for (var seed = 0; seed < 30; seed++) {
      final qs = topicQuestions(items, math.Random(seed));
      expect(qs.length, 10);
      expect(qs.map((x) => x.item['id']).toSet().length, 10);
      for (final x in qs) {
        expect(x.options.length, 4);
        expect(x.options.toSet().length, 4);
        expect(x.options, contains(x.answer));
        expect(x.answer, x.bySurah ? surahName((x.item['ayat'] as List)[0] as int) : x.item['title']);
      }
    }
    expect(topicQuestions(items.take(3).toList(), math.Random(1)).length, 3, reason: 'a small book asks fewer');
  });

  test('the new book opens from its route and has its own ticks', () {
    expect((routeFor('/nidaa-nas') as AyatTopicsScreen).book, nasBook);
    expect(ayatTopicBooks, contains(nasBook));
    expect(ayatTopicBooks.map((b) => b.readKey).toSet().length, ayatTopicBooks.length);
  });

  test('more muezzins and «هل تعلم؟» facts', () async {
    final muezzins = await Muezzins.all();
    expect(muezzins.length, greaterThanOrEqualTo(111), reason: 'the built-in adhan + 110');
    expect(muezzins.map((m) => m.url).toSet().length, muezzins.length);
    final facts = ((await Repo.load('did_you_know'))['FACTS'] as List).cast<Map>();
    expect(facts.length, greaterThanOrEqualTo(232));
    expect(facts.map((f) => f['id']).toSet().length, facts.length);
  });
}
