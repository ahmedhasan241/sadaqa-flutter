import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../services/prayer.dart' show weekdays;
import '../services/quran_tools.dart';
import '../services/store.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../widgets/ui.dart';
import '../routes.dart';
import 'mushaf.dart';

/// «إحصائيات القراءة»: mushaf pages read per day (a page counts after ten seconds on screen; Store
/// pagesRead {date: [pages]}, 120 days), a daily goal (Store readGoal), the days-in-a-row streak,
/// the last seven days as bars and this month's total.
class ReadingStatsScreen extends StatefulWidget {
  const ReadingStatsScreen({super.key});
  @override
  State<ReadingStatsScreen> createState() => _ReadingStatsScreenState();
}

class _ReadingStatsScreenState extends State<ReadingStatsScreen> {
  Map<String, int>? perDay;
  int goal = 5;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final p = await QuranTools.pagesReadByDay();
    final g = await QuranTools.readGoal();
    if (!mounted) return;
    setState(() {
      perDay = p;
      goal = g;
    });
  }

  Future<void> _setGoal(int g) async {
    HapticFeedback.selectionClick();
    await Store.set('readGoal', g);
    setState(() => goal = g);
  }

  int _on(DateTime d) => perDay?[dateKey(d)] ?? 0;

  int get _streak {
    var d = DateTime.now();
    if (_on(d) == 0) d = d.subtract(const Duration(days: 1));
    var n = 0;
    while (_on(d) > 0) {
      n++;
      d = d.subtract(const Duration(days: 1));
    }
    return n;
  }

  @override
  Widget build(BuildContext context) {
    final p = perDay;
    if (p == null) return const LoadingPage();
    final now = DateTime.now();
    final today = _on(now);
    final month = [for (final e in p.entries) if (e.key.startsWith('${now.year}-${two(now.month)}')) e.value].fold(0, (a, b) => a + b);
    final all = p.values.fold(0, (a, b) => a + b);
    final week = [for (var i = 6; i >= 0; i--) now.subtract(Duration(days: i))];
    final top = [for (final d in week) _on(d)].fold(goal, (a, b) => b > a ? b : a);
    return AppPage(title: 'إحصائيات القراءة', children: [
      Container(
        padding: const EdgeInsets.all(S.lg),
        decoration: BoxDecoration(gradient: const LinearGradient(begin: Alignment.topRight, end: Alignment.bottomLeft, colors: G.primary), borderRadius: BorderRadius.circular(R.xl), boxShadow: raisedShadow),
        child: Row(children: [
          SizedBox(
            width: 92,
            height: 92,
            child: Stack(alignment: Alignment.center, children: [
              SizedBox.expand(
                child: TweenAnimationBuilder<double>(
                  tween: Tween(end: (today / goal).clamp(0.0, 1.0)),
                  duration: const Duration(milliseconds: 800),
                  curve: Curves.easeOutCubic,
                  builder: (_, v, _) => CircularProgressIndicator(value: v, strokeWidth: 8, strokeCap: StrokeCap.round, color: C.goldOnDark, backgroundColor: Colors.white12),
                ),
              ),
              Column(mainAxisSize: MainAxisSize.min, children: [
                Text(toAr(today), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 26, height: 1.1)),
                Text('من ${toAr(goal)}', style: const TextStyle(color: C.onPrimaryMuted, fontSize: 12)),
              ]),
            ]),
          ),
          const SizedBox(width: S.lg),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(today >= goal ? 'أتممت وردك اليوم' : 'وردك اليوم', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 20)),
              Text(today >= goal ? 'بارك الله فيك، زِد إن استطعت' : 'باقي ${arCount(goal - today, pagesN)}', style: const TextStyle(color: C.onPrimaryMuted, fontSize: 13.5)),
              const SizedBox(height: 6),
              Row(children: [
                Icon(Icons.local_fire_department_rounded, color: _streak > 0 ? const Color(0xFFFFA24A) : Colors.white38, size: 18),
                const SizedBox(width: 4),
                Text(_streak > 0 ? '${arCount(_streak, daysN)} متتالية' : 'اقرأ اليوم لتبدأ سلسلتك', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13)),
              ]),
            ]),
          ),
        ]),
      ),
      AppButton('اقرأ الآن', icon: Icons.menu_book_rounded, onPressed: () async {
        await go(context, const MushafScreen());
        _load();
      }),
      AppButton('خريطة قراءتي', icon: Icons.grid_view_rounded, outline: true, onPressed: () async {
        await go(context, routeFor('/reading-map')!);
        _load();
      }),
      const SectionTitle('آخر سبعة أيام'),
      AppCard(
        child: SizedBox(
          height: 150,
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            for (final (i, d) in week.indexed)
              Expanded(
                child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                  Text(_on(d) == 0 ? '' : toAr(_on(d)), style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12, color: _on(d) >= goal ? C.primary : C.muted)),
                  const SizedBox(height: 4),
                  TweenAnimationBuilder<double>(
                    tween: Tween(end: _on(d) / top),
                    duration: Duration(milliseconds: 500 + i * 70),
                    curve: Curves.easeOutCubic,
                    builder: (_, v, _) => Container(
                      width: 22,
                      height: 4 + 96 * v,
                      decoration: BoxDecoration(
                        color: _on(d) >= goal ? C.primary : (_on(d) > 0 ? C.gold : C.border),
                        borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  FittedBox(fit: BoxFit.scaleDown, child: Text(i == 6 ? 'اليوم' : weekdays[d.weekday % 7], maxLines: 1, style: mutedStyle.copyWith(fontSize: 11, fontWeight: i == 6 ? FontWeight.w800 : null))),
                ]),
              ),
          ]),
        ),
      ),
      Row(children: [
        Expanded(child: _Stat(value: toAr(month), label: 'صفحة هذا الشهر')),
        const SizedBox(width: S.md),
        Expanded(child: _Stat(value: toAr((all / 20).toStringAsFixed(all >= 200 ? 0 : 1)), label: 'جزءًا تقريبًا')),
        const SizedBox(width: S.md),
        Expanded(child: _Stat(value: toAr(_streak), label: 'أيام متتالية')),
      ]),
      const SectionTitle('وردك اليومي'),
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final g in const [2, 4, 5, 10, 20, 40])
              ChoiceChip(label: Text(arCount(g, pagesN)), selected: goal == g, onSelected: (_) => _setGoal(g)),
          ]),
          const SizedBox(height: S.sm),
          Text('عشرون صفحة كل يوم تختم القرآن في شهر، وأربع صفحات في خمسة أشهر. تُحسب الصفحة بعد بقائها أمامك عشر ثوانٍ.', style: mutedStyle.copyWith(fontSize: 12.5)),
        ]),
      ),
    ]);
  }
}

class _Stat extends StatelessWidget {
  final String value, label;
  const _Stat({required this.value, required this.label});
  @override
  Widget build(BuildContext context) => AppCard(
        padding: const EdgeInsets.symmetric(vertical: S.md, horizontal: S.sm),
        child: Column(children: [
          Text(value, style: TextStyle(fontWeight: FontWeight.w900, fontSize: 22, color: C.primary)),
          Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: mutedStyle.copyWith(fontSize: 12)),
        ]),
      );
}
