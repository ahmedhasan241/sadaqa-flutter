import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';

class Track {
  final String id, title, subtitle, url;
  const Track({required this.id, required this.title, required this.subtitle, required this.url});
}

/// One player for the whole app (surahs, ayahs, Hisn adhkar, radio, podcasts). It keeps playing
/// in the background with media controls in the notification shade, like the RN app.
class Player {
  static final audio = AudioPlayer();
  static final current = ValueNotifier<Track?>(null);
  static List<Track> _queue = [];

  static Future<void> init() => JustAudioBackground.init(
        androidNotificationChannelId: 'com.sadaqa.audio',
        androidNotificationChannelName: 'التلاوة والاستماع',
        androidNotificationIcon: 'drawable/ic_stat_sadaqa',
        androidNotificationOngoing: true,
      );

  static Future<void> play(Track t, {List<Track>? queue}) async {
    _queue = queue ?? [t];
    current.value = t;
    await audio.setAudioSource(AudioSource.uri(Uri.parse(t.url), tag: MediaItem(id: t.id, title: t.title, artist: t.subtitle)));
    audio.play();
  }

  /// Plays a short clip (an ayah, a Hisn dhikr) and completes when it ends.
  static Future<void> playOnce(Track t) async {
    await play(t);
    await audio.processingStateStream.firstWhere((s) => s == ProcessingState.completed || s == ProcessingState.idle);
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

  /// Continue to the next surah when one ends; clear the bar after the last one.
  static void wire() {
    if (_wired) return;
    _wired = true;
    audio.processingStateStream.listen((s) {
      if (s != ProcessingState.completed) return;
      final i = _queue.indexWhere((x) => x.id == current.value?.id);
      if (i >= 0 && i + 1 < _queue.length) {
        next().catchError((e) => debugPrint('next failed: $e'));
      } else {
        current.value = null;
      }
    });
  }
}
