import 'package:flutter_test/flutter_test.dart';
import 'package:sadaqa_flutter/screens/shamail.dart';

/// v1.62.2: a Shamail hadith goes out as an image card that names its chapter and keeps its source.
void main() {
  test('the shared card names the chapter and keeps the source', () {
    final c = shamailShare({'text': 'كان أحسن الناس خلقًا', 'src': 'متفق عليه'}, 'أخلاقه');
    expect(c.label, 'من شمائله ﷺ · أخلاقه');
    expect(c.text, 'كان أحسن الناس خلقًا');
    expect(c.plain, contains('(متفق عليه)'));
    expect(c.plain, contains('sadaqa-zeta.vercel.app'));
  });

  test('without a chapter the label is plain', () {
    expect(shamailShare({'text': 'نص', 'src': 'مصدر'}, null).label, 'من شمائله ﷺ');
  });
}
