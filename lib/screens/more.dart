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
import 'about.dart';
import 'fawaid.dart';
import 'glossary.dart';
import 'saved.dart';
import 'search.dart';
import 'tools.dart';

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
    loadRecentTiles();
  }

  @override
  Widget build(BuildContext context) {
    final sections = _sections(context);
    return Scaffold(
      appBar: AppBar(title: const Text('المزيد')),
      body: ListView(padding: const EdgeInsets.fromLTRB(S.lg, S.sm, S.lg, 40), children: [
        GestureDetector(
          onTap: () => go(context, const UniversalSearchScreen()),
          child: Container(
            margin: const EdgeInsets.only(bottom: S.md),
            padding: const EdgeInsets.symmetric(horizontal: S.md, vertical: 12),
            decoration: BoxDecoration(color: C.card, borderRadius: BorderRadius.circular(R.md), border: Border.all(color: C.border)),
            child: Row(children: [Icon(Icons.search_rounded, color: C.muted), SizedBox(width: 8), Expanded(child: Text('ابحث في القرآن والأذكار وكل التطبيق…', maxLines: 1, overflow: TextOverflow.ellipsis, style: mutedStyle))]),
          ),
        ),
        HeroBanner(
          title: 'رحلتك مع صدقة جارية',
          subtitle: 'اضغط لترى صلواتك وأعمالك اليوم',
          icon: Icons.local_fire_department_rounded,
          stats: [(streak, '${daysWord(streak)} على التوالي')],
          child: AppButton('رحلتي', color: C.gold, onPressed: () => go(context, const JourneyScreen())),
        ),
        ValueListenableBuilder<List<String>>(
          valueListenable: recentTiles,
          builder: (context, recent, _) {
            final all = [for (final s in sections) ...s.$4];
            final tiles = <Tile>[
              for (final l in recent) ?all.where((t) => t.label == l).firstOrNull,
            ].take(3).toList();
            if (tiles.isEmpty) return const SizedBox.shrink();
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const SectionTitle('آخر ما فتحته'),
              const SizedBox(height: S.sm),
              TileGrid(tiles),
            ]);
          },
        ),
        for (final s in sections) ...[
          SectionTitle(s.$1),
          const SizedBox(height: S.sm),
          TileGrid(limit: s.$3, id: s.$2, s.$4),
        ],
        const SectionTitle('الإعدادات'),
        const SizedBox(height: S.sm),
        AppCard(
          onTap: () => go(context, const SettingsScreen()),
          child: Row(children: [
            const IconCircle(Icons.notifications_active_rounded),
            const SizedBox(width: S.md),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('الإعدادات والتنبيهات', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                Text('الأذان، الأذكار بالصوت، المدينة، التذكيرات', style: mutedStyle),
              ]),
            ),
            Text(toAr(''), style: mutedStyle),
            Icon(Icons.chevron_right_rounded, color: C.muted),
          ]),
        ),
        const SizedBox(height: S.sm),
        AppCard(
          onTap: () => go(context, const AboutScreen()),
          child: Row(children: [
            IconCircle(Icons.info_rounded, bg: C.goldSoft, color: C.gold),
            SizedBox(width: S.md),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('عن التطبيق والمصادر', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                Text('مجاني بالكامل بلا إعلانات ولا مدفوعات · الخصوصية · المصادر والتراخيص', style: mutedStyle),
              ]),
            ),
            Icon(Icons.chevron_right_rounded, color: C.muted),
          ]),
        ),
        const SizedBox(height: S.lg),
        Text('صدقة جارية، الإصدار $appVersion، صدقة عن كل من ساهم فيه', textAlign: TextAlign.center, style: mutedStyle),
      ]),
    );
  }

  /// Every section of «المزيد»: title, fold id, tiles shown before «عرض المزيد», and its tiles.
  List<(String, String?, int?, List<Tile>)> _sections(BuildContext context) => [
        ('القرآن الكريم', 'more-quran', 6, [
          Tile(colors: const [Color(0xFF1B6B5A), Color(0xFF0E3F35)], icon: Icons.menu_book_rounded, label: 'المصحف', onTap: () => go(context, const MushafScreen())),
          Tile(colors: const [Color(0xFF2F8F74), Color(0xFF17594A)], icon: Icons.format_list_numbered_rounded, label: 'السور والأجزاء', onTap: () => go(context, const QuranScreen())),
          Tile(colors: const [Color(0xFF1B6B5A), Color(0xFF0E3F35)], icon: Icons.chrome_reader_mode_rounded, label: 'التفسير', onTap: () => go(context, const TafsirIndexScreen())),
          Tile(colors: const [Color(0xFF2F8F74), Color(0xFF17594A)], icon: Icons.search_rounded, label: 'البحث في القرآن', onTap: () => go(context, const QuranSearchScreen())),
          Tile(colors: const [Color(0xFF1B6B5A), Color(0xFF0E3F35)], icon: Icons.task_alt_rounded, label: 'ختمة القرآن', onTap: () => go(context, const KhatmaScreen())),
          Tile(colors: const [Color(0xFF3A86A8), Color(0xFF1F4F68)], icon: Icons.insights_rounded, label: 'إحصائيات القراءة', onTap: () => go(context, routeFor('/reading-stats')!)),
          Tile(colors: const [Color(0xFF2F8F74), Color(0xFF17594A)], icon: Icons.school_rounded, label: 'الحفظ والمراجعة', onTap: () => go(context, const HifzScreen())),
          Tile(colors: const [Color(0xFF7A4E9C), Color(0xFF4A2C66)], icon: Icons.edit_note_rounded, label: 'التسميع بالكتابة', onTap: () => go(context, routeFor('/recite-write')!)),
          Tile(colors: const [Color(0xFFD9A955), Color(0xFF9C6A22)], icon: Icons.auto_stories_rounded, label: 'ورد البقرة اليومي', onTap: () => go(context, routeFor('/baqara')!)),
          Tile(colors: const [Color(0xFF1B6B5A), Color(0xFF0E3F35)], icon: Icons.headphones_rounded, label: 'الاستماع', onTap: () => go(context, const ListenScreen())),
          Tile(colors: const [Color(0xFF2F8F74), Color(0xFF17594A)], icon: Icons.radio_rounded, label: 'الإذاعات', onTap: () => go(context, const RadioScreen())),
          Tile(colors: const [Color(0xFF5B5BA8), Color(0xFF33336E)], icon: Icons.menu_book_rounded, label: 'قصص القرآن', onTap: () => go(context, routeFor('/quran-stories')!)),
          Tile(colors: const [Color(0xFF2F8F74), Color(0xFF17594A)], icon: Icons.auto_awesome_rounded, label: 'فضائل السور', onTap: () => go(context, routeFor('/surah-virtues')!)),
        ]),
        ('العبادات والأذكار', 'more-worship', 6, [
          Tile(colors: const [Color(0xFF147A68), Color(0xFF0A4A40)], icon: Icons.schedule_rounded, label: 'مواقيت الصلاة', onTap: () => go(context, routeFor('/prayer-times')!)),
          Tile(colors: const [Color(0xFF2B3A6B), Color(0xFF0B1226)], icon: Icons.wb_sunny_rounded, label: 'أذكار الصباح', onTap: () => go(context, const AzkarReader(id: 'morning'))),
          Tile(colors: const [Color(0xFF2B3A6B), Color(0xFF0B1226)], icon: Icons.shield_rounded, label: 'حصن المسلم', onTap: () => go(context, const HisnScreen())),
          Tile(colors: const [Color(0xFFD9A955), Color(0xFF9C6A22)], icon: Icons.accessibility_new_rounded, label: 'دليل الصلاة', onTap: () => go(context, const PrayerGuideScreen())),
          Tile(colors: const [Color(0xFF1B5E55), Color(0xFF123E39)], icon: Icons.fingerprint_rounded, label: 'المسبحة', onTap: () => go(context, const TasbihScreen())),
          Tile(colors: const [Color(0xFF1B5E55), Color(0xFF123E39)], icon: Icons.local_library_rounded, label: 'موسوعة الأدعية', onTap: () => go(context, const DuaLibraryScreen())),
          Tile(colors: const [Color(0xFFD9A955), Color(0xFF9C6A22)], icon: Icons.alarm_rounded, label: 'منبهات الصلاة', onTap: () => go(context, routeFor('/alarms')!)),
          Tile(colors: const [Color(0xFF3A86A8), Color(0xFF1F4F68)], icon: Icons.mosque_rounded, label: 'المساجد القريبة', onTap: () => go(context, routeFor('/mosques')!)),
          Tile(colors: const [Color(0xFF7BA05B), Color(0xFF4E7034)], icon: Icons.flight_takeoff_rounded, label: 'دليل العمرة والحج', onTap: () => go(context, routeFor('/manasik')!)),
          Tile(colors: const [Color(0xFF24486B), Color(0xFF12273D)], icon: Icons.nights_stay_rounded, label: 'صيام التطوع', onTap: () => go(context, routeFor('/fasting')!)),
          Tile(colors: const [Color(0xFF2B3A6B), Color(0xFF0B1226)], icon: Icons.wb_twilight_rounded, label: 'السنن اليومية', onTap: () => go(context, routeFor('/sunnah-daily')!)),
          Tile(colors: const [Color(0xFF1F7A63), Color(0xFF0F4D3E)], icon: Icons.mosque_rounded, label: 'سنن يوم الجمعة', onTap: () => go(context, routeFor('/jumuah')!)),
          Tile(colors: const [Color(0xFF1B5E55), Color(0xFF123E39)], icon: Icons.volunteer_activism_rounded, label: 'دعواتي', onTap: () => go(context, routeFor('/my-duas')!)),
          Tile(colors: const [Color(0xFFC4685E), Color(0xFF8C3B33)], icon: Icons.favorite_rounded, label: 'آيات لمشاعرك', onTap: () => go(context, routeFor('/feelings')!)),
          Tile(colors: const [Color(0xFF1B5E55), Color(0xFF123E39)], icon: Icons.back_hand_rounded, label: 'آداب الدعاء', onTap: () => go(context, routeFor('/dua-guide')!)),
          Tile(colors: const [Color(0xFF2B3A6B), Color(0xFF0B1226)], icon: Icons.checklist_rounded, label: 'متابعة العبادات', onTap: () => go(context, const TrackerScreen())),
          Tile(colors: const [Color(0xFF3A86A8), Color(0xFF1F4F68)], icon: Icons.family_restroom_rounded, label: 'صلاة الأسرة', onTap: () => go(context, routeFor('/family-prayers')!)),
          Tile(colors: const [Color(0xFF24486B), Color(0xFF12273D)], icon: Icons.fact_check_rounded, label: 'محاسبة النفس', onTap: () => go(context, routeFor('/muhasaba')!)),
          Tile(colors: const [Color(0xFFD9A955), Color(0xFF9C6A22)], icon: Icons.favorite_rounded, label: 'الصلاة على النبي ﷺ', onTap: () => go(context, const SalawatScreen())),
          Tile(colors: const [Color(0xFF2B3A6B), Color(0xFF0B1226)], icon: Icons.healing_rounded, label: 'الرقية الشرعية', onTap: () => go(context, const RuqyahScreen())),
          Tile(colors: const [Color(0xFF1B5E55), Color(0xFF123E39)], icon: Icons.volunteer_activism_rounded, label: 'أدعية القرآن', onTap: () => go(context, const QuranDuasScreen())),
          Tile(colors: const [Color(0xFFD9A955), Color(0xFF9C6A22)], icon: Icons.workspace_premium_rounded, label: 'أعمال بأجور عظيمة', onTap: () => go(context, const DeedsScreen())),
          Tile(colors: const [Color(0xFF1B5E55), Color(0xFF123E39)], icon: Icons.history_rounded, label: 'قضاء الفوائت', onTap: () => go(context, const QadaScreen())),
        ]),
        ('أدوات ومحفوظات', null, null, [
          Tile(colors: const [Color(0xFF3A86A8), Color(0xFF1F4F68)], icon: Icons.manage_search_rounded, label: 'البحث الشامل', onTap: () => go(context, const UniversalSearchScreen())),
          Tile(colors: const [Color(0xFFD9A955), Color(0xFF9C6A22)], icon: Icons.bookmarks_rounded, label: 'المحفوظات', onTap: () => go(context, const SavedScreen())),
          Tile(colors: const [Color(0xFF3A86A8), Color(0xFF1F4F68)], icon: Icons.event_repeat_rounded, label: 'محوّل التاريخ', onTap: () => go(context, const DateConverterScreen())),
          Tile(colors: const [Color(0xFFD9A955), Color(0xFF9C6A22)], icon: Icons.card_giftcard_rounded, label: 'بطاقات التهنئة', onTap: () => go(context, routeFor('/greetings')!)),
          Tile(colors: const [Color(0xFF3A86A8), Color(0xFF1F4F68)], icon: Icons.calculate_rounded, label: 'حاسبة الزكاة', onTap: () => go(context, const ZakatScreen())),
          Tile(colors: const [Color(0xFFD9A955), Color(0xFF9C6A22)], icon: Icons.explore_rounded, label: 'القبلة', onTap: () => go(context, const QiblaScreen())),
        ]),
        ('العلم والمعرفة', 'more-knowledge', 6, [
          Tile(colors: const [Color(0xFF5B5BA8), Color(0xFF33336E)], icon: Icons.auto_stories_rounded, label: 'المكتبة الإسلامية', onTap: () => go(context, const LibraryScreen())),
          Tile(colors: const [Color(0xFF7A4E9C), Color(0xFF4A2C66)], icon: Icons.local_library_rounded, label: 'المرجع الديني', onTap: () => go(context, const LearnScreen())),
          Tile(colors: const [Color(0xFF9A7440), Color(0xFF5A3F18)], icon: Icons.auto_stories_rounded, label: 'قصص الأنبياء', onTap: () => go(context, routeFor('/prophets')!)),
          Tile(colors: const [Color(0xFF1B6B5A), Color(0xFF0E3F35)], icon: Icons.mosque_rounded, label: 'السيرة النبوية', onTap: () => go(context, routeFor('/seerah')!)),
          Tile(colors: const [Color(0xFF2D6E8E), Color(0xFF173E52)], icon: Icons.groups_rounded, label: 'قصص الصحابة', onTap: () => go(context, routeFor('/sahaba')!)),
          Tile(colors: const [Color(0xFFF2A14A), Color(0xFFD9692E)], icon: Icons.child_care_rounded, label: 'ركن الطفل المسلم', onTap: () => go(context, routeFor('/kids')!)),
          Tile(colors: const [Color(0xFF5B5BA8), Color(0xFF33336E)], icon: Icons.menu_book_rounded, label: 'كتب الحديث', onTap: () => go(context, const HadithBooksScreen())),
          Tile(colors: const [Color(0xFF7A4E9C), Color(0xFF4A2C66)], icon: Icons.format_list_numbered_rtl_rounded, label: 'الأربعون النووية', onTap: () => go(context, routeFor('/nawawi')!)),
          Tile(colors: const [Color(0xFF2E6B8A), Color(0xFF173F55)], icon: Icons.auto_awesome_rounded, label: 'الأحاديث القدسية', onTap: () => go(context, routeFor('/qudsi')!)),
          Tile(colors: const [Color(0xFF7A4E9C), Color(0xFF4A2C66)], icon: Icons.verified_rounded, label: 'التحقق من حديث', onTap: () => go(context, const HadithCheckScreen())),
          Tile(colors: const [Color(0xFF5B5BA8), Color(0xFF33336E)], icon: Icons.lightbulb_rounded, label: 'مواعظ ونصائح', onTap: () => go(context, const NasihaScreen())),
          Tile(colors: const [Color(0xFF7A4E9C), Color(0xFF4A2C66)], icon: Icons.podcasts_rounded, label: 'البودكاست', onTap: () => go(context, const PodcastsScreen())),
          Tile(colors: const [Color(0xFF5B5BA8), Color(0xFF33336E)], icon: Icons.smart_display_rounded, label: 'دروس ومحاضرات', onTap: () => go(context, const LessonsScreen())),
          Tile(colors: const [Color(0xFF7A4E9C), Color(0xFF4A2C66)], icon: Icons.auto_awesome_rounded, label: 'أسماء الله الحسنى', onTap: () => go(context, const NamesScreen())),
          Tile(colors: const [Color(0xFF5B5BA8), Color(0xFF33336E)], icon: Icons.quiz_rounded, label: 'اختبر نفسك', onTap: () => go(context, const QuizScreen())),
          Tile(colors: const [Color(0xFF7A4E9C), Color(0xFF4A2C66)], icon: Icons.translate_rounded, label: 'معجم المصطلحات', onTap: () => go(context, const GlossaryScreen())),
          Tile(colors: const [Color(0xFF5B5BA8), Color(0xFF33336E)], icon: Icons.edit_note_rounded, label: 'مفكرة الفوائد', onTap: () => go(context, const FawaidScreen())),
        ]),
        ('المواسم والهمّة', null, null, [
          Tile(colors: const [Color(0xFFC2703D), Color(0xFF8A4420)], icon: Icons.nightlight_round, label: 'مواسم الطاعات', onTap: () => go(context, const SeasonsScreen())),
          Tile(colors: const [Color(0xFF7BA05B), Color(0xFF4E7536)], icon: Icons.mode_night_rounded, label: 'رمضان', onTap: () => go(context, const RamadanScreen())),
          Tile(colors: const [Color(0xFFC2703D), Color(0xFF8A4420)], icon: Icons.checklist_rounded, label: 'خطط العبادة', onTap: () => go(context, const PlansScreen())),
          Tile(colors: const [Color(0xFF7BA05B), Color(0xFF4E7536)], icon: Icons.calendar_month_rounded, label: 'التقويم الهجري', onTap: () => go(context, const CalendarScreen())),
          Tile(colors: const [Color(0xFFC2703D), Color(0xFF8A4420)], icon: Icons.emoji_events_rounded, label: 'تحديات إيمانية', onTap: () => go(context, const ChallengesScreen())),
          Tile(colors: const [Color(0xFF7BA05B), Color(0xFF4E7536)], icon: Icons.local_fire_department_rounded, label: 'رحلتي', onTap: () => go(context, const JourneyScreen())),
        ]),
      ];
}
