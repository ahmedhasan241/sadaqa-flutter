import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:youtube_player_iframe/youtube_player_iframe.dart';
import '../data/repo.dart';
import '../routes.dart';
import '../services/player.dart';
import '../services/store.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../widgets/ui.dart';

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
        appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Colors.white, title: Text(widget.channel, style: const TextStyle(color: Colors.white, fontSize: 15))),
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

/// «دروس ومحاضرات»: scholars' YouTube channels, grouped.
class LessonsScreen extends StatefulWidget {
  const LessonsScreen({super.key});
  @override
  State<LessonsScreen> createState() => _LessonsScreenState();
}

class _LessonsScreenState extends State<LessonsScreen> {
  List groups = [];
  @override
  void initState() {
    super.initState();
    Repo.load('channels').then((j) => mounted ? setState(() => groups = j['CHANNEL_GROUPS']) : null);
  }

  @override
  Widget build(BuildContext context) => AppPage(title: 'دروس ومحاضرات', children: [
        const Text('أحدث الدروس من قنوات العلماء والمؤسسات الدينية على يوتيوب، تُشاهَد داخل التطبيق.', style: mutedStyle),
        for (final g in groups) ...[
          SectionTitle(g['title']),
          for (final c in g['channels'])
            AppCard(
              padding: const EdgeInsets.symmetric(horizontal: S.md, vertical: S.md),
              onTap: () => go(context, ChannelScreen(channel: c)),
              child: Row(children: [
                const IconCircle(Icons.smart_display_rounded, color: C.rose, bg: C.roseSoft, size: 40),
                const SizedBox(width: S.md),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(c['name'], style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                    if (c['about'] != null) Text(c['about'], style: mutedStyle),
                  ]),
                ),
                const Icon(Icons.chevron_left_rounded, color: C.muted),
              ]),
            ),
        ],
      ]);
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

  @override
  void initState() {
    super.initState();
    channelVideos(widget.channel['id']).then((v) => mounted ? setState(() => videos = v) : null).catchError((_) => mounted ? setState(() => failed = true) : null);
  }

  @override
  Widget build(BuildContext context) {
    final v = videos;
    return AppPage(title: widget.channel['name'], children: [
      if (failed) ...[
        const Text('تعذّر تحميل الدروس — تحقق من الاتصال', textAlign: TextAlign.center),
        AppButton('افتح القناة في يوتيوب', outline: true, onPressed: () => launchUrl(Uri.parse('https://www.youtube.com/channel/${widget.channel['id']}'), mode: LaunchMode.externalApplication)),
      ] else if (v == null)
        const Center(child: CircularProgressIndicator())
      else
        for (final x in v)
          AppCard(
            padding: const EdgeInsets.all(S.sm),
            onTap: () => go(context, WatchScreen(videoId: x['id']!, title: x['title']!, channel: widget.channel['name'])),
            child: Row(children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Image.network('https://i.ytimg.com/vi/${x['id']}/mqdefault.jpg', width: 112, height: 63, fit: BoxFit.cover, errorBuilder: (_, _, _) => const SizedBox(width: 112, height: 63)),
              ),
              const SizedBox(width: S.md),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(x['title']!, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                  Text(toAr(x['published']!), style: mutedStyle.copyWith(fontSize: 12)),
                ]),
              ),
            ]),
          ),
    ]);
  }
}
