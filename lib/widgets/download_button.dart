import 'package:material_ui/material_ui.dart';

import '../services/downloads.dart';
import '../services/player.dart';
import '../theme.dart';
import '../util/ar.dart';
import 'ui.dart';

/// «تحميل كل السور» on a reciter's page (as on the site): saves every surah of the recitation, one after another,
/// says how many are saved, and stops when tapped again.
class DownloadAllButton extends StatelessWidget {
  final String group;
  final List<Track> tracks;
  const DownloadAllButton({super.key, required this.group, required this.tracks});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([Downloads.saved, Downloads.batch]),
    builder: (context, _) {
      final saved = tracks.where((t) => Downloads.has(t.id)).length, all = tracks.length;
      final running = Downloads.batch.value == group;
      if (all > 0 && saved == all) return AppButton('كل السور محمّلة على جهازك ✓', icon: Icons.download_done_rounded, outline: true, onPressed: null);
      return AppButton(
        running
            ? 'إيقاف التحميل (${toAr(saved)} من ${toAr(all)})'
            : saved > 0
                ? 'أكمل تحميل السور (${toAr(saved)} من ${toAr(all)})'
                : 'تحميل كل السور للاستماع بدون إنترنت',
        icon: running ? Icons.stop_rounded : Icons.download_for_offline_rounded,
        outline: true,
        onPressed: all == 0 || (Downloads.batch.value != null && !running) ? null : () => running ? Downloads.stopAll() : _start(context, all - saved),
      );
    },
  );

  Future<void> _start(BuildContext context, int left) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('تحميل ${arCount(left, const Noun('سورة واحدة', 'سورتين', 'سور', 'سورة'))}؟'),
        content: const Text('تُحفظ على جهازك لتسمعها بدون إنترنت. المصحف كاملًا يحتاج نحو جيجابايت أو أكثر من المساحة، فالأفضل التحميل على شبكة Wi-Fi.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('تحميل')),
        ],
      ),
    );
    if (yes != true) return;
    final done = await Downloads.downloadAll(group, tracks);
    if (!done && context.mounted && tracks.any((t) => !Downloads.has(t.id))) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(Downloads.lastFull ? '${Downloads.failMessage}. وما حُمّل محفوظ' : 'توقّف التحميل، وما حُمّل محفوظ. اضغط «أكمل تحميل السور» للمتابعة')));
    }
  }
}

/// Saves [track] on the phone to listen without internet; shows how far it has come, and ✓ once saved (v1.62).
/// Tapping a saved one offers to remove it; tapping one that is downloading stops it.
class DownloadButton extends StatelessWidget {
  final Track track;
  final double size;
  const DownloadButton(this.track, {super.key, this.size = 24});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([Downloads.saved, Downloads.progress]),
    builder: (context, _) {
      final id = track.id;
      final p = Downloads.progress.value[id];
      if (p != null) {
        return IconButton(
          tooltip: 'إيقاف التنزيل',
          onPressed: () => Downloads.cancel(id),
          icon: SizedBox(
            width: size,
            height: size,
            child: Stack(alignment: Alignment.center, children: [
              CircularProgressIndicator(value: p > 0 ? p : null, strokeWidth: 2.4, color: C.primary),
              Icon(Icons.stop_rounded, size: size * 0.5, color: C.primary),
            ]),
          ),
        );
      }
      if (Downloads.has(id)) {
        return IconButton(
          tooltip: 'محفوظ للاستماع بدون إنترنت',
          onPressed: () => _remove(context),
          icon: Icon(Icons.download_done_rounded, size: size, color: C.primary),
        );
      }
      return IconButton(
        tooltip: 'تنزيل للاستماع بدون إنترنت',
        onPressed: () async {
          final ok = await Downloads.download(track);
          if (!ok && !Downloads.has(id) && context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(Downloads.failMessage)));
          }
        },
        icon: Icon(Icons.download_rounded, size: size, color: C.muted),
      );
    },
  );

  Future<void> _remove(BuildContext context) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حذف من التنزيلات؟'),
        content: Text('«${track.title}» محفوظ على جهازك (${sizeLabel(Downloads.sizeOf(track.id))}). بعد حذفه يُسمع من الإنترنت.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إبقاء')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text('حذف', style: TextStyle(color: C.danger))),
        ],
      ),
    );
    if (yes == true) await Downloads.remove(track.id);
  }
}
