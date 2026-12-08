import 'dart:math' as math;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../data/quran_text.dart';
import '../data/repo.dart';
import '../routes.dart';
import '../services/store.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../widgets/share_card.dart';
import '../widgets/ui.dart';
import 'mushaf.dart';
import 'prophets.dart' show surahName;

/// A book of topics anchored in ayat: «أمثال القرآن» (assets/data/amthal.json), «أماكن في القرآن» (amakin.json),
/// «نداءات المؤمنين» (nidaa.json), «نداءات للناس» (nidaa_nas.json), «سجدات التلاوة» (sajdat.json) and
/// «حيوانات في القرآن» (hayawan.json), «نباتات وثمار في القرآن» (nabat.json), «أقسام القرآن» (aqsam.json),
/// «أسئلة في القرآن» (asila.json), «وصايا القرآن» (wasaya.json), «نساء في القرآن» (nisaa.json),
/// «الملائكة في القرآن» (malaika.json), «سنن الله في القرآن» (sunan.json), «الجنة في القرآن» (jannah.json),
/// «يوم القيامة في القرآن» (qiyama.json), «آيات الكون في القرآن» (kawn.json), «محمد ﷺ في القرآن» (rasul.json),
/// «القلوب في القرآن» (qulub.json), «الشيطان في القرآن» (shaytan.json), «النار في القرآن» (nar.json),
/// «التوبة في القرآن» (tawba.json) and «العلم في القرآن» (ilm.json). [AyatBooksScreen] lists them all.
/// Each item names its ayat as [surah, from, to]; their text comes from the bundled
/// mushaf, so what is shown is always the mushaf's own text.
class AyatTopics {
  final String data, title, search, readKey, bodyTitle;
  final String? lessonTitle;
  final List<Color> colors;
  final IconData icon;
  final Noun noun;
  const AyatTopics({
    required this.data,
    required this.title,
    required this.search,
    required this.readKey,
    required this.bodyTitle,
    this.lessonTitle,
    required this.colors,
    required this.icon,
    required this.noun,
  });
}

const amthalBook = AyatTopics(
  data: 'amthal',
  title: 'أمثال القرآن',
  search: 'ابحث في الأمثال',
  readKey: 'amthalRead',
  bodyTitle: 'معنى المثل',
  lessonTitle: 'الفائدة',
  colors: [Color(0xFF6B4E8A), Color(0xFF3B2A52)],
  icon: Icons.emoji_objects_rounded,
  noun: Noun('مثل واحد', 'مثلان', 'أمثال', 'مثلًا'),
);

const amakinBook = AyatTopics(
  data: 'amakin',
  title: 'أماكن في القرآن',
  search: 'ابحث في الأماكن',
  readKey: 'amakinRead',
  bodyTitle: 'عن المكان',
  colors: [Color(0xFF8A6A2E), Color(0xFF4F3B14)],
  icon: Icons.place_rounded,
  noun: Noun('مكان واحد', 'مكانان', 'أماكن', 'مكانًا'),
);

const nidaaBook = AyatTopics(
  data: 'nidaa',
  title: 'نداءات المؤمنين',
  search: 'ابحث في النداءات',
  readKey: 'nidaaRead',
  bodyTitle: 'ما يطلبه النداء',
  colors: [Color(0xFF2E6B5E), Color(0xFF163B33)],
  icon: Icons.campaign_rounded,
  noun: Noun('نداء واحد', 'نداءان', 'نداءات', 'نداءً'),
);

const nasBook = AyatTopics(
  data: 'nidaa_nas',
  title: 'نداءات للناس',
  search: 'ابحث في النداءات',
  readKey: 'nasRead',
  bodyTitle: 'معنى النداء',
  colors: [Color(0xFF2F5F7A), Color(0xFF17323F)],
  icon: Icons.public_rounded,
  noun: Noun('نداء واحد', 'نداءان', 'نداءات', 'نداءً'),
);

const hayawanBook = AyatTopics(
  data: 'hayawan',
  title: 'حيوانات في القرآن',
  search: 'ابحث في الحيوانات',
  readKey: 'hayawanRead',
  bodyTitle: 'عن الآيات',
  colors: [Color(0xFF5E7A3A), Color(0xFF2F3F1C)],
  icon: Icons.pets_rounded,
  noun: Noun('موضع واحد', 'موضعان', 'مواضع', 'موضعًا'),
);

