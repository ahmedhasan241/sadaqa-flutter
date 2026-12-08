import 'dart:math' as math;
import 'package:flutter/widgets.dart' show BuildContext;
import 'package:flutter_test/flutter_test.dart';
import 'package:sadaqa_flutter/data/quran_text.dart';
import 'package:sadaqa_flutter/data/repo.dart';
import 'package:sadaqa_flutter/routes.dart';
import 'package:sadaqa_flutter/screens/ayat_topics.dart';
import 'package:sadaqa_flutter/screens/did_you_know.dart';
import 'package:sadaqa_flutter/screens/mutashabihat.dart';
import 'package:sadaqa_flutter/services/reciters.dart';
import 'package:sadaqa_flutter/widgets/daily_cards.dart' show SunnahOfDayCard, TopicOfDayCard, sunnahOfDay, wasiyyaOfDay;

/// v1.44: «الملائكة في القرآن», «سنن الله في القرآن», «الجنة في القرآن», share as image on every
/// ayat-book page, «هل تعلم؟» from the Quran tab, more facts, «سنة من سنن الله» on the home
/// screen, 17 more channels, and more reciters and riwayat (some sets replaced or relabelled).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final (book, route, n) in [(malaikaBook, '/malaika', 57), (sunanBook, '/sunan', 61), (jannahBook, '/jannah', 52)]) {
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
    });
  }

  test('the kicker of each new book is not one of its items', () async {
    for (final b in [malaikaBook, sunanBook, jannahBook]) {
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
          if (b == malaikaBook || b == sunanBook || b == jannahBook) {
            expect(seen[k], isNull, reason: '$k is in ${seen[k]} and ${b.data}:${it['id']}');
          }
          seen.putIfAbsent(k, () => '${b.data}:${it['id']}');
        }
      }
    }
  });

  test('«اختبار شامل» draws from the new books too', () async {
    final all = await allTopicItems();
    expect(all.any((it) => '${it['g']}'.startsWith('malaika:')), isTrue);
    expect(all.any((it) => '${it['g']}'.startsWith('sunan:')), isTrue);
    expect(all.any((it) => '${it['g']}'.startsWith('jannah:')), isTrue);
    expect(topicQuestions(all, math.Random(11)).length, 10);
    expect(ayatTopicBooks.length, greaterThanOrEqualTo(14));
    expect(ayatTopicBooks.map((b) => b.readKey).toSet().length, ayatTopicBooks.length);
    expect(ayatTopicBooks.map((b) => b.data).toSet().length, ayatTopicBooks.length);
  });

  test('more «هل تعلم؟» facts, and the Quran tab opens them on the Quran section', () async {
    final d = await Repo.load('did_you_know');
    final facts = (d['FACTS'] as List).cast<Map>();
    expect(facts.length, greaterThanOrEqualTo(267));
    expect(facts.map((f) => f['id']).toSet().length, facts.length);
    for (var k = 85; k <= 94; k++) {
      final f = facts.where((f) => f['id'] == 'q$k');
      expect(f, hasLength(1), reason: 'q$k');
      expect(f.single['c'], 'quran');
      expect('${f.single['source']}', isNotEmpty);
    }
    final cats = (d['CATEGORIES'] as List).cast<Map>();
    expect(cats.map((c) => c['id']), contains('quran'));
    expect(const DidYouKnowScreen(category: 'quran').category, 'quran');
    expect(const DidYouKnowScreen().category, isNull);
  });

  test('«سنة من سنن الله» changes every day, shows every law before repeating, and not in step with «وصية اليوم»', () async {
    final n = topicItems(await Repo.load(sunanBook.data)).length;
    final start = DateTime(2027, 2, 1);
    final seen = {for (var k = 0; k < n; k++) sunnahOfDay(n, start.add(Duration(days: k)))};
    expect(seen.length, n);
    expect(seen.every((i) => i >= 0 && i < n), isTrue);
    expect(sunnahOfDay(0, start), 0);
    final both = [for (var k = 0; k < 30; k++) start.add(Duration(days: k))].where((d) => sunnahOfDay(n, d) == wasiyyaOfDay(n, d));
    expect(both.length, lessThan(30));
    final card = const SunnahOfDayCard().build(_FakeContext()) as TopicOfDayCard;
    expect(card.book, sunanBook);
    expect(card.pick, sunnahOfDay);
  });

  test('17 more channels, each listed once', () async {
    final groups = ((await Repo.load('channels'))['CHANNEL_GROUPS'] as List).cast<Map>();
    final ids = [for (final g in groups) for (final c in (g['channels'] as List).cast<Map>()) '${c['id']}'];
    expect(ids.length, greaterThanOrEqualTo(307));
    expect(ids.toSet().length, ids.length);
    for (final id in [
      'UCf1ItETiN1BkvMBiTbA9QWA', 'UCHuCzJAoU-BRytdVjd9odvA', 'UCHfT4um459gkhqsHq89bJrw', 'UC-G8RL7iYJt5L_-7F5bRKLA',
      'UC6yokpGjRm88zVH0BVtXRcw', 'UCoor5pmzicxw98-Y10PYpaw', 'UCgr7jBDh_e08bw7ifVAHb6g', 'UC3QAoXf9GN9xeQYhk-AZbTg',
      'UC0XNCc-DU8J5_ksR-eufPaw', 'UCZvCnnS_3O-HRWd888bKyoA', 'UCuq8YRikg6HOpBQSftIoT8g', 'UCn8lMRYDANs_1yAL3iuw7_g',
      'UCmZ4PxGsEV3mGlOGiUOijwA', 'UCtsN0omQRQ3_XgnLNioqxPQ', 'UCGzdb458mefm-8w-kV_qv6g', 'UCjr67rJYy3mtZgF-hx6lQhA',
      'UCtMkFt57Wqix_dwIB8budSA',
    ]) {
      expect(ids, contains(id));
    }
  });

  test('3 more reciters, 7 more riwayat, cleaner sets for يوسف بن نوح, and two labels put right', () async {
    final reciters = await extraReciters();
    expect(reciters.length, greaterThanOrEqualTo(133));
    expect(reciters.map((r) => r.name).toSet().length, reciters.length);
    final daghoush = reciters.firstWhere((r) => r.name == 'عبد الكريم الدغوش');
    expect(daghoush.moshaf.map((m) => m.name.split(' - ').first), containsAll(['ورش عن نافع', 'حفص عن عاصم']));
    expect(daghoush.moshaf.every((m) => m.surahs.length == 114), isTrue);
    // The Haram khatma 1447 left in v1.45: QuranicAudio already gives the same audio.
    for (final n in ['ختمة المسجد النبوي ١٤٤٥هـ (أئمة المسجد النبوي)']) {
      expect(reciters.firstWhere((r) => r.name == n).moshaf.single.surahs.length, 114, reason: n);
    }
    expect(reciters.where((r) => r.name.contains('سيفيراجيتش')), isEmpty);
    final qarjawi = reciters.firstWhere((r) => r.name == 'إبراهيم القرجاوي');
    expect(qarjawi.moshaf.map((m) => m.name.split(' - ').first),
        containsAll(['روح عن يعقوب', 'حفص عن عاصم', 'السوسي عن أبي عمرو', 'رويس عن يعقوب', 'ابن وردان عن أبي جعفر', 'ابن جماز عن أبي جعفر']));
    // Kantaoui's set is Warsh, and al-Karaani's «Hafs» set (his Warsh again) is gone.
    expect(reciters.firstWhere((r) => r.name.contains('الكنتاوي')).moshaf.single.name, startsWith('ورش'));
    expect(reciters.firstWhere((r) => r.name.contains('الكرعاني')).moshaf.map((m) => m.name), everyElement(startsWith('ورش')));

    final attached = await attachedRecitations();
    expect(attached.length, greaterThanOrEqualTo(57));
    final sufi = attached.where((a) => a.$1 == '64').map((a) => a.$3.name.split(' - ').first).toSet();
    // Abu al-Harith and Shu'ba left in v1.45: QuranicAudio already gives the same audio.
    expect(sufi, contains('الدوري عن الكسائي'));
    final yousef = attached.where((a) => a.$1 == '193').toList();
    expect(yousef.map((a) => a.$3.name).toSet().length, yousef.length);
    for (final r in ['قالون', 'خلاد', 'ابن وردان', 'قنبل', 'ابن ذكوان', 'أبو الحارث']) {
      final m = yousef.firstWhere((a) => a.$3.name.startsWith(r)).$3;
      expect(m.surahs.length, 114, reason: r);
      expect(m.url(1), isNot(contains('Ibn_Nouh_')), reason: r);
    }
    final susi = attached.firstWhere((a) => a.$1 == '39' && a.$3.name.startsWith('السوسي')).$3;
    expect(susi.url(23), contains('alfirdwsiy2018_gt2_201812tttt'));
  });
}

class _FakeContext extends Fake implements BuildContext {}
