import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:gal/gal.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../services/ayah_clip.dart';
import '../services/crash.dart';
import '../services/quran_tools.dart';
import '../services/store.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../util/platform.dart';
import 'share_card.dart';
import 'ui.dart';

/// Opens «مشاركة الآيات» for [ayat]: copy or send the text, one image, or a video with a reciter.
Future<void> shareAyat(BuildContext context, List<PickedAyah> ayat) async {
  final names = await AyahTexts.surahNames();
  if (!context.mounted || ayat.isEmpty) return;
  await showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: C.bg,
    builder: (_) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.88,
      minChildSize: 0.4,
      maxChildSize: 0.95,
      builder: (_, sc) => AyatSharePanel(ayat: ayat, names: names, controller: sc),
    ),
  );
}

/// The sharing tools for picked ayat. In a sheet it scrolls on its own ([controller]); on a page
/// ([embedded]) it is a plain column inside the page's list.
class AyatSharePanel extends StatefulWidget {
  final List<PickedAyah> ayat;
  final List<String> names;
  final ScrollController? controller;
  final bool embedded;
  /// A dedication to start the video's first slide with, e.g. «صدقة جارية عن روح …» (v1.61).
  final String dedication;
  const AyatSharePanel({super.key, required this.ayat, required this.names, this.controller, this.embedded = false, this.dedication = ''});
  @override
  State<AyatSharePanel> createState() => _AyatSharePanelState();
}

class _AyatSharePanelState extends State<AyatSharePanel> {
  late final List<PickedAyah> ayat = [for (final g in groupBySurah(widget.ayat)) ...g];
  ClipReciter? reciter = clipReciters.first;
  int theme = 0;
  bool tall = true;
  Uint8List? preview;
  ui.Image? logo;
  ClipVideo? job;
  String step = '';
  double done = 0;
  File? video;
  String? error;
  bool saving = false;
  late final dedication = TextEditingController(text: widget.dedication);

