import 'dart:async';
import 'dart:io';
import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart' show SnackBar, Text;
import 'package:flutter/services.dart' show MethodChannel, rootBundle;
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';
import 'downloads.dart';
import 'messenger.dart';
import 'favs.dart';
import 'store.dart';

class Track {
  final String id, title, subtitle, url;

  /// The page this belongs to (a reciter, a podcast, the radio…), opened by tapping the player bar.
  final String? route;

  /// A picture for the lock screen and the notification (a podcast's cover); the app's mark when null.
  final String? art;
  const Track({required this.id, required this.title, required this.subtitle, required this.url, this.route, this.art});

  bool get live => id.startsWith('radio-');

  Map<String, dynamic> toJson() => {'id': id, 'title': title, 'subtitle': subtitle, 'url': url, 'route': route, if (art != null) 'art': art};
  static Track fromJson(Map j) =>
      Track(id: '${j['id']}', title: '${j['title']}', subtitle: '${j['subtitle'] ?? ''}', url: '${j['url']}', route: j['route'] as String?, art: j['art'] as String?);
}

/// «ملف هذا الصوت» (v1.58): how one recording plays, kept for it, like a music app's repeat but per
/// recording: a surah to memorise five times at ×0.75, a lesson always at ×1.5.
class AudioProfile {
  /// 'off', 'one' (this one again) or 'all' (the list again after the last).
  final String repeat;

  /// With 'one': how many times in all (null: until stopped).
  final int? times;
  final double speed;
  const AudioProfile({this.repeat = 'off', this.times, this.speed = 1});

  Map<String, dynamic> toJson() => {'repeat': repeat, if (times != null) 'times': times, 'speed': speed, 'at': DateTime.now().millisecondsSinceEpoch};
  static AudioProfile fromJson(Map j) => AudioProfile(
        repeat: const {'off', 'one', 'all'}.contains(j['repeat']) ? j['repeat'] as String : 'off',
        times: (j['times'] as num?)?.toInt(),
        speed: ((j['speed'] as num?)?.toDouble() ?? 1).clamp(0.5, 3.0),
      );
}

/// Every recording's «ملف», by its id (the newest 300).
class AudioProfiles {
  static const _key = 'audioProfiles';
  static Future<Map<String, Map>> all() async => {
        for (final e in ((await Store.get<Map?>(_key, null)) ?? const {}).entries)
          if (e.value is Map) '${e.key}': e.value as Map,
      };

  static Future<void> save(Map<String, Map> all) async {
    var entries = all.entries.toList();
    if (entries.length > 300) {
      entries.sort((a, b) => ((b.value['at'] as num?) ?? 0).compareTo((a.value['at'] as num?) ?? 0));
      entries = entries.take(300).toList();
    }
    await Store.set(_key, {for (final e in entries) e.key: e.value});
  }
}

/// One player for the whole app (surahs, ayahs, Hisn adhkar, radio, podcasts). It keeps playing
/// in the background, with its controls in the notification shade and on the lock screen.
class Player {
  static final audio = AudioPlayer();
  static final current = ValueNotifier<Track?>(null);
  static List<Track> _queue = [];

  /// The lock screen, the notification, headphones and the car (null in tests).
  static _LockScreen? _lock;

  /// The app's mark as a file, the lock-screen picture of anything without its own.
  static Uri? _mark;

  /// v1.58: audio_service directly (it was just_audio_background), for ±10 seconds and a seek bar on
  /// the lock screen, a picture, and the same «where it stopped» as the app.
  static Future<void> init() async {
    // What was saved for listening offline (v1.62), before the last track is put back on the bar.
    try {
      await Downloads.load();
    } catch (e) {
      debugPrint('downloads: $e');
    }
    try {
      // The playback category: on the iPhone, what keeps it playing locked and puts it on the lock screen.
      await (await AudioSession.instance).configure(const AudioSessionConfiguration.music());
      _lock = await AudioService.init(
        builder: _LockScreen.new,
        config: const AudioServiceConfig(
          androidNotificationChannelId: 'com.sadaqa.audio',
          androidNotificationChannelName: 'التلاوة والاستماع',
          androidNotificationIcon: 'drawable/ic_stat_sadaqa',
          androidNotificationOngoing: true,
          androidStopForegroundOnPause: true,
          fastForwardInterval: Duration(seconds: 10),
          rewindInterval: Duration(seconds: 10),
          preloadArtwork: true,
        ),
      );
    } catch (e) {
      debugPrint('audio service failed: $e');
    }
    unawaited(_writeMark());
  }

