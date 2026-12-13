import 'package:just_audio/just_audio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';
import '../data/repo.dart';
import '../main.dart' show navKey;
import '../routes.dart';
import '../services/favs.dart';
import '../services/notify.dart' show pendingRoute;
import '../services/player.dart';
import '../services/reciters.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../widgets/fav_button.dart';
import '../widgets/share_card.dart' show appLink;
import '../widgets/ui.dart';

const _recitersN = Noun('قارئ واحد', 'قارئان', 'قرّاء', 'قارئًا');
const _surahN = Noun('سورة واحدة', 'سورتان', 'سور', 'سورة');

/// All reciters (mp3quran + QuranicAudio) with style / riwaya filters, search and favourites.
class ListenScreen extends StatefulWidget {
  const ListenScreen({super.key});
  @override
  State<ListenScreen> createState() => _ListenScreenState();
}

class _ListenScreenState extends State<ListenScreen> {
  List<Reciter>? all;
  List<String> favs = [];
  String filter = 'all', q = '';
  Object? error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final a = await Reciters.all();
      final f = await Reciters.favs();
      if (mounted) setState(() => (all = a, favs = f, error = null));
    } catch (e) {
      if (mounted) setState(() => error = e);
    }
  }

  bool _matches(Reciter r) {
    final byStyle = switch (filter) {
      'all' => true,
      'fav' => favs.contains(r.id),
      'other' => r.moshaf.any((m) => !isHafs(m)),
      _ => r.moshaf.any((m) => styleOf(m) == filter),
    };
    return byStyle && (q.isEmpty || r.name.contains(q));
  }

  @override
  Widget build(BuildContext context) {
    final a = all;
    if (error != null && a == null) {
      return AppPage(title: 'استماع القرآن', children: [
        const Text('تعذّر تحميل القرّاء — تحقق من الاتصال', textAlign: TextAlign.center),
        AppButton('إعادة المحاولة', onPressed: _load),
      ]);
    }
    if (a == null) return const LoadingPage();
    final list = a.where(_matches).toList();
    final recitations = a.fold<int>(0, (n, r) => n + r.moshaf.length);
    final riwayat = {for (final r in a) for (final m in r.moshaf) riwayaOf(m)}.length;
    return Scaffold(
      appBar: AppBar(title: const Text('استماع القرآن')),
      body: ListView.separated(
        padding: const EdgeInsets.fromLTRB(S.lg, S.sm, S.lg, 100),
        itemCount: list.length + 1,
        separatorBuilder: (_, _) => const SizedBox(height: S.md),
        itemBuilder: (_, i) {
          if (i == 0) {
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              HeroBanner(
                kicker: 'من الحرمين وحول العالم',
                title: 'كل القراء',
                icon: Icons.mic_rounded,
                stats: [(a.length, 'قارئ'), (recitations, 'تلاوة'), (riwayat, 'رواية')],
              ),
              const SizedBox(height: S.md),
              TextField(
                onChanged: (v) => setState(() => q = v.trim()),
                decoration: InputDecoration(
                  hintText: 'ابحث عن قارئ… (مثال: المنشاوي، الحصري)',
                  prefixIcon: const Icon(Icons.search_rounded),
                  filled: true,
                  fillColor: C.card,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(R.md), borderSide: BorderSide(color: C.border)),
                  enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(R.md), borderSide: BorderSide(color: C.border)),
                ),
              ),
              const SizedBox(height: S.md),
              ChipBar<String>(items: styles, value: filter, onChanged: (v) => setState(() => filter = v)),
              const SizedBox(height: S.sm),
              Text(filter == 'fav' && favs.isEmpty ? 'اضغط النجمة بجانب أي قارئ ليظهر هنا' : arCount(list.length, _recitersN), style: mutedStyle),
            ]);
          }
          final r = list[i - 1];
          final tags = {for (final m in r.moshaf) if (!isHafs(m)) riwayaOf(m)}.take(2);
          return AppCard(
            padding: const EdgeInsets.symmetric(horizontal: S.md, vertical: S.sm),
            onTap: () => go(context, ReciterScreen(reciter: r)),
            child: Row(children: [
              IconCircle(Icons.mic_rounded, size: 40, bg: C.goldSoft),
              const SizedBox(width: S.md),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(r.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                  if (tags.isNotEmpty || r.moshaf.length > 1)
                    Wrap(spacing: 4, runSpacing: 4, children: [
                      for (final t in tags) _tag(t, C.roseSoft, C.rose),
                      if (r.moshaf.length > 1) _tag(arCount(r.moshaf.length, const Noun('تلاوة واحدة', 'تلاوتان', 'تلاوات', 'تلاوة')), C.primarySoft, C.primary),
                    ]),
                ]),
              ),
              IconButton(
                tooltip: favs.contains(r.id) ? 'إزالة من المفضّلين' : 'إضافة للمفضّلين',
                onPressed: () async {
                  final f = await Reciters.toggleFav(r.id);
                  setState(() => favs = f);
                },
                icon: Icon(favs.contains(r.id) ? Icons.star_rounded : Icons.star_border_rounded, color: C.gold),
              ),
            ]),
          );
        },
      ),
    );
  }
}

