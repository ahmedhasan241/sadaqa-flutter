import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../data/repo.dart';
import '../services/store.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../widgets/ui.dart';

/// Digital tasbih: tap anywhere on the circle; vibrates at the target (33 / 100…).
class TasbihScreen extends StatefulWidget {
  const TasbihScreen({super.key});
  @override
  State<TasbihScreen> createState() => _TasbihScreenState();
}

class _TasbihScreenState extends State<TasbihScreen> {
  List<String> phrases = [];
  int phrase = 0, count = 0, target = 33, total = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final p = await Repo.tasbihPhrases();
    final t = (await Store.get<num>('tasbihTotal', 0)).toInt();
    if (mounted) setState(() => (phrases = p, total = t));
  }

  void _tap() {
    setState(() {
      count++;
      total++;
    });
    if (count % target == 0) {
      HapticFeedback.heavyImpact();
    } else {
      HapticFeedback.selectionClick();
    }
    Store.set('tasbihTotal', total);
  }

  @override
  Widget build(BuildContext context) {
    final progress = (count % target) / target;
    return AppPage(title: 'المسبحة', children: [
      if (phrases.isNotEmpty)
        ChipBar<int>(items: [for (var i = 0; i < phrases.length; i++) (i, phrases[i])], value: phrase, onChanged: (v) => setState(() => (phrase = v, count = 0))),
      ChipBar<int>(items: const [(33, '٣٣'), (100, '١٠٠'), (1000, '١٠٠٠')], value: target, onChanged: (v) => setState(() => target = v)),
      const SizedBox(height: S.md),
      if (phrases.isNotEmpty) Text(phrases[phrase], textAlign: TextAlign.center, style: serifStyle.copyWith(fontSize: 28, color: C.primary)),
      Center(
        child: GestureDetector(
          onTap: _tap,
          child: SizedBox(
            width: 250,
            height: 250,
            child: Stack(alignment: Alignment.center, children: [
              SizedBox.expand(child: CircularProgressIndicator(value: progress, strokeWidth: 10, color: C.gold, backgroundColor: C.goldSoft)),
              Container(
                width: 210,
                height: 210,
                decoration: const BoxDecoration(gradient: LinearGradient(colors: G.primary), shape: BoxShape.circle, boxShadow: raisedShadow),
                alignment: Alignment.center,
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  // Each tap bumps the number (and a full round pops bigger).
                  TweenAnimationBuilder<double>(
                    key: ValueKey(count),
                    tween: Tween(begin: count > 0 && count % target == 0 ? 1.35 : 1.15, end: 1),
                    duration: const Duration(milliseconds: 260),
                    curve: Curves.easeOutBack,
                    builder: (_, s, child) => Transform.scale(scale: s, child: child),
                    child: Text(toAr(count), style: const TextStyle(color: Colors.white, fontSize: 56, fontWeight: FontWeight.w700)),
                  ),
                  Text('اضغط للتسبيح', style: const TextStyle(color: C.onPrimaryMuted, fontSize: 13)),
                ]),
              ),
            ]),
          ),
        ),
      ),
      Row(children: [
        Expanded(child: AppButton('تصفير', outline: true, icon: Icons.refresh_rounded, onPressed: () => setState(() => count = 0))),
      ]),
      Text('مجموع تسبيحاتك: ${toAr(total)}', textAlign: TextAlign.center, style: mutedStyle),
    ]);
  }
}