  static Future<void> _writeMark() async {
    try {
      final f = File('${(await getApplicationSupportDirectory()).path}/now_playing_v1.png');
      if (!await f.exists()) await f.writeAsBytes((await rootBundle.load('assets/images/icon.png')).buffer.asUint8List(), flush: true);
      _mark = Uri.file(f.path);
      final t = current.value, m = _lock?.mediaItem.value;
      if (t != null && m != null && m.artUri == null && t.art == null) _lock!.mediaItem.add(m.copyWith(artUri: _mark));
    } catch (e) {
      debugPrint('no lock-screen picture: $e');
    }
  }

  static MediaItem _item(Track t, Duration? dur) => MediaItem(
        id: t.id,
        title: t.title,
        artist: t.subtitle.isEmpty ? null : t.subtitle,
        album: 'غَرْس',
        artUri: (t.art == null ? null : Uri.tryParse(t.art!)) ?? _mark,
        duration: t.live ? null : dur,
        isLive: t.live,
      );

  /// True while a caller plays clips one after another itself (mushaf recitation, duas, ruqya):
  /// the end of a clip then must not clear [current], which those callers read as "stopped".
  static bool _callerDriven = false;

  /// Put back on the bar when the app opened, and not loaded yet: where it stood and how long it is.
  /// Until v1.57 the place was read from the player before it loaded (zero), so it was saved over
  /// the real one: the bar showed the start, and the surah opened again from the list began at its start.
  static Duration? _pending, _pendingDur;
  static bool get _unloaded => _pending != null;
  static final _moved = StreamController<void>.broadcast();

  /// Where in the track it is (the saved place while it is not loaded yet).
  static Duration get position => _pending ?? audio.position;

  /// How long the track is (from the saved place while it is not loaded yet).
  static Duration? get duration => audio.duration ?? _pendingDur;

  /// [position] whenever it moves: while playing, on a seek, and on a seek before it has loaded.
  static final Stream<Duration> positionStream = (() {
    late final StreamController<Duration> c;
    StreamSubscription? a, b;
    c = StreamController<Duration>.broadcast(
      onListen: () {
        a = audio.positionStream.listen((_) => c.add(position));
        b = _moved.stream.listen((_) => c.add(position));
      },
      onCancel: () {
        a?.cancel();
        b?.cancel();
      },
    );
    return c.stream;
  })();

  /// Plays [t]; a long surah or episode heard before goes on from where it stopped (the one on the
  /// bar since the app opened, from its place whatever its length).
  static Future<void> play(Track t, {List<Track>? queue}) async {
    final at = _unloaded && current.value?.id == t.id ? _pending : await History.resumeAt(t.id);
    await _play(t, queue: queue, callerDriven: false, at: at);
  }

  /// What plays after this one (the «قائمة التشغيل» sheet).
  static List<Track> get queue => List.unmodifiable(_queue);

  /// Jumps to another item of the queue.
  static Future<void> playAt(int i) async {
    if (i >= 0 && i < _queue.length) await play(_queue[i], queue: _queue);
  }

  /// «تكرار»: 'off', 'all' (back to the first after the last) or 'one' (this one again).
  static final repeat = ValueNotifier<String>('off');

  /// With 'one': how many times in all (null: until stopped), and which time this is.
  static final repeatTimes = ValueNotifier<int?>(null);
  static final playNo = ValueNotifier<int>(1);

  /// The one playing has its own «ملف» (its repeat and speed come back each time it plays).
  static final hasProfile = ValueNotifier<bool>(false);

  /// Like music apps: off → the list → this one → off (any count is chosen in «ملف هذا الصوت»).
  static Future<void> cycleRepeat() => setRepeat(switch (repeat.value) { 'off' => 'all', 'all' => 'one', _ => 'off' });

  /// Sets the repeat for the one playing: kept in its «ملف» when it has one, else for everything.
  /// [forThis] (a choice made in «ملف هذا الصوت»): for this recording only, making its «ملف».
  static Future<void> setRepeat(String r, {int? times, bool forThis = false}) async {
    repeat.value = r;
    repeatTimes.value = r == 'one' ? times : null;
    if (playNo.value > (repeatTimes.value ?? 1 << 30)) playNo.value = 1;
    await _keepSettings(forThis: forThis);
  }