Widget _tag(String t, Color bg, Color fg) => Container(
      margin: const EdgeInsets.only(top: 2),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(99)),
      child: Text(t, style: TextStyle(color: fg, fontSize: 11)),
    );

/// One reciter: choose the recitation, play any surah (continues to the next), set as default.
class ReciterScreen extends StatefulWidget {
  final Reciter reciter;

  /// The recitation to show first (the one playing, when opened from the player bar).
  final int? moshafId;
  const ReciterScreen({super.key, required this.reciter, this.moshafId});
  @override
  State<ReciterScreen> createState() => _ReciterScreenState();
}

class _ReciterScreenState extends State<ReciterScreen> {
  late Moshaf moshaf = widget.reciter.moshaf.firstWhere((m) => m.id == widget.moshafId, orElse: () => widget.reciter.moshaf.first);
  List<int> surahs = [];
  List names = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final q = await Repo.quran();
    var s = moshaf.surahs;
    if (moshaf.qa != null) {
      try {
        s = await Reciters.qaSurahs(moshaf.qa!);
      } catch (_) {}
    }
    if (mounted) setState(() => (names = q['surahs'], surahs = s));
  }

  List<Track> get _tracks => [
        for (final n in surahs)
          Track(id: '${moshaf.id}-$n', title: '${names.isEmpty ? 'سورة $n' : names[n - 1]['name']}${moshaf.partial ? ' (مختارات)' : ''}', subtitle: widget.reciter.name, url: moshaf.url(n), route: '/reciter?id=${Uri.encodeComponent(widget.reciter.id)}&m=${moshaf.id}'),
      ];

  @override
  Widget build(BuildContext context) {
    final r = widget.reciter;
    return Scaffold(
      appBar: AppBar(title: Text(r.name)),
      body: ValueListenableBuilder<Track?>(
        valueListenable: Player.current,
        builder: (_, cur, _) => ListView(padding: const EdgeInsets.fromLTRB(S.lg, S.sm, S.lg, 100), children: [
          if (r.moshaf.length > 1) ...[
            ChipBar<int>(items: [for (final m in r.moshaf) (m.id, m.name)], value: moshaf.id, onChanged: (v) {
              setState(() => moshaf = r.moshaf.firstWhere((m) => m.id == v));
              _load();
            }),
            const SizedBox(height: S.md),
          ],
          Row(children: [
            Expanded(child: AppButton('تشغيل الكل', icon: Icons.play_arrow_rounded, onPressed: surahs.isEmpty ? null : () => Player.play(_tracks.first, queue: _tracks))),
            const SizedBox(width: S.sm),
            Expanded(
              child: AppButton('اجعله افتراضيًا', icon: Icons.star_outline_rounded, outline: true, onPressed: () async {
                // The mushaf plays on from surah to surah: only a whole Quran in order can be its reciter.
                if (!moshaf.complete) {
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('هذه التلاوة ليست للمصحف كاملًا، فلا تصلح قارئًا افتراضيًا — استمع لسورها من هنا')));
                  return;
                }
                await Reciters.setChoice(r, moshaf);
                if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('أصبح ${r.name} القارئ الافتراضي')));
              }),
            ),
          ]),
          const SizedBox(height: S.sm),
          Text('${riwayaOf(moshaf)}، ${arCount(surahs.length, _surahN)}${moshaf.partial ? ' — مختارات، قد يكون بعضها جزءًا من السورة' : ''}', style: mutedStyle),
          if (sourceName(moshaf.source ?? r.source) != null) Text('المصدر: ${sourceName(moshaf.source ?? r.source)}', style: mutedStyle.copyWith(fontSize: 12)),
          const SizedBox(height: S.sm),
          for (final t in _tracks) ...[
            AppCard(
              padding: const EdgeInsets.symmetric(horizontal: S.md, vertical: 4),
              onTap: () => Player.play(t, queue: _tracks),
              child: Row(children: [
                Container(
                  width: 34,
                  height: 34,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: C.goldSoft, shape: BoxShape.circle),
                  child: Text(toAr(int.parse(t.id.split('-').last)), style: TextStyle(color: C.primary, fontWeight: FontWeight.w700, fontSize: 12)),
                ),
                const SizedBox(width: S.md),
                Expanded(child: Text(t.title, style: const TextStyle(fontFamily: F.quran, fontSize: 19, height: 2))),
                Icon(cur?.id == t.id ? Icons.graphic_eq_rounded : Icons.play_circle_rounded, color: C.primary),
              ]),
            ),
            const SizedBox(height: S.md),
          ],
        ]),
      ),
    );
  }
}

