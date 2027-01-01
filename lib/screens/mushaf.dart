import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';
import '../data/repo.dart';
import '../main.dart' show navKey;
import '../routes.dart';
import '../services/ayah_clip.dart';
import '../services/ayah_voice.dart';
import '../services/player.dart';
import '../services/quran_tools.dart';
import '../services/reciters.dart';
import '../services/store.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../widgets/ayat_share.dart';
import '../widgets/share_card.dart';
import '../widgets/ui.dart';
import 'hifz.dart' show HifzSession;
import 'quran_extra.dart';

/// Reading looks: page, paper, ink, accent (markers, titles), highlight.
class MushafLook {
  final String id, name;
  final Color bg, paper, ink, accent, frame, highlight, banner;
  const MushafLook(this.id, this.name, {required this.bg, required this.paper, required this.ink, required this.accent, required this.frame, required this.highlight, required this.banner});
}

const mushafLooks = [
  MushafLook('light', 'فاتح', bg: Color(0xFFEFE6CF), paper: Color(0xFFFFFBF0), ink: Color(0xFF1B1B1B), accent: Color(0xFF4A5D23), frame: Color(0xFFC8963E), highlight: Color(0xFFF6E3A6), banner: Color(0xFFF4ECD3)),
  MushafLook('sepia', 'ورقي', bg: Color(0xFFDCCBA4), paper: Color(0xFFF3E6C6), ink: Color(0xFF3B2A14), accent: Color(0xFF7A4E1D), frame: Color(0xFFA77B36), highlight: Color(0xFFE9CF8C), banner: Color(0xFFEAD8AE)),
  MushafLook('night', 'ليلي', bg: Color(0xFF060B09), paper: Color(0xFF121C18), ink: Color(0xFFE9E2CC), accent: Color(0xFFC9A227), frame: Color(0xFF8C7322), highlight: Color(0xFF3A3214), banner: Color(0xFF1B2A24)),
];