  /// «تذكّر إعداداته لهذا الصوت»: on keeps the repeat and speed for this recording; off forgets them and
  /// goes back to the settings for everything.
  static Future<void> rememberForThis(bool on) async {
    final t = current.value;
    if (t == null) return;
    final all = await AudioProfiles.all();
    if (on) {
      all[t.id] = AudioProfile(repeat: repeat.value, times: repeatTimes.value, speed: audio.speed).toJson();
      hasProfile.value = true;
      await AudioProfiles.save(all);
    } else {
      all.remove(t.id);
      hasProfile.value = false;
      await AudioProfiles.save(all);
      await _applyFor(t);
    }
  }

  /// Saves the repeat and speed where they belong: the recording's «ملف», or the settings for everything.
  static Future<void> _keepSettings({bool forThis = false}) async {
    final t = current.value;
    if (forThis && t != null && !t.live) hasProfile.value = true;
    if (hasProfile.value && t != null) {
      final all = await AudioProfiles.all();
      all[t.id] = AudioProfile(repeat: repeat.value, times: repeatTimes.value, speed: audio.speed).toJson();
      await AudioProfiles.save(all);
    } else {
      await Store.set('playerRepeat', repeat.value);
      await Store.set('playerRepeatTimes', repeatTimes.value);
      await Store.set('playerSpeed', audio.speed);
    }
  }