const nabatBook = AyatTopics(
  data: 'nabat',
  title: 'نباتات وثمار في القرآن',
  search: 'ابحث في النباتات والثمار',
  readKey: 'nabatRead',
  bodyTitle: 'عن الآيات',
  colors: [Color(0xFF4E7A2E), Color(0xFF294515)],
  icon: Icons.park_rounded,
  noun: Noun('موضع واحد', 'موضعان', 'مواضع', 'موضعًا'),
);

const aqsamBook = AyatTopics(
  data: 'aqsam',
  title: 'أقسام القرآن',
  search: 'ابحث في الأقسام',
  readKey: 'aqsamRead',
  bodyTitle: 'معنى القسم',
  colors: [Color(0xFF7A4A3A), Color(0xFF45261C)],
  icon: Icons.verified_rounded,
  noun: Noun('قسم واحد', 'قسمان', 'أقسام', 'قسمًا'),
);

const asilaBook = AyatTopics(
  data: 'asila',
  title: 'أسئلة في القرآن',
  search: 'ابحث في الأسئلة',
  readKey: 'asilaRead',
  bodyTitle: 'السؤال وجوابه',
  colors: [Color(0xFF8A4E6B), Color(0xFF52293D)],
  icon: Icons.forum_rounded,
  noun: Noun('سؤال واحد', 'سؤالان', 'أسئلة', 'سؤالًا'),
);

const wasayaBook = AyatTopics(
  data: 'wasaya',
  title: 'وصايا القرآن',
  search: 'ابحث في الوصايا',
  readKey: 'wasayaRead',
  bodyTitle: 'معنى الوصية',
  colors: [Color(0xFF2E7A7A), Color(0xFF174545)],
  icon: Icons.checklist_rounded,
  noun: Noun('وصية واحدة', 'وصيتان', 'وصايا', 'وصية'),
);

const nisaaBook = AyatTopics(
  data: 'nisaa',
  title: 'نساء في القرآن',
  search: 'ابحث في النساء والمواضع',
  readKey: 'nisaaRead',
  bodyTitle: 'عن الآيات',
  colors: [Color(0xFFB0656F), Color(0xFF6B2F38)],
  icon: Icons.woman_rounded,
  noun: Noun('موضع واحد', 'موضعان', 'مواضع', 'موضعًا'),
);

const malaikaBook = AyatTopics(
  data: 'malaika',
  title: 'الملائكة في القرآن',
  search: 'ابحث في مواضع الملائكة',
  readKey: 'malaikaRead',
  bodyTitle: 'عن الآيات',
  colors: [Color(0xFF5B6CC0), Color(0xFF2D376E)],
  icon: Icons.cloud_rounded,
  noun: Noun('موضع واحد', 'موضعان', 'مواضع', 'موضعًا'),
);

const sunanBook = AyatTopics(
  data: 'sunan',
  title: 'سنن الله في القرآن',
  search: 'ابحث في السنن',
  readKey: 'sunanRead',
  bodyTitle: 'معنى الآيات',
  colors: [Color(0xFF55697A), Color(0xFF2B3742)],
  icon: Icons.hourglass_bottom_rounded,
  noun: Noun('سنة واحدة', 'سنتان', 'سنن', 'سنة'),
);

const jannahBook = AyatTopics(
  data: 'jannah',
  title: 'الجنة في القرآن',
  search: 'ابحث في صفة الجنة ونعيمها',
  readKey: 'jannahRead',
  bodyTitle: 'عن الآيات',
  colors: [Color(0xFF3A9A72), Color(0xFF1C5A40)],
  icon: Icons.local_florist_rounded,
  noun: Noun('موضع واحد', 'موضعان', 'مواضع', 'موضعًا'),
);

const qiyamaBook = AyatTopics(
  data: 'qiyama',
  title: 'يوم القيامة في القرآن',
  search: 'ابحث في مشاهد يوم القيامة',
  readKey: 'qiyamaRead',
  bodyTitle: 'عن الآيات',
  colors: [Color(0xFF7A4A8C), Color(0xFF3E2450)],
  icon: Icons.balance_rounded,
  noun: Noun('موضع واحد', 'موضعان', 'مواضع', 'موضعًا'),
);

const kawnBook = AyatTopics(
  data: 'kawn',
  title: 'آيات الكون في القرآن',
  search: 'ابحث في آيات الكون',
  readKey: 'kawnRead',
  bodyTitle: 'عن الآيات',
  colors: [Color(0xFF1E5F9E), Color(0xFF0D2F52)],
  icon: Icons.wb_sunny_rounded,
  noun: Noun('موضع واحد', 'موضعان', 'مواضع', 'موضعًا'),
);

