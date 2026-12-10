import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:youtube_player_iframe/youtube_player_iframe.dart';
import '../data/repo.dart';
import '../routes.dart';
import '../services/api.dart';
import '../services/favs.dart';
import '../services/player.dart';
import '../services/store.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../util/search_match.dart';
import '../widgets/fav_button.dart';
import '../widgets/share_card.dart' show appLink;
import '../widgets/ui.dart';
import 'podcasts.dart';

/// In-app YouTube player for video episodes and lessons.
class WatchScreen extends StatefulWidget {
  final String videoId, title, channel;
  const WatchScreen({super.key, required this.videoId, required this.title, this.channel = ''});
  @override
  State<WatchScreen> createState() => _WatchScreenState();
}

class _WatchScreenState extends State<WatchScreen> {
  late final ctl = YoutubePlayerController.fromVideoId(videoId: widget.videoId, autoPlay: true, params: const YoutubePlayerParams(showFullscreenButton: true, strictRelatedVideos: true));

  @override
  void initState() {
    super.initState();
    Player.stop(); // one sound at a time
  }

  @override
  void dispose() {
    ctl.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Colors.white, title: Text(widget.channel, style: const TextStyle(color: Colors.white, fontSize: 15)), actions: [
          FavButton(SavedMedia.video(widget.videoId, widget.title, widget.channel), color: Colors.white70),
          IconButton(
            tooltip: 'مشاركة',
            onPressed: () => SharePlus.instance.share(ShareParams(text: '🎬 ${widget.title}${widget.channel.isEmpty ? '' : ' — ${widget.channel}'}\nhttps://youtu.be/${widget.videoId}\n— من تطبيق «غَرْس» · $appLink')),
            icon: const Icon(Icons.ios_share_rounded, color: Colors.white70),
          ),
        ]),
        body: Column(children: [
          YoutubePlayer(controller: ctl),
          Padding(
            padding: const EdgeInsets.all(S.lg),
            child: Text(widget.title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 16, height: 1.6)),
          ),
          TextButton.icon(
            onPressed: () => launchUrl(Uri.parse('https://www.youtube.com/watch?v=${widget.videoId}'), mode: LaunchMode.externalApplication),
            icon: const Icon(Icons.open_in_new_rounded, color: Colors.white70),
            label: const Text('افتح في يوتيوب', style: TextStyle(color: Colors.white70)),
          ),
        ]),
      );
}

String _decode(String s) => s.replaceAll('&amp;', '&').replaceAll('&quot;', '"').replaceAll('&#39;', "'").replaceAll('&lt;', '<').replaceAll('&gt;', '>');

/// Latest ~15 videos of a channel from its public RSS feed (cached 3 hours).
Future<List<Map<String, String>>> channelVideos(String channelId) async {
  final key = 'yt-$channelId';
  final c = await Store.get<Map?>(key, null);
  if (c != null && DateTime.now().millisecondsSinceEpoch - (c['at'] as num) < 3 * 3600 * 1000) {
    return [for (final v in c['data']) Map<String, String>.from(v)];
  }
  try {
    final xml = (await http.get(Uri.parse('https://www.youtube.com/feeds/videos.xml?channel_id=$channelId')).timeout(const Duration(seconds: 15))).body;
    final videos = <Map<String, String>>[];
    for (final e in xml.split('<entry>').skip(1)) {
      final id = RegExp(r'<yt:videoId>([^<]+)</yt:videoId>').firstMatch(e)?.group(1) ?? '';
      if (id.isEmpty) continue;
      videos.add({
        'id': id,
        'title': _decode(RegExp(r'<title>([^<]*)</title>').firstMatch(e)?.group(1) ?? ''),
        'published': (RegExp(r'<published>([^<]+)</published>').firstMatch(e)?.group(1) ?? '').padRight(10).substring(0, 10),
      });
    }
    await Store.set(key, {'at': DateTime.now().millisecondsSinceEpoch, 'data': videos});
    return videos;
  } catch (e) {
    if (c != null) return [for (final v in c['data']) Map<String, String>.from(v)];
    rethrow;
  }
}

