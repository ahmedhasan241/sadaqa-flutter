import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:flutter_driver/driver_extension.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sadaqa_flutter/services/ayah_clip.dart';
import 'package:sadaqa_flutter/theme.dart';

/// The «مقطع من القرآن» video made on a real device or simulator, for .github/workflows/ios-video.yml
/// (`flutter drive --target=test_driver/video_check.dart --driver=test_driver/video_check_test.dart`).
/// The driver asks for `make:<case>`; the answer is JSON with the file's path and size, or the error.
Future<String> _make(String? request) async {
  final which = (request ?? '').replaceFirst('make:', '');
  final names = await AyahTexts.surahNames();
  final (reciter, tall, s, a1, a2) = switch (which) {
    'square-voice' => (clipReciters.first, false, 23, 28, 29),
    'tall-voice' => (clipReciters.first, true, 2, 1, 3),
    // Cut from mp3quran.net surah files by their ayah timings (v1.62): Ahmed Naina, Mustafa Ismail (mujawwad).
    'timed-tall' => (await findClipReciter('mq9'), true, 112, 1, 4),
    'timed-square' => (await findClipReciter('mq288'), false, 2, 255, 256),
    _ => (null, false, 112, 1, 4),
  };
  final sw = Stopwatch()..start();
  try {
    final ayat = await AyahTexts.range(s, a1, s, a2);
    final f = await ClipVideo().make(ayat: ayat, names: names, reciter: reciter, theme: clipThemes.first, tall: tall, onStep: (_, _) {});
    return jsonEncode({'ok': true, 'path': f.path, 'bytes': f.lengthSync(), 'ms': sw.elapsedMilliseconds});
  } on PlatformException catch (e) {
    return jsonEncode({'ok': false, 'code': e.code, 'message': e.message, 'details': '${e.details}'});
  } catch (e, st) {
    return jsonEncode({'ok': false, 'error': '$e', 'stack': '$st'.split('\n').take(6).join(' | ')});
  }
}

Future<void> main() async {
  enableFlutterDriverExtension(handler: _make);
  WidgetsFlutterBinding.ensureInitialized();
  runApp(MaterialApp(theme: buildTheme(), home: const Scaffold(body: Center(child: Text('video check')))));
}