/// Live Quran radio stations (mp3quran).
class RadioScreen extends StatefulWidget {
  const RadioScreen({super.key});
  @override
  State<RadioScreen> createState() => _RadioScreenState();
}

class _RadioScreenState extends State<RadioScreen> {
  List<Map<String, dynamic>>? radios;
  String q = '';
  @override
  void initState() {
    super.initState();
    Reciters.radios().then((r) => mounted ? setState(() => radios = r) : null).catchError((_) => mounted ? setState(() => radios = []) : null);
  }

  @override
  Widget build(BuildContext context) {
    final r = radios;
    if (r == null) return const LoadingPage();
    final list = q.isEmpty ? r : r.where((x) => (x['name'] as String).contains(q)).toList();
    return ValueListenableBuilder<Track?>(
      valueListenable: Player.current,
      builder: (_, cur, _) => AppPage(title: 'الإذاعات', children: [
        const HeroBanner(kicker: 'بث مباشر', title: 'إذاعات القرآن الكريم', subtitle: 'إذاعات على مدار الساعة لكبار القراء', icon: Icons.radio_rounded),
        if (r.isEmpty) const Text('تعذّر تحميل الإذاعات — تحقق من الاتصال', textAlign: TextAlign.center),
        TextField(
          onChanged: (v) => setState(() => q = v.trim()),
          decoration: InputDecoration(hintText: 'ابحث عن إذاعة', prefixIcon: const Icon(Icons.search_rounded), filled: true, fillColor: C.card, border: OutlineInputBorder(borderRadius: BorderRadius.circular(R.md))),
        ),
        for (final x in list)
          AppCard(
            padding: const EdgeInsets.symmetric(horizontal: S.md, vertical: S.sm),
            onTap: () => Player.play(Track(id: 'radio-${x['id']}', title: x['name'], subtitle: 'بث مباشر', url: x['url'], route: '/radio')),
            child: Row(children: [
              const IconCircle(Icons.radio_rounded, size: 40),
              const SizedBox(width: S.md),
              Expanded(child: Text(x['name'], style: const TextStyle(fontWeight: FontWeight.w700))),
              Icon(cur?.id == 'radio-${x['id']}' ? Icons.graphic_eq_rounded : Icons.play_circle_rounded, color: C.primary),
            ]),
          ),
      ]),
    );
  }
}