const rasulBook = AyatTopics(
  data: 'rasul',
  title: 'محمد ﷺ في القرآن',
  search: 'ابحث في مواضع النبي ﷺ',
  readKey: 'rasulRead',
  bodyTitle: 'عن الآيات',
  colors: [Color(0xFF2E7D5B), Color(0xFF16402E)],
  icon: Icons.light_rounded,
  noun: Noun('موضع واحد', 'موضعان', 'مواضع', 'موضعًا'),
);

const qulubBook = AyatTopics(
  data: 'qulub',
  title: 'القلوب في القرآن',
  search: 'ابحث في مواضع القلوب',
  readKey: 'qulubRead',
  bodyTitle: 'عن الآيات',
  colors: [Color(0xFFB04A5A), Color(0xFF6B2531)],
  icon: Icons.favorite_rounded,
  noun: Noun('موضع واحد', 'موضعان', 'مواضع', 'موضعًا'),
);

const shaytanBook = AyatTopics(
  data: 'shaytan',
  title: 'الشيطان في القرآن',
  search: 'ابحث في مواضع الشيطان والحصن منه',
  readKey: 'shaytanRead',
  bodyTitle: 'عن الآيات',
  colors: [Color(0xFF4A4F6B), Color(0xFF23263A)],
  icon: Icons.shield_rounded,
  noun: Noun('موضع واحد', 'موضعان', 'مواضع', 'موضعًا'),
);

const narBook = AyatTopics(
  data: 'nar',
  title: 'النار في القرآن',
  search: 'ابحث في مواضع النار',
  readKey: 'narRead',
  bodyTitle: 'عن الآيات',
  colors: [Color(0xFFB5452A), Color(0xFF6E2213)],
  icon: Icons.local_fire_department_rounded,
  noun: Noun('موضع واحد', 'موضعان', 'مواضع', 'موضعًا'),
);

const tawbaBook = AyatTopics(
  data: 'tawba',
  title: 'التوبة في القرآن',
  search: 'ابحث في مواضع التوبة والاستغفار',
  readKey: 'tawbaRead',
  bodyTitle: 'عن الآيات',
  colors: [Color(0xFF3D8A7E), Color(0xFF1D4A43)],
  icon: Icons.restart_alt_rounded,
  noun: Noun('موضع واحد', 'موضعان', 'مواضع', 'موضعًا'),
);

const ilmBook = AyatTopics(
  data: 'ilm',
  title: 'العلم في القرآن',
  search: 'ابحث في مواضع العلم',
  readKey: 'ilmRead',
  bodyTitle: 'عن الآيات',
  colors: [Color(0xFF3A6EA5), Color(0xFF1C3A5E)],
  icon: Icons.history_edu_rounded,
  noun: Noun('موضع واحد', 'موضعان', 'مواضع', 'موضعًا'),
);

const sajdatBook = AyatTopics(
  data: 'sajdat',
  title: 'سجدات التلاوة',
  search: 'ابحث في السجدات',
  readKey: 'sajdatRead',
  bodyTitle: 'معنى الآية',
  lessonTitle: 'فائدة',
  colors: [Color(0xFF3F5E8C), Color(0xFF1F3354)],
  icon: Icons.mosque_rounded,
  noun: Noun('سجدة واحدة', 'سجدتان', 'سجدات', 'سجدة'),
);

/// Every book, in the order the search lists them.
const ayatTopicBooks = [amthalBook, amakinBook, nidaaBook, nasBook, sajdatBook, hayawanBook, nabatBook, aqsamBook, asilaBook, wasayaBook, nisaaBook, malaikaBook, sunanBook, jannahBook, qiyamaBook, kawnBook, rasulBook, qulubBook, shaytanBook, narBook, tawbaBook, ilmBook];

/// The quiz over every book at once («اختبار شامل»): only its title, colours and best-score key are used.
const allTopicsBook = AyatTopics(
  data: '',
  title: 'موضوعات القرآن',
  search: '',
  readKey: 'allTopics',
  bodyTitle: '',
  colors: [Color(0xFF7A5A1E), Color(0xFF45320F)],
  icon: Icons.quiz_rounded,
  noun: Noun('سؤال واحد', 'سؤالان', 'أسئلة', 'سؤالًا'),
);

