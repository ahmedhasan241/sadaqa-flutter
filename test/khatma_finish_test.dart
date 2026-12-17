import 'package:flutter_test/flutter_test.dart';
import 'package:sadaqa_flutter/screens/quran_extra.dart';
import 'package:sadaqa_flutter/services/quran_tools.dart';

/// v1.62.2: a khatma finished by «أنهيت ورد اليوم» on the last day is counted, and can be shared with its days.
void main() {
  final k = {'startedAt': '2026-12-01T21:00:00.000', 'days': 30, 'readTo': 580, 'completed': 2};

  test('reaching the last page counts the khatma once and keeps when', () {
    final n = QuranTools.advanceKhatma(k, pageCount, now: DateTime(2026, 12, 27, 8));
    expect(n['readTo'], pageCount);
    expect(n['completed'], 3);
    expect(n['finishedAt'], startsWith('2026-12-27'));
    expect(QuranTools.khatmaDays(n), 27, reason: 'the first and the last day both count');
    expect(QuranTools.advanceKhatma(n, pageCount)['completed'], 3, reason: 'not counted twice');
    expect(k['completed'], 2, reason: 'the old map is left as it was');
  });

  test('it never goes back, and a khatma not finished has no days', () {
    expect(QuranTools.advanceKhatma(k, 500)['readTo'], 580);
    expect(QuranTools.advanceKhatma(k, 590)['completed'], 2);
    expect(QuranTools.khatmaDays(k), isNull);
  });

  test('the shared card says how long it took', () {
    final n = QuranTools.advanceKhatma(k, pageCount, now: DateTime(2026, 12, 27));
    expect(khatmaShare(n).label, 'أتممتُ ختمة القرآن في ٢٧ يومًا');
    expect(khatmaShare(n).source, contains('ابن ماجه'));
    expect(khatmaShare({...k, 'readTo': pageCount}).label, 'أتممتُ ختمة القرآن الكريم');
  });
}
