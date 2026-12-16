import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sadaqa_flutter/services/story_audio.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map _ep(int id, String title, String at, {bool video = false}) =>
    {'id': id, 'title': title, 'audioUrl': 'https://cdn.example/$id.mp3', 'publishedAt': at, 'podcastId': 26, 'podcastTitle': 'قصص الأنبياء', if (video) 'videoId': 'abc'};

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    StoryAudio.reset();
  });

  test('titles and names compare without tashkeel, honorifics or spelling differences', () {
    expect(storyKey('قصة داوود عليه السلام'), contains(' داود '));
    expect(storyKey('آدَمُ – أبو البشر'), ' ادم ابو البشر ');
    expect(companionKey('عبد الله بن عباس رضي الله عنهما').trim(), 'عبد الله بن عباس');
    expect(companionKey('نسيبة بنت كعب (أم عمارة) رضي الله عنها').trim(), 'نسيبه بنت كعب');
    expect(companionKey('أُبيّ بن كعب رضي الله عنه').trim(), 'ابي بن كعب');
  });

  test('every prophet in the stories but the Prophet ﷺ has words to find him', () {
    const ids = ['adam', 'idris', 'nuh', 'hud', 'salih', 'ibrahim', 'lut', 'ismail', 'ishaq', 'yaqub', 'yusuf', 'ayyub', 'shuayb', 'musa', 'harun', //
      'dhulkifl', 'dawud', 'sulayman', 'ilyas', 'alyasa', 'yunus', 'zakariya', 'yahya', 'isa'];
    expect(prophetWords.keys.toSet(), ids.toSet());
  });

  test("a prophet's episodes: whole words only, oldest first, audio only, every series", () async {
    final asked = <String>[];
    final found = await http.runWithClient(() async {
      final adam = await StoryAudio.prophet('adam');
      final harun = await StoryAudio.prophet('harun');
      final none = await StoryAudio.prophet('muhammad');
      return (adam, harun, none);
    }, () => MockClient((r) async {
          asked.add(r.url.path);
          final body = switch (r.url.path) {
            '/api/podcasts' => {
                'items': [
                  {'id': 26, 'title': 'قصص الأنبياء'},
                  {'id': 25, 'title': 'قصص الأنبياء - عثمان الخميس'},
                ],
              },
            '/api/podcasts/26' => {
                'episodes': [
                  _ep(3, 'قصة آدم وإدريس عليهما السلام', '2024-01-03'),
                  _ep(9, 'علاج الإدمان', '2024-01-09'),
                  _ep(2, 'قصة آدم عليه السلام', '2024-01-02'),
                  _ep(4, 'قصة آدم بالفيديو', '2024-01-04', video: true),
                  _ep(5, 'قصة موسى عليه السلام', '2024-01-05'),
                ],
              },
            '/api/podcasts/25' => {
                'episodes': [_ep(40, 'آدم عليه السلام - عثمان الخميس', '2023-05-01')],
              },
            _ => <String, Object>{},
          };
          return http.Response(jsonEncode(body), 200, headers: {'content-type': 'application/json; charset=utf-8'});
        }));
    final (adam, harun, none) = found;
    expect(adam.map((g) => g.series.label), ['حكاية مسموعة', 'درس الشيخ عثمان الخميس']);
    expect(adam.first.episodes.map((e) => e['id']), [2, 3], reason: 'no «الإدمان», no video, oldest first');
    expect(adam.last.episodes.map((e) => e['id']), [40]);
    expect(harun.first.episodes.map((e) => e['id']), [5], reason: "Harun's story is told with Musa's");
    expect(none, isEmpty);
    expect(asked.where((p) => p == '/api/podcasts/26').length, 1, reason: 'each series is fetched once');
  });

  test('a Companion is found by name in the Companions series', () async {
    final groups = await http.runWithClient(() => StoryAudio.companion('معاذ بن جبل رضي الله عنه'), () => MockClient((r) async {
          final body = switch (r.url.path) {
            '/api/podcasts' => {
                'items': [
                  {'id': 21, 'title': 'Asweyaa - Mustafa Hosny - أسوياء - قصص حياة الصحابة - مصطفى حسني'},
                  {'id': 62, 'title': 'قصص الصحابة للمهندس علاء حامد'},
                ],
              },
            '/api/podcasts/21' => {
                'episodes': [_ep(82, 'الحلقة 82 - معاذ بن جبل ج2- أسوياء', '2020-02-02'), _ep(81, 'الحلقة 81 - معاذ بن جبل ج1- أسوياء', '2020-02-01'), _ep(80, 'الحلقة 80 - مصعب بن عمير ج2', '2020-01-30')],
              },
            '/api/podcasts/62' => {
                'episodes': [_ep(7, 'معاذ بن جبل رضي الله عنه _ إمام العلماء', '2022-03-01')],
              },
            _ => <String, Object>{},
          };
          return http.Response(jsonEncode(body), 200, headers: {'content-type': 'application/json; charset=utf-8'});
        }));
    expect(groups.map((g) => g.episodes.map((e) => e['id']).toList()), [
      [81, 82],
      [7],
    ]);
  });
}