/// Every book's items in one list for [allTopicsBook]: a group keeps its book in its id, so look-alike titles
/// still come from the same book.
Future<List<Map>> allTopicItems() async => [
      for (final b in ayatTopicBooks)
        for (final it in topicItems(await Repo.load(b.data))) {...it, 'g': '${b.data}:${it['g'] ?? ''}'},
    ];

/// «اختبار شامل»: ten questions drawn from all the books.
class AllTopicsQuizScreen extends StatefulWidget {
  const AllTopicsQuizScreen({super.key});
  @override
  State<AllTopicsQuizScreen> createState() => _AllTopicsQuizScreenState();
}

class _AllTopicsQuizScreenState extends State<AllTopicsQuizScreen> {
  List<Map>? items;

  @override
  void initState() {
    super.initState();
    allTopicItems().then((v) => mounted ? setState(() => items = v) : null);
  }

  @override
  Widget build(BuildContext context) =>
      items == null ? const LoadingPage(title: 'اختبار موضوعات القرآن') : AyatQuizScreen(book: allTopicsBook, items: items!);
}

/// «موضوعات القرآن»: every book in one list, each with how many of its items are read and its quiz's best score,
/// and «اختبار شامل» over them all. Coming back from a book or the quiz reloads the counts.
class AyatBooksScreen extends StatefulWidget {
  const AyatBooksScreen({super.key});
  @override
  State<AyatBooksScreen> createState() => _AyatBooksScreenState();
}

class _AyatBooksScreenState extends State<AyatBooksScreen> {
  /// Per book, in [ayatTopicBooks] order: (items, read, best quiz score).
  List<(int, int, int)>? stats;
  int allBest = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final v = await Future.wait([
      for (final b in ayatTopicBooks)
        Future.wait([Repo.load(b.data), Store.get<List>(b.readKey, []), Store.get<int>('${b.readKey}QuizBest', 0)]).then((x) {
          final ids = {for (final it in topicItems(x[0] as Map)) '${it['id']}'};
          return (ids.length, {for (final r in x[1] as List) '$r'}.where(ids.contains).length, x[2] as int);
        }),
    ]);
    final best = await Store.get<int>('${allTopicsBook.readKey}QuizBest', 0);
    if (!mounted) return;
    setState(() {
      stats = v;
      allBest = best;
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = stats;
    if (s == null) return const LoadingPage(title: 'موضوعات القرآن');
    return AppPage(title: 'موضوعات القرآن', children: [
      HeroBanner(
        title: 'موضوعات القرآن',
        subtitle: 'كتب صغيرة يجمع كل منها آيات القرآن في موضوع واحد: لكل موضع آياته من المصحف ومعناه باختصار، ولكل كتاب اختبار.',
        icon: Icons.collections_bookmark_rounded,
        colors: const [Color(0xFF4E6B3A), Color(0xFF27391B)],
        stats: [(ayatTopicBooks.length, 'كتابًا'), (s.fold(0, (a, e) => a + e.$1), 'موضعًا'), (s.fold(0, (a, e) => a + e.$2), 'قرأتها')],
        child: AppButton(
          allBest > 0 ? 'اختبار شامل (أفضل نتيجة ${toAr(allBest)}/${toAr(10)})' : 'اختبار شامل',
          icon: Icons.quiz_rounded,
          color: C.gold,
          onPressed: () async {
            await go(context, const AllTopicsQuizScreen());
            _load();
          },
        ),
      ),
      for (var i = 0; i < ayatTopicBooks.length; i++) _row(ayatTopicBooks[i], s[i]),
    ]);
  }

  Widget _row(AyatTopics b, (int, int, int) st) {
    final (n, read, best) = st;
    return AppCard(
      padding: const EdgeInsets.all(S.md),
      onTap: () async {
        await go(context, AyatTopicsScreen(book: b));
        _load();
      },
      child: Row(children: [
        Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(colors: n > 0 && read == n ? G.primary : b.colors)),
          child: Icon(n > 0 && read == n ? Icons.check_rounded : b.icon, color: Colors.white),
        ),
        const SizedBox(width: S.md),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(b.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
            Text(
              [arCount(n, b.noun), if (read > 0) 'قرأت ${toAr(read)}', if (best > 0) 'أفضل نتيجة ${toAr(best)}/${toAr(math.min(10, n))}'].join('، '),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: C.gold, fontWeight: FontWeight.w700, fontSize: 12.5),
            ),
            const SizedBox(height: 6),
            LinearProgressIndicator(value: n == 0 ? 0 : read / n, color: b.colors.first, backgroundColor: C.border, minHeight: 5, borderRadius: BorderRadius.circular(99)),
          ]),
        ),
        Icon(Icons.chevron_right_rounded, color: C.muted),
      ]),
    );
  }
}

