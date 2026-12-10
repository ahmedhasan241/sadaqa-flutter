import 'dart:convert';
import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show MethodChannel;
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'favs.dart';
import 'store.dart';

class Track {
  final String id, title, subtitle, url;

  /// The page this belongs to (a reciter, a podcast, the radio…), opened by tapping the player bar.
  final String? route;
  const Track({required this.id, required this.title, required this.subtitle, required this.url, this.route});

  bool get live => id.startsWith('radio-');

  Map<String, dynamic> toJson() => {'id': id, 'title': title, 'subtitle': subtitle, 'url': url, 'route': route};
  static Track fromJson(Map j) => Track(id: '${j['id']}', title: '${j['title']}', subtitle: '${j['subtitle'] ?? ''}', url: '${j['url']}', route: j['route'] as String?);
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

  /// Plays [t]; a long surah or episode heard before goes on from where it stopped.
  static Future<void> play(Track t, {List<Track>? queue}) async => _play(t, queue: queue, callerDriven: false, at: await History.resumeAt(t.id));

  /// What plays after this one (the «قائمة التشغيل» sheet).
  static List<Track> get queue => List.unmodifiable(_queue);

  /// Jumps to another item of the queue.
  static Future<void> playAt(int i) async {
    if (i >= 0 && i < _queue.length) await play(_queue[i], queue: _queue);
  }

  /// «تكرار»: 'off', 'all' (back to the first after the last) or 'one' (this one again).
  static final repeat = ValueNotifier<String>('off');

  static Future<void> cycleRepeat() async {
    repeat.value = switch (repeat.value) { 'off' => 'all', 'all' => 'one', _ => 'off' };
    await Store.set('playerRepeat', repeat.value);
  }

  /// «عشوائي»: mixes what comes after the one playing (what was before stays).
  static Future<void> shuffle() async {
    final i = _queue.indexWhere((x) => x.id == current.value?.id);
    if (i < 0 || _queue.length - i < 3) return;
    _queue = [..._queue.take(i + 1), ...(_queue.skip(i + 1).toList()..shuffle())];
    queueChanged.value++;
    _save();
  }

  /// Ticks when the queue changes order without the track changing.
  static final queueChanged = ValueNotifier<int>(0);

  static Future<void> _play(Track t, {List<Track>? queue, required bool callerDriven, Duration? at, bool start = true}) async {
    final was = current.value;
    if (was != null && !_callerDriven && start) History.note(was, audio.position, audio.duration); // where the last one stopped
    _queue = queue ?? [t];
    _callerDriven = callerDriven;
    current.value = t;
    await audio.setAudioSource(
      AudioSource.uri(Uri.parse(t.url), tag: MediaItem(id: t.id, title: t.title, artist: t.subtitle)),
      initialPosition: at,
      preload: start,
    );
    if (start) audio.play();
    _save();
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
    await Store.set(_key, null); // closed on purpose: nothing to come back to
  }

  /// ±seconds within the track (the full player's 10-second buttons).
  static Future<void> skip(int seconds) async {
    final d = audio.duration;
    var p = audio.position + Duration(seconds: seconds);
    if (p < Duration.zero) p = Duration.zero;
    if (d != null && p > d) p = d;
    await audio.seek(p);
  }

  static Future<void> setSpeed(double v) async {
    await audio.setSpeed(v);
    await Store.set('playerSpeed', v);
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
          // Paused, not cleared: the bar stays, so the listener picks up where sleep came.
          await audio.pause();
          await audio.setVolume(1);
          _save();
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
    // Like music apps: a few seconds in, «previous» goes back to the start of this one.
    if (audio.position > const Duration(seconds: 5) && current.value?.live != true) return audio.seek(Duration.zero);
    final i = _queue.indexWhere((x) => x.id == current.value?.id);
    if (i > 0) await play(_queue[i - 1], queue: _queue);
  }


  // ---- Coming back where it was (like Spotify) ------------------------------------------------

  static const _key = 'lastPlayed';

