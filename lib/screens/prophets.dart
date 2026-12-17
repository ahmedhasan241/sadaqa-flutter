import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';
import '../data/repo.dart';
import '../routes.dart';
import '../services/store.dart';
import '../services/story_audio.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../widgets/share_card.dart' show appLink;
import '../widgets/story_listen.dart';
import '../widgets/ui.dart';
import 'hadith_reader.dart';

/// «قصص الأنبياء»: the 25 prophets named in the Qur'an, in order, from assets/data/prophets.json.
/// A tick marks the stories already read (Store `prophetsRead`).
class ProphetsScreen extends StatefulWidget {
  const ProphetsScreen({super.key});
  @override
  State<ProphetsScreen> createState() => _ProphetsScreenState();
}

class _ProphetsScreenState extends State<ProphetsScreen> {
  List<Map>? list;
  Set<String> read = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final v = await Future.wait([Repo.load('prophets'), Store.get<List>('prophetsRead', [])]);
    if (!mounted) return;
    setState(() {
      list = ((v[0] as Map)['prophets'] as List).cast<Map>();
      read = {for (final x in v[1] as List) x.toString()};
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = list;
    if (l == null) return const LoadingPage();
    return AppPage(title: 'قصص الأنبياء', children: [
      HeroBanner(
        kicker: 'من القرآن الكريم والسنة الصحيحة',
        title: 'قصص الأنبياء عليهم السلام',
        subtitle: '﴿لَقَدْ كَانَ فِي قَصَصِهِمْ عِبْرَةٌ لِّأُولِي الْأَلْبَابِ﴾ [يوسف: ١١١]',
        icon: Icons.auto_stories_rounded,
        colors: const [Color(0xFF7A5A2E), Color(0xFF3F2C12)],
        stats: [(l.length, 'نبيًّا ورسولًا'), (read.length, 'قصة قرأتها')],
      ),
      AppButton('اختبار: مَن هو؟', icon: Icons.person_search_rounded, outline: true, onPressed: () => go(context, routeFor('/who-is')!)),
      for (var i = 0; i < l.length; i++)
        AppCard(
          padding: const EdgeInsets.all(S.md),
          onTap: () async {
            await go(context, ProphetScreen(all: l, index: i));
            _load();
          },
          child: Row(children: [
            Container(
              width: 42,
              height: 42,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: read.contains(l[i]['id']) ? const LinearGradient(colors: G.primary) : const LinearGradient(colors: G.gold),
              ),
              child: read.contains(l[i]['id'])
                  ? const Icon(Icons.check_rounded, color: Colors.white)
                  : Text(toAr(i + 1), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16)),
            ),
            const SizedBox(width: S.md),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                // Name, then the title on its own line: a long title never wraps half-way beside the name.
                Text(l[i]['name'] ?? '', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                if ((l[i]['title'] ?? '').toString().isNotEmpty)
                  Text('${l[i]['title']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: C.gold, fontWeight: FontWeight.w700, fontSize: 12.5)),
                Text(l[i]['summary'] ?? '', maxLines: 2, overflow: TextOverflow.ellipsis, style: mutedStyle),
              ]),
            ),
            Icon(Icons.chevron_right_rounded, color: C.muted),
          ]),
        ),
    ]);
  }
}

/// One prophet's story: sections, key ayat, authentic hadith and lessons; previous / next at the end.
/// Also shows a Companion's story (same data shape) with its own colours, tick key and footer.
/// v1.62.2: where each story set lives on the website, so a shared story opens on its own page.
const storySitePaths = {'prophetsRead': 'prophets', 'sahabaRead': 'sahaba', 'qStoriesRead': 'quran-stories', 'sunnahStoriesRead': 'sunnah-stories'};

/// What «شارك القصة» sends: the story's name, its summary and a link that opens it on the website (anyone can read it
/// there without the app), or the app's own page for a set the website doesn't have.
String storyShareText(String readKey, Map p) {
  final title = '${p['title'] ?? ''}'.trim(), summary = '${p['summary'] ?? ''}'.trim();
  final path = storySitePaths[readKey];
  return [
    '📖 ${p['name'] ?? ''}${title.isEmpty ? '' : '، $title'}',
    if (summary.isNotEmpty) summary,
    'اقرأ القصة كاملة في «غَرْس»، مجانًا لوجه الله:\nhttps://$appLink${path == null ? '' : '/$path/${p['id']}'}',
  ].join('\n\n');
}

class ProphetScreen extends StatefulWidget {
  final List<Map> all;
  final int index;
  final String readKey, ayatTitle, footer, surahsLabel;
  final List<Color> colors;
  final IconData icon;
  const ProphetScreen({
    super.key,
    required this.all,
    required this.index,
    this.readKey = 'prophetsRead',
    this.ayatTitle = 'من آيات قصته',
    this.surahsLabel = 'قصته في سور:',
    this.footer = 'المصادر: القرآن الكريم وصحيح السنة، دون الإسرائيليات. ما سكت عنه الوحي لا نخوض فيه.',
    this.colors = const [Color(0xFF7A5A2E), Color(0xFF3F2C12)],
    this.icon = Icons.auto_stories_rounded,
  });
  @override
  State<ProphetScreen> createState() => _ProphetScreenState();
}

