import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:http/http.dart' as http;

/// A reason the video cannot use this reciter, said as the person reads it.
class ClipAudioError implements Exception {
  final String message;
  const ClipAudioError(this.message);
  @override
  String toString() => message;
}

/// The recording's bitrate varies, so a time is not a byte offset: it is cut from the whole file ([Mp3Index]).
class VariableBitrate extends ClipAudioError {
  final int total;
  const VariableBitrate(this.total) : super('تلاوة هذا القارئ لا يمكن تقطيعها آيةً آية، اختر قارئًا آخر');
}

/// Where one ayah sits in a surah recording, in milliseconds. Ayah 0 is what comes before the first ayah.
class TimedAyah {
  final int ayah, from, to;
  const TimedAyah(this.ayah, this.from, this.to);
}

const _br1 = [0, 32, 40, 48, 56, 64, 80, 96, 112, 128, 160, 192, 224, 256, 320];
const _br2 = [0, 8, 16, 24, 32, 40, 48, 56, 64, 80, 96, 112, 128, 144, 160];
const _rates = {
  3: [44100, 48000, 32000],
  2: [22050, 24000, 16000],
  0: [11025, 12000, 8000],
};

/// The MP3 (layer III) frame that starts at [i], if one does: its bitrate and length in bytes.
({int kbps, int size})? mp3Frame(Uint8List b, int i) {
  if (i < 0 || i + 4 > b.length || b[i] != 0xff || (b[i + 1] & 0xe0) != 0xe0) return null;
  final ver = (b[i + 1] >> 3) & 3, layer = (b[i + 1] >> 1) & 3, bri = b[i + 2] >> 4, sri = (b[i + 2] >> 2) & 3, pad = (b[i + 2] >> 1) & 1;
  if (ver == 1 || layer != 1 || bri == 0 || bri == 15 || sri == 3) return null;
  final kbps = (ver == 3 ? _br1 : _br2)[bri], rate = _rates[ver]![sri], perFrame = ver == 3 ? 1152 : 576;
  return (kbps: kbps, size: (perFrame / 8 * kbps * 1000 / rate).floor() + pad);
}

/// How long the frame at [i] plays, in milliseconds.
double mp3FrameMs(Uint8List b, int i) {
  final ver = (b[i + 1] >> 3) & 3;
  return (ver == 3 ? 1152 : 576) * 1000 / _rates[ver]![(b[i + 2] >> 2) & 3];
}

/// Every frame of a whole MP3, by its exact time: cuts a variable-bitrate recording as precisely (v1.66.1).
class Mp3Index {
  final Uint8List bytes;
  final _at = <int>[], _ms = <double>[];
  int _end = 0;
  double ms = 0;

  Mp3Index(this.bytes) {
    var p = 0;
    if (bytes.length > 10 && bytes[0] == 0x49 && bytes[1] == 0x44 && bytes[2] == 0x33) p = 10 + ((bytes[6] << 21) | (bytes[7] << 14) | (bytes[8] << 7) | bytes[9]);
    p = mp3Sync(bytes, p);
    var first = true;
    while (p >= 0 && p < bytes.length) {
      final f = mp3Frame(bytes, p);
      if (f == null) {
        // A tag in the middle or at the end: go on from the next real frame.
        p = mp3Sync(bytes, p + 1);
        continue;
      }
      if (p + f.size > bytes.length) break;
      // The first frame may only describe the file; it is silent and not counted.
      final tag = first ? latin1.decode(Uint8List.sublistView(bytes, p, p + f.size), allowInvalid: true) : '';
      first = false;
      if (!tag.contains('Xing') && !tag.contains('VBRI') && !tag.contains('Info')) {
        _at.add(p);
        _ms.add(ms);
        ms += mp3FrameMs(bytes, p);
      }
      p += f.size;
      _end = p;
    }
  }

  /// The frame playing at [t].
  int _find(num t) {
    var a = 0, z = _ms.length;
    while (a < z) {
      final m = (a + z) ~/ 2;
      _ms[m] < t ? a = m + 1 : z = m;
    }
    return a;
  }

  Uint8List cut(int fromMs, int toMs) {
    final a = _find(fromMs), z = _find(toMs);
    if (a >= _at.length || z <= a) throw const ClipAudioError('تعذّر تقطيع التلاوة، اختر قارئًا آخر');
    return Uint8List.sublistView(bytes, _at[a], z < _at.length ? _at[z] : _end);
  }
}

/// The first frame at or after [from] that is followed by another frame (so it is not a chance 0xFF byte).
int mp3Sync(Uint8List b, int from) {
  for (var i = math.max(0, from); i + 4 <= b.length; i++) {
    final f = mp3Frame(b, i);
    if (f != null && mp3Frame(b, i + f.size) != null) return i;
  }
  return -1;
}

/// Where the audio of a constant-bitrate MP3 starts, its bitrate, and the file's size.
class Mp3Info {
  final int start, kbps, total;
  const Mp3Info(this.start, this.kbps, this.total);
  double get bytesPerMs => kbps / 8;
  int get ms => ((total - start) / bytesPerMs).round();
}