  /// Remembers what plays, where in it, and the queue around it, so the app opened again (even after
  /// it was swiped away from the recent apps) shows the same thing paused at the same place.
  static Future<void> _save() async {
    final t = current.value;
    if (t == null || _callerDriven) return; // single ayahs and adhkar clips are not "listening"
    History.note(t, audio.position, audio.duration);
    // Long queues (hifz repeats) keep a window around the one playing.
    final i = _queue.indexWhere((x) => x.id == t.id);
    final from = i < 0 ? 0 : (i - 50).clamp(0, _queue.length);
    await Store.set(_key, {
      'track': t.toJson(),
      'queue': [for (final x in _queue.skip(from).take(250)) x.toJson()],
      'pos': t.live ? 0 : audio.position.inMilliseconds,
      'at': DateTime.now().millisecondsSinceEpoch,
    });
  }

  /// Call once at start (after [init]): puts the last track back on the bar, paused where it stopped.
  static Future<void> restore() async {
    try {
      final v = await Store.get<Map?>(_key, null);
      final s = await Store.get<num?>('playerSpeed', null);
      repeat.value = await Store.get<String>('playerRepeat', 'off');
      if (s != null && s > 0) await audio.setSpeed(s.toDouble());
      if (v == null || current.value != null) return;
      final t = Track.fromJson(v['track'] as Map);
      final q = [for (final x in (v['queue'] as List? ?? const [])) Track.fromJson(x as Map)];
      await _play(t, queue: q.isEmpty ? null : q, callerDriven: false, at: t.live ? null : Duration(milliseconds: (v['pos'] as num?)?.toInt() ?? 0), start: false);
    } catch (e) {
      debugPrint('restore failed: $e');
    }
  }

  /// The app goes to the background: remember the exact place now (it may be killed there).
  static Future<void> saveNow() => _save();

  static const _widgetCh = MethodChannel('sadaqa/widget');

  /// Writes what plays for the home-screen widget and asks it to redraw. Android's NowPlayingWidget.kt
  /// reads the store; the iPhone's (ios/GharsWidget) gets the same JSON over the channel.
  static Future<void> _widget() async {
    if (_callerDriven) return; // single ayahs and adhkar clips don't take the widget
    final t = current.value;
    final np = t == null ? null : {'title': t.title, 'subtitle': t.subtitle, 'playing': audio.playing, 'live': t.live};
    await Store.set('nowPlaying', np);
    try {
      await _widgetCh.invokeMethod('playing', np == null ? null : jsonEncode(np));
    } catch (_) {} // no widget: nothing to do
  }

  static bool _wired = false;

  /// Continue to the next surah when one ends; clear the bar after the last one.
  static void wire() {
    if (_wired) return;
    _wired = true;
    audio.processingStateStream.listen((s) {
      if (s != ProcessingState.completed || _callerDriven) return;
      final i = _queue.indexWhere((x) => x.id == current.value?.id);
      if (repeat.value == 'one' && current.value?.live != true) {
        audio.seek(Duration.zero).then((_) => audio.play());
      } else if (i >= 0 && i + 1 < _queue.length) {
        next().catchError((e) => debugPrint('next failed: $e'));
      } else if (repeat.value == 'all' && _queue.length > 1) {
        play(_queue.first, queue: _queue).catchError((e) => debugPrint('repeat failed: $e'));
      } else {
        // The last one ended: back to its start, paused, so it is still there to replay.
        audio.pause();
        audio.seek(Duration.zero);
        _save();
      }
    });
    // Paused → remember the place; while playing, every 10 seconds.
    audio.playingStream.listen((p) {
      if (!p) _save();
    });
    audio.positionStream.distinct((a, b) => a.inSeconds ~/ 10 == b.inSeconds ~/ 10).listen((_) {
      if (audio.playing) _save();
    });
    // The «يُتلى الآن» home-screen widget follows the track and play/pause.
    current.addListener(_widget);
    audio.playingStream.distinct().listen((_) => _widget());
  }
}
