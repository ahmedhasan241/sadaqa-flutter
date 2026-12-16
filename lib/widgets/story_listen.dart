import 'package:material_ui/material_ui.dart';

import '../routes.dart' show go;
import '../screens/podcasts.dart' show PodcastScreen, episodeTrack, formatDuration;
import '../services/player.dart';
import '../services/story_audio.dart';
import '../theme.dart';
import '../util/ar.dart';
import 'download_button.dart';
import 'ui.dart';

/// «استمع إلى القصة» (v1.62): the story told aloud, from the narrated series in «البودكاست».
/// Each series is a group: its episodes play in order, one after another, and each can be saved to listen offline.
/// Shows nothing while it looks, or when no series tells this story (or there is no internet and nothing kept).
class StoryListen extends StatefulWidget {
  final Future<List<StoryEpisodes>> Function() load;
  final String title;
  const StoryListen({super.key, required this.load, this.title = 'استمع إلى القصة'});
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
              Expanded(child: Text(widget.title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17))),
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
                  // Episodes titled by number say what they tell in their description.
                  if (g.series.byDescription && '${e['description'] ?? ''}'.trim().isNotEmpty)
                    Text('${e['description']}'.replaceAll(RegExp(r'\s+'), ' ').trim(), maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5, height: 1.6)),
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

const _episodesN = Noun('حلقة واحدة', 'حلقتان', 'حلقات', 'حلقة');

/// «استمع إلى السيرة» (v1.62.1): whole series that tell a life from its start, one row each. A tap plays the series
/// from its first episode, the rest following in order; «كل الحلقات» opens it under «البودكاست» to pick one.
class SeriesListen extends StatefulWidget {
  final String title, note;
  final Future<List<StoryEpisodes>> Function() load;
  const SeriesListen({super.key, required this.title, required this.note, required this.load});
  @override
  State<SeriesListen> createState() => _SeriesListenState();
}

class _SeriesListenState extends State<SeriesListen> {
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
              Expanded(child: Text(widget.title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17))),
            ]),
            const SizedBox(height: 2),
            Text(widget.note, style: mutedStyle.copyWith(fontSize: 12.5)),
            for (final g in groups) _series(g, cur),
          ]),
        ),
      );
    },
  );

  Widget _series(StoryEpisodes g, Track? cur) {
    final tracks = [for (final e in g.episodes) episodeTrack(e)];
    final playing = g.episodes.indexWhere((e) => episodeTrack(e).id == cur?.id);
    final id = (g.episodes.first['podcastId'] as num?)?.toInt();
    return Padding(
      padding: const EdgeInsets.only(top: S.sm),
      child: InkWell(
        borderRadius: BorderRadius.circular(R.md),
        onTap: () => Player.play(tracks.first, queue: tracks),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(children: [
            Icon(playing >= 0 ? Icons.graphic_eq_rounded : Icons.play_circle_rounded, color: C.primary, size: 34),
            const SizedBox(width: S.sm),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(g.series.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: C.primary, fontWeight: FontWeight.w800, fontSize: 14.5)),
                Text(
                  playing >= 0 ? 'يُسمع الآن: ${g.episodes[playing]['title'] ?? ''}' : arCount(g.episodes.length, _episodesN),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                ),
                Text(g.series.credit, maxLines: 2, overflow: TextOverflow.ellipsis, style: mutedStyle.copyWith(fontSize: 11.5)),
              ]),
            ),
            if (id != null)
              TextButton(onPressed: () => go(context, PodcastScreen(id: id)), child: const Text('كل الحلقات', maxLines: 1, softWrap: false)),
          ]),
        ),
      ),
    );
  }
}