/// A channel row: the red play circle, its name and what it is about.
class ChannelRow extends StatelessWidget {
  final Map channel;
  const ChannelRow(this.channel, {super.key});

  @override
  Widget build(BuildContext context) => AppCard(
        padding: const EdgeInsets.symmetric(horizontal: S.md, vertical: S.sm),
        onTap: () => go(context, ChannelScreen(channel: channel)),
        child: Row(children: [
          IconCircle(Icons.smart_display_rounded, color: C.rose, bg: C.roseSoft, size: 40),
          const SizedBox(width: S.md),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${channel['name']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5)),
              if ((channel['about'] ?? '').toString().isNotEmpty) Text('${channel['about']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: mutedStyle),
            ]),
          ),
          ValueListenableBuilder(
            valueListenable: Favs.items,
            builder: (_, _, _) => Favs.has('channel', '${channel['id']}') ? Icon(Icons.notifications_active_rounded, color: C.gold, size: 20) : const SizedBox(),
          ),
          Icon(Icons.chevron_left_rounded, color: C.muted),
        ]),
      );
}

/// One video row: thumbnail, title, channel and date, and the heart.
class VideoRow extends StatelessWidget {
  final String id, title, channel, date;
  const VideoRow({super.key, required this.id, required this.title, this.channel = '', this.date = ''});

  @override
  Widget build(BuildContext context) => AppCard(
        padding: const EdgeInsets.all(S.sm),
        onTap: () => go(context, WatchScreen(videoId: id, title: title, channel: channel)),
        child: Row(children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: Image.network('https://i.ytimg.com/vi/$id/mqdefault.jpg', width: 112, height: 63, fit: BoxFit.cover, cacheWidth: 336, errorBuilder: (_, _, _) => Container(width: 112, height: 63, color: C.roseSoft)),
          ),
          const SizedBox(width: S.md),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14, height: 1.45)),
              Text([channel, toAr(date)].where((x) => x.isNotEmpty).join('، '), maxLines: 1, overflow: TextOverflow.ellipsis, style: mutedStyle.copyWith(fontSize: 12)),
            ]),
          ),
          FavButton(SavedMedia.video(id, title, channel), size: 22),
        ]),
      );
}

/// «يوتيوب»: every scholars', reciters' and institutions' channel the app knows, the video
/// podcasts and programs from the server, the newest videos, subscriptions and saved videos.
class YoutubeScreen extends StatefulWidget {
  final String tab;
  const YoutubeScreen({super.key, this.tab = 'channels'});
  @override
  State<YoutubeScreen> createState() => _YoutubeScreenState();
}

class _YoutubeScreenState extends State<YoutubeScreen> {
  late String tab = widget.tab;
  String q = '';
  List groups = [];
  List? programs, latest;
  List<Map<String, String>>? subVideos;
  Object? error;

  @override
  void initState() {
    super.initState();
    Favs.load().then((_) => mounted ? setState(() {}) : null);
    Repo.load('channels').then((j) => mounted ? setState(() => groups = j['CHANNEL_GROUPS']) : null);
    _programs();
  }

  Future<void> _programs() async {
    try {
      final all = await Api.podcasts();
      final v = all.where((p) => p['video'] == 1 || p['video'] == true).toList()..sort((a, b) => '${b['latestAt'] ?? ''}'.compareTo('${a['latestAt'] ?? ''}'));
      if (mounted) setState(() => (programs = v, error = null));
    } catch (e) {
      if (mounted) setState(() => error = e);
    }
  }

  Future<void> _latest() async {
    final ps = programs;
    if (ps == null || latest != null) return;
    try {
      final l = await Api.latestEpisodes(podcasts: [for (final p in ps.take(200)) (p['id'] as num).toInt()], limit: 40);
      if (mounted) setState(() => latest = l);
    } catch (e) {
      if (mounted) setState(() => (latest = [], error = e));
    }
  }

