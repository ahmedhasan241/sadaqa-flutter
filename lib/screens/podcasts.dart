import 'package:material_ui/material_ui.dart';
import '../routes.dart';
import '../services/api.dart';
import '../services/player.dart';
import '../services/store.dart';
import '../theme.dart';
import '../util/ar.dart';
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

Future<List<int>> getFollows() async => [for (final x in await Store.get<List>('podcastFollows', [])) (x as num).toInt()];

void playEpisode(BuildContext context, Map e) {
  if ((e['videoId'] as String?)?.isNotEmpty == true) {
    go(context, WatchScreen(videoId: e['videoId'], title: e['title'], channel: e['podcastTitle'] ?? ''));
  } else {
    Player.play(Track(id: 'ep-${e['id']}', title: e['title'], subtitle: e['podcastTitle'] ?? '', url: e['audioUrl']));
  }
}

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
              ? Image.network(e['image'], width: 64, height: 64, fit: BoxFit.cover, errorBuilder: (_, _, _) => _ph())
              : _ph(),
        ),
        const SizedBox(width: S.md),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(e['title'] ?? '', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5, height: 1.5)),
            if (e['podcastTitle'] != null)
              GestureDetector(
                onTap: onPodcast,
                child: Padding(padding: const EdgeInsets.symmetric(vertical: 2), child: Text(e['podcastTitle'], maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: C.primary, fontSize: 12.5))),
              ),
            Row(children: [
              if (isNew)
                Container(
                  margin: const EdgeInsetsDirectional.only(end: 6),
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  decoration: BoxDecoration(color: C.gold, borderRadius: BorderRadius.circular(99)),
                  child: const Text('جديد', style: TextStyle(color: Colors.white, fontSize: 11)),
                ),
              if (video)
                Container(
                  margin: const EdgeInsetsDirectional.only(end: 6),
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  decoration: BoxDecoration(color: C.roseSoft, borderRadius: BorderRadius.circular(99)),
                  child: const Text('فيديو', style: TextStyle(color: C.rose, fontSize: 11)),
                ),
              Text([formatDate(e['publishedAt']), formatDuration(e['duration'])].where((x) => x.isNotEmpty).join(' · '), style: mutedStyle.copyWith(fontSize: 11.5)),
            ]),
          ]),
        ),
        Icon(video ? Icons.smart_display_rounded : Icons.play_circle_rounded, color: video ? C.rose : C.primary, size: 34),
      ]),
    );
  }

  Widget _ph() => Container(width: 64, height: 64, color: C.primarySoft, child: const Icon(Icons.podcasts_rounded, color: C.primary));
}

/// Podcasts & YouTube channels from the server: latest episodes, all sources by category, following.
class PodcastsScreen extends StatefulWidget {
  final String? category;
  const PodcastsScreen({super.key, this.category});
  @override
  State<PodcastsScreen> createState() => _PodcastsScreenState();
}

class _PodcastsScreenState extends State<PodcastsScreen> {
  late String tab = widget.category != null ? 'all' : 'latest';
  List? podcasts, latest;
  List<int> follows = [];
  String? lastSeen;
  Object? error;
  String? category;

