import 'package:material_ui/material_ui.dart';
import '../routes.dart';
import '../services/api.dart';
import '../services/favs.dart';
import '../services/player.dart';
import '../services/store.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../util/search_match.dart';
import '../widgets/download_button.dart';
import '../widgets/fav_button.dart';
import '../widgets/ui.dart';
import 'watch.dart';

const _episodesN = Noun('حلقة واحدة', 'حلقتان', 'حلقات', 'حلقة');
const _months = ['يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو', 'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر'];

String formatDate(String? iso) {
  if (iso == null) return '';
  final d = DateTime.tryParse(iso)?.toLocal();
  if (d == null) return '';
  final days = DateTime.now().difference(d).inDays;
  if (days <= 0) return 'اليوم';
  if (days == 1) return 'أمس';
  if (days < 7) return 'قبل ${arCount(days, daysN)}';
  return '${toAr(d.day)} ${_months[d.month - 1]} ${toAr(d.year)}';
}

String formatDuration(num? sec) {
  if (sec == null || sec == 0) return '';
  final h = sec ~/ 3600, m = ((sec % 3600) / 60).round();
  return h > 0 ? '${toAr(h)} س ${toAr(m)} د' : '${toAr(m)} د';
}

/// Look of each podcast section (same sections as the server): icon and gradient, in display order.
const podcastSections = <String, (IconData, List<Color>)>{
  'دروس ومواعظ': (Icons.mic_rounded, G.olive),
  'القرآن والتجويد': (Icons.menu_book_rounded, G.oliveDeep),
  'التفسير والخواطر': (Icons.chrome_reader_mode_rounded, G.sky),
  'السيرة وقصص الأنبياء': (Icons.nightlight_round, G.night),
  'العقيدة والأذكار': (Icons.auto_awesome_rounded, G.gold),
  'الحديث والفقه': (Icons.local_library_rounded, G.sky),
  'رمضان والحج': (Icons.star_rounded, G.gold),
  'بودكاست عربي مميز': (Icons.coffee_rounded, G.rose),
  'للأطفال والأسرة': (Icons.child_care_rounded, G.rose),
  'بالإنجليزية': (Icons.language_rounded, G.night),
};
(IconData, List<Color>) sectionLook(String name) => podcastSections[name] ?? (Icons.podcasts_rounded, G.dusk);

/// Podcasts grouped by section, sections in the order above (unknown ones last).
List<(String, List)> groupPodcasts(List ps) {
  final m = <String, List>{};
  for (final p in ps) {
    m.putIfAbsent(p['category'] as String, () => []).add(p);
  }
  final order = podcastSections.keys.toList();
  int rank(String c) => order.contains(c) ? order.indexOf(c) : order.length;
  final keys = m.keys.toList()..sort((a, b) => rank(a).compareTo(rank(b)));
  return [for (final k in keys) (k, m[k]!)];
}

/// Square cover with a soft placeholder and a «فيديو» badge for YouTube channels.
class PodcastCover extends StatelessWidget {
  final Map p;
  final double size;
  final bool followed;
  const PodcastCover(this.p, {super.key, this.size = 120, this.followed = false});

  @override
  Widget build(BuildContext context) {
    final look = sectionLook(p['category'] ?? '');
    final ph = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(gradient: LinearGradient(colors: look.$2, begin: Alignment.topRight, end: Alignment.bottomLeft)),
      child: Icon(look.$1, color: Colors.white.withValues(alpha: 0.7), size: size * 0.4),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: Stack(children: [
        p['image'] != null ? Image.network(p['image'], width: size, height: size, fit: BoxFit.cover, cacheWidth: (size * 3).round(), errorBuilder: (_, _, _) => ph) : ph,
        if (p['video'] == 1 || p['video'] == true)
          PositionedDirectional(
            top: 6,
            start: 6,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
              decoration: BoxDecoration(color: C.roseFill, borderRadius: BorderRadius.circular(8)),
              child: const Row(mainAxisSize: MainAxisSize.min, children: [Icon(Icons.smart_display_rounded, color: Colors.white, size: 12), SizedBox(width: 3), Text('فيديو', style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w700))]),
            ),
          ),
        if (followed)
          PositionedDirectional(
            top: 6,
            end: 6,
            child: Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(color: C.goldFill, shape: BoxShape.circle),
              child: const Icon(Icons.notifications_active_rounded, color: Colors.white, size: 12),
            ),
          ),
      ]),
    );
  }
}

