import 'dart:math' as math;
import 'package:flutter_test/flutter_test.dart';
import 'package:sadaqa_flutter/data/repo.dart';
import 'package:sadaqa_flutter/routes.dart';
import 'package:sadaqa_flutter/screens/tajweed.dart';
import 'package:sadaqa_flutter/services/muezzins.dart';
import 'package:sadaqa_flutter/services/reciters.dart';

/// v1.37: «أحكام التجويد», «قصص من السنة», more reciters, muezzins and channels, the wake adhkar,
/// more «هل تعلم؟» and an ayah for every day of the year.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<Map<String, String>> ayat() async {
    final q = await Repo.quran();
    return {for (final p in q['pages'] as List) for (final a in p as List) '${a[0]}:${a[1]}': '${a[2]}'};
  }

  test('every tajweed lesson is complete and every example is a real word of its ayah', () async {
    final t = await Repo.load('tajweed');
    final groups = {for (final g in t['groups'] as List) g['id']};
    final lessons = (t['lessons'] as List).cast<Map>();
    expect(lessons.length, greaterThanOrEqualTo(30));
    expect(lessons.map((l) => l['id']).toSet().length, lessons.length, reason: 'unique ids');
    expect('${t['sources'] ?? ''}'.trim(), isNotEmpty, reason: 'the books are named');
    final text = await ayat();
    var examples = 0;
    for (final l in lessons) {
      final id = l['id'];
      expect(groups.contains(l['g']), isTrue, reason: '$id: its chapter exists');
      expect('${l['title'] ?? ''}'.trim(), isNotEmpty, reason: '$id: title');
      expect('${l['body'] ?? ''}'.trim().length, greaterThan(40), reason: '$id: body');
      for (final m in (l['matn'] as List? ?? const [])) {
        expect((m as List).length, 2, reason: '$id: a line of the poem has two halves');
        expect('${l['matnSrc'] ?? ''}'.trim(), isNotEmpty, reason: '$id: the poem is named');
      }
      for (final e in [...(l['examples'] as List? ?? const []).cast<Map>(), if (l['ayah'] != null) l['ayah'] as Map]) {
        final ref = '${e['s']}:${e['a']}';
        expect(text[ref], isNotNull, reason: '$id: $ref exists');
        expect('${e['w'] ?? ''}'.trim(), isNotEmpty, reason: '$id: $ref names its word');
        expect(text[ref]!.contains('${e['w']}'), isTrue, reason: '$id: «${e['w']}» is in $ref as written in the mushaf');
        examples++;
      }
      if (l['quiz'] != false) expect((l['examples'] as List? ?? const []).length, greaterThanOrEqualTo(2), reason: '$id: has examples to ask about');
    }
    expect(examples, greaterThanOrEqualTo(90));
  });

  test('the tajweed quiz asks ten different questions with four distinct choices', () async {
    final lessons = ((await Repo.load('tajweed'))['lessons'] as List).cast<Map>();
    for (var seed = 0; seed < 25; seed++) {
      final qs = tajweedQuestions(lessons, math.Random(seed));
      expect(qs.length, 10);
      expect(qs.map((q) => '${q.example['s']}:${q.example['a']}:${q.example['w']}').toSet().length, 10, reason: 'seed $seed');
      for (final q in qs) {
        expect(q.lesson['quiz'] == false, isFalse);
        expect(q.options.length, 4);
        expect(q.options.toSet().length, 4, reason: '${q.options}');
        expect(q.options, contains(q.answer));
        expect(q.answer, tajweedAnswer(q.lesson, q.example));
      }
    }
  });

  test('every story from the Sunnah is sourced, and al-Bukhari numbers open in the reader', () async {
    final s = await Repo.load('sunnah_stories');
    final stories = (s['stories'] as List).cast<Map>();
    expect(stories.length, greaterThanOrEqualTo(25));
    expect(stories.map((x) => x['id']).toSet().length, stories.length, reason: 'unique ids');
    for (final x in stories) {
      final id = x['id'];
      for (final k in ['name', 'summary']) {
        expect('${x[k] ?? ''}'.trim(), isNotEmpty, reason: '$id: $k');
      }
      final sections = (x['sections'] as List).cast<Map>();
      expect(sections, isNotEmpty, reason: '$id: the story is told');
      for (final p in sections) {
        expect('${p['body'] ?? ''}'.trim().length, greaterThan(40), reason: '$id: ${p['title']}');
      }
      final hadith = (x['hadith'] as List).cast<Map>();
      expect(hadith, isNotEmpty, reason: '$id: its hadith');
      for (final h in hadith) {
        expect('${h['text']}'.contains('«'), isTrue, reason: '$id: the words of the hadith are quoted');
        expect('${h['source'] ?? ''}'.trim(), isNotEmpty, reason: '$id: the hadith has its source');
        final b = (h['ref'] as Map?)?['b'];
        if (b != null) {
          expect(b is int && b > 0 && b <= 7563, isTrue, reason: '$id: Bukhari $b');
          expect('${h['source']}', contains('البخاري'), reason: '$id: a Bukhari number goes with al-Bukhari');
        }
      }
      expect((x['lessons'] as List), isNotEmpty, reason: '$id: lessons');
    }
  });

  test('the new screens have routes', () {
    for (final p in ['/tajweed', '/sunnah-stories', '/recite-write', '/baqara', '/muezzins', '/listen']) {
      expect(routeFor(p), isNotNull, reason: p);
    }
  });

  test('more reciters, among them Warsh and Rawh, all from credited sources', () async {
    final all = await extraReciters();
    expect(all.length, greaterThanOrEqualTo(62));
    expect(all.where((r) => r.moshaf.any((m) => m.complete)).length, greaterThanOrEqualTo(30));
    final riwayat = {for (final r in all) for (final m in r.moshaf) riwayaOf(m)};
    expect(riwayat.any((x) => x.contains('ورش')), isTrue, reason: 'Warsh: $riwayat');
    expect(riwayat.any((x) => x.contains('روح')), isTrue, reason: 'Rawh: $riwayat');
    expect(all.where((r) => r.source == 'tvquran').length, greaterThanOrEqualTo(22));
  });

  test('more muezzins, each with a unique id and an https recording', () async {
    final all = await Muezzins.all();
    expect(all.length, greaterThanOrEqualTo(82), reason: 'the built-in adhan + 81');
    expect(all.map((m) => m.id).toSet().length, all.length);
    for (final m in all.where((m) => !m.bundled)) {
      expect(m.url.startsWith('https://'), isTrue, reason: m.id);
      expect(m.source.trim(), isNotEmpty, reason: '${m.id}: credited');
      if (m.fajrUrl != null) expect(m.fajrUrl!.startsWith('https://'), isTrue, reason: '${m.id}: fajr');
    }
  });

  test('channels are real channel ids, listed once', () async {
    final groups = ((await Repo.load('channels'))['CHANNEL_GROUPS'] as List).cast<Map>();
    final ids = <String>[];
    for (final g in groups) {
      final list = (g['channels'] as List).cast<Map>();
      for (final c in list) {
        expect('${c['id']}', matches(RegExp(r'^UC[\w-]{22}$')), reason: '${c['name']}');
        expect('${c['name'] ?? ''}'.trim(), isNotEmpty);
        ids.add('${c['id']}');
      }
    }
    expect(ids.toSet().length, ids.length, reason: 'no channel twice');
    expect(ids.length, greaterThanOrEqualTo(180));
    final kids = groups.firstWhere((g) => '${g['title']}'.contains('للأطفال'));
    expect((kids['channels'] as List).length, greaterThanOrEqualTo(9));
  });

  test('the wake adhkar are sourced', () async {
    final wake = ((await Repo.load('azkar'))['AZKAR'] as List).cast<Map>().firstWhere((a) => a['id'] == 'wake');
    final items = (wake['items'] as List).cast<Map>();
    expect(items.length, greaterThanOrEqualTo(4));
    for (final z in items) {
      expect('${z['text']}'.trim(), isNotEmpty);
      expect('${z['note'] ?? ''}', matches(RegExp('رواه|متفق عليه')), reason: '${z['text']}'.substring(0, 20));
    }
    final text = await ayat();
    expect(items.last['text'], contains(text['3:190']!), reason: 'the last ayat of Al Imran from the mushaf text');
    expect(items.last['text'], contains(text['3:200']!));
  });

  test('more «هل تعلم؟» and an ayah for every day of the year', () async {
    expect(((await Repo.load('did_you_know'))['FACTS'] as List).length, greaterThanOrEqualTo(210));
    final daily = (await Repo.load('daily_ayat'))['DAILY_AYAT'] as List;
    expect(daily.length, greaterThanOrEqualTo(366), reason: 'the home screen picks by day of the year');
    final text = await ayat();
    for (final d in daily) {
      expect(text['${d[0]}:${d[1]}'], isNotNull, reason: '$d');
    }
  });
}
