import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:http/http.dart' as http;
import 'store.dart';

const apiBase = 'https://sadaqa-api.vercel.app';

/// Second route to the same server through the web app's host (Vercel forwards /api/*),
/// used when the direct address can't be reached from the user's network.
const apiMirror = 'https://sadaqa-zeta.vercel.app';

class ApiError implements Exception {
  final String code;
  final int status;
  ApiError(this.code, this.status);
  @override
  String toString() => code;
}

/// Why a name can't be published again (the server's `already_published` / `already_pending`).
const nameAlreadyPublished = 'هذا الاسم منشور من قبل في «ادع للجميع». لإضافته إلى «أحبابي» فقط، ألغِ اختيار النشر';
const nameAlreadyPending = 'أضفت هذا الاسم من قبل وهو بانتظار الموافقة، ولا يظهر إلا في «أحبابي» حتى يُراجَع';

String apiErrorMessage(Object e) {
  final code = e is ApiError ? e.code : '';
  if (code == 'daily_limit') return 'وصلت للحد اليومي لنشر الأسماء، حاول غدًا';
  if (code == 'invalid_name') return 'الاسم غير صالح للنشر: اكتبه ثلاثيًا (الاسم واسم الأب واسم الجد) بدون روابط أو أرقام';
  if (code == 'already_published') return nameAlreadyPublished;
  if (code == 'already_pending') return nameAlreadyPending;
  if (code == 'invalid_date') return 'اختر تاريخ الوفاة';
  if (code == 'juz_taken') return 'هذا الجزء أخذه غيرك';
  if (code == 'juz_done') return 'هذا الجزء قُرئ من قبل';
  if (code == 'not_complete') return 'لم تكتمل الختمة بعد';
  if (code == 'too_short') return 'اكتب كلمة أوضح (ثلاثة أحرف على الأقل)';
  if (code == 'loading') return 'يتم تجهيز البيانات على الخادم، حاول بعد دقائق';
  if (code == 'explicit' || code == 'feed_failed') return 'تعذّر فتح هذا البودكاست، جرّب غيره';
  if (e is ApiError) return e.status >= 500 ? 'الخادم مشغول الآن، حاول بعد قليل' : 'تعذّر تنفيذ الطلب، حاول مرة أخرى';
  // Only real network failures are "can't reach the server"; anything else is a bug in the app.
  if (e is http.ClientException || e is TimeoutException || e.toString().contains('SocketException') || e.toString().contains('gateway')) {
    return 'تعذر الاتصال بالخادم، تحقق من الإنترنت';
  }
  return 'حدث خطأ غير متوقع، حاول مرة أخرى';
}

/// Talks to the app's server (Vercel). Same endpoints and behaviour as the RN `api.ts`:
/// an anonymous device id for rate limits, and successful reads kept for offline use.
class Api {
  static String? _device;
  static var _bases = [apiBase, apiMirror];

  /// Sends the request to the first address that answers; a network failure moves on to the
  /// next one and remembers it, so later calls go straight to the address that works.
  static Future<http.Response> _send(String method, String path, Map<String, String> headers, Object? body) async {
    Object? last;
    for (final base in List.of(_bases)) {
      try {
        final uri = Uri.parse('$base$path');
        final r = await (method == 'POST' ? http.post(uri, headers: headers, body: jsonEncode(body ?? {})) : http.get(uri, headers: headers)).timeout(const Duration(seconds: 15));
        if (r.statusCode == 502 || r.statusCode == 504 || (r.statusCode == 503 && !r.body.contains('"error"'))) throw Exception('gateway ${r.statusCode}');
        if (base != _bases.first) _bases = [base, ..._bases.where((b) => b != base)];
        return r;
      } catch (e) {
        last = e;
      }
    }
    throw last ?? Exception('unreachable');
  }

  static Future<String> _deviceId() async {
    if (_device != null) return _device!;
    var id = await Store.get<String?>('deviceId', null);
    if (id == null) {
      final r = Random.secure();
      id = List.generate(4, (_) => List.generate(6, (_) => '0123456789abcdefghijklmnopqrstuvwxyz'[r.nextInt(36)]).join()).join('-');
      await Store.set('deviceId', id);
    }
    return _device = id;
  }

  /// [device] false leaves the device id out (the daily «opened» count must not tell installs apart).
  static Future<dynamic> call(String path, {String method = 'GET', Object? body, bool? cache, bool device = true}) async {
    final keep = cache ?? method == 'GET';
    try {
      final headers = {'Content-Type': 'application/json', if (device) 'X-Device-Id': await _deviceId()};
      final r = await _send(method, path, headers, body);
      dynamic j;
      try {
        j = jsonDecode(utf8.decode(r.bodyBytes));
      } catch (_) {
        j = {};
      }
      if (r.statusCode >= 400) throw ApiError(j is Map && j['error'] != null ? j['error'] : 'http_${r.statusCode}', r.statusCode);
      if (keep) Store.set('api:$path', j);
      return j;
    } catch (e) {
      if (keep && e is! ApiError) {
        final saved = await Store.get<dynamic>('api:$path', null);
        if (saved != null) return saved;
      }
      rethrow;
    }
  }

