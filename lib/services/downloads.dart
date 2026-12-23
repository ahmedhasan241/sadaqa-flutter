import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import 'player.dart';
import 'store.dart';

/// «التنزيلات»: recitations and episodes saved on the phone, to listen to without internet (v1.62).
///
/// Each is kept by its track id, with the track itself so the list can play it offline. The files stay out of
/// the phone's backups: on Android in the app's no_backup folder, on iPhone marked so iCloud skips them, since
/// they can always be downloaded again. The player plays the saved file whenever there is one.
class Downloads {
  static const _key = 'downloads';
  static const _ch = MethodChannel('sadaqa/adhan');

  /// What is saved, by track id (the newest first), and how much of each running download has arrived.
  static final saved = ValueNotifier<List<Track>>(const []);
  static final progress = ValueNotifier<Map<String, double>>(const {});
  static final _sizes = <String, int>{};
  static final _stop = <String, http.Client>{};
  static Directory? _dir;
  static bool _loaded = false;

  @visibleForTesting
  static Directory? testDir;

  static Future<Directory> dir() async {
    if (_dir != null) return _dir!;
    Directory d;
    if (testDir != null) {
      d = testDir!;
    } else if (Platform.isAndroid) {
      // The app's own no_backup folder, beside its files (Context.getNoBackupFilesDir).
      d = Directory('${(await getApplicationSupportDirectory()).parent.path}/no_backup/audio');
    } else {
      d = Directory('${(await getApplicationSupportDirectory()).path}/audio');
    }
    if (!d.existsSync()) d.createSync(recursive: true);
    if (Platform.isIOS && testDir == null) {
      try {
        await _ch.invokeMethod('noBackup', {'path': d.path});
      } catch (_) {}
    }
    return _dir = d;
  }

  static String _name(String id) => '${id.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_')}.mp3';

  /// Reads the list once; a file that is gone (the phone cleared it) drops out of it.
  static Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    final d = await dir();
    final list = <Track>[];
    for (final j in await Store.get<List>(_key, [])) {
      try {
        final t = Track.fromJson(j as Map);
        final f = File('${d.path}/${_name(t.id)}');
        if (f.existsSync()) {
          list.add(t);
          _sizes[t.id] = f.lengthSync();
        }
      } catch (_) {}
    }
    saved.value = list;
  }

  static bool has(String id) => saved.value.any((t) => t.id == id);

  /// The saved file of track [id], if there is one, for the player.
  static String? pathOf(String id) {
    if (_dir == null || !has(id)) return null;
    final f = File('${_dir!.path}/${_name(id)}');
    return f.existsSync() ? f.path : null;
  }

  static int sizeOf(String id) => _sizes[id] ?? 0;
  static int get totalBytes => saved.value.fold(0, (a, t) => a + sizeOf(t.id));

  static void _progress(String id, double? v) {
    final m = Map<String, double>.of(progress.value);
    if (v == null) {
      m.remove(id);
    } else {
      m[id] = v;
    }
    progress.value = m;
  }

  /// The last download stopped because the phone has no space left.
  static bool lastFull = false;

  /// What to say when a download stopped: the phone full, or the connection.
  static String get failMessage =>
      lastFull ? 'مساحة الهاتف ممتلئة — احذف بعض الملفات وحاول مرة أخرى' : 'توقّف التنزيل، تحقق من الاتصال وحاول مرة أخرى';

  static bool _isFull(Object e) => e is FileSystemException && (e.osError?.errorCode == 28 || '${e.osError?.message}'.contains('No space'));

  /// Saves [t]; false if it could not be downloaded (no internet, the phone full, or stopped).
  static Future<bool> download(Track t) async {
    if (t.live || has(t.id) || progress.value.containsKey(t.id)) return has(t.id);
    await load();
    final d = await dir();
    final f = File('${d.path}/${_name(t.id)}'), part = File('${f.path}.part');
    final c = http.Client();
    _stop[t.id] = c;
    _progress(t.id, 0);
    lastFull = false;
    try {
      final res = await c.send(http.Request('GET', Uri.parse(t.url))).timeout(const Duration(seconds: 40));
      if (res.statusCode != 200) throw HttpException('${res.statusCode}');
      final total = res.contentLength ?? 0;
      final sink = part.openWrite();
      // A write that fails (the phone full) ends `done` with the error before close() is awaited:
      // listened to here, it is thrown below instead of reaching the app as an uncaught error.
      Object? writeError;
      unawaited(sink.done.then((_) {}, onError: (Object e) => writeError = e));
      var got = 0, shown = 0.0;
      try {
        await for (final chunk in res.stream.timeout(const Duration(seconds: 60))) {
          if (writeError != null) throw writeError!;
          sink.add(chunk);
          got += chunk.length;
          final p = total > 0 ? got / total : 0.0;
          if (p - shown >= 0.02) {
            shown = p;
            _progress(t.id, p);
          }
        }
      } finally {
        try {
          await sink.close();
        } catch (e) {
          writeError ??= e;
        }
      }
      if (writeError != null) throw writeError!;
      if (got < 1000 || (total > 0 && got < total)) throw const HttpException('short');
      await part.rename(f.path);
      _sizes[t.id] = got;
      saved.value = [t, ...saved.value.where((x) => x.id != t.id)];
      await _save();
      return true;
    } catch (e) {
      lastFull = _isFull(e);
      try {
        if (part.existsSync()) part.deleteSync();
      } catch (_) {}
      return false;
    } finally {
      c.close();
      _stop.remove(t.id);
      _progress(t.id, null);
    }
  }

  /// Stops a download that is running.
  static void cancel(String id) => _stop[id]?.close();

  /// «تحميل كل السور»: which list is downloading one by one (a reciter's recitation), or null.
  static final batch = ValueNotifier<String?>(null);
  static bool _stopBatch = false;

  /// Saves each of [tracks] not saved yet, one after another; true once all are saved.
  /// Stops at the first that fails (no internet), or when [stopAll] is called.
  static Future<bool> downloadAll(String group, List<Track> tracks) async {
    if (batch.value != null) return false;
    batch.value = group;
    _stopBatch = false;
    try {
      for (final t in tracks) {
        if (_stopBatch) return false;
        if (has(t.id)) continue;
        if (!await download(t)) return false;
      }
      return true;
    } finally {
      batch.value = null;
    }
  }

  static void stopAll() {
    _stopBatch = true;
    for (final c in _stop.values) {
      c.close();
    }
  }

  static Future<void> remove(String id) async {
    final d = await dir();
    final f = File('${d.path}/${_name(id)}');
    if (f.existsSync()) f.deleteSync();
    _sizes.remove(id);
    saved.value = saved.value.where((t) => t.id != id).toList();
    await _save();
  }

  static Future<void> removeAll() async {
    for (final t in [...saved.value]) {
      await remove(t.id);
    }
  }

  static Future<void> _save() => Store.set(_key, [for (final t in saved.value) t.toJson()]);

  @visibleForTesting
  static void reset() {
    _dir = null;
    _loaded = false;
    _sizes.clear();
    saved.value = const [];
    progress.value = const {};
    batch.value = null;
  }
}

/// «١٢٫٤ م.ب» for a size in bytes.
String sizeLabel(int bytes) {
  final mb = bytes / (1024 * 1024);
  final s = mb >= 100 ? mb.round().toString() : mb.toStringAsFixed(1);
  const digits = '٠١٢٣٤٥٦٧٨٩';
  return '${s.split('').map((c) => c == '.' ? '٫' : (int.tryParse(c) == null ? c : digits[int.parse(c)])).join()} م.ب';
}
