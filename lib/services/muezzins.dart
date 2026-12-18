import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'adhan.dart';

/// A muezzin whose adhan can be chosen: the one shipped in the app, or a recording from a free source
/// (assets/data/muezzins.json, credited in «عن التطبيق»), downloaded once and played offline after.
class Muezzin {
  final String id, nameAr, nameEn, place, region, url, source, sourcePage, licence, credit;
  final String? fajrUrl;
  final int bytes, seconds;
  /// A low-bitrate copy (the only one found): still usable, but it sounds thin.
  final bool low;
  const Muezzin({required this.id, required this.nameAr, this.nameEn = '', this.place = '', this.region = 'other', this.url = '', this.fajrUrl, this.bytes = 0, this.seconds = 0, this.low = false, this.source = '', this.sourcePage = '', this.licence = '', this.credit = ''});

  bool get bundled => id == Muezzins.bundledId;

  factory Muezzin.fromJson(Map j) => Muezzin(
        id: '${j['id']}',
        nameAr: '${j['nameAr'] ?? j['nameEn'] ?? j['id']}',
        nameEn: '${j['nameEn'] ?? ''}',
        place: '${j['place'] ?? ''}',
        url: '${j['url'] ?? ''}',
        fajrUrl: (j['fajrUrl'] as String?)?.isNotEmpty == true ? j['fajrUrl'] as String : null,
        bytes: (j['bytes'] as num?)?.toInt() ?? 0,
        source: '${j['source'] ?? ''}',
        sourcePage: '${j['sourcePage'] ?? ''}',
        licence: '${j['licence'] ?? ''}',
        region: '${j['region'] ?? 'other'}',
        seconds: (j['seconds'] as num?)?.toInt() ?? 0,
        low: j['low'] == true,
        credit: '${j['credit'] ?? ''}',
      );
}

class Muezzins {
  static const bundledId = 'bundled';
  static const bundled = Muezzin(
    id: bundledId,
    nameAr: 'الأذان المرفق بالتطبيق',
    nameEn: 'Built-in adhan',
    place: 'يعمل دون إنترنت',
    region: 'here',
    seconds: 154,
    credit: 'Adam-synagda',
    source: 'Wikimedia Commons',
    sourcePage: 'https://commons.wikimedia.org/wiki/File:Beautiful_adhan.mp3',
    licence: 'CC0',
  );

  static List<Muezzin>? _list;
  static String? _dir;
  static final Set<String> _have = {};

  /// iPhone: Library/Sounds, where each chosen adhan's first half-minute is kept as an alert sound
  /// (`m_ID.caf`, made by [Adhan.makeSound] when it is downloaded). The full recording stays in [_dir],
  /// for «استمع» and for the rest of the adhan when its alert is tapped.
  static String? _sounds;

  /// iPhone: Library/Sounds (after [init]), where alert sounds must be to play.
  static String? get soundsDir => _sounds;

  static bool get _ios => defaultTargetPlatform == TargetPlatform.iOS;

  static String _caf(String id) => 'm_$id.caf';

  /// Downloads in progress: id → 0..1.
  static final ValueNotifier<Map<String, double>> progress = ValueNotifier(const {});

  /// Bumped whenever a recording is added or removed.
  static final ValueNotifier<int> changed = ValueNotifier(0);

  static Future<void> init() async {
    if (_dir != null) return;
    try {
      final d = Directory('${(await getApplicationDocumentsDirectory()).path}/muezzins');
      if (!d.existsSync()) d.createSync(recursive: true);
      _dir = d.path;
      for (final f in d.listSync().whereType<File>()) {
        if (f.path.endsWith('.mp3') && f.lengthSync() > 20000) _have.add(f.uri.pathSegments.last);
      }
      if (_ios) {
        final s = Directory('${(await getLibraryDirectory()).path}/Sounds');
        if (!s.existsSync()) s.createSync(recursive: true);
        _sounds = s.path;
        for (final f in s.listSync().whereType<File>()) {
          final n = f.uri.pathSegments.last;
          if (n.startsWith('m_') && n.endsWith('.caf') && !n.endsWith('.tmp.caf')) _have.add(n);
        }
      }
    } catch (e) {
      debugPrint('muezzins init failed: $e');
    }
  }

  static Future<List<Muezzin>> all() async {
    await init();
    if (_list != null) return _list!;
    final out = <Muezzin>[bundled];
    try {
      final j = jsonDecode(await rootBundle.loadString('assets/data/muezzins.json'));
      for (final m in (j is Map ? j['muezzins'] : j) as List) {
        final x = Muezzin.fromJson(m as Map);
        if (x.url.startsWith('https://') && x.id != bundledId) out.add(x);
      }
    } catch (e) {
      debugPrint('muezzins catalog failed: $e');
    }
    return _list = out;
  }

