import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sadaqa_flutter/screens/deceased.dart';

void main() {
  final sections = (jsonDecode(File('assets/data/deceased_duas.json').readAsStringSync()) as Map)['sections'] as List;
  List<String> own(String? relation) => [
        for (final s in sectionsFor(sections, relation))
          if (s['forParents'] == true || s['rel'] != null) s['id'] as String,
      ];

  test('each relation gets its own du\'as first and nobody else\'s', () {
    expect(own('أبي'), ['parents']);
    expect(own('والدي الحبيب'), ['parents']);
    expect(own('أختي'), ['siblings']);
    expect(own('زوجتي'), ['spouse']);
    expect(own('ابني'), ['children']);
    expect(own('جدتي'), ['grandparents']);
    expect(own('صديقي'), ['friends']);
    // Cousins and other relatives get the general du'as only.
    expect(own('ابن عمي'), isEmpty);
    expect(own('بنت خالتي'), isEmpty);
    expect(own(null), isEmpty);
    expect(sectionsFor(sections, 'أختي').first['id'], 'siblings');
  });

  test('every du\'a has both forms and no leftover gender token', () {
    for (final s in sections) {
      for (final d in s['duas'] as List) {
        for (final k in ['m', 'f']) {
          expect(d[k], isA<String>());
          expect(RegExp(r'\{(?!n\})').hasMatch(d[k] as String), isFalse, reason: d['title']);
        }
      }
    }
  });
}
