import 'dart:math' as math;
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:just_audio/just_audio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';
import '../data/repo.dart';
import '../main.dart' show navKey;
import '../routes.dart';
import '../services/favs.dart';
import '../widgets/download_button.dart';
import 'downloads.dart';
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
        AppButton('التنزيلات (بدون إنترنت)', icon: Icons.download_for_offline_rounded, outline: true, onPressed: () => go(context, const DownloadsScreen())),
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
              const SizedBox(height: S.sm),
              AppButton('التنزيلات للاستماع بدون إنترنت', icon: Icons.download_for_offline_rounded, outline: true, onPressed: () => go(context, const DownloadsScreen())),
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
          if (surahs.isNotEmpty) ...[DownloadAllButton(group: '${moshaf.id}', tracks: _tracks), const SizedBox(height: S.sm)],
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
                DownloadButton(t, size: 22),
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
/// was last closed). v1.58: a floating card with the cover, what repeats and how fast, ±10 seconds
/// around play (its ring fills as it plays) and «أوامر» for the rest. Tapping it opens the full
/// player; swiping it sideways goes to the next or the previous (right is next, as Arabic reads).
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
        // Material: gives the bar's text the app's font (it sits outside every Scaffold).
        return Material(
          color: C.bg,
          child: SafeArea(
            top: false,
            child: Padding(
              // The same side margins as the tab dock (14), so the two line up.
              padding: const EdgeInsets.fromLTRB(14, 4, 14, 10),
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => _nav == null ? null : showNowPlaying(_nav!),
                onHorizontalDragEnd: (d) {
                  final v = d.primaryVelocity ?? 0;
                  if (v.abs() < 250) return;
                  HapticFeedback.selectionClick();
                  v > 0 ? Player.next() : Player.previous();
                },
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(colors: [C.primaryDark, Color.lerp(C.primaryDark, Colors.black, 0.18)!], begin: AlignmentDirectional.centerStart, end: AlignmentDirectional.centerEnd),
                    borderRadius: BorderRadius.circular(R.lg),
                    boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: C.dark ? 0.35 : 0.16), blurRadius: 14, offset: const Offset(0, 4))],
                  ),
                  padding: const EdgeInsetsDirectional.fromSTEB(S.sm, S.sm, 4, S.sm),
                  child: Row(children: [
                    PlayerArt(t, size: 44),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                        Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 14.5)),
                        _StatusLine(t, onBar: true),
                      ]),
                    ),
                    if (!t.live) _BarButton(Icons.replay_10_rounded, '١٠ ثوانٍ للخلف', () => Player.skip(-10)),
                    _PlayRing(live: t.live),
                    if (!t.live) _BarButton(Icons.forward_10_rounded, '١٠ ثوانٍ للأمام', () => Player.skip(10)),
                    _BarButton(Icons.more_vert_rounded, 'أوامر المشغّل', () => _nav == null ? null : showPlayerCommands(_nav!)),
                  ]),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _BarButton extends StatelessWidget {
  final IconData icon;
  final String tip;
  final VoidCallback onTap;
  const _BarButton(this.icon, this.tip, this.onTap);
  // No tooltip: the bar sits under the navigator, outside any Overlay, where a tooltip cannot show
  // (a long press on the old bar's buttons failed there). Screen readers get the name instead.
  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: tip,
        excludeSemantics: true,
        child: IconButton(
          visualDensity: VisualDensity.compact,
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(minWidth: 38, minHeight: 40),
          onPressed: onTap,
          icon: Icon(icon, color: Colors.white, size: 24),
        ),
      );
}

