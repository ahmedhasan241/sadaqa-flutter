import 'repo.dart';

/// The ayat as text, their Mushaf pages and juz, from the bundled Quran (assets/data/quran.json), loaded once.
/// Used by the screens that show ayat by reference: «المتشابهات», «أمثال القرآن», «أماكن في القرآن».
class QuranText {
  static Map<String, String>? text;
  static Map<String, int>? page;
  static List<(int, int, int)> juz = const [];
  static Future<void>? _loading;

  static Future<void> load() => _loading ??= _load();

  static Future<void> _load() async {
    final q = await Repo.quran();
    final t = <String, String>{}, p = <String, int>{};
    for (final (i, pg) in (q['pages'] as List).indexed) {
      for (final x in pg as List) {
        t['${x[0]}:${x[1]}'] = '${x[2]}';
        p['${x[0]}:${x[1]}'] = i + 1;
      }
    }
    juz = [for (final j in q['juz'] as List) ((j as Map)['n'] as int, j['s'] as int, j['a'] as int)];
    text = t;
    page = p;
  }

  static int juzOf(int s, int a) {
    var n = 1;
    for (final (j, js, ja) in juz) {
      if (s > js || (s == js && a >= ja)) n = j;
    }
    return n;
  }
}