Future<List<int>> getFollows() async => [for (final x in await Store.get<List>('podcastFollows', [])) (x as num).toInt()];

/// Drops a followed podcast the server no longer has (it answers 404), without any message.
Future<void> unfollowGone(int id) async {
  final f = await getFollows();
  if (f.remove(id)) await Store.set('podcastFollows', f);
}

/// Followed podcasts missing from the catalog are checked one by one; those the server no longer
/// has are dropped quietly (a network failure keeps them).
Future<List<int>> pruneFollows(List catalog) async {
  final have = {for (final p in catalog) (p['id'] as num).toInt()};
  for (final id in [for (final id in await getFollows()) if (!have.contains(id)) id]) {
    try {
      await Api.podcast(id);
    } on ApiError catch (e) {
      if (e.status == 404) await unfollowGone(id);
    } catch (_) {}
  }
  return getFollows();
}

/// An episode as a «مفضلاتي» item: a video by its YouTube id, a sound by its own id.
SavedMedia episodeFav(Map e) => (e['videoId'] as String?)?.isNotEmpty == true
    ? SavedMedia.video(e['videoId'], '${e['title'] ?? ''}', '${e['podcastTitle'] ?? ''}')
    : SavedMedia(kind: 'audio', id: 'ep-${e['id']}', title: '${e['title'] ?? ''}', subtitle: '${e['podcastTitle'] ?? ''}', url: e['audioUrl'], route: e['podcastId'] == null ? '/podcasts' : '/podcast?id=${e['podcastId']}', image: e['image']);

void playEpisode(BuildContext context, Map e) {
  if ((e['videoId'] as String?)?.isNotEmpty == true) {
    go(context, WatchScreen(videoId: e['videoId'], title: e['title'], channel: e['podcastTitle'] ?? ''));
  } else {
    Player.play(episodeTrack(e));
  }
}

/// An audio episode as the player's track (and a download's).
Track episodeTrack(Map e) => Track(
  id: 'ep-${e['id']}',
  title: '${e['title'] ?? ''}',
  subtitle: '${e['podcastTitle'] ?? ''}',
  url: '${e['audioUrl']}',
  route: e['podcastId'] == null ? '/podcasts' : '/podcast?id=${e['podcastId']}',
  art: lockArt(e['image']),
);

/// A cover the lock screen can load (the iPhone refuses plain http), or null for the app's mark.
String? lockArt(Object? u) => u is String && u.startsWith('http') ? u.replaceFirst(RegExp(r'^http:'), 'https:') : null;

/// One episode row: thumbnail, title, podcast, date, and a play / watch icon.
class EpisodeRow extends StatelessWidget {
  final Map e;
  final bool isNew;
  final VoidCallback? onPodcast;
  const EpisodeRow({super.key, required this.e, this.isNew = false, this.onPodcast});

