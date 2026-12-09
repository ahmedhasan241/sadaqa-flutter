import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import '../data/repo.dart';
import '../routes.dart';
import '../services/store.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../widgets/ui.dart';
import 'ayat_topics.dart' show ayatTopicBooks, topicItems;
import 'extra_tools.dart' show glossaryQuestions;
import 'life_tools.dart' show namesQuestions;
import 'review_tools.dart' show missingWordQuestions;
import 'revise_tools.dart' show ayahQuestions;
import 'study_tools.dart' show Person, nextAyahQuestions, people, whoQuestions;
import 'surah_tools.dart' show QuizPage, SurahData, SurahFacts, SurahQuestion, surahQuestions;

// ───────────────────────────── الاختبار المنوّع ─────────────────────────────

/// What «الاختبار المنوّع» draws from: the mushaf, the names, the glossary, the prophets and the companions.
typedef MixedData = ({SurahData d, List<String> names, List<String> meanings, List evidence, List terms, List cats, List<Person> prophets, List<Person> sahaba});

/// How many questions «الاختبار المنوّع» takes from each quiz, in this order: the surahs, the names, the
/// glossary, the prophets, the companions, the missing word, the next ayah. Ten in all.
const mixedShare = [2, 2, 2, 1, 1, 1, 1];

/// Ten questions from the app's quizzes, mixed: see [mixedShare]. The ayah questions come from the last juz'.
List<SurahQuestion> mixedQuestions(MixedData m, math.Random r) {
  final from = [
    surahQuestions(m.d, r),
    namesQuestions(m.names, m.meanings, m.evidence, r),
    glossaryQuestions(m.terms, m.cats, r),
    whoQuestions(m.prophets, r, prophets: true),
    whoQuestions(m.sahaba, r, prophets: false),
    missingWordQuestions(m.d, r, juzAmma: true),
    nextAyahQuestions(m.d, r, juzAmma: true),
  ];
  return [for (var i = 0; i < from.length; i++) ...from[i].take(mixedShare[i])]..shuffle(r);
}

/// Loads what [mixedQuestions] draws from.
Future<MixedData> loadMixedData() async {
  final v = await Future.wait([SurahData.load(), Repo.load('asma'), Repo.load('glossary'), Repo.load('prophets'), Repo.load('sahaba')]);
  final asma = v[1] as Map, g = v[2] as Map;
  return (
    d: v[0] as SurahData,
    names: (asma['ASMA'] as List).cast<String>(),
    meanings: (asma['MEANINGS'] as List).cast<String>(),
    evidence: (asma['EVIDENCE'] as List?) ?? const [],
    terms: g['TERMS'] as List,
    cats: g['CATEGORIES'] as List,
    prophets: people(v[3] as Map, 'prophets'),
    sahaba: people(v[4] as Map, 'sahaba'),
  );
}

/// «الاختبار المنوّع»: ten questions, a few from each of the app's quizzes.
class MixedQuizScreen extends StatefulWidget {
  const MixedQuizScreen({super.key});
  @override
  State<MixedQuizScreen> createState() => _MixedQuizScreenState();
}

class _MixedQuizScreenState extends State<MixedQuizScreen> {
  MixedData? data;

  @override
  void initState() {
    super.initState();
    loadMixedData().then((v) => mounted ? setState(() => data = v) : null);
  }

  @override
  Widget build(BuildContext context) {
    final m = data;
    if (m == null) return const LoadingPage(title: 'الاختبار المنوّع');
    return QuizPage(
      title: 'الاختبار المنوّع',
      bestKey: 'mixedQuizBest',
      make: (r) => mixedQuestions(m, r),
      top: Text('عشرة أسئلة من اختبارات التطبيق كلها: السور، والأسماء الحسنى، والمصطلحات، والأنبياء والصحابة، وآيات من جزء عمّ.', style: mutedStyle.copyWith(fontSize: 12.5)),
    );
  }
}