/// The mushaf: one framed page per screen, swiping like a printed copy. Tap an ayah for tafsir,
/// audio, bookmark and sharing; recite on with the ayah highlighted; tafsir mode; index; themes.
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
  String? playing; // "s:a" being recited
  String? selected; // "s:a" last tapped
  bool reciting = false, chrome = true;
  /// «تحديد آيات»: taps pick ayat (in any order, across pages) to share as text, an image or a video.
  bool picking = false;
  final picked = <String, PickedAyah>{};
  int reciteRun = 0;
  ClipReciter? voice; // who recites ayah by ayah
  double fontSize = 22;
  MushafLook look = mushafLooks.first;
  List<Map<String, dynamic>> bookmarks = [];
  final quarterStarts = <String, int>{}; // "s:a" → quarter number (1..240)
  final sajdas = <String>{};

  /// «إحصائيات القراءة»: a page counts as read after ten seconds on screen.
  Timer? _readTimer;
  void _watchPage(int p) {
    _readTimer?.cancel();
    _readTimer = Timer(const Duration(seconds: 10), () async {
      final n = await QuranTools.notePage(p);
      if (n == null || !mounted || n != await QuranTools.readGoal() || !mounted) return;
      // The daily goal reached while reading.
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('أتممت وردك اليوم: ${arCount(n, pagesN)} — بارك الله فيك'),
        persist: false, // with a button it would stay until tapped
        action: SnackBarAction(label: 'إحصائياتي', onPressed: () => go(navKey.currentContext ?? context, routeFor('/reading-stats')!)),
      ));
    });
  }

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
    // Until a look is picked here, the page follows the app: night pages on the dark theme.
    final lookId = await Store.get<String>('mushafLook', C.dark ? 'night' : 'light');
    look = mushafLooks.firstWhere((l) => l.id == lookId, orElse: () => mushafLooks.first);
    voice = await AyahVoice.reciter();
    bookmarks = await QuranTools.bookmarks();
    for (final x in data['quarters'] as List) {
      if ((x['n'] as int) > 1) quarterStarts['${x['s']}:${x['a']}'] = x['n'];
    }
    sajdas.addAll((data['sajdas'] as List).cast<String>());
    if (!mounted) return;
    setState(() => (q = data, page = p, ctl = PageController(initialPage: p - 1)));
    Store.set('lastPage', p);
    _watchPage(p);
  }

  @override
  void dispose() {
    _readTimer?.cancel();
    reciteRun++;
    if (reciting) Player.stop();
    ctl?.dispose();
    super.dispose();
  }

  List get surahs => q!['surahs'] as List;
  String surahName(int s) => (surahs[s - 1]['name'] as String);
  String shortName(int s) => surahName(s).replaceFirst(RegExp(r'^سُورَةُ\s*'), '');
  int juzOf(int p) => (q!['juz'] as List).lastWhere((j) => (j['page'] as int) <= p)['n'];
  int quarterOf(int p) => (q!['quarters'] as List).lastWhere((j) => (j['page'] as int) <= p)['n'];
  bool pageMarked(int p) => bookmarks.any((b) => b['page'] == p);

  void _goTo(int p) {
    ctl?.jumpToPage((p - 1).clamp(0, pageCount - 1));
  }

  // ---------------- Recitation ----------------

  (int, int)? _nextAyah(int s, int a) {
    if (a < (surahs[s - 1]['ayahs'] as int)) return (s, a + 1);
    if (s < 114) return (s + 1, 1);
    return null;
  }

  /// Recite ayah by ayah from (s, a), highlighting each and turning pages, until stopped.
  Future<void> _reciteFrom(int s, int a) async {
    final run = ++reciteRun;
    final r = voice!;
    setState(() => (reciting = true, playing = '$s:$a'));
    (int, int)? cur = (s, a);
    while (cur != null && run == reciteRun && mounted) {
      final (cs, ca) = cur;
      final p = await QuranTools.ayahPage(cs, ca);
      if (!mounted || run != reciteRun) break;
      if (p != page && !tafsirMode) ctl?.animateToPage(p - 1, duration: const Duration(milliseconds: 450), curve: Curves.easeOutCubic);
      setState(() => playing = '$cs:$ca');
      try {
        final url = await AyahVoice.source(r, cs, ca, surah: _plainSurah(cs));
        if (!mounted || run != reciteRun) break;
        // The next two are fetched while this one is heard, so there is no wait between the ayat.
        final n1 = _nextAyah(cs, ca), n2 = n1 == null ? null : _nextAyah(n1.$1, n1.$2);
        for (final n in [n1, n2].nonNulls) {
          AyahVoice.prepare(r, n.$1, n.$2, surah: _plainSurah(n.$1));
        }
        await Player.playOnce(Track(id: 'ayah-$cs-$ca', title: '${surahName(cs)} · آية ${toAr(ca)}', subtitle: r.label, url: url));
      } catch (e) {
        if (mounted && run == reciteRun) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e is ClipAudioError ? e.message : 'تعذّر تشغيل التلاوة — تحقق من الاتصال')));
        break;
      }
      if (run != reciteRun || Player.current.value?.id != 'ayah-$cs-$ca') break; // stopped, or other audio took over
      cur = _nextAyah(cs, ca);
    }
    if (mounted && run == reciteRun) setState(() => (reciting = false, playing = null));
  }

  String _plainSurah(int s) => surahName(s).replaceFirst('سُورَةُ', 'سورة');

  (int, int)? _prevAyah(int s, int a) {
    if (a > 1) return (s, a - 1);
    if (s > 1) return (s - 1, surahs[s - 2]['ayahs'] as int);
    return null;
  }

  /// «الآية السابقة» / «الآية التالية» while reciting.
  void _step(int by) {
    final p = playing?.split(':');
    if (p == null) return;
    final s = int.parse(p[0]), a = int.parse(p[1]);
    final to = by > 0 ? _nextAyah(s, a) : _prevAyah(s, a);
    if (to != null) _reciteFrom(to.$1, to.$2);
  }

  /// Another reciter: a recitation under way goes on from the same ayah in his voice.
  Future<void> _pickVoice() async {
    final all = await allClipReciters();
    if (!mounted) return;
    final pick = await showModalBottomSheet<ClipReciter>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: C.bg,
      builder: (_) => ReciterPicker(reciters: all, current: voice, silent: false),
    );
    if (pick == null || !mounted) return;
    await AyahVoice.choose(pick);
    if (!mounted) return;
    setState(() => voice = pick);
    final p = playing?.split(':');
    if (reciting && p != null) _reciteFrom(int.parse(p[0]), int.parse(p[1]));
  }

  Widget _voiceRow(bool dark) {
    final ink = dark ? look.accent : C.primary;
    return Row(children: [
      if (reciting) IconButton(tooltip: 'الآية السابقة', visualDensity: VisualDensity.compact, onPressed: () => _step(-1), icon: Icon(Icons.skip_next_rounded, color: ink)),
      Expanded(
        child: InkWell(
          borderRadius: BorderRadius.circular(R.md),
          onTap: _pickVoice,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: S.sm, vertical: 8),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(Icons.record_voice_over_rounded, size: 18, color: ink),
              const SizedBox(width: 6),
              Flexible(child: Text('القارئ: ${voice?.label ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: ink))),
              Icon(Icons.expand_more_rounded, size: 18, color: ink),
            ]),
          ),
        ),
      ),
      if (reciting) IconButton(tooltip: 'الآية التالية', visualDensity: VisualDensity.compact, onPressed: () => _step(1), icon: Icon(Icons.skip_previous_rounded, color: ink)),
    ]);
  }

  Future<void> _stopRecite() async {
    reciteRun++;
    await Player.stop();
    if (mounted) setState(() => (reciting = false, playing = null));
  }

  void _recitePage() {
    if (reciting) {
      _stopRecite();
      return;
    }
    final first = ((q!['pages'] as List)[page - 1] as List).first;
    _reciteFrom(first[0], first[1]);
  }

  // ---------------- Picking ayat ----------------

  void _startPicking(int s, int a, String text) {
    setState(() {
      picking = true;
      chrome = true;
      picked
        ..clear()
        ..['$s:$a'] = PickedAyah(s, a, text);
    });
  }

  /// v1.62.2: the picked ayat are one unbroken run, in the mushaf's order (`pickStep`). Tapping a later ayah picks
  /// it and every ayah between (29 then 31 picks 30 too); only the first or the last can be let go.
  Future<void> _togglePick(int s, int a, String text) async {
    final k = '$s:$a';
    final sorted = _pickedSorted;
    void note(String m) => ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(m)));
    final step = pickStep(
      sorted.isEmpty ? null : _global(sorted.first),
      sorted.isEmpty ? null : _global(sorted.last),
      (surahs[s - 1]['start'] as int) + a,
      isPicked: picked.containsKey(k),
    );
    switch (step) {
      case PickStep.add:
        setState(() => picked[k] = PickedAyah(s, a, text));
      case PickStep.remove:
        setState(() => picked.remove(k));
      case PickStep.before:
        note('اختر آية بعد آخر آية حدّدتها');
      case PickStep.middle:
        note('الآيات المحدّدة متتالية: ألغِ من أولها أو من آخرها');
      case PickStep.tooMany:
        note('يمكن تحديد حتى ${toAr(clipPickMax)} آية في المرة');
      case PickStep.fill:
        final more = await AyahTexts.range(sorted.last.s, sorted.last.a, s, a, max: clipPickMax + 1);
        if (!mounted) return;
        setState(() {
          for (final x in more) {
            picked[x.key] = x;
          }
        });
        note('حُدّدت معها الآيات التي بينهما');
    }
  }

  void _stopPicking() => setState(() {
        picking = false;
        picked.clear();
      });

  List<PickedAyah> get _pickedSorted => [for (final g in groupBySurah(picked.values)) ...g];

  int _global(PickedAyah a) => (surahs[a.s - 1]['start'] as int) + a.a;

  Widget _pickTop(Color barBg) => Container(
        color: barBg,
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
        child: Row(children: [
          IconButton(tooltip: 'إلغاء التحديد', onPressed: _stopPicking, icon: const Icon(Icons.close_rounded, color: Colors.white)),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(picked.isEmpty ? 'حدّد الآيات' : picked.length == 2 ? 'حدّدت آيتين' : 'حدّدت ${arCount(picked.length, ayahsN)}', maxLines: 1, style: const TextStyle(fontFamily: F.serif, fontWeight: FontWeight.w700, fontSize: 18, color: Colors.white)),
              Text('اضغط على آخر آية تريدها، ولو في صفحة أخرى', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11.5, color: C.goldLight)),
            ]),
          ),
          if (picked.isNotEmpty) IconButton(tooltip: 'مسح التحديد', onPressed: () => setState(picked.clear), icon: const Icon(Icons.deselect_rounded, color: Colors.white)),
        ]),
      );

  Widget _pickBottom(bool dark) => Container(
        decoration: BoxDecoration(color: dark ? const Color(0xFF0B1210) : C.card, border: Border(top: BorderSide(color: dark ? Colors.black : C.border))),
        padding: const EdgeInsets.fromLTRB(S.md, S.sm, S.md, S.sm),
        child: Row(children: [
          Expanded(
            child: FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: C.goldFill, minimumSize: const Size.fromHeight(46)),
              onPressed: picked.isEmpty ? null : () => shareAyat(context, _pickedSorted),
              icon: const Icon(Icons.ios_share_rounded),
              label: const Text('مشاركة', maxLines: 1),
            ),
          ),
        ]),
      );

  // ---------------- Ayah sheet ----------------

  void _ayahSheet(int s, int a, String text) {
    setState(() => selected = '$s:$a');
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
          Text('${surahName(s)} · آية ${toAr(a)}', textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w700, color: C.primary)),
          const SizedBox(height: S.sm),
          Container(
            padding: const EdgeInsets.all(S.md),
            decoration: BoxDecoration(color: C.paper, borderRadius: BorderRadius.circular(R.md), border: Border.all(color: C.gold.withValues(alpha: 0.4))),
            child: Text('$text ﴿${toAr(a)}﴾', textAlign: TextAlign.center, style: quranStyle),
          ),
          const SizedBox(height: S.md),
          Wrap(alignment: WrapAlignment.spaceEvenly, runSpacing: S.sm, children: [
            _act(Icons.play_circle_rounded, 'تلاوة من هنا', () {
              Navigator.pop(ctx);
              _reciteFrom(s, a);
            }),
            _act(bookmarks.any((b) => b['s'] == s && b['a'] == a) ? Icons.bookmark_remove_rounded : Icons.bookmark_add_rounded, 'علامة', () async {
              final added = await QuranTools.toggleBookmark(page, s, a);
              bookmarks = await QuranTools.bookmarks();
              if (ctx.mounted) Navigator.pop(ctx);
              if (mounted) {
                setState(() {});
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(added ? 'أُضيفت العلامة' : 'أُزيلت العلامة')));
              }
            }),
            _act(Icons.copy_rounded, 'نسخ', () {
              Clipboard.setData(ClipboardData(text: '$text ﴿${toAr(a)}﴾ [${surahName(s)}]'));
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('نُسخت الآية')));
            }),
            _act(Icons.image_rounded, 'صورة', () {
              Navigator.pop(ctx);
              shareCard(context, ShareContent(label: 'آية قرآنية', text: '﴿$text﴾', source: '${surahName(s)} · آية ${toAr(a)}', font: CardFont.quran));
            }),
            _act(Icons.share_rounded, 'نص', () => SharePlus.instance.share(ShareParams(text: '﴿$text﴾ [${surahName(s)}: ${toAr(a)}]\n\n— من تطبيق «غَرْس» · $appLink'))),
            _act(Icons.movie_creation_rounded, 'فيديو', () {
              Navigator.pop(ctx);
              shareAyat(context, [PickedAyah(s, a, text)]);
            }),
            _act(Icons.checklist_rounded, 'تحديد آيات', () {
              Navigator.pop(ctx);
              _startPicking(s, a, text);
            }),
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
                ? Text('تعذّر تحميل التفسير، تحقق من الاتصال', style: mutedStyle)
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
        child: SizedBox(
          width: 64,
          child: Padding(
            padding: const EdgeInsets.all(4),
            child: Column(children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(color: C.primarySoft, shape: BoxShape.circle),
                child: Icon(i, color: C.primary, size: 24),
              ),
              const SizedBox(height: 2),
              Text(label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 11.5)),
            ]),
          ),
        ),
      );

  // ---------------- Index & settings ----------------

  Future<void> _index() async {
    final pick = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: C.bg,
      builder: (_) => _IndexSheet(data: q!, page: page, bookmarks: bookmarks),
    );
    if (pick != null) _goTo(pick);
  }

  void _settings() {
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      backgroundColor: C.bg,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => Padding(
          padding: const EdgeInsets.fromLTRB(S.lg, 0, S.lg, S.xl),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('إعدادات القراءة', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 18, color: C.primary)),
            const SizedBox(height: S.md),
            const Text('لون الصفحة', style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: S.sm),
            Row(children: [
              for (final l in mushafLooks)
                Expanded(
                  child: GestureDetector(
                    onTap: () {
                      Store.set('mushafLook', l.id);
                      setState(() => look = l);
                      set(() {});
                    },
                    child: Container(
                      margin: const EdgeInsets.symmetric(horizontal: 4),
                      padding: const EdgeInsets.symmetric(vertical: S.md),
                      decoration: BoxDecoration(
                        color: l.paper,
                        borderRadius: BorderRadius.circular(R.md),
                        border: Border.all(color: look.id == l.id ? C.primary : l.frame, width: look.id == l.id ? 3 : 1),
                      ),
                      child: Column(children: [
                        Text('بِسْمِ ٱللَّهِ', style: TextStyle(fontFamily: F.quran, color: l.ink, fontSize: 18)),
                        Text(l.name, style: TextStyle(color: l.accent, fontWeight: FontWeight.w700, fontSize: 12)),
                      ]),
                    ),
                  ),
                ),
            ]),
            const SizedBox(height: S.lg),
            Row(children: [
              const Text('حجم الخط', style: TextStyle(fontWeight: FontWeight.w700)),
              Expanded(
                child: Slider(
                  value: fontSize,
                  min: 16,
                  max: 36,
                  divisions: 10,
                  label: toAr(fontSize.round()),
                  onChanged: (v) {
                    setState(() => fontSize = v);
                    set(() {});
                  },
                  onChangeEnd: (v) => Store.set('mushafFont', v),
                ),
              ),
              Text(toAr(fontSize.round()), style: TextStyle(fontWeight: FontWeight.w700, color: C.primary)),
            ]),
            const SizedBox(height: S.sm),
            AppButton('استمع للسورة كاملة (القارئ الافتراضي)', icon: Icons.headphones_rounded, color: C.gold, onPressed: () async {
              Navigator.pop(ctx);
              await _stopRecite();
              final r = await Reciters.choice();
              final s = ((q!['pages'] as List)[page - 1] as List).first[0] as int;
              final tracks = [for (var n = s; n <= 114; n++) Track(id: 'mushaf-$n', title: surahName(n), subtitle: r['name'], url: surahUrl(r['server'], n), route: '/mushaf')];
              await Player.play(tracks.first, queue: tracks);
            }),
            const SizedBox(height: S.sm),
            AppButton('احفظ هذه السورة (تكرار واختبار)', icon: Icons.school_rounded, outline: true, onPressed: () {
              Navigator.pop(ctx);
              final s = ((q!['pages'] as List)[page - 1] as List).first[0] as int;
              go(context, HifzSession(s: s));
            }),
          ]),
        ),
      ),
    );
  }

  // ---------------- Build ----------------

  @override
  Widget build(BuildContext context) {
    final data = q;
    if (data == null || ctl == null) return const LoadingPage();
    final first = ((data['pages'] as List)[page - 1] as List).first;
    final quarter = quarterOf(page);
    final hizb = (quarter - 1) ~/ 4 + 1;
    final dark = look.id == 'night';
    final barBg = dark ? const Color(0xFF0B1210) : C.primaryDark;

    // Back leaves «تحديد آيات» before it leaves the mushaf.
    return PopScope(
      canPop: !picking,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && picking) _stopPicking();
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
      value: chrome || dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: look.bg,
        // iPhones (and edge-to-edge Android) draw no bar under the clock: the strip under it takes
        // the top bar's colour, or the page's in immersive reading, so the clock stays readable.
        body: Column(children: [
          AnimatedContainer(duration: const Duration(milliseconds: 220), height: MediaQuery.paddingOf(context).top, color: chrome ? barBg : look.bg),
          Expanded(
            child: SafeArea(
          top: false,
          child: Column(children: [
            // Top bar (hidden in immersive reading)
            AnimatedSize(
              duration: const Duration(milliseconds: 220),
              child: !chrome
                  ? const SizedBox(width: double.infinity)
                  : picking
                  ? _pickTop(barBg)
                  : Container(
                      color: barBg,
                      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                      child: Row(children: [
                        IconButton(onPressed: () => Navigator.maybePop(context), icon: const Icon(Icons.arrow_back_rounded, color: Colors.white)),
                        Expanded(
                          child: InkWell(
                            onTap: _index,
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Row(children: [
                                Flexible(child: Text(surahName(first[0]), overflow: TextOverflow.ellipsis, style: const TextStyle(fontFamily: F.serif, fontWeight: FontWeight.w700, fontSize: 18, color: Colors.white))),
                                Icon(Icons.expand_more_rounded, color: C.goldLight, size: 18),
                              ]),
                              Text('صفحة ${toAr(page)}، الجزء ${toAr(juzOf(page))}، الحزب ${toAr(hizb)}', style: TextStyle(fontSize: 11.5, color: C.goldLight)),
                            ]),
                          ),
                        ),
                        IconButton(tooltip: 'الفهرس', onPressed: _index, icon: const Icon(Icons.format_list_bulleted_rounded, color: Colors.white)),
                        IconButton(tooltip: 'البحث', onPressed: () => go(context, const QuranSearchScreen()), icon: const Icon(Icons.search_rounded, color: Colors.white)),
                        IconButton(
                          tooltip: 'علامة على الصفحة',
                          onPressed: () async {
                            final mark = bookmarks.where((b) => b['page'] == page).firstOrNull;
                            if (mark != null) {
                              await QuranTools.toggleBookmark(page, mark['s'], mark['a']);
                            } else {
                              await QuranTools.toggleBookmark(page, first[0], first[1]);
                            }
                            bookmarks = await QuranTools.bookmarks();
                            setState(() {});
                          },
                          icon: Icon(pageMarked(page) ? Icons.bookmark_rounded : Icons.bookmark_border_rounded, color: pageMarked(page) ? C.goldOnDark : Colors.white),
                        ),
                        IconButton(tooltip: 'إعدادات', onPressed: _settings, icon: const Icon(Icons.tune_rounded, color: Colors.white)),
                      ]),
                    ),
            ),
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onTap: () {
                  if (!picking) setState(() => chrome = !chrome);
                },
                child: PageView.builder(
                  controller: ctl,
                  itemCount: pageCount,
                  onPageChanged: (i) {
                    setState(() => page = i + 1);
                    Store.set('lastPage', i + 1);
                    QuranTools.onPageRead(i + 1);
                    _watchPage(i + 1);
                  },
                  itemBuilder: (_, i) => tafsirMode ? _tafsirPage(data, i + 1) : _textPage(data, i + 1),
                ),
              ),
            ),
            // Bottom bar: recite, mode, page slider
            AnimatedSize(
              duration: const Duration(milliseconds: 220),
              child: !chrome
                  ? const SizedBox(width: double.infinity)
                  : picking
                  ? _pickBottom(dark)
                  : Container(
                      decoration: BoxDecoration(color: dark ? const Color(0xFF0B1210) : C.card, border: Border(top: BorderSide(color: dark ? Colors.black : C.border))),
                      padding: const EdgeInsets.fromLTRB(S.sm, 2, S.sm, 4),
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        Row(children: [
                          Text(toAr(page), style: TextStyle(fontWeight: FontWeight.w700, color: dark ? look.accent : C.primary)),
                          Expanded(
                            child: SliderTheme(
                              data: SliderTheme.of(context).copyWith(trackHeight: 3, thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7)),
                              child: Slider(
                                value: page.toDouble(),
                                min: 1,
                                max: pageCount.toDouble(),
                                activeColor: C.gold,
                                inactiveColor: dark ? Colors.white12 : C.border,
                                label: 'صفحة ${toAr(page)}',
                                divisions: pageCount - 1,
                                onChanged: (v) => _goTo(v.round()),
                              ),
                            ),
                          ),
                          Text(toAr(pageCount), style: TextStyle(color: dark ? Colors.white54 : C.muted, fontSize: 12)),
                        ]),
                        _voiceRow(dark),
                        Row(children: [
                          _pill(reciting ? Icons.stop_circle_rounded : Icons.play_circle_rounded, reciting ? 'إيقاف التلاوة' : 'تلاوة الصفحة', reciting ? C.rose : C.primary, _recitePage),
                          const Spacer(),
                          SegmentedButton<bool>(
                            showSelectedIcon: false,
                            style: SegmentedButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                              selectedBackgroundColor: C.primaryFill,
                              selectedForegroundColor: Colors.white,
                              foregroundColor: dark ? Colors.white70 : C.primary,
                            ),
                            segments: const [
                              ButtonSegment(value: false, label: Text('المصحف'), icon: Icon(Icons.menu_book_rounded, size: 16)),
                              ButtonSegment(value: true, label: Text('التفسير'), icon: Icon(Icons.chrome_reader_mode_rounded, size: 16)),
                            ],
                            selected: {tafsirMode},
                            onSelectionChanged: (v) => setState(() => tafsirMode = v.first),
                          ),
                        ]),
                      ]),
                    ),
            ),
          ]),
            ),
          ),
        ]),
      ),
    ),
    );
  }

  Widget _pill(IconData i, String label, Color color, VoidCallback on) => Material(
        color: C.fill(color),
        borderRadius: BorderRadius.circular(99),
        child: InkWell(
          borderRadius: BorderRadius.circular(99),
          onTap: on,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            child: Row(mainAxisSize: MainAxisSize.min, children: [Icon(i, color: Colors.white, size: 18), const SizedBox(width: 4), Text(label, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13))]),
          ),
        ),
      );

  // ---------------- Page ----------------

  Widget _surahBanner(int s) {
    final info = surahs[s - 1];
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: CustomPaint(
        painter: _BannerPainter(frame: look.frame, fill: look.banner),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 6),
          child: Row(children: [
            SizedBox(width: 56, child: Text(info['type'] == 'm' ? 'مكية' : 'مدنية', textAlign: TextAlign.center, style: TextStyle(fontFamily: F.serif, fontSize: 12.5, color: look.ink.withValues(alpha: 0.6)))),
            Expanded(child: Text(surahName(s), textAlign: TextAlign.center, style: TextStyle(fontFamily: F.serif, fontWeight: FontWeight.w700, fontSize: fontSize * 0.95, color: look.accent, height: 1.6))),
            SizedBox(width: 56, child: Text('آياتها ${toAr(info['ayahs'])}', textAlign: TextAlign.center, style: TextStyle(fontFamily: F.serif, fontSize: 12.5, color: look.ink.withValues(alpha: 0.6)))),
          ]),
        ),
      ),
    );
  }

  Widget _textPage(Map<String, dynamic> data, int p) {
    final ayahs = (data['pages'] as List)[p - 1] as List;
    final spans = <InlineSpan>[];
    final blocks = <Widget>[];
    final centred = p <= 2;
    final textStyle = TextStyle(fontFamily: F.quran, fontSize: fontSize, height: 2.15, color: look.ink);
    void flush() {
      if (spans.isEmpty) return;
      blocks.add(Text.rich(TextSpan(children: List.of(spans)), textAlign: centred ? TextAlign.center : TextAlign.justify, style: textStyle));
      spans.clear();
    }

    for (final a in ayahs) {
      final s = a[0] as int, n = a[1] as int;
      final key = '$s:$n';
      if (n == 1) {
        flush();
        blocks.add(_surahBanner(s));
        if (s != 1 && s != 9) blocks.add(Text('بِسْمِ ٱللَّهِ ٱلرَّحْمَٰنِ ٱلرَّحِيمِ', textAlign: TextAlign.center, style: textStyle.copyWith(fontSize: fontSize * 0.95)));
      }
      if (quarterStarts.containsKey(key)) spans.add(TextSpan(text: '۞ ', style: TextStyle(color: look.frame, fontSize: fontSize)));
      final on = picking ? picked.containsKey(key) : playing == key || (playing == null && selected == key);
      void tap() => picking ? _togglePick(s, n, a[2]) : _ayahSheet(s, n, a[2]);
      final rec = TapGestureRecognizer()..onTap = tap;
      spans.add(TextSpan(text: '${a[2]} ', recognizer: rec, style: on ? TextStyle(backgroundColor: look.highlight) : null));
      if (sajdas.contains(key)) spans.add(TextSpan(text: '۩ ', style: TextStyle(color: look.accent)));
      spans.add(WidgetSpan(
        alignment: PlaceholderAlignment.middle,
        child: GestureDetector(
          onTap: tap,
          child: Padding(padding: const EdgeInsets.symmetric(horizontal: 2), child: _AyahMarker(n: n, size: fontSize * 1.25, color: look.frame, ink: look.accent, fill: look.paper)),
        ),
      ));
      spans.add(const TextSpan(text: ' '));
    }
    flush();
    final juz = juzOf(p);
    final names = <int>{for (final a in ayahs) a[0] as int}.map(shortName).join(' · ');

    return Padding(
      padding: const EdgeInsets.all(6),
      child: CustomPaint(
        painter: _FramePainter(frame: look.frame, paper: look.paper),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Column(children: [
            Row(children: [
              Expanded(child: Text(names, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: F.serif, fontWeight: FontWeight.w700, fontSize: 13.5, color: look.accent))),
              if (pageMarked(p)) Icon(Icons.bookmark_rounded, color: C.danger.withValues(alpha: 0.85), size: 20),
              Expanded(child: Text('الجزء ${toAr(juz)}', textAlign: TextAlign.end, style: TextStyle(fontFamily: F.serif, fontWeight: FontWeight.w700, fontSize: 13.5, color: look.accent))),
            ]),
            Divider(color: look.frame.withValues(alpha: 0.5), height: 10),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.only(bottom: S.sm),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 0),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisAlignment: centred ? MainAxisAlignment.center : MainAxisAlignment.start, children: blocks),
                ),
              ),
            ),
            _PageNumber(page: p, color: look.frame, ink: look.accent, fill: look.paper),
          ]),
        ),
      ),
    );
  }

  Widget _tafsirPage(Map<String, dynamic> data, int p) {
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
              child: Container(
                padding: const EdgeInsets.all(S.lg),
                decoration: BoxDecoration(color: look.paper, borderRadius: BorderRadius.circular(R.md), border: Border.all(color: playing == '${a[0]}:${a[1]}' ? look.frame : look.frame.withValues(alpha: 0.3))),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  if (a[1] == 1) _surahBanner(a[0]),
                  Text.rich(
                    TextSpan(children: [
                      TextSpan(text: '${a[2]} '),
                      WidgetSpan(alignment: PlaceholderAlignment.middle, child: _AyahMarker(n: a[1], size: fontSize * 1.2, color: look.frame, ink: look.accent, fill: look.paper)),
                    ]),
                    style: TextStyle(fontFamily: F.quran, fontSize: fontSize, height: 2.1, color: look.ink),
                  ),
                  Divider(color: look.frame.withValues(alpha: 0.3)),
                  if (snap.hasError)
                    Text('تعذّر تحميل التفسير، تحقق من الاتصال', style: mutedStyle)
                  else if (!snap.hasData)
                    LinearProgressIndicator(color: C.gold)
                  else
                    Text(snap.data!['${a[0]}:${a[1]}'] ?? '—', style: bodyStyle.copyWith(fontSize: 17, color: look.ink)),
                ]),
              ),
            ),
        ]),
      ),
    ]);
  }
}