/// Cuts single ayat out of mp3quran.net's surah recordings, by their published ayah timings (v1.62).
///
/// The files are constant-bitrate MP3, so a time is a byte offset: each ayah is one small ranged download
/// of whole frames, which every phone's decoder plays as a file of its own.
class AyahCutter {
  static final _timings = <String, Future<List<TimedAyah>>>{};
  static final _heads = <String, Future<Mp3Info>>{};

  /// Clears what was learned about files and timings (tests).
  static void forget() {
    _timings.clear();
    _heads.clear();
    _whole.clear();
    _ownAll = null;
  }

  /// A variable-bitrate surah is downloaded whole, up to this size (about an hour and a half).
  static const wholeMax = 90 * 1024 * 1024;
  static final _whole = <String, Future<Mp3Index>>{};

  static Future<Mp3Index> _indexOf(String url, int total, Directory cacheDir) {
    // Only the surah being heard is held in memory.
    _whole.removeWhere((k, _) => k != url);
    return _once(_whole, url, () async {
      if (total > wholeMax) throw const ClipAudioError('هذه السورة طويلة على تقطيع تلاوة هذا القارئ، اختر قارئًا آخر لها');
      final f = File('${cacheDir.path}/${Uri.parse(url).pathSegments.join('_')}.surah');
      if (!f.existsSync() || f.lengthSync() != total) {
        final r = await http.get(Uri.parse(url)).timeout(const Duration(minutes: 4));
        if (r.statusCode != 200 || r.bodyBytes.length < 4096) throw HttpException('${r.statusCode}');
        for (final old in cacheDir.listSync().whereType<File>().where((x) => x.path.endsWith('.surah'))) {
          old.deleteSync();
        }
        await f.writeAsBytes(r.bodyBytes, flush: true);
      }
      return Mp3Index(await f.readAsBytes());
    });
  }

  static String surahUrl(String server, int s) => '$server${s.toString().padLeft(3, '0')}.mp3';

  /// A shared future per key, forgotten if it fails so a retry asks again.
  static Future<T> _once<T>(Map<String, Future<T>> m, String k, Future<T> Function() f) {
    final had = m[k];
    if (had != null) return had;
    final n = f();
    m[k] = n;
    n.then((_) {}, onError: (_) {
      m.remove(k);
    });
    return n;
  }

  static Future<(Uint8List, int)> _range(String url, int a, int z) async {
    final c = http.Client();
    try {
      final req = http.Request('GET', Uri.parse(url))..headers['Range'] = 'bytes=$a-$z';
      final res = await c.send(req).timeout(const Duration(seconds: 40));
      // A server that ignores the range would send the whole surah: stop it rather than download it.
      if (res.statusCode != 206) throw HttpException('${res.statusCode}');
      final body = await res.stream.toBytes().timeout(const Duration(seconds: 60));
      final total = int.tryParse((res.headers['content-range'] ?? '').split('/').last) ?? 0;
      return (body, total);
    } finally {
      c.close();
    }
  }

  /// Readings from here on are the app's own timings (assets/data/own_timings.json), not mp3quran.net's.
  static const ownFrom = 90000;

  /// Reads the bundled timings; set by the app (this file knows nothing of Flutter).
  static Future<String> Function()? ownTimings;

  static Future<Map>? _ownAll;
  static Future<Map> _ownOf(int read) async => ((await (_ownAll ??= ownTimings!().then((x) => jsonDecode(x) as Map)))['$read'] as Map?) ?? const {};

  /// A surah's recording. An app-timed reciter may have some surahs in another place, where the same
  /// recording has a constant bitrate (an ayah is then a small download, not the whole surah).
  static Future<String> _fileUrl(int read, String server, int s) async {
    final files = read < ownFrom ? null : (await _ownOf(read))['files'] as Map?;
    return files?['$s'] as String? ?? surahUrl(server, s);
  }

  static Future<List<TimedAyah>> _own(int read, int s) => _once(_timings, '$read:$s', () async {
    // Where each ayah starts, then where the last one ends.
    final starts = (await _ownOf(read))['starts'] as Map?;
    final t = [for (final x in starts?['$s'] as List? ?? const []) (x as num).toInt()];
    return [
      if (t.isNotEmpty && t.first > 0) TimedAyah(0, 0, t.first),
      for (var i = 0; i + 1 < t.length; i++) TimedAyah(i + 1, t[i], t[i + 1]),
    ];
  });

  /// The ayah timings of surah [s] in reading [read], kept in [cacheDir] for the next video.
  static Future<List<TimedAyah>> timings(int read, int s, Directory cacheDir) => read >= ownFrom ? _own(read, s) : _once(_timings, '$read:$s', () async {
    final f = File('${cacheDir.path}/mq$read-${s.toString().padLeft(3, '0')}.json');
    String? text;
    if (f.existsSync()) text = await f.readAsString();
    if (text == null) {
      final r = await http.get(Uri.parse('https://www.mp3quran.net/api/v3/ayat_timing?surah=$s&read=$read')).timeout(const Duration(seconds: 30));
      if (r.statusCode != 200) throw HttpException('${r.statusCode}');
      text = utf8.decode(r.bodyBytes);
    }
    final list = [
      for (final x in jsonDecode(text) as List)
        TimedAyah((x['ayah'] as num).toInt(), (x['start_time'] as num).toInt(), (x['end_time'] as num).toInt()),
    ];
    if (!f.existsSync() && list.isNotEmpty) await f.writeAsString(text);
    return list;
  });