// ───────────────────────────── اختبر سورة ─────────────────────────────

/// Up to ten questions from the ayahs of one surah: a word left out, or the ayah that follows.
List<SurahQuestion> surahTestQuestions(SurahData d, math.Random r, SurahFacts s) => ayahQuestions(d, r, [for (var a = 1; a <= s.ayahs; a++) (s, a)]);

/// «اختبر سورة»: questions from one surah, chosen from a list or by going to the one before or after. The
/// surah is remembered (`surahTestSurah`).
class SurahTestScreen extends StatefulWidget {
  /// Opens on this surah (1 to 114) instead of the one remembered.
  final int? surah;
  const SurahTestScreen({super.key, this.surah});
  @override
  State<SurahTestScreen> createState() => _SurahTestScreenState();
}

class _SurahTestScreenState extends State<SurahTestScreen> {
  SurahData? data;
  int n = 78;
  List<SurahQuestion> first = [];

  @override
  void initState() {
    super.initState();
    Future.wait([SurahData.load(), Store.get<int>('surahTestSurah', 78)]).then((v) {
      if (!mounted) return;
      setState(() {
        data = v[0] as SurahData;
        n = (widget.surah ?? v[1] as int).clamp(1, 114);
        _prepare();
      });
      if (widget.surah != null) Store.set('surahTestSurah', n);
    });
  }

  void _prepare() => first = surahTestQuestions(data!, math.Random(), data!.surahs[n - 1]);

  void _set(int v) {
    Store.set('surahTestSurah', v);
    setState(() {
      n = v;
      _prepare();
    });
  }

  Future<void> _pick() async {
    final v = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: C.bg,
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.8,
        maxChildSize: 0.95,
        builder: (_, sc) => ListView(controller: sc, padding: const EdgeInsets.fromLTRB(S.lg, 0, S.lg, S.xl), children: [
          Text('اختر سورة', textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17, color: C.text)),
          const SizedBox(height: S.sm),
          for (final s in data!.surahs)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: AppCard(
                onTap: () => Navigator.pop(ctx, s.n),
                color: s.n == n ? C.primarySoft : null,
                padding: const EdgeInsets.symmetric(horizontal: S.md, vertical: 10),
                child: Row(children: [
                  SizedBox(width: 34, child: Text(toAr(s.n), style: TextStyle(fontWeight: FontWeight.w800, color: C.primary))),
                  Expanded(child: Text(s.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: F.serif, fontWeight: FontWeight.w700, fontSize: 16.5, color: C.text))),
                  Text(arCount(s.ayahs, ayahsN), style: mutedStyle.copyWith(fontSize: 12.5)),
                ]),
              ),
            ),
        ]),
      ),
    );
    if (v != null && v != n) _set(v);
  }

  @override
  Widget build(BuildContext context) {
    final d = data;
    if (d == null) return const LoadingPage(title: 'اختبر سورة');
    final s = d.surahs[n - 1];
    final top = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      PrevNextBar(
        prevLabel: 'السورة السابقة',
        prevTitle: n > 1 ? d.surahs[n - 2].short : null,
        onPrev: n > 1 ? () => _set(n - 1) : null,
        nextLabel: 'السورة التالية',
        nextTitle: n < 114 ? d.surahs[n].short : null,
        onNext: n < 114 ? () => _set(n + 1) : null,
      ),
      const SizedBox(height: S.sm),
      AppButton('اختر سورة', icon: Icons.list_rounded, outline: true, onPressed: _pick),
      const SizedBox(height: S.sm),
      Text('الأسئلة من سورة ${s.short}، وهي ${arCount(s.ayahs, ayahsN)}: كلمة ناقصة من آية، أو الآية التي تليها.', style: mutedStyle.copyWith(fontSize: 12.5)),
    ]);
    if (first.isEmpty) {
      return AppPage(title: 'اختبر سورة', children: [
        HeroBanner(
          kicker: 'راجع حفظك',
          title: 'سورة ${s.short}',
          subtitle: 'آيات هذه السورة قصيرة فلا يُسأل عنها هنا. اختر سورة أخرى.',
          icon: Icons.quiz_rounded,
          colors: G.primary,
        ),
        top,
      ]);
    }
    return QuizPage(
      key: ValueKey(n),
      title: 'اختبر سورة',
      bestKey: 'surahTestBest',
      make: (r) {
        final qs = surahTestQuestions(d, r, s);
        return qs.isEmpty ? first : qs;
      },
      top: top,
    );
  }
}