  /// Newest videos of the subscribed channels, from their feeds (each cached 3 hours).
  Future<void> _subVideos() async {
    final subs = Favs.of('channel');
    final lists = await Future.wait([for (final c in subs.take(20)) channelVideos(c.id).then((v) => [for (final x in v) {...x, 'channel': c.title}]).catchError((_) => <Map<String, String>>[])]);
    final all = lists.expand((x) => x).toList()..sort((a, b) => (b['published'] ?? '').compareTo(a['published'] ?? ''));
    if (mounted) setState(() => subVideos = all.take(40).toList());
  }

  List<Map> get _allChannels => [for (final g in groups) for (final c in g['channels'] as List) Map.from(c as Map)..['group'] = g['title']];

  void _setTab(String v) {
    setState(() => tab = v);
    if (v == 'latest') _latest();
    if (v == 'subs') _subVideos();
  }

  @override
  Widget build(BuildContext context) {
    final channels = _allChannels;
    final words = searchWords(q);
    return Scaffold(
      appBar: AppBar(title: const Text('قنوات ودروس يوتيوب')),
      body: RefreshIndicator(
        onRefresh: () async {
          setState(() => (latest = null, subVideos = null));
          await _programs();
          if (tab == 'latest') await _latest();
          if (tab == 'subs') await _subVideos();
        },
        child: ListView(padding: const EdgeInsets.fromLTRB(S.lg, S.sm, S.lg, 100), children: [
          HeroBanner(
            kicker: 'فيديو',
            title: 'قنوات ودروس يوتيوب',
            subtitle: 'العلماء والقرّاء والمؤسسات والبرامج الإسلامية — تُشاهَد داخل غَرْس',
            icon: Icons.smart_display_rounded,
            colors: G.rose,
            stats: [if (channels.isNotEmpty) (channels.length, 'قناة'), if (programs != null) (programs!.length, 'برنامج')],
            child: TextField(
              onChanged: (v) => setState(() => q = v),
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: 'ابحث باسم الشيخ أو القارئ أو البرنامج…',
                prefixIcon: const Icon(Icons.search_rounded),
                filled: true,
                fillColor: C.card,
                contentPadding: const EdgeInsets.symmetric(vertical: 6),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(99), borderSide: BorderSide.none),
              ),
            ),
          ),
          const SizedBox(height: S.md),
          if (words.isNotEmpty) ..._search(channels, words) else ...[
            ChipBar<String>(
              items: const [('channels', 'القنوات'), ('programs', 'البرامج'), ('latest', 'أحدث الفيديوهات'), ('subs', 'اشتراكاتي'), ('saved', 'المحفوظة')],
              value: tab,
              onChanged: _setTab,
            ),
            const SizedBox(height: S.md),
            ...switch (tab) {
              'programs' => _programsTab(),
              'latest' => _latestTab(),
              'subs' => _subsTab(),
              'saved' => _savedTab(),
              _ => _channelsTab(),
            },
          ],
        ]),
      ),
    );
  }

  List<Widget> _search(List<Map> channels, List<String> words) {
    bool hit(String s) => words.every(searchKey(s).contains);
    final cs = channels.where((c) => hit('${c['name']} ${c['about'] ?? ''}')).take(60).toList();
    final ps = (programs ?? []).where((p) => hit('${p['title']} ${p['author'] ?? ''}')).take(40).toList();
    return [
      if (cs.isEmpty && ps.isEmpty) Text('لا نتائج — جرّب اسمًا آخر', textAlign: TextAlign.center, style: mutedStyle),
      if (cs.isNotEmpty) SectionTitle('القنوات (${toAr(cs.length)})'),
      for (final c in cs) ChannelRow(c),
      if (ps.isNotEmpty) SectionTitle('البرامج (${toAr(ps.length)})'),
      for (final p in ps) _programRow(p),
    ];
  }

  List<Widget> _channelsTab() => [
        if (groups.isEmpty) const Center(child: Padding(padding: EdgeInsets.all(S.lg), child: CircularProgressIndicator())),
        for (final g in groups) ...[
          SectionTitle(
            '${g['title']} (${toAr((g['channels'] as List).length)})',
            action: (g['channels'] as List).length > 5 ? 'عرض الكل' : null,
            onAction: () => go(context, ChannelListScreen(title: '${g['title']}', channels: [for (final c in g['channels'] as List) Map.from(c as Map)])),
          ),
          for (final c in (g['channels'] as List).take(5)) ChannelRow(c as Map),
        ],
      ];

  Widget _programRow(Map p) => AppCard(
        padding: const EdgeInsets.all(S.sm),
        onTap: () => go(context, PodcastScreen(id: p['id'])),
        child: Row(children: [
          PodcastCover(p, size: 56),
          const SizedBox(width: S.md),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${p['title'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
              Text('${p['category'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: mutedStyle),
            ]),
          ),
          Icon(Icons.chevron_left_rounded, color: C.muted),
        ]),
      );

  List<Widget> _programsTab() {
    final ps = programs;
    if (ps == null) return [error != null ? _retry() : const Center(child: Padding(padding: EdgeInsets.all(S.lg), child: CircularProgressIndicator()))];
    return [
      for (final (c, items) in groupPodcasts(ps)) ...[
        SectionTitle('$c (${toAr(items.length)})', action: items.length > 4 ? 'عرض الكل' : null, onAction: () => go(context, PodcastCategoryScreen(category: c, podcasts: items))),
        for (final p in items.take(4)) _programRow(p as Map),
      ],
    ];
  }

  List<Widget> _latestTab() {
    final l = latest;
    if (l == null) return [error != null && programs == null ? _retry() : const Center(child: Padding(padding: EdgeInsets.all(S.lg), child: CircularProgressIndicator()))];
    if (l.isEmpty) return [Text('لا فيديوهات الآن — اسحب للأسفل للتحديث', textAlign: TextAlign.center, style: mutedStyle)];
    return [
      for (final e in l) ...[
        EpisodeRow(e: e, onPodcast: () => go(context, PodcastScreen(id: e['podcastId']))),
        const SizedBox(height: S.sm),
      ],
    ];
  }

  List<Widget> _subsTab() {
    final subs = Favs.of('channel');
    if (subs.isEmpty) {
      return [
        AppCard(
          color: C.roseSoft,
          child: const Text('لم تشترك في قناة بعد. افتح أي قناة واضغط «اشترك» لتجد أحدث فيديوهاتها هنا.', textAlign: TextAlign.center, style: TextStyle(height: 1.8)),
        ),
      ];
    }
    final v = subVideos;
    return [
      SizedBox(
        height: 44,
        child: ListView(scrollDirection: Axis.horizontal, children: [
          for (final c in subs)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 6),
              child: ActionChip(avatar: Icon(Icons.smart_display_rounded, color: C.rose, size: 18), label: Text(c.title), onPressed: () => go(context, ChannelScreen(channel: {'id': c.id, 'name': c.title, 'about': c.subtitle}))),
            ),
        ]),
      ),
      const SizedBox(height: S.sm),
      if (v == null) const Center(child: Padding(padding: EdgeInsets.all(S.lg), child: CircularProgressIndicator())),
      if (v != null && v.isEmpty) Text('تعذّر تحميل الفيديوهات — تحقق من الاتصال', textAlign: TextAlign.center, style: mutedStyle),
      for (final x in v ?? const <Map<String, String>>[]) VideoRow(id: x['id']!, title: x['title']!, channel: x['channel'] ?? '', date: x['published'] ?? ''),
    ];
  }

  List<Widget> _savedTab() {
    final vs = Favs.of('video');
    if (vs.isEmpty) {
      return [AppCard(color: C.roseSoft, child: const Text('اضغط القلب بجانب أي فيديو ليُحفظ هنا.', textAlign: TextAlign.center, style: TextStyle(height: 1.8)))];
    }
    return [for (final x in vs) VideoRow(id: x.id, title: x.title, channel: x.subtitle)];
  }

  Widget _retry() => Column(children: [
        Text(apiErrorMessage(error!), textAlign: TextAlign.center),
        const SizedBox(height: S.sm),
        AppButton('إعادة المحاولة', onPressed: _programs),
      ]);
}

