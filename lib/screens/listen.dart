import 'package:just_audio/just_audio.dart';
import 'package:material_ui/material_ui.dart';
import '../data/repo.dart';
import '../routes.dart';
import '../services/player.dart';
import '../services/reciters.dart';
import '../theme.dart';
import '../util/ar.dart';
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
    if (a == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    final list = a.where(_matches).toList();
    final recitations = a.fold<int>(0, (n, r) => n + r.moshaf.length);
    final riwayat = {for (final r in a) for (final m in r.moshaf) riwayaOf(m)}.length;
    return Scaffold(
      appBar: AppBar(title: const Text('استماع القرآن')),
      body: ListView.separated(
        padding: const EdgeInsets.fromLTRB(S.lg, S.sm, S.lg, 100),
        itemCount: list.length + 1,
        separatorBuilder: (_, _) => const SizedBox(height: S.sm),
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
                  fillColor: Colors.white,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(R.md), borderSide: const BorderSide(color: C.border)),
                  enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(R.md), borderSide: const BorderSide(color: C.border)),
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
              const IconCircle(Icons.mic_rounded, size: 40, bg: C.goldSoft),
              const SizedBox(width: S.md),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(r.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                  if (tags.isNotEmpty || r.moshaf.length > 1)
                    Wrap(spacing: 4, children: [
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
  const ReciterScreen({super.key, required this.reciter});
  @override
  State<ReciterScreen> createState() => _ReciterScreenState();
}

class _ReciterScreenState extends State<ReciterScreen> {
  late Moshaf moshaf = widget.reciter.moshaf.first;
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
          Track(id: '${moshaf.id}-$n', title: names.isEmpty ? 'سورة $n' : names[n - 1]['name'], subtitle: widget.reciter.name, url: surahUrl(moshaf.server, n)),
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
              child: AppButton('اجعله القارئ الافتراضي', outline: true, onPressed: () async {
                await Reciters.setChoice(r, moshaf);
                if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('أصبح ${r.name} القارئ الافتراضي')));
              }),
            ),
          ]),
          const SizedBox(height: S.sm),
          Text('${riwayaOf(moshaf)} · ${arCount(surahs.length, _surahN)}', style: mutedStyle),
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
                  decoration: const BoxDecoration(color: C.goldSoft, shape: BoxShape.circle),
                  child: Text(toAr(int.parse(t.id.split('-').last)), style: const TextStyle(color: C.primary, fontWeight: FontWeight.w700, fontSize: 12)),
                ),
                const SizedBox(width: S.md),
                Expanded(child: Text(t.title, style: const TextStyle(fontFamily: F.quran, fontSize: 19, height: 2))),
                Icon(cur?.id == t.id ? Icons.graphic_eq_rounded : Icons.play_circle_rounded, color: C.primary),
              ]),
            ),
            const SizedBox(height: 6),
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
    if (r == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    final list = q.isEmpty ? r : r.where((x) => (x['name'] as String).contains(q)).toList();
    return ValueListenableBuilder<Track?>(
      valueListenable: Player.current,
      builder: (_, cur, _) => AppPage(title: 'الإذاعات', children: [
        const HeroBanner(kicker: 'بث مباشر', title: 'إذاعات القرآن الكريم', subtitle: 'إذاعات على مدار الساعة لكبار القراء', icon: Icons.radio_rounded),
        if (r.isEmpty) const Text('تعذّر تحميل الإذاعات — تحقق من الاتصال', textAlign: TextAlign.center),
        TextField(
          onChanged: (v) => setState(() => q = v.trim()),
          decoration: InputDecoration(hintText: 'ابحث عن إذاعة', prefixIcon: const Icon(Icons.search_rounded), filled: true, fillColor: Colors.white, border: OutlineInputBorder(borderRadius: BorderRadius.circular(R.md))),
        ),
        for (final x in list)
          AppCard(
            padding: const EdgeInsets.symmetric(horizontal: S.md, vertical: S.sm),
            onTap: () => Player.play(Track(id: 'radio-${x['id']}', title: x['name'], subtitle: 'بث مباشر', url: x['url'])),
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

/// Bar at the bottom of every screen while something plays.
class MiniPlayer extends StatelessWidget {
  const MiniPlayer({super.key});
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
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: S.md, vertical: 6),
              child: Row(children: [
                const Icon(Icons.graphic_eq_rounded, color: C.gold),
                const SizedBox(width: S.sm),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                    Text(t.subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: C.onPrimaryMuted, fontSize: 12)),
                  ]),
                ),
                IconButton(tooltip: 'السابق', onPressed: Player.previous, icon: const Icon(Icons.skip_next_rounded, color: Colors.white)),
                StreamBuilder<PlayerState>(
                  stream: Player.audio.playerStateStream,
                  builder: (_, s) {
                    final st = s.data;
                    if (st != null && (st.processingState == ProcessingState.loading || st.processingState == ProcessingState.buffering)) {
                      return const SizedBox(width: 48, height: 24, child: Center(child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))));
                    }
                    return IconButton(onPressed: Player.toggle, icon: Icon(st?.playing == true ? Icons.pause_circle_filled_rounded : Icons.play_circle_fill_rounded, color: Colors.white, size: 34));
                  },
                ),
                IconButton(tooltip: 'التالي', onPressed: Player.next, icon: const Icon(Icons.skip_previous_rounded, color: Colors.white)),
                IconButton(onPressed: Player.stop, icon: const Icon(Icons.close_rounded, color: Colors.white70)),
              ]),
            ),
          ),
        );
      },
    );
  }
}
