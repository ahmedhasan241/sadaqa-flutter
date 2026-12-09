import '../util/ar.dart';
import 'store.dart';

/// What was answered in the quizzes each day, kept on the device under `quizLog` for «سجلّ الاختبارات» and
/// «مراجعتي اليوم»: date key → n (quizzes finished), q (questions answered), r (answered right), t (the titles
/// of the quizzes finished that day, each once).
class QuizLog {
  static const _key = 'quizLog';
  /// The newest days kept.
  static const keepDays = 90;

  static Future<Map<String, dynamic>> all() async => Map<String, dynamic>.from(await Store.get<Map>(_key, {}));

  /// Counts a finished quiz: [asked] questions, [right] of them answered right.
  static Future<void> add(String title, int asked, int right, {DateTime? now}) async {
    if (asked <= 0) return;
    final log = await all(), day = dateKey(now);
    final d = log[day] is Map ? log[day] as Map : const {};
    int n(String k) => (d[k] as num?)?.toInt() ?? 0;
    final titles = [for (final t in (d['t'] as List? ?? const [])) '$t'];
    if (!titles.contains(title)) titles.add(title);
    log[day] = {'n': n('n') + 1, 'q': n('q') + asked, 'r': n('r') + right, 't': titles};
    final days = log.keys.toList()..sort();
    for (final old in days.take(days.length > keepDays ? days.length - keepDays : 0)) {
      log.remove(old);
    }
    await Store.set(_key, log);
  }
}