/// «مؤقت النوم»: stop the recitation after a while (it fades out over the last 20 seconds).
Future<void> showSleepTimer(BuildContext context) => showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(S.lg, 0, S.lg, S.lg),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Icon(Icons.bedtime_rounded, color: C.gold),
              const SizedBox(width: S.sm),
              const Text('مؤقت النوم', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18)),
            ]),
            Text('تنام على التلاوة ويتوقف الصوت وحده بهدوء', style: mutedStyle),
            const SizedBox(height: S.md),
            Wrap(spacing: 8, runSpacing: 8, alignment: WrapAlignment.center, children: [
              for (final m in const [5, 10, 15, 20, 30, 45, 60, 90])
                ActionChip(
                  label: Text(arCount(m, minutesN)),
                  onPressed: () {
                    Player.sleep(Duration(minutes: m));
                    Navigator.pop(ctx);
                  },
                ),
            ]),
            if (Player.sleepAt.value != null) ...[
              const SizedBox(height: S.md),
              AppButton('إلغاء المؤقت', outline: true, icon: Icons.close_rounded, onPressed: () {
                Player.sleep(null);
                Navigator.pop(ctx);
              }),
            ],
          ]),
        ),
      ),
    );

/// Bar at the bottom of every screen while something plays (or is paused, or was playing when the app
/// was last closed). Tapping the title opens the page of what plays (the reciter, the podcast…);
/// the arrow opens the full player.
class MiniPlayer extends StatelessWidget {
  const MiniPlayer({super.key});

  /// The bar lives above the navigator, so sheets and pages open through the app's navigator.
  static BuildContext? get _nav => navKey.currentContext;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Track?>(
      valueListenable: Player.current,
      builder: (_, t, _) {
        if (t == null) return const SizedBox.shrink();
        return Material(
          color: C.primaryDark,
          child: SafeArea(
            top: false,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              if (!t.live) const RepaintBoundary(child: _ThinProgress()),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: S.md, vertical: 6),
                child: Row(children: [
                  ValueListenableBuilder<DateTime?>(
                    valueListenable: Player.sleepAt,
                    builder: (_, at, _) => IconButton(
                      tooltip: 'المشغّل',
                      onPressed: () => _nav == null ? null : showNowPlaying(_nav!),
                      icon: Icon(Icons.keyboard_arrow_up_rounded, color: at == null ? Colors.white : C.gold, size: 28),
                    ),
                  ),
                  Expanded(
                    child: InkWell(
                      borderRadius: BorderRadius.circular(R.sm),
                      onTap: () => t.route != null ? pendingRoute.value = t.route : (_nav == null ? null : showNowPlaying(_nav!)),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                          ValueListenableBuilder<DateTime?>(
                            valueListenable: Player.sleepAt,
                            builder: (_, at, _) => at == null
                                ? Text(t.subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: C.onPrimaryMuted, fontSize: 12))
                                : StreamBuilder(
                                    stream: Stream.periodic(const Duration(seconds: 10)),
                                    builder: (_, _) => Text('يتوقف بعد ${_minsLeft(at)}', maxLines: 1, style: TextStyle(color: C.gold, fontSize: 12, fontWeight: FontWeight.w700)),
                                  ),
                          ),
                        ]),
                      ),
                    ),
                  ),
                  IconButton(tooltip: 'السابق', onPressed: Player.previous, icon: const Icon(Icons.skip_next_rounded, color: Colors.white)),
                  const _PlayPause(size: 34, color: Colors.white),
                  IconButton(tooltip: 'التالي', onPressed: Player.next, icon: const Icon(Icons.skip_previous_rounded, color: Colors.white)),
                  IconButton(tooltip: 'إغلاق', onPressed: Player.stop, icon: const Icon(Icons.close_rounded, color: Colors.white70)),
                ]),
              ),
            ]),
          ),
        );
      },
    );
  }
}

