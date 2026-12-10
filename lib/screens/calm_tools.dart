import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../data/repo.dart';
import '../services/prayer.dart' show gregMonths, weekdays;
import '../services/store.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../widgets/ui.dart';

// v1.55.0: «لحظة سكينة» (slow breathing with a short dhikr from the app's own list) and «نِعَم اليوم»
// (three blessings a day, written by the user). Neither adds new religious text.

// ───────────────────────────── لحظة سكينة ─────────────────────────────

/// One breath: in for 4 s, hold for 2 s, out for 6 s.
const breathIn = 4000, breathHold = 2000, breathOut = 6000;
const breathCycle = breathIn + breathHold + breathOut;
const calmMinutes = [1, 3, 5];

/// Where [ms] (since the start) falls in the breath: the step's name, how far through it (0..1),
/// how big the circle is (0..1), and which breath this is (0-based).
({String step, double t, double size, int breath}) calmPhase(int ms) {
  final breath = ms ~/ breathCycle;
  final at = ms % breathCycle;
  if (at < breathIn) {
    final t = at / breathIn;
    return (step: 'شهيق', t: t, size: t, breath: breath);
  }
  if (at < breathIn + breathHold) {
    return (step: 'احبس نفسك', t: (at - breathIn) / breathHold, size: 1, breath: breath);
  }
  final t = (at - breathIn - breathHold) / breathOut;
  return (step: 'زفير', t: t, size: 1 - t, breath: breath);
}

/// Sessions and minutes kept under 'calmLog' ({date: {n, m}}).
({int sessions, int minutes, int days}) calmTotals(Map<String, dynamic> log) {
  var n = 0, m = 0;
  for (final v in log.values) {
    n += ((v as Map)['n'] as num? ?? 0).toInt();
    m += (v['m'] as num? ?? 0).toInt();
  }
  return (sessions: n, minutes: m, days: log.length);
}

Map<String, dynamic> addCalm(Map<String, dynamic> log, String day, int minutes) {
  final was = (log[day] as Map?) ?? const {};
  return {
    ...log,
    day: {'n': ((was['n'] as num?) ?? 0).toInt() + 1, 'm': ((was['m'] as num?) ?? 0).toInt() + minutes},
  };
}

class CalmScreen extends StatefulWidget {
  const CalmScreen({super.key});
  @override
  State<CalmScreen> createState() => _CalmScreenState();
}

class _CalmScreenState extends State<CalmScreen> with SingleTickerProviderStateMixin {
  Map<String, dynamic>? log;
  List<String> phrases = const [];
  int minutes = 1;
  late final AnimationController c = AnimationController(vsync: this);
  String? lastStep;
  bool finished = false;

  @override
  void initState() {
    super.initState();
    c.addListener(_tick);
    c.addStatusListener((s) {
      if (s == AnimationStatus.completed) _finish();
    });
    _load();
  }

  Future<void> _load() async {
    final l = await Store.get<Map<String, dynamic>>('calmLog', {});
    final p = await Repo.tasbihPhrases();
    final m = await Store.get<int>('calmMinutes', 1);
    if (mounted) setState(() => (log = l, phrases = p, minutes = calmMinutes.contains(m) ? m : 1));
  }

  int get _ms => (c.value * minutes * 60000).round();

  void _tick() {
    final step = calmPhase(_ms).step;
    if (step != lastStep) {
      lastStep = step;
      if (c.isAnimating) HapticFeedback.selectionClick();
    }
  }

  void _start() {
    setState(() => finished = false);
    lastStep = null;
    c.duration = Duration(minutes: minutes);
    c.forward(from: 0);
  }

  void _stop() {
    c.stop();
    c.value = 0;
    setState(() {});
  }

