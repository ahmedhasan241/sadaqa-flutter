import 'package:material_ui/material_ui.dart';
import '../data/repo.dart';
import '../routes.dart';
import '../services/store.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../widgets/ui.dart';
import 'mushaf.dart';
import 'prophets.dart';

const qStoryColors = [Color(0xFF5B5BA8), Color(0xFF33336E)];

/// Opens one Qur'an story in the shared story page.
Widget quranStoryPage(List<Map> all, int i) => ProphetScreen(
      all: all,
      index: i,
      readKey: 'qStoriesRead',
      ayatTitle: 'من آيات القصة',
      surahsLabel: 'وردت في سورة:',
      colors: qStoryColors,
      icon: Icons.menu_book_rounded,
      footer: 'المصادر: القرآن الكريم وكتب التفسير المعتمدة كابن كثير والطبري والسعدي، دون الإسرائيليات؛ وما سكت عنه الوحي لا نجزم به.',
    );

/// «قصص القرآن»: the Qur'an's stories beyond the prophets' own lives — أصحاب الكهف، ذو القرنين،
/// لقمان، قارون… (assets/data/quran_stories.json), with read ticks (Store qStoriesRead).
class QuranStoriesScreen extends StatefulWidget {
  const QuranStoriesScreen({super.key});
  @override
  State<QuranStoriesScreen> createState() => _QuranStoriesScreenState();
}

class _QuranStoriesScreenState extends State<QuranStoriesScreen> {
  List<Map>? list;
  String? intro;
  Set<String> read = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final v = await Future.wait([Repo.load('quran_stories'), Store.get<List>('qStoriesRead', [])]);
    if (!mounted) return;
    setState(() {
      list = (((v[0] as Map)['stories'] as List?) ?? const []).cast<Map>();
      intro = (v[0] as Map)['intro']?.toString();
      read = {for (final x in v[1] as List) '$x'};
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = list;
    if (l == null) return const LoadingPage(title: 'قصص القرآن');
    return AppPage(title: 'قصص القرآن', children: [
      HeroBanner(
        kicker: '﴿نَحْنُ نَقُصُّ عَلَيْكَ أَحْسَنَ ٱلْقَصَصِ﴾ [يوسف: ٣]',
        title: 'قصص القرآن',
        subtitle: intro ?? '',
        icon: Icons.menu_book_rounded,
        colors: qStoryColors,
        stats: [(l.length, 'قصة'), (read.length, 'قرأتها')],
      ),
      for (var i = 0; i < l.length; i++)
        AppCard(
          padding: const EdgeInsets.all(S.md),
          onTap: () async {
            await go(context, quranStoryPage(l, i));
            _load();
          },
          child: Row(children: [
            Container(
              width: 44,
              height: 44,
              alignment: Alignment.center,
              decoration: BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(colors: read.contains(l[i]['id']) ? G.primary : qStoryColors)),
              child: read.contains(l[i]['id'])
                  ? const Icon(Icons.check_rounded, color: Colors.white)
                  : Text(toAr(i + 1), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16)),
            ),
            const SizedBox(width: S.md),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${l[i]['name'] ?? ''}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                if ((l[i]['title'] ?? '').toString().isNotEmpty) Text('${l[i]['title']}', style: TextStyle(color: C.gold, fontWeight: FontWeight.w700, fontSize: 12.5)),
                Text('${l[i]['summary'] ?? ''}', maxLines: 2, overflow: TextOverflow.ellipsis, style: mutedStyle),
              ]),
            ),
            Icon(Icons.chevron_right_rounded, color: C.muted),
          ]),
        ),
    ]);
  }
}

/// «فضائل السور والآيات»: what authentic hadith say about particular surahs and ayat (with a
/// button to read them in the Mushaf), and popular virtues that are not authentic
/// (assets/data/surah_virtues.json).
class SurahVirtuesScreen extends StatefulWidget {
  const SurahVirtuesScreen({super.key});
  @override
  State<SurahVirtuesScreen> createState() => _SurahVirtuesScreenState();
}

class _SurahVirtuesScreenState extends State<SurahVirtuesScreen> {
  Map? data;
  List? pages;
  String tab = 'ok';

  @override
  void initState() {
    super.initState();
    Repo.load('surah_virtues').then((v) => mounted ? setState(() => data = v) : null);
    Repo.quran().then((q) => mounted ? setState(() => pages = q['pages'] as List) : null);
  }