/// Every channel of one group, with a search box.
class ChannelListScreen extends StatefulWidget {
  final String title;
  final List<Map> channels;
  const ChannelListScreen({super.key, required this.title, required this.channels});
  @override
  State<ChannelListScreen> createState() => _ChannelListScreenState();
}

class _ChannelListScreenState extends State<ChannelListScreen> {
  String q = '';

  @override
  Widget build(BuildContext context) {
    final words = searchWords(q);
    final list = widget.channels.where((c) => words.every(searchKey('${c['name']} ${c['about'] ?? ''}').contains)).toList();
    return AppPage(title: widget.title, children: [
      TextField(
        onChanged: (v) => setState(() => q = v),
        decoration: InputDecoration(
          hintText: 'ابحث في ${widget.title}…',
          prefixIcon: const Icon(Icons.search_rounded),
          filled: true,
          fillColor: C.card,
          contentPadding: const EdgeInsets.symmetric(vertical: 6),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(R.md)),
        ),
      ),
      for (final c in list) ChannelRow(c),
    ]);
  }
}

class ChannelScreen extends StatefulWidget {
  final Map channel;
  const ChannelScreen({super.key, required this.channel});
  @override
  State<ChannelScreen> createState() => _ChannelScreenState();
}

class _ChannelScreenState extends State<ChannelScreen> {
  List<Map<String, String>>? videos;
  bool failed = false;
  late final SavedMedia sub = SavedMedia.channel('${widget.channel['id']}', '${widget.channel['name']}', about: '${widget.channel['about'] ?? ''}');

