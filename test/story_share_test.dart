import 'package:flutter_test/flutter_test.dart';
import 'package:sadaqa_flutter/screens/prophets.dart';

/// v1.62.2: «شارك القصة» sends the story with a link that opens it on the website.
void main() {
  test("a story is shared with its name, summary and its own page on the website", () {
    final text = storyShareText('prophetsRead', {'id': 'nuh', 'name': 'نوح عليه السلام', 'title': 'أول الرسل', 'summary': 'دعا قومه ٩٥٠ عامًا.'});
    expect(text, startsWith('📖 نوح عليه السلام، أول الرسل\n\nدعا قومه ٩٥٠ عامًا.'));
    expect(text, endsWith('https://sadaqa-zeta.vercel.app/prophets/nuh'));
  });

  test('every story set has its page, and an unknown one shares the app', () {
    expect(storyShareText('sahabaRead', {'id': 'zaid', 'name': 'زيد'}), endsWith('/sahaba/zaid'));
    expect(storyShareText('qStoriesRead', {'id': 'kahf', 'name': 'أصحاب الكهف'}), endsWith('/quran-stories/kahf'));
    expect(storyShareText('sunnahStoriesRead', {'id': 'ghar', 'name': 'أصحاب الغار'}), endsWith('/sunnah-stories/ghar'));
    final other = storyShareText('other', {'id': 'x', 'name': 'قصة'});
    expect(other, endsWith('https://sadaqa-zeta.vercel.app'));
    expect(other, isNot(contains('\n\n\n')), reason: 'no empty summary paragraph');
  });
}
