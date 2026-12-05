import 'dart:async';
import 'package:material_ui/material_ui.dart';
import '../data/repo.dart';
import '../routes.dart';
import '../services/notify.dart';
import '../services/challenges.dart';
import '../services/prayer.dart';
import '../services/seasons.dart';
import '../services/tracker.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../widgets/share_card.dart';
import '../widgets/ui.dart';
import 'azkar.dart';
import 'challenges.dart';
import 'seasons.dart';
import 'learn.dart';
import 'library.dart';
import 'misc.dart';
import 'prayer_guide.dart';
import 'settings.dart';
import 'tasbih.dart';
import 'tracker.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  City? city;
  PrayerDay? today;
  List<String> prayed = [];
  Timer? timer;
  Map<String, dynamic>? ayah; // {s, a, text, surah}
  Map<String, dynamic>? nasiha;
  int goalsDone = 0;
  SeasonStatus? season;
  Map? seasonContent;
  int challengesActive = 0;
  ({bool during, int day, DateTime start, int startsIn, bool eid, int hijriYear})? ramadan;

  @override
  void initState() {
    super.initState();
    _load();
    WidgetsBinding.instance.addObserver(this);
    timer = Timer.periodic(const Duration(seconds: 1), (_) => mounted ? setState(() {}) : null);
  }

  /// Back in the app: a «صلّيت» button pressed in the notification (or a new day) changed what to show.
  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    timer?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    final c = await Prayer.city();
    final d = Prayer.dayFor(c, DateTime.now(), hijriOffset: await Prayer.hijriOffset());
    final p = await Tracker.prayedOn(dateKey());
    // Ayah and nasiha of the day.
    final daily = (await Repo.load('daily_ayat'))['DAILY_AYAT'] as List;
    final doy = DateTime.now().difference(DateTime(DateTime.now().year)).inDays;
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
    final rec = await Tracker.day(dateKey());
    final hb = rec['habits'] as Map;
    final goals = (p.length == 5 ? 1 : 0) + (hb['morningAzkar'] == true ? 1 : 0) + (hb['eveningAzkar'] == true ? 1 : 0) + (hb['quran'] == true ? 1 : 0);
    final off = await Prayer.hijriOffset();
    final seasonsData = (await Repo.load('seasons'))['SEASONS'];
    final now0 = allSeasons(off).where((x) => x.active).firstOrNull;
    final chs = (await Challenges.store()).length;
    final ram = ramadanInfo(off);
    if (!mounted) return;
    setState(() {
      city = c;
      today = d;
      prayed = p;
      ayah = {'s': pick[0], 'a': pick[1], 'text': text ?? '', 'surah': (q['surahs'] as List)[pick[0] - 1]['name']};
      nasiha = n[doy % n.length];
      goalsDone = goals;
      season = now0;
      seasonContent = seasonsData;
      challengesActive = chs;
      ramadan = ram;
    });
  }

  Future<void> _togglePrayer(String key) async {
    final done = prayed.contains(key);
    await Tracker.setPrayer(dateKey(), key, done ? 0 : 1);
    if (!done) await clearPrayerAlerts(dateKey(), key); // take down the alert and its nudges
    setState(() => done ? prayed.remove(key) : prayed.add(key));
    Notify.sync();
  }

  @override
  Widget build(BuildContext context) {
    final d = today;
    final now = DateTime.now();
    String? nextKey;
    DateTime? nextAt;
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
    }
    final left = nextAt?.difference(now);
    final morning = now.hour < 12;

    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _load,
          child: ListView(padding: const EdgeInsets.fromLTRB(S.lg, S.md, S.lg, 40), children: [
            Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('صدقة جارية', style: TextStyle(fontFamily: F.serif, fontWeight: FontWeight.w700, fontSize: 26, color: C.primary)),
                  Text('أجرٌ لا ينقطع', style: mutedStyle.copyWith(fontSize: 12)),
                ]),
              ),
              IconButton(onPressed: () => go(context, const SettingsScreen()), icon: const Icon(Icons.notifications_none_rounded, color: C.primary)),
            ]),
            const SizedBox(height: S.sm),
            const Text('السلام عليكم ورحمة الله', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 19)),
            if (d != null)
              Text(
                '${weekdays[d.weekday]} ${toAr(d.hijriDay)} ${hijriMonths[d.hijriMonth - 1]} ${toAr(d.hijriYear)}هـ · ${toAr(now.day)} ${gregMonths[now.month - 1]}',
                style: mutedStyle,
              ),
            const SizedBox(height: S.md),
            if (d != null && nextKey != null && left != null)
              HeroBanner(
                kicker: 'الصلاة القادمة · ${city?.name ?? ''}',
                title: '${prayerNames[nextKey]} — ${clock(nextAt!)}',
                subtitle: 'بعد ${toAr(left.inHours)} س ${toAr(left.inMinutes % 60)} د ${toAr(left.inSeconds % 60)} ث',
                icon: Icons.mosque_rounded,
                child: Row(children: [
                  for (final k in ['Fajr', 'Sunrise', 'Dhuhr', 'Asr', 'Maghrib', 'Isha'])
                    Expanded(
                      child: GestureDetector(
                        onTap: k == 'Sunrise' ? null : () => _togglePrayer(k),
                        child: Container(
                          margin: const EdgeInsets.symmetric(horizontal: 2),
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          decoration: BoxDecoration(
                            color: k == nextKey ? C.goldSoft : Colors.white.withValues(alpha: 0.10),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Column(children: [
                            Text(prayerNames[k]!, style: TextStyle(fontSize: 11, color: k == nextKey ? C.primaryDark : C.onPrimaryMuted)),
                            Text(clock(d.t[k]!).split(' ').first, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: k == nextKey ? C.primaryDark : Colors.white)),
                            Icon(
                              k == 'Sunrise' ? Icons.wb_twilight_rounded : (prayed.contains(k) ? Icons.check_circle_rounded : Icons.radio_button_unchecked),
                              size: 16,
                              color: k == nextKey ? C.primary : (prayed.contains(k) ? C.gold : Colors.white54),
                            ),
                          ]),
                        ),
                      ),
                    ),
                ]),
              ),
            if (d != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text('اضغط على الصلاة بعد أدائها لتسجيلها', textAlign: TextAlign.center, style: mutedStyle.copyWith(fontSize: 12))),
            const SizedBox(height: S.sm),
            AppCard(
              onTap: () async {
                await go(context, const JourneyScreen());
                _load();
              },
              child: Row(children: [
                SizedBox(
                  width: 52,
                  height: 52,
                  child: Stack(alignment: Alignment.center, children: [
                    CircularProgressIndicator(value: goalsDone / 4, strokeWidth: 5, color: C.gold, backgroundColor: C.goldSoft),
                    Text('${toAr(goalsDone)}/٤', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                  ]),
                ),
                const SizedBox(width: S.md),
                const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('رحلتك اليوم', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 17)), Text('الصلوات، الأذكار، وورد القرآن', style: mutedStyle)])),
                const Icon(Icons.chevron_left_rounded, color: C.muted),
              ]),
            ),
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
                  const IconCircle(Icons.mode_night_rounded, bg: C.goldSoft),
                  const SizedBox(width: S.md),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('اقترب رمضان', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)), Text('بعد ${arCount(ramadan!.startsIn, daysN)} — استعد بخطة ختمة', style: mutedStyle)])),
                  const Icon(Icons.chevron_left_rounded, color: C.muted),
                ]),
              ),
            ],
            const SizedBox(height: S.sm),
            const SectionTitle('ابدأ يومك'),
            const SizedBox(height: S.sm),
            TileGrid(columns: 4, [
              Tile(icon: morning ? Icons.wb_sunny_rounded : Icons.nightlight_round, label: morning ? 'أذكار الصباح' : 'أذكار المساء', onTap: () => go(context, AzkarReader(id: morning ? 'morning' : 'evening'))),
              Tile(icon: Icons.fingerprint_rounded, label: 'المسبحة', onTap: () => go(context, const TasbihScreen())),
              Tile(icon: Icons.checklist_rounded, label: 'صلواتي ${toAr(prayed.length)}/٥', onTap: () => go(context, const TrackerScreen())),
              Tile(icon: Icons.explore_rounded, label: 'القبلة', onTap: () => go(context, const QiblaScreen())),
              Tile(icon: Icons.favorite_rounded, label: 'صلِّ على النبي ﷺ', onTap: () => go(context, routeFor('/salawat')!)),
              Tile(icon: Icons.healing_rounded, label: 'الرقية الشرعية', onTap: () => go(context, routeFor('/ruqyah')!)),
              Tile(icon: Icons.menu_book_rounded, label: 'المصحف', onTap: () => go(context, routeFor('/mushaf')!)),
              Tile(icon: Icons.shield_rounded, label: 'حصن المسلم', onTap: () => go(context, routeFor('/hisn')!)),
            ]),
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
            if (nasiha != null) ...[
              const SectionTitle('نصيحة اليوم'),
              const SizedBox(height: S.sm),
              AppCard(
                onTap: () => go(context, NasihaDetail(item: nasiha!)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(nasiha!['title'], style: const TextStyle(fontFamily: F.serif, fontWeight: FontWeight.w700, fontSize: 22, color: C.primary)),
                  const SizedBox(height: 4),
                  Text(nasiha!['body'], maxLines: 4, overflow: TextOverflow.ellipsis, style: bodyStyle),
                  const SizedBox(height: 6),
                  Row(children: [
                    const Expanded(child: Text('اقرأ المزيد ←', style: TextStyle(color: C.primary, fontWeight: FontWeight.w700))),
                    ShareCardButton(ShareContent(label: 'نصيحة اليوم', text: nasiha!['body'], source: nasiha!['title']), color: C.gold),
                  ]),
                ]),
              ),
            ],
            const SizedBox(height: S.sm),
            AppCard(
              color: C.goldSoft,
              onTap: () async {
                await go(context, const ChallengesScreen());
                _load();
              },
              child: Row(children: [
                const IconCircle(Icons.emoji_events_rounded, bg: Colors.white, color: C.gold),
                const SizedBox(width: S.md),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('تحديات إيمانية', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)), Text(challengesActive > 0 ? 'لديك ${toAr(challengesActive)} من التحديات الجارية' : 'عمل قليل تداوم عليه: صلاة، ذكر، صدقة…', style: mutedStyle)])),
                const Icon(Icons.chevron_left_rounded, color: C.muted),
              ]),
            ),
            const SizedBox(height: S.sm),
            TileGrid(columns: 2, [
              Tile(icon: Icons.accessibility_new_rounded, label: 'دليل الصلاة العملي', onTap: () => go(context, const PrayerGuideScreen())),
              Tile(icon: Icons.local_library_rounded, label: 'المرجع الديني', onTap: () => go(context, const LearnScreen())),
              Tile(icon: Icons.auto_stories_rounded, label: 'المكتبة الإسلامية', onTap: () => go(context, const LibraryScreen())),
              Tile(icon: Icons.podcasts_rounded, label: 'البودكاست والدروس', onTap: () => go(context, routeFor('/podcasts')!)),
            ]),
          ]),
        ),
      ),
    );
  }
}
