import 'dart:convert';
import 'dart:math';
import 'package:http/http.dart' as http;
import 'store.dart';

const apiBase = 'https://sadaqa-api-production.up.railway.app';

class ApiError implements Exception {
  final String code;
  final int status;
  ApiError(this.code, this.status);
  @override
  String toString() => code;
}

String apiErrorMessage(Object e) {
  final code = e is ApiError ? e.code : '';
  if (code == 'daily_limit') return 'وصلت للحد اليومي لنشر الأسماء، حاول غدًا';
  if (code == 'invalid_name') return 'الاسم غير صالح للنشر (حرفان على الأقل، بدون روابط أو أرقام)';
  return 'تعذر الاتصال بالخادم، تحقق من الإنترنت';
}

/// Talks to the app's server (Railway). Same endpoints and behaviour as the RN `api.ts`:
/// an anonymous device id for rate limits, and successful reads kept for offline use.
class Api {
  static String? _device;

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

  static Future<dynamic> call(String path, {String method = 'GET', Object? body, bool? cache}) async {
    final keep = cache ?? method == 'GET';
    try {
      final headers = {'Content-Type': 'application/json', 'X-Device-Id': await _deviceId()};
      final uri = Uri.parse('$apiBase$path');
      final r = await (method == 'POST' ? http.post(uri, headers: headers, body: jsonEncode(body ?? {})) : http.get(uri, headers: headers)).timeout(const Duration(seconds: 12));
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
  static Future<Map> deceasedList({String q = '', int offset = 0}) async => await call('/api/deceased?limit=20&offset=$offset&q=${Uri.encodeComponent(q)}');
  static Future<Map> publish(String name, String gender) async => await call('/api/deceased', method: 'POST', body: {'name': name, 'gender': gender});
  static Future<Map> pray(int id) async => await call('/api/deceased/$id/pray', method: 'POST');
  static Future<Map> report(int id) async => await call('/api/deceased/$id/report', method: 'POST');
  static Future<Map> statuses(List<int> ids) async => await call('/api/deceased/status?ids=${ids.join(',')}', cache: false);
  static Future<Map> stats() async => await call('/api/stats');

  // ---- Podcasts & YouTube channels ----
  static Future<List> podcasts() async => (await call('/api/podcasts'))['items'] as List;
  static Future<Map> podcast(int id, {int offset = 0}) async => await call('/api/podcasts/$id?limit=30&offset=$offset');
  static Future<List> latestEpisodes({List<int>? podcasts, String? since, int offset = 0, int limit = 30}) async =>
      (await call('/api/episodes/latest?limit=$limit&offset=$offset${podcasts != null ? '&podcasts=${podcasts.join(',')}' : ''}${since != null ? '&since=${Uri.encodeComponent(since)}' : ''}'))['items'] as List;
  static Future<List> searchCatalog(String q, {int offset = 0}) async => (await call('/api/podcasts/search?q=${Uri.encodeComponent(q)}&limit=30&offset=$offset', cache: false))['items'] as List;

  // ---- Hadith ----
  static Future<Map> hadithSearch(String q) async => await call('/api/hadith/search?q=${Uri.encodeComponent(q)}&limit=30', cache: false);

  // ---- Crash reports (anonymous) ----
  static Future<void> crash(Map<String, dynamic> report) async {
    try {
      await call('/api/crash', method: 'POST', body: report, cache: false);
    } catch (_) {}
  }
}