  /// A recording starts: its own «ملف» if it has one, else the settings for everything.
  static Future<void> _applyFor(Track t) async {
    final p = (await AudioProfiles.all())[t.id];
    if (current.value?.id != t.id) return; // another one started meanwhile
    hasProfile.value = p != null;
    final prof = p == null
        ? AudioProfile(
            repeat: await Store.get<String>('playerRepeat', 'off'),
            times: (await Store.get<num?>('playerRepeatTimes', null))?.toInt(),
            speed: (await Store.get<num?>('playerSpeed', null))?.toDouble() ?? 1,
          )
        : AudioProfile.fromJson(p);
    repeat.value = prof.repeat;
    repeatTimes.value = prof.repeat == 'one' ? prof.times : null;
    if (t.live) {
      if (audio.speed != 1) await audio.setSpeed(1);
    } else if ((audio.speed - prof.speed).abs() > 0.001) {
      await audio.setSpeed(prof.speed);
    }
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

  /// Says on screen that [e] stopped a recording from playing (no internet, the link gone): the
  /// reports showed these as the app's most common errors, though nothing had crashed.
  static void _couldNotPlay(Object e) {
    debugPrint('could not play: $e');
    messengerKey.currentState
      ?..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('تعذّر تشغيل الصوت — تحقق من الاتصال وحاول مرة أخرى')));
  }

  /// Plays [t]; false if it did not load. Another track asked for meanwhile («Loading interrupted»)
  /// is not a failure: that one plays instead. A clip's caller ([callerDriven]) says it itself.
  static Future<bool> _play(Track t, {List<Track>? queue, required bool callerDriven, Duration? at, bool start = true, Duration? dur}) async {
    final was = current.value;
    if (was != null && !_callerDriven && start) History.note(was, position, duration); // where the last one stopped
    // Not started (the app opening): remember the place and length until it loads.
    _pending = start ? null : (at ?? Duration.zero);
    _pendingDur = start ? null : dur;
    _queue = queue ?? [t];
    final again = was?.id == t.id && !_callerDriven && !callerDriven;
    _callerDriven = callerDriven;
    if (!again) playNo.value = 1;
    current.value = t;
    // Mushaf ayahs and adhkar clips keep the caller's own pace; anything else takes its «ملف».
    if (!callerDriven && (!again || !start)) await _applyFor(t);
    if (start) _lock?.mediaItem.add(_item(t, null));
    // A saved copy plays from the phone, without internet (v1.62).
    final local = Downloads.pathOf(t.id);
    try {
      await audio.setAudioSource(local != null ? AudioSource.file(local) : AudioSource.uri(Uri.parse(t.url)), initialPosition: at, preload: start);
    } on PlayerInterruptedException {
      return false;
    } catch (e) {
      if (callerDriven) rethrow;
      if (start) _couldNotPlay(e); // put back on the bar as the app opens: it says so when played
      return false;
    }
    if (start) unawaited(_start());
    _save();
    return true;
  }

  /// audio.play() for what is loaded; its failure (the stream cut while starting) said on screen.
  static Future<void> _start() async {
    try {
      await audio.play();
    } on PlayerInterruptedException {
      // another track took its place
    } catch (e) {
      _couldNotPlay(e);
    }
  }

  /// Plays what is on the bar: the one put back when the app opened loads from its place.
  static Future<void> resume() async {
    final t = current.value;
    if (t == null || audio.playing) return;
    if (_unloaded) {
      await _play(t, queue: _queue, callerDriven: false, at: t.live ? null : _pending);
      return;
    }
    if (_lock != null && _lock!.mediaItem.value?.id != t.id) _lock!.mediaItem.add(_item(t, audio.duration));
    unawaited(_start());
  }

  /// Moves within the track (the seek bars, ±10 seconds, the lock screen), before it loads too.
  static Future<void> seek(Duration p) async {
    if (current.value?.live == true) return;
    final d = duration;
    if (p < Duration.zero) p = Duration.zero;
    if (d != null && d > Duration.zero && p > d) p = d;
    if (_unloaded) {
      _pending = p;
      _moved.add(null);
      await _save();
      return;
    }
    await audio.seek(p);
  }

  static bool get hasNext {
    final i = _queue.indexWhere((x) => x.id == current.value?.id);
    return i >= 0 && (i + 1 < _queue.length || (repeat.value == 'all' && _queue.length > 1));
  }

  /// Plays a short clip (an ayah, a Hisn dhikr) and completes when it ends. [current] stays set
  /// afterwards so the caller can tell "finished" (go on to the next) from "stopped".
  static Future<void> playOnce(Track t) async {
    if (!await _play(t, callerDriven: true)) return;
    await audio.processingStateStream.firstWhere((s) => s == ProcessingState.completed || s == ProcessingState.idle);
    // If the caller doesn't go on to another clip, take the finished one off the player bar.
    Future.delayed(const Duration(milliseconds: 600), () {
      if (identical(current.value, t) && audio.processingState == ProcessingState.completed) current.value = null;
    });
  }

  static Future<void> toggle() async => audio.playing ? audio.pause() : resume();

  static Future<void> stop() async {
    sleep(null);
    _pending = _pendingDur = null;
    await audio.stop();
    current.value = null;
    await Store.set(_key, null); // closed on purpose: nothing to come back to
  }

  /// ±seconds within the track (the full player's and the lock screen's 10-second buttons).
  static Future<void> skip(int seconds) => seek(position + Duration(seconds: seconds));

  /// The speed of the one playing: kept in its «ملف» when it has one, else for everything.
  static Future<void> setSpeed(double v, {bool forThis = false}) async {
    await audio.setSpeed(v);
    await _keepSettings(forThis: forThis);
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
    if (position > const Duration(seconds: 5) && current.value?.live != true) return seek(Duration.zero);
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
    final pos = position, dur = duration;
    History.note(t, pos, dur);
    // Long queues (hifz repeats) keep a window around the one playing.
    final i = _queue.indexWhere((x) => x.id == t.id);
    final from = i < 0 ? 0 : (i - 50).clamp(0, _queue.length);
    await Store.set(_key, {
      'track': t.toJson(),
      'queue': [for (final x in _queue.skip(from).take(250)) x.toJson()],
      'pos': t.live ? 0 : pos.inMilliseconds,
      if (dur != null && !t.live) 'dur': dur.inMilliseconds,
      'at': DateTime.now().millisecondsSinceEpoch,
    });
  }

  /// Call once at start (after [init]): puts the last track back on the bar, paused where it stopped.
  static Future<void> restore() async {
    try {
      final v = await Store.get<Map?>(_key, null);
      if (v == null || current.value != null) return; // its repeat and speed come with it (_applyFor)
      final t = Track.fromJson(v['track'] as Map);
      final q = [for (final x in (v['queue'] as List? ?? const [])) Track.fromJson(x as Map)];
      // The length: saved with the place since v1.58, before that only in the listening history.
      var dur = (v['dur'] as num?)?.toInt();
      if (dur == null) {
        for (final x in await History.all()) {
          if (x['track']?['id'] == t.id) dur = (x['dur'] as num?)?.toInt();
          if (x['track']?['id'] == t.id) break;
        }
      }
      await _play(t,
          queue: q.isEmpty ? null : q,
          callerDriven: false,
          at: t.live ? null : Duration(milliseconds: (v['pos'] as num?)?.toInt() ?? 0),
          dur: dur == null || dur <= 0 ? null : Duration(milliseconds: dur),
          start: false);
    } catch (e) {
      debugPrint('restore failed: $e');
    }
  }

  /// The app goes to the background: remember the exact place now (it may be killed there).
  static Future<void> saveNow() => _save();

  static const _widgetCh = MethodChannel('sadaqa/widget');

  /// Writes what plays for the home-screen widget (Android: NowPlayingWidget.kt) and asks it to redraw.
  static Future<void> _widget() async {
    if (_callerDriven) return; // single ayahs and adhkar clips don't take the widget
    final t = current.value;
    await Store.set('nowPlaying', t == null ? null : {'title': t.title, 'subtitle': t.subtitle, 'playing': audio.playing, 'live': t.live});
    try {
      await _widgetCh.invokeMethod('playing');
    } catch (_) {} // iPhone, or no widget: nothing to do
  }

  static bool _wired = false;

  /// Continue to the next surah when one ends; clear the bar after the last one.
  static void wire() {
    if (_wired) return;
    _wired = true;
    audio.processingStateStream.listen((s) {
      if (s != ProcessingState.completed || _callerDriven) return;
      final i = _queue.indexWhere((x) => x.id == current.value?.id);
      final n = repeatTimes.value;
      if (repeat.value == 'one' && current.value?.live != true && (n == null || playNo.value < n)) {
        playNo.value++; // «٢ من ٥»
        audio.seek(Duration.zero).then((_) => _start(), onError: (Object e) => debugPrint('again failed: $e'));
      } else if (i >= 0 && i + 1 < _queue.length) {
        next().catchError((e) => debugPrint('next failed: $e'));
      } else if (repeat.value == 'all' && _queue.length > 1) {
        play(_queue.first, queue: _queue).catchError((e) => debugPrint('repeat failed: $e'));
      } else {
        // The last one ended (or its times are done): back to its start, paused, to replay.
        playNo.value = 1;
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

/// What the lock screen, the notification, headphones and the car see and press. On Android 13 and
/// later the system's player shows ±10 seconds beside previous and next; the iPhone shows ±10 seconds.
/// Both get a seek bar.
class _LockScreen extends BaseAudioHandler with SeekHandler {
  _LockScreen() {
    final a = Player.audio;
    a.playbackEventStream.listen((_) => _show(), onError: (Object e, StackTrace _) => debugPrint('playback: $e'));
    a.playingStream.listen((_) => _show());
    a.speedStream.listen((_) => _show());
    Player.repeat.addListener(_show);
    Player.queueChanged.addListener(_show);
    // The length, once known, for the lock screen's bar.
    a.durationStream.listen((d) {
      final m = mediaItem.value;
      if (m != null && d != null && m.isLive != true && m.duration != d) mediaItem.add(m.copyWith(duration: d));
    });
  }

  static const _state = {
    ProcessingState.idle: AudioProcessingState.idle,
    ProcessingState.loading: AudioProcessingState.loading,
    ProcessingState.buffering: AudioProcessingState.buffering,
    ProcessingState.ready: AudioProcessingState.ready,
    ProcessingState.completed: AudioProcessingState.completed,
  };

  void _show() {
    final a = Player.audio;
    final live = Player.current.value?.live == true;
    final next = Player.hasNext;
    final controls = [
      MediaControl.skipToPrevious,
      if (!live) MediaControl.rewind,
      a.playing ? MediaControl.pause : MediaControl.play,
      if (!live) MediaControl.fastForward,
      if (next) MediaControl.skipToNext,
    ];
    final play = controls.indexWhere((c) => c == MediaControl.play || c == MediaControl.pause);
    playbackState.add(playbackState.value.copyWith(
      controls: controls,
      // The notification's small view: ±10 around play (play alone for the radio).
      androidCompactActionIndices: live ? [play] : [play - 1, play, play + 1],
      systemActions: live ? const {} : const {MediaAction.seek, MediaAction.seekForward, MediaAction.seekBackward},
      processingState: _state[a.processingState]!,
      playing: a.playing,
      updatePosition: a.position,
      bufferedPosition: a.bufferedPosition,
      speed: a.speed,
    ));
  }

  @override
  Future<void> play() => Player.resume();

  @override
  Future<void> pause() => Player.audio.pause();

  @override
  Future<void> stop() => Player.stop();

  @override
  Future<void> seek(Duration position) => Player.seek(position);

  @override
  Future<void> fastForward() => Player.skip(10);

  @override
  Future<void> rewind() => Player.skip(-10);

  @override
  Future<void> skipToNext() => Player.next();

  @override
  Future<void> skipToPrevious() => Player.previous();
}