  @override
  Widget build(BuildContext context) {
    final video = (e['videoId'] as String?)?.isNotEmpty == true;
    return AppCard(
      padding: const EdgeInsets.all(S.sm),
      onTap: () => playEpisode(context, e),
      child: Row(children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: e['image'] != null
              ? Image.network(e['image'], width: 64, height: 64, fit: BoxFit.cover, cacheWidth: 192, errorBuilder: (_, _, _) => _ph())
              : _ph(),
        ),
        const SizedBox(width: S.md),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(e['title'] ?? '', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5, height: 1.5)),
            if (e['podcastTitle'] != null)
              GestureDetector(
                onTap: onPodcast,
                child: Padding(padding: const EdgeInsets.symmetric(vertical: 2), child: Text(e['podcastTitle'], maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: C.primary, fontSize: 12.5))),
              ),
            Row(children: [
              if (isNew)
                Container(
                  margin: const EdgeInsetsDirectional.only(end: 6),
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  decoration: BoxDecoration(color: C.goldFill, borderRadius: BorderRadius.circular(99)),
                  child: const Text('جديد', style: TextStyle(color: Colors.white, fontSize: 11)),
                ),
              if (video)
                Container(
                  margin: const EdgeInsetsDirectional.only(end: 6),
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  decoration: BoxDecoration(color: C.roseSoft, borderRadius: BorderRadius.circular(99)),
                  child: Text('فيديو', style: TextStyle(color: C.rose, fontSize: 11)),
                ),
              Text([formatDate(e['publishedAt']), formatDuration(e['duration'])].where((x) => x.isNotEmpty).join('، '), style: mutedStyle.copyWith(fontSize: 11.5)),
            ]),
          ]),
        ),
        FavButton(episodeFav(e), size: 22),
        if (!video && e['audioUrl'] != null) DownloadButton(episodeTrack(e), size: 22),
        Icon(video ? Icons.smart_display_rounded : Icons.play_circle_rounded, color: video ? C.rose : C.primary, size: 34),
      ]),
    );
  }

  Widget _ph() => Container(width: 64, height: 64, color: C.primarySoft, child: Icon(Icons.podcasts_rounded, color: C.primary));
}

/// All podcasts of one section: search, sort and audio/video filters over a lazily built grid of
/// covers (the Quran section alone has hundreds, full mushafs included).
class PodcastCategoryScreen extends StatefulWidget {
  final String category;
  final List podcasts;
  const PodcastCategoryScreen({super.key, required this.category, required this.podcasts});
  @override
  State<PodcastCategoryScreen> createState() => _PodcastCategoryScreenState();
}

class _PodcastCategoryScreenState extends State<PodcastCategoryScreen> {
  String sort = 'latest';
  String kind = 'all';
  String q = '';
  List<int> follows = [];
  late final keys = {for (final p in widget.podcasts) p['id']: searchKey('${p['title'] ?? ''} ${p['author'] ?? ''}')};

  @override
  void initState() {
    super.initState();
    getFollows().then((f) => mounted ? setState(() => follows = f) : null);
  }