/// Play/pause in a ring that fills as the track plays (a spinning ring while it loads).
class _PlayRing extends StatelessWidget {
  final bool live;
  const _PlayRing({required this.live});

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 48,
        height: 48,
        child: Stack(alignment: Alignment.center, children: [
          if (!live)
            RepaintBoundary(
              child: StreamBuilder<Duration>(
                stream: Player.positionStream,
                initialData: Player.position,
                builder: (_, s) {
                  final d = Player.duration;
                  final v = (d == null || d.inMilliseconds == 0) ? 0.0 : (s.data ?? Duration.zero).inMilliseconds / d.inMilliseconds;
                  return SizedBox(width: 44, height: 44, child: CircularProgressIndicator(value: v.clamp(0.0, 1.0), strokeWidth: 3, color: C.goldOnDark, backgroundColor: Colors.white24));
                },
              ),
            ),
          StreamBuilder<PlayerState>(
            stream: Player.audio.playerStateStream,
            builder: (_, s) {
              final st = s.data;
              final busy = st != null && (st.processingState == ProcessingState.loading || st.processingState == ProcessingState.buffering);
              final playing = st?.playing == true;
              return Stack(alignment: Alignment.center, children: [
                if (busy) const SizedBox(width: 44, height: 44, child: CircularProgressIndicator(strokeWidth: 3, color: Colors.white)),
                Material(
                  color: Colors.white,
                  shape: const CircleBorder(),
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: Player.toggle,
                    child: SizedBox(
                      width: 34,
                      height: 34,
                      child: Icon(playing ? Icons.pause_rounded : Icons.play_arrow_rounded, color: C.primaryDark, size: 24, semanticLabel: playing ? 'إيقاف مؤقت' : 'تشغيل'),
                    ),
                  ),
                ),
              ]);
            },
          ),
        ]),
      );
}

/// The cover of what plays (a podcast's), or the app's olive square with a sound mark; small bars
/// move on it while it plays.
class PlayerArt extends StatelessWidget {
  final Track t;
  final double size;
  const PlayerArt(this.t, {super.key, required this.size});

  @override
  Widget build(BuildContext context) {
    final mark = DecoratedBox(
      decoration: BoxDecoration(gradient: LinearGradient(colors: G.primary, begin: Alignment.topCenter, end: Alignment.bottomCenter)),
      child: Center(child: Icon(t.live ? Icons.radio_rounded : Icons.graphic_eq_rounded, color: Colors.white, size: size * 0.48)),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(size * 0.24),
      child: SizedBox(
        width: size,
        height: size,
        child: Stack(fit: StackFit.expand, children: [
          t.art == null
              ? mark
              : Image.network(t.art!, fit: BoxFit.cover, cacheWidth: (size * 3).round(), errorBuilder: (_, _, _) => mark),
          if (size < 80)
            StreamBuilder<bool>(
              stream: Player.audio.playingStream,
              builder: (_, s) => s.data == true && t.art != null ? const ColoredBox(color: Color(0x66000000), child: RepaintBoundary(child: _Bars())) : const SizedBox.shrink(),
            ),
        ]),
      ),
    );
  }
}

/// Three bars rising and falling on a cover while it plays (one controller, paint only).
class _Bars extends StatefulWidget {
  const _Bars();
  @override
  State<_Bars> createState() => _BarsState();
}

class _BarsState extends State<_Bars> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat();
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CustomPaint(painter: _BarsPainter(_c));
}

class _BarsPainter extends CustomPainter {
  final Animation<double> a;
  _BarsPainter(this.a) : super(repaint: a);
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..color = Colors.white;
    final w = size.width * 0.1, gap = size.width * 0.08, base = size.height * 0.72;
    final x0 = (size.width - 3 * w - 2 * gap) / 2;
    for (var i = 0; i < 3; i++) {
      final h = size.height * (0.18 + 0.3 * (0.5 + 0.5 * math.sin((a.value + i * 0.3) * 2 * math.pi)));
      canvas.drawRRect(RRect.fromLTRBR(x0 + i * (w + gap), base - h, x0 + i * (w + gap) + w, base, Radius.circular(w / 2)), p);
    }
  }

  @override
  bool shouldRepaint(_BarsPainter old) => false;
}