  // ---- Shared prayer list («ادع للجميع») ----
  /// [sort]: new (default) | old | prayers | random.
  static Future<Map> deceasedList({String q = '', int offset = 0, String sort = 'new'}) async =>
      await call('/api/deceased?limit=20&offset=$offset&sort=$sort&q=${Uri.encodeComponent(q)}', cache: sort != 'random');
  /// Whether [name] is already in the shared list ('approved') or waiting from this phone ('pending').
  static Future<Map> checkName(String name, String gender) async =>
      await call('/api/deceased/check?name=${Uri.encodeComponent(name)}&gender=$gender', cache: false);
  /// [date]: the death date, YYYY-MM-DD (asked for since v1.61: it brings the yearly reminder).
  static Future<Map> publish(String name, String gender, String date) async => await call('/api/deceased', method: 'POST', body: {'name': name, 'gender': gender, 'date': date});
  /// Gives a name this phone published its death date (names added before it was asked).
  static Future<Map> setDeathDate(int id, String date) async => await call('/api/deceased/$id/date', method: 'POST', body: {'date': date});
  /// Published names whose death anniversary falls in the [days] days from [from] (the phone's today).
  static Future<Map> anniversaries(String from, int days) async => await call('/api/deceased/anniversaries?from=$from&days=$days', cache: false);

  // ---- «ختمة جماعية» ----
  /// A new shared khatma: for a published name ([deceasedId]) or one of «أحبابي» by name.
  static Future<Map> khatmaCreate({required String name, required String gender, int? deceasedId}) async =>
      await call('/api/khatma', method: 'POST', body: {'name': name, 'gender': gender, 'deceasedId': ?deceasedId});
  static Future<Map> khatma(String code) async => await call('/api/khatma/$code', cache: false);
  /// [action]: take | done | release (a juz'), or next (start the next khatma once all thirty are read).
  static Future<Map> khatmaAct(String code, String action, [int? juz]) async =>
      await call('/api/khatma/$code/$action', method: 'POST', body: {'juz': ?juz});
  static Future<Map> pray(int id) async => await call('/api/deceased/$id/pray', method: 'POST');
  static Future<Map> report(int id) async => await call('/api/deceased/$id/report', method: 'POST');
  static Future<Map> statuses(List<int> ids) async => await call('/api/deceased/status?ids=${ids.join(',')}', cache: false);
  static Future<Map> stats() async => await call('/api/stats');

  // ---- Podcasts & YouTube channels ----
  static Future<List> podcasts() async => (await call('/api/podcasts'))['items'] as List;
  static Future<Map> podcast(int id, {int offset = 0}) async => await call('/api/podcasts/$id?limit=30&offset=$offset');
  static Future<List> latestEpisodes({List<int>? podcasts, String? since, int offset = 0, int limit = 30}) async =>
      (await call('/api/episodes/latest?limit=$limit&offset=$offset${podcasts != null ? '&podcasts=${podcasts.join(',')}' : ''}${since != null ? '&since=${Uri.encodeComponent(since)}' : ''}'))['items'] as List;
  /// The app's own catalog: {podcasts: [...], episodes: [...]}.
  static Future<Map> searchCatalog(String q, {int offset = 0}) async => await call('/api/podcasts/search?q=${Uri.encodeComponent(q)}&limit=30&offset=$offset', cache: false);
  /// Every clean podcast in Apple Podcasts' directory; items carry podcastId when already in the catalog.
  static Future<List> discoverPodcasts(String q) async => (await call('/api/podcasts/discover?q=${Uri.encodeComponent(q)}', cache: false))['items'] as List;
  /// Adds a directory podcast to the server (fetching its feed) and returns its id.
  static Future<int> importPodcast(int itunesId) async => ((await call('/api/podcasts/import', method: 'POST', body: {'itunesId': itunesId}, cache: false))['id'] as num).toInt();

  // ---- Hadith ----
  /// Hadiths holding every word of [q]: {total, capped, items}. [book] limits it to one book;
  /// [accepted] keeps only authentic and good (صحيح / حسن) grades.
  static Future<Map> hadithSearch(String q, {String? book, bool accepted = false, int limit = 30, int offset = 0}) async => await call(
      '/api/hadith/search?q=${Uri.encodeComponent(q)}&limit=$limit${offset > 0 ? '&offset=$offset' : ''}${book != null ? '&book=$book' : ''}${accepted ? '&accepted=1' : ''}',
      cache: false);
  /// {ready, items: [{id, name, count, graded}]}
  static Future<Map> hadithBooks() async => await call('/api/hadith/books');
  /// {book: {id, name, count}, items: [...]} — a book read in order, [limit] at a time.
  static Future<Map> hadithPage(String book, int offset, {int limit = 30}) async => await call('/api/hadith/book/$book?offset=$offset&limit=$limit');
  /// {item, prev, next} — one hadith and the numbers around it (null at either end).
  static Future<Map> hadithOne(String book, int number) async => await call('/api/hadith/$book/$number');
  /// {date, item} — the same hadith for everyone on [date] (YYYY-MM-DD).
  static Future<Map> hadithDaily(String date) async => await call('/api/hadith/daily?date=$date', cache: false);

  // ---- Library ----
  /// Places in one book holding every word of [q]: {total, items: [{part, heading, snippet} | {part, heading, chapter: true}]}.
  static Future<Map> bookSearch(String id, String q, {int limit = 100}) async =>
      await call('/api/books/${Uri.encodeComponent(id)}/search?q=${Uri.encodeComponent(q)}&limit=$limit');

  // ---- Crash reports (anonymous) ----
  static Future<void> crash(Map<String, dynamic> report) async {
    try {
      await call('/api/crash', method: 'POST', body: report, cache: false);
    } catch (_) {}
  }
}
