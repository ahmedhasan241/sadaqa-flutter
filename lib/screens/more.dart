import 'package:material_ui/material_ui.dart';
import '../routes.dart';
import '../services/tracker.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../util/platform.dart';
import '../widgets/motion.dart';
import '../widgets/ui.dart';
import 'azkar.dart';
import 'challenges.dart';
import 'hadith.dart';
import 'seasons.dart';
import 'hifz.dart';
import 'hisn.dart';
import 'learn.dart';
import 'library.dart';
import 'downloads.dart';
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
import 'blessed_times.dart';
import 'did_you_know.dart';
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
  /// One key per section, so the «انتقل إلى» chips can glide the page to it.
  final _keys = <String, GlobalKey>{};
  GlobalKey _key(String title) => _keys.putIfAbsent(title, GlobalKey.new);

  void _jump(String title) {
    final c = _keys[title]?.currentContext;
    if (c != null) Scrollable.ensureVisible(c, duration: const Duration(milliseconds: 520), curve: Curves.easeOutCubic, alignment: 0.02);
  }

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
      body: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(S.lg, S.sm, S.lg, 40), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        // v1.32: a roomy search pill, then a compact «رحلتي» strip instead of a big banner.
        PressScale(
          scale: 0.98,
          onTap: () => go(context, const UniversalSearchScreen()),
          child: Container(
            padding: const EdgeInsetsDirectional.fromSTEB(6, 6, S.md, 6),
            decoration: BoxDecoration(color: C.card, borderRadius: BorderRadius.circular(R.button + 2), border: Border.all(color: C.hairline), boxShadow: C.dark ? null : cardShadow),
            child: Row(children: [
              IconCircle(Icons.search_rounded, size: 40),
              const SizedBox(width: S.sm + 2),
              Expanded(child: Text('ابحث في القرآن والأذكار وكل التطبيق…', maxLines: 1, overflow: TextOverflow.ellipsis, style: mutedStyle)),
            ]),
          ),
        ),
        const SizedBox(height: S.md),
        AppCard(
          onTap: () => go(context, const JourneyScreen()),
          gradient: LinearGradient(colors: G.primary, begin: AlignmentDirectional.centerStart, end: AlignmentDirectional.centerEnd),
          padding: const EdgeInsets.fromLTRB(S.md, S.md, S.md, S.md),
          child: Row(children: [
            const GradientIcon(Icons.local_fire_department_rounded, G.gold, size: 46),
            const SizedBox(width: S.md),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('رحلتك مع غَرْس', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16)),
                Text(streak > 0 ? '${streak == 1 ? 'يوم واحد' : '${toAr(streak)} ${daysWord(streak)}'} على التوالي · صلواتك وأعمالك اليوم' : 'صلواتك وأعمالك اليوم في مكان واحد', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: C.onPrimaryMuted, fontSize: 12.5)),
              ]),
            ),
            Container(
              padding: const EdgeInsetsDirectional.only(start: 12, end: 6, top: 5, bottom: 5),
              decoration: BoxDecoration(color: C.goldFill, borderRadius: BorderRadius.circular(99)),
              child: const Row(mainAxisSize: MainAxisSize.min, children: [
                Text('رحلتي', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 13)),
                Icon(Icons.chevron_right_rounded, color: Colors.white, size: 18),
              ]),
            ),
          ]),
        ),
        const SizedBox(height: S.md),
        // «انتقل إلى»: one tap glides to a section.
        ChipBar<String>(items: [for (final s in sections) (s.$1, s.$1), ('الإعدادات', 'الإعدادات')], value: null, onChanged: _jump),
        ValueListenableBuilder<List<String>>(
          valueListenable: recentTiles,
          builder: (context, recent, _) {
            final all = [for (final s in sections) ...s.$4];
            final tiles = <Tile>[
              for (final l in recent) ?all.where((t) => t.label == l).firstOrNull,
            ].take(3).toList();
            if (tiles.isEmpty) return const SizedBox.shrink();
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const SizedBox(height: S.sm),
              const SectionTitle('آخر ما فتحته'),
              const SizedBox(height: S.sm),
              TileGrid(tiles),
            ]);
          },
        ),
        for (final s in sections) ...[
          const SizedBox(height: S.sm),
          SectionTitle(s.$1, key: _key(s.$1)),
          const SizedBox(height: S.sm),
          TileGrid(limit: s.$3, id: s.$2, s.$4),
        ],
        const SizedBox(height: S.sm),
        SectionTitle('الإعدادات', key: _key('الإعدادات')),
        const SizedBox(height: S.sm),
        // One grouped card with two rows, instead of a card each.
        AppCard(
          padding: EdgeInsets.zero,
          child: Column(children: [
            _row(Icons.notifications_active_rounded, 'الإعدادات والتنبيهات', 'الأذان، الأذكار بالصوت، المدينة، التذكيرات', () => go(context, const SettingsScreen())),
            Divider(height: 1, indent: 66, color: C.hairline),
            _row(Icons.info_rounded, 'عن التطبيق', 'مجاني بالكامل بلا إعلانات ولا مدفوعات', () => go(context, const AboutScreen()), gold: true),
          ]),
        ),
        const SizedBox(height: S.lg),
        Text('غَرْس، الإصدار $appVersion، صدقة عن كل من ساهم فيه', textAlign: TextAlign.center, style: mutedStyle),
      ])),
    );
  }

  Widget _row(IconData icon, String title, String sub, VoidCallback onTap, {bool gold = false}) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(R.card),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: S.md, vertical: S.md),
          child: Row(children: [
            gold ? IconCircle(icon, bg: C.goldSoft, color: C.gold, size: 42) : IconCircle(icon, size: 42),
            const SizedBox(width: S.md),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5)),
                Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: mutedStyle.copyWith(fontSize: 12.5)),
              ]),
            ),
            Icon(Icons.chevron_right_rounded, color: C.muted),
          ]),
        ),
      );

  /// Every section of «المزيد»: title, fold id, tiles shown before «عرض المزيد», and its tiles.
  List<(String, String?, int?, List<Tile>)> _sections(BuildContext context) => [
        ('غَرْسك', null, null, [
          Tile(colors: const [Color(0xFF5A6F2C), Color(0xFF3F501E)], icon: Icons.park_rounded, label: 'غِراس الجنة', onTap: () => go(context, routeFor('/garden')!)),
          Tile(colors: const [Color(0xFFCF7A4E), Color(0xFF9E4826)], icon: Icons.all_inclusive_rounded, label: 'أعمالٌ يجري أجرها', onTap: () => go(context, routeFor('/lasting-deeds')!)),
          Tile(colors: const [Color(0xFF3F5527), Color(0xFF364820)], icon: Icons.volunteer_activism_rounded, label: 'سجلّ صدقاتي', onTap: () => go(context, routeFor('/sadaqat-log')!)),
          Tile(colors: const [Color(0xFF2D6680), Color(0xFF23556B)], icon: Icons.spa_rounded, label: 'لحظة سكينة', onTap: () => go(context, routeFor('/calm')!)),
          Tile(colors: const [Color(0xFF984B29), Color(0xFF874023)], icon: Icons.favorite_rounded, label: 'نِعَم اليوم', onTap: () => go(context, routeFor('/blessings')!)),
          Tile(colors: G.rose, icon: Icons.family_restroom_rounded, label: 'صلة الرحم', onTap: () => go(context, routeFor('/kin')!)),
          Tile(colors: G.dusk, icon: Icons.markunread_mailbox_rounded, label: 'رسالة إلى نفسي', onTap: () => go(context, routeFor('/letters')!)),
          Tile(colors: G.night, icon: Icons.wallpaper_rounded, label: 'خلفيات إيمانية', onTap: () => go(context, routeFor('/wallpapers')!)),
          Tile(colors: G.dusk, icon: Icons.history_edu_rounded, label: 'وصيتي وحقوقي', onTap: () => go(context, routeFor('/wasiyya')!)),
          Tile(colors: G.sky, icon: Icons.luggage_rounded, label: 'رفيق السفر', onTap: () => go(context, routeFor('/safar')!)),
          Tile(colors: G.primary, icon: Icons.view_timeline_rounded, label: 'يومي مع الصلاة', onTap: () => go(context, routeFor('/my-day')!)),
          Tile(colors: G.rose, icon: Icons.child_care_rounded, label: 'مولودي', onTap: () => go(context, routeFor('/mawlud')!)),
          Tile(colors: G.sky, icon: Icons.healing_rounded, label: 'رفيق المريض', onTap: () => go(context, routeFor('/sick')!)),
        ]),
        ('القرآن الكريم', 'more-quran', 6, [
          Tile(colors: const [Color(0xFF557A2E), Color(0xFF2E4A17)], icon: Icons.menu_book_rounded, label: 'المصحف', onTap: () => go(context, const MushafScreen())),
          Tile(colors: const [Color(0xFF7A8F3A), Color(0xFF4B5A1F)], icon: Icons.format_list_numbered_rounded, label: 'السور والأجزاء', onTap: () => go(context, const QuranScreen())),
          Tile(colors: const [Color(0xFF557A2E), Color(0xFF2E4A17)], icon: Icons.chrome_reader_mode_rounded, label: 'التفسير', onTap: () => go(context, const TafsirIndexScreen())),
          Tile(colors: const [Color(0xFF7A8F3A), Color(0xFF4B5A1F)], icon: Icons.search_rounded, label: 'البحث في القرآن', onTap: () => go(context, const QuranSearchScreen())),
          Tile(colors: const [Color(0xFF557A2E), Color(0xFF2E4A17)], icon: Icons.task_alt_rounded, label: 'ختمة القرآن', onTap: () => go(context, const KhatmaScreen())),
          Tile(colors: const [Color(0xFF3A86A8), Color(0xFF1F4F68)], icon: Icons.insights_rounded, label: 'إحصائيات القراءة', onTap: () => go(context, routeFor('/reading-stats')!)),
          Tile(colors: const [Color(0xFF7A8F3A), Color(0xFF4B5A1F)], icon: Icons.school_rounded, label: 'الحفظ والمراجعة', onTap: () => go(context, const HifzScreen())),
          Tile(colors: const [Color(0xFF536729), Color(0xFF3F501E)], icon: Icons.psychology_alt_rounded, label: 'اختبر محفوظي', onTap: () => go(context, routeFor('/hifz-quiz')!)),
          Tile(colors: const [Color(0xFF3F5527), Color(0xFF364820)], icon: Icons.view_week_rounded, label: 'حفظي بالأجزاء', onTap: () => go(context, routeFor('/hifz-juz')!)),
          Tile(colors: const [Color(0xFF536729), Color(0xFF3F501E)], icon: Icons.event_available_rounded, label: 'خطة الحفظ', onTap: () => go(context, routeFor('/hifz-plan')!)),
          Tile(colors: const [Color(0xFF2E6B5E), Color(0xFF173D35)], icon: Icons.record_voice_over_rounded, label: 'أحكام التجويد', onTap: () => go(context, routeFor('/tajweed')!)),
          Tile(colors: const [Color(0xFF35577A), Color(0xFF1B2F44)], icon: Icons.compare_arrows_rounded, label: 'المتشابهات اللفظية', onTap: () => go(context, routeFor('/mutashabihat')!)),
          Tile(colors: const [Color(0xFF5E6B2E), Color(0xFF333B17)], icon: Icons.style_rounded, label: 'بطاقات السور', onTap: () => go(context, routeFor('/surah-cards')!)),
          Tile(colors: const [Color(0xFF9A4A2E), Color(0xFF5A2616)], icon: Icons.movie_creation_rounded, label: 'مقطع من القرآن', onTap: () => go(context, routeFor('/ayah-clip')!)),
          Tile(colors: const [Color(0xFF8A5A2E), Color(0xFF4E3016)], icon: Icons.segment_rounded, label: 'أوائل الأرباع', onTap: () => go(context, routeFor('/arbaa')!)),
          Tile(colors: const [Color(0xFF3A6E5E), Color(0xFF1C3D33)], icon: Icons.psychology_alt_rounded, label: 'اختبار السور', onTap: () => go(context, routeFor('/surah-quiz')!)),
          Tile(colors: const [Color(0xFF2F6B4F), Color(0xFF173A2A)], icon: Icons.grid_view_rounded, label: 'خريطة قراءتي', onTap: () => go(context, routeFor('/reading-map')!)),
          Tile(colors: const [Color(0xFF3F6E8C), Color(0xFF1F3F55)], icon: Icons.event_available_rounded, label: 'متى أختم؟', onTap: () => go(context, routeFor('/khatma-forecast')!)),
          Tile(colors: const [Color(0xFF4F7A4A), Color(0xFF2A4A28)], icon: Icons.format_list_numbered_rtl_rounded, label: 'قراءتي بالسور', onTap: () => go(context, routeFor('/surah-progress')!)),
          Tile(colors: const [Color(0xFF2F6B4F), Color(0xFF173A2A)], icon: Icons.auto_stories_rounded, label: 'يوميات القراءة', onTap: () => go(context, routeFor('/reading-log')!)),
          Tile(colors: const [Color(0xFF6A4E8A), Color(0xFF3A2852)], icon: Icons.my_location_rounded, label: 'موضع آية', onTap: () => go(context, routeFor('/ayah-finder')!)),
          Tile(colors: const [Color(0xFF2F6F8F), Color(0xFF173F54)], icon: Icons.sort_rounded, label: 'رتّب الآيات', onTap: () => go(context, routeFor('/ayah-order')!)),
          Tile(colors: const [Color(0xFF7A5A2E), Color(0xFF4A3417)], icon: Icons.space_bar_rounded, label: 'الكلمة الناقصة', onTap: () => go(context, routeFor('/missing-word')!)),
          Tile(colors: const [Color(0xFF3F6E5A), Color(0xFF1F3F32)], icon: Icons.skip_next_rounded, label: 'الآية التالية', onTap: () => go(context, routeFor('/next-ayah')!)),
          Tile(colors: const [Color(0xFF536729), Color(0xFF3F501E)], icon: Icons.fact_check_rounded, label: 'اختبر ما قرأت', onTap: () => go(context, routeFor('/read-quiz')!)),
          Tile(colors: const [Color(0xFF7A5A2E), Color(0xFF3F2C12)], icon: Icons.quiz_rounded, label: 'اختبر سورة', onTap: () => go(context, routeFor('/surah-test')!)),
          Tile(colors: const [Color(0xFF2D6680), Color(0xFF1A4357)], icon: Icons.fact_check_rounded, label: 'اختبر جزءًا', onTap: () => go(context, routeFor('/juz-test')!)),
          Tile(colors: const [Color(0xFF4C6B4A), Color(0xFF28402A)], icon: Icons.sort_rounded, label: 'رتّب السور', onTap: () => go(context, routeFor('/surah-order')!)),
          Tile(colors: const [Color(0xFF6B5A2E), Color(0xFF3D3214)], icon: Icons.travel_explore_rounded, label: 'مِن أي سورة؟', onTap: () => go(context, routeFor('/which-surah')!)),
          Tile(colors: const [Color(0xFF3F5527), Color(0xFF364820)], icon: Icons.explore_rounded, label: 'في أي جزء؟', onTap: () => go(context, routeFor('/which-juz')!)),
          Tile(colors: G.sky, icon: Icons.flag_rounded, label: 'بداية الجزء', onTap: () => go(context, routeFor('/juz-start')!)),
          Tile(colors: const [Color(0xFF7A4A2A), Color(0xFF4A2A14)], icon: Icons.lightbulb_rounded, label: 'احزر السورة', onTap: () => go(context, routeFor('/guess-surah')!)),
          Tile(colors: const [Color(0xFF2E5F6B), Color(0xFF173A42)], icon: Icons.last_page_rounded, label: 'خاتمة الآية', onTap: () => go(context, routeFor('/ayah-ending')!)),
          Tile(colors: const [Color(0xFF8A6A1E), Color(0xFF4E3A0C)], icon: Icons.auto_stories_rounded, label: 'سور الصلوات', onTap: () => go(context, routeFor('/prayer-surahs')!)),
          Tile(colors: const [Color(0xFF4E6B3A), Color(0xFF27391B)], icon: Icons.collections_bookmark_rounded, label: 'موضوعات القرآن', onTap: () => go(context, routeFor('/quran-topics')!)),
          Tile(colors: const [Color(0xFF6B4E8A), Color(0xFF3B2A52)], icon: Icons.emoji_objects_rounded, label: 'أمثال القرآن', onTap: () => go(context, routeFor('/amthal')!)),
          Tile(colors: const [Color(0xFF8A6A2E), Color(0xFF4F3B14)], icon: Icons.place_rounded, label: 'أماكن في القرآن', onTap: () => go(context, routeFor('/amakin')!)),
          Tile(colors: const [Color(0xFF2E6B5E), Color(0xFF163B33)], icon: Icons.campaign_rounded, label: 'نداءات المؤمنين', onTap: () => go(context, routeFor('/nidaa')!)),
          Tile(colors: const [Color(0xFF2F5F7A), Color(0xFF17323F)], icon: Icons.public_rounded, label: 'نداءات للناس', onTap: () => go(context, routeFor('/nidaa-nas')!)),
          Tile(colors: const [Color(0xFF3F5E8C), Color(0xFF1F3354)], icon: Icons.mosque_rounded, label: 'سجدات التلاوة', onTap: () => go(context, routeFor('/sajdat')!)),
          Tile(colors: const [Color(0xFF5E7A3A), Color(0xFF2F3F1C)], icon: Icons.pets_rounded, label: 'حيوانات في القرآن', onTap: () => go(context, routeFor('/hayawan')!)),
          Tile(colors: const [Color(0xFF4E7A2E), Color(0xFF294515)], icon: Icons.park_rounded, label: 'نباتات وثمار في القرآن', onTap: () => go(context, routeFor('/nabat')!)),
          Tile(colors: const [Color(0xFF7A4A3A), Color(0xFF45261C)], icon: Icons.verified_rounded, label: 'أقسام القرآن', onTap: () => go(context, routeFor('/aqsam')!)),
          Tile(colors: const [Color(0xFF8A4E6B), Color(0xFF52293D)], icon: Icons.forum_rounded, label: 'أسئلة في القرآن', onTap: () => go(context, routeFor('/asila')!)),
          Tile(colors: const [Color(0xFF2E7A7A), Color(0xFF174545)], icon: Icons.checklist_rounded, label: 'وصايا القرآن', onTap: () => go(context, routeFor('/wasaya')!)),
          Tile(colors: const [Color(0xFFB0656F), Color(0xFF6B2F38)], icon: Icons.woman_rounded, label: 'نساء في القرآن', onTap: () => go(context, routeFor('/nisaa')!)),
          Tile(colors: const [Color(0xFF5B6CC0), Color(0xFF2D376E)], icon: Icons.cloud_rounded, label: 'الملائكة في القرآن', onTap: () => go(context, routeFor('/malaika')!)),
          Tile(colors: const [Color(0xFF55697A), Color(0xFF2B3742)], icon: Icons.hourglass_bottom_rounded, label: 'سنن الله', onTap: () => go(context, routeFor('/sunan')!)),
          Tile(colors: const [Color(0xFF3A9A72), Color(0xFF1C5A40)], icon: Icons.local_florist_rounded, label: 'الجنة في القرآن', onTap: () => go(context, routeFor('/jannah')!)),
          Tile(colors: const [Color(0xFF7A4A8C), Color(0xFF3E2450)], icon: Icons.balance_rounded, label: 'يوم القيامة في القرآن', onTap: () => go(context, routeFor('/qiyama')!)),
          Tile(colors: const [Color(0xFF1E5F9E), Color(0xFF0D2F52)], icon: Icons.wb_sunny_rounded, label: 'آيات الكون في القرآن', onTap: () => go(context, routeFor('/kawn')!)),
          Tile(colors: const [Color(0xFF2E7D5B), Color(0xFF16402E)], icon: Icons.light_rounded, label: 'محمد ﷺ في القرآن', onTap: () => go(context, routeFor('/rasul')!)),
          Tile(colors: const [Color(0xFFB04A5A), Color(0xFF6B2531)], icon: Icons.favorite_rounded, label: 'القلوب في القرآن', onTap: () => go(context, routeFor('/qulub')!)),
          Tile(colors: const [Color(0xFF4A4F6B), Color(0xFF23263A)], icon: Icons.shield_rounded, label: 'الشيطان في القرآن', onTap: () => go(context, routeFor('/shaytan')!)),
          Tile(colors: const [Color(0xFFB5452A), Color(0xFF6E2213)], icon: Icons.local_fire_department_rounded, label: 'النار في القرآن', onTap: () => go(context, routeFor('/nar')!)),
          Tile(colors: const [Color(0xFF3D8A7E), Color(0xFF1D4A43)], icon: Icons.restart_alt_rounded, label: 'التوبة في القرآن', onTap: () => go(context, routeFor('/tawba')!)),
          Tile(colors: const [Color(0xFF3A6EA5), Color(0xFF1C3A5E)], icon: Icons.history_edu_rounded, label: 'العلم في القرآن', onTap: () => go(context, routeFor('/ilm')!)),
          Tile(colors: const [Color(0xFF7A5A1E), Color(0xFF45320F)], icon: Icons.quiz_rounded, label: 'اختبار شامل', onTap: () => go(context, routeFor('/ayat-quiz')!)),
          Tile(colors: const [Color(0xFF7A4E9C), Color(0xFF4A2C66)], icon: Icons.edit_note_rounded, label: 'التسميع بالكتابة', onTap: () => go(context, routeFor('/recite-write')!)),
          Tile(colors: const [Color(0xFFCF7A4E), Color(0xFF9E4826)], icon: Icons.auto_stories_rounded, label: 'ورد البقرة اليومي', onTap: () => go(context, routeFor('/baqara')!)),
          Tile(colors: const [Color(0xFF557A2E), Color(0xFF2E4A17)], icon: Icons.headphones_rounded, label: 'الاستماع', onTap: () => go(context, const ListenScreen())),
          Tile(colors: const [Color(0xFF7A8F3A), Color(0xFF4B5A1F)], icon: Icons.radio_rounded, label: 'الإذاعات', onTap: () => go(context, const RadioScreen())),
          Tile(colors: const [Color(0xFF4F6B3A), Color(0xFF2C4020)], icon: Icons.download_for_offline_rounded, label: 'التنزيلات', onTap: () => go(context, const DownloadsScreen())),
          Tile(colors: const [Color(0xFF5B5BA8), Color(0xFF33336E)], icon: Icons.menu_book_rounded, label: 'قصص القرآن', onTap: () => go(context, routeFor('/quran-stories')!)),
          Tile(colors: const [Color(0xFF7A8F3A), Color(0xFF4B5A1F)], icon: Icons.auto_awesome_rounded, label: 'فضائل السور', onTap: () => go(context, routeFor('/surah-virtues')!)),
        ]),
        ('العبادات والأذكار', 'more-worship', 6, [
          Tile(colors: const [Color(0xFF5A6F2C), Color(0xFF445622)], icon: Icons.schedule_rounded, label: 'مواقيت الصلاة', onTap: () => go(context, routeFor('/prayer-times')!)),
          Tile(colors: const [Color(0xFF6B4E8A), Color(0xFF3B2A52)], icon: Icons.access_time_filled_rounded, label: 'أوقات الفضل اليوم', onTap: () => go(context, const BlessedTimesScreen())),
          Tile(colors: const [Color(0xFF2B3A6B), Color(0xFF0B1226)], icon: Icons.wb_sunny_rounded, label: 'أذكار الصباح', onTap: () => go(context, const AzkarReader(id: 'morning'))),
          Tile(colors: const [Color(0xFF2B3A6B), Color(0xFF0B1226)], icon: Icons.shield_rounded, label: 'حصن المسلم', onTap: () => go(context, const HisnScreen())),
          Tile(colors: const [Color(0xFFCF7A4E), Color(0xFF9E4826)], icon: Icons.accessibility_new_rounded, label: 'دليل الصلاة', onTap: () => go(context, const PrayerGuideScreen())),
          Tile(colors: G.night, icon: Icons.mosque_rounded, label: 'صلاة الجنازة', onTap: () => go(context, routeFor('/janazah')!)),
          Tile(colors: G.dusk, icon: Icons.replay_rounded, label: 'سجود السهو', onTap: () => go(context, routeFor('/sahw')!)),
          Tile(colors: G.dusk, icon: Icons.directions_walk_rounded, label: 'فاتتني ركعة', onTap: () => go(context, routeFor('/masbuq')!)),
          Tile(colors: const [Color(0xFF3F5527), Color(0xFF364820)], icon: Icons.fingerprint_rounded, label: 'المسبحة', onTap: () => go(context, const TasbihScreen())),
          Tile(colors: G.primary, icon: Icons.signpost_rounded, label: 'صلاة الاستخارة', onTap: () => go(context, routeFor('/istikhara')!)),
          Tile(colors: const [Color(0xFF3F5527), Color(0xFF364820)], icon: Icons.local_library_rounded, label: 'موسوعة الأدعية', onTap: () => go(context, const DuaLibraryScreen())),
          if (androidAlerts) Tile(colors: const [Color(0xFFCF7A4E), Color(0xFF9E4826)], icon: Icons.alarm_rounded, label: 'منبهات الصلاة', onTap: () => go(context, routeFor('/alarms')!)),
          Tile(colors: const [Color(0xFF3A86A8), Color(0xFF1F4F68)], icon: Icons.mosque_rounded, label: 'المساجد القريبة', onTap: () => go(context, routeFor('/mosques')!)),
          Tile(colors: const [Color(0xFF7BA05B), Color(0xFF4E7034)], icon: Icons.flight_takeoff_rounded, label: 'دليل العمرة والحج', onTap: () => go(context, routeFor('/manasik')!)),
          Tile(colors: G.gold, icon: Icons.festival_rounded, label: 'أضحيتي', onTap: () => go(context, routeFor('/udhiya')!)),
          Tile(colors: const [Color(0xFF24486B), Color(0xFF12273D)], icon: Icons.nights_stay_rounded, label: 'صيام التطوع', onTap: () => go(context, routeFor('/fasting')!)),
          Tile(colors: const [Color(0xFF2B3A6B), Color(0xFF0B1226)], icon: Icons.wb_twilight_rounded, label: 'السنن اليومية', onTap: () => go(context, routeFor('/sunnah-daily')!)),
          Tile(colors: const [Color(0xFF24486B), Color(0xFF12273D)], icon: Icons.bedtime_rounded, label: 'سنن النوم', onTap: () => go(context, routeFor('/sleep-sunnah')!)),
          Tile(colors: const [Color(0xFF24486B), Color(0xFF12273D)], icon: Icons.nights_stay_rounded, label: 'رأيت رؤيا', onTap: () => go(context, routeFor('/ruya')!)),
          Tile(colors: const [Color(0xFF4A5D23), Color(0xFF3F501E)], icon: Icons.mosque_rounded, label: 'سنن يوم الجمعة', onTap: () => go(context, routeFor('/jumuah')!)),
          Tile(colors: const [Color(0xFF3F5527), Color(0xFF364820)], icon: Icons.volunteer_activism_rounded, label: 'دعواتي', onTap: () => go(context, routeFor('/my-duas')!)),
          Tile(colors: const [Color(0xFFC4685E), Color(0xFF8C3B33)], icon: Icons.favorite_rounded, label: 'آيات لمشاعرك', onTap: () => go(context, routeFor('/feelings')!)),
          Tile(colors: const [Color(0xFF3F5527), Color(0xFF364820)], icon: Icons.back_hand_rounded, label: 'آداب الدعاء', onTap: () => go(context, routeFor('/dua-guide')!)),
          Tile(colors: const [Color(0xFF2B3A6B), Color(0xFF0B1226)], icon: Icons.checklist_rounded, label: 'متابعة العبادات', onTap: () => go(context, const TrackerScreen())),
          Tile(colors: const [Color(0xFF3A86A8), Color(0xFF1F4F68)], icon: Icons.family_restroom_rounded, label: 'صلاة الأسرة', onTap: () => go(context, routeFor('/family-prayers')!)),
          Tile(colors: const [Color(0xFF24486B), Color(0xFF12273D)], icon: Icons.fact_check_rounded, label: 'محاسبة النفس', onTap: () => go(context, routeFor('/muhasaba')!)),
          Tile(colors: const [Color(0xFFCF7A4E), Color(0xFF9E4826)], icon: Icons.favorite_rounded, label: 'الصلاة على النبي ﷺ', onTap: () => go(context, const SalawatScreen())),
          Tile(colors: const [Color(0xFF2B3A6B), Color(0xFF0B1226)], icon: Icons.healing_rounded, label: 'الرقية الشرعية', onTap: () => go(context, const RuqyahScreen())),
          Tile(colors: const [Color(0xFF3F5527), Color(0xFF364820)], icon: Icons.volunteer_activism_rounded, label: 'أدعية القرآن', onTap: () => go(context, const QuranDuasScreen())),
          Tile(colors: const [Color(0xFFCF7A4E), Color(0xFF9E4826)], icon: Icons.workspace_premium_rounded, label: 'أعمال بأجور عظيمة', onTap: () => go(context, const DeedsScreen())),
        ]),
        ('أدوات ومحفوظات', null, null, [
          Tile(colors: const [Color(0xFF3A86A8), Color(0xFF1F4F68)], icon: Icons.manage_search_rounded, label: 'البحث الشامل', onTap: () => go(context, const UniversalSearchScreen())),
          Tile(colors: const [Color(0xFFCF7A4E), Color(0xFF9E4826)], icon: Icons.favorite_rounded, label: 'مفضلاتي', onTap: () => go(context, const SavedScreen())),
          Tile(colors: const [Color(0xFF3A86A8), Color(0xFF1F4F68)], icon: Icons.event_repeat_rounded, label: 'محوّل التاريخ', onTap: () => go(context, const DateConverterScreen())),
          Tile(colors: const [Color(0xFFCF7A4E), Color(0xFF9E4826)], icon: Icons.card_giftcard_rounded, label: 'بطاقات التهنئة', onTap: () => go(context, routeFor('/greetings')!)),
          Tile(colors: const [Color(0xFF3A86A8), Color(0xFF1F4F68)], icon: Icons.calculate_rounded, label: 'حاسبة الزكاة', onTap: () => go(context, const ZakatScreen())),
          Tile(colors: const [Color(0xFF4A5D23), Color(0xFF3F501E)], icon: Icons.account_balance_rounded, label: 'حاسبة المواريث', onTap: () => go(context, routeFor('/mawarith')!)),
          Tile(colors: const [Color(0xFF984B29), Color(0xFF7A361B)], icon: Icons.balance_rounded, label: 'الكفارات', onTap: () => go(context, routeFor('/kaffarat')!)),
          Tile(colors: const [Color(0xFF3F5527), Color(0xFF364820)], icon: Icons.history_rounded, label: 'قضاء الفوائت', onTap: () => go(context, const QadaScreen())),
          Tile(colors: const [Color(0xFFCF7A4E), Color(0xFF9E4826)], icon: Icons.explore_rounded, label: 'القبلة', onTap: () => go(context, const QiblaScreen())),
        ]),
        ('العلم والمعرفة', 'more-knowledge', 6, [
          Tile(colors: const [Color(0xFF5B5BA8), Color(0xFF33336E)], icon: Icons.auto_stories_rounded, label: 'المكتبة الإسلامية', onTap: () => go(context, const LibraryScreen())),
          Tile(colors: const [Color(0xFF7A4E9C), Color(0xFF4A2C66)], icon: Icons.local_library_rounded, label: 'المرجع الديني', onTap: () => go(context, const LearnScreen())),
          Tile(colors: const [Color(0xFF3A86A8), Color(0xFF1F4F68)], icon: Icons.tips_and_updates_rounded, label: 'هل تعلم؟', onTap: () => go(context, const DidYouKnowScreen())),
          Tile(colors: const [Color(0xFF9A7440), Color(0xFF5A3F18)], icon: Icons.auto_stories_rounded, label: 'قصص الأنبياء', onTap: () => go(context, routeFor('/prophets')!)),
          Tile(colors: const [Color(0xFF557A2E), Color(0xFF2E4A17)], icon: Icons.mosque_rounded, label: 'السيرة النبوية', onTap: () => go(context, routeFor('/seerah')!)),
          Tile(colors: const [Color(0xFFA8532F), Color(0xFF6E3018)], icon: Icons.timeline_rounded, label: 'رتّب أحداث السيرة', onTap: () => go(context, routeFor('/seerah-order')!)),
          Tile(colors: const [Color(0xFF6A4E8A), Color(0xFF3B2A52)], icon: Icons.person_search_rounded, label: 'مَن هو؟', onTap: () => go(context, routeFor('/who-is')!)),
          Tile(colors: const [Color(0xFF2F6F8F), Color(0xFF173F54)], icon: Icons.compare_arrows_rounded, label: 'وصّل', onTap: () => go(context, routeFor('/match')!)),
          Tile(colors: const [Color(0xFF7A3F5A), Color(0xFF4A2236)], icon: Icons.school_rounded, label: 'اختباراتي', onTap: () => go(context, routeFor('/my-quizzes')!)),
          Tile(colors: const [Color(0xFF954A41), Color(0xFF73302A)], icon: Icons.rule_rounded, label: 'أخطائي', onTap: () => go(context, routeFor('/mistakes')!)),
          Tile(colors: const [Color(0xFF7A3E5A), Color(0xFF4A2236)], icon: Icons.pie_chart_rounded, label: 'أين أخطئ؟', onTap: () => go(context, routeFor('/mistake-map')!)),
          Tile(colors: const [Color(0xFF8A5A2E), Color(0xFF523417)], icon: Icons.style_rounded, label: 'بطاقات المراجعة', onTap: () => go(context, routeFor('/flashcards')!)),
          Tile(colors: const [Color(0xFF5B6B2E), Color(0xFF333D18)], icon: Icons.shuffle_rounded, label: 'الاختبار المنوّع', onTap: () => go(context, routeFor('/mixed-quiz')!)),
          Tile(colors: const [Color(0xFF954A41), Color(0xFF73302A)], icon: Icons.tune_rounded, label: 'اختبار مخصّص', onTap: () => go(context, routeFor('/custom-quiz')!)),
          Tile(colors: const [Color(0xFF8A4E3C), Color(0xFF54291E)], icon: Icons.rule_folder_rounded, label: 'صح أم خطأ', onTap: () => go(context, routeFor('/true-false')!)),
          Tile(colors: const [Color(0xFF9A6A1E), Color(0xFF5C3E0E)], icon: Icons.timer_rounded, label: 'سباق الدقيقة', onTap: () => go(context, routeFor('/minute-race')!)),
          Tile(colors: const [Color(0xFF3E6A5A), Color(0xFF1F3F34)], icon: Icons.today_rounded, label: 'تحدي اليوم', onTap: () => go(context, routeFor('/daily-challenge')!)),
          Tile(colors: const [Color(0xFF5B6B2E), Color(0xFF343F17)], icon: Icons.checklist_rounded, label: 'مراجعتي اليوم', onTap: () => go(context, routeFor('/today-review')!)),
          Tile(colors: const [Color(0xFF6A4A6B), Color(0xFF3D2A3F)], icon: Icons.insights_rounded, label: 'سجلّ الاختبارات', onTap: () => go(context, routeFor('/quiz-activity')!)),
          Tile(colors: const [Color(0xFF2D6680), Color(0xFF1A4357)], icon: Icons.percent_rounded, label: 'دقّتي في الاختبارات', onTap: () => go(context, routeFor('/quiz-accuracy')!)),
          Tile(colors: const [Color(0xFF984B29), Color(0xFF7A361B)], icon: Icons.military_tech_rounded, label: 'أوسمة الاختبارات', onTap: () => go(context, routeFor('/quiz-badges')!)),
          Tile(colors: const [Color(0xFF3F6F7A), Color(0xFF214048)], icon: Icons.insights_rounded, label: 'تقدّمي في القراءة', onTap: () => go(context, routeFor('/reading-progress')!)),
          Tile(colors: const [Color(0xFF2E6B5E), Color(0xFF173B33)], icon: Icons.light_mode_rounded, label: 'الشمائل المحمدية', onTap: () => go(context, routeFor('/shamail')!)),
          Tile(colors: const [Color(0xFF2D6E8E), Color(0xFF173E52)], icon: Icons.groups_rounded, label: 'قصص الصحابة', onTap: () => go(context, routeFor('/sahaba')!)),
          Tile(colors: const [Color(0xFF8A5A2B), Color(0xFF4E3114)], icon: Icons.history_edu_rounded, label: 'قصص من السنة', onTap: () => go(context, routeFor('/sunnah-stories')!)),
          Tile(colors: const [Color(0xFFF2A14A), Color(0xFFD9692E)], icon: Icons.child_care_rounded, label: 'ركن الطفل المسلم', onTap: () => go(context, routeFor('/kids')!)),
          Tile(colors: const [Color(0xFF5B5BA8), Color(0xFF33336E)], icon: Icons.menu_book_rounded, label: 'كتب الحديث', onTap: () => go(context, const HadithBooksScreen())),
          Tile(colors: const [Color(0xFF7A4E9C), Color(0xFF4A2C66)], icon: Icons.format_list_numbered_rtl_rounded, label: 'الأربعون النووية', onTap: () => go(context, routeFor('/nawawi')!)),
          Tile(colors: const [Color(0xFF5B5BA8), Color(0xFF33336E)], icon: Icons.psychology_rounded, label: 'احفظ الأربعين', onTap: () => go(context, routeFor('/nawawi-hifz')!)),
          Tile(colors: const [Color(0xFF6B4A2B), Color(0xFF452E18)], icon: Icons.history_edu_rounded, label: 'المتون المشروحة', onTap: () => go(context, routeFor('/matn')!)),
          Tile(colors: const [Color(0xFF2E6B8A), Color(0xFF173F55)], icon: Icons.auto_awesome_rounded, label: 'الأحاديث القدسية', onTap: () => go(context, routeFor('/qudsi')!)),
          Tile(colors: const [Color(0xFF7A4E9C), Color(0xFF4A2C66)], icon: Icons.verified_rounded, label: 'التحقق من حديث', onTap: () => go(context, const HadithCheckScreen())),
          Tile(colors: const [Color(0xFF5B5BA8), Color(0xFF33336E)], icon: Icons.lightbulb_rounded, label: 'مواعظ ونصائح', onTap: () => go(context, const NasihaScreen())),
          Tile(colors: const [Color(0xFF7A4E9C), Color(0xFF4A2C66)], icon: Icons.podcasts_rounded, label: 'البودكاست', onTap: () => go(context, const PodcastsScreen())),
          Tile(colors: const [Color(0xFF5B5BA8), Color(0xFF33336E)], icon: Icons.smart_display_rounded, label: 'يوتيوب', onTap: () => go(context, const YoutubeScreen())),
          Tile(colors: const [Color(0xFF7A4E9C), Color(0xFF4A2C66)], icon: Icons.auto_awesome_rounded, label: 'أسماء الله الحسنى', onTap: () => go(context, const NamesScreen())),
          Tile(colors: const [Color(0xFF5B5BA8), Color(0xFF33336E)], icon: Icons.quiz_rounded, label: 'اختبار الأسماء', onTap: () => go(context, routeFor('/names-quiz')!)),
          Tile(colors: const [Color(0xFF5B5BA8), Color(0xFF33336E)], icon: Icons.quiz_rounded, label: 'اختبر نفسك', onTap: () => go(context, const QuizScreen())),
          Tile(colors: const [Color(0xFF7A4E9C), Color(0xFF4A2C66)], icon: Icons.translate_rounded, label: 'معجم المصطلحات', onTap: () => go(context, const GlossaryScreen())),
          Tile(colors: const [Color(0xFF8A5A9E), Color(0xFF55306A)], icon: Icons.fact_check_rounded, label: 'اختبار المصطلحات', onTap: () => go(context, routeFor('/glossary-quiz')!)),
          Tile(colors: const [Color(0xFF5B5BA8), Color(0xFF33336E)], icon: Icons.edit_note_rounded, label: 'مفكرة الفوائد', onTap: () => go(context, const FawaidScreen())),
        ]),
        ('المواسم والهمّة', null, null, [
          Tile(colors: const [Color(0xFFC2703D), Color(0xFF8A4420)], icon: Icons.nightlight_round, label: 'مواسم الطاعات', onTap: () => go(context, const SeasonsScreen())),
          Tile(colors: const [Color(0xFF7BA05B), Color(0xFF4E7536)], icon: Icons.mode_night_rounded, label: 'رمضان', onTap: () => go(context, const RamadanScreen())),
          Tile(colors: const [Color(0xFFC2703D), Color(0xFF8A4420)], icon: Icons.checklist_rounded, label: 'خطط العبادة', onTap: () => go(context, const PlansScreen())),
          Tile(colors: const [Color(0xFF7BA05B), Color(0xFF4E7536)], icon: Icons.calendar_month_rounded, label: 'التقويم الهجري', onTap: () => go(context, const CalendarScreen())),
          Tile(colors: const [Color(0xFFC2703D), Color(0xFF8A4420)], icon: Icons.emoji_events_rounded, label: 'تحديات إيمانية', onTap: () => go(context, const ChallengesScreen())),
          Tile(colors: const [Color(0xFF7BA05B), Color(0xFF4E7536)], icon: Icons.local_fire_department_rounded, label: 'رحلتي', onTap: () => go(context, const JourneyScreen())),
          Tile(colors: const [Color(0xFF3A86A8), Color(0xFF1F4F68)], icon: Icons.assessment_rounded, label: 'تقريري الأسبوعي', onTap: () => go(context, routeFor('/weekly-report')!)),
          Tile(colors: const [Color(0xFF536729), Color(0xFF3F501E)], icon: Icons.insights_rounded, label: 'حصاد الشهر', onTap: () => go(context, routeFor('/month-report')!)),
          Tile(colors: const [Color(0xFF2E4A6E), Color(0xFF16263F)], icon: Icons.calendar_view_month_rounded, label: 'حصاد السنة', onTap: () => go(context, routeFor('/year-report')!)),
          Tile(colors: const [Color(0xFF9C7A2A), Color(0xFF5E4714)], icon: Icons.emoji_events_rounded, label: 'أرقامي القياسية', onTap: () => go(context, routeFor('/records')!)),
          Tile(colors: const [Color(0xFF6A4A6B), Color(0xFF3D2A3F)], icon: Icons.calendar_view_week_rounded, label: 'أيامي في الأسبوع', onTap: () => go(context, routeFor('/week-pattern')!)),
          Tile(colors: const [Color(0xFF9C7A2A), Color(0xFF5E4714)], icon: Icons.flag_rounded, label: 'أهداف الأسبوع', onTap: () => go(context, routeFor('/week-goals')!)),
          Tile(colors: const [Color(0xFF24486B), Color(0xFF12273D)], icon: Icons.stacked_bar_chart_rounded, label: 'أسابيعي الثمانية', onTap: () => go(context, routeFor('/week-trend')!)),
          Tile(colors: const [Color(0xFF3F4A6B), Color(0xFF232A40)], icon: Icons.event_note_rounded, label: 'سجلّ يومي', onTap: () => go(context, routeFor('/day-log')!)),
          Tile(colors: const [Color(0xFF24486B), Color(0xFF12273D)], icon: Icons.calendar_view_month_rounded, label: 'خريطة صلاتي', onTap: () => go(context, routeFor('/prayer-map')!)),
          Tile(colors: const [Color(0xFF8A5A3A), Color(0xFF55331C)], icon: Icons.grid_view_rounded, label: 'خريطة عاداتي', onTap: () => go(context, routeFor('/habit-map')!)),
          Tile(colors: const [Color(0xFF7BA05B), Color(0xFF4E7536)], icon: Icons.hourglass_bottom_rounded, label: 'عمري بالهجري', onTap: () => go(context, routeFor('/hijri-age')!)),
        ]),
      ];
}