class _ProphetScreenState extends State<ProphetScreen> {
  late int i = widget.index;
  final scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _markRead();
  }

  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  Future<void> _markRead() async {
    final id = widget.all[i]['id'].toString();
    final read = {for (final x in await Store.get<List>(widget.readKey, [])) x.toString()}..add(id);
    await Store.set(widget.readKey, read.toList());
  }

  /// «استمع إلى القصة» (v1.62): the prophets', the Companions' and the Qur'an's stories have narrated episodes;
  /// the Sunnah's stories don't (no series tells them one by one).
  Future<List<StoryEpisodes>> Function()? _audio(Map p) => switch (widget.readKey) {
    'prophetsRead' => () => StoryAudio.prophet('${p['id']}'),
    'qStoriesRead' => () => StoryAudio.quranStory('${p['id']}'),
    'sahabaRead' => () => StoryAudio.companion('${p['name']}'),
    _ => null,
  };

  void _goTo(int n) {
    setState(() => i = n);
    _markRead();
    scroll.jumpTo(0);
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.all[i];
    final sections = ((p['sections'] as List?) ?? const []).cast<Map>();
    final ayat = ((p['ayat'] as List?) ?? const []).cast<Map>();
    final hadith = ((p['hadith'] as List?) ?? const []).cast<Map>();
    final lessons = ((p['lessons'] as List?) ?? const []).cast<String>();
    final surahs = ((p['surahs'] as List?) ?? const []).cast<String>();
    Widget head(String t, IconData icon) => Padding(
          padding: const EdgeInsets.only(top: S.sm),
          child: Row(children: [Icon(icon, color: C.gold, size: 20), const SizedBox(width: S.sm), Text(t, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17))]),
        );
    final children = <Widget>[
      HeroBanner(
        kicker: 'القصة ${toAr(i + 1)} من ${toAr(widget.all.length)}',
        title: p['name'] ?? '',
        subtitle: [if ((p['title'] ?? '').toString().isNotEmpty) p['title'], if ((p['people'] ?? '').toString().isNotEmpty) 'أُرسل إلى: ${p['people']}'].join('\n'),
        icon: widget.icon,
        colors: widget.colors,
      ),
      if ((p['summary'] ?? '').toString().isNotEmpty) Text(p['summary'], style: bodyStyle.copyWith(fontWeight: FontWeight.w600)),
      if (_audio(p) case final load?) StoryListen(key: ValueKey('${widget.readKey}-${p['id']}'), load: load),
      if (surahs.isNotEmpty)
        Wrap(spacing: 6, runSpacing: 6, children: [
          Text(widget.surahsLabel, style: mutedStyle),
          for (final s in surahs)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
              decoration: BoxDecoration(color: C.primarySoft, borderRadius: BorderRadius.circular(99)),
              child: Text(s, style: TextStyle(color: C.primary, fontWeight: FontWeight.w700, fontSize: 12.5)),
            ),
        ]),
      for (final (k, s) in sections.indexed)
        AppCard(
          padding: const EdgeInsets.all(S.lg),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Container(
                width: 26,
                height: 26,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: C.goldSoft, shape: BoxShape.circle),
                child: Text(toAr(k + 1), style: TextStyle(color: C.gold, fontWeight: FontWeight.w800, fontSize: 13)),
              ),
              const SizedBox(width: S.sm),
              Expanded(child: Text(s['title'] ?? '', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: C.primary))),
            ]),
            const SizedBox(height: S.sm),
            Text(s['body'] ?? '', style: bodyStyle.copyWith(fontSize: 15.5, height: 1.95)),
          ]),
        ),
      if (ayat.isNotEmpty) head(widget.ayatTitle, Icons.menu_book_rounded),
      for (final a in ayat)
        Container(
          padding: const EdgeInsets.fromLTRB(S.lg, S.md, S.lg, S.sm),
          decoration: BoxDecoration(color: C.paper, borderRadius: BorderRadius.circular(R.lg), border: Border.all(color: C.border)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('﴿${a['text']}﴾', textAlign: TextAlign.center, style: quranStyle.copyWith(fontSize: 21)),
            Row(children: [
              Expanded(child: Text('[${surahName(a['s'])}: ${toAr(a['a'])}]', style: mutedStyle.copyWith(fontSize: 12))),
              IconButton(
                tooltip: 'نسخ',
                visualDensity: VisualDensity.compact,
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: '﴿${a['text']}﴾ [${surahName(a['s'])}: ${a['a']}]'));
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم النسخ')));
                },
                icon: Icon(Icons.copy_rounded, size: 18, color: C.muted),
              ),
            ]),
          ]),
        ),
      if (hadith.isNotEmpty) head('من السنة', Icons.format_quote_rounded),
      for (final h in hadith)
        AppCard(
          padding: const EdgeInsets.all(S.md),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(h['text'] ?? '', style: serifStyle.copyWith(fontSize: 18.5)),
            Text(h['source'] ?? '', style: mutedStyle.copyWith(fontSize: 12)),
            // «قصص من السنة» name the hadith's number in al-Bukhari: open it whole in the hadith reader.
            if ((h['ref'] as Map?)?['b'] case final int n)
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: TextButton.icon(
                  onPressed: () => go(context, HadithReaderScreen(book: 'bukhari', name: 'صحيح البخاري', number: n)),
                  icon: const Icon(Icons.menu_book_rounded, size: 18),
                  label: Text('الحديث كاملًا في صحيح البخاري (${toAr(n)})'),
                ),
              ),
          ]),
        ),
      if (lessons.isNotEmpty) head('دروس وعبر', Icons.lightbulb_rounded),
      if (lessons.isNotEmpty)
        AppCard(
          padding: const EdgeInsets.all(S.md),
          color: C.goldSoft,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (final l in lessons)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Padding(padding: const EdgeInsets.only(top: 3), child: Icon(Icons.star_rounded, size: 16, color: C.gold)),
                  const SizedBox(width: S.sm),
                  Expanded(child: Text(l, style: const TextStyle(fontSize: 14.5, height: 1.75))),
                ]),
              ),
          ]),
        ),
      // «شارك القصة» (v1.62.2): passing a good story on is a reward of its own.
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        AppButton('شارك القصة', icon: Icons.share_rounded, outline: true, onPressed: () => SharePlus.instance.share(ShareParams(text: storyShareText(widget.readKey, p)))),
        const SizedBox(height: S.xs),
        Text('«مَنْ دَلَّ عَلَى خَيْرٍ فَلَهُ مِثْلُ أَجْرِ فَاعِلِهِ» رواه مسلم', textAlign: TextAlign.center, style: mutedStyle.copyWith(fontSize: 12)),
      ]),
      PrevNextBar(
        prevTitle: i > 0 ? _short(widget.all[i - 1]['name']) : null,
        onPrev: i > 0 ? () => _goTo(i - 1) : null,
        nextTitle: i < widget.all.length - 1 ? _short(widget.all[i + 1]['name']) : null,
        onNext: i < widget.all.length - 1 ? () => _goTo(i + 1) : null,
      ),
      Text(widget.footer, style: mutedStyle.copyWith(fontSize: 11.5), textAlign: TextAlign.center),
    ];
    return Scaffold(
      appBar: AppBar(title: Text(_short(p['name']))),
      body: ListView.separated(
        controller: scroll,
        padding: const EdgeInsets.fromLTRB(S.lg, S.sm, S.lg, 48),
        itemCount: children.length,
        separatorBuilder: (_, _) => const SizedBox(height: S.md),
        itemBuilder: (_, k) => children[k],
      ),
    );
  }
}

