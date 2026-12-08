import 'dart:convert';
import 'package:flutter/services.dart' show rootBundle;
import 'package:http/http.dart' as http;
import 'store.dart';

class Moshaf {
  final int id;
  final String name, server, surahList;
  final int? qa; // QuranicAudio qari id
  /// A file per surah when the names don't follow `NNN.mp3` (extra reciters gathered from several places).
  final Map<int, String>? files;
  /// Selections (mostly recorded at gatherings): a file may hold only part of its surah.
  final bool partial;
  /// Where this recitation comes from when it differs from its reciter's (extra reciters gathered from several places).
  final String? source;
  Moshaf(this.id, this.name, this.server, this.surahList, {this.qa, this.files, this.partial = false, this.source});
  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'server': server, 'surah_list': surahList, if (qa != null) 'qa': qa};
  static Moshaf fromJson(Map j) => Moshaf(j['id'], j['name'], j['server'], j['surah_list'] ?? '', qa: j['qa']);
  List<int> get surahs => surahList.split(',').map((x) => int.tryParse(x) ?? 0).where((x) => x > 0).toList();

  /// The audio of surah [n].
  String url(int n) => files?[n] ?? surahUrl(server, n);

  /// The whole Quran, file after file in `NNN.mp3`: it can be the mushaf's default reciter, which plays on to the end.
  bool get complete => files == null && !partial && surahs.length == 114;
}

class Reciter {
  final String id, name, source;
  final List<Moshaf> moshaf;
  Reciter(this.id, this.name, this.source, this.moshaf);
  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'source': source, 'moshaf': [for (final m in moshaf) m.toJson()]};
  static Reciter fromJson(Map j) => Reciter(j['id'], j['name'], j['source'], [for (final m in j['moshaf']) Moshaf.fromJson(m)]);
}

const styles = [
  ('all', 'الكل'),
  ('fav', 'المفضّلون'),
  ('murattal', 'مرتّل'),
  ('mujawwad', 'مجوّد'),
  ('muallim', 'معلّم للأطفال'),
  ('other', 'روايات أخرى'),
  ('taraweeh', 'تراويح الحرمين'),
  ('translation', 'مع ترجمة'),
];

String styleOf(Moshaf m) {
  final n = m.name;
  if (n.contains('تراويح')) return 'taraweeh';
  if (n.contains('ترجمة')) return 'translation';
  if (n.contains('المعلم')) return 'muallim';
  if (n.contains('المجود') || n.contains('مجود')) return 'mujawwad';
  return 'murattal';
}

String riwayaOf(Moshaf m) {
  final head = m.name.split(' - ').first.replaceAll(RegExp(r'\s+'), ' ').replaceFirst(RegExp(r'^برواية '), '').trim();
  return RegExp('عن|رواية|قراءة').hasMatch(head) ? head : 'حفص عن عاصم';
}

bool isHafs(Moshaf m) => riwayaOf(m).startsWith('حفص');

String surahUrl(String server, int n) => '${server.endsWith('/') ? server : '$server/'}${n.toString().padLeft(3, '0')}.mp3';

const _api = 'https://www.mp3quran.net/api/v3';
const _qa = 'https://quranicaudio.com/api';
const _qaFiles = 'https://download.quranicaudio.com/quran/';
const _week = Duration(days: 7);

String _plainName(String s) => s
    .replaceAll(RegExp(r'[ً-ْٰـ]'), '')
    .replaceAll(RegExp('[أإآ]'), 'ا')
    .replaceAll('ة', 'ه')
    .replaceAll('ى', 'ي')
    .replaceAll(RegExp(r'\s+'), '')
    .replaceFirst(RegExp('^ال'), '');

/// Fetches JSON, keeps it a week, and falls back to the saved copy when offline.
Future<dynamic> _cached(String key, String url) async {
  final c = await Store.get<Map?>(key, null);
  if (c != null && DateTime.now().millisecondsSinceEpoch - (c['at'] as num) < _week.inMilliseconds) return c['data'];
  try {
    final r = await http.get(Uri.parse(url)).timeout(const Duration(seconds: 25));
    final data = jsonDecode(utf8.decode(r.bodyBytes));
    await Store.set(key, {'at': DateTime.now().millisecondsSinceEpoch, 'data': data});
    return data;
  } catch (e) {
    if (c != null) return c['data'];
    rethrow;
  }
}

