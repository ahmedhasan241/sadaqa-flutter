import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../services/prayer.dart';
import '../services/store.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../widgets/kids_ui.dart';
import '../widgets/motion.dart';
import '../widgets/ui.dart';

/// Two small daily habits for children:
/// «صلواتي الخمس» — tick each prayer prayed today (Store kidsPrayers {date: [ids]});
/// a day with all five earns a star.
/// «أذكاري الصغيرة» — short, authentic morning and evening adhkar with tap counters
/// (Store kidsAzkar {date: ['m','e']}); each finished session earns a star.

const _prayers = <(String, String, IconData, Color)>[
  ('Fajr', 'الفجر', Icons.wb_twilight_rounded, Color(0xFF6F8FD8)),
  ('Dhuhr', 'الظهر', Icons.wb_sunny_rounded, Color(0xFFF2A14A)),
  ('Asr', 'العصر', Icons.light_mode_rounded, Color(0xFFE0893A)),
  ('Maghrib', 'المغرب', Icons.nights_stay_rounded, Color(0xFFD45D79)),
  ('Isha', 'العشاء', Icons.bedtime_rounded, Color(0xFF5468C4)),
];

/// Stars from these habits: complete prayer days + finished adhkar sessions + full bedtime nights
/// (Store `kidsBedtimeDays`, kept by «قبل النوم مع نور»).
Future<int> kidsHabitStars() async {
  final p = await Store.get<Map>('kidsPrayers', {});
  final a = await Store.get<Map>('kidsAzkar', {});
  final nights = await Store.get<List>('kidsBedtimeDays', []);
  final full = p.values.where((v) => (v as List).length >= _prayers.length).length;
  final sessions = a.values.fold<int>(0, (n, v) => n + (v as List).length);
  return full + sessions + nights.length;
}

/// Stars are counted from these logs, so they keep years of days (a few bytes each); keeping only
/// 60 days made old stars — and levels and stickers — disappear.
Map<String, dynamic> _trim(Map<String, dynamic> m) {
  final keys = m.keys.toList()..sort();
  for (final k in keys.take((keys.length - 3650).clamp(0, keys.length))) {
    m.remove(k);
  }
  return m;
}

class KidsPrayersScreen extends StatefulWidget {
  const KidsPrayersScreen({super.key});
  @override
  State<KidsPrayersScreen> createState() => _KidsPrayersScreenState();
}

class _KidsPrayersScreenState extends State<KidsPrayersScreen> {
  Map<String, dynamic> log = {};
  Map<String, DateTime> times = {};
  int burst = 0;

  @override
  void initState() {
    super.initState();
    Store.get<Map>('kidsPrayers', {}).then((v) => mounted ? setState(() => log = Map<String, dynamic>.from(v)) : null);
    Prayer.days(1).then((d) => mounted && d.isNotEmpty ? setState(() => times = d.first.t) : null).catchError((_) => null);
  }

  Set<String> _of(String day) => {for (final x in (log[day] as List?) ?? const []) '$x'};

  Future<void> _toggle(String id) async {
    final key = dateKey();
    final set = _of(key);
    final was = set.length;
    set.contains(id) ? set.remove(id) : set.add(id);
    HapticFeedback.selectionClick();
    setState(() {
      log[key] = set.toList();
      if (set.length > was) burst++;
    });
    await Store.set('kidsPrayers', _trim(log));
    if (set.length == _prayers.length && was < _prayers.length && mounted) {
      await celebrate(context, title: 'صلّيتَ الصلوات الخمس! 🕌', message: 'ما شاء الله! الصلاة نور، وأخذتَ نجمة اليوم.', stars: 1);
    }
  }