/// Under the title: the sleep timer when one runs, else who it is, then what repeats («تكرار ٢ من ٥»)
/// and how fast, so the bar says how it will go on.
class _StatusLine extends StatelessWidget {
  final Track t;
  final bool onBar;
  const _StatusLine(this.t, {this.onBar = false});

  @override
  Widget build(BuildContext context) {
    final muted = onBar ? C.onPrimaryMuted : C.muted;
    final accent = onBar ? C.goldOnDark : C.primary;
    return ListenableBuilder(
      listenable: Listenable.merge([Player.sleepAt, Player.repeat, Player.repeatTimes, Player.playNo]),
      builder: (_, _) {
        final at = Player.sleepAt.value;
        if (at != null) {
          return StreamBuilder(
            stream: Stream.periodic(const Duration(seconds: 10)),
            builder: (_, _) => Text('يتوقف بعد ${_minsLeft(at)}', maxLines: 1, style: TextStyle(color: onBar ? C.goldLight : C.gold, fontSize: 12, fontWeight: FontWeight.w700)),
          );
        }
        return StreamBuilder<double>(
          stream: Player.audio.speedStream,
          builder: (_, s) {
            final speed = s.data ?? 1;
            final r = Player.repeat.value, n = Player.repeatTimes.value;
            final marks = [
              if (!t.live && r != 'off') ...[
                Icon(r == 'one' ? Icons.repeat_one_rounded : Icons.repeat_rounded, size: 14, color: accent),
                if (r == 'one' && n != null) Text(' ${toAr(Player.playNo.value)} من ${toAr(n)}', style: TextStyle(color: accent, fontSize: 11.5, fontWeight: FontWeight.w800)),
              ],
              if (!t.live && (speed - 1).abs() > 0.01) ...[
                if (r != 'off') const SizedBox(width: 6),
                Text(speedLabel(speed), style: TextStyle(color: accent, fontSize: 11.5, fontWeight: FontWeight.w800)),
              ],
            ];
            // The name gives way first; the marks shrink rather than overflow on a narrow phone.
            return Row(mainAxisAlignment: onBar ? MainAxisAlignment.start : MainAxisAlignment.center, children: [
              if (t.subtitle.isNotEmpty) Flexible(flex: 3, child: Text(t.subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: muted, fontSize: 12))),
              if (marks.isNotEmpty) ...[
                const SizedBox(width: 6),
                Flexible(
                  flex: 2,
                  child: FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerStart, child: Row(mainAxisSize: MainAxisSize.min, children: marks)),
                ),
              ],
            ]);
          },
        );
      },
    );
  }
}

String speedLabel(double v) => '×${toAr(v == v.roundToDouble() ? v.toInt().toString() : v.toString())}';

String _timesAr(int n) => n == 2 ? 'مرتين' : '${toAr(n)} ${n <= 10 ? 'مرات' : 'مرة'}';