List<Map> topicItems(Map d) => ((d['items'] as List?) ?? const []).cast<Map>();
Map<String, String> topicGroups(Map d) => {for (final g in (d['groups'] as List?) ?? const []) '${g['id']}': '${g['title']}'};

/// The ayat of an item, each followed by its number: «… ﴿١٧﴾ … ﴿١٨﴾».
String topicAyatText(Map item, Map<String, String> text) {
  final r = (item['ayat'] as List).cast<int>();
  return [for (var a = r[1]; a <= r[2]; a++) '${text['${r[0]}:$a'] ?? ''} ﴿${toAr(a)}﴾'].join(' ');
}

/// A question of a book's quiz: name the surah of an item's ayat ([bySurah]), or the title of what an item means.
class TopicQuestion {
  final Map item;
  final bool bySurah;
  final List<String> options;
  final String answer;
  const TopicQuestion(this.item, this.bySurah, this.options, this.answer);
}

/// [count] questions on different items, each with four different choices: the wrong surahs are other surahs of
/// the book (then any), the wrong titles come from the item's group first, so they look alike.
List<TopicQuestion> topicQuestions(List<Map> items, math.Random rnd, {int count = 10}) {
  final titles = {for (final it in items) '${it['title']}'}.toList();
  final bookSurahs = {for (final it in items) (it['ayat'] as List)[0] as int};
  return [
    for (final it in ([...items]..shuffle(rnd)).take(count))
      () {
        final s = (it['ayat'] as List)[0] as int;
        final bySurah = rnd.nextBool();
        if (bySurah) {
          final near = [for (final k in bookSurahs) if (k != s) k]..shuffle(rnd);
          final far = [for (var k = 1; k <= 114; k++) if (k != s && !bookSurahs.contains(k)) k]..shuffle(rnd);
          final answer = surahName(s);
          return TopicQuestion(it, true, [answer, for (final k in [...near, ...far].take(3)) surahName(k)]..shuffle(rnd), answer);
        }
        final answer = '${it['title']}';
        final same = [for (final x in items) if (x['g'] == it['g'] && '${x['title']}' != answer) '${x['title']}']..shuffle(rnd);
        final rest = [for (final t in titles) if (t != answer && !same.contains(t)) t]..shuffle(rnd);
        return TopicQuestion(it, false, [answer, ...[...same, ...rest].take(3)]..shuffle(rnd), answer);
      }(),
  ];
}

/// «[البقرة: ١٧–١٨]».
String topicRef(Map item) {
  final r = (item['ayat'] as List).cast<int>();
  return '[${surahName(r[0])}: ${toAr(r[1])}${r[2] > r[1] ? '–${toAr(r[2])}' : ''}]';
}

class AyatTopicsScreen extends StatefulWidget {
  final AyatTopics book;
  const AyatTopicsScreen({super.key, required this.book});
  @override
  State<AyatTopicsScreen> createState() => _AyatTopicsScreenState();
}

