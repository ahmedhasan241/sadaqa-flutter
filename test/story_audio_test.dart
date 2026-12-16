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

  test("a Qur'an story is found in the descriptions of episodes titled by number", () async {
    final groups = await http.runWithClient(() => StoryAudio.quranStory('kahf'), () => MockClient((r) async {
          final body = switch (r.url.path) {
            '/api/podcasts' => {
                'items': [
                  {'id': 909, 'title': 'قصص من القرآن'},
                  {'id': 133, 'title': 'برنامج قصص القرآن الجزء الأول - عمرو خالد'},
                ],
              },
            '/api/podcasts/909' => {
                'episodes': [
                  {..._ep(5, 'الحلقة 5', '2025-01-05'), 'description': 'نقف اليوم عند الدروس المستفادة من قصة أصحاب الكهف، الفتية الذين…'},
                  {..._ep(6, 'الحلقة 6', '2025-01-06'), 'description': 'قصة صاحب الجنتين الواردة في سورة الكهف'},
                ],
              },
            '/api/podcasts/133' => {
                'episodes': [
                  {..._ep(10, 'قصص القرآن - الجزء الأول - الحلقة العاشرة', '2024-03-10'), 'description': 'الحلقة العاشرة (10) قصة أصحاب الكهف'},
                ],
              },
            _ => {'episodes': []},
          };
          return http.Response(jsonEncode(body), 200, headers: {'content-type': 'application/json; charset=utf-8'});
        }));
    expect(groups.map((g) => g.series.label), ['قصص من القرآن، إذاعة قطر', 'قصص القرآن لعمرو خالد، الجزء الأول']);
    expect(groups.map((g) => g.episodes.single['id']), [5, 10], reason: '«سورة الكهف» alone is not the story of the cave\'s people');
  });

  test("every Qur'an story has words to find it", () {
    expect(quranStoryWords.length, 20);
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

  // v1.62.1: one series telling two things, two series with one title, and a Companion's other name.
  http.Client catalogue() => MockClient((r) async {
        final body = switch (r.url.path) {
          '/api/podcasts' => {
              'items': [
                {'id': 27, 'title': 'د. طارق السويدان | السيرة النبوية ـ قصص الأنبياء', 'author': 'Dr. Tareq Al Suwaidan'},
                {'id': 20, 'title': 'Noor - ElSira ElNabwyah - Mustafa Hosny - نور - السيرة النبوية - مصطفى حسني'},
                {'id': 5708, 'title': 'السيرة النبوية', 'author': 'غيره'},
                {'id': 22, 'title': 'السيرة النبوية', 'author': 'راغب السرجاني'},
                {'id': 442, 'title': 'صور من حياة الصحابة', 'author': 'Podcast Record'},
                {'id': 5690, 'title': 'صور من حياة الصحابة', 'author': 'الشيخ مصطفى دياب'},
                {'id': 908, 'title': 'صور من حياة الصحابيات', 'author': 'Podcast Record'},
              ],
            },
          '/api/podcasts/27' => {
              'episodes': [
                _ep(271, 'السيرة النبوية 01', '2020-09-09T10:00'),
                _ep(272, 'قصص الأنبياء ـ آدم عليه السلام 1', '2020-09-09T11:00'),
                _ep(273, 'السيرة النبوية 02', '2020-09-09T12:00'),
              ],
            },
          '/api/podcasts/20' => {
              'episodes': [_ep(202, 'Episode 2 - Noor - حلقة 2', '2019-05-02'), _ep(201, 'Episode 1 - Noor - حلقة 1', '2019-05-01')],
            },
          '/api/podcasts/22' => {'episodes': [_ep(221, '١. المقدمة', '2018-01-01')]},
          '/api/podcasts/5708' => {'episodes': [_ep(999, 'ليست هذه', '2018-01-01')]},
          '/api/podcasts/442' => {'episodes': [_ep(4421, 'زيد بن ثابت رضي الله عنه', '2021-01-01')]},
          '/api/podcasts/5690' => {'episodes': [_ep(5691, 'زيد بن ثابت رضي الله عنه – جامع القرآن', '2016-01-01')]},
          '/api/podcasts/908' => {
              'episodes': [
                _ep(9087, 'صور من حياة الصحابيات - الحلقة (7) - الغميصاء بنت ملحان رضي الله عنها', '2022-01-07'),
                _ep(9085, 'صور من حياة الصحابيات - الحلقة (5) - نسيبة المازنية رضي الله عنها', '2022-01-05'),
              ],
            },
          _ => {'episodes': []},
        };
        return http.Response(jsonEncode(body), 200, headers: {'content-type': 'application/json; charset=utf-8'});
      });

  test("a kids' story is told only by the series that tell stories, and not at all when none does", () async {
    final (nuh, fil, hijrah) = await http.runWithClient(
        () async => (await StoryAudio.kidsStory('nuh'), await StoryAudio.kidsStory('fil'), await StoryAudio.kidsStory('hijrah')),
        () => MockClient((r) async {
              final body = switch (r.url.path) {
                '/api/podcasts' => {
                    'items': [
                      {'id': 26, 'title': 'قصص الأنبياء'},
                      {'id': 25, 'title': 'قصص الأنبياء - عثمان الخميس'},
                      {'id': 909, 'title': 'قصص من القرآن'},
                      {'id': 2003, 'title': 'في ذاكرة الإسلام'},
                    ],
                  },
                '/api/podcasts/26' => {'episodes': [_ep(1, 'قصة نوح عليه السلام', '2024-01-01')]},
                '/api/podcasts/25' => {'episodes': [_ep(2, 'نوح عليه السلام - عثمان الخميس', '2023-01-01')]},
                '/api/podcasts/909' => {
                    'episodes': [{..._ep(3, 'الحلقة 22', '2025-01-22'), 'description': 'نسرد هذه المرة قصة أبرهة الحبشي الذي عزم على هدم الكعبة'}],
                  },
                '/api/podcasts/2003' => {'episodes': [_ep(4, 'ابرهة الحبشي وحرب الفيل', '2023-02-01')]},
                _ => {'episodes': []},
              };
              return http.Response(jsonEncode(body), 200, headers: {'content-type': 'application/json; charset=utf-8'});
            }));
    expect(nuh.single.episodes.single['id'], 1, reason: '«حكاية مسموعة» only, not the lessons');
    expect(fil.single.episodes.single['id'], 3);
    expect(hijrah, isEmpty);
  });

  test('a series that tells the Seerah and the prophets gives each only its own episodes', () async {
    final (adam, seerah) = await http.runWithClient(() async => (await StoryAudio.prophet('adam'), await StoryAudio.seerah()), catalogue);
    expect(adam.single.series.label, 'د. طارق السويدان');
    expect(adam.single.episodes.map((e) => e['id']), [272]);
    expect(seerah.map((g) => g.series.label), ['«نور»، مصطفى حسني', 'د. طارق السويدان', 'د. راغب السرجاني']);
    expect(seerah[0].episodes.map((e) => e['id']), [201, 202], reason: 'from the first episode');
    expect(seerah[1].episodes.map((e) => e['id']), [271, 273], reason: 'no prophet in the Seerah');
    expect(seerah[2].episodes.map((e) => e['id']), [221], reason: 'the Seerah by its author, not the other «السيرة النبوية»');
  });

  test('two series with one title are told apart by author, and Companions found by their other names', () async {
    final (zayd, umSulaym, nusayba) = await http.runWithClient(
        () async => (
              await StoryAudio.companion('زيد بن ثابت رضي الله عنه'),
              await StoryAudio.companion('أم سُليم بنت ملحان رضي الله عنها'),
              await StoryAudio.companion('نسيبة بنت كعب (أم عمارة) رضي الله عنها'),
            ),
        catalogue);
    expect(zayd.map((g) => g.series.label), ['صور من حياة الصحابة', 'الشيخ مصطفى دياب']);
    expect(zayd.map((g) => g.episodes.single['id']), [4421, 5691]);
    expect(umSulaym.single.episodes.single['id'], 9087);
    expect(nusayba.single.episodes.single['id'], 9085);
  });
}