  @override
  Widget build(BuildContext context) {
    final today = _of(dateKey());
    final now = DateTime.now();
    final week = [for (var i = 6; i >= 0; i--) DateTime(now.year, now.month, now.day - i)];
    const dayNames = ['ن', 'ث', 'ر', 'خ', 'ج', 'س', 'ح'];
    return AppPage(title: 'صلواتي الخمس', children: [
      KidsHello(today.length == _prayers.length ? 'صلّيتَ كل صلواتك اليوم، أنا فخور بك! 🌟' : 'اضغط على كل صلاة بعد أن تصلّيها، ولنملأ اليوم بالنجوم!', mood: today.length == _prayers.length ? NoorMood.cheer : NoorMood.happy),
      for (final (i, (id, name, icon, color)) in _prayers.indexed)
        FadeIn(
          index: i,
          child: PressScale(
            onTap: () => _toggle(id),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              padding: const EdgeInsets.symmetric(horizontal: S.md, vertical: S.sm + 2),
              decoration: BoxDecoration(
                color: today.contains(id) ? color : C.card,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: today.contains(id) ? color : C.border, width: 2),
                boxShadow: today.contains(id) ? [BoxShadow(color: color.withValues(alpha: 0.4), blurRadius: 12, offset: const Offset(0, 5))] : cardShadow,
              ),
              child: Row(children: [
                Stack(clipBehavior: Clip.none, children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 300),
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(color: today.contains(id) ? Colors.white : color.withValues(alpha: 0.15), shape: BoxShape.circle),
                    child: Icon(icon, color: color, size: 28),
                  ),
                  Celebration(trigger: today.contains(id) ? 1 : 0, count: 10, spread: 56),
                ]),
                const SizedBox(width: S.md),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(name, style: TextStyle(fontWeight: FontWeight.w900, fontSize: 20, color: today.contains(id) ? Colors.white : C.text)),
                    if (times[id] != null) Text(clock(times[id]!), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, color: today.contains(id) ? Colors.white70 : C.muted)),
                  ]),
                ),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 300),
                  transitionBuilder: (c, a) => ScaleTransition(scale: CurvedAnimation(parent: a, curve: Curves.elasticOut), child: c),
                  child: today.contains(id)
                      ? const Icon(Icons.star_rounded, key: ValueKey('on'), color: Color(0xFFFFE08A), size: 36)
                      : Icon(Icons.radio_button_unchecked_rounded, key: const ValueKey('off'), color: C.border, size: 32),
                ),
              ]),
            ),
          ),
        ),
      // This week: one column per day, one dot per prayer.
      AppCard(
        padding: const EdgeInsets.all(S.md),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('أسبوعي', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16, color: C.text)),
          const SizedBox(height: S.sm),
          Row(children: [
            for (final d in week)
              Expanded(
                child: Column(children: [
                  for (final (id, _, _, color) in _prayers)
                    Container(
                      width: 14,
                      height: 14,
                      margin: const EdgeInsets.symmetric(vertical: 2),
                      decoration: BoxDecoration(color: _of(dateKey(d)).contains(id) ? color : C.border.withValues(alpha: 0.6), shape: BoxShape.circle),
                    ),
                  const SizedBox(height: 4),
                  Text(dayNames[d.weekday - 1], style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5, color: dateKey(d) == dateKey() ? C.primary : C.muted)),
                  if (_of(dateKey(d)).length == _prayers.length) const Icon(Icons.star_rounded, color: Color(0xFFF2B01E), size: 16) else const SizedBox(height: 16),
                ]),
              ),
          ]),
        ]),
      ),
      Container(
        padding: const EdgeInsets.all(S.md),
        decoration: BoxDecoration(color: C.goldSoft, borderRadius: BorderRadius.circular(R.lg)),
        child: Text('للوالدين: قال النبي ﷺ: «مُرُوا أولادكم بالصلاة وهم أبناء سبع سنين» (رواه أبو داود). شجّعوه بلطف، وافرحوا معه بكل نجمة.', style: TextStyle(fontSize: 13.5, height: 1.8, color: C.text)),
      ),
    ]);
  }
}

// ───────────────────────── Little adhkar ─────────────────────────

/// (text, how many times, a simple meaning, morning only / evening only / both)
const _azkar = <(String, int, String, String)>[
  ('سورة الإخلاص والفلق والناس', 3, 'نقرأ «قل هو الله أحد» و«قل أعوذ برب الفلق» و«قل أعوذ برب الناس» فتحفظنا من كل شيء.', 'both'),
  ('بسم الله الذي لا يضرّ مع اسمه شيء في الأرض ولا في السماء، وهو السميع العليم', 3, 'مع اسم الله لا يضرّنا شيء بإذنه.', 'both'),
  ('رضيتُ بالله ربًّا، وبالإسلام دينًا، وبمحمد ﷺ نبيًّا', 3, 'أنا سعيد أن الله ربي، والإسلام ديني، ومحمدًا ﷺ نبيي.', 'both'),
  ('اللهم بك أصبحنا، وبك أمسينا، وبك نحيا، وبك نموت، وإليك النشور', 1, 'يا الله، بفضلك جاء الصباح ونحن بخير.', 'm'),
  ('اللهم بك أمسينا، وبك أصبحنا، وبك نحيا، وبك نموت، وإليك المصير', 1, 'يا الله، بفضلك جاء المساء ونحن بخير.', 'e'),
  ('أعوذ بكلمات الله التامّات من شرّ ما خلق', 3, 'نستعيذ بالله من كل شيء يؤذينا.', 'e'),
  ('سبحان الله وبحمده', 100, 'كلمة خفيفة يحبها الله، ومن قالها مئة مرة حُطّت خطاياه.', 'both'),
];

