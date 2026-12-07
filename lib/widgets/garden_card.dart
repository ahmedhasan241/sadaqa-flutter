import 'package:material_ui/material_ui.dart';
import '../routes.dart';
import '../services/garden.dart';
import '../theme.dart';
import '../util/ar.dart';
import 'motion.dart';
import 'ui.dart';

/// Small home card for «غِراس الجنة»: today's trees and the garden's total; opens /garden and
/// reads the counts again on the way back. Same wording as the web app's src/components/GardenCard.tsx.
class GardenCard extends StatefulWidget {
  const GardenCard({super.key});
  @override
  State<GardenCard> createState() => _GardenCardState();
}

class _GardenCardState extends State<GardenCard> {
  GardenLog log = const {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final v = await Garden.load();
    if (mounted) setState(() => log = v);
  }

  Future<void> _open() async {
    await go(context, routeFor('/garden')!);
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final today = Garden.today(log), total = Garden.total(log);
    final line = total == 0
        ? 'اذكر الله، وانظر حديقتك تكبر'
        : today == 0
            ? 'لم تغرس اليوم بعد · في حديقتك ${arCount(total, treesN)}'
            : 'اليوم ${arCount(today, treesN)} · في حديقتك ${arCount(total, treesN)}';
    return AppCard(
      onTap: _open,
      padding: const EdgeInsets.symmetric(horizontal: S.lg, vertical: S.md),
      child: Row(children: [
        Float(distance: 3, child: IconCircle(Icons.forest_rounded, size: 46)),
        const SizedBox(width: S.md),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('غِراس الجنة', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5, color: C.text)),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: Text(line, maxLines: 1, style: mutedStyle),
            ),
          ]),
        ),
        Icon(Icons.chevron_right_rounded, color: C.muted),
      ]),
    );
  }
}
