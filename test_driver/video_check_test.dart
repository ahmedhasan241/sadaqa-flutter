import 'dart:convert';
import 'dart:io';
import 'package:flutter_driver/flutter_driver.dart';

/// Makes three «مقطع من القرآن» videos in the app (see video_check.dart) and fails on any error. On a
/// simulator the app's files are on this Mac, so each video is copied to videos/ before the app goes.
Future<void> main() async {
  final driver = await FlutterDriver.connect();
  var failed = false;
  for (final c in ['silent-square', 'square-voice', 'tall-voice', 'timed-tall', 'timed-square']) {
    final r = jsonDecode(await driver.requestData('make:$c', timeout: const Duration(minutes: 5))) as Map;
    stdout.writeln('VIDEO $c ${jsonEncode(r)}');
    if (r['ok'] != true) failed = true;
    final made = File('${r['path']}');
    if (made.existsSync()) made.copySync('${(Directory('videos')..createSync()).path}/${made.uri.pathSegments.last}');
  }
  await driver.close();
  exit(failed ? 1 : 0);
}