  @override
  Widget build(BuildContext context) {
    final look = sectionLook(widget.category);
    final hasVideo = widget.podcasts.any((p) => p['video'] == 1 || p['video'] == true);
    final words = searchWords(q);
    final list = widget.podcasts.where((p) {
      final v = p['video'] == 1 || p['video'] == true;
      return (kind == 'all' || (kind == 'video') == v) && (words.isEmpty || words.every((keys[p['id']] ?? '').contains));
    }).toList()
      ..sort((a, b) => switch (sort) {
            'episodes' => ((b['episodeCount'] ?? 0) as num).compareTo((a['episodeCount'] ?? 0) as num),
            'name' => ((a['title'] ?? '') as String).compareTo((b['title'] ?? '') as String),
            _ => ((b['latestAt'] ?? '') as String).compareTo((a['latestAt'] ?? '') as String),
          });
    final wide = MediaQuery.sizeOf(context).width > 600;
    return Scaffold(
      appBar: AppBar(title: Text(widget.category)),
      body: CustomScrollView(slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(S.lg, S.sm, S.lg, 0),
          sliver: SliverList.list(children: [
            HeroBanner(
              kicker: 'قسم من البودكاست',
              title: widget.category,
              icon: look.$1,
              colors: look.$2,
              stats: [(widget.podcasts.length, 'بودكاست وقناة')],
            ),
            const SizedBox(height: S.md),
            TextField(
              onChanged: (v) => setState(() => q = v),
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: widget.category == 'القرآن والتجويد' ? 'ابحث باسم القارئ أو الرواية أو السلسلة…' : 'ابحث في هذا القسم…',
                prefixIcon: const Icon(Icons.search_rounded),
                filled: true,
                fillColor: C.card,
                contentPadding: const EdgeInsets.symmetric(vertical: 6),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(R.md)),
              ),
            ),
            const SizedBox(height: S.sm),
            ChipBar<String>(items: const [('latest', 'الأحدث نشاطًا'), ('episodes', 'الأكثر حلقات'), ('name', 'أبجديًا')], value: sort, onChanged: (v) => setState(() => sort = v)),
            if (hasVideo) ...[
              const SizedBox(height: S.sm),
              ChipBar<String>(items: const [('all', 'الكل'), ('audio', 'صوتي'), ('video', 'فيديو')], value: kind, onChanged: (v) => setState(() => kind = v)),
            ],
            const SizedBox(height: S.sm),
            Text(list.isEmpty ? 'لا نتائج — جرّب كلمة أخرى، أو البحث في كل البودكاست من الأعلى' : (list.length == widget.podcasts.length ? '' : '${toAr(list.length)} من ${toAr(widget.podcasts.length)}'), style: mutedStyle),
            const SizedBox(height: S.sm),
          ]),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(S.lg, 0, S.lg, 100),
          sliver: SliverLayoutBuilder(builder: (_, cs) {
            final cols = wide ? 4 : 2;
            final w = (cs.crossAxisExtent - S.md * (cols - 1)) / cols;
            // Room for a two-line title and the episode count at the phone's text size.
            final ts = MediaQuery.textScalerOf(context);
            return SliverGrid.builder(
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: cols, mainAxisSpacing: S.md, crossAxisSpacing: S.md, mainAxisExtent: w + 24 + ts.scale(13.5) * 1.5 * 2 + ts.scale(11.5) * 1.5),
              itemCount: list.length,
              itemBuilder: (_, i) {
                final p = list[i];
                return GestureDetector(
                  onTap: () async {
                    await go(context, PodcastScreen(id: p['id']));
                    final f = await getFollows();
                    if (mounted) setState(() => follows = f);
                  },
                  child: Container(
                    padding: const EdgeInsets.all(S.sm),
                    decoration: BoxDecoration(color: C.card, borderRadius: BorderRadius.circular(R.md), boxShadow: cardShadow),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      PodcastCover(p, size: w - S.sm * 2, followed: follows.contains(p['id'])),
                      const SizedBox(height: 6),
                      Expanded(child: Text(p['title'] ?? '', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, height: 1.5))),
                      Text(arCount(((p['episodeCount'] ?? 0) as num).toInt(), _episodesN), style: mutedStyle.copyWith(fontSize: 11.5)),
                    ]),
                  ),
                );
              },
            );
          }),
        ),
      ]),
    );
  }
}

/// Podcasts & YouTube channels from the server: sections, latest episodes, following.
class PodcastsScreen extends StatefulWidget {
  const PodcastsScreen({super.key});
  @override
  State<PodcastsScreen> createState() => _PodcastsScreenState();
}

