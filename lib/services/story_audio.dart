import 'package:flutter/foundation.dart' show visibleForTesting;

import 'api.dart';
import 'quran_tools.dart' show normalizeAr;

/// A narrated series in the app's podcast catalogue, told as a story or a lesson.
class StorySeries {
  /// Its title in the catalogue, and how the story card names it and credits it.
  final String title, label, credit;

  /// Episodes titled only by number («الحلقة 12») name their story in the description: look there too.
  final bool byDescription;

  /// The catalogue's author, when two series share a title («السيرة النبوية», «صور من حياة الصحابة»).
  final String? author;

  /// Only the episodes whose titles hold this ([storyKey] spelling), when a series tells more than one thing.
  final String? only;
  const StorySeries(this.title, this.label, this.credit, {this.byDescription = false, this.author, this.only});

  String get _key => '$title|${author ?? ''}|${only ?? ''}';
}

/// «استمع إلى القصة» (v1.62): each prophet's and Companion's story told aloud by a person, from series the app
/// already lists under «البودكاست»: no machine voice, and the Qur'an in them recited by a sheikh.
const prophetSeries = [
  StorySeries('قصص الأنبياء', 'حكاية مسموعة', 'إعداد وتقديم د. علي بشير أحمد، والقرآن بصوت الشيخ أنس العمادي'),
  StorySeries('قصص الأنبياء - عثمان الخميس', 'درس الشيخ عثمان الخميس', 'من دروس الشيخ عثمان الخميس'),
  StorySeries('د. طارق السويدان | السيرة النبوية ـ قصص الأنبياء', 'د. طارق السويدان', 'من «قصص الأنبياء» للدكتور طارق السويدان', only: 'قصص الانبياء'),
];
const sahabaSeries = [
  StorySeries('Asweyaa - Mustafa Hosny - أسوياء - قصص حياة الصحابة - مصطفى حسني', 'أسوياء، مصطفى حسني', 'من برنامج «أسوياء» للأستاذ مصطفى حسني'),
  StorySeries('قصص الصحابة للمهندس علاء حامد', 'المهندس علاء حامد', 'من «قصص الصحابة» للمهندس علاء حامد'),
  StorySeries('صور من حياة الصحابة', 'صور من حياة الصحابة', 'من سلسلة «صور من حياة الصحابة»، Podcast Record', author: 'Podcast Record'),
  StorySeries('صور من حياة الصحابيات', 'صور من حياة الصحابيات', 'من كتاب «صور من حياة الصحابيات» لعبد الرحمن رأفت الباشا، Podcast Record'),
  StorySeries('صور من حياة الصحابة', 'الشيخ مصطفى دياب', 'من دروس «صور من حياة الصحابة» للشيخ مصطفى دياب', author: 'الشيخ مصطفى دياب'),
  StorySeries('العشرة المبشرون بالجنة', 'العشرة المبشرون بالجنة', 'من برنامج «العشرة المبشرون بالجنة»، إسلام أون لاين'),
];

/// Other names the series call a Companion by ([companionKey] spelling, trimmed).
const companionAliases = {
  'ام سليم بنت ملحان': ['الغميصاء بنت ملحان', 'الرميصاء بنت ملحان'],
  'نسيبه بنت كعب': ['نسيبه المازنيه', 'ام عماره'],
};

/// «استمع إلى السيرة» (v1.62.1): the Prophet's ﷺ life told aloud, each series from its first episode.
const seerahSeries = [
  StorySeries('Noor - ElSira ElNabwyah - Mustafa Hosny - نور - السيرة النبوية - مصطفى حسني', '«نور»، مصطفى حسني', 'من برنامج «نور» للأستاذ مصطفى حسني'),
  StorySeries('د. طارق السويدان | السيرة النبوية ـ قصص الأنبياء', 'د. طارق السويدان', 'من «السيرة النبوية» للدكتور طارق السويدان', only: 'السيره النبويه'),
  StorySeries('السيرة النبوية', 'د. راغب السرجاني', 'من دروس «السيرة النبوية» للدكتور راغب السرجاني', author: 'راغب السرجاني'),
  StorySeries('السيرة النبوية العطرة - عثمان الخميس', 'الشيخ عثمان الخميس', 'من دروس «السيرة النبوية العطرة» للشيخ عثمان الخميس'),
  StorySeries('برنامج السيرة حياة - عمرو خالد', '«السيرة حياة»، عمرو خالد', 'من برنامج «السيرة حياة» للأستاذ عمرو خالد'),
];