/// Ayah end marker: an eight-point star rosette with the number inside.
class _AyahMarker extends StatelessWidget {
  final int n;
  final double size;
  final Color color, ink, fill;
  const _AyahMarker({required this.n, required this.size, required this.color, required this.ink, required this.fill});

  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: _RosettePainter(color: color, fill: fill),
          child: Center(
            child: Text(toAr(n), style: TextStyle(fontFamily: F.ui, fontWeight: FontWeight.w700, fontSize: size * (n > 99 ? 0.3 : 0.36), color: ink, height: 1)),
          ),
        ),
      );
}

class _RosettePainter extends CustomPainter {
  final Color color, fill;
  _RosettePainter({required this.color, required this.fill});

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2;
    Path square(double rot) {
      final p = Path();
      for (var i = 0; i < 4; i++) {
        final a = rot + i * math.pi / 2;
        final pt = c + Offset(math.cos(a) * r * 0.92, math.sin(a) * r * 0.92);
        i == 0 ? p.moveTo(pt.dx, pt.dy) : p.lineTo(pt.dx, pt.dy);
      }
      return p..close();
    }

    final star = Path.combine(PathOperation.union, square(0), square(math.pi / 4));
    canvas.drawPath(star, Paint()..color = fill);
    canvas.drawPath(star, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = color);
    canvas.drawCircle(c, r * 0.58, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.9
      ..color = color.withValues(alpha: 0.8));
  }

  @override
  bool shouldRepaint(covariant _RosettePainter old) => old.color != color || old.fill != fill;
}