class _AyatTopicsScreenState extends State<AyatTopicsScreen> {
  Map? data;
  Set<String> read = {};
  int best = 0;
  String q = '';
  String group = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final v = await Future.wait([Repo.load(widget.book.data), Store.get<List>(widget.book.readKey, []), QuranText.load(), Store.get<int>('${widget.book.readKey}QuizBest', 0)]);
    if (!mounted) return;
    setState(() {
      data = v[0] as Map;
      read = {for (final x in v[1] as List) '$x'};
      best = v[3] as int;
    });
  }

  @override
  Widget build(BuildContext context) {
    final b = widget.book;
    final d = data;
    if (d == null) return LoadingPage(title: b.title);
    final items = topicItems(d);
    final groups = topicGroups(d);
    final kick = (d['kicker'] as Map?) ?? const {};
    final words = plain(q).split(' ').where((w) => w.isNotEmpty).toList();
    final shown = [
      for (var i = 0; i < items.length; i++)
        if ((group.isEmpty || items[i]['g'] == group) &&
            (words.isEmpty || words.every(plain('${items[i]['title']} ${items[i]['body']} ${items[i]['lesson'] ?? ''} ${groups[items[i]['g']] ?? ''} ${topicAyatText(items[i], QuranText.text!)}').contains)))
          i,
    ];
    return AppPage(title: b.title, children: [
      HeroBanner(
        kicker: '﴿${kick['text'] ?? ''}﴾ [${surahName((kick['s'] as int?) ?? 1)}: ${toAr(kick['a'] ?? 1)}]',
        title: b.title,
        subtitle: '${d['intro'] ?? ''}',
        icon: b.icon,
        colors: b.colors,
        stats: [(items.length, b.noun.many), (read.length, 'قرأتها')],
        child: AppButton(
          best > 0 ? 'اختبر نفسك (أفضل نتيجة ${toAr(best)}/${toAr(math.min(10, items.length))})' : 'اختبر نفسك',
          icon: Icons.quiz_rounded,
          color: C.gold,
          onPressed: () async {
            await go(context, AyatQuizScreen(book: b, items: items));
            _load();
          },
        ),
      ),
      TextField(
        decoration: InputDecoration(hintText: b.search, prefixIcon: const Icon(Icons.search_rounded)),
        onChanged: (v) => setState(() => q = v.trim()),
      ),
      if (groups.isNotEmpty)
        ChipBar<String>(items: [('', 'الكل'), for (final e in groups.entries) (e.key, e.value)], value: group, onChanged: (v) => setState(() => group = v)),
      if (shown.isEmpty) Text('لا يوجد شيء بهذه الكلمات', textAlign: TextAlign.center, style: mutedStyle),
      for (final i in shown)
        AppCard(
          padding: const EdgeInsets.all(S.md),
          onTap: () => go(context, AyatTopicScreen(book: b, items: items, index: i, groups: groups, sources: '${d['sources'] ?? ''}', onRead: _load)),
          child: Row(children: [
            Container(
              width: 44,
              height: 44,
              alignment: Alignment.center,
              decoration: BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(colors: read.contains(items[i]['id']) ? G.primary : b.colors)),
              child: read.contains(items[i]['id'])
                  ? const Icon(Icons.check_rounded, color: Colors.white)
                  : Text(toAr(i + 1), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16)),
            ),
            const SizedBox(width: S.md),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${items[i]['title'] ?? ''}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                Text([if (groups[items[i]['g']] != null) groups[items[i]['g']], topicRef(items[i])].join(' · '), style: TextStyle(color: C.gold, fontWeight: FontWeight.w700, fontSize: 12.5)),
                Text('${items[i]['body'] ?? ''}', maxLines: 2, overflow: TextOverflow.ellipsis, style: mutedStyle),
              ]),
            ),
            Icon(Icons.chevron_right_rounded, color: C.muted),
          ]),
        ),
      Text('${d['sources'] ?? ''}', style: mutedStyle.copyWith(fontSize: 11.5), textAlign: TextAlign.center),
    ]);
  }
}

/// One item: its ayat from the mushaf (copy, open the page), what it means, and its lesson. Opening it ticks it
/// as read (then [onRead]); previous and next open in its place.
class AyatTopicScreen extends StatefulWidget {
  final AyatTopics book;
  final List<Map> items;
  final int index;
  final Map<String, String> groups;
  final String sources;
  final VoidCallback? onRead;
  const AyatTopicScreen({super.key, required this.book, required this.items, required this.index, this.groups = const {}, this.sources = '', this.onRead});
  @override
  State<AyatTopicScreen> createState() => _AyatTopicScreenState();
}

class _AyatTopicScreenState extends State<AyatTopicScreen> {
  bool ready = QuranText.text != null;

  @override
  void initState() {
    super.initState();
    _markRead();
    if (!ready) QuranText.load().then((_) => mounted ? setState(() => ready = true) : null);
  }

  Future<void> _markRead() async {
    final id = '${widget.items[widget.index]['id']}';
    final read = {for (final x in await Store.get<List>(widget.book.readKey, [])) '$x'};
    if (!read.add(id)) return;
    await Store.set(widget.book.readKey, read.toList());
    widget.onRead?.call();
  }

  void _goTo(int k) => Navigator.of(context).pushReplacement(MaterialPageRoute(
        builder: (_) => AyatTopicScreen(book: widget.book, items: widget.items, index: k, groups: widget.groups, sources: widget.sources, onRead: widget.onRead),
      ));