class _PodcastsScreenState extends State<PodcastsScreen> {
  String tab = 'all';
  List? podcasts, latest;
  List<int> follows = [];
  String? lastSeen;
  Object? error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final p = await Api.podcasts();
      final l = await Api.latestEpisodes(limit: 40);
      final f = await getFollows();
      final seen = await Store.get<String?>('podcastLastSeen', null);
      if (mounted) setState(() => (podcasts = p, latest = l, follows = f, lastSeen = seen, error = null));
      Store.set('podcastLastSeen', DateTime.now().toUtc().toIso8601String());
      pruneFollows(p).then((f2) => mounted && f2.length != f.length ? setState(() => follows = f2) : null);
    } catch (e) {
      if (mounted) setState(() => error = e);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (error != null && podcasts == null) {
      return AppPage(title: 'البودكاست', children: [Text(apiErrorMessage(error!), textAlign: TextAlign.center), AppButton('إعادة المحاولة', onPressed: _load)]);
    }
    final ps = podcasts;
    if (ps == null) return const LoadingPage();
    final groups = groupPodcasts(ps);
    final followed = ps.where((p) => follows.contains(p['id'])).toList();
    return Scaffold(
      appBar: AppBar(title: const Text('البودكاست'), actions: [IconButton(onPressed: () => go(context, const PodcastSearchScreen()), icon: const Icon(Icons.search_rounded))]),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(padding: const EdgeInsets.fromLTRB(S.lg, S.sm, S.lg, 100), children: [
          HeroBanner(
            kicker: 'صوت وفيديو',
            title: 'البودكاست',
            subtitle: 'دروس ومواعظ — الحلقات الجديدة أولًا بأول',
            icon: Icons.podcasts_rounded,
            stats: [(ps.length, 'بودكاست')],
            child: GestureDetector(
              onTap: () => go(context, const PodcastSearchScreen()),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: S.md, vertical: 12),
                decoration: BoxDecoration(color: C.card, borderRadius: BorderRadius.circular(99)),
                child: Row(children: [Icon(Icons.search_rounded, color: C.primary), SizedBox(width: 8), Text('ابحث: فنجان، الدحيح، الشعراوي…', style: mutedStyle)]),
              ),
            ),
          ),
          const SizedBox(height: S.md),
          ChipBar<String>(items: const [('all', 'الأقسام'), ('latest', 'أحدث الحلقات'), ('following', 'متابعاتي')], value: tab, onChanged: (v) => setState(() => tab = v)),
          const SizedBox(height: S.md),
          if (tab == 'latest')
            for (final e in latest ?? []) ...[
              EpisodeRow(
                e: e,
                isNew: lastSeen != null && (e['publishedAt'] ?? '').compareTo(lastSeen!) > 0,
                onPodcast: () => go(context, PodcastScreen(id: e['podcastId'])),
              ),
              const SizedBox(height: S.md),
            ],
          if (tab == 'all') ...[
            // Quick jump: one gradient tile per section.
            GridView(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              // Height follows the text size, so two lines of text never get clipped.
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisSpacing: S.sm,
                crossAxisSpacing: S.sm,
                mainAxisExtent: 22 + MediaQuery.textScalerOf(context).scale(25) * 1.45,
              ),
              children: [for (final (c, items) in groups) _sectionTile(c, items.length)],
            ),
            for (final (c, items) in groups) _shelf(c, items),
          ],
          if (tab == 'following') ...[
            if (followed.isEmpty) ...[
              Text('لم تتابع أي بودكاست بعد — افتح أي بودكاست واضغط «متابعة» لتصلك حلقاته الجديدة.', textAlign: TextAlign.center, style: mutedStyle),
              const SizedBox(height: S.md),
              AppButton('تصفح كل البودكاست', onPressed: () => setState(() => tab = 'all')),
            ],
            for (final p in followed) ...[_podcastCard(p), const SizedBox(height: S.sm)],
          ],
        ]),
      ),
    );
  }

  Future<void> _openSection(String c) async {
    await go(context, PodcastCategoryScreen(category: c, podcasts: podcasts!.where((p) => p['category'] == c).toList()));
    final f = await getFollows();
    if (mounted) setState(() => follows = f);
  }

  Widget _sectionTile(String c, int count) {
    final look = sectionLook(c);
    return Material(
      borderRadius: BorderRadius.circular(R.md),
      clipBehavior: Clip.antiAlias,
      child: Ink(
        decoration: BoxDecoration(gradient: LinearGradient(colors: look.$2, begin: Alignment.topRight, end: Alignment.bottomLeft)),
        child: InkWell(
          onTap: () => _openSection(c),
          child: Stack(children: [
            PositionedDirectional(end: -8, bottom: -10, child: Icon(look.$1, size: 54, color: Colors.white.withValues(alpha: 0.14))),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: S.md, vertical: 6),
              child: Row(children: [
                Icon(look.$1, color: Colors.white, size: 20),
                const SizedBox(width: S.sm),
                Expanded(
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(c, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13.5)),
                    Text('${toAr(count)} بودكاست', style: const TextStyle(color: C.onPrimaryMuted, fontSize: 11.5)),
                  ]),
                ),
              ]),
            ),
          ]),
        ),
      ),
    );
  }

  /// One section: heading with «عرض الكل» and a horizontal row of covers.
  Widget _shelf(String c, List items) {
    final look = sectionLook(c);
    final sorted = [...items]..sort((a, b) => ((b['latestAt'] ?? '') as String).compareTo((a['latestAt'] ?? '') as String));
    return Padding(
      padding: const EdgeInsets.only(top: S.lg),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(gradient: LinearGradient(colors: look.$2), borderRadius: BorderRadius.circular(9)),
            child: Icon(look.$1, color: Colors.white, size: 17),
          ),
          const SizedBox(width: S.sm),
          Expanded(child: Text(c, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 17))),
          TextButton(onPressed: () => _openSection(c), child: Text('عرض الكل (${toAr(items.length)})', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13))),
        ]),
        const SizedBox(height: S.xs),
        SizedBox(
          height: 186,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: sorted.length.clamp(0, 12),
            separatorBuilder: (_, _) => const SizedBox(width: S.sm),
            itemBuilder: (_, i) {
              final p = sorted[i];
              return SizedBox(
                width: 124,
                child: GestureDetector(
                  onTap: () async {
                    await go(context, PodcastScreen(id: p['id']));
                    final f = await getFollows();
                    if (mounted) setState(() => follows = f);
                  },
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    PodcastCover(p, size: 124, followed: follows.contains(p['id'])),
                    const SizedBox(height: 4),
                    Text(p['title'] ?? '', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5, height: 1.45)),
                  ]),
                ),
              );
            },
          ),
        ),
      ]),
    );
  }

  Widget _podcastCard(Map p) => AppCard(
        padding: const EdgeInsets.all(S.sm),
        onTap: () async {
          await go(context, PodcastScreen(id: p['id']));
          final f = await getFollows();
          if (mounted) setState(() => follows = f);
        },
        child: Row(children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: p['image'] != null
                ? Image.network(p['image'], width: 60, height: 60, fit: BoxFit.cover, cacheWidth: 180, errorBuilder: (_, _, _) => const SizedBox(width: 60, height: 60))
                : Container(width: 60, height: 60, color: C.primarySoft, child: Icon(Icons.podcasts_rounded, color: C.primary)),
          ),
          const SizedBox(width: S.md),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(p['title'] ?? '', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
              Text('${p['category']}، ${arCount((p['episodeCount'] ?? 0) as int, _episodesN)}', style: mutedStyle.copyWith(fontSize: 12)),
            ]),
          ),
          if (follows.contains(p['id'])) Icon(Icons.notifications_active_rounded, color: C.gold, size: 20),
          if (p['video'] == 1) Icon(Icons.smart_display_rounded, color: C.rose, size: 20),
        ]),
      );
}

