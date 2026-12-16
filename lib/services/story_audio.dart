import 'package:flutter/foundation.dart' show visibleForTesting;

import 'api.dart';
import 'quran_tools.dart' show normalizeAr;

/// A narrated series in the app's podcast catalogue, told as a story or a lesson.
class StorySeries {
  /// Its title in the catalogue, and how the story card names it and credits it.
  final String title, label, credit;
  const StorySeries(this.title, this.label, this.credit);
}

/// «استمع إلى القصة» (v1.62): each prophet's and Companion's story told aloud by a person, from series the app
/// already lists under «البودكاست»: no machine voice, and the Qur'an in them recited by a sheikh.
const prophetSeries = [
  StorySeries('قصص الأنبياء', 'حكاية مسموعة', 'إعداد وتقديم د. علي بشير أحمد، والقرآن بصوت الشيخ أنس العمادي'),
  StorySeries('قصص الأنبياء - عثمان الخميس', 'درس الشيخ عثمان الخميس', 'من دروس الشيخ عثمان الخميس'),
];
const sahabaSeries = [
  StorySeries('Asweyaa - Mustafa Hosny - أسوياء - قصص حياة الصحابة - مصطفى حسني', 'أسوياء، مصطفى حسني', 'من برنامج «أسوياء» للأستاذ مصطفى حسني'),
  StorySeries('قصص الصحابة للمهندس علاء حامد', 'المهندس علاء حامد', 'من «قصص الصحابة» للمهندس علاء حامد'),
];

/// The words that find each prophet's episodes in a title. Harun's story is told with Musa's.
const prophetWords = {
  'adam': ['ادم'],
  'idris': ['ادريس'],
  'nuh': ['نوح'],
  'hud': ['هود'],
  'salih': ['صالح'],
  'ibrahim': ['ابراهيم'],
  'lut': ['لوط'],
  'ismail': ['اسماعيل'],
  'ishaq': ['اسحاق'],
  'yaqub': ['يعقوب'],
  'yusuf': ['يوسف'],
  'ayyub': ['ايوب'],
  'shuayb': ['شعيب'],
  'musa': ['موسي'],
  'harun': ['هارون', 'موسي'],
  'dhulkifl': ['الكفل'],
  'dawud': ['داود'],
  'sulayman': ['سليمان'],
  'ilyas': ['الياس'],
  'alyasa': ['اليسع'],
  'yunus': ['يونس'],
  'zakariya': ['زكريا'],
  'yahya': ['يحيي'],
  'isa': ['عيسي'],
};

/// A title or a name made comparable: no tashkeel, one spelling of each letter, «داوود» as «داود».
String storyKey(String s) => ' ${normalizeAr(s).replaceAll('داوود', 'داود').replaceAll(RegExp(r'[^ء-ي ]'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim()} ';

/// A Companion's name as titles write it: without «رضي الله عنه…» or a «(أم عمارة)».
String companionKey(String name) => storyKey(name.replaceAll(RegExp(r'\(.*?\)'), '').replaceAll(RegExp(r'رضي الله عن\S*'), ''));

/// One series' episodes for one story, oldest first (so parts play in order).
class StoryEpisodes {
  final StorySeries series;
  final List<Map> episodes;
  const StoryEpisodes(this.series, this.episodes);
}

class StoryAudio {
  static final _episodes = <String, Future<List<Map>>>{};

  /// Every episode of [s], from the catalogue (kept by the API's own cache for offline use).
  static Future<List<Map>> _all(StorySeries s) {
    final had = _episodes[s.title];
    if (had != null) return had;
    final f = () async {
      final podcast = (await Api.podcasts()).cast<Map>().firstWhere((p) => p['title'] == s.title, orElse: () => const {});
      final id = podcast['id'] as num?;
      if (id == null) return <Map>[];
      final out = <Map>[];
      for (var offset = 0; offset < 300; offset += 30) {
        final page = (await Api.podcast(id.toInt(), offset: offset))['episodes'] as List? ?? const [];
        out.addAll(page.cast<Map>());
        if (page.length < 30) break;
      }
      // Audio only, oldest first.
      out.removeWhere((e) => (e['audioUrl'] ?? '').toString().isEmpty || (e['videoId'] ?? '').toString().isNotEmpty);
      out.sort((a, b) => '${a['publishedAt'] ?? ''}'.compareTo('${b['publishedAt'] ?? ''}'));
      return out;
    }();
    _episodes[s.title] = f;
    f.then((_) {}, onError: (_) {
      _episodes.remove(s.title);
    });
    return f;
  }

  /// The episodes of [series] whose titles hold any of [words] (each already a [storyKey] fragment).
  static Future<List<StoryEpisodes>> find(List<StorySeries> series, List<String> words) async {
    final out = <StoryEpisodes>[];
    for (final s in series) {
      try {
        final eps = [
          for (final e in await _all(s))
            if (words.any((w) => _has(storyKey('${e['title']}'), w.trim()))) e,
        ];
        if (eps.isNotEmpty) out.add(StoryEpisodes(s, eps));
      } catch (_) {
        // One series out of reach still leaves the other.
      }
    }
    return out;
  }

  /// [w] as a whole word of [title], or joined to a «و» («آدم وإدريس»).
  static bool _has(String title, String w) => title.contains(' $w ') || title.contains(' و$w ');

  @visibleForTesting
  static void reset() => _episodes.clear();

  /// A prophet's story, by his id in assets/data/prophets.json (none for the Prophet ﷺ: see «السيرة»).
  static Future<List<StoryEpisodes>> prophet(String id) async {
    final words = prophetWords[id];
    return words == null ? const [] : find(prophetSeries, words);
  }

  /// A Companion's story, by the name in assets/data/sahaba.json.
  static Future<List<StoryEpisodes>> companion(String name) => find(sahabaSeries, [companionKey(name).trim()]);
}
