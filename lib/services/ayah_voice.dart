import 'dart:async';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import 'ayah_audio.dart';
import 'ayah_clip.dart';
import 'quran_tools.dart';
import 'reciters.dart';
import 'store.dart';

/// The mushaf's recitation, ayah by ayah, in the voice of any reciter (v1.66.1; it was only Mishary's).
///
/// EveryAyah has a file per ayah; the others are cut from mp3quran.net's surah files by their published
/// timings ([AyahCutter]). The next ayah is fetched while this one plays, so the recitation runs on.
class AyahVoice {
  static const _key = 'mushafReciter', _alafasy = 'Alafasy_128kbps';

  /// The files kept: what is playing, what comes next and what was just heard.
  static const keep = 60;

  /// The mushaf's reciter: the one chosen in it, else the app's default reciter when he can be followed
  /// ayah by ayah, else Mishary.
  static Future<ClipReciter> reciter() async {
    final saved = await Store.get<String>(_key, '');
    if (saved.isNotEmpty) return findClipReciter(saved);
    final all = await allClipReciters();
    final c = await Reciters.choice();
    final server = '${c['server']}';
    return all.where((r) => r.timed && r.server == server && c['moshafId'] != 123).firstOrNull ?? all.firstWhere((r) => r.folder == _alafasy);
  }

  static Future<void> choose(ClipReciter r) => Store.set(_key, r.folder);

  static String _n(int x) => x.toString().padLeft(3, '0');

  static Future<Directory> _dir() async => Directory('${(await getTemporaryDirectory()).path}/mushaf-audio')..createSync(recursive: true);

  static final _loading = <String, Future<File>>{};

  static Future<String> _url(ClipReciter r, int s, int a) async => r.folder == _alafasy ? await QuranTools.ayahAudioUrl(s, a) : clipAudioUrl(r, s, a);

  static String _name(ClipReciter r, int s, int a) => '${r.folder}-${_n(s)}${_n(a)}.mp3';

  /// The ayah on the phone, fetched once however many ask for it.
  static Future<File> file(ClipReciter r, int s, int a, {required String surah}) {
    final name = _name(r, s, a);
    return _loading[name] ??= () async {
      try {
        final dir = await _dir(), f = File('${dir.path}/$name');
        if (f.existsSync() && f.lengthSync() > 400) return f;
        final List<int> bytes;
        if (r.timed) {
          final cut = await AyahCutter.ayah(read: r.read, server: r.server!, s: s, a: a, ayahs: await AyahTexts.ayahCount(s), surah: surah, cacheDir: dir);
          bytes = cut!;
        } else {
          final res = await http.get(Uri.parse(await _url(r, s, a))).timeout(const Duration(seconds: 40));
          if (res.statusCode != 200 || res.bodyBytes.length < 400) throw HttpException('${res.statusCode}');
          bytes = res.bodyBytes;
        }
        // Whole or not at all: a file cut short by closing the app would play as half an ayah.
        final part = File('${f.path}.part');
        await part.writeAsBytes(bytes, flush: true);
        await part.rename(f.path);
        prune(dir);
        return f;
      } finally {
        unawaited(Future(() => _loading.remove(name)));
      }
    }();
  }

  /// What the player is given for an ayah: its file, or the address itself when it has one and isn't fetched yet.
  static Future<String> source(ClipReciter r, int s, int a, {required String surah}) async {
    if (!r.has(s)) throw ClipAudioError('لم تُسجَّل $surah بصوت ${r.name}، اختر قارئًا آخر');
    if (!r.timed && !_loading.containsKey(_name(r, s, a))) {
      final f = File('${(await _dir()).path}/${_name(r, s, a)}');
      if (!f.existsSync()) return _url(r, s, a);
    }
    return Uri.file((await file(r, s, a, surah: surah)).path).toString();
  }

  /// Fetches an ayah ahead of its turn; if it fails, its turn tries again and says why.
  static void prepare(ClipReciter r, int s, int a, {required String surah}) {
    if (!r.has(s)) return;
    unawaited(file(r, s, a, surah: surah).then<void>((_) {}, onError: (_) {}));
  }

  /// Keeps the newest [keep] ayat: a whole khatma would otherwise fill the phone.
  static void prune(Directory dir) {
    try {
      final files = [for (final f in dir.listSync().whereType<File>()) if (f.path.endsWith('.mp3')) (f, f.lastModifiedSync())]..sort((a, b) => b.$2.compareTo(a.$2));
      for (final (f, _) in files.skip(keep)) {
        f.deleteSync();
      }
    } catch (_) {}
  }
}
