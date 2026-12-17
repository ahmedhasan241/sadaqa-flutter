import 'dart:convert';
import 'package:http/http.dart' as http;
import '../data/repo.dart';
import '../util/ar.dart' show dateKey;
import 'store.dart';
import 'tracker.dart';

const pageCount = 604;

/// Same normalisation as the RN app, so searches match with or without tashkeel.
String normalizeAr(String s) => s
    .replaceAll(RegExp(r'[ً-ٰٟـۖ-ۭ]'), '')
    .replaceAll(RegExp('[ٱأإآ]'), 'ا')
    .replaceAll('ى', 'ي')
    .replaceAll('ة', 'ه')
    .replaceAll('ؤ', 'و')
    .replaceAll('ئ', 'ي')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

class AyahHit {
  final int s, a, page;
  final String text, plain;
  AyahHit(this.s, this.a, this.page, this.text, this.plain);
}

const tafsirs = [
  ('ar.muyassar', 'الميسر'),
  ('ar.jalalayn', 'الجلالين'),
  ('ar.waseet', 'الوسيط'),
  ('ar.baghawi', 'البغوي'),
  ('ar.qurtubi', 'القرطبي'),
  ('ar.miqbas', 'تنوير المقباس'),
];

class QuranTools {
  static List<AyahHit>? _index;

  static Future<List<AyahHit>> _searchIndex() async {
    if (_index != null) return _index!;
    final q = await Repo.quran();
    final plain = (await Repo.load('quran_search')) as List;
    final out = <AyahHit>[];
    final pages = q['pages'] as List;
    for (var i = 0; i < pages.length; i++) {
      final ayahs = pages[i] as List;
      for (var j = 0; j < ayahs.length; j++) {
        out.add(AyahHit(ayahs[j][0], ayahs[j][1], i + 1, ayahs[j][2], normalizeAr((plain[i] as List)[j])));
      }
    }
    return _index = out;
  }

  static Future<(int total, List<AyahHit> items)> search(String query, {int limit = 200}) async {
    final q = normalizeAr(query);
    if (q.length < 2) return (0, <AyahHit>[]);
    final all = (await _searchIndex()).where((x) => x.plain.contains(q)).toList();
    return (all.length, all.take(limit).toList());
  }

  /// Page that holds surah [s] ayah [a].
  static Future<int> ayahPage(int s, int a) async {
    final q = await Repo.quran();
    final surahs = q['surahs'] as List, pages = q['pages'] as List;
    for (var p = surahs[s - 1]['page'] as int; p <= pageCount; p++) {
      final last = (pages[p - 1] as List).last;
      if (last[0] > s || (last[0] == s && last[1] >= a)) return p;
    }
    return surahs[s - 1]['page'];
  }

  static Future<int> globalAyah(int s, int a) async => ((await Repo.quran())['surahs'] as List)[s - 1]['start'] + a;

  static Future<String> ayahAudioUrl(int s, int a) async => 'https://cdn.islamic.network/quran/audio/128/ar.alafasy/${await globalAyah(s, a)}.mp3';

  /// Tafsir of one page ({"s:a": text}), fetched once and kept on the phone.
  /// One load per page and edition while the app is open: the tafsir sheet rebuilds often, and the
  /// same future keeps it from fetching again or flickering.
  static final _tafsirPages = <String, Future<Map<String, String>>>{};

  static Future<Map<String, String>> tafsirPage(int page, String edition) {
    final key = 'tafsirp-$edition-$page';
    return _tafsirPages[key] ??= _tafsirPage(key, page, edition)..catchError((Object _) {
      _tafsirPages.remove(key); // try again next time
      return <String, String>{};
    });
  }

  static Future<Map<String, String>> _tafsirPage(String key, int page, String edition) async {
    final cached = await Store.get<Map?>(key, null);
    if (cached != null) return Map<String, String>.from(cached);
    final r = await http.get(Uri.parse('https://api.alquran.cloud/v1/page/$page/$edition')).timeout(const Duration(seconds: 20));
    final j = jsonDecode(r.body);
    final out = <String, String>{for (final a in j['data']['ayahs']) '${a['surah']['number']}:${a['numberInSurah']}': a['text']};
    await Store.set(key, out);
    return out;
  }

  // ---- Bookmarks ----
  static Future<List<Map<String, dynamic>>> bookmarks() async => [for (final b in await Store.get<List>('bookmarks', [])) Map<String, dynamic>.from(b)];