class _PlayPause extends StatelessWidget {
  final double size;
  final Color color;
  const _PlayPause({required this.size, required this.color});

  @override
  Widget build(BuildContext context) => StreamBuilder<PlayerState>(
        stream: Player.audio.playerStateStream,
        builder: (_, s) {
          final st = s.data;
          if (st != null && (st.processingState == ProcessingState.loading || st.processingState == ProcessingState.buffering)) {
            return SizedBox(width: size + 14, height: size, child: Center(child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: color))));
          }
          return IconButton(
            tooltip: st?.playing == true ? 'إيقاف مؤقت' : 'تشغيل',
            onPressed: Player.toggle,
            icon: Icon(st?.playing == true ? Icons.pause_circle_filled_rounded : Icons.play_circle_fill_rounded, color: color, size: size),
          );
        },
      );
}

/// A hairline across the top of the bar that fills as the track plays.
class _ThinProgress extends StatelessWidget {
  const _ThinProgress();
  @override
  Widget build(BuildContext context) => StreamBuilder<Duration>(
        stream: Player.positionStream,
        initialData: Player.position,
        builder: (_, s) {
          final d = Player.duration;
          final v = (d == null || d.inMilliseconds == 0) ? 0.0 : (s.data ?? Duration.zero).inMilliseconds / d.inMilliseconds;
          return LinearProgressIndicator(value: v.clamp(0.0, 1.0), minHeight: 2.5, color: C.gold, backgroundColor: Colors.white12);
        },
      );
}

/// The full player's bar: where in the track, and moving there. While a finger drags it only the
/// numbers follow; the player moves once it lets go (until v1.57 every step of the drag was a seek).
/// It works before the track has loaded too: the one put back when the app opened shows its place.
class _SeekBar extends StatefulWidget {
  const _SeekBar();
  @override
  State<_SeekBar> createState() => _SeekBarState();
}

class _SeekBarState extends State<_SeekBar> {
  double? _drag;

  @override
  Widget build(BuildContext context) => StreamBuilder<Duration>(
        stream: Player.positionStream,
        initialData: Player.position,
        builder: (_, s) {
          final d = Player.duration ?? Duration.zero;
          final max = d.inMilliseconds.toDouble();
          final p = _drag != null ? Duration(milliseconds: _drag!.round()) : (s.data ?? Duration.zero);
          return Column(children: [
            Slider(
              value: max <= 0 ? 0 : p.inMilliseconds.clamp(0, max.toInt()).toDouble(),
              max: max <= 0 ? 1 : max,
              onChanged: max <= 0 ? null : (v) => setState(() => _drag = v),
              onChangeEnd: max <= 0
                  ? null
                  : (v) async {
                      await Player.seek(Duration(milliseconds: v.round()));
                      if (mounted) setState(() => _drag = null);
                    },
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: S.md),
              child: Row(children: [
                Text(_clock(p), style: mutedStyle),
                const Spacer(),
                Text(max <= 0 ? '--:--' : _clock(d), style: mutedStyle),
              ]),
            ),
          ]);
        },
      );
}

String _clock(Duration d) {
  final s = d.inSeconds;
  final h = s ~/ 3600, m = s % 3600 ~/ 60, x = s % 60;
  return toAr(h > 0 ? '$h:${two(m)}:${two(x)}' : '${two(m)}:${two(x)}');
}