String _short(Object? name) => (name ?? '').toString().replaceAll(RegExp(r' (عليهما السلام|عليه السلام|رضي الله عنهما|رضي الله عنها|رضي الله عنه)'), '');

String surahName(Object? n) {
  final i = int.tryParse('$n') ?? 0;
  return i >= 1 && i <= 114 ? surahNamesShort[i - 1] : '';
}

const surahNamesShort = [
  'الفاتحة', 'البقرة', 'آل عمران', 'النساء', 'المائدة', 'الأنعام', 'الأعراف', 'الأنفال', 'التوبة', 'يونس', 'هود', 'يوسف', 'الرعد', 'إبراهيم', 'الحجر', 'النحل', 'الإسراء', 'الكهف', 'مريم', 'طه', //
  'الأنبياء', 'الحج', 'المؤمنون', 'النور', 'الفرقان', 'الشعراء', 'النمل', 'القصص', 'العنكبوت', 'الروم', 'لقمان', 'السجدة', 'الأحزاب', 'سبأ', 'فاطر', 'يس', 'الصافات', 'ص', 'الزمر', 'غافر', //
  'فصلت', 'الشورى', 'الزخرف', 'الدخان', 'الجاثية', 'الأحقاف', 'محمد', 'الفتح', 'الحجرات', 'ق', 'الذاريات', 'الطور', 'النجم', 'القمر', 'الرحمن', 'الواقعة', 'الحديد', 'المجادلة', 'الحشر', 'الممتحنة', //
  'الصف', 'الجمعة', 'المنافقون', 'التغابن', 'الطلاق', 'التحريم', 'الملك', 'القلم', 'الحاقة', 'المعارج', 'نوح', 'الجن', 'المزمل', 'المدثر', 'القيامة', 'الإنسان', 'المرسلات', 'النبأ', 'النازعات', 'عبس', //
  'التكوير', 'الانفطار', 'المطففين', 'الانشقاق', 'البروج', 'الطارق', 'الأعلى', 'الغاشية', 'الفجر', 'البلد', 'الشمس', 'الليل', 'الضحى', 'الشرح', 'التين', 'العلق', 'القدر', 'البينة', 'الزلزلة', 'العاديات', //
  'القارعة', 'التكاثر', 'العصر', 'الهمزة', 'الفيل', 'قريش', 'الماعون', 'الكوثر', 'الكافرون', 'النصر', 'المسد', 'الإخلاص', 'الفلق', 'الناس',
];