  @override
  void initState() {
    super.initState();
    category = widget.category;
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
    if (ps == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    final cats = <String>{for (final p in ps) p['category'] as String}.toList();
    final shownPodcasts = category == null ? ps : ps.where((p) => p['category'] == category).toList();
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
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(99)),
                child: const Row(children: [Icon(Icons.search_rounded, color: C.primary), SizedBox(width: 8), Text('ابحث: فنجان، الدحيح، الشعراوي…', style: mutedStyle)]),
              ),
            ),
          ),
          const SizedBox(height: S.md),
          ChipBar<String>(items: const [('latest', 'أحدث الحلقات'), ('all', 'كل البودكاست'), ('following', 'متابعاتي')], value: tab, onChanged: (v) => setState(() => tab = v)),
          const SizedBox(height: S.md),
          if (tab == 'latest')
            for (final e in latest ?? []) ...[
              EpisodeRow(
                e: e,
                isNew: lastSeen != null && (e['publishedAt'] ?? '').compareTo(lastSeen!) > 0,
                onPodcast: () => go(context, PodcastScreen(id: e['podcastId'])),
              ),
              const SizedBox(height: S.sm),
            ],
          if (tab == 'all') ...[
            ChipBar<String?>(items: [(null, 'كل الأقسام'), for (final c in cats) (c, c)], value: category, onChanged: (v) => setState(() => category = v)),
            const SizedBox(height: S.md),
            for (final p in shownPodcasts) ...[_podcastCard(p), const SizedBox(height: S.sm)],
          ],
          if (tab == 'following') ...[
            if (followed.isEmpty) ...[
              const Text('لم تتابع أي بودكاست بعد — افتح أي بودكاست واضغط «متابعة» لتصلك حلقاته الجديدة.', textAlign: TextAlign.center, style: mutedStyle),
              const SizedBox(height: S.md),
              AppButton('تصفح كل البودكاست', onPressed: () => setState(() => tab = 'all')),
            ],
            for (final p in followed) ...[_podcastCard(p), const SizedBox(height: S.sm)],
          ],
        ]),
      ),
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
                ? Image.network(p['image'], width: 60, height: 60, fit: BoxFit.cover, errorBuilder: (_, _, _) => const SizedBox(width: 60, height: 60))
                : Container(width: 60, height: 60, color: C.primarySoft, child: const Icon(Icons.podcasts_rounded, color: C.primary)),
          ),
          const SizedBox(width: S.md),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(p['title'] ?? '', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
              Text('${p['category']} · ${arCount((p['episodeCount'] ?? 0) as int, _episodesN)}', style: mutedStyle.copyWith(fontSize: 12)),
            ]),
          ),
          if (follows.contains(p['id'])) const Icon(Icons.notifications_active_rounded, color: C.gold, size: 20),
          if (p['video'] == 1) const Icon(Icons.smart_display_rounded, color: C.rose, size: 20),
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
  bool following = false, more = true, loading = false;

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
    } catch (e) {
      if (mounted && podcast == null) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(apiErrorMessage(e))));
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
    if (p == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));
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
              child: p['image'] != null ? Image.network(p['image'], width: 88, height: 88, fit: BoxFit.cover, errorBuilder: (_, _, _) => const SizedBox(width: 88)) : const SizedBox(width: 88, height: 88),
            ),
            const SizedBox(width: S.md),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(p['title'] ?? '', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 17)),
                Text('${p['category']} · ${arCount((p['episodeCount'] ?? 0) as int, _episodesN)}', style: mutedStyle),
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

/// Search across the 685+ podcasts and YouTube channels on the server.
class PodcastSearchScreen extends StatefulWidget {
  const PodcastSearchScreen({super.key});
  @override
  State<PodcastSearchScreen> createState() => _PodcastSearchScreenState();
}

class _PodcastSearchScreenState extends State<PodcastSearchScreen> {
  List? results;
  bool busy = false;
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
    setState(() => busy = true);
    try {
      final r = await Api.searchCatalog(q);
      recent = [q, ...recent.where((x) => x != q)].take(8).toList();
      Store.set('podcastRecent', recent);
      if (mounted) setState(() => results = r);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(apiErrorMessage(e))));
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) {
    return AppPage(title: 'البحث في البودكاست', children: [
      TextField(
        controller: ctl,
        autofocus: true,
        textInputAction: TextInputAction.search,
        onSubmitted: _search,
        decoration: InputDecoration(
          hintText: 'اسم بودكاست أو شيخ أو موضوع',
          prefixIcon: const Icon(Icons.search_rounded),
          suffixIcon: IconButton(onPressed: () => _search(ctl.text), icon: const Icon(Icons.arrow_back_rounded)),
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(R.md)),
        ),
      ),
      if (busy) const LinearProgressIndicator(color: C.gold),
      if (results == null) ...[
        if (recent.isNotEmpty) ...[const Text('عمليات بحث سابقة', style: TextStyle(fontWeight: FontWeight.w700)), ChipBar<String>(items: [for (final r in recent) (r, r)], value: null, onChanged: _search)],
        const Text('اقتراحات', style: TextStyle(fontWeight: FontWeight.w700)),
        ChipBar<String>(items: [for (final s in suggestions) (s, s)], value: null, onChanged: _search),
      ] else if (results!.isEmpty)
        const Text('لا توجد نتائج — جرّب كلمة أخرى', textAlign: TextAlign.center, style: mutedStyle)
      else
        for (final p in results!)
          AppCard(
            padding: const EdgeInsets.all(S.sm),
            onTap: () => go(context, PodcastScreen(id: p['id'])),
            child: Row(children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: p['image'] != null ? Image.network(p['image'], width: 52, height: 52, fit: BoxFit.cover, errorBuilder: (_, _, _) => const SizedBox(width: 52)) : const SizedBox(width: 52, height: 52),
              ),
              const SizedBox(width: S.md),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(p['title'] ?? '', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
                  Text('${p['author'] ?? ''} · ${arCount((p['episodeCount'] ?? p['episodes'] ?? 0) as int, _episodesN)}', maxLines: 1, overflow: TextOverflow.ellipsis, style: mutedStyle.copyWith(fontSize: 12)),
                ]),
              ),
            ]),
          ),
    ]);
  }
}
