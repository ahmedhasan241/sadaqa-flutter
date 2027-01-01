import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:sadaqa_flutter/services/ayah_clip.dart';
import 'package:sadaqa_flutter/services/ayah_voice.dart';
import 'package:sadaqa_flutter/services/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The mushaf's ayah-by-ayah recitation in any reciter's voice.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('Mishary at first, then whoever is chosen, and the default reciter when he can be followed', () async {
    expect((await AyahVoice.reciter()).folder, 'Alafasy_128kbps');
    final timed = (await allClipReciters()).firstWhere((r) => r.timed);
    await Store.set('reciterChoice', {'reciterId': '1', 'moshafId': timed.read, 'name': timed.name, 'server': timed.server});
    expect((await AyahVoice.reciter()).folder, timed.folder);
    await AyahVoice.choose(clipReciters.first);
    expect((await AyahVoice.reciter()).folder, clipReciters.first.folder);
  });

  test('a surah he did not record says so', () {
    const r = ClipReciter('mq5', 'قارئ', server: 'https://x/', surahs: {1});
    expect(AyahVoice.source(r, 2, 1, surah: 'سورة البقرة'), throwsA(isA<ClipAudioError>()));
  });

  test('only the newest ayat are kept', () {
    final d = Directory.systemTemp.createTempSync('voice');
    for (var i = 0; i < AyahVoice.keep + 5; i++) {
      File('${d.path}/$i.mp3')
        ..writeAsStringSync('x')
        ..setLastModifiedSync(DateTime(2026, 1, 1).add(Duration(minutes: i)));
    }
    AyahVoice.prune(d);
    expect(d.listSync(), hasLength(AyahVoice.keep));
    expect(File('${d.path}/0.mp3').existsSync(), isFalse);
    d.deleteSync(recursive: true);
  });
}
