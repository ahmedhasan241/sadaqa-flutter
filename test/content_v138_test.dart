import 'dart:math' as math;
import 'package:flutter_test/flutter_test.dart';
import 'package:sadaqa_flutter/data/repo.dart';
import 'package:sadaqa_flutter/routes.dart';
import 'package:sadaqa_flutter/screens/mutashabihat.dart';
import 'package:sadaqa_flutter/screens/shamail.dart';
import 'package:sadaqa_flutter/services/reciters.dart';

/// v1.38: «المتشابهات اللفظية» with its quiz, «الشمائل المحمدية», more sunnah stories, reciters and channels.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<Map<String, String>> ayat() async {
    final q = await Repo.quran();
    return {for (final p in q['pages'] as List) for (final a in p as List) '${a[0]}:${a[1]}': '${a[2]}'};
  }

  test('every look-alike group has two real ayat or more, in mushaf order', () async {
    final groups = mutashGroups(await Repo.load('mutashabihat'));
    expect(groups.length, greaterThanOrEqualTo(150));
    final text = await ayat();
    final seen = <String>{};
    for (final g in groups) {
      expect(g.length, greaterThanOrEqualTo(2), reason: '$g');
      for (final x in g) {
        final ref = '${x.s}:${x.a}';
        expect(text[ref], isNotNull, reason: ref);
        expect(seen.add(ref), isTrue, reason: '$ref is in one group only');
        for (final a in x.again) {
          expect(text['${x.s}:$a'], isNotNull, reason: '${x.s}:$a');
          expect(mutashKey(text['${x.s}:$a']!.replaceAll(' ', '')), mutashKey(text[ref]!.replaceAll(' ', '')), reason: '${x.s}:$a repeats $ref');
        }
      }
    }
  });

  test('the marks show the words that differ and nothing else', () {
    const a = 'وَإِذْ نَجَّيْنَٰكُم مِّنْ ءَالِ فِرْعَوْنَ يَسُومُونَكُمْ';
    const b = 'وَإِذْ أَنجَيْنَٰكُم مِّنْ ءَالِ فِرْعَوْنَ يَسُومُونَكُمْ';
    expect(mutashMarks(a, b), [false, true, false, false, false, false]);
    expect(mutashMarks(a, a).any((m) => m), isFalse);
    expect(mutashShared(a, b), 5);
    final swaps = mutashSwaps(a, b);
    expect(swaps.length, 1);
    expect(swaps.first.$1, 1);
    expect(swaps.first.$3, 'أَنجَيْنَٰكُم');
    expect(mutashKey('ٱلصَّلَوٰةَ'), mutashKey('الصلوه'));
  });

  test('«أين الفرق؟» asks ten different ayat, each with its answer among distinct choices', () async {
    final groups = mutashGroups(await Repo.load('mutashabihat'));
    final text = await ayat();
    for (final seed in [1, 2, 3]) {
      final qs = mutashQuestions(groups, text, math.Random(seed));
      expect(qs.length, 10);
      expect(qs.map((q) => '${q.ayah.s}:${q.ayah.a}').toSet().length, 10);
      for (final q in qs) {
        final words = text['${q.ayah.s}:${q.ayah.a}']!.split(' ');
        expect(words[q.blank], q.answer);
        expect(q.options, contains(q.answer));
        expect(q.options.length, greaterThanOrEqualTo(2));
        expect(q.options.map(mutashKey).toSet().length, q.options.length, reason: 'no choice twice: ${q.options}');
        for (final o in q.options.where((o) => o != q.answer)) {
          expect(q.from[o], isNotNull, reason: '«$o» says where it comes from');
        }
      }
    }
  });

  test('الشمائل المحمدية: every hadith is quoted with its book and number', () async {
    final d = await Repo.load('shamail');
    final chapters = shamailChapters(d);
    expect(chapters.length, greaterThanOrEqualTo(12));
    expect(chapters.map((c) => c['id']).toSet().length, chapters.length);
    var n = 0;
    for (final c in chapters) {
      final items = shamailItems(c);
      expect(items.length, greaterThanOrEqualTo(3), reason: '${c['title']}');
      expect(shamailIcon(c['icon']), isNotNull);
      for (final it in items) {
        n++;
        expect('${it['text']}', contains('«'), reason: 'the words of the hadith are quoted');
        expect('${it['src']}', matches(RegExp(r'^رواه .*\(\d+\)')), reason: '${it['text']}');
        final b = it['b'];
        if (b != null) {
          expect(b is int && b > 0 && b <= 7563, isTrue);
          expect('${it['src']}', contains('البخاري ($b)'));
        }
      }
    }
    expect(n, greaterThanOrEqualTo(60));
    final text = await ayat();
    final ayah = d['ayah'] as Map;
    expect(ayah['text'], text['${ayah['s']}:${ayah['a']}'], reason: 'the banner ayah is the mushaf text');
    final quoted = RegExp('﴿([^﴾]+)﴾').firstMatch('${d['intro']}')!.group(1)!;
    expect(text['33:21']!.startsWith(quoted), isTrue, reason: 'the intro quotes al-Ahzab 21 as written');
    final day = shamailOfDay(chapters, DateTime(2026, 12, 8));
    expect(shamailOfDay(chapters, DateTime(2026, 12, 8, 23)).$2, same(day.$2), reason: 'one hadith all day');
    expect(shamailOfDay(chapters, DateTime(2026, 12, 9)).$2, isNot(same(day.$2)), reason: 'another tomorrow');
  });

  test('the new sunnah stories are there, their ayat as written in the mushaf', () async {
    final stories = ((await Repo.load('sunnah_stories'))['stories'] as List).cast<Map>();
    expect(stories.length, greaterThanOrEqualTo(34));
    expect(stories.map((s) => s['id']).toSet().length, stories.length);
    final ids = stories.map((s) => s['id']).toSet();
    for (final id in ['ukhdud', 'jassasa', 'hajar', 'sara', 'musa_mawt', 'musa_hajar', 'sulayman_insha', 'nabi_dam']) {
      expect(ids, contains(id));
    }
    final text = await ayat();
    for (final s in stories) {
      for (final a in (s['ayat'] as List? ?? const []).cast<Map>()) {
        expect(a['text'], text['${a['s']}:${a['a']}'], reason: '${s['id']}: ${a['s']}:${a['a']}');
      }
    }
  });

  test('three more reciters and a Warsh recitation for al-Karaani', () async {
    final all = await extraReciters();
    expect(all.length, greaterThanOrEqualTo(65));
    expect(all.map((r) => r.id).toSet().length, all.length);
    final karaani = all.firstWhere((r) => r.id == 'x-abdulaziz-karaani');
    final warsh = karaani.moshaf.where((m) => riwayaOf(m).contains('ورش'));
    expect(warsh, isNotEmpty);
    expect(warsh.first.source, 'tvquran', reason: 'credited to where it comes from');
    for (final id in ['x-said-alqadi', 'x-ahmed-alshafei', 'x-hamdi-altaher']) {
      expect(all.any((r) => r.id == id), isTrue, reason: id);
    }
  });

  test('more channels', () async {
    final groups = ((await Repo.load('channels'))['CHANNEL_GROUPS'] as List).cast<Map>();
    expect(groups.fold<int>(0, (n, g) => n + (g['channels'] as List).length), greaterThanOrEqualTo(210));
  });

  test('the new screens have routes', () {
    for (final p in ['/mutashabihat', '/shamail']) {
      expect(routeFor(p), isNotNull, reason: p);
    }
  });
}