/// «أوامر المشغّل»: every command for what plays in one sheet (the bar keeps only ±10 and play).
Future<void> showPlayerCommands(BuildContext context) => showModalBottomSheet(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: ValueListenableBuilder<Track?>(
          valueListenable: Player.current,
          builder: (_, t, _) {
            if (t == null) return const SizedBox(height: 80);
            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(S.lg, 0, S.lg, S.lg),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  PlayerArt(t, size: 52),
                  const SizedBox(width: S.md),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
                      _StatusLine(t),
                    ]),
                  ),
                ]),
                const SizedBox(height: S.md),
                ListenableBuilder(
                  listenable: Listenable.merge([Player.repeat, Player.repeatTimes, Player.sleepAt, Player.queueChanged]),
                  builder: (_, _) => StreamBuilder<double>(
                    stream: Player.audio.speedStream,
                    builder: (_, s) {
                      final speed = s.data ?? 1;
                      final r = Player.repeat.value;
                      return GridView.count(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        crossAxisCount: 4,
                        mainAxisSpacing: S.sm,
                        crossAxisSpacing: S.sm,
                        childAspectRatio: 1.0,
                        children: [
                          _Cmd(Icons.skip_next_rounded, 'السابق', Player.previous),
                          _Cmd(Icons.skip_previous_rounded, 'التالي', Player.hasNext ? Player.next : null),
                          if (!t.live) ...[
                            _Cmd(Icons.replay_10_rounded, '١٠ للخلف', () => Player.skip(-10)),
                            _Cmd(Icons.forward_10_rounded, '١٠ للأمام', () => Player.skip(10)),
                            _Cmd(
                              r == 'one' ? Icons.repeat_one_rounded : Icons.repeat_rounded,
                              switch (r) { 'one' => 'تكرار هذا', 'all' => 'تكرار الكل', _ => 'بلا تكرار' },
                              Player.cycleRepeat,
                              on: r != 'off',
                            ),
                            _Cmd(Icons.speed_rounded, speedLabel(speed), () {
                              const steps = [0.75, 1.0, 1.25, 1.5, 2.0];
                              final i = steps.indexWhere((x) => (x - speed).abs() < 0.01);
                              Player.setSpeed(steps[(i + 1) % steps.length]);
                            }, on: (speed - 1).abs() > 0.01),
                            _Cmd(Icons.tune_rounded, 'ملف الصوت', () => showAudioProfile(ctx), on: Player.hasProfile.value),
                          ],
                          _Cmd(Icons.bedtime_rounded, Player.sleepAt.value == null ? 'مؤقت النوم' : 'بعد ${_minsLeft(Player.sleepAt.value!)}', () => showSleepTimer(ctx), on: Player.sleepAt.value != null),
                          if (Player.queue.length > 1) _Cmd(Icons.queue_music_rounded, 'القائمة', () => showQueue(ctx)),
                          _Cmd(Icons.open_in_full_rounded, 'المشغّل', () {
                            Navigator.pop(ctx);
                            showNowPlaying(context);
                          }),
                          if (t.route != null)
                            _Cmd(Icons.open_in_new_rounded, _routeLabel(t.route!), () {
                              Navigator.pop(ctx);
                              pendingRoute.value = t.route;
                            }),
                          _Cmd(Icons.ios_share_rounded, 'مشاركة', () => SharePlus.instance.share(ShareParams(text: '🎧 ${t.title}${t.subtitle.isEmpty ? '' : ' — ${t.subtitle}'}\nأستمع إليه الآن في تطبيق «غَرْس» · $appLink'))),
                          _Cmd(Icons.close_rounded, 'إغلاق', () {
                            Navigator.pop(ctx);
                            Player.stop();
                          }),
                        ],
                      );
                    },
                  ),
                ),
              ]),
            );
          },
        ),
      ),
    );

/// One command of «أوامر المشغّل»: an icon in a soft square and its name on one line.
class _Cmd extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool on;
  const _Cmd(this.icon, this.label, this.onTap, {this.on = false});

  @override
  Widget build(BuildContext context) {
    final off = onTap == null;
    return Material(
      color: on ? C.primary.withValues(alpha: C.dark ? 0.28 : 0.13) : C.card,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(R.md), side: BorderSide(color: on ? C.primary.withValues(alpha: 0.5) : C.border)),
      child: InkWell(
        borderRadius: BorderRadius.circular(R.md),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: S.sm),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(icon, color: off ? C.muted.withValues(alpha: 0.45) : (on ? C.primary : C.text), size: 26),
            const SizedBox(height: 6),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(label, maxLines: 1, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: off ? C.muted.withValues(alpha: 0.6) : (on ? C.primary : C.text))),
            ),
          ]),
        ),
      ),
    );
  }
}

