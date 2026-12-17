import 'package:flutter_test/flutter_test.dart';
import 'package:sadaqa_flutter/services/app_update.dart';

void main() {
  test('newer compares dotted versions', () {
    expect(AppUpdate.newer('1.63.0', '1.62.6'), isTrue);
    expect(AppUpdate.newer('1.62.10', '1.62.6'), isTrue);
    expect(AppUpdate.newer('2.0', '1.99.9'), isTrue);
    expect(AppUpdate.newer('1.63.0', '1.63.0'), isFalse);
    expect(AppUpdate.newer('1.62.6', '1.63.0'), isFalse);
  });
}
