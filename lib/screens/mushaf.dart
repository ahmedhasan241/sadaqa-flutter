import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';
import '../data/repo.dart';
import '../routes.dart';
import '../services/player.dart';
import '../services/quran_tools.dart';
import '../services/reciters.dart';
import '../services/store.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../widgets/share_card.dart';
import '../widgets/ui.dart';
import 'quran_extra.dart';

/// The mushaf: one page per screen, swiping like a printed copy. Tap an ayah for tafsir,
/// audio, bookmark and sharing; switch to tafsir mode to read ayah + explanation pairs.
class MushafScreen extends StatefulWidget {
  final int page;
  final bool tafsirMode;
  const MushafScreen({super.key, this.page = 0, this.tafsirMode = false});
  @override
  State<MushafScreen> createState() => _MushafScreenState();
}

class _MushafScreenState extends State<MushafScreen> {
  Map<String, dynamic>? q;
  PageController? ctl;
  int page = 1;
  late bool tafsirMode = widget.tafsirMode;
  String edition = 'ar.muyassar';
  String? playing; // "s:a"
  double fontSize = 22;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final data = await Repo.quran();
    var p = widget.page;
    if (p <= 0) p = (await Store.get<num>('lastPage', 1)).toInt();
    edition = await Store.get<String>('tafsirEdition', 'ar.muyassar');
    fontSize = (await Store.get<num>('mushafFont', 22)).toDouble();
    if (!mounted) return;
    setState(() => (q = data, page = p, ctl = PageController(initialPage: p - 1)));
    Store.set('lastPage', p);
  }

  @override
  void dispose() {
    ctl?.dispose();
    super.dispose();
  }

  Future<void> _play(int s, int a) async {
    final key = '$s:$a';
    if (playing == key) {
      await Player.stop();
      setState(() => playing = null);
      return;
    }
    setState(() => playing = key);
    try {
      final name = (q!['surahs'] as List)[s - 1]['name'];
      await Player.playOnce(Track(id: 'ayah-$s-$a', title: '$name · آية ${toAr(a)}', subtitle: 'مشاري العفاسي', url: await QuranTools.ayahAudioUrl(s, a)));
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تعذّر تشغيل التلاوة — تحقق من الاتصال')));
    }
    if (mounted && playing == key) setState(() => playing = null);
  }

  void _ayahSheet(int s, int a, String text) {
    final surahs = q!['surahs'] as List;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: C.bg,
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.6,
        maxChildSize: 0.92,
        builder: (_, sc) => ListView(controller: sc, padding: const EdgeInsets.fromLTRB(S.lg, 0, S.lg, S.xl), children: [
          Text('${surahs[s - 1]['name']} · آية ${toAr(a)}', textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w700, color: C.primary)),
          const SizedBox(height: S.sm),
          Text('$text ﴿${toAr(a)}﴾', textAlign: TextAlign.center, style: quranStyle),
          const SizedBox(height: S.md),
          Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
            _act(Icons.play_circle_rounded, 'استماع', () {
              Navigator.pop(ctx);
              _play(s, a);
            }),
            _act(Icons.bookmark_add_rounded, 'علامة', () async {
              final added = await QuranTools.toggleBookmark(page, s, a);
              if (ctx.mounted) Navigator.pop(ctx);
              if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(added ? 'أُضيفت العلامة' : 'أُزيلت العلامة')));
            }),
            _act(Icons.copy_rounded, 'نسخ', () {
              Clipboard.setData(ClipboardData(text: '$text ﴿${toAr(a)}﴾ [${surahs[s - 1]['name']}]'));
              Navigator.pop(ctx);
            }),
            _act(Icons.ios_share_rounded, 'صورة', () {
              Navigator.pop(ctx);
              shareCard(context, ShareContent(label: 'آية قرآنية', text: '﴿$text﴾', source: '${surahs[s - 1]['name']} · آية ${toAr(a)}', font: CardFont.quran));
            }),
            _act(Icons.share_rounded, 'نص', () => SharePlus.instance.share(ShareParams(text: '﴿$text﴾ [${surahs[s - 1]['name']}: ${toAr(a)}]\n\n— من تطبيق «صدقة جارية» · $appLink'))),
          ]),
          const SizedBox(height: S.md),
          ChipBar<String>(items: [for (final t in tafsirs) (t.$1, t.$2)], value: edition, onChanged: (v) {
            Store.set('tafsirEdition', v);
            setState(() => edition = v);
            Navigator.pop(ctx);
            _ayahSheet(s, a, text);
          }),
          const SizedBox(height: S.sm),
          FutureBuilder<Map<String, String>>(
            future: QuranTools.tafsirPage(page, edition),
            builder: (_, snap) => snap.hasError
                ? const Text('تعذّر تحميل التفسير، تحقق من الاتصال', style: mutedStyle)
                : !snap.hasData
                    ? const Center(child: Padding(padding: EdgeInsets.all(S.lg), child: CircularProgressIndicator()))
                    : Text(snap.data!['$s:$a'] ?? '—', style: bodyStyle.copyWith(fontSize: 17)),
          ),
        ]),
      ),
    );
  }

  Widget _act(IconData i, String label, VoidCallback on) => InkWell(
        onTap: on,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: Column(children: [Icon(i, color: C.primary, size: 30), Text(label, style: const TextStyle(fontSize: 12))]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final data = q;
    if (data == null || ctl == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    final surahs = data['surahs'] as List;
    final juz = data['juz'] as List;
    int juzOf(int p) => juz.lastWhere((j) => (j['page'] as int) <= p)['n'];
    final first = ((data['pages'] as List)[page - 1] as List).first;
    return Scaffold(
      backgroundColor: C.paper,
      appBar: AppBar(
        backgroundColor: C.primary,
        foregroundColor: Colors.white,
        titleTextStyle: const TextStyle(fontFamily: F.ui, fontWeight: FontWeight.w700, fontSize: 15, color: Colors.white),
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(surahs[first[0] - 1]['name'], style: const TextStyle(fontFamily: F.quran, fontSize: 18)),
          Text('صفحة ${toAr(page)} · الجزء ${toAr(juzOf(page))}', style: const TextStyle(fontSize: 11.5, color: C.onPrimaryMuted)),
        ]),
        actions: [
          IconButton(
            tooltip: 'استمع للسورة',
            onPressed: () async {
              final r = await Reciters.choice();
              final s = first[0] as int;
              final tracks = [
                for (var n = s; n <= 114; n++) Track(id: 'mushaf-$n', title: surahs[n - 1]['name'], subtitle: r['name'], url: surahUrl(r['server'], n)),
              ];
              await Player.play(tracks.first, queue: tracks);
            },
            icon: const Icon(Icons.play_circle_outline_rounded),
          ),
          IconButton(tooltip: 'البحث', onPressed: () => go(context, const QuranSearchScreen()), icon: const Icon(Icons.search_rounded)),
          IconButton(
            tooltip: 'العلامات',
            onPressed: () async {
              final b = await QuranTools.bookmarks();
              if (!context.mounted) return;
              final pick = await showModalBottomSheet<int>(
                context: context,
                showDragHandle: true,
                builder: (ctx) => ListView(shrinkWrap: true, children: [
                  if (b.isEmpty) const Padding(padding: EdgeInsets.all(S.xl), child: Text('لا توجد علامات بعد — اضغط على أي آية ثم «علامة»', textAlign: TextAlign.center, style: mutedStyle)),
                  for (final x in b)
                    ListTile(
                      leading: const Icon(Icons.bookmark_rounded, color: C.gold),
                      title: Text('${surahs[x['s'] - 1]['name']} · آية ${toAr(x['a'])}'),
                      subtitle: Text('صفحة ${toAr(x['page'])}'),
                      onTap: () => Navigator.pop(ctx, x['page']),
                    ),
                ]),
              );
              if (pick != null) ctl!.jumpToPage(pick - 1);
            },
            icon: const Icon(Icons.bookmarks_rounded),
          ),
          IconButton(
            tooltip: tafsirMode ? 'المصحف' : 'التفسير',
            onPressed: () => setState(() => tafsirMode = !tafsirMode),
            icon: Icon(tafsirMode ? Icons.menu_book_rounded : Icons.chrome_reader_mode_rounded),
          ),
          PopupMenuButton<double>(
            icon: const Icon(Icons.text_fields_rounded),
            onSelected: (v) {
              Store.set('mushafFont', v);
              setState(() => fontSize = v);
            },
            itemBuilder: (_) => [for (final v in [18.0, 22.0, 26.0, 30.0]) PopupMenuItem(value: v, child: Text('حجم الخط ${toAr(v.toInt())}'))],
          ),
        ],
      ),
      body: PageView.builder(
        controller: ctl,
        itemCount: pageCount,
        onPageChanged: (i) {
          setState(() => page = i + 1);
          Store.set('lastPage', i + 1);
          QuranTools.onPageRead(i + 1);
        },
        itemBuilder: (_, i) => tafsirMode ? _tafsirPage(data, i + 1) : _textPage(data, i + 1),
      ),
    );
  }

  Widget _surahHeader(String name) => Container(
        margin: const EdgeInsets.symmetric(vertical: 8),
        padding: const EdgeInsets.symmetric(vertical: 4),
        decoration: BoxDecoration(color: C.goldSoft, borderRadius: BorderRadius.circular(12), border: Border.all(color: C.gold.withValues(alpha: 0.4))),
        child: Text(name, textAlign: TextAlign.center, style: const TextStyle(fontFamily: F.quran, fontSize: 22, color: C.primary, height: 1.9)),
      );

  Widget _textPage(Map<String, dynamic> data, int p) {
    final surahs = data['surahs'] as List;
    final ayahs = (data['pages'] as List)[p - 1] as List;
    final spans = <InlineSpan>[];
    final blocks = <Widget>[];
    void flush() {
      if (spans.isEmpty) return;
      blocks.add(Text.rich(TextSpan(children: List.of(spans)), textAlign: TextAlign.justify, style: quranStyle.copyWith(fontSize: fontSize, height: 2.2)));
      spans.clear();
    }

    for (final a in ayahs) {
      final s = a[0] as int, n = a[1] as int;
      if (n == 1) {
        flush();
        blocks.add(_surahHeader(surahs[s - 1]['name']));
        if (s != 1 && s != 9) blocks.add(Text('بِسۡمِ ٱللَّهِ ٱلرَّحۡمَٰنِ ٱلرَّحِيمِ', textAlign: TextAlign.center, style: quranStyle.copyWith(fontSize: fontSize)));
      }
      final on = playing == '$s:$n';
      final rec = TapGestureRecognizer()..onTap = () => _ayahSheet(s, n, a[2]);
      spans.add(TextSpan(text: '${a[2]} ', recognizer: rec, style: on ? const TextStyle(backgroundColor: C.goldSoft) : null));
      spans.add(TextSpan(text: '﴿${toAr(n)}﴾ ', recognizer: rec, style: TextStyle(color: C.primary, fontSize: fontSize - 4)));
    }
    flush();
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(S.lg, S.md, S.lg, S.xl),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [...blocks, const SizedBox(height: S.md), Text(toAr(p), textAlign: TextAlign.center, style: mutedStyle)]),
    );
  }

  Widget _tafsirPage(Map<String, dynamic> data, int p) {
    final surahs = data['surahs'] as List;
    final ayahs = (data['pages'] as List)[p - 1] as List;
    return ListView(padding: const EdgeInsets.all(S.md), children: [
      ChipBar<String>(items: [for (final t in tafsirs) (t.$1, t.$2)], value: edition, onChanged: (v) {
        Store.set('tafsirEdition', v);
        setState(() => edition = v);
      }),
      const SizedBox(height: S.sm),
      FutureBuilder<Map<String, String>>(
        future: QuranTools.tafsirPage(p, edition),
        builder: (_, snap) => Column(children: [
          for (final a in ayahs)
            Padding(
              padding: const EdgeInsets.only(bottom: S.sm),
              child: AppCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  if (a[1] == 1) Text('سورة ${(surahs[a[0] - 1]['name'] as String).replaceFirst(RegExp(r'^سُورَةُ\s*'), '')}', textAlign: TextAlign.center, style: const TextStyle(fontFamily: F.serif, fontWeight: FontWeight.w700, fontSize: 22, color: C.primary)),
                  Text('${a[2]} ﴿${toAr(a[1])}﴾', style: quranStyle.copyWith(fontSize: fontSize)),
                  const Divider(color: C.border),
                  if (snap.hasError)
                    const Text('تعذّر تحميل التفسير، تحقق من الاتصال', style: mutedStyle)
                  else if (!snap.hasData)
                    const LinearProgressIndicator(color: C.gold)
                  else
                    Text(snap.data!['${a[0]}:${a[1]}'] ?? '—', style: bodyStyle.copyWith(fontSize: 17)),
                ]),
              ),
            ),
        ]),
      ),
    ]);
  }
}