/// «ملف هذا الصوت»: how this recording repeats (and how many times) and how fast, remembered for
/// it when «تذكّرها لهذا الصوت» is on (else the choice is for everything).
Future<void> showAudioProfile(BuildContext context) => showModalBottomSheet(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: ValueListenableBuilder<Track?>(
          valueListenable: Player.current,
          builder: (_, t, _) {
            if (t == null) return const SizedBox(height: 80);
            return ListenableBuilder(
              listenable: Listenable.merge([Player.repeat, Player.repeatTimes, Player.hasProfile]),
              builder: (_, _) => StreamBuilder<double>(
                stream: Player.audio.speedStream,
                builder: (_, s) {
                  final speed = s.data ?? 1;
                  final r = Player.repeat.value, n = Player.repeatTimes.value, mine = Player.hasProfile.value;
                  return SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(S.lg, 0, S.lg, S.lg),
                    child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Row(children: [
                        PlayerArt(t, size: 52),
                        const SizedBox(width: S.md),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            const Text('ملف هذا الصوت', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18)),
                            Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: mutedStyle),
                          ]),
                        ),
                      ]),
                      const SizedBox(height: S.sm),
                      Material(
                        color: mine ? C.primary.withValues(alpha: C.dark ? 0.22 : 0.09) : C.card,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(R.md), side: BorderSide(color: C.border)),
                        child: SwitchListTile(
                          value: mine,
                          onChanged: Player.rememberForThis,
                          title: const Text('تذكّرها لهذا الصوت', style: TextStyle(fontWeight: FontWeight.w800)),
                          subtitle: Text(mine ? 'كلما شغّلته عاد بالتكرار والسرعة نفسيهما' : 'ما تختاره هنا يُحفظ لهذا الصوت وحده', style: mutedStyle),
                        ),
                      ),
                      const SizedBox(height: S.md),
                      const _SheetLabel('التكرار'),
                      Wrap(spacing: 8, runSpacing: 8, children: [
                        for (final (v, l, i) in const [('off', 'بلا تكرار', Icons.arrow_forward_rounded), ('one', 'كرّر هذا', Icons.repeat_one_rounded), ('all', 'كرّر القائمة', Icons.repeat_rounded)])
                          ChoiceChip(showCheckmark: false, avatar: Icon(i, size: 18), label: Text(l), selected: r == v, onSelected: (_) => Player.setRepeat(v, times: v == 'one' ? n : null, forThis: true)),
                      ]),
                      if (r == 'one') ...[
                        const SizedBox(height: S.md),
                        const _SheetLabel('عدد المرات'),
                        Wrap(spacing: 8, runSpacing: 8, children: [
                          ChoiceChip(label: const Text('حتى أوقفه'), selected: n == null, onSelected: (_) => Player.setRepeat('one', forThis: true)),
                          for (final x in const [2, 3, 5, 7, 10, 20])
                            ChoiceChip(label: Text(_timesAr(x)), selected: n == x, onSelected: (_) => Player.setRepeat('one', times: x, forThis: true)),
                        ]),
                      ],
                      const SizedBox(height: S.md),
                      const _SheetLabel('السرعة'),
                      Wrap(spacing: 8, runSpacing: 8, children: [
                        for (final v in const [0.75, 1.0, 1.25, 1.5, 2.0])
                          ChoiceChip(label: Text(speedLabel(v)), selected: (speed - v).abs() < 0.01, onSelected: (_) => Player.setSpeed(v, forThis: true)),
                      ]),
                      const SizedBox(height: S.md),
                      Container(
                        padding: const EdgeInsets.all(S.md),
                        decoration: BoxDecoration(color: C.primarySoft, borderRadius: BorderRadius.circular(R.md)),
                        child: Row(children: [
                          Icon(Icons.info_outline_rounded, color: C.primary, size: 20),
                          const SizedBox(width: S.sm),
                          Expanded(child: Text(_profileSummary(t, r, n, speed), style: TextStyle(color: C.primary, fontWeight: FontWeight.w600, height: 1.5))),
                        ]),
                      ),
                    ]),
                  );
                },
              ),
            );
          },
        ),
      ),
    );