/// Where a bundled reciter's files come from (shown with them), or null for mp3quran and QuranicAudio.
String? sourceName(String src) => switch (src) {
      'archive' => 'أرشيف الإنترنت (archive.org)',
      'tvquran' => 'تي في قرآن (tvquran.com)',
      'mah-site' => 'الموقع الرسمي للقارئ',
      _ => null,
    };

/// A recitation as `assets/data/extra_reciters.json` holds it: a server with `NNN.mp3` files, or a file per surah.
Moshaf _bundled(Map m, int id) => Moshaf(id, '${m['name']}', '${m['server'] ?? ''}', (m['surahs'] as List).join(','),
    files: m['files'] == null ? null : {for (final e in (m['files'] as Map).entries) int.parse('${e.key}'): '${e.value}'},
    partial: m['partial'] == true,
    source: m['src'] == null ? null : '${m['src']}');

/// Reciters neither mp3quran nor QuranicAudio has (Mohamed Ahmed Hassan, al-Shahat Anwar, the Egyptian
/// radio sheikhs…), bundled with the app: `assets/data/extra_reciters.json` (Internet Archive, TvQuran and
/// the reciter's own site; only the surahs whose files were checked).
Future<List<Reciter>> extraReciters() async {
  final j = jsonDecode(await rootBundle.loadString('assets/data/extra_reciters.json')) as Map;
  var id = 800000;
  return [
    for (final r in j['reciters'] as List)
      Reciter('${r['id']}', '${r['name']}', '${(r['moshaf'] as List).first['src']}', [for (final m in r['moshaf'] as List) _bundled(m as Map, id++)]),
  ];
}

/// Recitations in another riwaya by reciters mp3quran already has (al-Juhani, Yusuf bin Nuh… in ad-Duri
/// 'an Abi 'Amr), from `attach` in `assets/data/extra_reciters.json`: `to` is the reciter's mp3quran id.
Future<List<(String to, String name, Moshaf moshaf)>> attachedRecitations() async {
  final j = jsonDecode(await rootBundle.loadString('assets/data/extra_reciters.json')) as Map;
  var id = 850000;
  return [
    for (final a in (j['attach'] as List? ?? const []))
      (
        '${a['to']}',
        '${a['name']}',
        _bundled(a['moshaf'] as Map, id++),
      ),
  ];
}

/// Adds each [attachedRecitations] entry to its mp3quran reciter (by id, else by name), unless that reciter
/// already has the riwaya; one whose reciter isn't in [list] (offline) shows as a reciter of its own.
void attachRecitations(List<Reciter> list, List<(String, String, Moshaf)> attached) {
  for (final (to, name, m) in attached) {
    final r = list.where((r) => r.id == to).firstOrNull ?? list.where((r) => _plainName(r.name) == _plainName(name)).firstOrNull;
    if (r == null) {
      list.add(Reciter('x-attach-${m.id}', name, m.source ?? 'archive', [m]));
    } else if (!r.moshaf.any((x) => riwayaOf(x) == riwayaOf(m) && styleOf(x) == styleOf(m))) {
      r.moshaf.add(m);
    }
  }
}

class Reciters {
  static List<Reciter>? _all;