  Widget _head(String t, IconData icon, [Widget? end]) => Row(children: [
        Icon(icon, size: 20, color: C.gold),
        const SizedBox(width: S.sm),
        Expanded(child: Text(t, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17))),
        ?end,
      ]);

  @override
  Widget build(BuildContext context) {
    final b = widget.book;
    final it = widget.items[widget.index];
    final i = widget.index, n = widget.items.length;
    if (!ready) return LoadingPage(title: '${it['title'] ?? ''}');
    final r = (it['ayat'] as List).cast<int>();
    final ayat = topicAyatText(it, QuranText.text!);
    final page = QuranText.page!['${r[0]}:${r[1]}'] ?? 1;
    String short(Object? t) {
      final s = '$t';
      return s.length > 22 ? '${s.substring(0, 21)}…' : s;
    }

    return AppPage(title: short(it['title']), children: [
      HeroBanner(
        kicker: '${widget.groups[it['g']] ?? b.title} — ${toAr(i + 1)} من ${toAr(n)}',
        title: '${it['title'] ?? ''}',
        subtitle: topicRef(it),
        icon: b.icon,
        colors: b.colors,
      ),
      Container(
        padding: const EdgeInsets.fromLTRB(S.lg, S.md, S.lg, S.xs),
        decoration: BoxDecoration(color: C.paper, borderRadius: BorderRadius.circular(R.lg), border: Border.all(color: C.border)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(ayat, textAlign: TextAlign.center, style: quranStyle.copyWith(fontSize: 21)),
          Row(children: [
            Expanded(child: Text(topicRef(it), style: mutedStyle.copyWith(fontSize: 12))),
            IconButton(
              tooltip: 'نسخ',
              visualDensity: VisualDensity.compact,
              onPressed: () {
                Clipboard.setData(ClipboardData(text: '﴿$ayat﴾ ${topicRef(it)}'));
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم النسخ')));
              },
              icon: Icon(Icons.copy_rounded, size: 18, color: C.muted),
            ),
            ShareCardButton(ShareContent(label: b.title, text: '﴿$ayat﴾', source: topicRef(it), font: CardFont.quran)),
            TextButton.icon(
              onPressed: () => go(context, MushafScreen(page: page)),
              icon: const Icon(Icons.menu_book_rounded, size: 18),
              label: Text('في المصحف (ص ${toAr(page)})'),
            ),
          ]),
        ]),
      ),
      _head(b.bodyTitle, Icons.auto_stories_rounded, ShareCardButton(ShareContent(label: '${it['title'] ?? ''}', text: '${it['body'] ?? ''}', source: '${b.title}، ${topicRef(it)}'))),
      AppCard(padding: const EdgeInsets.all(S.lg), child: Text('${it['body'] ?? ''}', style: bodyStyle.copyWith(fontSize: 16, height: 1.95))),
      if ('${it['lesson'] ?? ''}'.isNotEmpty) ...[
        _head(b.lessonTitle ?? 'الفائدة', Icons.lightbulb_rounded),
        AppCard(padding: const EdgeInsets.all(S.md), color: C.goldSoft, child: Text('${it['lesson']}', style: const TextStyle(fontSize: 15, height: 1.8, fontWeight: FontWeight.w600))),
      ],
      PrevNextBar(
        prevTitle: i > 0 ? '${widget.items[i - 1]['title'] ?? ''}' : null,
        onPrev: i > 0 ? () => _goTo(i - 1) : null,
        nextTitle: i < n - 1 ? '${widget.items[i + 1]['title'] ?? ''}' : null,
        onNext: i < n - 1 ? () => _goTo(i + 1) : null,
      ),
      if (widget.sources.isNotEmpty) Text(widget.sources, style: mutedStyle.copyWith(fontSize: 11.5), textAlign: TextAlign.center),
    ]);
  }
}

/// «اختبر نفسك»: ten questions on a book: which surah holds these ayat, or which title goes with this meaning.
/// The best score is kept per book.
class AyatQuizScreen extends StatefulWidget {
  final AyatTopics book;
  final List<Map> items;
  const AyatQuizScreen({super.key, required this.book, required this.items});
  @override
  State<AyatQuizScreen> createState() => _AyatQuizScreenState();
}

class _AyatQuizScreenState extends State<AyatQuizScreen> {
  List<TopicQuestion> qs = const [];
  int at = 0, score = 0;
  String? picked;

  @override
  void initState() {
    super.initState();
    QuranText.load().then((_) => mounted ? setState(_start) : null);
  }