  static Future<Muezzin> byId(String id) async => (await all()).firstWhere((m) => m.id == id, orElse: () => bundled);

  static String _file(String id, bool fajr) => '$id${fajr ? '_fajr' : ''}.mp3';

  /// Downloaded (always true for the built-in adhan)? On iPhone also made into an alert sound.
  static bool has(String id) => id == bundledId || (_have.contains(_file(id, false)) && (!_ios || _have.contains(_caf(id))));

  /// iPhone: the alert sound for this muezzin (the app's own adhan.caf when his isn't here).
  static String alertSound(String id) => id != bundledId && has(id) ? _caf(id) : 'adhan.caf';

  static bool hasFajr(String id) => _have.contains(_file(id, true));

  /// What the player plays for this muezzin: the downloaded file (the Fajr one for Fajr, when the
  /// recording has «الصلاة خير من النوم»), else the built-in adhan.
  static String ref(String id, {bool fajr = false}) {
    if (id == bundledId || _dir == null) return 'raw:adhan';
    if (fajr && hasFajr(id)) return 'file:$_dir/${_file(id, true)}';
    if (has(id)) return 'file:$_dir/${_file(id, false)}';
    return 'raw:adhan';
  }

  /// To listen before downloading: the file if it is here, else the recording online.
  static String previewRef(Muezzin m) => has(m.id) ? ref(m.id) : 'url:${m.url}';

  /// Downloads the adhan (and its Fajr version, when there is one). Returns an error in Arabic, or null.
  static Future<String?> download(Muezzin m) async {
    await init();
    if (m.bundled || _dir == null) return null;
    if (progress.value.containsKey(m.id)) return null;
    progress.value = {...progress.value, m.id: 0};
    try {
      // A recording already here (iPhone, when its alert sound couldn't be made last time) isn't fetched again.
      final err = _have.contains(_file(m.id, false)) ? null : await _get(m.url, _file(m.id, false), (p) => progress.value = {...progress.value, m.id: m.fajrUrl == null ? p : p * 0.7});
      if (err != null) return err;
      if (m.fajrUrl != null && !hasFajr(m.id)) await _get(m.fajrUrl!, _file(m.id, true), (p) => progress.value = {...progress.value, m.id: 0.7 + p * 0.3});
      if (_ios) {
        final s = _sounds;
        if (s == null || !await Adhan.makeSound('$_dir/${_file(m.id, false)}', '$s/${_caf(m.id)}')) {
          return 'تعذّر تجهيز صوت الأذان، حاول مرة أخرى';
        }
        _have.add(_caf(m.id));
      }
      changed.value++;
      return null;
    } finally {
      progress.value = {...progress.value}..remove(m.id);
    }
  }

  static Future<String?> _get(String url, String name, void Function(double) onProgress) async {
    final client = http.Client();
    final tmp = File('$_dir/$name.part');
    try {
      final res = await client.send(http.Request('GET', Uri.parse(url))..headers['User-Agent'] = 'ghars-app');
      if (res.statusCode != 200) return 'تعذّر التحميل (${res.statusCode})';
      final type = res.headers['content-type'] ?? '';
      if (type.contains('html')) return 'الرابط لا يعطي ملف صوت';
      final total = res.contentLength ?? 0;
      final sink = tmp.openWrite();
      var got = 0;
      await for (final chunk in res.stream.timeout(const Duration(seconds: 30))) {
        sink.add(chunk);
        got += chunk.length;
        if (total > 0) onProgress(got / total);
      }
      await sink.close();
      if (got < 20000) {
        tmp.deleteSync();
        return 'الملف غير صالح';
      }
      tmp.renameSync('$_dir/$name');
      _have.add(name);
      return null;
    } on SocketException {
      return 'لا يوجد اتصال بالإنترنت';
    } catch (e) {
      debugPrint('muezzin download failed: $e');
      return 'تعذّر التحميل، حاول مرة أخرى';
    } finally {
      client.close();
      if (tmp.existsSync()) {
        try {
          tmp.deleteSync();
        } catch (_) {}
      }
    }
  }

  static Future<void> delete(String id) async {
    await init();
    if (id == bundledId || _dir == null) return;
    for (final f in [_file(id, false), _file(id, true), if (_ios) _caf(id)]) {
      final x = File(_path(f));
      if (x.existsSync()) x.deleteSync();
      _have.remove(f);
    }
    changed.value++;
  }

  static String _path(String name) => name.endsWith('.caf') ? '$_sounds/$name' : '$_dir/$name';

  /// Megabytes taken by the downloaded recordings (and, on iPhone, their alert sounds).
  static double usedMb() {
    if (_dir == null) return 0;
    var b = 0;
    for (final f in _have) {
      final x = File(_path(f));
      if (x.existsSync()) b += x.lengthSync();
    }
    return b / 1048576;
  }
}