/// Page frame: paper with a double golden border and small rosettes in the corners.
class _FramePainter extends CustomPainter {
  final Color frame, paper;
  _FramePainter({required this.frame, required this.paper});

  @override
  void paint(Canvas canvas, Size size) {
    final outer = RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(10));
    canvas.drawRRect(outer, Paint()..color = paper);
    canvas.drawRRect(outer.deflate(1.5), Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..color = frame);
    canvas.drawRRect(outer.deflate(6), Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = frame.withValues(alpha: 0.7));
    // Corner ornaments
    final p = Paint()..color = frame;
    for (final o in [const Offset(6, 6), Offset(size.width - 6, 6), Offset(6, size.height - 6), Offset(size.width - 6, size.height - 6)]) {
      canvas.save();
      canvas.translate(o.dx, o.dy);
      canvas.rotate(math.pi / 4);
      canvas.drawRect(Rect.fromCenter(center: Offset.zero, width: 8, height: 8), p);
      canvas.restore();
      canvas.drawCircle(o, 2, Paint()..color = paper);
    }
  }

  @override
  bool shouldRepaint(covariant _FramePainter old) => old.frame != frame || old.paper != paper;
}

/// Surah title cartouche: a band with pointed ends.
class _BannerPainter extends CustomPainter {
  final Color frame, fill;
  _BannerPainter({required this.frame, required this.fill});