class KidsAzkarScreen extends StatefulWidget {
  const KidsAzkarScreen({super.key});
  @override
  State<KidsAzkarScreen> createState() => _KidsAzkarScreenState();
}

class _KidsAzkarScreenState extends State<KidsAzkarScreen> {
  late String when = DateTime.now().hour < 14 ? 'm' : 'e';
  Map<String, int> counts = {};
  Map<String, dynamic> log = {};

  @override
  void initState() {
    super.initState();
    Store.get<Map>('kidsAzkar', {}).then((v) => mounted ? setState(() => log = Map<String, dynamic>.from(v)) : null);
  }

  List<(String, int, String, String)> get list => [for (final z in _azkar) if (z.$4 == 'both' || z.$4 == when) z];
  bool get finishedToday => ((log[dateKey()] as List?) ?? const []).contains(when);

  Future<void> _tap((String, int, String, String) z) async {
    final key = '$when:${z.$1}';
    final c = counts[key] ?? 0;
    if (c >= z.$2) return;
    HapticFeedback.selectionClick();
    setState(() => counts[key] = c + 1);
    if (list.every((x) => (counts['$when:${x.$1}'] ?? 0) >= x.$2) && !finishedToday) {
      HapticFeedback.mediumImpact();
      final day = [for (final x in (log[dateKey()] as List?) ?? const []) '$x', when];
      setState(() => log[dateKey()] = day);
      await Store.set('kidsAzkar', _trim(log));
      if (!mounted) return;
      await celebrate(context, title: when == 'm' ? 'أتممتَ أذكار الصباح! ☀️' : 'أتممتَ أذكار المساء! 🌙', message: 'حفظك الله يا بطل، وأخذتَ نجمة.', stars: 1);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppPage(title: 'أذكاري الصغيرة', children: [
      ChipBar<String>(items: const [('m', 'أذكار الصباح ☀️'), ('e', 'أذكار المساء 🌙')], value: when, onChanged: (v) => setState(() => when = v)),
      KidsHello(finishedToday ? 'قلتَ أذكارك، فأنت في حفظ الله! 🤲' : 'اضغط على الزر بعد كل مرة تقول فيها الذِّكر.', mood: finishedToday ? NoorMood.cheer : NoorMood.happy),
      for (final (i, z) in list.indexed) FadeIn(index: i, child: _ZikrCard(z: z, count: counts['$when:${z.$1}'] ?? 0, onTap: () => _tap(z))),
    ]);
  }
}

class _ZikrCard extends StatelessWidget {
  final (String, int, String, String) z;
  final int count;
  final VoidCallback onTap;
  const _ZikrCard({required this.z, required this.count, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final (text, n, meaning, _) = z;
    final done = count >= n;
    const green = Color(0xFF3FA37A);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 350),
      padding: const EdgeInsets.all(S.md),
      decoration: BoxDecoration(
        color: done ? Color.alphaBlend(green.withValues(alpha: C.dark ? 0.2 : 0.1), C.card) : C.card,
        borderRadius: BorderRadius.circular(R.xl),
        border: Border.all(color: done ? green : C.border, width: done ? 2 : 1),
        boxShadow: cardShadow,
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(text, textAlign: TextAlign.center, style: serifStyle.copyWith(fontSize: 21, height: 1.8)),
        const SizedBox(height: 4),
        Text(meaning, textAlign: TextAlign.center, style: TextStyle(fontSize: 13.5, height: 1.7, color: C.muted)),
        const SizedBox(height: S.sm),
        Center(
          child: Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
            PressScale(
              scale: 0.9,
              onTap: onTap,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                padding: const EdgeInsets.symmetric(horizontal: S.lg, vertical: 10),
                decoration: BoxDecoration(color: kidFace(done ? green : const Color(0xFFF2A14A)), borderRadius: BorderRadius.circular(99), boxShadow: [BoxShadow(color: Color.lerp(done ? green : const Color(0xFFF2A14A), Colors.black, 0.25)!, offset: const Offset(0, 4))]),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(done ? Icons.check_rounded : Icons.touch_app_rounded, color: Colors.white, size: 22),
                  const SizedBox(width: 6),
                  Text(done ? 'تمّ' : '${toAr(count)} / ${toAr(n)}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 17)),
                ]),
              ),
            ),
            Celebration(trigger: done ? 1 : 0, count: 14, spread: 90),
          ]),
        ),
      ]),
    );
  }
}
