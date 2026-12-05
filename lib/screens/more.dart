import 'package:material_ui/material_ui.dart';
import '../routes.dart';
import '../services/tracker.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../widgets/ui.dart';
import 'azkar.dart';
import 'challenges.dart';
import 'hadith.dart';
import 'seasons.dart';
import 'hifz.dart';
import 'hisn.dart';
import 'learn.dart';
import 'library.dart';
import 'listen.dart';
import 'misc.dart';
import 'podcasts.dart';
import 'prayer_guide.dart';
import 'quiz.dart';
import 'deeds.dart';
import 'quran_duas.dart';
import 'salawat.dart';
import 'watch.dart';
import 'mushaf.dart';
import 'quran.dart';
import 'quran_extra.dart';
import 'settings.dart';
import 'tasbih.dart';
import 'tracker.dart';
import 'duas.dart';
import 'plans.dart';

/// «المزيد»: every section of the app, grouped.
class MoreScreen extends StatefulWidget {
  const MoreScreen({super.key});
  @override
  State<MoreScreen> createState() => _MoreScreenState();
}

class _MoreScreenState extends State<MoreScreen> {
  int streak = 0;

  @override
  void initState() {
    super.initState();
    Tracker.activity().then((a) => mounted ? setState(() => streak = a.$1) : null);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('المزيد')),
      body: ListView(padding: const EdgeInsets.fromLTRB(S.lg, S.sm, S.lg, 40), children: [
        HeroBanner(
          title: 'رحلتك مع صدقة جارية',
          subtitle: 'اضغط لترى صلواتك وأعمالك اليوم',
          icon: Icons.local_fire_department_rounded,
          stats: [(streak, 'أيام متتالية')],
          child: AppButton('رحلتي', color: C.gold, onPressed: () => go(context, const JourneyScreen())),
        ),
        const SectionTitle('القرآن الكريم'),
        const SizedBox(height: S.sm),
        TileGrid([
          Tile(icon: Icons.menu_book_rounded, label: 'المصحف', onTap: () => go(context, const MushafScreen())),
          Tile(icon: Icons.format_list_numbered_rounded, label: 'السور والأجزاء', onTap: () => go(context, const QuranScreen())),
          Tile(icon: Icons.chrome_reader_mode_rounded, label: 'التفسير', onTap: () => go(context, const TafsirIndexScreen())),
          Tile(icon: Icons.search_rounded, label: 'البحث في القرآن', onTap: () => go(context, const QuranSearchScreen())),
          Tile(icon: Icons.task_alt_rounded, label: 'ختمة القرآن', onTap: () => go(context, const KhatmaScreen())),
          Tile(icon: Icons.school_rounded, label: 'الحفظ والمراجعة', onTap: () => go(context, const HifzScreen())),
          Tile(icon: Icons.headphones_rounded, label: 'الاستماع', onTap: () => go(context, const ListenScreen())),
          Tile(icon: Icons.radio_rounded, label: 'الإذاعات', onTap: () => go(context, const RadioScreen())),
        ]),
        const SectionTitle('العبادات والأذكار'),
        const SizedBox(height: S.sm),
        TileGrid([
          Tile(icon: Icons.accessibility_new_rounded, label: 'دليل الصلاة', onTap: () => go(context, const PrayerGuideScreen())),
          Tile(icon: Icons.checklist_rounded, label: 'متابعة العبادات', onTap: () => go(context, const TrackerScreen())),
          Tile(icon: Icons.fingerprint_rounded, label: 'المسبحة', onTap: () => go(context, const TasbihScreen())),
          Tile(icon: Icons.favorite_rounded, label: 'الصلاة على النبي ﷺ', onTap: () => go(context, const SalawatScreen())),
          Tile(icon: Icons.healing_rounded, label: 'الرقية الشرعية', onTap: () => go(context, const RuqyahScreen())),
          Tile(icon: Icons.volunteer_activism_rounded, label: 'أدعية القرآن والأنبياء', onTap: () => go(context, const QuranDuasScreen())),
          Tile(icon: Icons.workspace_premium_rounded, label: 'أعمال بأجور عظيمة', onTap: () => go(context, const DeedsScreen())),
          Tile(icon: Icons.shield_rounded, label: 'حصن المسلم', onTap: () => go(context, const HisnScreen())),
          Tile(icon: Icons.local_library_rounded, label: 'موسوعة الأدعية', onTap: () => go(context, const DuaLibraryScreen())),
          Tile(icon: Icons.search_rounded, label: 'البحث في كل التطبيق', onTap: () => go(context, const AzkarSearchScreen())),
          Tile(icon: Icons.wb_sunny_rounded, label: 'أذكار الصباح', onTap: () => go(context, const AzkarReader(id: 'morning'))),
          Tile(icon: Icons.explore_rounded, label: 'القبلة', onTap: () => go(context, const QiblaScreen())),
          Tile(icon: Icons.calculate_rounded, label: 'حاسبة الزكاة', onTap: () => go(context, const ZakatScreen())),
        ]),
        const SectionTitle('العلم والمعرفة'),
        const SizedBox(height: S.sm),
        TileGrid([
          Tile(icon: Icons.auto_stories_rounded, label: 'المكتبة الإسلامية', onTap: () => go(context, const LibraryScreen())),
          Tile(icon: Icons.local_library_rounded, label: 'المرجع الديني', onTap: () => go(context, const LearnScreen())),
          Tile(icon: Icons.menu_book_rounded, label: 'كتب الحديث', onTap: () => go(context, const HadithBooksScreen())),
          Tile(icon: Icons.verified_rounded, label: 'التحقق من حديث', onTap: () => go(context, const HadithCheckScreen())),
          Tile(icon: Icons.lightbulb_rounded, label: 'مواعظ ونصائح', onTap: () => go(context, const NasihaScreen())),
          Tile(icon: Icons.podcasts_rounded, label: 'البودكاست', onTap: () => go(context, const PodcastsScreen())),
          Tile(icon: Icons.smart_display_rounded, label: 'دروس ومحاضرات', onTap: () => go(context, const LessonsScreen())),
          Tile(icon: Icons.auto_awesome_rounded, label: 'أسماء الله الحسنى', onTap: () => go(context, const NamesScreen())),
          Tile(icon: Icons.quiz_rounded, label: 'اختبر نفسك', onTap: () => go(context, const QuizScreen())),
        ]),
        const SectionTitle('المواسم والهمّة'),
        const SizedBox(height: S.sm),
        TileGrid([
          Tile(icon: Icons.nightlight_round, label: 'مواسم الطاعات', onTap: () => go(context, const SeasonsScreen())),
          Tile(icon: Icons.mode_night_rounded, label: 'رمضان', onTap: () => go(context, const RamadanScreen())),
          Tile(icon: Icons.checklist_rounded, label: 'خطط العبادة', onTap: () => go(context, const PlansScreen())),
          Tile(icon: Icons.calendar_month_rounded, label: 'التقويم الهجري', onTap: () => go(context, const CalendarScreen())),
          Tile(icon: Icons.emoji_events_rounded, label: 'تحديات إيمانية', onTap: () => go(context, const ChallengesScreen())),
          Tile(icon: Icons.local_fire_department_rounded, label: 'رحلتي', onTap: () => go(context, const JourneyScreen())),
        ]),
        const SectionTitle('الإعدادات'),
        const SizedBox(height: S.sm),
        AppCard(
          onTap: () => go(context, const SettingsScreen()),
          child: Row(children: [
            const IconCircle(Icons.notifications_active_rounded),
            const SizedBox(width: S.md),
            const Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('الإعدادات والتنبيهات', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                Text('الأذان، الأذكار بالصوت، المدينة، التذكيرات', style: mutedStyle),
              ]),
            ),
            Text(toAr(''), style: mutedStyle),
            const Icon(Icons.chevron_left_rounded, color: C.muted),
          ]),
        ),
        const SizedBox(height: S.lg),
        const Text('صدقة جارية · نسخة Flutter ١.٠', textAlign: TextAlign.center, style: mutedStyle),
      ]),
    );
  }
}
