import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';
import '../data/repo.dart';
import '../main.dart' show navKey;
import '../routes.dart';
import '../services/anniversaries.dart';
import '../services/notify.dart';
import '../services/plans.dart';
import '../services/settings.dart';
import '../services/challenges.dart';
import '../services/prayer.dart';
import '../services/quran_tools.dart' show QuranTools;
import '../services/seasons.dart';
import '../services/sounds.dart';
import '../services/store.dart';
import '../services/tracker.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../util/platform.dart';
import 'package:flutter/services.dart' show SystemUiOverlayStyle;
import '../widgets/motion.dart';
import '../widgets/live_countdown.dart';
import '../widgets/prayer_hero.dart';
import '../widgets/share_card.dart';
import '../widgets/feature_glyph.dart';
import '../widgets/ui.dart';
import '../widgets/daily_question.dart';
import '../widgets/daily_cards.dart';
import '../widgets/garden_card.dart';
import 'azkar.dart';
import 'challenges.dart';
import 'fasting.dart';
import 'feelings.dart';
import 'hadith_reader.dart';
import 'jumuah.dart';
import 'seasons.dart';
import 'learn.dart';
import 'library.dart';
import 'misc.dart';
import 'prophets.dart' show surahName;
import 'prayer_guide.dart';
import 'settings.dart';
import 'tasbih.dart';
import 'tracker.dart';
import '../util/days.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  City? city;
  PrayerDay? today;
  /// The next sunnah fast (today before Maghrib, else tomorrow), to remind on the home screen.
  (FastDay, String)? fast;
  List<String> prayed = [];
  Timer? timer;
  Map<String, dynamic>? ayah; // {s, a, text, surah}
  Map<String, dynamic>? nasiha;
  Map? hadith; // an authentic hadith of the day (from the varied-reminders pool), used offline
  Map? dayHadith; // today's hadith from the server — the same for everyone
  int goalsDone = 0;
  SeasonStatus? season;
  Map? seasonContent;
  int challengesActive = 0;
  ({bool during, int day, DateTime start, int startsIn, bool eid, int hijriYear})? ramadan;
  List<({Map plan, PlanStatus s, int done, int total})> plans = [];
  (String, DateTime)? nextAlarm; // the next prayer alarm, or null when they are off
  bool alarmsOn = true;
  /// «كيف حالك الآن؟» — the feelings strip (assets/data/feelings.json).
  List<Map> feelings = [];
  /// Friday sunan ticked for this Friday; null outside Friday (and Thursday evening, when Friday's night begins).
  int? jumuah;
  /// Death anniversaries today («ذكرى وفاة …»), v1.61.
  List<Anniversary> anniv = [];
  int celebrate = 0; // stars burst when a prayer is marked as prayed
  /// Minutes from adhan to iqama, and whether an alert comes two minutes before it.
  int iqama = 15;
  Map<String, int> iqamaBy = const {};
  bool iqamaAlert = false;
  int _iq(String k) => iqamaBy[k] ?? iqama;
  bool morningDone = false, eveningDone = false;
  /// «صلاة الأسرة»: how many people, and how many prayed all five today; null before any is added.
  ({int members, int full})? family;
  /// «أكمل القراءة»: the mushaf page last read and its surah (null before any reading).
  (int, String)? lastRead;
  /// Pages read today in the mushaf, and the daily goal (QuranTools).
  int readToday = 0, readGoal = 5;
  final scroll = ScrollController();

  static const _zikr = ['سُبْحَانَ اللَّهِ وَبِحَمْدِهِ', 'لَا إِلَهَ إِلَّا اللَّهُ', 'اللَّهُ أَكْبَرُ', 'أَسْتَغْفِرُ اللَّهَ وَأَتُوبُ إِلَيْهِ', 'سُبْحَانَ اللَّهِ الْعَظِيمِ', 'الْحَمْدُ لِلَّهِ', 'لَا حَوْلَ وَلَا قُوَّةَ إِلَّا بِاللَّهِ'];

  @override
  void initState() {
    super.initState();
    _load();
    Repo.load('feelings').then((v) {
      if (mounted) setState(() => feelings = ((v['feelings'] as List?) ?? const []).cast<Map>());
    }, onError: (_) {});
    Prayer.changed.addListener(_load);
    WidgetsBinding.instance.addObserver(this);
    // The countdowns tick by themselves (LiveCountdown). The rest of the screen is rebuilt once a minute,
    // or right when the next prayer or an iqama comes, and only while it is on screen.
    timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || !TickerMode.valuesOf(context).enabled) return;
      final n = DateTime.now();
      final b = _boundary;
      if (n.minute != _builtMinute || (b != null && !n.isBefore(b))) setState(() {});
    });
  }

  /// The minute the screen was last built in, and the next moment it must change (a prayer or an iqama).
  int _builtMinute = -1;
  DateTime? _boundary;

  /// Back in the app: a «صلّيت» button pressed in the notification (or a new day) changed what to show.
  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    Prayer.changed.removeListener(_load);
    timer?.cancel();
    scroll.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    Anniversaries.today().then((a) => mounted ? setState(() => anniv = a) : null);
    final wd = DateTime.now();
    if (wd.weekday == DateTime.friday || (wd.weekday == DateTime.thursday && wd.hour >= 17)) {
      jumuahDone().then((n) => mounted ? setState(() => jumuah = n) : null);
    } else {
      jumuah = null;
    }
    final c = await Prayer.city();
    final d = Prayer.dayFor(c, DateTime.now(), hijriOffset: await Prayer.hijriOffset());
    final p = await Tracker.prayedOn(dateKey());
    // Ayah and nasiha of the day.
    final daily = (await Repo.load('daily_ayat'))['DAILY_AYAT'] as List;
    final doy = dayOfYear(DateTime.now());
    final pick = daily[doy % daily.length] as List;
    final q = await Repo.quran();
    String? text;
    for (final page in q['pages'] as List) {
      for (final a in page as List) {
        if (a[0] == pick[0] && a[1] == pick[1]) text = a[2];
      }
      if (text != null) break;
    }
    final n = await Repo.nasiha();
    // Only sayings of the Prophet ﷺ with their source (رواه… / متفق عليه), not duas or ayat.
    final hs = ((await Repo.load('hourly'))['HOURLY'] as List).cast<Map>().where((h) {
      final t = h['text'].toString();
      return t.startsWith('«') && (t.contains('رواه') || t.contains('متفق عليه')) && !h['title'].toString().contains('دعاء');
    }).toList();
    final rec = await Tracker.day(dateKey());
    final hb = rec['habits'] as Map;
    final goals = (p.length == 5 ? 1 : 0) + (hb['morningAzkar'] == true ? 1 : 0) + (hb['eveningAzkar'] == true ? 1 : 0) + (hb['quran'] == true ? 1 : 0);
    final off = await Prayer.hijriOffset();
    final seasonsData = (await Repo.load('seasons'))['SEASONS'];
    final now0 = allSeasons(off).where((x) => x.active).firstOrNull;
    final chs = (await Challenges.store()).length;
    final ram = ramadanInfo(off);
    final ns = await NotifySettings.load();
    final snd = await AlertSounds.load();
    final tmr = Prayer.dayFor(c, DateTime.now().add(const Duration(days: 1)), hijriOffset: off);
    final sunnahFast = [
      if (DateTime.now().isBefore(d.t['Maghrib']!)) (fastDayOf(DateTime.now(), off), 'اليوم'),
      (fastDayOf(DateTime.now().add(const Duration(days: 1)), off), 'غدًا'),
    ].where((x) => x.$1.forbidden == null && x.$1.reasons.isNotEmpty && !x.$1.reasons.contains('رمضان')).firstOrNull;
    final upcoming = <(String, DateTime)>[
      for (final pd in [d, tmr])
        for (final k in const ['Fajr', 'Dhuhr', 'Asr', 'Maghrib', 'Isha'])
          if (ns.alarmMinutes(k) > 0 && !snd.replacesAlarm(ns, k)) (k, pd.t[k]!.subtract(Duration(minutes: ns.alarmMinutes(k)))),
    ].where((x) => x.$2.isAfter(DateTime.now())).toList()
      ..sort((a, b) => a.$2.compareTo(b.$2));
    final lp = (await Store.get<num>('lastPage', 0)).toInt();
    String? lpSurah;
    for (final x in q['surahs'] as List) {
      if ((x['page'] as num) <= lp) lpSurah = surahName(x['n']);
    }
    final rToday = (await QuranTools.pagesReadByDay())[dateKey()] ?? 0;
    final rGoal = await QuranTools.readGoal();
    final fam = (await Store.get<List>('familyMembers', const [])).whereType<Map>().toList();
    final famDay = Map<String, dynamic>.from(((await Store.get<Map>('familyLog', const {}))[dateKey()] as Map?) ?? const {});
    final famFull = fam.where((x) => ((famDay['${x['id']}'] as List?)?.length ?? 0) >= 5).length;
    final logs = await loadPlanLogs();
    final ps = [
      for (final pl in await loadPlans())
        if (planStatus(pl, logs[pl['id']], off) case final st when st.active)
          (plan: pl, s: st, done: doneOnDay(logs[pl['id']], DateTime.now()).length, total: tasksFor(pl, st.day).length),
    ];
    if (!mounted) return;
    setState(() {
      city = c;
      plans = ps;
      nextAlarm = upcoming.firstOrNull;
      fast = sunnahFast;
      alarmsOn = ns.alarms;
      iqama = ns.iqama;
      iqamaBy = ns.iqamaBy;
      iqamaAlert = ns.iqamaAlert;
      morningDone = hb['morningAzkar'] == true;
      eveningDone = hb['eveningAzkar'] == true;
      family = fam.isEmpty ? null : (members: fam.length, full: famFull);
      lastRead = lp > 1 && lpSurah != null ? (lp, lpSurah) : null;
      readToday = rToday;
      readGoal = rGoal;
      today = d;
      prayed = p;
      ayah = {'s': pick[0], 'a': pick[1], 'text': text ?? '', 'surah': (q['surahs'] as List)[pick[0] - 1]['name']};
      nasiha = n[doy % n.length];
      hadith = hs.isEmpty ? null : hs[doy % hs.length];
      goalsDone = goals;
      season = now0;
      seasonContent = seasonsData;
      challengesActive = chs;
      ramadan = ram;
    });
    final dh = await dailyHadith();
    if (mounted && dh != null) setState(() => dayHadith = dh);
  }

  Future<void> _togglePrayer(String key) async {
    final done = prayed.contains(key);
    await Tracker.setPrayer(dateKey(), key, done ? 0 : 1);
    if (!done) await clearPrayerAlerts(dateKey(), key); // take down the alert and its nudges
    if (!mounted) return;
    setState(() {
      done ? prayed.remove(key) : prayed.add(key);
      if (!done) celebrate++;
    });
    Notify.sync();
    if (!done && mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
          content: Text('تقبّل الله صلاة ${prayerNames[key]}'),
          persist: false, // with a button it would stay until tapped
          action: SnackBarAction(label: 'أذكار بعد الصلاة', onPressed: () => go(navKey.currentContext ?? context, const AzkarReader(id: 'prayer'))),
        ));
    }
  }

  /// Minutes to the iqama of [key] (each prayer has its own) and its alert, from the countdown card.
  Future<void> _iqamaSheet(String key) async {
    final ns = await NotifySettings.load();
    if (!mounted) return;
    var m0 = ns.iqamaMinutes(key);
    await showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => Padding(
          padding: const EdgeInsets.fromLTRB(S.lg, 0, S.lg, S.xl),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('إقامة ${prayerNames[key]} بعد الأذان', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18)),
            Text('اضبطها على مسجدك القريب — لكل صلاة مدتها', style: mutedStyle),
            const SizedBox(height: S.md),
            Wrap(spacing: 6, runSpacing: 8, alignment: WrapAlignment.center, children: [
              for (final m in const [5, 7, 10, 12, 15, 20, 25, 30])
                ChoiceChip(
                  label: Text('${toAr(m)} د'),
                  showCheckmark: false,
                  visualDensity: VisualDensity.compact,
                  selected: m0 == m,
                  onSelected: (_) => set(() {
                    m0 = m;
                    ns.iqamaBy = {...ns.iqamaBy, key: m};
                  }),
                ),
            ]),
            const SizedBox(height: S.sm),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: ns.iqamaAlert,
              onChanged: (v) => set(() => ns.iqamaAlert = v),
              title: const Text('نبّهني قبل الإقامة بدقيقتين', style: TextStyle(fontWeight: FontWeight.w700)),
            ),
            const SizedBox(height: S.sm),
            AppButton('حفظ', icon: Icons.check_rounded, onPressed: () => Navigator.pop(ctx)),
          ]),
        ),
      ),
    );
    await ns.save();
    Notify.sync();
    if (mounted) {
      setState(() {
        iqama = ns.iqama;
        iqamaBy = ns.iqamaBy;
        iqamaAlert = ns.iqamaAlert;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = today;
    final now = DateTime.now();
    String? nextKey;
    DateTime? nextAt;
    DateTime? prevAt;
    if (d != null) {
      for (final k in prayerKeys) {
        if (d.t[k]!.isAfter(now)) {
          nextKey = k;
          nextAt = d.t[k];
          break;
        }
      }
      if (nextKey == null) {
        final tomorrow = Prayer.dayFor(city!, now.add(const Duration(days: 1)));
        nextKey = 'Fajr';
        nextAt = tomorrow.t['Fajr'];
      }
      // The sun/moon on the arc travels from the last time (sunrise counts) to the next prayer.
      for (final k in ['Fajr', 'Sunrise', 'Dhuhr', 'Asr', 'Maghrib', 'Isha']) {
        if (!d.t[k]!.isAfter(now)) prevAt = d.t[k];
      }
      prevAt ??= Prayer.dayFor(city!, now.subtract(const Duration(days: 1))).t['Isha'];
    }
    // Between an adhan and its iqama: the countdown card.
    String? iqKey;
    DateTime? iqAt, iqFrom;
    if (d != null) {
      for (final k in prayerKeys) {
        final a = d.t[k]!, at = a.add(Duration(minutes: _iq(k)));
        if (!a.isAfter(now) && now.isBefore(at)) (iqKey, iqAt, iqFrom) = (k, at, a);
      }
    }
    // Morning azkar from Fajr until Asr; evening azkar from Asr through the night.
    final eveningNow = d != null && (!now.isBefore(d.t['Asr']!) || now.isBefore(d.t['Fajr']!));
    final left = nextAt?.difference(now);
    final morning = !eveningNow;
    // The prayer whose time has come and isn't ticked yet: the header asks about it.
    String? dueKey;
    if (d != null) {
      for (final k in prayerKeys) {
        if (!d.t[k]!.isAfter(now)) dueKey = k;
      }
      if (prayed.contains(dueKey)) dueKey = null;
    }
    _builtMinute = now.minute;
    _boundary = [nextAt, iqAt].whereType<DateTime>().fold<DateTime?>(null, (a, x) => a == null || x.isBefore(a) ? x : a);
    final span = (prevAt != null && nextAt != null) ? nextAt.difference(prevAt).inSeconds : 0;
    final progress = span > 0 ? now.difference(prevAt!).inSeconds / span : 0.0;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(statusBarColor: Colors.transparent),
      child: Scaffold(
        body: RefreshIndicator(
          onRefresh: _load,
          child: ListView(controller: scroll, padding: const EdgeInsets.only(bottom: 40), children: [
            if (d != null && nextKey != null && left != null) ...[
              // Parallax: the hero drifts slower than the page and dims a little.
              AnimatedBuilder(
                animation: scroll,
                builder: (_, child) {
                  final y = scroll.hasClients ? scroll.offset.clamp(0.0, 420.0) : 0.0;
                  return Transform.translate(offset: Offset(0, y * 0.36), child: Opacity(opacity: 1 - y / 420 * 0.45, child: child));
                },
                child: PrayerHero(
                  day: d,
                  nextKey: nextKey,
                  nextName: prayerNames[nextKey]!,
                  nextAt: nextAt!,
                  city: city?.name ?? '',
                  hijri: '${weekdays[d.weekday]} ${toAr(d.hijriDay)} ${hijriMonths[d.hijriMonth - 1]} ${toAr(d.hijriYear)}هـ، ${toAr(now.day)} ${gregMonths[now.month - 1]}',
                  greeting: 'السلام عليكم ورحمة الله',
                  left: left,
                  progress: progress,
                  phase: skyPhase(d, now),
                  prayed: prayed,
                  dueKey: dueKey,
                  celebrate: celebrate,
                  onToggle: _togglePrayer,
                  onTimes: () => go(context, routeFor('/prayer-times')!),
                  onBell: () => go(context, const SettingsScreen()),
                  onCity: () => go(context, const SettingsScreen()),
                  onSearch: () => go(context, routeFor('/search')!),
                ),
              ),
            ] else
              Container(
                height: 470 + MediaQuery.paddingOf(context).top,
                decoration: const BoxDecoration(color: heroFrame, borderRadius: BorderRadius.vertical(bottom: Radius.circular(32))),
                alignment: Alignment.center,
                child: CircularProgressIndicator(color: C.gold),
              ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: S.lg),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const SizedBox(height: S.md),
            // Quick doors under the header.
            Transform.translate(
              offset: Offset.zero,
              child: AppCard(
                padding: const EdgeInsets.symmetric(vertical: S.md, horizontal: S.sm),
                child: Row(children: [
                  for (final (i, icon, label, colors, open) in [
                    (0, Icons.auto_awesome_rounded, 'الأذكار', const [Color(0xFF6B8236), Color(0xFF3B4B1B)], () => pendingRoute.value = '/azkar'),
                    (1, Icons.menu_book_rounded, 'القرآن', const [Color(0xFF3A8FB7), Color(0xFF1F5F86)], () => pendingRoute.value = '/quran'),
                    (2, Icons.local_fire_department_rounded, 'يومي', const [Color(0xFFCF7A4E), Color(0xFF9E4826)], () async {
                      await go(context, const JourneyScreen());
                      _load();
                    }),
                    (3, Icons.calendar_month_rounded, 'التقويم', const [Color(0xFFD77A8C), Color(0xFFA64A5D)], () => go(context, routeFor('/calendar')!)),
                  ])
                    Expanded(
                      child: InkWell(
                        borderRadius: BorderRadius.circular(R.md),
                        onTap: open,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Column(children: [
                            Pop(delayMs: 250 + i * 90, child: Float(distance: 3, ms: 2800 + i * 350, delayMs: i * 250, child: GradientIcon(icon, colors, size: 52, glyph: glyphFor(label: label, icon: icon)))),
                            const SizedBox(height: 6),
                            Text(label, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                          ]),
                        ),
                      ),
                    ),
                ]),
              ),
            ),
            if (anniv.isNotEmpty) ...[
              const SizedBox(height: S.sm),
              AppCard(
                onTap: () async {
                  pendingRoute.value = '/deceased';
                },
                child: Row(children: [
                  IconCircle(Icons.local_florist_rounded, bg: C.goldSoft, color: C.gold),
                  const SizedBox(width: S.md),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(anniv.length == 1 ? 'اليوم ذكرى وفاة ${anniv.first.name}' : 'اليوم ذكرى وفاة ${toAr(anniv.length)} من أحبابنا',
                          maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                      Text(anniv.length == 1 ? 'لا ${anniv.first.male ? 'تنسَه' : 'تنسَها'} من دعائك اليوم' : 'لا تنسَهم من دعائك اليوم', style: mutedStyle),
                    ]),
                  ),
                  Icon(Icons.chevron_right_rounded, color: C.muted),
                ]),
              ),
            ],
            if (iqKey != null && !prayed.contains(iqKey)) ...[
              _IqamaCard(prayer: prayerNames[iqKey]!, at: iqAt!, progress: now.difference(iqFrom!).inSeconds / (_iq(iqKey) * 60), onTap: () => _iqamaSheet(iqKey!)),
              const SizedBox(height: S.md),
            ] else
              const SizedBox(height: S.sm),
            AppCard(
              shine: true,
              onTap: () async {
                await go(context, const JourneyScreen());
                _load();
              },
              child: Row(children: [
                SizedBox(
                  width: 52,
                  height: 52,
                  child: Stack(alignment: Alignment.center, children: [
                    TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0, end: goalsDone / 4),
                      duration: const Duration(milliseconds: 900),
                      curve: Curves.easeOutCubic,
                      builder: (_, v, _) => CircularProgressIndicator(value: v, strokeWidth: 5, color: C.gold, backgroundColor: C.goldSoft),
                    ),
                    Text('${toAr(goalsDone)}/٤', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                  ]),
                ),
                const SizedBox(width: S.md),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('رحلتك اليوم', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 17)), Text('الصلوات، الأذكار، وورد القرآن', style: mutedStyle)])),
                Icon(Icons.chevron_right_rounded, color: C.muted),
              ]),
            ),
            if (d != null) ...[
              const SizedBox(height: S.md),
              IntrinsicHeight(
                child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Expanded(
                    child: _DuoCard(
                      icon: eveningNow ? Icons.nightlight_round : Icons.wb_sunny_rounded,
                      colors: eveningNow ? const [Color(0xFF5A6FB5), Color(0xFF2E3F7E)] : const [Color(0xFFF2BE5C), Color(0xFFD98A2B)],
                      title: eveningNow ? 'أذكار المساء' : 'أذكار الصباح',
                      status: (eveningNow ? eveningDone : morningDone) ? 'قرأتها ✓' : 'حان وقتها',
                      done: eveningNow ? eveningDone : morningDone,
                      onTap: () async {
                        await go(context, AzkarReader(id: eveningNow ? 'evening' : 'morning'));
                        _load();
                      },
                    ),
                  ),
                  const SizedBox(width: S.md),
                  Expanded(
                    child: _DuoCard(
                      icon: Icons.family_restroom_rounded,
                      colors: const [Color(0xFF3A86A8), Color(0xFF1F4F68)],
                      title: 'صلاة الأسرة',
                      status: family == null ? 'أضف أسرتك' : '${toAr(family!.full)} من ${toAr(family!.members)} أتمّوا',
                      done: family != null && family!.full == family!.members,
                      onTap: () async {
                        await go(context, routeFor('/family-prayers')!);
                        _load();
                      },
                    ),
                  ),
                ]),
              ),
            ],
            // «وقت مبارك الآن»: what this part of the day is for, with its evidence and a countdown.
            const SizedBox(height: S.md),
            const BlessedNowCard(),
            if (lastRead case (final page, final surah)?) ...[
              const SizedBox(height: S.md),
              AppCard(
                onTap: () async {
                  await go(context, routeFor('/mushaf')!);
                  _load();
                },
                padding: const EdgeInsets.symmetric(horizontal: S.lg, vertical: S.md),
                child: Row(children: [
                  Icon(Icons.bookmark_rounded, color: C.gold, size: 28),
                  const SizedBox(width: S.md),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const Text('أكمل القراءة', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5)),
                      Text('سورة $surah · صفحة ${toAr(page)}', maxLines: 1, overflow: TextOverflow.ellipsis, style: mutedStyle),
                    ]),
                  ),
                  // Today's pages against the daily goal; opens «إحصائيات القراءة».
                  InkWell(
                    borderRadius: BorderRadius.circular(99),
                    onTap: () async {
                      await go(context, routeFor('/reading-stats')!);
                      _load();
                    },
                    child: SizedBox(
                      width: 46,
                      height: 46,
                      child: Stack(alignment: Alignment.center, children: [
                        SizedBox.expand(
                          child: CircularProgressIndicator(value: (readToday / readGoal).clamp(0.0, 1.0), strokeWidth: 4, strokeCap: StrokeCap.round, color: readToday >= readGoal ? C.primary : C.gold, backgroundColor: C.goldSoft),
                        ),
                        Text('${toAr(readToday)}/${toAr(readGoal)}', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 11.5, color: C.primary)),
                      ]),
                    ),
                  ),
                ]),
              ),
            ],
            const SizedBox(height: S.md),
            const GardenCard(),
            if (season != null && seasonContent != null) ...[
              const SizedBox(height: S.md),
              GestureDetector(
                onTap: () => go(context, SeasonScreen(id: season!.id)),
                child: HeroBanner(
                  kicker: 'موسم طاعة الآن',
                  title: seasonContent![season!.id]['title'],
                  subtitle: season!.length > 1 ? 'اليوم ${toAr(season!.day)} من ${toAr(season!.length)}' : 'اليوم',
                  icon: Icons.nightlight_round,
                  colors: G.night,
                ),
              ),
            ],
            if (ramadan != null && !ramadan!.during && ramadan!.startsIn <= 60) ...[
              const SizedBox(height: S.md),
              AppCard(
                onTap: () => go(context, const RamadanScreen()),
                child: Row(children: [
                  IconCircle(Icons.mode_night_rounded, bg: C.goldSoft),
                  const SizedBox(width: S.md),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('اقترب رمضان', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)), Text('بعد ${arCount(ramadan!.startsIn, daysN)} — استعد بخطة ختمة', style: mutedStyle)])),
                  Icon(Icons.chevron_right_rounded, color: C.muted),
                ]),
              ),
            ],
            if (androidAlerts) ...[
            const SizedBox(height: S.md),
            AppCard(
              onTap: () async {
                await go(context, routeFor('/alarms')!);
                _load();
              },
              padding: const EdgeInsets.symmetric(horizontal: S.lg, vertical: S.md),
              child: Row(children: [
                Swing(child: Icon(alarmsOn ? Icons.alarm_on_rounded : Icons.alarm_off_rounded, color: alarmsOn ? C.gold : C.muted, size: 28)),
                const SizedBox(width: S.md),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(nextAlarm == null ? 'منبهات الصلاة متوقفة' : 'المنبه القادم: ${prayerNames[nextAlarm!.$1]}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5)),
                    Text(nextAlarm == null ? 'اضغط لتفعيل منبه قبل كل صلاة' : 'يرن الساعة ${toAr(nextAlarm!.$2.hour % 12 == 0 ? 12 : nextAlarm!.$2.hour % 12)}:${toAr(two(nextAlarm!.$2.minute))} ${nextAlarm!.$2.hour < 12 ? 'ص' : 'م'} حتى تُوقفه', style: mutedStyle),
                  ]),
                ),
                Icon(Icons.chevron_right_rounded, color: C.muted),
              ]),
            ),
            ],
            if (fast case final f?) ...[
              const SizedBox(height: S.md),
              AppCard(
                onTap: () => go(context, routeFor('/fasting')!),
                padding: const EdgeInsets.symmetric(horizontal: S.lg, vertical: S.md),
                child: Row(children: [
                  Swing(child: Icon(Icons.nights_stay_rounded, color: C.gold, size: 28)),
                  const SizedBox(width: S.md),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${f.$2} يُستحب الصيام', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5)),
                      Text('${f.$1.reasons.join(' · ')} — اضغط لأيام الصيام وسجلّك', style: mutedStyle),
                    ]),
                  ),
                  Icon(Icons.chevron_right_rounded, color: C.muted),
                ]),
              ),
            ],
            for (final x in plans) ...[
              const SizedBox(height: S.md),
              AppCard(
                onTap: () async {
                  await go(context, routeFor('/plans/${x.plan['id']}')!);
                  _load();
                },
                child: Row(children: [
                  SizedBox(
                    width: 48,
                    height: 48,
                    child: Stack(alignment: Alignment.center, children: [
                      SizedBox.expand(
                        child: TweenAnimationBuilder<double>(
                          tween: Tween(end: x.total == 0 ? 0 : (x.done / x.total).clamp(0.0, 1.0)),
                          duration: const Duration(milliseconds: 900),
                          curve: Curves.easeOutCubic,
                          builder: (_, v, _) => CircularProgressIndicator(value: v, strokeWidth: 5, strokeCap: StrokeCap.round, color: C.gold, backgroundColor: C.goldSoft),
                        ),
                      ),
                      Text('${toAr(x.done)}/${toAr(x.total)}', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12, color: C.primary)),
                    ]),
                  ),
                  const SizedBox(width: S.md),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(x.plan['title'], style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                      Text(x.done >= x.total && x.total > 0 ? 'أتممت مهام اليوم — تقبّل الله' : 'مهام اليوم ${toAr(x.s.day)} من خطتك', style: mutedStyle),
                    ]),
                  ),
                  Icon(Icons.chevron_right_rounded, color: C.muted),
                ]),
              ),
            ],
            const SizedBox(height: S.sm),
            const SectionTitle('ابدأ يومك'),
            const SizedBox(height: S.sm),
            TileGrid(columns: 4, limit: 8, id: 'home-start', byUse: true, [
              Tile(icon: morning ? Icons.wb_sunny_rounded : Icons.nightlight_round, colors: morning ? const [Color(0xFFF2BE5C), Color(0xFFD98A2B)] : const [Color(0xFF5A6FB5), Color(0xFF2E3F7E)], label: morning ? 'أذكار الصباح' : 'أذكار المساء', onTap: () => go(context, AzkarReader(id: morning ? 'morning' : 'evening'))),
              Tile(icon: Icons.fingerprint_rounded, colors: const [Color(0xFFD77A8C), Color(0xFFA64A5D)], label: 'المسبحة', onTap: () => go(context, const TasbihScreen())),
              Tile(icon: Icons.checklist_rounded, colors: const [Color(0xFF6B8236), Color(0xFF3B4B1B)], label: 'صلواتي ${toAr(prayed.length)}/٥', onTap: () => go(context, const TrackerScreen())),
              Tile(icon: Icons.explore_rounded, colors: const [Color(0xFF3A8FB7), Color(0xFF1F5F86)], label: 'القبلة', onTap: () => go(context, const QiblaScreen())),
              Tile(icon: Icons.favorite_rounded, colors: const [Color(0xFFE07A6E), Color(0xFFB0574E)], label: 'صلِّ على النبي ﷺ', onTap: () => go(context, routeFor('/salawat')!)),
              Tile(icon: Icons.healing_rounded, colors: const [Color(0xFF7BA05B), Color(0xFF4E7536)], label: 'الرقية الشرعية', onTap: () => go(context, routeFor('/ruqyah')!)),
              Tile(icon: Icons.menu_book_rounded, colors: const [Color(0xFF5A6F2C), Color(0xFF445622)], label: 'المصحف', onTap: () => go(context, routeFor('/mushaf')!)),
              Tile(icon: Icons.shield_rounded, colors: const [Color(0xFFCF7A4E), Color(0xFF9E4826)], label: 'حصن المسلم', onTap: () => go(context, routeFor('/hisn')!)),
              Tile(icon: Icons.volunteer_activism_rounded, colors: const [Color(0xFF2B2F5E), Color(0xFF141633)], label: 'موسوعة الأدعية', onTap: () => go(context, routeFor('/duas')!)),
              Tile(icon: Icons.checklist_rounded, colors: const [Color(0xFF6B4E8A), Color(0xFF3B2A52)], label: 'خطط جاهزة', onTap: () => go(context, routeFor('/plans')!)),
              Tile(icon: Icons.search_rounded, colors: const [Color(0xFF3A86A8), Color(0xFF1F4F68)], label: 'بحث شامل', onTap: () => go(context, routeFor('/search')!)),
              Tile(icon: Icons.nightlight_round, colors: const [Color(0xFF24486B), Color(0xFF12273D)], label: 'أدعية الميت', onTap: () => go(context, routeFor('/duas/deceased')!)),
              Tile(icon: Icons.wb_twilight_rounded, colors: const [Color(0xFF3F5527), Color(0xFF26331A)], label: 'السنن اليومية', onTap: () => go(context, routeFor('/sunnah-daily')!)),
              if (androidAlerts) Tile(icon: Icons.alarm_rounded, colors: const [Color(0xFF2B3A6B), Color(0xFF0B1226)], label: 'منبهات الصلاة', onTap: () => go(context, routeFor('/alarms')!)),
              Tile(icon: Icons.back_hand_rounded, colors: const [Color(0xFFCF7A4E), Color(0xFF9E4826)], label: 'دعواتي', onTap: () => go(context, routeFor('/my-duas')!)),
              Tile(icon: Icons.star_rounded, colors: const [Color(0xFF7BA05B), Color(0xFF4E7536)], label: 'أسماء الله الحسنى', onTap: () => go(context, routeFor('/names')!)),
              Tile(icon: Icons.auto_stories_rounded, colors: const [Color(0xFFCF7A4E), Color(0xFF9E4826)], label: 'ورد البقرة', onTap: () => go(context, routeFor('/baqara')!)),
              Tile(icon: Icons.edit_note_rounded, colors: const [Color(0xFF7A4E9C), Color(0xFF4A2C66)], label: 'التسميع بالكتابة', onTap: () => go(context, routeFor('/recite-write')!)),
            ]),
            if (feelings.isNotEmpty) ...[
              const SectionTitle('كيف حالك الآن؟'),
              const SizedBox(height: S.sm),
              SizedBox(
                height: 46,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: feelings.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 6),
                  itemBuilder: (_, i) => ActionChip(
                    avatar: Text('${feelings[i]['emoji'] ?? ''}', style: const TextStyle(fontSize: 16)),
                    label: Text('${feelings[i]['title'] ?? ''}', style: const TextStyle(fontWeight: FontWeight.w600)),
                    backgroundColor: feelColors(feelings[i]['color']).first.withValues(alpha: C.dark ? 0.22 : 0.09),
                    side: BorderSide(color: feelColors(feelings[i]['color']).first.withValues(alpha: 0.3)),
                    shape: const StadiumBorder(),
                    onPressed: () => go(context, FeelingScreen(all: feelings, index: i)),
                  ),
                ),
              ),
              const SizedBox(height: S.md),
            ],
            const SectionTitle('اكتشف اليوم'),
            const SizedBox(height: S.sm),
            const NameOfDayCard(),
            const SizedBox(height: S.md),
            const DidYouKnowCard(),
            const SizedBox(height: S.md),
            const WasiyyaOfDayCard(),
            const SizedBox(height: S.md),
            const SunnahOfDayCard(),
            const SizedBox(height: S.md),
            if (jumuah != null) ...[
              AppCard(
                gradient: const LinearGradient(colors: jumuahColors, begin: Alignment.topRight, end: Alignment.bottomLeft),
                shine: true,
                onTap: () async {
                  await go(context, routeFor('/jumuah')!);
                  _load();
                },
                child: Row(children: [
                  const Icon(Icons.mosque_rounded, color: Colors.white, size: 34),
                  const SizedBox(width: S.md),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(DateTime.now().weekday == DateTime.friday ? 'جمعة مباركة' : 'الليلة ليلة الجمعة', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 17)),
                      Text(jumuah == 0 ? 'الكهف، والصلاة على النبي ﷺ، وساعة الإجابة… سنن اليوم بأدلتها' : 'طبّقت ${toAr(jumuah!)} من سنن الجمعة — أكمل البقية', style: const TextStyle(color: C.onPrimaryMuted, fontSize: 13, height: 1.6)),
                    ]),
                  ),
                  const Icon(Icons.chevron_right_rounded, color: Colors.white70),
                ]),
              ),
              const SizedBox(height: S.md),
            ],
            const DailyQuestion(),
            const SizedBox(height: S.sm),
            if (ayah != null) ...[
              const SectionTitle('آية اليوم'),
              const SizedBox(height: S.sm),
              AppCard(
                color: C.paper,
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Text('${ayah!['text']} ﴿${toAr(ayah!['a'])}﴾', textAlign: TextAlign.center, style: quranStyle),
                  const SizedBox(height: 4),
                  Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Text('${ayah!['surah']}', textAlign: TextAlign.center, style: mutedStyle),
                    ShareCardButton(ShareContent(label: 'آية اليوم', text: '﴿${ayah!['text']}﴾', source: '${ayah!['surah']} · آية ${toAr(ayah!['a'])}', font: CardFont.quran), color: C.gold),
                  ]),
                ]),
              ),
            ],
            if (dayHadith != null || hadith != null) ...[
              const SectionTitle('حديث اليوم'),
              const SizedBox(height: S.sm),
              if (dayHadith != null)
                _hadithCard(
                  title: hadithRef(dayHadith!),
                  text: '${dayHadith!['text']}',
                  lines: 6,
                  grade: dayHadith!['grade'] as String?,
                  share: hadithShareable(dayHadith!['grade'] as String?)
                      ? ShareCardButton(ShareContent(label: 'حديث اليوم', text: '${dayHadith!['text']}', source: '${hadithRef(dayHadith!)} · ${dayHadith!['grade']}'), color: C.gold)
                      : IconButton(
                          tooltip: 'مشاركة كنص',
                          visualDensity: VisualDensity.compact,
                          onPressed: () => SharePlus.instance.share(ShareParams(text: '${dayHadith!['text']}\n(${hadithRef(dayHadith!)})\n— من تطبيق «غَرْس» · $appLink')),
                          icon: Icon(Icons.share_rounded, size: 20, color: C.gold),
                        ),
                  onTap: () => go(context, HadithReaderScreen(book: dayHadith!['book'], name: dayHadith!['bookName'] ?? '', number: dayHadith!['number'] as num)),
                )
              else
                _hadithCard(
                  title: hadith!['title'].toString().replaceAll(RegExp(r'^[^؀-ۿ]+'), ''),
                  text: _hadithText(hadith!),
                  source: _hadithSource(hadith!),
                  share: ShareCardButton(ShareContent(label: 'حديث اليوم', text: _hadithText(hadith!), source: _hadithSource(hadith!)), color: C.gold),
                ),
            ],
            const SectionTitle('دعاء اليوم'),
            const SizedBox(height: S.sm),
            const DuaOfDayCard(),
            if (nasiha != null) ...[
              const SectionTitle('نصيحة اليوم'),
              const SizedBox(height: S.sm),
              AppCard(
                onTap: () => go(context, NasihaDetail(item: nasiha!)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Icon(Icons.lightbulb_rounded, color: C.gold, size: 17),
                    const SizedBox(width: 4),
                    Expanded(child: Text('نصيحة اليوم', style: TextStyle(color: C.gold, fontWeight: FontWeight.w700, fontSize: 13))),
                    Float(distance: 5, ms: 4200, child: Icon(Icons.nightlight_round, color: C.gold.withValues(alpha: 0.55), size: 30)),
                  ]),
                  Text(nasiha!['title'], style: TextStyle(fontFamily: F.serif, fontWeight: FontWeight.w700, fontSize: 22, color: C.primary)),
                  const SizedBox(height: 4),
                  Text(nasiha!['body'], maxLines: 4, overflow: TextOverflow.ellipsis, style: bodyStyle),
                  const SizedBox(height: 6),
                  Row(children: [
                    Expanded(child: Text('اقرأ المزيد ←', style: TextStyle(color: C.primary, fontWeight: FontWeight.w700))),
                    ShareCardButton(ShareContent(label: 'نصيحة اليوم', text: nasiha!['body'], source: nasiha!['title']), color: C.gold),
                  ]),
                ]),
              ),
            ],
            const SizedBox(height: S.md),
            const DeedOfDayCard(),
            const SizedBox(height: S.md),
            AppCard(
              color: C.goldSoft,
              shine: true,
              onTap: () async {
                await go(context, const ChallengesScreen());
                _load();
              },
              child: Row(children: [
                const Float(distance: 3, ms: 1800, child: GradientIcon(Icons.emoji_events_rounded, [Color(0xFFCF7A4E), Color(0xFF9E4826)], size: 46)),
                const SizedBox(width: S.md),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('تحديات إيمانية', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)), Text(challengesActive > 0 ? 'لديك ${toAr(challengesActive)} من التحديات الجارية' : 'عمل قليل تداوم عليه: صلاة، ذكر، صدقة…', style: mutedStyle)])),
                Icon(Icons.chevron_right_rounded, color: C.muted),
              ]),
            ),
            const SizedBox(height: S.sm),
            AppCard(
              color: C.roseSoft,
              shine: true,
              onTap: () => pendingRoute.value = '/deceased',
              child: Row(children: [
                Pulse(scale: 1.12, ms: 1000, child: GradientIcon(Icons.favorite_rounded, [Color(0xFFD77A8C), Color(0xFFA64A5D)], size: 46)),
                SizedBox(width: S.md),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('ادعُ لأحبابك الراحلين', style: TextStyle(fontFamily: F.serif, fontWeight: FontWeight.w700, fontSize: 19, color: C.rose)),
                    Text('دعوتك تصلهم بإذن الله — وانشر أسماءهم ليدعو لهم المسلمون', style: mutedStyle),
                  ]),
                ),
                Icon(Icons.chevron_right_rounded, color: C.muted),
              ]),
            ),
            const SizedBox(height: S.sm),
            TileGrid(columns: 2, limit: 4, id: 'home-learn', [
              Tile(colors: const [Color(0xFFF2A14A), Color(0xFFD9692E)], icon: Icons.child_care_rounded, label: 'ركن الطفل المسلم', onTap: () => go(context, routeFor('/kids')!)),
              Tile(colors: const [Color(0xFFCF7A4E), Color(0xFF9E4826)], icon: Icons.accessibility_new_rounded, label: 'دليل الصلاة', onTap: () => go(context, const PrayerGuideScreen())),
              Tile(colors: const [Color(0xFF9A7440), Color(0xFF5A3F18)], icon: Icons.auto_stories_rounded, label: 'قصص الأنبياء', onTap: () => go(context, routeFor('/prophets')!)),
              Tile(colors: const [Color(0xFF557A2E), Color(0xFF2E4A17)], icon: Icons.mosque_rounded, label: 'السيرة النبوية', onTap: () => go(context, routeFor('/seerah')!)),
              Tile(colors: const [Color(0xFF2D6E8E), Color(0xFF173E52)], icon: Icons.groups_rounded, label: 'قصص الصحابة', onTap: () => go(context, routeFor('/sahaba')!)),
              Tile(colors: const [Color(0xFF7A4E9C), Color(0xFF4A2C66)], icon: Icons.local_library_rounded, label: 'المرجع الديني', onTap: () => go(context, const LearnScreen())),
              Tile(colors: const [Color(0xFF5B5BA8), Color(0xFF33336E)], icon: Icons.menu_book_rounded, label: 'المكتبة الإسلامية', onTap: () => go(context, const LibraryScreen())),
              Tile(colors: const [Color(0xFF7A4E9C), Color(0xFF4A2C66)], icon: Icons.podcasts_rounded, label: 'دروس صوتية', onTap: () => go(context, routeFor('/podcasts')!)),
              Tile(colors: const [Color(0xFFB0574E), Color(0xFF6E2C25)], icon: Icons.smart_display_rounded, label: 'يوتيوب', onTap: () => go(context, routeFor('/youtube')!)),
              Tile(colors: const [Color(0xFF3A86A8), Color(0xFF1F4F68)], icon: Icons.translate_rounded, label: 'معجم المصطلحات', onTap: () => go(context, routeFor('/glossary')!)),
              Tile(colors: const [Color(0xFF24486B), Color(0xFF12273D)], icon: Icons.favorite_rounded, label: 'مفضلاتي', onTap: () => go(context, routeFor('/saved')!)),
            ]),
            const SizedBox(height: S.md),
            _ZikrCard(text: _zikr[now.day % _zikr.length], onTasbih: () => go(context, const TasbihScreen())),
              ]),
            ),
          ]),
        ),
      ),
    );
  }

  /// The gold-on-green card of today's hadith.
  Widget _hadithCard({required String title, required String text, String source = '', String? grade, int? lines, required Widget share, VoidCallback? onTap}) => GestureDetector(
        onTap: onTap,
        child: Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            gradient: const LinearGradient(colors: [heroFrameLight, heroFrame], begin: Alignment.topRight, end: Alignment.bottomLeft),
            borderRadius: BorderRadius.circular(R.lg),
            boxShadow: raisedShadow,
          ),
          child: Stack(children: [
            Positioned.fill(child: CustomPaint(painter: StarPattern(C.goldSoft.withValues(alpha: 0.06), step: 36, radius: 10))),
            const PositionedDirectional(end: 10, top: -30, child: Text('”', style: TextStyle(fontFamily: F.serif, fontSize: 120, color: Color(0x14FFFFFF)))),
            const Shine(everyMs: 6000, delayMs: 1200, opacity: 0.18),
            Padding(
              padding: const EdgeInsets.all(S.lg),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  Float(distance: 2.5, ms: 2600, child: Icon(Icons.format_quote_rounded, color: C.goldOnDark, size: 22)),
                  const SizedBox(width: 6),
                  Expanded(child: Text(title, style: TextStyle(color: C.goldLight, fontWeight: FontWeight.w700))),
                  share,
                ]),
                const SizedBox(height: 4),
                Text(text, maxLines: lines, overflow: lines == null ? null : TextOverflow.ellipsis, style: const TextStyle(fontFamily: F.serif, color: Colors.white, fontSize: 19, height: 1.9)),
                if (source.isNotEmpty) Text(source, style: const TextStyle(color: C.onPrimaryMuted, fontSize: 12.5)),
                if (grade != null || onTap != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Row(children: [
                      if (grade != null)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                          decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(99)),
                          child: Text(grade, style: TextStyle(color: C.goldLight, fontWeight: FontWeight.w700, fontSize: 12)),
                        ),
                      const Spacer(),
                      if (onTap != null) Text('اقرأه كاملًا ←', style: TextStyle(color: C.goldLight, fontWeight: FontWeight.w700, fontSize: 13)),
                    ]),
                  ),
              ]),
            ),
          ]),
        ),
      );

  // «text» — رواه مسلم  →  text / رواه مسلم
  static String _hadithText(Map h) => h['text'].toString().split(' — ').first.trim();
  static String _hadithSource(Map h) {
    final p = h['text'].toString().split(' — ');
    return p.length > 1 ? p.sublist(1).join(' — ').trim() : '';
  }
}