  /// Every reciter from mp3quran and QuranicAudio (Haramain taraweeh, other riwayat, translations),
  /// and the ones the app carries itself ([extraReciters]).
  static Future<List<Reciter>> all() async {
    if (_all != null) return _all!;
    List<Reciter> mp3 = [];
    Object? failed;
    try {
      final mp3j = await _cached('reciters-mp3', '$_api/reciters?language=ar');
      mp3 = [
        for (final r in mp3j['reciters'])
          Reciter('${r['id']}', (r['name'] as String).trim(), 'mp3quran', [for (final m in r['moshaf']) Moshaf(m['id'], m['name'], m['server'], m['surah_list'] ?? '')]),
      ];
    } catch (e) {
      failed = e; // offline and never loaded: the bundled ones still show
    }
    List qa = [];
    try {
      qa = await _cached('reciters-qa', '$_qa/qaris') as List;
    } catch (_) {}
    final known = {for (final r in mp3) _plainName(r.name)};
    final all114 = List.generate(114, (i) => i + 1).join(',');
    final extra = <Reciter>[];
    for (final q in qa) {
      final arabic = ((q['arabic_name'] as String?)?.isNotEmpty == true ? q['arabic_name'] : q['name']) as String;
      final parts = arabic.split(' - ').map((x) => x.trim()).toList();
      final base = parts.first, variant = parts.length > 1 ? parts[1] : null;
      final section = q['section_id'];
      if (section == 1 && known.contains(_plainName(base))) continue;
      final label = switch (section) {
        2 => 'تراويح الحرمين - مرتل',
        3 => '${variant != null ? 'رواية $variant' : 'رواية أخرى'} - مرتل',
        4 => 'مع ترجمة معاني القرآن - مرتل',
        _ => 'حفص عن عاصم - مرتل',
      };
      extra.add(Reciter(
        'qa${q['id']}',
        section == 3 && variant != null ? '$base ($variant)' : (section == 4 ? base.replaceAll(RegExp(r' - .*'), '') : arabic),
        'quranicaudio',
        [Moshaf(900000 + (q['id'] as int), label, _qaFiles + q['relative_path'], all114, qa: q['id'])],
      ));
    }
    final known2 = {...known, for (final r in extra) _plainName(r.name)};
    final own = [for (final r in await extraReciters()) if (!known2.contains(_plainName(r.name))) r];
    attachRecitations(mp3.isEmpty ? own : mp3, await attachedRecitations());
    // Arabic names first (plain compareTo puts Latin letters before Arabic, so the few QuranicAudio
    // reciters without an Arabic name used to head the list).
    int latin(Reciter r) => RegExp(r'^[؀-ۿ]').hasMatch(r.name) ? 0 : 1;
    final list = [...mp3, ...extra, ...own]..sort((a, b) => latin(a) != latin(b) ? latin(a) - latin(b) : a.name.compareTo(b.name));
    if (failed != null && mp3.isEmpty && extra.isEmpty) {
      if (own.isEmpty) throw failed;
      return list; // not kept: the next visit tries the internet again
    }
    return _all = list;
  }

  /// Surahs actually available for a QuranicAudio qari.
  static Future<List<int>> qaSurahs(int qari) async {
    final j = await _cached('qa-files-$qari', '$_qa/qaris/$qari/audio_files/mp3') as List;
    final s = {for (final f in j) int.tryParse('${f['surah_id']}') ?? 0}..removeWhere((n) => n < 1 || n > 114);
    return s.toList()..sort();
  }

  static Future<List<String>> favs() async => List<String>.from(await Store.get<List>('favReciters', []));
  static Future<List<String>> toggleFav(String id) async {
    final f = await favs();
    f.contains(id) ? f.remove(id) : f.insert(0, id);
    await Store.set('favReciters', f);
    return f;
  }

  static Future<List<Map<String, dynamic>>> radios() async {
    final j = await _cached('radios', '$_api/radios?language=ar');
    return [for (final r in j['radios']) {'id': r['id'], 'name': (r['name'] as String).trim(), 'url': r['url']}];
  }

  /// Default reciter for the mushaf player.
  static Future<Map<String, dynamic>> choice() async => Map<String, dynamic>.from(await Store.get<Map>('reciterChoice', {
        'reciterId': '123',
        'moshafId': 123,
        'name': 'مشاري العفاسي',
        'server': 'https://cdn.mp3quran.net/audio/mishary-alafasy/r1/',
      }));
  static Future<void> setChoice(Reciter r, Moshaf m) => Store.set('reciterChoice', {'reciterId': r.id, 'moshafId': m.id, 'name': r.name, 'server': m.server});
}