/// The full player: where in the track (and moving there), 10 seconds back or on, speed, the sleep
/// timer, and the way to the page of what plays.
Future<void> showNowPlaying(BuildContext context) => showModalBottomSheet(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: ValueListenableBuilder<Track?>(
          valueListenable: Player.current,
          builder: (_, t, _) {
            if (t == null) return const SizedBox(height: 80);
            return Padding(
              padding: const EdgeInsets.fromLTRB(S.lg, 0, S.lg, S.lg),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Center(
                  child: Container(
                    width: 96,
                    height: 96,
                    decoration: BoxDecoration(gradient: const LinearGradient(colors: G.primary), borderRadius: BorderRadius.circular(R.lg)),
                    child: Icon(t.live ? Icons.radio_rounded : Icons.graphic_eq_rounded, color: Colors.white, size: 46),
                  ),
                ),
                const SizedBox(height: S.md),
                Text(t.title, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 19)),
                const SizedBox(height: 2),
                Text(t.subtitle, textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis, style: mutedStyle),
                // Save, share, mix and repeat, and what comes next.
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  FavButton(SavedMedia.track(t), size: 26),
                  IconButton(
                    tooltip: 'مشاركة',
                    onPressed: () => SharePlus.instance.share(ShareParams(text: '🎧 ${t.title}${t.subtitle.isEmpty ? '' : ' — ${t.subtitle}'}\nأستمع إليه الآن في تطبيق «غَرْس» · $appLink')),
                    icon: Icon(Icons.ios_share_rounded, color: C.muted),
                  ),
                  if (!t.live) ...[
                    ValueListenableBuilder<int>(
                      valueListenable: Player.queueChanged,
                      builder: (_, _, _) => IconButton(
                        tooltip: 'عشوائي',
                        onPressed: Player.queue.length < 3
                            ? null
                            : () {
                                Player.shuffle();
                                ScaffoldMessenger.of(ctx).showSnackBar(const SnackBar(content: Text('خُلط ترتيب ما بعده'), duration: Duration(seconds: 2)));
                              },
                        icon: Icon(Icons.shuffle_rounded, color: Player.queue.length < 3 ? C.muted.withValues(alpha: 0.4) : C.muted),
                      ),
                    ),
                    ValueListenableBuilder<String>(
                      valueListenable: Player.repeat,
                      builder: (_, r, _) => IconButton(
                        tooltip: switch (r) { 'all' => 'تكرار الكل', 'one' => 'تكرار هذا', _ => 'بلا تكرار' },
                        onPressed: Player.cycleRepeat,
                        icon: Icon(r == 'one' ? Icons.repeat_one_rounded : Icons.repeat_rounded, color: r == 'off' ? C.muted : C.primary),
                      ),
                    ),
                  ],
                  if (Player.queue.length > 1)
                    IconButton(tooltip: 'قائمة التشغيل', onPressed: () => showQueue(ctx), icon: Icon(Icons.queue_music_rounded, color: C.muted)),
                ]),
                if (!t.live) const _SeekBar(),
                Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                  if (!t.live) IconButton(tooltip: '١٠ ثوانٍ للخلف', onPressed: () => Player.skip(-10), icon: Icon(Icons.replay_10_rounded, color: C.primary, size: 30)),
                  IconButton(tooltip: 'السابق', onPressed: Player.previous, icon: Icon(Icons.skip_next_rounded, color: C.primary, size: 34)),
                  _PlayPause(size: 62, color: C.primary),
                  IconButton(tooltip: 'التالي', onPressed: Player.next, icon: Icon(Icons.skip_previous_rounded, color: C.primary, size: 34)),
                  if (!t.live) IconButton(tooltip: '١٠ ثوانٍ للأمام', onPressed: () => Player.skip(10), icon: Icon(Icons.forward_10_rounded, color: C.primary, size: 30)),
                ]),
                if (!t.live) ...[
                  const SizedBox(height: S.sm),
                  StreamBuilder<double>(
                    stream: Player.audio.speedStream,
                    builder: (_, s) => Wrap(spacing: 6, runSpacing: 6, alignment: WrapAlignment.center, children: [
                      for (final v in const [0.75, 1.0, 1.25, 1.5, 2.0])
                        ChoiceChip(
                          label: Text('×${toAr(v == v.roundToDouble() ? v.toInt().toString() : v.toString())}'),
                          selected: ((s.data ?? 1.0) - v).abs() < 0.01,
                          onSelected: (_) => Player.setSpeed(v),
                        ),
                    ]),
                  ),
                ],
                const SizedBox(height: S.md),
                Row(children: [
                  Expanded(
                    child: ValueListenableBuilder<DateTime?>(
                      valueListenable: Player.sleepAt,
                      builder: (_, at, _) => AppButton(at == null ? 'مؤقت النوم' : 'بعد ${_minsLeft(at)}', outline: true, icon: Icons.bedtime_rounded, onPressed: () => showSleepTimer(ctx)),
                    ),
                  ),
                  if (t.route != null) ...[
                    const SizedBox(width: S.sm),
                    Expanded(
                      child: AppButton(_routeLabel(t.route!), icon: Icons.open_in_new_rounded, onPressed: () {
                        Navigator.pop(ctx);
                        pendingRoute.value = t.route;
                      }),
                    ),
                  ],
                ]),
              ]),
            );
          },
        ),
      ),
    );