  @override
  void paint(Canvas canvas, Size size) {
    final h = size.height, w = size.width, tip = 18.0;
    final path = Path()
      ..moveTo(0, h / 2)
      ..lineTo(tip, 0)
      ..lineTo(w - tip, 0)
      ..lineTo(w, h / 2)
      ..lineTo(w - tip, h)
      ..lineTo(tip, h)
      ..close();
    canvas.drawPath(path, Paint()..color = fill);
    canvas.drawPath(path, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = frame);
    final inner = Path()
      ..moveTo(5, h / 2)
      ..lineTo(tip + 3, 4)
      ..lineTo(w - tip - 3, 4)
      ..lineTo(w - 5, h / 2)
      ..lineTo(w - tip - 3, h - 4)
      ..lineTo(tip + 3, h - 4)
      ..close();
    canvas.drawPath(inner, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8
      ..color = frame.withValues(alpha: 0.7));
  }

  @override
  bool shouldRepaint(covariant _BannerPainter old) => old.frame != frame || old.fill != fill;
}

class _PageNumber extends StatelessWidget {
  final int page;
  final Color color, ink, fill;
  const _PageNumber({required this.page, required this.color, required this.ink, required this.fill});

  @override
  Widget build(BuildContext context) => Row(children: [
        Expanded(child: Divider(color: color.withValues(alpha: 0.5))),
        Padding(padding: const EdgeInsets.symmetric(horizontal: 6), child: _AyahMarker(n: page, size: 34, color: color, ink: ink, fill: fill)),
        Expanded(child: Divider(color: color.withValues(alpha: 0.5))),
      ]);
}