// ───────────────────────────── تقدّمي في القراءة ─────────────────────────────

/// A set of things to read whose read items are kept in the store: its data file, the key of the list in it,
/// and the store key of the ids read.
typedef ReadSet = ({String title, String route, IconData icon, String file, String listKey, String readKey});

const readSets = <ReadSet>[
  (title: 'قصص الأنبياء', route: '/prophets', icon: Icons.auto_stories_rounded, file: 'prophets', listKey: 'prophets', readKey: 'prophetsRead'),
  (title: 'قصص الصحابة', route: '/sahaba', icon: Icons.groups_rounded, file: 'sahaba', listKey: 'sahaba', readKey: 'sahabaRead'),
  (title: 'قصص القرآن', route: '/quran-stories', icon: Icons.menu_book_rounded, file: 'quran_stories', listKey: 'stories', readKey: 'qStoriesRead'),
  (title: 'قصص من السنة النبوية', route: '/sunnah-stories', icon: Icons.history_edu_rounded, file: 'sunnah_stories', listKey: 'stories', readKey: 'sunnahStoriesRead'),
  (title: 'الشمائل المحمدية', route: '/shamail', icon: Icons.favorite_rounded, file: 'shamail', listKey: 'chapters', readKey: 'shamailRead'),
  (title: 'أحكام التجويد', route: '/tajweed', icon: Icons.record_voice_over_rounded, file: 'tajweed', listKey: 'lessons', readKey: 'tajweedRead'),
];

/// How much of a set is read.
typedef SetProgress = ({String title, String route, IconData icon, int total, int read});

/// How many of [ids] are in the stored list [read] (an id no longer in the data is not counted).
int readCount(Iterable ids, List read) {
  final have = {for (final r in read) '$r'};
  return {for (final i in ids) '$i'}.where(have.contains).length;
}

/// The set to go on with: of those begun and not finished, the one with the least left; if none is begun,
/// the first not finished; null when all is read.
SetProgress? nextUp(List<SetProgress> all) {
  final open = all.where((p) => p.read < p.total).toList();
  if (open.isEmpty) return null;
  final begun = open.where((p) => p.read > 0).toList();
  if (begun.isEmpty) return open.first;
  return begun.reduce((a, b) => (b.total - b.read) < (a.total - a.read) ? b : a);
}

/// «تقدّمي في القراءة»: how much is read of each set of stories and lessons, and of the books of «موضوعات
/// القرآن» together, counted from what each section already keeps.
class ReadingProgressScreen extends StatefulWidget {
  const ReadingProgressScreen({super.key});
  @override
  State<ReadingProgressScreen> createState() => _ReadingProgressScreenState();
}

