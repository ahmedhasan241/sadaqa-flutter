import 'package:flutter_test/flutter_test.dart';
import 'package:sadaqa_flutter/util/recite_match.dart';

void main() {
  // 2:3 in the app's plain search text.
  const ayah = 'الذين يؤمنون بالغيب ويقيمون الصلاة ومما رزقناهم ينفقون';
  final target = reciteWords(ayah);

  test('words, pause marks dropped and basmala removed when asked', () {
    expect(target.length, 8);
    expect(reciteWords('ذلك الكتاب لا ريب ۛ فيه ۛ هدى للمتقين').length, 7);
    expect(reciteWords('بسم الله الرحمن الرحيم الم', dropBasmala: true), ['الم']);
    expect(reciteWords('بسم الله الرحمن الرحيم الم').length, 5);
  });

  test('typed words count in order, with or without tashkeel and hamza seats', () {
    expect(matchedWords(target, ''), 0);
    expect(matchedWords(target, 'الذين '), 1);
    expect(matchedWords(target, 'الذين يؤمنون'), 1, reason: 'the second word may still be growing');
    expect(matchedWords(target, 'الَّذِينَ يُؤْمِنُونَ '), 2);
    expect(matchedWords(target, 'الذين يومنون بالغيب '), 3, reason: 'ؤ typed as و');
    expect(matchedWords(target, 'الذين يؤمنون بالغيب ويقيمون الصلاه '), 5, reason: 'ة typed as ه');
    expect(matchedWords(target, 'الذين خطأ بالغيب '), 1);
    expect(matchedWords(target, ayah), 8, reason: 'the last word completes the ayah without a space');
  });

  test('on track while typing', () {
    expect(onTrack(target, 'الذ'), isTrue);
    expect(onTrack(target, 'الذين يؤم'), isTrue);
    expect(onTrack(target, 'الذين يقيم'), isFalse);
    expect(onTrack(target, 'الذينن '), isFalse);
  });
}