  @override
  void initState() {
    super.initState();
    Favs.load().then((_) => mounted ? setState(() {}) : null);
    channelVideos(widget.channel['id']).then((v) => mounted ? setState(() => videos = v) : null).catchError((_) => mounted ? setState(() => failed = true) : null);
  }

  @override
  Widget build(BuildContext context) {
    final v = videos;
    final subbed = Favs.has('channel', sub.id);
    return AppPage(title: widget.channel['name'], children: [
      Row(children: [
        Expanded(
          child: AppButton(subbed ? 'مشترك' : 'اشترك', icon: subbed ? Icons.notifications_active_rounded : Icons.add_rounded, outline: subbed, onPressed: () async {
            await Favs.toggle(sub);
            if (mounted) setState(() {});
          }),
        ),
        const SizedBox(width: S.sm),
        IconButton(
          tooltip: 'افتح في يوتيوب',
          onPressed: () => launchUrl(Uri.parse('https://www.youtube.com/channel/${widget.channel['id']}'), mode: LaunchMode.externalApplication),
          icon: Icon(Icons.open_in_new_rounded, color: C.muted),
        ),
      ]),
      if ((widget.channel['about'] ?? '').toString().isNotEmpty) Text('${widget.channel['about']}', style: mutedStyle),
      if (failed) ...[
        const Text('تعذّر تحميل الدروس — تحقق من الاتصال', textAlign: TextAlign.center),
        AppButton('افتح القناة في يوتيوب', outline: true, onPressed: () => launchUrl(Uri.parse('https://www.youtube.com/channel/${widget.channel['id']}'), mode: LaunchMode.externalApplication)),
      ] else if (v == null)
        const Center(child: CircularProgressIndicator())
      else
        for (final x in v) VideoRow(id: x['id']!, title: x['title']!, channel: '${widget.channel['name']}', date: x['published'] ?? ''),
    ]);
  }
}