/// One podcast / channel: description, follow, and its episodes (paged).
class PodcastScreen extends StatefulWidget {
  final int id;
  const PodcastScreen({super.key, required this.id});
  @override
  State<PodcastScreen> createState() => _PodcastScreenState();
}

class _PodcastScreenState extends State<PodcastScreen> {
  Map? podcast;
  List episodes = [];
  bool following = false, more = true, loading = false, gone = false;
  Object? error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (loading) return;
    loading = true;
    try {
      final j = await Api.podcast(widget.id, offset: episodes.length);
      final f = await getFollows();
      if (mounted) {
        setState(() {
          podcast = j['podcast'];
          episodes = [...episodes, ...(j['episodes'] as List)];
          more = (j['episodes'] as List).length == 30;
          following = f.contains(widget.id);
        });
      }
    } on ApiError catch (e) {
      // Removed from the catalog: drop it from «متابعاتي» quietly and say so here.
      if (e.status == 404) {
        await unfollowGone(widget.id);
        if (mounted) setState(() => (gone = true, more = false));
      } else if (mounted) {
        setState(() => (error = e, more = false));
      }
    } catch (e) {
      if (mounted) setState(() => (error = e, more = false));
    }
    loading = false;
  }

  Future<void> _toggleFollow() async {
    final f = await getFollows();
    following ? f.remove(widget.id) : f.add(widget.id);
    await Store.set('podcastFollows', f);
    setState(() => following = !following);
  }

  @override
  Widget build(BuildContext context) {
    final p = podcast;
    if (p == null && gone) {
      return AppPage(title: 'البودكاست', children: [
        const SizedBox(height: S.lg),
        Icon(Icons.podcasts_rounded, size: 48, color: C.muted),
        Text('هذا البودكاست لم يعد متاحًا في التطبيق — حُذف من القائمة لأن مصدره توقف.', textAlign: TextAlign.center, style: mutedStyle),
        AppButton('تصفح البودكاست', onPressed: () => Navigator.pop(context)),
      ]);
    }
    if (p == null && error != null) {
      return AppPage(title: 'البودكاست', children: [
        Text(apiErrorMessage(error!), textAlign: TextAlign.center),
        AppButton('إعادة المحاولة', onPressed: () {
          setState(() => (error = null, more = true));
          _load();
        }),
      ]);
    }
    if (p == null) return const LoadingPage();
    return Scaffold(
      appBar: AppBar(title: Text(p['title'] ?? '')),
      body: NotificationListener<ScrollNotification>(
        onNotification: (n) {
          if (more && n.metrics.pixels > n.metrics.maxScrollExtent - 400) _load();
          return false;
        },
        child: ListView(padding: const EdgeInsets.fromLTRB(S.lg, S.sm, S.lg, 100), children: [
          Row(children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: p['image'] != null ? Image.network(p['image'], width: 88, height: 88, fit: BoxFit.cover, cacheWidth: 264, errorBuilder: (_, _, _) => const SizedBox(width: 88)) : const SizedBox(width: 88, height: 88),
            ),
            const SizedBox(width: S.md),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(p['title'] ?? '', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 17)),
                Text('${p['category']}، ${arCount((p['episodeCount'] ?? 0) as int, _episodesN)}', style: mutedStyle),
              ]),
            ),
          ]),
          const SizedBox(height: S.md),
          AppButton(following ? 'تتابعه — ستصلك الحلقات الجديدة' : 'متابعة', outline: following, icon: following ? Icons.notifications_active_rounded : Icons.add_rounded, onPressed: _toggleFollow),
          if ((p['description'] as String?)?.isNotEmpty == true) ...[const SizedBox(height: S.md), Text(p['description'], maxLines: 5, overflow: TextOverflow.ellipsis, style: mutedStyle)],
          const SizedBox(height: S.md),
          for (final e in episodes) ...[EpisodeRow(e: e), const SizedBox(height: S.sm)],
          if (more) const Center(child: Padding(padding: EdgeInsets.all(S.lg), child: CircularProgressIndicator())),
        ]),
      ),
    );
  }
}