String _routeLabel(String route) => switch (Uri.parse(route).path) {
      '/reciter' => 'صفحة القارئ',
      '/podcast' || '/podcasts' => 'صفحة البرنامج',
      '/radio' => 'الإذاعات',
      '/mushaf' => 'المصحف',
      '/hifz' => 'الحفظ',
      _ => 'افتح الصفحة',
    };

String _minsLeft(DateTime at) {
  final m = (at.difference(DateTime.now()).inSeconds / 60).ceil().clamp(1, 999);
  return m == 2 ? 'دقيقتين' : arCount(m, minutesN);
}

/// A reciter's page from its id: what the player bar opens for the surah playing.
class ReciterById extends StatelessWidget {
  final String id;
  final int? moshafId;
  const ReciterById({super.key, required this.id, this.moshafId});

  @override
  Widget build(BuildContext context) => FutureBuilder<List<Reciter>>(
        future: Reciters.all(),
        builder: (context, s) {
          final r = s.data?.where((x) => x.id == id).firstOrNull;
          if (r != null) return ReciterScreen(reciter: r, moshafId: moshafId);
          return Scaffold(
            appBar: AppBar(title: const Text('القارئ')),
            body: Center(
              child: s.connectionState == ConnectionState.done ? Text('تعذّر فتح صفحة القارئ — تحقق من الاتصال', style: mutedStyle) : const CircularProgressIndicator(),
            ),
          );
        },
      );
}

/// «قائمة التشغيل»: everything in the queue, the one playing marked; tap one to go to it.
Future<void> showQueue(BuildContext context) => showModalBottomSheet(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.6,
        maxChildSize: 0.92,
        builder: (_, scroll) => ValueListenableBuilder<int>(
          valueListenable: Player.queueChanged,
          builder: (_, _, _) => ValueListenableBuilder<Track?>(
            valueListenable: Player.current,
            builder: (_, cur, _) {
              final q = Player.queue;
              final at = q.indexWhere((x) => x.id == cur?.id);
              return Column(children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: S.lg),
                  child: Row(children: [
                    const Text('قائمة التشغيل', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18)),
                    const Spacer(),
                    Text(at < 0 ? toAr(q.length) : '${toAr(at + 1)} من ${toAr(q.length)}', style: mutedStyle),
                  ]),
                ),
                const SizedBox(height: S.sm),
                Expanded(
                  child: ListView.builder(
                    controller: scroll,
                    itemCount: q.length,
                    itemBuilder: (_, i) {
                      final x = q[i], on = i == at;
                      return ListTile(
                        leading: on
                            ? Icon(Icons.graphic_eq_rounded, color: C.primary)
                            : Text(toAr(i + 1), style: mutedStyle),
                        title: Text(x.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: on ? FontWeight.w900 : FontWeight.w600, color: on ? C.primary : null)),
                        subtitle: x.subtitle.isEmpty ? null : Text(x.subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: mutedStyle),
                        onTap: on ? null : () => Player.playAt(i),
                      );
                    },
                  ),
                ),
              ]);
            },
          ),
        ),
      ),
    );
