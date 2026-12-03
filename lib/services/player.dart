import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';

class Track {
  final String id, title, subtitle, url;
  const Track({required this.id, required this.title, required this.subtitle, required this.url});
}

/// One player for the whole app (surahs, radio, podcasts), shown by the mini player.
class Player {
  static final audio = AudioPlayer();
  static final current = ValueNotifier<Track?>(null);
  static List<Track> _queue = [];

  static Future<void> play(Track t, {List<Track>? queue}) async {
    _queue = queue ?? [t];
    current.value = t;
    try {
      await audio.setUrl(t.url);
      audio.play();
    } catch (e) {
      debugPrint('play failed: $e');
      rethrow;
    }
  }

  static Future<void> toggle() async => audio.playing ? audio.pause() : audio.play();

  static Future<void> stop() async {
    await audio.stop();
    current.value = null;
  }

  static Future<void> next() async {
    final i = _queue.indexWhere((x) => x.id == current.value?.id);
    if (i >= 0 && i + 1 < _queue.length) await play(_queue[i + 1], queue: _queue);
  }

  static Future<void> previous() async {
    final i = _queue.indexWhere((x) => x.id == current.value?.id);
    if (i > 0) await play(_queue[i - 1], queue: _queue);
  }

  static bool _wired = false;

  /// Continue to the next surah when one ends.
  static void wire() {
    if (_wired) return;
    _wired = true;
    audio.processingStateStream.listen((s) {
      if (s == ProcessingState.completed) next();
    });
  }
}
