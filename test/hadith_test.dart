import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'package:sadaqa_flutter/screens/hadith_reader.dart';
import 'package:sadaqa_flutter/util/search_match.dart';

/// A book whose numbers rise but skip some, read [limit] at a time like the server does.
({List<num> numbers, Future<List<Map>> Function(int) page, List<int> calls}) _book(List<num> numbers, {int limit = 30}) {
  final calls = <int>[];
  return (
    numbers: numbers,
    calls: calls,
    page: (int o) async {
      calls.add(o);
      return [for (final n in numbers.skip(o).take(limit)) {'number': n, 'text': 't$n'}];
    },
  );
}

void main() {
  test('jumping to a number finds it even when the numbering skips', () async {
    final rnd = Random(7);
    final numbers = <int>[];
    var n = 93; // like Sahih Muslim, which starts past its introduction
    while (numbers.length < 3000) {
      numbers.add(n);
      n += rnd.nextInt(10) == 0 ? 2 + rnd.nextInt(40) : 1;
    }
    final b = _book(numbers);
    for (final want in [numbers[0], numbers[1], numbers[400], numbers[1234], numbers[1500], numbers[2990], numbers.last]) {
      b.calls.clear();
      final r = await locateHadith(want, numbers.length, b.page);
      expect(r, isNotNull, reason: '$want');
      expect(r!.items.first['number'], want);
      expect(numbers[r.offset], want);
      expect(b.calls.length, lessThanOrEqualTo(8), reason: 'pages read for $want');
    }
    // Every number in a gap lands on the one after the gap.
    final gap = [for (var i = 1; i < numbers.length; i++) if (numbers[i] - numbers[i - 1] > 2) i].first;
    final r = await locateHadith(numbers[gap] - 1, numbers.length, b.page);
    expect(r!.offset, gap);
  });

  test('a missing number lands on the next one; past the end there is nothing', () async {
    final numbers = [for (var i = 1; i <= 200; i++) if (i % 10 != 0) i]; // 10, 20, … are missing
    final b = _book(numbers);
    final r = await locateHadith(50, numbers.length, b.page);
    expect(r!.items.first['number'], 51);
    expect(numbers[r.offset], 51);
    expect(await locateHadith(1, numbers.length, b.page).then((x) => x!.offset), 0);
    expect(await locateHadith(500, numbers.length, b.page), isNull);
  });

  test('sub-numbers (402.2) do not throw the jump off', () async {
    // Like Sahih al-Bukhari: whole numbers 1…3000 with a sub-number after every 25th.
    final numbers = <num>[for (var i = 1; i <= 3000; i++) ...[i, if (i % 25 == 0) i + 0.2]];
    final b = _book(numbers);
    for (final want in <num>[1, 402, 1000.2, 2999, 3000]) {
      final r = await locateHadith(want, numbers.length, b.page);
      expect(r!.items.first['number'], want);
      expect(numbers[r.offset], want);
    }
  });

  test('only graded, accepted hadiths may be shared as images', () {
    expect(hadithShareable('صحيح'), isTrue);
    expect(hadithShareable('حسن صحيح'), isTrue);
    expect(hadithShareable(null), isFalse);
    expect(hadithShareable('ضعيف'), isFalse);
    expect(hadithShareable('لم يُحكم عليه'), isFalse);
    expect(hadithShareable('موضوع'), isFalse);
  });

  test('marks cover the matched words in vowelled text', () {
    const text = 'قَالَ رَسُولُ اللَّهِ: «الصَّبْرُ ضِيَاءٌ»';
    final r = matchRanges(text, highlightWords('الصبر ضياء'));
    expect(r.length, 2);
    expect(text.substring(r[0].$1, r[0].$2), 'الصَّبْرُ');
    expect(text.substring(r[1].$1, r[1].$2), 'ضِيَاءٌ');
    expect(matchRanges(text, highlightWords('زكاة')), isEmpty);
    // Overlapping words merge into one mark.
    expect(matchRanges('الصابرين', ['صابر', 'ابرين']), [(2, 8)]);
  });
}
