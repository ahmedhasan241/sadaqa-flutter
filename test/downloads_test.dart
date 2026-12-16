import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sadaqa_flutter/services/downloads.dart';
import 'package:sadaqa_flutter/services/player.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _track = Track(id: 'ep-42', title: 'قصة آدم عليه السلام', subtitle: 'قصص الأنبياء', url: 'https://cdn.example/42.mp3', route: '/podcast?id=26');

void main() {
  late Directory dir;
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    Downloads.reset();
    dir = Directory.systemTemp.createTempSync('downloads');
    Downloads.testDir = dir;
  });
  tearDown(() => dir.deleteSync(recursive: true));

  final mp3 = List<int>.generate(48000, (i) => i % 251);

  test('a download is saved, played from the phone, kept after a restart, and removed', () async {
    final asked = <String>[];
    final ok = await http.runWithClient(() => Downloads.download(_track), () => MockClient((r) async {
          asked.add(r.url.toString());
          return http.Response.bytes(mp3, 200);
        }));
    expect(ok, isTrue);
    expect(asked, ['https://cdn.example/42.mp3']);
    expect(Downloads.has('ep-42'), isTrue);
    final path = Downloads.pathOf('ep-42')!;
    expect(File(path).readAsBytesSync(), mp3);
    expect(Downloads.sizeOf('ep-42'), mp3.length);
    expect(dir.listSync().where((f) => f.path.endsWith('.part')), isEmpty);

    // The app opens again: the list comes back with the track to play.
    Downloads.reset();
    Downloads.testDir = dir;
    await Downloads.load();
    expect(Downloads.saved.value.single.title, 'قصة آدم عليه السلام');
    expect(Downloads.saved.value.single.route, '/podcast?id=26');
    expect(Downloads.pathOf('ep-42'), path);

    await Downloads.remove('ep-42');
    expect(Downloads.has('ep-42'), isFalse);
    expect(File(path).existsSync(), isFalse);
    expect(Downloads.pathOf('ep-42'), isNull);
  });

  test('a failed or cut-off download leaves nothing behind', () async {
    expect(await http.runWithClient(() => Downloads.download(_track), () => MockClient((_) async => http.Response('', 404))), isFalse);
    final cut = await http.runWithClient(
      () => Downloads.download(_track),
      () => MockClient.streaming((_, _) async => http.StreamedResponse(Stream.value(mp3.sublist(0, 20000)), 200, contentLength: mp3.length)),
    );
    expect(cut, isFalse);
    expect(Downloads.has('ep-42'), isFalse);
    expect(Downloads.progress.value, isEmpty);
    expect(dir.listSync(), isEmpty);
  });

  test('a file the phone cleared drops out of the list', () async {
    await http.runWithClient(() => Downloads.download(_track), () => MockClient((_) async => http.Response.bytes(mp3, 200)));
    File(Downloads.pathOf('ep-42')!).deleteSync();
    Downloads.reset();
    Downloads.testDir = dir;
    await Downloads.load();
    expect(Downloads.saved.value, isEmpty);
  });

  test('live radio is never downloaded', () async {
    const radio = Track(id: 'radio-1', title: 'إذاعة', subtitle: 'بث مباشر', url: 'https://radio.example/live');
    expect(radio.live, isTrue);
    expect(await Downloads.download(radio), isFalse);
  });

  test('«تحميل كل السور» saves each one in turn, skips the saved, and stops at the first that fails', () async {
    final tracks = [for (var n = 1; n <= 4; n++) Track(id: '7-$n', title: 'سورة $n', subtitle: 'القارئ', url: 'https://cdn.example/00$n.mp3')];
    final asked = <String>[];
    await http.runWithClient(() => Downloads.download(tracks[1]), () => MockClient((_) async => http.Response.bytes(mp3, 200)));
    final done = await http.runWithClient(() => Downloads.downloadAll('7', tracks), () => MockClient((r) async {
          asked.add(r.url.pathSegments.last);
          return r.url.path.endsWith('003.mp3') ? http.Response('', 503) : http.Response.bytes(mp3, 200);
        }));
    expect(done, isFalse);
    expect(asked, ['001.mp3', '003.mp3'], reason: 'surah 2 was saved already; surah 4 waits after the failure');
    expect([for (final t in tracks) Downloads.has(t.id)], [true, true, false, false]);
    expect(Downloads.batch.value, isNull);

    final rest = await http.runWithClient(() => Downloads.downloadAll('7', tracks), () => MockClient((_) async => http.Response.bytes(mp3, 200)));
    expect(rest, isTrue);
    expect(tracks.every((t) => Downloads.has(t.id)), isTrue);
  });

  test('sizes read in Arabic megabytes', () {
    expect(sizeLabel(12 * 1024 * 1024 + 400 * 1024), '١٢٫٤ م.ب');
    expect(sizeLabel(150 * 1024 * 1024), '١٥٠ م.ب');
  });
}