String _profileSummary(Track t, String r, int? n, double speed) {
  final then = Player.hasNext ? 'ثم يكمل ما بعده' : 'ثم يتوقف';
  final what = switch (r) {
    'one' => n == null ? 'يتكرر «${t.title}» حتى توقفه' : 'يُسمَع «${t.title}» ${_timesAr(n)} $then',
    'all' => 'تتكرر القائمة كلها، فإذا انتهى آخرها عاد أولها',
    _ => 'يُسمَع «${t.title}» مرة $then',
  };
  return (speed - 1).abs() > 0.01 ? '$what، بسرعة ${speedLabel(speed)}' : what;
}

class _SheetLabel extends StatelessWidget {
  final String text;
  const _SheetLabel(this.text);
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: S.sm),
        child: Text(text, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
      );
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

/// The full player's bar: where in the track, and moving there. While a finger drags it only the
/// numbers follow; the player moves once it lets go (until v1.57 every step of the drag was a seek).
/// It works before the track has loaded too: the one put back when the app opened shows its place.
/// Where in the track it is, and moving there (the full player, «النونية»).
class PlayerSeekBar extends StatefulWidget {
  /// On a dark card: a light track and light times.
  final bool onDark;
  const PlayerSeekBar({super.key, this.onDark = false});
  @override
  State<PlayerSeekBar> createState() => _SeekBarState();
}

class _SeekBarState extends State<PlayerSeekBar> {
  double? _drag;

  @override
  Widget build(BuildContext context) => StreamBuilder<Duration>(
        stream: Player.positionStream,
        initialData: Player.position,
        builder: (_, s) {
          final d = Player.duration ?? Duration.zero;
          final max = d.inMilliseconds.toDouble();
          final p = _drag != null ? Duration(milliseconds: _drag!.round()) : (s.data ?? Duration.zero);
          final times = widget.onDark ? const TextStyle(color: Colors.white70, fontSize: 12) : mutedStyle;
          final slider = Slider(
              value: max <= 0 ? 0 : p.inMilliseconds.clamp(0, max.toInt()).toDouble(),
              max: max <= 0 ? 1 : max,
              onChanged: max <= 0 ? null : (v) => setState(() => _drag = v),
              onChangeEnd: max <= 0
                  ? null
                  : (v) async {
                      await Player.seek(Duration(milliseconds: v.round()));
                      if (mounted) setState(() => _drag = null);
                    },
          );
          return Column(children: [
            if (widget.onDark)
              SliderTheme(
                data: SliderTheme.of(context).copyWith(
                  activeTrackColor: C.goldOnDark,
                  inactiveTrackColor: Colors.white24,
                  thumbColor: Colors.white,
                  overlayColor: Colors.white24,
                  trackHeight: 4,
                ),
                child: slider,
              )
            else
              slider,
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: S.md),
              child: Row(children: [
                Text(_clock(p), style: times),
                const Spacer(),
                Text(max <= 0 ? '--:--' : _clock(d), style: times),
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
                Center(child: PlayerArt(t, size: 112)),
                const SizedBox(height: S.md),
                Text(t.title, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 19)),
                const SizedBox(height: 2),
                _StatusLine(t),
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
                    ValueListenableBuilder<bool>(
                      valueListenable: Player.hasProfile,
                      builder: (_, mine, _) => IconButton(
                        tooltip: 'ملف هذا الصوت',
                        onPressed: () => showAudioProfile(ctx),
                        icon: Icon(Icons.tune_rounded, color: mine ? C.primary : C.muted),
                      ),
                    ),
                  ],
                  if (Player.queue.length > 1)
                    IconButton(tooltip: 'قائمة التشغيل', onPressed: () => showQueue(ctx), icon: Icon(Icons.queue_music_rounded, color: C.muted)),
                ]),
                if (!t.live) const PlayerSeekBar(),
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