/// Index: surahs (searchable), juz', the 240 quarters with their first words, and bookmarks. A page
/// number typed in the box (Arabic or Western digits) jumps straight to that page.
class _IndexSheet extends StatefulWidget {
  final Map<String, dynamic> data;
  final int page;
  final List<Map<String, dynamic>> bookmarks;
  const _IndexSheet({required this.data, required this.page, required this.bookmarks});
  @override
  State<_IndexSheet> createState() => _IndexSheetState();
}

class _IndexSheetState extends State<_IndexSheet> {
  String tab = 'surahs', q = '';

  static const quarterLabel = ['الحزب', 'ربع الحزب', 'نصف الحزب', 'ثلاثة أرباع الحزب'];

  String _plain(String s) => s
      .replaceAll(RegExp(r'[ً-ٰٟۖ-ۭ]'), '')
      .replaceAll('ٱ', 'ا')
      .replaceAll(RegExp('[أإآ]'), 'ا')
      .replaceAllMapped(RegExp('[٠-٩]'), (m) => '${'٠١٢٣٤٥٦٧٨٩'.indexOf(m[0]!)}');

  String _short(Map s) => '${s['name']}'.replaceFirst(RegExp(r'^سُورَةُ\s*'), '');

  @override
  Widget build(BuildContext context) {
    final surahs = widget.data['surahs'] as List;
    final juz = widget.data['juz'] as List;
    final quarters = widget.data['quarters'] as List;
    final t = _plain(q);
    final shown = t.isEmpty ? surahs : surahs.where((s) => _plain(s['name']).contains(t) || '${s['n']}' == t).toList();
    // A number typed in the box is a page (on the surahs tab only past 114, the surah numbers).
    final typed = int.tryParse(t);
    final jump = typed != null && typed >= 1 && typed <= pageCount && (tab != 'surahs' || typed > 114) ? typed : null;
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.85,
      maxChildSize: 0.95,
      builder: (_, sc) => Column(children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: S.lg),
          child: ChipBar<String>(items: const [('surahs', 'السور'), ('juz', 'الأجزاء'), ('hizb', 'الأرباع'), ('marks', 'العلامات')], value: tab, onChanged: (v) => setState(() => (tab = v, q = ''))),
        ),
        if (tab != 'marks')
          Padding(
            padding: const EdgeInsets.fromLTRB(S.lg, S.sm, S.lg, 0),
            child: Row(children: [
              Expanded(
                child: TextField(
                  key: ValueKey(tab),
                  onChanged: (v) => setState(() => q = v.trim()),
                  keyboardType: tab == 'surahs' ? TextInputType.text : TextInputType.number,
                  decoration: InputDecoration(
                    hintText: tab == 'surahs' ? 'اسم السورة أو رقمها، أو رقم صفحة' : 'رقم الصفحة (١–٦٠٤)',
                    prefixIcon: Icon(tab == 'surahs' ? Icons.search_rounded : Icons.tag_rounded),
                    isDense: true,
                    filled: true,
                    fillColor: C.card,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(R.md)),
                  ),
                ),
              ),
              if (jump != null) ...[
                const SizedBox(width: S.sm),
                FilledButton(onPressed: () => Navigator.pop(context, jump), child: Text('صفحة ${toAr(jump)}', maxLines: 1)),
              ],
            ]),
          ),
        Expanded(
          child: ListView(controller: sc, padding: const EdgeInsets.fromLTRB(S.lg, S.sm, S.lg, S.xl), children: [
            if (tab == 'surahs')
              for (final s in shown)
                _row(
                  lead: s['n'] as int,
                  title: s['name'],
                  sub: '${s['type'] == 'm' ? 'مكية' : 'مدنية'}، ${arCount(s['ayahs'], ayahsN)}',
                  trail: 'ص ${toAr(s['page'])}',
                  current: widget.page >= (s['page'] as int) && (s['n'] == 114 || widget.page < (surahs[s['n']]['page'] as int)),
                  onTap: () => Navigator.pop(context, s['page']),
                ),
            if (tab == 'juz')
              for (final j in juz)
                _row(
                  lead: j['n'] as int,
                  title: 'الجزء ${toAr(j['n'])}',
                  sub: '${(surahs[(j['s'] as int) - 1]['name'] as String)} · آية ${toAr(j['a'])}',
                  trail: 'ص ${toAr(j['page'])}',
                  current: widget.page >= (j['page'] as int) && (j['n'] == 30 || widget.page < (juz[j['n']]['page'] as int)),
                  onTap: () => Navigator.pop(context, j['page']),
                ),
            if (tab == 'hizb')
              for (final x in quarters)
                _row(
                  lead: ((x['n'] as int) - 1) ~/ 4 + 1,
                  title: '${x['text']}',
                  sub: '${quarterLabel[((x['n'] as int) - 1) % 4]} ${toAr(((x['n'] as int) - 1) ~/ 4 + 1)}، ${_short(surahs[(x['s'] as int) - 1])} آية ${toAr(x['a'])}',
                  trail: 'ص ${toAr(x['page'])}',
                  current: widget.page >= (x['page'] as int) && (x['n'] == quarters.length || widget.page < (quarters[x['n']]['page'] as int)),
                  onTap: () => Navigator.pop(context, x['page']),
                ),
            if (tab == 'marks') ...[
              if (widget.bookmarks.isEmpty) Padding(padding: EdgeInsets.all(S.xl), child: Text('لا توجد علامات بعد — اضغط على أي آية ثم «علامة»', textAlign: TextAlign.center, style: mutedStyle)),
              for (final b in widget.bookmarks)
                _row(
                  lead: 0,
                  icon: Icons.bookmark_rounded,
                  title: '${surahs[(b['s'] as int) - 1]['name']} · آية ${toAr(b['a'])}',
                  sub: 'صفحة ${toAr(b['page'])}',
                  trail: '',
                  current: false,
                  onTap: () => Navigator.pop(context, b['page']),
                ),
            ],
          ]),
        ),
      ]),
    );
  }

  Widget _row({required int lead, IconData? icon, required String title, required String sub, required String trail, required bool current, required VoidCallback onTap}) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Material(
          color: current ? C.primarySoft : C.card,
          borderRadius: BorderRadius.circular(R.md),
          child: InkWell(
            borderRadius: BorderRadius.circular(R.md),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: S.md, vertical: 10),
              child: Row(children: [
                SizedBox(
                  width: 38,
                  height: 38,
                  child: icon != null
                      ? Icon(icon, color: C.gold)
                      : _AyahMarker(n: lead, size: 38, color: C.gold, ink: C.primary, fill: C.paper),
                ),
                const SizedBox(width: S.md),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontFamily: F.serif, fontWeight: FontWeight.w700, fontSize: 17)),
                    Text(sub, style: mutedStyle.copyWith(fontSize: 12)),
                  ]),
                ),
                Text(trail, style: TextStyle(color: C.primary, fontWeight: FontWeight.w700, fontSize: 12.5)),
              ]),
            ),
          ),
        ),
      );
}
