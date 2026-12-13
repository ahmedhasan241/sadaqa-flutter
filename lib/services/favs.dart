import 'package:flutter/foundation.dart';
import 'player.dart';
import 'store.dart';

/// One saved piece of media: a surah or an episode to listen to, a video to watch, or a YouTube
/// channel. Kept as plain maps so they survive app updates.
///   kind  'audio' | 'video' | 'channel'
///   id    unique per kind ('ep-12', a track id, a YouTube video or channel id)
class SavedMedia {
  final String kind, id, title, subtitle;
  final String? url, route, image;
  const SavedMedia({required this.kind, required this.id, required this.title, this.subtitle = '', this.url, this.route, this.image});

  String get key => '$kind:$id';

  Map<String, dynamic> toJson() => {'kind': kind, 'id': id, 'title': title, 'subtitle': subtitle, 'url': url, 'route': route, 'image': image};
  static SavedMedia fromJson(Map j) => SavedMedia(
        kind: '${j['kind']}',
        id: '${j['id']}',
        title: '${j['title'] ?? ''}',
        subtitle: '${j['subtitle'] ?? ''}',
        url: j['url'] as String?,
        route: j['route'] as String?,
        image: j['image'] as String?,
      );

  static SavedMedia track(Track t) => SavedMedia(kind: 'audio', id: t.id, title: t.title, subtitle: t.subtitle, url: t.url, route: t.route);
  static SavedMedia video(String videoId, String title, String channel) =>
      SavedMedia(kind: 'video', id: videoId, title: title, subtitle: channel, image: 'https://i.ytimg.com/vi/$videoId/mqdefault.jpg');
  static SavedMedia channel(String channelId, String name, {String about = ''}) => SavedMedia(kind: 'channel', id: channelId, title: name, subtitle: about);

  Track? get asTrack =>
      url == null ? null : Track(id: id, title: title, subtitle: subtitle, url: url!, route: route, art: image?.startsWith('http') == true ? image!.replaceFirst(RegExp(r'^http:'), 'https:') : null);
}

/// «مفضلاتي» for what is listened to and watched (surahs, episodes, videos, channels); the other
/// saved things (ayahs, adhkar, books…) keep their own stores and are gathered by SavedScreen.
class Favs {
  static const _key = 'favMedia';
  static final items = ValueNotifier<List<SavedMedia>>([]);
  static bool _loaded = false;

  static Future<List<SavedMedia>> load() async {
    if (!_loaded) {
      items.value = [for (final x in await Store.get<List>(_key, [])) SavedMedia.fromJson(x as Map)];
      _loaded = true;
    }
    return items.value;
  }

  static bool has(String kind, String id) => items.value.any((x) => x.kind == kind && x.id == id);

  /// Adds it (newest first) or takes it out; true when it is now saved.
  static Future<bool> toggle(SavedMedia m) async {
    await load();
    final l = List.of(items.value);
    final i = l.indexWhere((x) => x.key == m.key);
    if (i >= 0) {
      l.removeAt(i);
    } else {
      l.insert(0, m);
    }
    items.value = l;
    await Store.set(_key, [for (final x in l) x.toJson()]);
    return i < 0;
  }

  static List<SavedMedia> of(String kind) => items.value.where((x) => x.kind == kind).toList();

  /// For tests: forget what was read.
  @visibleForTesting
  static void reset() {
    _loaded = false;
    items.value = [];
  }
}

/// «سجل الاستماع»: the last things played (newest first) and where each stopped, so a long
/// episode or surah opened again goes on from there, like podcast apps.
class History {
  static const _key = 'listenHistory';
  static const max = 60;

  static Future<List<Map>> all() async => [for (final x in await Store.get<List>(_key, [])) Map.from(x as Map)];

  /// Records [t] at [pos] of [dur] (a finished one is kept, at 0, so it starts over next time).
  static Future<void> note(Track t, Duration pos, Duration? dur) async {
    if (t.live) return;
    final l = await all();
    l.removeWhere((x) => x['track']?['id'] == t.id);
    final done = dur != null && dur > Duration.zero && dur - pos < const Duration(seconds: 20);
    l.insert(0, {'track': t.toJson(), 'pos': done ? 0 : pos.inMilliseconds, 'dur': dur?.inMilliseconds, 'at': DateTime.now().millisecondsSinceEpoch});
    await Store.set(_key, l.take(max).toList());
  }

  /// Where to start [t] again: only for long ones (over 3 minutes), and only after the first 15 seconds.
  static Future<Duration?> resumeAt(String trackId) async {
    for (final x in await all()) {
      if (x['track']?['id'] != trackId) continue;
      final pos = (x['pos'] as num? ?? 0).toInt(), dur = (x['dur'] as num? ?? 0).toInt();
      if (dur < 180000 || pos < 15000 || dur - pos < 20000) return null;
      return Duration(milliseconds: pos);
    }
    return null;
  }

  static Future<void> clear() => Store.set(_key, []);
}
