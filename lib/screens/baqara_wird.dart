import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../routes.dart';
import '../services/notify.dart';
import '../services/prayer.dart';
import '../services/schedule.dart' show baqaraPortions;
import '../services/settings.dart';
import '../services/store.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../widgets/motion.dart';
import '../widgets/ui.dart';
import 'mushaf.dart';

/// «ورد البقرة اليومي»: the whole of Surat al-Baqarah every day, in five portions of the Madinah
/// mushaf (pages 2–49: 10, 10, 10, 9, 9 pages), one after each prayer. Ticks in Store `baqaraWird`
/// {date: [0..4]}; days read in full in `baqaraDays`. Optional reminders after each prayer
/// (NotifySettings.baqara).

const baqaraParts = baqaraPortions;

class BaqaraWirdScreen extends StatefulWidget {
  const BaqaraWirdScreen({super.key});
  @override
  State<BaqaraWirdScreen> createState() => _BaqaraWirdScreenState();
}

class _BaqaraWirdScreenState extends State<BaqaraWirdScreen> {
  Map<String, dynamic> log = {};
  List<String> days = [];
  Map<String, DateTime> times = {};
  bool remind = false;
  int burst = 0;

  @override
  void initState() {
    super.initState();
    Future.wait([Store.get<Map>('baqaraWird', {}), Store.get<List>('baqaraDays', []), NotifySettings.load()]).then((v) {
      if (!mounted) return;
      setState(() {
        log = Map<String, dynamic>.from(v[0] as Map);
        days = [for (final x in v[1] as List) '$x'];
        remind = (v[2] as NotifySettings).baqara;
      });
    });
    Prayer.days(1).then((d) => mounted && d.isNotEmpty ? setState(() => times = d.first.t) : null).catchError((_) => null);
  }

  Set<int> get done => {for (final x in (log[dateKey()] as List?) ?? const []) (x as num).toInt()};

  /// The portion due now: the one after the latest prayer whose time has come.
  int get current {
    final now = DateTime.now();
    var c = 0;
    for (final (i, p) in baqaraParts.indexed) {
      if (times[p.$1] != null && !times[p.$1]!.isAfter(now)) c = i;
    }
    return c;
  }