  static Future<Mp3Info> head(String url) => _once(_heads, url, () async {
    var (b, total) = await _range(url, 0, 16383);
    var p = 0;
    if (b.length > 10 && b[0] == 0x49 && b[1] == 0x44 && b[2] == 0x33) p = 10 + ((b[6] << 21) | (b[7] << 14) | (b[8] << 7) | b[9]);
    var base = 0;
    if (p + 4096 > b.length) {
      base = p;
      b = (await _range(url, p, p + 16383)).$1;
    }
    final at = mp3Sync(b, p - base);
    if (at < 0 || total <= 0) throw const ClipAudioError('تعذّر قراءة ملف التلاوة، اختر قارئًا آخر');
    final first = mp3Frame(b, at)!;
    final tag = latin1.decode(b.sublist(at, math.min(b.length, at + first.size)), allowInvalid: true);
    // A variable bitrate has no fixed bytes per second, so it cannot be cut by offset.
    var same = !tag.contains('Xing') && !tag.contains('VBRI');
    for (var q = at + first.size, n = 0; same && n < 200; n++) {
      final f = mp3Frame(b, q);
      if (f == null) break;
      same = f.kbps == first.kbps;
      q += f.size;
    }
    if (!same) throw VariableBitrate(total);
    return Mp3Info(base + at + (tag.contains('Info') ? first.size : 0), first.kbps, total);
  });

  /// The whole frames from [fromMs] to [toMs].
  static Future<Uint8List> cut(String url, Mp3Info h, int fromMs, int toMs) async {
    final a = (h.start + fromMs * h.bytesPerMs).round(), z = (h.start + toMs * h.bytesPerMs).round();
    final a0 = math.max(0, a - 1500), z0 = math.min(h.total - 1, z + 1500);
    final (b, _) = await _range(url, a0, z0);
    final s = mp3Sync(b, a - a0);
    var e = z >= h.total - 1 ? b.length : mp3Sync(b, z - a0);
    if (e < 0) e = b.length;
    if (s < 0 || e - s < 400) throw const ClipAudioError('تعذّر تقطيع التلاوة، اختر قارئًا آخر');
    // Stop before anything that is not a frame, such as a tag at the end of the file.
    var q = s;
    while (q < e) {
      final f = mp3Frame(b, q);
      if (f == null) break;
      q += f.size;
    }
    return Uint8List.sublistView(b, s, math.min(q, b.length));
  }

  /// Where the recitation before the first ayah is (the basmala, sometimes with the isti'adha), if it has one.
  static (int, int)? basmalaSpan(List<TimedAyah> t) {
    for (final x in t) {
      if (x.ayah == 0 && x.to - x.from >= 1500 && x.to - x.from <= 20000) return (x.from, x.to);
    }
    for (final x in t) {
      if (x.ayah == 1 && x.from >= 1500 && x.from <= 20000) return (0, x.from);
    }
    return null;
  }

  /// One ayah of [server]'s surah [s] (0 for its basmala), or null when it has no basmala of its own.
  /// [ayahs] is the surah's ayah count in the Hafs mushaf, checked against the timings so the words
  /// heard are always the words on the slide.
  static Future<Uint8List?> ayah({
    required int read,
    required String server,
    required int s,
    required int a,
    required int ayahs,
    required String surah,
    required Directory cacheDir,
  }) async {
    final t = await timings(read, s, cacheDir);
    final numbered = t.where((x) => x.ayah >= 1).toList();
    final unusable = ClipAudioError('لا يتوفر توقيت دقيق لآيات $surah بصوت هذا القارئ، اختر قارئًا آخر');
    if (numbered.length != ayahs || numbered.last.ayah != ayahs) throw unusable;
    final url = await _fileUrl(read, server, s);
    Mp3Info? h;
    Mp3Index? whole;
    try {
      h = await head(url);
    } on VariableBitrate catch (e) {
      whole = await _indexOf(url, e.total, cacheDir);
    }
    final ms = h?.ms ?? whole!.ms.round();
    Future<Uint8List> part(int from, int to) async => h != null ? await cut(url, h, from, to) : whole!.cut(from, to);
    // A file much shorter or longer than its timings is a different recording from the one they were made for.
    final last = numbered.last.to;
    if (ms < last - 1500 || ms > last + math.max(60000, last * 0.15)) throw unusable;
    if (a == 0) {
      final span = basmalaSpan(t);
      return span == null ? null : part(span.$1, span.$2);
    }
    final x = numbered.firstWhere((x) => x.ayah == a, orElse: () => throw unusable);
    if (x.to - x.from < 300) throw unusable;
    return part(x.from, x.to);
  }
}
