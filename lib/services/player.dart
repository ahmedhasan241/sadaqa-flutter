import 'dart:async';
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

  /// True while a caller plays clips one after another itself (mushaf recitation, duas, ruqya):
  /// the end of a clip then must not clear [current], which those callers read as "stopped".
  static bool _callerDriven = false;

  static Future<void> play(Track t, {List<Track>? queue}) => _play(t, queue: queue, callerDriven: false);

  static Future<void> _play(Track t, {List<Track>? queue, required bool callerDriven}) async {
    _queue = queue ?? [t];
    _callerDriven = callerDriven;
    current.value = t;
    await audio.setAudioSource(AudioSource.uri(Uri.parse(t.url), tag: MediaItem(id: t.id, title: t.title, artist: t.subtitle)));
    audio.play();
  }

  /// Plays a short clip (an ayah, a Hisn dhikr) and completes when it ends. [current] stays set
  /// afterwards so the caller can tell "finished" (go on to the next) from "stopped".
  static Future<void> playOnce(Track t) async {
    await _play(t, callerDriven: true);
    await audio.processingStateStream.firstWhere((s) => s == ProcessingState.completed || s == ProcessingState.idle);
    // If the caller doesn't go on to another clip, take the finished one off the player bar.
    Future.delayed(const Duration(milliseconds: 600), () {
      if (identical(current.value, t) && audio.processingState == ProcessingState.completed) current.value = null;
    });
  }

  static Future<void> toggle() async => audio.playing ? audio.pause() : audio.play();

  static Future<void> stop() async {
    sleep(null);
    await audio.stop();
    current.value = null;
  }

  /// «مؤقت النوم»: when playback stops by itself (null when off). The last 20 seconds fade out.
  static final sleepAt = ValueNotifier<DateTime?>(null);
  static Timer? _sleepTimer, _fadeTimer;

  static void sleep(Duration? after) {
    _sleepTimer?.cancel();
    _fadeTimer?.cancel();
    if (audio.volume < 1) audio.setVolume(1);
    sleepAt.value = after == null ? null : DateTime.now().add(after);
    if (after == null) return;
    const fade = Duration(seconds: 20);
    _sleepTimer = Timer(after > fade ? after - fade : Duration.zero, () {
      var step = 0;
      _fadeTimer = Timer.periodic(const Duration(seconds: 1), (t) async {
        step++;
        if (step >= fade.inSeconds) {
          t.cancel();
          sleepAt.value = null;
          await audio.stop();
          current.value = null;
          await audio.setVolume(1);
        } else {
          audio.setVolume(1 - step / fade.inSeconds);
        }
      });
    });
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
      if (s != ProcessingState.completed || _callerDriven) return;
      final i = _queue.indexWhere((x) => x.id == current.value?.id);
      if (i >= 0 && i + 1 < _queue.length) {
        next().catchError((e) => debugPrint('next failed: $e'));
      } else {
        current.value = null;
      }
    });
  }
}