  static Future<bool> toggleBookmark(int page, int s, int a) async {
    final b = await bookmarks();
    final i = b.indexWhere((x) => x['s'] == s && x['a'] == a);
    if (i >= 0) {
      b.removeAt(i);
    } else {
      b.insert(0, {'page': page, 's': s, 'a': a, 'at': DateTime.now().millisecondsSinceEpoch});
    }
    await Store.set('bookmarks', b);
    return i < 0;
  }

  // ---- Khatma: reading the next page in order moves the plan forward ----
  static Future<Map<String, dynamic>?> khatma() async {
    final k = await Store.get<Map?>('khatma', null);
    return k == null ? null : Map<String, dynamic>.from(k);
  }

  static Future<void> saveKhatma(Map<String, dynamic>? k) => Store.set('khatma', k);

  static Future<Map<String, dynamic>> startKhatma(int days) async {
    final prev = await khatma();
    final k = {'startedAt': DateTime.now().toIso8601String(), 'days': days, 'readTo': 0, 'completed': prev?['completed'] ?? 0};
    await saveKhatma(k);
    return k;
  }

  static int pagesPerDay(Map k) => (pageCount / (k['days'] as num)).ceil();

  /// v1.62.2: moves the khatma on to [page] (never back). Reaching the last page counts it as finished and keeps
  /// when (`finishedAt`), whether by reading in the mushaf or by «أنهيت ورد اليوم» on the last day (which used to
  /// skip the count).
  static Map<String, dynamic> advanceKhatma(Map k, int page, {DateTime? now}) {
    final n = Map<String, dynamic>.from(k);
    final was = (k['readTo'] as num).toInt();
    if (page <= was) return n;
    n['readTo'] = page.clamp(0, pageCount);
    if (was < pageCount && page >= pageCount) {
      n['completed'] = ((k['completed'] ?? 0) as num) + 1;
      n['finishedAt'] = (now ?? DateTime.now()).toIso8601String();
    }
    return n;
  }

  /// How many calendar days a finished khatma took (the first and the last both count); null when unknown.
  static int? khatmaDays(Map k) {
    final a = DateTime.tryParse('${k['startedAt'] ?? ''}'), b = DateTime.tryParse('${k['finishedAt'] ?? ''}');
    if (a == null || b == null) return null;
    return DateTime(b.year, b.month, b.day).difference(DateTime(a.year, a.month, a.day)).inDays + 1;
  }

  static ({int day, int from, int to, int behind, bool done}) todayPlan(Map k) {
    final start = DateTime.parse(k['startedAt']);
    final s0 = DateTime(start.year, start.month, start.day);
    final now = DateTime.now();
    final t0 = DateTime(now.year, now.month, now.day);
    final day = (t0.difference(s0).inDays + 1).clamp(1, (k['days'] as num).toInt());
    final per = pagesPerDay(k);
    final to = (day * per).clamp(0, pageCount);
    final from = ((day - 1) * per + 1).clamp(0, pageCount);
    final readTo = (k['readTo'] as num).toInt();
    return (day: day, from: from, to: to, behind: (to - readTo).clamp(0, pageCount), done: readTo >= to);
  }

  /// «إحصائيات القراءة»: a page counts as read once it stayed on screen ten seconds (the mushaf
  /// calls this); Store pagesRead {date: [pages]} keeps 120 days.
  /// Returns today's count when [page] is new today, else null.
  static Future<int?> notePage(int page) async {
    final m = Map<String, dynamic>.from(await Store.get<Map>('pagesRead', {}));
    final k = dateKey();
    final l = {for (final x in (m[k] as List?) ?? const []) (x as num).toInt()};
    if (!l.add(page)) return null;
    m[k] = l.toList()..sort();
    final keys = m.keys.toList()..sort();
    for (final x in keys.take((keys.length - 120).clamp(0, keys.length))) {
      m.remove(x);
    }
    await Store.set('pagesRead', m);
    return l.length;
  }

  /// Pages read on each day kept (date → count).
  static Future<Map<String, int>> pagesReadByDay() async => {
        for (final e in (await Store.get<Map>('pagesRead', {})).entries) '${e.key}': (e.value as List).length,
      };

  /// The daily reading goal in pages (Store readGoal, 5 by default).
  static Future<int> readGoal() async => (await Store.get<num>('readGoal', 5)).toInt();

  static Future<void> onPageRead(int page) async {
    await Tracker.markActive(); // reading the Mushaf counts toward the streak
    final k = await khatma();
    if (k == null || k['ended'] == true || page != (k['readTo'] as num) + 1) return;
    await saveKhatma(advanceKhatma(k, page));
  }
}