class _ReadingProgressScreenState extends State<ReadingProgressScreen> {
  List<SetProgress>? sets;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final v = await Future.wait<SetProgress>([
      for (final s in readSets)
        Future.wait([Repo.load(s.file), Store.get<List>(s.readKey, [])]).then((x) {
          final ids = [for (final it in ((x[0] as Map)[s.listKey] as List? ?? const [])) (it as Map)['id']];
          return (title: s.title, route: s.route, icon: s.icon, total: ids.length, read: readCount(ids, x[1] as List));
        }),
      Future.wait([
        for (final b in ayatTopicBooks)
          Future.wait([Repo.load(b.data), Store.get<List>(b.readKey, [])]).then((x) {
            final ids = [for (final it in topicItems(x[0] as Map)) it['id']];
            return (ids.length, readCount(ids, x[1] as List));
          }),
      ]).then((books) => (
            title: 'موضوعات القرآن',
            route: '/quran-topics',
            icon: Icons.category_rounded,
            total: books.fold<int>(0, (a, b) => a + b.$1),
            read: books.fold<int>(0, (a, b) => a + b.$2),
          )),
    ]);
    if (mounted) setState(() => sets = v);
  }

  void _open(SetProgress p) => go(context, routeFor(p.route)!).then((_) => _load());

  @override
  Widget build(BuildContext context) {
    final all = sets;
    if (all == null) return const LoadingPage(title: 'تقدّمي في القراءة');
    final total = all.fold<int>(0, (a, p) => a + p.total), read = all.fold<int>(0, (a, p) => a + p.read);
    final next = nextUp(all);
    return AppPage(title: 'تقدّمي في القراءة', children: [
      HeroBanner(
        kicker: 'ما قرأته في التطبيق',
        title: 'تقدّمي في القراءة',
        subtitle: 'القصص والدروس والموضوعات التي قرأتها، وما بقي منها.',
        icon: Icons.insights_rounded,
        colors: G.sky,
        stats: [(read, 'قرأتها'), (total - read, 'باقية'), (all.where((p) => p.read == p.total).length, 'مجموعة أتممتها')],
      ),
      if (next == null)
        AppCard(
          color: C.primarySoft,
          padding: const EdgeInsets.all(S.md),
          child: Text('أتممت قراءة كل المجموعات، ما شاء الله!', textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5, color: C.text, height: 1.7)),
        )
      else
        AppCard(
          color: C.primarySoft,
          onTap: () => _open(next),
          padding: const EdgeInsets.all(S.md),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(next.read > 0 ? 'الأقرب إلى الإتمام' : 'ابدأ من هنا', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5, color: C.primary)),
                Text(next.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: C.text)),
                Text('باقٍ منها ${toAr(next.total - next.read)} من ${toAr(next.total)}', style: mutedStyle.copyWith(fontSize: 12.5)),
              ]),
            ),
            Icon(Icons.chevron_right_rounded, color: C.primary),
          ]),
        ),
      const SectionTitle('المجموعات'),
      for (final p in all)
        Semantics(
          button: true,
          label: '${p.title}، قرأت ${toAr(p.read)} من ${toAr(p.total)}',
          child: AppCard(
            onTap: () => _open(p),
            padding: const EdgeInsets.all(S.md),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(color: C.primarySoft, borderRadius: BorderRadius.circular(R.md)),
                  child: Icon(p.icon, size: 21, color: C.primary),
                ),
                const SizedBox(width: S.md),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(p.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5, color: C.text)),
                    Text(
                      p.read == p.total ? 'أتممتها: ${toAr(p.total)} من ${toAr(p.total)}' : 'قرأت ${toAr(p.read)} من ${toAr(p.total)}',
                      style: p.read == 0 ? mutedStyle.copyWith(fontSize: 12.5) : TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5, color: C.primary),
                    ),
                  ]),
                ),
                if (p.read == p.total) Icon(Icons.check_circle_rounded, size: 20, color: C.primary) else Icon(Icons.chevron_right_rounded, color: C.muted),
              ]),
              const SizedBox(height: S.sm),
              LinearProgressIndicator(value: p.total == 0 ? 0 : p.read / p.total, minHeight: 6, borderRadius: BorderRadius.circular(9), backgroundColor: C.border),
            ]),
          ),
        ),
      Text('يُحسب ما يسجّله كل قسم مقروءًا، وهو محفوظ على هاتفك فقط.', style: mutedStyle.copyWith(fontSize: 12)),
    ]);
  }
}