/// The Qur'an's stories (v1.62): a radio series told as stories, and عمرو خالد's programme in two parts.
const quranSeries = [
  StorySeries('قصص من القرآن', 'قصص من القرآن، إذاعة قطر', 'تقديم الشيخ د. يحيى بطي النعيمي، من إذاعة قطر', byDescription: true),
  StorySeries('برنامج قصص القرآن الجزء الأول - عمرو خالد', 'قصص القرآن لعمرو خالد، الجزء الأول', 'من برنامج «قصص القرآن» للأستاذ عمرو خالد', byDescription: true),
  StorySeries('برنامج قصص القرآن- الجزء الثاني - عمرو خالد', 'قصص القرآن لعمرو خالد، الجزء الثاني', 'من برنامج «قصص القرآن» للأستاذ عمرو خالد', byDescription: true),
  StorySeries('في ذاكرة الإسلام', 'في ذاكرة الإسلام', 'من بودكاست «في ذاكرة الإسلام»، بوديو'),
];

/// The words that find each of the Qur'an's stories (assets/data/quran_stories.json), already in [storyKey]'s spelling.
const quranStoryWords = {
  'ibnay_adam': ['ابني ادم', 'ابنا ادم', 'قابيل', 'هابيل'],
  'kahf': ['اصحاب الكهف', 'اهل الكهف', 'فتيه الكهف'],
  'jannatayn': ['صاحب الجنتين'],
  'musa_khidr': ['الخضر'],
  'dhulqarnayn': ['ذو القرنين', 'ذوالقرنين', 'ذي القرنين', 'ذا القرنين', 'ياجوج'],
  'luqman': ['لقمان'],
  'qarun': ['قارون'],
  'mumin_firawn': ['مومن ال فرعون'],
  'firawn_wife': ['امراه فرعون', 'اسيه'],
  'maryam': ['مريم'],
  'baqara': ['بقره بني اسراييل'],
  'sabt': ['اصحاب السبت'],
  'talut': ['طالوت', 'جالوت'],
  'qarya_khawiya': ['مر علي قريه', 'عزير'],
  'ashab_qarya': ['اصحاب القريه', 'مومن ياسين'],
  'saba_queen': ['ملكه سبا', 'بلقيس', 'الهدهد'],
  'saba_people': ['سيل العرم', 'قوم سبا'],
  'ukhdud': ['الاخدود'],
  'ashab_jannah': ['اصحاب البستان'],
  'fil': ['اصحاب الفيل', 'ابرهه'],
};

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
    final had = _episodes[s._key];
    if (had != null) return had;
    final f = () async {
      final podcast = (await Api.podcasts()).cast<Map>().firstWhere(
            (p) => p['title'] == s.title && (s.author == null || p['author'] == s.author),
            orElse: () => const {},
          );
      final id = podcast['id'] as num?;
      if (id == null) return <Map>[];
      final out = <Map>[];
      for (var offset = 0; offset < 300; offset += 30) {
        final page = (await Api.podcast(id.toInt(), offset: offset))['episodes'] as List? ?? const [];
        out.addAll(page.cast<Map>());
        if (page.length < 30) break;
      }
      // Audio only, oldest first.
      out.removeWhere((e) =>
          (e['audioUrl'] ?? '').toString().isEmpty ||
          (e['videoId'] ?? '').toString().isNotEmpty ||
          (s.only != null && !_has(storyKey('${e['title']}'), s.only!)));
      out.sort((a, b) => '${a['publishedAt'] ?? ''}'.compareTo('${b['publishedAt'] ?? ''}'));
      return out;
    }();
    _episodes[s._key] = f;
    f.then((_) {}, onError: (_) {
      _episodes.remove(s._key);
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
            if (words.any((w) => _has(storyKey(s.byDescription ? '${e['title']} ${e['description'] ?? ''}' : '${e['title']}'), w.trim()))) e,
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

  /// One of the Qur'an's stories, by its id in assets/data/quran_stories.json.
  static Future<List<StoryEpisodes>> quranStory(String id) async {
    final words = quranStoryWords[id];
    return words == null ? const [] : find(quranSeries, words);
  }

  /// A Companion's story, by the name in assets/data/sahaba.json, or another name the series use.
  static Future<List<StoryEpisodes>> companion(String name) {
    final key = companionKey(name).trim();
    return find(sahabaSeries, [key, ...?companionAliases[key]]);
  }

  /// Every episode of each series, for a life told from start to end («السيرة»).
  static Future<List<StoryEpisodes>> whole(List<StorySeries> series) async {
    final out = <StoryEpisodes>[];
    for (final s in series) {
      try {
        final eps = await _all(s);
        if (eps.isNotEmpty) out.add(StoryEpisodes(s, eps));
      } catch (_) {
        // One series out of reach still leaves the others.
      }
    }
    return out;
  }

  static Future<List<StoryEpisodes>> seerah() => whole(seerahSeries);

  /// A kids' story (assets/data/kids_stories.json) told aloud for the family: only the series that tell it as a
  /// story («حكاية مسموعة» for the prophets, إذاعة قطر for the Qur'an's stories), none for the rest.
  static Future<List<StoryEpisodes>> kidsStory(String id) async {
    if (prophetWords[id] case final words?) return find([prophetSeries.first], words);
    final words = quranStoryWords[id == 'ashabjannah' ? 'ashab_jannah' : id];
    return words == null ? const [] : find([quranSeries.first], words);
  }
}
