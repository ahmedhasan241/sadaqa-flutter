import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sadaqa_flutter/services/favs.dart';
import 'package:sadaqa_flutter/services/player.dart';
import 'package:sadaqa_flutter/services/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// v1.58: what plays comes back where it stopped when the app is opened again. Until v1.57 the place
/// was read from the player before the sound had loaded (zero) and saved over the real one.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  // No sound in tests: answer just_audio's calls with nothing, so the player stays "not loaded".
  const ch = MethodChannel('com.ryanheise.just_audio.methods');
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(ch, (_) async => {});

  const surah = Track(id: 'r7-2', title: 'البقرة', subtitle: 'القارئ', url: 'https://x/002.mp3', route: '/reciter?id=7');

  Future<void> savedAt(int posMs, {int? durMs}) async {
    SharedPreferences.setMockInitialValues({});
    await Player.stop(); // nothing on the bar from the test before
    await Store.set('lastPlayed', {
      'track': surah.toJson(),
      'queue': [surah.toJson()],
      'pos': posMs,
      if (durMs != null) 'dur': durMs,
      'at': DateTime.now().millisecondsSinceEpoch,
    });
  }

  Future<int> savedPos() async => ((await Store.get<Map?>('lastPlayed', null))!['pos'] as num).toInt();

  test('opening the app puts it back at its place, and keeps that place saved', () async {
    await savedAt(25 * 60 * 1000, durMs: 2 * 3600 * 1000);
    await Player.restore();
    expect(Player.current.value?.id, surah.id);
    expect(Player.position, const Duration(minutes: 25), reason: 'the bar shows where it stopped, not the start');
    expect(Player.duration, const Duration(hours: 2), reason: 'the length is known before it loads, for the seek bar');
    expect(await savedPos(), 25 * 60 * 1000, reason: 'not saved over with zero (the v1.57 bug)');
    expect(await History.resumeAt(surah.id), const Duration(minutes: 25), reason: 'opened again from the list, it goes on too');
  });

  test('±10 seconds and the seek bar move it before it has loaded', () async {
    await savedAt(60 * 1000, durMs: 10 * 60 * 1000);
    await Player.restore();
    await Player.skip(10);
    expect(Player.position, const Duration(seconds: 70));
    await Player.skip(-30);
    expect(Player.position, const Duration(seconds: 40));
    await Player.seek(const Duration(minutes: 5));
    expect(Player.position, const Duration(minutes: 5));
    expect(await savedPos(), 5 * 60 * 1000, reason: 'a move is remembered at once');
    await Player.seek(const Duration(hours: 1));
    expect(Player.position, const Duration(minutes: 10), reason: 'not past the end');
    await Player.skip(-3600);
    expect(Player.position, Duration.zero, reason: 'not before the start');
  });

  test('a place saved before v1.58 (no length) takes the length from the listening history', () async {
    await savedAt(90 * 1000);
    await History.note(surah, const Duration(seconds: 90), const Duration(minutes: 40));
    await Player.restore();
    expect(Player.position, const Duration(seconds: 90));
    expect(Player.duration, const Duration(minutes: 40));
  });

  test('a podcast keeps its cover for the lock screen through saving', () {
    const ep = Track(id: 'ep-1', title: 'حلقة', subtitle: 'بودكاست', url: 'https://x/1.mp3', art: 'https://x/cover.jpg');
    expect(Track.fromJson(ep.toJson()).art, ep.art);
    expect(Track.fromJson(surah.toJson()).art, isNull, reason: 'a surah takes the app mark');
  });
}
