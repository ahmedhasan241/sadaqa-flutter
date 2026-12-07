import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../data/repo.dart';
import '../services/store.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../widgets/ui.dart';

String _day(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// Digital tasbih: tap the big circle; vibrates at the end of each round. The count of each dhikr
/// is kept when you leave, your own adhkar can be added, and the totals of today and of the last
/// week are shown. Stored in Store `tasbih2` (plus the old `tasbihTotal`).
class TasbihScreen extends StatefulWidget {
  const TasbihScreen({super.key});
  @override
  State<TasbihScreen> createState() => _TasbihScreenState();
}

class _TasbihScreenState extends State<TasbihScreen> {
  List<String> builtIn = [], custom = [];
  String phrase = '';
  int target = 33, total = 0;
  bool vibrate = true;
  Map<String, int> counts = {}; // current count per dhikr
  Map<String, int> days = {}; // tasbihat per day (yyyy-mm-dd)

  List<String> get phrases => [...builtIn, ...custom];
  int get count => counts[phrase] ?? 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final p = await Repo.tasbihPhrases();
    final t = (await Store.get<num>('tasbihTotal', 0)).toInt();
    final s = Map<String, dynamic>.from(await Store.get<Map>('tasbih2', {}));
    if (!mounted) return;
    setState(() {
      builtIn = p;
      total = t;
      custom = [for (final x in (s['custom'] as List?) ?? const []) x.toString()];
      counts = {for (final e in ((s['counts'] as Map?) ?? const {}).entries) e.key.toString(): (e.value as num).toInt()};
      days = {for (final e in ((s['days'] as Map?) ?? const {}).entries) e.key.toString(): (e.value as num).toInt()};
      target = (s['target'] as num?)?.toInt() ?? 33;
      vibrate = s['vibrate'] as bool? ?? true;
      phrase = phrases.contains(s['phrase']) ? s['phrase'] : (phrases.isEmpty ? '' : phrases.first);
    });
  }

  Future<void> _save() async {
    // Keep only the last 60 days of daily totals.
    final keep = (days.keys.toList()..sort()).reversed.take(60).toSet();
    days.removeWhere((k, _) => !keep.contains(k));
    await Store.set('tasbih2', {'custom': custom, 'counts': counts, 'days': days, 'target': target, 'vibrate': vibrate, 'phrase': phrase});
    await Store.set('tasbihTotal', total);
  }

  void _tap() {
    final today = _day(DateTime.now());
    setState(() {
      counts[phrase] = count + 1;
      days[today] = (days[today] ?? 0) + 1;
      total++;
    });
    if (vibrate) count % target == 0 ? HapticFeedback.heavyImpact() : HapticFeedback.selectionClick();
    _save();
  }

  Future<void> _addCustom() async {
    final ctl = TextEditingController();
    final text = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('أضف ذكرًا'),
        content: TextField(
          controller: ctl,
          autofocus: true,
          maxLength: 80,
          decoration: const InputDecoration(hintText: 'مثال: سبحان الله العظيم'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(c, ctl.text.trim()), child: const Text('إضافة')),
        ],
      ),
    );
    if (text == null || text.isEmpty || phrases.contains(text)) return;
    setState(() {
      custom.add(text);
      phrase = text;
    });
    _save();
  }

  Future<void> _removeCustom(String p) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('حذف هذا الذكر؟'),
        content: Text(p),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('حذف')),
        ],
      ),
    );
    if (ok != true) return;
    setState(() {
      custom.remove(p);
      counts.remove(p);
      if (phrase == p) phrase = phrases.isEmpty ? '' : phrases.first;
    });
    _save();
  }

  Future<void> _customTarget() async {
    final ctl = TextEditingController();
    final n = await showDialog<int>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('عدد مخصص'),
        content: TextField(
          controller: ctl,
          autofocus: true,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(hintText: 'مثال: ٧٠'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(c, int.tryParse(fromAr(ctl.text.trim()))), child: const Text('حفظ')),
        ],
      ),
    );
    if (n == null || n < 1 || n > 100000) return;
    setState(() => target = n);
    _save();
  }

  @override
  Widget build(BuildContext context) {
    final progress = (count % target) / target;
    final rounds = count ~/ target;
    final now = DateTime.now();
    final week = [for (var i = 6; i >= 0; i--) now.subtract(Duration(days: i))];
    final weekMax = week.map((d) => days[_day(d)] ?? 0).fold<int>(1, (a, b) => b > a ? b : a);
    final today = days[_day(now)] ?? 0;
    const presets = [33, 100, 1000];
    return AppPage(
      title: 'المسبحة',
      actions: [
        IconButton(
          tooltip: vibrate ? 'إيقاف الاهتزاز' : 'تشغيل الاهتزاز',
          onPressed: () {
            setState(() => vibrate = !vibrate);
            _save();
          },
          icon: Icon(vibrate ? Icons.vibration_rounded : Icons.mobile_off_rounded),
        ),
      ],
      children: [
        if (phrases.isNotEmpty)
          SizedBox(
            height: 38,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 6),
                  child: ActionChip(
                    avatar: Icon(Icons.add_rounded, size: 18, color: C.primary),
                    label: Text(
                      'ذكر جديد',
                      style: TextStyle(color: C.primary, fontWeight: FontWeight.w700, fontSize: 13),
                    ),
                    backgroundColor: C.primarySoft,
                    side: BorderSide.none,
                    shape: const StadiumBorder(),
                    onPressed: _addCustom,
                  ),
                ),
                for (final p in phrases)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(end: 6),
                    child: GestureDetector(
                      onLongPress: custom.contains(p) ? () => _removeCustom(p) : null,
                      child: ChoiceChip(
                        label: Text(
                          p,
                          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: p == phrase ? Colors.white : C.text),
                        ),
                        selected: p == phrase,
                        showCheckmark: false,
                        selectedColor: C.primaryFill,
                        backgroundColor: C.card,
                        side: BorderSide(color: p == phrase ? C.primary : C.border),
                        shape: const StadiumBorder(),
                        onSelected: (_) {
                          setState(() => phrase = p);
                          _save();
                        },
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ChipBar<int>(
          items: [for (final p in presets) (p, toAr(p)), (presets.contains(target) ? -1 : target, presets.contains(target) ? 'عدد مخصص' : 'مخصص: ${toAr(target)}')],
          value: target,
          onChanged: (v) {
            if (v == -1 || !presets.contains(v)) {
              _customTarget();
              return;
            }
            setState(() => target = v);
            _save();
          },
        ),
        if (phrase.isNotEmpty)
          Text(
            phrase,
            textAlign: TextAlign.center,
            style: serifStyle.copyWith(fontSize: 28, color: C.primary),
          ),
        Center(
          child: GestureDetector(
            onTap: _tap,
            child: SizedBox(
              width: 260,
              height: 260,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  SizedBox.expand(
                    child: TweenAnimationBuilder<double>(
                      tween: Tween(end: progress),
                      duration: const Duration(milliseconds: 180),
                      builder: (_, v, _) => CircularProgressIndicator(value: v, strokeWidth: 10, strokeCap: StrokeCap.round, color: C.gold, backgroundColor: C.goldSoft),
                    ),
                  ),
                  Container(
                    width: 216,
                    height: 216,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(colors: G.primary),
                      shape: BoxShape.circle,
                      boxShadow: C.dark ? null : raisedShadow,
                    ),
                    alignment: Alignment.center,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // Each tap bumps the number (and a full round pops bigger).
                        TweenAnimationBuilder<double>(
                          key: ValueKey(count),
                          tween: Tween(begin: count > 0 && count % target == 0 ? 1.35 : 1.15, end: 1),
                          duration: const Duration(milliseconds: 260),
                          curve: Curves.easeOutBack,
                          builder: (_, s, child) => Transform.scale(scale: s, child: child),
                          child: Text(
                            toAr(count % target == 0 && count > 0 ? target : count % target),
                            style: const TextStyle(color: Colors.white, fontSize: 58, fontWeight: FontWeight.w700),
                          ),
                        ),
                        Text(
                          rounds > 0 ? 'الدورة ${toAr(rounds + (count % target == 0 ? 0 : 1))}، المجموع ${toAr(count)}' : 'اضغط للتسبيح',
                          style: const TextStyle(color: C.onPrimaryMuted, fontSize: 13),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        AppButton(
          'تصفير هذا الذكر',
          outline: true,
          icon: Icons.refresh_rounded,
          onPressed: () {
            setState(() => counts[phrase] = 0);
            _save();
          },
        ),
        AppCard(
          padding: const EdgeInsets.all(S.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(child: _stat(today, 'اليوم')),
                  Expanded(child: _stat(week.fold<int>(0, (n, d) => n + (days[_day(d)] ?? 0)), 'آخر ٧ أيام')),
                  Expanded(child: _stat(total, 'منذ البداية')),
                ],
              ),
              const SizedBox(height: S.md),
              SizedBox(
                height: 80,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    for (final d in week)
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            Container(
                              height: 4 + 50 * (days[_day(d)] ?? 0) / weekMax,
                              margin: const EdgeInsets.symmetric(horizontal: 6),
                              decoration: BoxDecoration(
                                color: _day(d) == _day(now) ? C.gold : C.primary.withValues(alpha: 0.75),
                                borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(const ['اث', 'ثل', 'أر', 'خم', 'جم', 'سب', 'أح'][d.weekday - 1], style: mutedStyle.copyWith(fontSize: 11)),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Text(
          'اضغط مطولًا على ذكر أضفته لحذفه. «أَحَبُّ الْكَلَامِ إِلَى اللَّهِ أَرْبَعٌ: سُبْحَانَ اللَّهِ، وَالْحَمْدُ لِلَّهِ، وَلَا إِلَهَ إِلَّا اللَّهُ، وَاللَّهُ أَكْبَرُ» رواه مسلم',
          textAlign: TextAlign.center,
          style: mutedStyle.copyWith(fontSize: 12),
        ),
      ],
    );
  }

  Widget _stat(int n, String label) => Column(
    children: [
      Text(
        toAr(n),
        style: TextStyle(fontWeight: FontWeight.w800, fontSize: 20, color: C.primary),
      ),
      Text(label, style: mutedStyle.copyWith(fontSize: 12)),
    ],
  );
}