  bool get making => job != null;
  bool get tooMany => ayat.length > clipVideoMax;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final r = await Store.get<String>('clipReciter', clipReciters.first.folder);
    theme = (await Store.get<int>('clipTheme', 0)).clamp(0, clipThemes.length - 1);
    tall = await Store.get<bool>('clipTall', true);
    reciter = r == 'none' ? null : await findClipReciter(r);
    logo = await SlidePainter.loadLogo();
    if (mounted) setState(() {});
    _preview();
  }

  @override
  void dispose() {
    job?.cancel();
    dedication.dispose();
    super.dispose();
  }

  /// A small copy of the first ayah's slide, as the video will show it.
  Future<void> _preview() async {
    final w = 360.0, h = tall ? 640.0 : 360.0;
    final p = SlidePainter(t: clipThemes[theme], w: w, h: h, logo: logo, reciterLine: reciter == null ? '' : 'بصوت الشيخ ${reciter!.name}', title: clipTitle(ayat, widget.names));
    final first = ayat.first;
    final slide = ClipSlide(SlideKind.ayah, ayah: first, surah: widget.names[first.s - 1].replaceFirst('سُورَةُ', 'سورة'));
    final bytes = await p.png(slide, index: 0, total: ayat.length);
    if (mounted) setState(() => preview = bytes);
  }

  void _set(VoidCallback f) {
    setState(() {
      f();
      video = null;
      error = null;
    });
    _preview();
  }

  void _setTall(bool v) {
    Store.set('clipTall', v);
    _set(() => tall = v);
  }

  String get _text => clipText(ayat, widget.names);

  void _copy() {
    Clipboard.setData(ClipboardData(text: _text));
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ayat.length == 1 ? 'نُسخت الآية' : 'نُسخت الآيات')));
  }

  void _image() {
    final groups = groupBySurah(ayat);
    final text = groups.map((g) => '﴿${g.map((a) => '${a.text} (${toAr(a.a)})').join(' ')}﴾').join('\n');
    if (text.length > clipImageMaxChars) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('الآيات أطول من أن تُقرأ في صورة واحدة؛ اختر آيات أقل، أو شاركها فيديو')));
      return;
    }
    shareCard(context, ShareContent(label: 'من القرآن الكريم', text: text, source: clipTitle(ayat, widget.names), font: CardFont.quran));
  }

  Future<void> _pickReciter() async {
    final all = await allClipReciters();
    if (!mounted) return;
    // Only reciters with every chosen surah recorded (v1.62).
    final surahs = {for (final a in ayat) a.s};
    final usable = [
      for (final r in all)
        if (surahs.every(r.has)) r,
    ];
    final pick = await showModalBottomSheet<ClipReciter?>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: C.bg,
      builder: (ctx) => ReciterPicker(reciters: usable, current: reciter, missing: all.length - usable.length),
    );
    if (pick == null) return;
    final none = pick.folder == 'none';
    Store.set('clipReciter', pick.folder);
    _set(() => reciter = none ? null : pick);
  }

  Future<void> _make() async {
    final j = ClipVideo();
    setState(() {
      job = j;
      step = reciter == null ? 'جارٍ رسم الشرائح…' : 'جارٍ تنزيل التلاوة…';
      done = 0;
      video = null;
      error = null;
    });
    try {
      final f = await j.make(
        ayat: ayat,
        names: widget.names,
        reciter: reciter,
        theme: clipThemes[theme],
        tall: tall,
        dedication: dedication.text.trim(),
        onStep: (s, d) {
          if (mounted && job == j) setState(() => (step = s, done = d));
        },
      );
      if (mounted && job == j) setState(() => video = f);
    } on ClipCancelled {
      // stopped by the person
    } on ClipAudioError catch (e) {
      // This reciter has no usable recording of the chosen ayat; another one will.
      if (mounted && job == j) setState(() => error = e.message);
    } catch (e, st) {
      final offline = e is SocketException || e is HttpException || e.toString().contains('Timeout');
      // The iPhone stops the encoder when the app leaves the screen (AVFoundation -11847): not a
      // fault of the phone, so not reported; the message says to stay in the app.
      final left = e.toString().contains('-11847') || (e is PlatformException && '${e.message}'.contains('-11847'));
      // The encoder's own words reach «أخطاء التطبيق» in the admin panel, so a phone it fails on can be fixed.
      if (!offline && !left) Crash.report(e is PlatformException ? 'ayah video: ${e.code} ${e.message}' : 'ayah video: $e', st, kind: 'video');
      if (mounted && job == j) {
        setState(
          () => error = offline
              ? 'تعذّر تنزيل التلاوة، تحقق من الاتصال وحاول مرة أخرى'
              : left
                  ? 'توقّف صنع الفيديو لأن التطبيق خرج من الشاشة، ابقَ فيه حتى يكتمل وحاول مرة أخرى'
                  : 'تعذّر صنع الفيديو على هذا الجهاز، حاول مرة أخرى',
        );
      }
    }
    if (mounted && job == j) setState(() => job = null);
  }

  void _cancel() {
    job?.cancel();
    setState(() => job = null);
  }

  Future<void> _shareVideo() async {
    final f = video;
    if (f == null) return;
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(f.path, mimeType: 'video/mp4')],
        text: '${clipTitle(ayat, widget.names)}\nمن تطبيق «غَرْس»',
      ),
    );
  }

  Future<void> _saveVideo() async {
    final f = video;
    if (f == null) return;
    setState(() => saving = true);
    try {
      if (!await Gal.hasPermission(toAlbum: !onIOS)) await Gal.requestPermission(toAlbum: !onIOS);
      await Gal.putVideo(f.path, album: onIOS ? null : 'Sadaqa');
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('حُفظ الفيديو في المعرض ✓')));
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تعذّر الحفظ، اسمح للتطبيق بالوصول إلى الصور')));
    }
    if (mounted) setState(() => saving = false);
  }

  Widget _act(IconData i, String label, VoidCallback on) => Expanded(
    child: InkWell(
      onTap: on,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: C.primarySoft, shape: BoxShape.circle),
              child: Icon(i, color: C.primary, size: 24),
            ),
            const SizedBox(height: 4),
            Text(label, maxLines: 1, style: const TextStyle(fontSize: 12.5)),
          ],
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final n = ayat.length;
    final children = <Widget>[
      if (!widget.embedded) ...[
        Text(
          'مشاركة الآيات',
          textAlign: TextAlign.center,
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 18, color: C.primary),
        ),
        const SizedBox(height: 2),
        Text(clipTitle(ayat, widget.names), textAlign: TextAlign.center, style: mutedStyle),
        const SizedBox(height: S.md),
      ],
      Container(
        constraints: const BoxConstraints(maxHeight: 230),
        padding: const EdgeInsets.all(S.md),
        decoration: BoxDecoration(
          color: C.paper,
          borderRadius: BorderRadius.circular(R.md),
          border: Border.all(color: C.gold.withValues(alpha: 0.4)),
        ),
        child: SingleChildScrollView(
          child: Text(clipText(ayat, widget.names, credit: false), textAlign: TextAlign.center, style: quranStyle.copyWith(fontSize: 20)),
        ),
      ),
      const SizedBox(height: S.md),
      Row(
        children: [
          _act(Icons.copy_rounded, 'نسخ', _copy),
          _act(Icons.share_rounded, 'نص', () => SharePlus.instance.share(ShareParams(text: _text))),
          _act(Icons.image_rounded, 'صورة', _image),
        ],
      ),
      const SizedBox(height: S.lg),
      _videoCard(n),
    ];
    if (widget.embedded) return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children);
    return ListView(controller: widget.controller, padding: const EdgeInsets.fromLTRB(S.lg, 0, S.lg, S.xl), children: children);
  }

  Widget _videoCard(int n) {
    return Container(
      padding: const EdgeInsets.all(S.md),
      decoration: BoxDecoration(
        color: C.card,
        borderRadius: BorderRadius.circular(R.card),
        border: Border.all(color: C.hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.movie_creation_rounded, color: C.gold),
              const SizedBox(width: S.sm),
              Expanded(
                child: Text(
                  'فيديو بصوت قارئ',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16, color: C.text),
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text('كل آية في شريحة تظهر طوال تلاوتها، لتنشره ستوري أو ريلز أو منشورًا', style: mutedStyle),
          const SizedBox(height: S.md),
          if (tooMany)
            Text('الفيديو حتى ${arCount(clipVideoMax, ayahsN)}، وحدّدت ${arCount(n, ayahsN)}. اختر آيات أقل لتصنع منها فيديو.', style: TextStyle(color: C.danger, height: 1.6))
          else ...[
            InkWell(
              onTap: making ? null : _pickReciter,
              borderRadius: BorderRadius.circular(R.md),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: S.md, vertical: S.sm + 2),
                decoration: BoxDecoration(color: C.primarySoft, borderRadius: BorderRadius.circular(R.md)),
                child: Row(
                  children: [
                    Icon(reciter == null ? Icons.volume_off_rounded : Icons.record_voice_over_rounded, color: C.primary, size: 20),
                    const SizedBox(width: S.sm),
                    Text('القارئ: ', style: TextStyle(color: C.muted)),
                    Expanded(
                      child: Text(
                        reciter?.label ?? 'بدون صوت',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontWeight: FontWeight.w700, color: C.primary),
                      ),
                    ),
                    Icon(Icons.expand_more_rounded, color: C.primary),
                  ],
                ),
              ),
            ),
            const SizedBox(height: S.sm),
            Row(
              children: [
                Expanded(
                  child: ChoiceChip(
                    label: const Center(child: Text('طولي (ستوري)', maxLines: 1)),
                    selected: tall,
                    onSelected: making ? null : (_) => _setTall(true),
                  ),
                ),
                const SizedBox(width: S.sm),
                Expanded(
                  child: ChoiceChip(
                    label: const Center(child: Text('مربع (منشور)', maxLines: 1)),
                    selected: !tall,
                    onSelected: making ? null : (_) => _setTall(false),
                  ),
                ),
              ],
            ),
            const SizedBox(height: S.sm),
            Row(
              children: [
                for (var i = 0; i < clipThemes.length; i++)
                  Expanded(
                    child: GestureDetector(
                      onTap: making
                          ? null
                          : () {
                              Store.set('clipTheme', i);
                              _set(() => theme = i);
                            },
                      child: Column(
                        children: [
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: LinearGradient(colors: clipThemes[i].bg),
                              border: Border.all(color: theme == i ? C.gold : C.hairline, width: theme == i ? 3 : 1),
                            ),
                          ),
                          Text(clipThemes[i].name, style: const TextStyle(fontSize: 11)),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: S.md),
            TextField(
              controller: dedication,
              enabled: !making,
              maxLength: 60,
              onChanged: (_) => video == null ? null : setState(() => video = null), // a made video no longer matches
              decoration: const InputDecoration(
                labelText: 'إهداء (اختياري)',
                hintText: 'مثل: صدقة جارية عن روح والدي',
                prefixIcon: Icon(Icons.favorite_border_rounded),
                isDense: true,
              ),
            ),
            const SizedBox(height: S.sm),
            if (preview != null)
              Center(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(R.md),
                  child: Image.memory(preview!, height: tall ? 320 : 220, gaplessPlayback: true, filterQuality: FilterQuality.medium),
                ),
              ),
            const SizedBox(height: S.md),
            if (making) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: LinearProgressIndicator(value: done <= 0 ? null : done, minHeight: 8),
              ),
              const SizedBox(height: S.sm),
              Text(
                '$step ${toAr((done * 100).round())}٪',
                textAlign: TextAlign.center,
                style: TextStyle(fontWeight: FontWeight.w700, color: C.primary),
              ),
              Text('اترك التطبيق مفتوحًا حتى ينتهي', textAlign: TextAlign.center, style: mutedStyle),
              TextButton.icon(onPressed: _cancel, icon: const Icon(Icons.close_rounded), label: const Text('إلغاء')),
            ] else if (video != null) ...[
              Text(
                'الفيديو جاهز ✓',
                textAlign: TextAlign.center,
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16, color: C.primary),
              ),
              const SizedBox(height: S.sm),
              Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(backgroundColor: C.goldFill, minimumSize: const Size.fromHeight(46)),
                      onPressed: _shareVideo,
                      icon: const Icon(Icons.share_rounded),
                      label: const Text('مشاركة الفيديو', maxLines: 1),
                    ),
                  ),
                  const SizedBox(width: S.sm),
                  Expanded(
                    flex: 2,
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(46)),
                      onPressed: saving ? null : _saveVideo,
                      icon: const Icon(Icons.download_rounded),
                      label: const Text('حفظ', maxLines: 1),
                    ),
                  ),
                ],
              ),
            ] else ...[
              if (error != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: S.sm),
                  child: Text(
                    error!,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: C.danger),
                  ),
                ),
              AppButton('اصنع الفيديو', icon: Icons.movie_creation_rounded, color: C.gold, onPressed: _make),
            ],
            if (reciter != null) ...[
              const SizedBox(height: S.sm),
              Text(
                reciter!.timed ? 'التلاوة وتوقيت آياتها من موقع mp3quran.net' : 'التلاوات من موقع EveryAyah (everyayah.com)',
                textAlign: TextAlign.center,
                style: mutedStyle.copyWith(fontSize: 11.5),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

/// «اختر القارئ»: no sound, then every reciter, with a search by name (v1.62).
class ReciterPicker extends StatefulWidget {
  final List<ClipReciter> reciters;
  final ClipReciter? current;

  /// How many reciters are hidden because a chosen surah is not in their recordings.
  final int missing;

  /// «بدون صوت» first (a video can be silent; the mushaf's recitation can't).
  final bool silent;
  const ReciterPicker({super.key, required this.reciters, required this.current, this.missing = 0, this.silent = true});
  @override
  State<ReciterPicker> createState() => _ReciterPickerState();
}

class _ReciterPickerState extends State<ReciterPicker> {
  String q = '';

  static const none = ClipReciter('none', 'بدون صوت (النص فقط)');

  @override
  Widget build(BuildContext context) {
    final key = normalizeAr(q).replaceAll(' ', '');
    final shown = key.isEmpty
        ? widget.reciters
        : [
            for (final r in widget.reciters)
              if (normalizeAr('${r.name}${r.kind}').replaceAll(' ', '').contains(key)) r,
          ];
    final known = clipReciters.length;
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.8,
      maxChildSize: 0.94,
      builder: (_, sc) => Column(
        children: [
          Text('اختر القارئ', textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 17, color: C.primary)),
          Padding(
            padding: const EdgeInsets.fromLTRB(S.lg, S.sm, S.lg, S.xs),
            child: TextField(
              onChanged: (v) => setState(() => q = v),
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: 'ابحث بين ${arCount(widget.reciters.length, readersN)}',
                prefixIcon: const Icon(Icons.search_rounded),
                isDense: true,
                filled: true,
                fillColor: C.card,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(R.md), borderSide: BorderSide(color: C.border)),
                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(R.md), borderSide: BorderSide(color: C.border)),
              ),
            ),
          ),
          Expanded(
            child: ListView.builder(
              controller: sc,
              padding: const EdgeInsets.fromLTRB(S.lg, 0, S.lg, S.xl),
              itemCount: shown.length + 2,
              itemBuilder: (ctx, i) {
                if (i == 0) {
                  return key.isEmpty && widget.silent ? _tile(ctx, none, widget.current == null, Icons.volume_off_rounded) : const SizedBox.shrink();
                }
                if (i == shown.length + 1) {
                  final note = [
                    if (shown.isEmpty) 'لا يوجد قارئ بهذا الاسم',
                    if (widget.missing > 0) 'لا يظهر ${arCount(widget.missing, readersN)} لم تُسجَّل لهم هذه السورة',
                  ];
                  return note.isEmpty
                      ? const SizedBox.shrink()
                      : Padding(
                          padding: const EdgeInsets.only(top: S.md),
                          child: Text(note.join('\n'), textAlign: TextAlign.center, style: mutedStyle.copyWith(fontSize: 12.5, height: 1.7)),
                        );
                }
                final r = shown[i - 1];
                final head = key.isEmpty && (i == 1 || i == known + 1) ? (i == 1 ? 'الأشهر' : 'كل القرّاء') : null;
                final tile = _tile(ctx, r, widget.current?.folder == r.folder, Icons.record_voice_over_rounded);
                if (head == null) return tile;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: S.md, bottom: S.xs),
                      child: Text(head, style: TextStyle(fontWeight: FontWeight.w800, color: C.gold)),
                    ),
                    tile,
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _tile(BuildContext ctx, ClipReciter r, bool on, IconData icon) => ListTile(
    leading: Icon(icon, color: on ? C.primary : C.muted),
    title: Text(r.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: on ? FontWeight.w700 : FontWeight.w400)),
    subtitle: r.folder == 'none' ? null : Text(r.kind, style: mutedStyle.copyWith(fontSize: 12)),
    trailing: on ? Icon(Icons.check_circle_rounded, color: C.primary) : null,
    onTap: () => Navigator.pop(ctx, r),
  );
}