  Future<void> _finish() async {
    HapticFeedback.mediumImpact();
    final l = addCalm(log ?? {}, dateKey(), minutes);
    await Store.set('calmLog', l);
    if (mounted) setState(() => (log = l, finished = true));
    c.value = 0;
  }

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = log;
    if (l == null) return const LoadingPage(title: 'لحظة سكينة');
    final totals = calmTotals(l);
    final running = c.isAnimating;
    return AppPage(title: 'لحظة سكينة', children: [
      HeroBanner(
        colors: G.sky,
        icon: Icons.spa_rounded,
        kicker: 'تنفّس بهدوء واذكر الله',
        title: 'لحظة سكينة',
        subtitle: 'شهيق ٤ ثوانٍ، ثم احبس نفسك ثانيتين، ثم زفير ٦ ثوانٍ، مع ذكر يتغيّر كل نَفَس',
        stats: [(totals.sessions, 'جلسة'), (totals.minutes, 'دقيقة'), (totals.days, 'يوم')],
      ),
      AppCard(
        child: AnimatedBuilder(
          animation: c,
          builder: (_, _) {
            final p = calmPhase(_ms);
            final phrase = phrases.isEmpty ? '' : phrases[p.breath % phrases.length];
            final left = running ? Duration(milliseconds: minutes * 60000 - _ms) : Duration(minutes: minutes);
            return Column(children: [
              SizedBox(
                height: 250,
                child: Center(child: _Breath(size: running ? p.size : 0.35)),
              ),
              // Below the circle, not on it: a small circle would leave white words on the pale halo.
              Text(running ? p.step : 'ابدأ حين تكون مستعدًّا', textAlign: TextAlign.center, style: TextStyle(color: C.sky, fontWeight: FontWeight.w800, fontSize: 18)),
              SizedBox(
                height: 40,
                child: running ? Text(phrase, textAlign: TextAlign.center, style: TextStyle(color: C.text, fontFamily: F.quran, fontSize: 22, height: 1.6)) : null,
              ),
              Text(
                running ? 'باقٍ ${toAr(left.inMinutes)}:${toAr(left.inSeconds % 60).padLeft(2, '٠')}' : (finished ? 'تمّت جلستك، تقبّل الله' : arCount(minutes, minutesN)),
                style: TextStyle(color: C.muted, fontSize: 14),
              ),
            ]);
          },
        ),
      ),
      if (!running)
        ChipBar<int>(
          items: [for (final m in calmMinutes) (m, arCount(m, minutesN))],
          value: minutes,
          onChanged: (m) {
            setState(() => minutes = m);
            Store.set('calmMinutes', m);
          },
        ),
      running
          ? AppButton('إيقاف', icon: Icons.stop_rounded, outline: true, onPressed: _stop)
          : AppButton(finished ? 'جلسة أخرى' : 'ابدأ', icon: Icons.play_arrow_rounded, onPressed: _start),
      Text(
        'الأذكار من قائمة المسبحة في التطبيق. تهتزّ الشاشة هزّة خفيفة عند كل انتقال، فيمكنك أن تغمض عينيك.',
        style: TextStyle(color: C.muted, fontSize: 12.5, height: 1.7),
      ),
    ]);
  }
}

class _Breath extends StatelessWidget {
  final double size;
  const _Breath({required this.size});

  @override
  Widget build(BuildContext context) {
    final d = 110 + 120 * Curves.easeInOut.transform(size.clamp(0.0, 1.0));
    return Stack(alignment: Alignment.center, children: [
      Container(width: 240, height: 240, decoration: BoxDecoration(shape: BoxShape.circle, color: C.skySoft)),
      Container(
        width: d,
        height: d,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: LinearGradient(colors: G.sky, begin: Alignment.topRight, end: Alignment.bottomLeft),
          boxShadow: [BoxShadow(color: G.sky.first.withValues(alpha: 0.25), blurRadius: 24 * math.max(size, 0.2))],
        ),
      ),
      Icon(Icons.spa_rounded, color: Colors.white.withValues(alpha: 0.9), size: 26 + 14 * size.clamp(0.0, 1.0)),
    ]);
  }
}

// ───────────────────────────── نِعَم اليوم ─────────────────────────────

/// Up to three blessings a day, kept under 'blessings' ({date: [text, …]}).
const blessingsPerDay = 3;

List<String> blessingsOn(Map<String, dynamic> log, String day) => [for (final s in (log[day] as List?) ?? const []) '$s'.trim()].where((s) => s.isNotEmpty).toList();

/// Days in a row, up to [today], with at least one blessing written (today may still be empty).
int blessingStreak(Map<String, dynamic> log, DateTime today) {
  var d = DateTime(today.year, today.month, today.day);
  if (blessingsOn(log, dateKey(d)).isEmpty) d = d.subtract(const Duration(days: 1));
  var n = 0;
  while (blessingsOn(log, dateKey(d)).isNotEmpty) {
    n++;
    d = d.subtract(const Duration(days: 1));
  }
  return n;
}

int blessingTotal(Map<String, dynamic> log) => log.keys.fold(0, (n, k) => n + blessingsOn(log, k).length);

/// One blessing from an earlier day, picked by [seed] (the same all day), to remember.
(String, String)? blessingToRecall(Map<String, dynamic> log, String today, int seed) {
  final all = [
    for (final k in (log.keys.toList()..sort()))
      if (k != today)
        for (final s in blessingsOn(log, k)) (k, s),
  ];
  if (all.isEmpty) return null;
  return all[seed % all.length];
}