  void _start() {
    qs = topicQuestions(widget.items, math.Random());
    at = 0;
    score = 0;
    picked = null;
  }

  Future<void> _pick(String a) async {
    if (picked != null) return;
    final right = a == qs[at].answer;
    right ? HapticFeedback.lightImpact() : HapticFeedback.mediumImpact();
    setState(() {
      picked = a;
      if (right) score++;
    });
    final key = '${widget.book.readKey}QuizBest';
    if (at == qs.length - 1 && score > await Store.get<int>(key, 0)) await Store.set(key, score);
  }

  @override
  Widget build(BuildContext context) {
    final b = widget.book;
    if (qs.isEmpty) return LoadingPage(title: 'اختبار ${b.title}');
    final done = at >= qs.length;
    return Scaffold(
      appBar: AppBar(title: Text('اختبار ${b.title}')),
      body: ListView(padding: const EdgeInsets.fromLTRB(S.lg, S.sm, S.lg, 48), children: [
        if (done) ...[
          HeroBanner(
            kicker: 'النتيجة',
            title: '${toAr(score)} من ${toAr(qs.length)}',
            subtitle: score >= qs.length * 0.8 ? 'ما شاء الله! واصل القراءة والتدبر.' : 'اقرأ ما أخطأت فيه من القائمة، ثم أعد المحاولة.',
            icon: Icons.emoji_events_rounded,
            colors: b.colors,
          ),
          const SizedBox(height: S.md),
          AppButton('اختبار جديد', icon: Icons.refresh_rounded, onPressed: () => setState(_start)),
        ] else
          ..._question(qs[at]),
      ]),
    );
  }

  List<Widget> _question(TopicQuestion q) {
    final it = q.item;
    return [
      Row(children: [
        Text('السؤال ${toAr(at + 1)} من ${toAr(qs.length)}', style: mutedStyle),
        const Spacer(),
        Text('صحيح: ${toAr(score)}', style: TextStyle(color: C.primary, fontWeight: FontWeight.w800)),
      ]),
      const SizedBox(height: S.sm),
      LinearProgressIndicator(value: (at + (picked == null ? 0 : 1)) / qs.length, minHeight: 6, borderRadius: BorderRadius.circular(9)),
      const SizedBox(height: S.md),
      Container(
        padding: const EdgeInsets.all(S.md),
        decoration: BoxDecoration(color: C.paper, borderRadius: BorderRadius.circular(R.lg), border: Border.all(color: C.border)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(q.bySurah ? 'في أي سورة هذه الآيات؟' : 'ما العنوان الذي يناسب هذا المعنى؟', textAlign: TextAlign.center, style: TextStyle(color: C.muted, fontWeight: FontWeight.w700)),
          const SizedBox(height: S.sm),
          q.bySurah
              ? Text(topicAyatText(it, QuranText.text!), textAlign: TextAlign.center, style: quranStyle.copyWith(fontSize: 20))
              : Text('${it['body'] ?? ''}', style: bodyStyle.copyWith(fontSize: 15.5, height: 1.9)),
          if (picked != null) ...[
            const SizedBox(height: S.sm),
            Text('${it['title'] ?? ''} ${topicRef(it)}', textAlign: TextAlign.center, style: TextStyle(color: C.gold, fontWeight: FontWeight.w700, fontSize: 13)),
          ],
        ]),
      ),
      const SizedBox(height: S.md),
      for (final o in q.options)
        Padding(
          padding: const EdgeInsets.only(bottom: S.sm),
          child: AppCard(
            onTap: picked == null ? () => _pick(o) : null,
            color: picked == null
                ? null
                : o == q.answer
                    ? C.primarySoft
                    : o == picked
                        ? C.roseSoft
                        : null,
            padding: const EdgeInsets.symmetric(horizontal: S.md, vertical: S.md),
            child: Row(children: [
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(o, maxLines: 1, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                ),
              ),
              if (picked != null && o == q.answer) Icon(Icons.check_circle_rounded, color: C.primary),
              if (picked == o && o != q.answer) Icon(Icons.cancel_rounded, color: C.danger),
            ]),
          ),
        ),
      if (picked != null) ...[
        const SizedBox(height: S.sm),
        AppButton(at == qs.length - 1 ? 'النتيجة' : 'السؤال التالي', icon: Icons.arrow_forward_rounded, iconEnd: true, onPressed: () => setState(() {
              at++;
              picked = null;
            })),
      ],
    ];
  }
}
