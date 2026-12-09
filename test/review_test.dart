import 'package:flutter_test/flutter_test.dart';
import 'package:sadaqa_flutter/services/review.dart';

void main() {
  final now = DateTime(2026, 12, 20);
  String ago(int days) => now.subtract(Duration(days: days)).toIso8601String();

  test('not before enough days of use', () {
    expect(Review.due({}, now), isFalse);
    expect(Review.due({'first': ago(10), 'days': 4}, now), isFalse);
    expect(Review.due({'first': ago(2), 'days': 9}, now), isFalse);
  });

  test('asks once the app is in regular use', () {
    expect(Review.due({'first': ago(10), 'days': 5}, now), isTrue);
  });

  test('waits between asks and stops after three', () {
    expect(Review.due({'first': ago(300), 'days': 50, 'asks': 1, 'askedAt': ago(30)}, now), isFalse);
    expect(Review.due({'first': ago(300), 'days': 50, 'asks': 1, 'askedAt': ago(121)}, now), isTrue);
    expect(Review.due({'first': ago(900), 'days': 200, 'asks': 3, 'askedAt': ago(400)}, now), isFalse);
  });
}