class BlessingsScreen extends StatefulWidget {
  final DateTime? now;
  const BlessingsScreen({super.key, this.now});
  @override
  State<BlessingsScreen> createState() => _BlessingsScreenState();
}

class _BlessingsScreenState extends State<BlessingsScreen> {
  Map<String, dynamic>? log;
  final fields = [for (var i = 0; i < blessingsPerDay; i++) TextEditingController()];
  late final DateTime now = widget.now ?? DateTime.now();
  late final String today = dateKey(now);
  bool saved = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final l = await Store.get<Map<String, dynamic>>('blessings', {});
    final mine = blessingsOn(l, today);
    for (var i = 0; i < fields.length; i++) {
      fields[i].text = i < mine.length ? mine[i] : '';
    }
    if (mounted) setState(() => log = l);
  }

  Future<void> _save() async {
    final list = [for (final f in fields) f.text.trim()].where((s) => s.isNotEmpty).toList();
    final l = {...?log};
    if (list.isEmpty) {
      l.remove(today);
    } else {
      l[today] = list;
    }
    await Store.set('blessings', l);
    FocusManager.instance.primaryFocus?.unfocus();
    HapticFeedback.lightImpact();
    if (mounted) setState(() => (log = l, saved = true));
  }

  @override
  void dispose() {
    for (final f in fields) {
      f.dispose();
    }
    super.dispose();
  }

  String _dayLabel(String k) {
    final d = DateTime.parse(k);
    return '${weekdays[d.weekday % 7]} ${toAr(d.day)} ${gregMonths[d.month - 1]}';
  }

  @override
  Widget build(BuildContext context) {
    final l = log;
    if (l == null) return const LoadingPage(title: 'نِعَم اليوم');
    final streak = blessingStreak(l, now);
    final recall = blessingToRecall(l, today, now.year * 400 + now.month * 31 + now.day);
    final past = (l.keys.where((k) => k != today).toList()..sort()).reversed.take(14).toList();
    return AppPage(title: 'نِعَم اليوم', children: [
      HeroBanner(
        colors: G.gold,
        icon: Icons.favorite_rounded,
        kicker: 'دفتر الحمد',
        title: 'نِعَم اليوم',
        subtitle: 'اكتب كل يوم ثلاث نِعَم تحمد الله عليها، صغيرة كانت أو كبيرة',
        stats: [(blessingTotal(l), 'نعمة'), (streak, 'يومًا متتاليًا'), (l.length, 'يوم')],
      ),
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('نِعَم اليوم', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: C.text)),
          const SizedBox(height: S.sm),
          for (var i = 0; i < fields.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: S.sm),
              child: TextField(
                controller: fields[i],
                maxLength: 140,
                onChanged: (_) => saved ? setState(() => saved = false) : null,
                decoration: InputDecoration(
                  counterText: '',
                  hintText: const ['مثلًا: صحتي اليوم', 'مثلًا: كلمة طيبة سمعتها', 'مثلًا: لقمة أكلتها مع أهلي'][i],
                  prefixIcon: Icon(Icons.favorite_border_rounded, color: C.gold, size: 20),
                  filled: true,
                  fillColor: C.paper,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(R.button), borderSide: BorderSide(color: C.hairline)),
                  enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(R.button), borderSide: BorderSide(color: C.hairline)),
                ),
              ),
            ),
          AppButton(saved ? 'حُفظت، الحمد لله' : 'احفظ', icon: saved ? Icons.check_rounded : Icons.save_rounded, onPressed: _save),
        ]),
      ),
      if (recall != null) ...[
        const SectionTitle('من دفترك'),
        AppCard(
          color: C.goldSoft,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(_dayLabel(recall.$1), style: TextStyle(color: C.muted, fontSize: 12.5)),
            const SizedBox(height: 4),
            Text(recall.$2, style: TextStyle(color: C.text, fontSize: 16, height: 1.7, fontWeight: FontWeight.w600)),
          ]),
        ),
      ],
      if (past.isNotEmpty) ...[
        const SectionTitle('أيامك الماضية'),
        for (final k in past)
          AppCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(_dayLabel(k), style: TextStyle(color: C.muted, fontSize: 12.5, fontWeight: FontWeight.w700)),
              for (final s in blessingsOn(l, k))
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Padding(padding: const EdgeInsets.only(top: 6), child: Icon(Icons.favorite_rounded, size: 12, color: C.gold)),
                    const SizedBox(width: 6),
                    Expanded(child: Text(s, style: TextStyle(color: C.text, fontSize: 14.5, height: 1.6))),
                  ]),
                ),
            ]),
          ),
      ],
      Text('يبقى ما تكتبه على جهازك فقط.', style: TextStyle(color: C.muted, fontSize: 12.5)),
    ]);
  }
}