/// The dhikr of the day on a night sky, with swinging lanterns and a shining button.
class _ZikrCard extends StatelessWidget {
  final String text;
  final VoidCallback onTasbih;
  const _ZikrCard({required this.text, required this.onTasbih});
  @override
  Widget build(BuildContext context) => Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [heroFrameLight, heroFrame], begin: Alignment.topRight, end: Alignment.bottomLeft),
          borderRadius: BorderRadius.circular(R.xl),
          boxShadow: raisedShadow,
        ),
        child: Stack(children: [
          Positioned.fill(child: CustomPaint(painter: StarPattern(C.goldSoft.withValues(alpha: 0.06), step: 36, radius: 10))),
          const PositionedDirectional(end: 22, top: 0, child: Swing(degrees: 8, ms: 3600, child: Lantern(size: 30))),
          const PositionedDirectional(end: 58, top: 0, child: Opacity(opacity: 0.7, child: Swing(degrees: 9, ms: 4200, delayMs: 500, child: Lantern(size: 22)))),
          Padding(
            padding: const EdgeInsets.fromLTRB(S.xl, S.xl + 8, S.xl, S.xl),
            child: Column(children: [
              Text('ذكر اليوم', style: TextStyle(color: C.goldLight, fontSize: 12.5, fontWeight: FontWeight.w600)),
              Text(text, textAlign: TextAlign.center, style: const TextStyle(fontFamily: F.serif, fontWeight: FontWeight.w700, fontSize: 28, height: 1.8, color: Colors.white)),
              const SizedBox(height: S.sm),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                PressScale(
                  onTap: onTasbih,
                  haptic: true,
                  child: Container(
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(color: C.goldFill, borderRadius: BorderRadius.circular(99)),
                    child: const Stack(children: [
                      Shine(everyMs: 3000, opacity: 0.6),
                      Padding(padding: EdgeInsets.symmetric(horizontal: S.xl, vertical: 7), child: Text('سبّح الآن', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700))),
                    ]),
                  ),
                ),
                const SizedBox(width: S.sm),
                ShareCardButton(ShareContent(label: 'ذكر اليوم', text: text, source: 'سبّح وشارك الأجر'), color: C.goldOnDark),
              ]),
            ]),
          ),
        ]),
      );
}

