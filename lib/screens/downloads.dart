import 'package:material_ui/material_ui.dart';

import '../services/downloads.dart';
import '../services/player.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../widgets/download_button.dart';
import '../widgets/ui.dart';

const _savedN = Noun('تلاوة أو حلقة واحدة', 'تلاوتان أو حلقتان', 'تلاوات وحلقات', 'تلاوة وحلقة');

/// «التنزيلات»: what was saved to listen to without internet (v1.62). Plays from the phone; each can be removed.
class DownloadsScreen extends StatefulWidget {
  const DownloadsScreen({super.key});
  @override
  State<DownloadsScreen> createState() => _DownloadsScreenState();
}

class _DownloadsScreenState extends State<DownloadsScreen> {
  @override
  void initState() {
    super.initState();
    Downloads.load().then((_) => mounted ? setState(() {}) : null);
  }

  Future<void> _clear() async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حذف كل التنزيلات؟'),
        content: Text('تُحذف ${arCount(Downloads.saved.value.length, _savedN)} من جهازك (${sizeLabel(Downloads.totalBytes)})، وتبقى متاحة للاستماع من الإنترنت.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إبقاء')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text('حذف الكل', style: TextStyle(color: C.danger))),
        ],
      ),
    );
    if (yes == true) await Downloads.removeAll();
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<List<Track>>(
    valueListenable: Downloads.saved,
    builder: (context, list, _) => ValueListenableBuilder<Track?>(
      valueListenable: Player.current,
      builder: (context, cur, _) => AppPage(
        title: 'التنزيلات',
        children: [
          HeroBanner(
            kicker: 'بدون إنترنت',
            title: 'التنزيلات',
            subtitle: 'ما نزّلته من التلاوات والحلقات يُسمع من جهازك، بلا اتصال.',
            icon: Icons.download_for_offline_rounded,
            stats: [(list.length, 'محفوظ')],
          ),
          if (list.isEmpty)
            Text(
              'لا توجد تنزيلات بعد. اضغط زر التنزيل بجانب أي سورة في صفحة القارئ، أو بجانب حلقة بودكاست أو قصة نبي، لتسمعها بعد ذلك بدون إنترنت.',
              textAlign: TextAlign.center,
              style: mutedStyle.copyWith(height: 1.8),
            )
          else ...[
            Row(children: [
              Expanded(child: Text('${arCount(list.length, _savedN)}، ${sizeLabel(Downloads.totalBytes)}', style: mutedStyle)),
              TextButton.icon(onPressed: _clear, icon: Icon(Icons.delete_outline_rounded, color: C.danger), label: Text('حذف الكل', style: TextStyle(color: C.danger))),
            ]),
            AppButton('تشغيل الكل', icon: Icons.play_arrow_rounded, onPressed: () => Player.play(list.first, queue: list)),
            for (final t in list)
              AppCard(
                padding: const EdgeInsets.symmetric(horizontal: S.md, vertical: 4),
                onTap: () => Player.play(t, queue: list),
                child: Row(children: [
                  Icon(cur?.id == t.id ? Icons.graphic_eq_rounded : Icons.play_circle_rounded, color: C.primary, size: 30),
                  const SizedBox(width: S.md),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(t.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, height: 1.5)),
                      Text([t.subtitle, sizeLabel(Downloads.sizeOf(t.id))].where((x) => x.isNotEmpty).join('، '), maxLines: 1, overflow: TextOverflow.ellipsis, style: mutedStyle.copyWith(fontSize: 12)),
                    ]),
                  ),
                  DownloadButton(t),
                ]),
              ),
          ],
        ],
      ),
    ),
  );
}