/// Search across the 1,300+ podcasts and YouTube channels on the server.
class PodcastSearchScreen extends StatefulWidget {
  const PodcastSearchScreen({super.key});
  @override
  State<PodcastSearchScreen> createState() => _PodcastSearchScreenState();
}

class _PodcastSearchScreenState extends State<PodcastSearchScreen> {
  List? podcasts, episodes, directory;
  bool busy = false;
  int? opening; // itunesId being added from the directory
  List<String> recent = [];
  final ctl = TextEditingController();

  static const suggestions = ['الشعراوي', 'فنجان', 'السيرة النبوية', 'تفسير', 'الدحيح', 'مصطفى حسني', 'قصص الأنبياء', 'رقائق'];

  @override
  void initState() {
    super.initState();
    Store.get<List>('podcastRecent', []).then((r) => mounted ? setState(() => recent = List<String>.from(r)) : null);
  }

  Future<void> _search(String q) async {
    q = q.trim();
    if (q.length < 2) return;
    ctl.text = q;
    FocusScope.of(context).unfocus();
    setState(() => (busy = true, directory = null));
    // The directory (Apple Podcasts) is slower and optional: it fills in when it arrives.
    Api.discoverPodcasts(q).then((d) {
      if (mounted && ctl.text.trim() == q) setState(() => directory = d.where((x) => x['podcastId'] == null).toList());
    }).catchError((_) {
      if (mounted) setState(() => directory = []);
    });
    try {
      final r = await Api.searchCatalog(q);
      recent = [q, ...recent.where((x) => x != q)].take(8).toList();
      Store.set('podcastRecent', recent);
      if (mounted) setState(() => (podcasts = r['podcasts'] as List? ?? [], episodes = r['episodes'] as List? ?? []));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(apiErrorMessage(e))));
    }
    if (mounted) setState(() => busy = false);
  }

  Future<void> _openDirectory(Map d) async {
    if (opening != null) return;
    setState(() => opening = d['itunesId']);
    try {
      final id = await Api.importPodcast((d['itunesId'] as num).toInt());
      if (mounted) go(context, PodcastScreen(id: id));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(apiErrorMessage(e))));
    }
    if (mounted) setState(() => opening = null);
  }

  Widget _podcastCard({required String? image, required String title, required String sub, required VoidCallback onTap, bool loading = false}) => AppCard(
        padding: const EdgeInsets.all(S.sm),
        onTap: onTap,
        child: Row(children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: image != null ? Image.network(image, width: 52, height: 52, fit: BoxFit.cover, cacheWidth: 156, errorBuilder: (_, _, _) => const SizedBox(width: 52)) : const SizedBox(width: 52, height: 52),
          ),
          const SizedBox(width: S.md),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
              Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: mutedStyle.copyWith(fontSize: 12)),
            ]),
          ),
          if (loading) SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: C.gold)),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final searched = podcasts != null;
    final nothing = searched && podcasts!.isEmpty && episodes!.isEmpty && directory != null && directory!.isEmpty;
    return AppPage(title: 'البحث في البودكاست', children: [
      TextField(
        controller: ctl,
        autofocus: true,
        textInputAction: TextInputAction.search,
        onSubmitted: _search,
        decoration: InputDecoration(
          hintText: 'اسم بودكاست أو شيخ أو موضوع',
          prefixIcon: const Icon(Icons.search_rounded),
          suffixIcon: IconButton(onPressed: () => _search(ctl.text), icon: const Icon(Icons.arrow_forward_rounded)),
          filled: true,
          fillColor: C.card,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(R.md)),
        ),
      ),
      if (busy) LinearProgressIndicator(color: C.gold),
      if (!searched) ...[
        if (recent.isNotEmpty) ...[const Text('عمليات بحث سابقة', style: TextStyle(fontWeight: FontWeight.w700)), ChipBar<String>(items: [for (final r in recent) (r, r)], value: null, onChanged: _search)],
        const Text('اقتراحات', style: TextStyle(fontWeight: FontWeight.w700)),
        ChipBar<String>(items: [for (final s in suggestions) (s, s)], value: null, onChanged: _search),
      ] else if (nothing)
        Text('لا توجد نتائج — جرّب كلمة أخرى', textAlign: TextAlign.center, style: mutedStyle)
      else ...[
        if (podcasts!.isNotEmpty) const Text('بودكاست', style: TextStyle(fontWeight: FontWeight.w700)),
        for (final p in podcasts!)
          _podcastCard(
            image: p['image'],
            title: p['title'] ?? '',
            sub: '${p['author'] ?? ''}، ${arCount(((p['episodeCount'] ?? p['episodes'] ?? 0) as num).toInt(), _episodesN)}',
            onTap: () => go(context, PodcastScreen(id: p['id'])),
          ),
        if (episodes!.isNotEmpty) const Text('حلقات', style: TextStyle(fontWeight: FontWeight.w700)),
        for (final e in episodes!) EpisodeRow(e: e, onPodcast: () => go(context, PodcastScreen(id: e['podcastId']))),
        if (directory == null)
          Padding(padding: EdgeInsets.all(S.sm), child: Text('جاري البحث في كل البودكاست…', textAlign: TextAlign.center, style: mutedStyle))
        else if (directory!.isNotEmpty) ...[
          const Text('من كل البودكاست', style: TextStyle(fontWeight: FontWeight.w700)),
          for (final d in directory!)
            _podcastCard(
              image: d['image'],
              title: d['title'] ?? '',
              sub: '${d['author'] ?? ''}${d['episodes'] != null ? '، ${arCount((d['episodes'] as num).toInt(), _episodesN)}' : ''}',
              loading: opening == d['itunesId'],
              onTap: () => _openDirectory(d),
            ),
        ],
      ],
    ]);
  }
}