/// The few minutes between an adhan and its iqama: a live countdown with a bar that fills up.
class _IqamaCard extends StatelessWidget {
  final String prayer;
  final DateTime at;
  final double progress;
  final VoidCallback onTap;
  const _IqamaCard({required this.prayer, required this.at, required this.progress, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return PressScale(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.fromLTRB(S.lg, S.md, S.lg, S.md),
        decoration: BoxDecoration(
          gradient: const LinearGradient(begin: Alignment.topRight, end: Alignment.bottomLeft, colors: G.gold),
          borderRadius: BorderRadius.circular(R.lg),
          boxShadow: raisedShadow,
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            const Pulse(child: Icon(Icons.mosque_rounded, color: Colors.white, size: 30)),
            const SizedBox(width: S.md),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('إقامة صلاة $prayer بعد', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 15)),
                const Text('اضغط لضبط وقت الإقامة', maxLines: 1, style: TextStyle(color: C.onFillSoft, fontSize: 12)),
              ]),
            ),
            LiveCountdown(to: at, format: (l) {
              final s = l.inSeconds.clamp(0, 99 * 60);
              return '${toAr(two(s ~/ 60))}:${toAr(two(s % 60))}';
            }, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 30, fontFeatures: [FontFeature.tabularFigures()])),
          ]),
          const SizedBox(height: S.sm),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(value: progress.clamp(0.0, 1.0), minHeight: 6, color: Colors.white, backgroundColor: Colors.white24),
          ),
        ]),
      ),
    );
  }
}

/// Half-width card on the home screen: a gradient icon, a title and a one-line status.
class _DuoCard extends StatelessWidget {
  final IconData icon;
  final List<Color> colors;
  final String title, status;
  final bool done;
  final VoidCallback onTap;
  const _DuoCard({required this.icon, required this.colors, required this.title, required this.status, required this.done, required this.onTap});

  @override
  Widget build(BuildContext context) => AppCard(
        onTap: onTap,
        padding: const EdgeInsets.all(S.md),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            GradientIcon(icon, colors, size: 40, glyph: glyphFor(label: title, icon: icon)),
            const Spacer(),
            if (!done) Pulse(child: Container(width: 9, height: 9, decoration: BoxDecoration(color: C.gold, shape: BoxShape.circle))),
          ]),
          const SizedBox(height: S.sm),
          Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
          const SizedBox(height: 2),
          Text(status, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: done ? C.primary : C.gold, fontWeight: FontWeight.w700, fontSize: 12.5)),
        ]),
      );
}
