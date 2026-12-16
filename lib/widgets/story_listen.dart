import 'package:material_ui/material_ui.dart';

import '../screens/podcasts.dart' show episodeTrack, formatDuration;
import '../services/player.dart';
import '../services/story_audio.dart';
import '../theme.dart';
import 'download_button.dart';
import 'ui.dart';

/// «استمع إلى القصة» (v1.62): the story told aloud, from the narrated series in «البودكاست».
/// Each series is a group: its episodes play in order, one after another, and each can be saved to listen offline.
/// Shows nothing while it looks, or when no series tells this story (or there is no internet and nothing kept).
class StoryListen extends StatefulWidget {
  final Future<List<StoryEpisodes>> Function() load;
  const StoryListen({super.key, required this.load});
  @override
  State<StoryListen> createState() => _StoryListenState();
}

class _StoryListenState extends State<StoryListen> {
  late final Future<List<StoryEpisodes>> found = widget.load();

  @override
  Widget build(BuildContext context) => FutureBuilder<List<StoryEpisodes>>(
    future: found,
    builder: (context, snap) {
      final groups = snap.data ?? const [];
      if (groups.isEmpty) return const SizedBox.shrink();
      return ValueListenableBuilder<Track?>(
        valueListenable: Player.current,
        builder: (context, cur, _) => AppCard(
          padding: const EdgeInsets.all(S.md),
          color: C.primarySoft,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Icon(Icons.headphones_rounded, color: C.primary, size: 22),
              const SizedBox(width: S.sm),
              const Expanded(child: Text('استمع إلى القصة', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17))),
            ]),
            for (final g in groups) ..._group(g, cur),
          ]),
        ),
      );
    },
  );

  List<Widget> _group(StoryEpisodes g, Track? cur) {
    final tracks = [for (final e in g.episodes) episodeTrack(e)];
    return [
      Padding(
        padding: const EdgeInsets.only(top: S.md, bottom: 2),
        child: Text(g.series.label, style: TextStyle(color: C.primary, fontWeight: FontWeight.w800, fontSize: 14)),
      ),
      for (final (k, e) in g.episodes.indexed)
        InkWell(
          borderRadius: BorderRadius.circular(R.md),
          onTap: () => Player.play(tracks[k], queue: tracks),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Row(children: [
              Icon(cur?.id == tracks[k].id ? Icons.graphic_eq_rounded : Icons.play_circle_rounded, color: C.primary, size: 32),
              const SizedBox(width: S.sm),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${e['title'] ?? ''}', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14, height: 1.5)),
                  if (formatDuration(e['duration'] as num?).isNotEmpty) Text(formatDuration(e['duration'] as num?), style: mutedStyle.copyWith(fontSize: 11.5)),
                ]),
              ),
              DownloadButton(tracks[k], size: 22),
            ]),
          ),
        ),
      Text(g.series.credit, style: mutedStyle.copyWith(fontSize: 11.5)),
    ];
  }
}