  /// The Mushaf page (1-based) holding surah [s], ayah [a].
  int? _pageOf(Object? s, Object? a) {
    final p = pages;
    if (p == null) return null;
    for (var i = 0; i < p.length; i++) {
      for (final x in p[i] as List) {
        if ('${x[0]}' == '$s' && '${x[1]}' == '$a') return i + 1;
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final d = data;
    if (d == null) return const LoadingPage(title: 'فضائل السور');
    final items = ((d['items'] as List?) ?? const []).cast<Map>();
    final weak = ((d['weak'] as List?) ?? const []).cast<Map>();
    return AppPage(title: 'فضائل السور والآيات', children: [
      HeroBanner(
        kicker: 'من صحيح السنة',
        title: 'فضائل السور والآيات',
        subtitle: (d['intro'] ?? '').toString(),
        icon: Icons.auto_awesome_rounded,
        colors: G.primary,
        stats: [(items.length, 'فضلًا ثابتًا'), (weak.length, 'مشهورًا لا يصح')],
      ),
      ChipBar<String>(
        items: const [('ok', 'ما صحّ في فضلها'), ('weak', 'مشهور لا يصح')],
        value: tab,
        onChanged: (v) => setState(() => tab = v),
      ),
      if (tab == 'ok')
        for (final it in items)
          AppCard(
            padding: const EdgeInsets.all(S.md),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                IconCircle(Icons.auto_awesome_rounded, size: 38, bg: C.goldSoft, color: C.gold),
                const SizedBox(width: S.sm),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${it['title'] ?? ''}', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16.5, color: C.primary)),
                    if (it['s'] != null)
                      Text(
                        '${surahName(it['s'])}${it['from'] != null ? ' · ${it['from'] == it['to'] || it['to'] == null ? 'آية ${toAr(it['from'])}' : 'الآيات ${toAr(it['from'])}–${toAr(it['to'])}'}' : ''}',
                        style: mutedStyle.copyWith(fontSize: 12),
                      ),
                  ]),
                ),
              ]),
              if ((it['when'] ?? '').toString().isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: S.sm),
                  child: Row(children: [
                    Icon(Icons.schedule_rounded, size: 16, color: C.sky),
                    const SizedBox(width: 4),
                    Expanded(child: Text('${it['when']}', style: TextStyle(color: C.sky, fontWeight: FontWeight.w700, fontSize: 13))),
                  ]),
                ),
              if ((it['virtue'] ?? '').toString().isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text('${it['virtue']}', style: bodyStyle.copyWith(fontSize: 14.5))),
              for (final h in ((it['hadith'] as List?) ?? const []).cast<Map>())
                Container(
                  margin: const EdgeInsets.only(top: S.sm),
                  padding: const EdgeInsets.all(S.md),
                  decoration: BoxDecoration(color: C.paper, borderRadius: BorderRadius.circular(R.md), border: Border.all(color: C.border)),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Text('${h['text'] ?? ''}', style: serifStyle.copyWith(fontSize: 18)),
                    Text('${h['source'] ?? ''}', style: mutedStyle.copyWith(fontSize: 12)),
                  ]),
                ),
              if (_pageOf(it['s'], it['from'] ?? 1) case final pg?)
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: TextButton.icon(
                    onPressed: () => go(context, MushafScreen(page: pg)),
                    icon: const Icon(Icons.menu_book_rounded, size: 18),
                    label: Text('اقرأها في المصحف · صفحة ${toAr(pg)}'),
                  ),
                ),
            ]),
          )
      else ...[
        Container(
          padding: const EdgeInsets.all(S.md),
          decoration: BoxDecoration(color: C.goldSoft, borderRadius: BorderRadius.circular(R.md)),
          child: const Text('القرآن كله خير وبركة، وقراءة أي سورة فيها أجر عظيم؛ وإنما ننبّه هنا على فضائل خاصة اشتهرت ولم تثبت عن النبي ﷺ، حتى لا نَنسب إليه ما لم يقل.', style: TextStyle(fontSize: 13.5, height: 1.7)),
        ),
        for (final w in weak)
          AppCard(
            padding: const EdgeInsets.all(S.md),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                Icon(Icons.report_rounded, color: C.rose, size: 20),
                const SizedBox(width: S.sm),
                Expanded(child: Text('${w['title'] ?? ''}', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: C.rose))),
              ]),
              if ((w['claim'] ?? '').toString().isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text('${w['claim']}', style: serifStyle.copyWith(fontSize: 17, color: C.muted))),
              if ((w['note'] ?? '').toString().isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text('${w['note']}', style: const TextStyle(fontSize: 13.5, height: 1.7))),
            ]),
          ),
      ],
    ]);
  }
}