  Future<void> _toggle(int i) async {
    final set = done, key = dateKey();
    final added = !set.contains(i);
    added ? set.add(i) : set.remove(i);
    HapticFeedback.selectionClick();
    setState(() {
      log[key] = set.toList()..sort();
      if (added) burst++;
    });
    final keys = log.keys.toList()..sort();
    for (final k in keys.take((keys.length - 400).clamp(0, keys.length))) {
      log.remove(k);
    }
    await Store.set('baqaraWird', log);
    if (set.length == baqaraParts.length && !days.contains(key)) {
      setState(() => days = [...days, key]);
      await Store.set('baqaraDays', days);
      if (!mounted) return;
      HapticFeedback.mediumImpact();
      await showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          icon: Pop(child: Icon(Icons.auto_awesome_rounded, color: C.gold, size: 48)),
          title: const Text('أتممت سورة البقرة اليوم'),
          content: const Text('«اقرءوا سورة البقرة، فإن أخذها بركة، وتركها حسرة» — تقبّل الله منك.', textAlign: TextAlign.center),
          actions: [FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('الحمد لله'))],
        ),
      );
    }
  }

  Future<void> _setRemind(bool v) async {
    final s = await NotifySettings.load();
    s.baqara = v;
    await s.save();
    setState(() => remind = v);
    Notify.sync();
  }

  int get _streak {
    final set = days.toSet();
    var d = DateTime.now();
    if (!set.contains(dateKey(d))) d = d.subtract(const Duration(days: 1));
    var n = 0;
    while (set.contains(dateKey(d))) {
      n++;
      d = d.subtract(const Duration(days: 1));
    }
    return n;
  }

  @override
  Widget build(BuildContext context) {
    final d = done, cur = current;
    return AppPage(title: 'ورد البقرة اليومي', children: [
      Container(
        padding: const EdgeInsets.all(S.lg),
        decoration: BoxDecoration(gradient: const LinearGradient(begin: Alignment.topRight, end: Alignment.bottomLeft, colors: G.primary), borderRadius: BorderRadius.circular(R.xl), boxShadow: raisedShadow),
        child: Row(children: [
          SizedBox(
            width: 84,
            height: 84,
            child: Stack(alignment: Alignment.center, children: [
              SizedBox.expand(
                child: TweenAnimationBuilder<double>(
                  tween: Tween(end: d.length / baqaraParts.length),
                  duration: const Duration(milliseconds: 700),
                  curve: Curves.easeOutCubic,
                  builder: (_, v, _) => CircularProgressIndicator(value: v, strokeWidth: 7, strokeCap: StrokeCap.round, color: C.goldOnDark, backgroundColor: Colors.white12),
                ),
              ),
              Text('${toAr(d.length)}/٥', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 22)),
              Celebration(trigger: burst, count: 14, spread: 80),
            ]),
          ),
          const SizedBox(width: S.lg),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('سورة البقرة كل يوم', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 20)),
              const Text('خمسة أجزاء، جزء بعد كل صلاة', style: TextStyle(color: C.onPrimaryMuted, fontSize: 13.5)),
              const SizedBox(height: 6),
              Row(children: [
                Icon(Icons.local_fire_department_rounded, color: _streak > 0 ? const Color(0xFFFFA24A) : Colors.white38, size: 18),
                const SizedBox(width: 4),
                Text(_streak > 0 ? '${arCount(_streak, daysN)} متتالية' : 'أتمّها اليوم لتبدأ سلسلتك', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13)),
              ]),
            ]),
          ),
        ]),
      ),
      for (final (i, (prayer, from, to, a1, a2)) in baqaraParts.indexed)
        FadeIn(
          index: i,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 300),
            padding: const EdgeInsets.all(S.md),
            decoration: BoxDecoration(
              color: d.contains(i) ? Color.alphaBlend(C.primary.withValues(alpha: 0.1), C.card) : C.card,
              borderRadius: BorderRadius.circular(R.lg),
              border: Border.all(color: d.contains(i) ? C.primary : (i == cur ? C.gold : C.border), width: d.contains(i) || i == cur ? 2 : 1),
              boxShadow: cardShadow,
            ),
            child: Row(children: [
              PressScale(
                onTap: () => _toggle(i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 300),
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(color: d.contains(i) ? C.primaryFill : C.primarySoft, shape: BoxShape.circle),
                  child: Icon(d.contains(i) ? Icons.check_rounded : Icons.menu_book_rounded, color: d.contains(i) ? Colors.white : C.primary),
                ),
              ),
              const SizedBox(width: S.md),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Text('بعد ${prayerNames[prayer]}', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16.5)),
                    if (i == cur && !d.contains(i)) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
                        decoration: BoxDecoration(color: C.goldSoft, borderRadius: BorderRadius.circular(99)),
                        child: Text('الآن', style: TextStyle(color: C.gold, fontWeight: FontWeight.w900, fontSize: 11.5)),
                      ),
                    ],
                  ]),
                  Text('الآيات ${toAr(a1)}–${toAr(a2)} · الصفحات ${toAr(from)}–${toAr(to)}', maxLines: 1, style: mutedStyle.copyWith(fontSize: 12.5)),
                ]),
              ),
              TextButton.icon(
                onPressed: () => go(context, MushafScreen(page: from)),
                icon: const Icon(Icons.chevron_right_rounded),
                label: const Text('اقرأ'),
              ),
            ]),
          ),
        ),
      Text('اقرأ الجزء ثم اضغط الدائرة لتسجيله', textAlign: TextAlign.center, style: mutedStyle.copyWith(fontSize: 12.5)),
      AppCard(
        padding: const EdgeInsets.symmetric(horizontal: S.md, vertical: 4),
        child: SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: remind,
          onChanged: _setRemind,
          title: const Text('ذكّرني بعد كل صلاة', style: TextStyle(fontWeight: FontWeight.w800)),
          subtitle: Text('تنبيه بالجزء بعد الأذان بنصف ساعة', style: mutedStyle.copyWith(fontSize: 12.5)),
        ),
      ),
      Container(
        padding: const EdgeInsets.all(S.md),
        decoration: BoxDecoration(color: C.goldSoft, borderRadius: BorderRadius.circular(R.lg)),
        child: Text(
          'قال رسول الله ﷺ: «اقرءوا سورة البقرة، فإن أخذها بركة، وتركها حسرة، ولا تستطيعها البطلة» (رواه مسلم ٨٠٤)، وقال: «لا تجعلوا بيوتكم مقابر، إن الشيطان ينفر من البيت الذي تُقرأ فيه سورة البقرة» (رواه مسلم ٧٨٠).',
          style: TextStyle(fontSize: 13.5, height: 1.85, color: C.text),
        ),
      ),
      TextButton(onPressed: () => go(context, routeFor('/surah-virtues')!), child: const Text('فضائل السور')),
    ]);
  }
}
