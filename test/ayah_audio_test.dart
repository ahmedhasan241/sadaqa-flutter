import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sadaqa_flutter/data/repo.dart';
import 'package:sadaqa_flutter/services/ayah_audio.dart';
import 'package:sadaqa_flutter/services/ayah_clip.dart';

/// A constant-bitrate MP3 like mp3quran's: an ID3 tag, then [frames] frames of MPEG-1 layer III at
/// 128 kbps, 48 kHz (384 bytes, 24 ms each). Each frame's body is filled with its number, to find it after a cut.
Uint8List fakeMp3(int frames, {bool info = false}) {
  final b = BytesBuilder();
  b.add([0x49, 0x44, 0x33, 3, 0, 0, 0, 0, 0, 100]); // ID3, 100 bytes of tag
  b.add(List.filled(100, 0));
  for (var i = 0; i < frames; i++) {
    final f = Uint8List(384)..fillRange(4, 384, i % 256);
    f.setAll(0, [0xff, 0xfb, 0x94, 0x00]);
    if (i == 0 && info) f.setAll(36, latin1.encode('Info'));
    b.add(f);
  }
  return b.toBytes();
}

/// Serves [file] by byte range, and mp3quran's timings for surah 112 of reading 7.
MockClient server(Uint8List file, List<Map<String, int>> timings, {List<String>? log}) => MockClient((req) async {
  log?.add(req.url.toString());
  if (req.url.host == 'www.mp3quran.net') return http.Response(jsonEncode(timings), 200);
  final m = RegExp(r'bytes=(\d+)-(\d+)').firstMatch(req.headers['Range'] ?? '');
  if (m == null) return http.Response.bytes(file, 200);
  final a = int.parse(m[1]!), z = int.parse(m[2]!).clamp(0, file.length - 1);
  return http.Response.bytes(file.sublist(a, z + 1), 206, headers: {'content-range': 'bytes $a-$z/${file.length}'});
});

