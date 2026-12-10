import 'package:flutter_test/flutter_test.dart';
import 'package:sadaqa_flutter/services/favs.dart';
import 'package:sadaqa_flutter/services/player.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    Favs.reset();
  });

  test('a heart saves an item once and a second tap takes it out', () async {
    final v = SavedMedia.video('abc', 'درس', 'قناة');
    expect(await Favs.toggle(v), isTrue);
    expect(Favs.has('video', 'abc'), isTrue);
    expect(Favs.of('video').single.title, 'درس');
    Favs.reset();
    await Favs.load();
    expect(Favs.has('video', 'abc'), isTrue, reason: 'kept on the phone');
    expect(await Favs.toggle(v), isFalse);
    expect(Favs.items.value, isEmpty);
  });

  test('a saved surah plays again as the same track', () async {
    const t = Track(id: 'r1-18', title: 'الكهف', subtitle: 'القارئ', url: 'https://x/018.mp3', route: '/reciter?id=1');
    await Favs.toggle(SavedMedia.track(t));
    final back = Favs.of('audio').single.asTrack!;
    expect((back.id, back.url, back.route), (t.id, t.url, t.route));
  });

  test('a long episode goes on from where it stopped; short or finished ones start over', () async {
    const ep = Track(id: 'ep-1', title: 'حلقة', subtitle: '', url: 'u');
    await History.note(ep, const Duration(minutes: 12), const Duration(minutes: 40));
    expect(await History.resumeAt('ep-1'), const Duration(minutes: 12));

    await History.note(ep, const Duration(minutes: 39, seconds: 50), const Duration(minutes: 40));
    expect(await History.resumeAt('ep-1'), isNull, reason: 'finished');

    const clip = Track(id: 'c', title: 'c', subtitle: '', url: 'u');
    await History.note(clip, const Duration(minutes: 1), const Duration(minutes: 2));
    expect(await History.resumeAt('c'), isNull, reason: 'short');
    expect((await History.all()).first['track']['id'], 'c', reason: 'newest first');
  });

  test('radio is not kept in the history', () async {
    await History.note(const Track(id: 'radio-1', title: 'r', subtitle: '', url: 'u'), const Duration(minutes: 5), null);
    expect(await History.all(), isEmpty);
  });
}