const surah112 = [
  {'ayah': 0, 'start_time': 0, 'end_time': 2400},
  {'ayah': 1, 'start_time': 2400, 'end_time': 4800},
  {'ayah': 2, 'start_time': 4800, 'end_time': 6000},
  {'ayah': 3, 'start_time': 6000, 'end_time': 8400},
  {'ayah': 4, 'start_time': 8400, 'end_time': 11760},
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('ayah-audio'));
  tearDown(() => dir.deleteSync(recursive: true));

  test('frames are read from their headers', () {
    final mp3 = fakeMp3(3);
    expect(mp3Frame(mp3, 110), (kbps: 128, size: 384));
    expect(mp3Frame(mp3, 111), isNull);
    // A chance 0xFF 0xFB inside the tag is not a frame: the next one must follow it.
    expect(mp3Sync(mp3, 0), 110);
    expect(mp3Sync(mp3, 111), 110 + 384);
  });

  test('each ayah is cut on whole frames by its timing, and the basmala from ayah 0', () async {
    final mp3 = fakeMp3(490);
    final got = await http.runWithClient(
      () async => [
        for (final a in [0, 1, 2, 4])
          await AyahCutter.ayah(read: 7, server: 'https://cdn.example/r7/', s: 112, a: a, ayahs: 4, surah: 'سورة الإخلاص', cacheDir: dir),
      ],
      () => server(mp3, surah112),
    );
    int firstFrame(Uint8List? b) => b![4];
    int count(Uint8List? b) => b!.length ~/ 384;
    expect([for (final b in got) firstFrame(b)], [0, 100, 200, 350 % 256]);
    expect([for (final b in got) count(b)], [100, 100, 50, 140]);
    expect(got.every((b) => b!.length % 384 == 0 && b[0] == 0xff), isTrue);
    // The timings are kept for the next video.
    expect(File('${dir.path}/mq7-112.json').existsSync(), isTrue);
  });

  test('a silent Info frame at the start is not counted as audio', () async {
    AyahCutter.forget();
    final mp3 = fakeMp3(491, info: true);
    final b = await http.runWithClient(
      () => AyahCutter.ayah(read: 8, server: 'https://cdn.example/r8/', s: 112, a: 1, ayahs: 4, surah: 'سورة الإخلاص', cacheDir: dir),
      () => server(mp3, surah112),
    );
    // Frame 0 is the Info frame, so ayah 1 (2.4 s in) starts at frame 101.
    expect(b![4], 101);
  });

  test('timings that do not fit the Hafs mushaf, or the file, are refused', () async {
    AyahCutter.forget();
    Future<void> make(List<Map<String, int>> t, Uint8List mp3, int read) => http.runWithClient(
      () => AyahCutter.ayah(read: read, server: 'https://cdn.example/r$read/', s: 112, a: 1, ayahs: 4, surah: 'سورة الإخلاص', cacheDir: dir),
      () => server(mp3, t),
    );
    // Another reading's numbering: five ayat where the mushaf has four.
    await expectLater(make([...surah112, {'ayah': 5, 'start_time': 11760, 'end_time': 12000}], fakeMp3(500), 9), throwsA(isA<ClipAudioError>()));
    // A file far longer than its timings is another recording.
    await expectLater(make(surah112, fakeMp3(8000), 10), throwsA(isA<ClipAudioError>()));
  });

  test('a variable bitrate is cut from the whole file by the frames\' own times', () async {
    AyahCutter.forget();
    // Frames of 128 and 64 kbps in turn: each plays 24 ms, whatever its size.
    final b = BytesBuilder();
    for (var i = 0; i < 490; i++) {
      final big = i.isEven;
      b.add((Uint8List(big ? 384 : 192)..fillRange(4, big ? 384 : 192, i % 256))..setAll(0, [0xff, 0xfb, big ? 0x94 : 0x54, 0x00]));
    }
    final got = await http.runWithClient(
      () async => [for (final a in [1, 2]) await AyahCutter.ayah(read: 11, server: 'https://cdn.example/r11/', s: 112, a: a, ayahs: 4, surah: 'سورة الإخلاص', cacheDir: dir)],
      () => server(b.toBytes(), surah112),
    );
    expect([for (final x in got) x![4]], [100, 200]);
    expect([for (final x in got) x!.length], [100 * 288, 50 * 288]);
  });

  test('a recording with no part before the first ayah has no basmala', () {
    expect(AyahCutter.basmalaSpan(const [TimedAyah(0, 0, 110), TimedAyah(1, 110, 2000)]), isNull);
    expect(AyahCutter.basmalaSpan(const [TimedAyah(1, 7580, 26220)]), (0, 7580));
    expect(AyahCutter.basmalaSpan(const [TimedAyah(0, 0, 5587), TimedAyah(1, 5587, 12658)]), (0, 5587));
  });

  test('the full list: EveryAyah first, then every Hafs reading with timings, all distinct', () async {
    final all = await allClipReciters();
    expect(all.length, greaterThan(200));
    expect(all.take(clipReciters.length).map((r) => r.folder), clipReciters.map((r) => r.folder));
    expect(all.map((r) => r.folder).toSet(), hasLength(all.length));
    final timed = all.where((r) => r.timed).toList();
    expect(timed.every((r) => r.server!.startsWith(r.read >= AyahCutter.ownFrom ? 'https://archive.org/download/' : 'https://cdn.mp3quran.net/') && r.surahs!.isNotEmpty), isTrue);
    expect((await findClipReciter(timed.first.folder)).name, timed.first.name);
    expect(clipAudioUrl(timed.first, 2, 0), 'mq:${timed.first.read}:2:0');
    expect(surahRanges('1-3,5,110-112'), {1, 2, 3, 5, 110, 111, 112});
    // A timed reciter's basmala is its own, from the same surah.
    final slides = planSlides(const [PickedAyah(112, 1, 'قل هو الله أحد')], List.filled(114, 'سُورَةُ'), timed.first);
    expect(slides.where((s) => s.audioUrl != null).map((s) => s.audioUrl), ['mq:${timed.first.read}:112:0', 'mq:${timed.first.read}:112:1']);
  });

  test('the reciters timed by the app have every ayah of their surahs, in order', () async {
    final own = (await allClipReciters()).where((r) => r.timed && r.read >= AyahCutter.ownFrom).toList();
    expect(own.map((r) => r.name), contains('علاء عقل'));
    final surahs = ((await Repo.load('quran'))['surahs'] as List).cast<Map>();
    for (final r in own) {
      expect(r.credit, contains('archive.org'));
      for (final s in r.surahs!) {
        final t = (await AyahCutter.timings(r.read, s, Directory.systemTemp)).where((x) => x.ayah >= 1).toList();
        expect(t.map((x) => x.ayah), List.generate(surahs[s - 1]['ayahs'] as int, (i) => i + 1), reason: '${r.name} $s');
        expect(t.every((x) => x.to - x.from >= 300), isTrue, reason: '${r.name} $s');
      }
    }
  });
}
