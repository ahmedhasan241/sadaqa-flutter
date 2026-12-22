import 'package:material_ui/material_ui.dart';
import 'screens/azkar.dart';
import 'screens/challenges.dart';
import 'screens/seasons.dart';
import 'screens/hadith.dart';
import 'screens/hifz.dart';
import 'screens/hifz_tools.dart';
import 'screens/plan_tools.dart';
import 'screens/calm_tools.dart';
import 'screens/wallpapers.dart';
import 'screens/janazah.dart';
import 'screens/mawlud.dart';
import 'screens/my_day.dart';
import 'screens/sahw.dart';
import 'screens/sick.dart';
import 'screens/udhiya.dart';
import 'screens/ruya.dart';
import 'screens/istikhara.dart';
import 'screens/masbuq.dart';
import 'screens/safar.dart';
import 'screens/wasiyya.dart';
import 'screens/kin_tools.dart';
import 'screens/hisn.dart';
import 'screens/learn.dart';
import 'screens/library.dart';
import 'screens/downloads.dart';
import 'screens/listen.dart';
import 'screens/misc.dart';
import 'screens/podcasts.dart';
import 'screens/prayer_guide.dart';
import 'screens/quiz.dart';
import 'screens/salawat.dart';
import 'screens/deceased.dart';
import 'screens/duas.dart';
import 'screens/plans.dart';
import 'screens/watch.dart';
import 'screens/mushaf.dart';
import 'screens/quran_extra.dart';
import 'screens/deeds.dart';
import 'screens/blessed_times.dart';
import 'screens/did_you_know.dart';
import 'screens/quran_duas.dart';
import 'screens/settings.dart';
import 'screens/tasbih.dart';
import 'screens/tracker.dart';
import 'screens/alarms.dart';
import 'screens/adhan_settings.dart';
import 'screens/alert_sounds.dart';
import 'screens/custom_alerts.dart';
import 'screens/sunnah.dart';
import 'screens/about.dart';
import 'screens/fawaid.dart';
import 'screens/glossary.dart';
import 'screens/saved.dart';
import 'screens/search.dart';
import 'screens/tools.dart';
import 'screens/prayer_times.dart';
import 'screens/mosques.dart';
import 'screens/manasik.dart';
import 'screens/kaffarat.dart';
import 'screens/mawarith.dart';
import 'screens/fasting.dart';
import 'screens/prophets.dart';
import 'screens/seerah.dart';
import 'screens/my_duas.dart';
import 'screens/feelings.dart';
import 'screens/sahaba.dart';
import 'screens/daily_tools.dart';
import 'screens/family_quiz.dart';
import 'screens/game_tools.dart';
import 'screens/kids.dart';
import 'screens/kids_asma.dart';
import 'screens/kids_bedtime.dart';
import 'screens/kids_teacher.dart';
import 'screens/kids_games.dart';
import 'screens/kids_draw.dart';
import 'screens/kids_letters.dart';
import 'screens/kids_prayers.dart';
import 'screens/kids_stories.dart';
import 'screens/kids_tasbih.dart';
import 'screens/muhasaba.dart';
import 'screens/greetings.dart';
import 'screens/quran_stories.dart';
import 'screens/nawawi.dart';
import 'screens/matn.dart';
import 'screens/jumuah.dart';
import 'screens/family_prayers.dart';
import 'screens/baqara_wird.dart';
import 'screens/recite_write.dart';
import 'screens/reading_stats.dart';
import 'screens/weekly_report.dart';
import 'screens/sleep_sunnah.dart';
import 'screens/extra_tools.dart';
import 'screens/life_tools.dart';
import 'screens/record_tools.dart';
import 'screens/progress_tools.dart';
import 'screens/review_tools.dart';
import 'screens/revise_tools.dart';
import 'screens/custom_tools.dart';
import 'screens/insight_tools.dart';
import 'screens/journal_tools.dart';
import 'screens/juz_tools.dart';
import 'screens/routine_tools.dart';
import 'screens/study_tools.dart';
import 'screens/surah_tools.dart';
import 'screens/ayah_clip_screen.dart';
import 'screens/sadaqat_log.dart';
import 'screens/nawawi_hifz.dart';
import 'screens/garden.dart';
import 'screens/lasting_deeds.dart';
import 'screens/sunnah_stories.dart';
import 'screens/tajweed.dart';
import 'screens/mutashabihat.dart';
import 'screens/ayat_topics.dart';
import 'screens/shamail.dart';
import 'util/ar.dart';

/// Screens reachable from a notification or a link, by the same paths the RN app uses.
Widget? routeFor(String path) {
  final p = Uri.parse(path).path;
  if (p == '/alarm') {
    final q = Uri.parse(path).queryParameters;
    return AlarmScreen(day: q['d'] ?? dateKey(), prayer: q['p'] ?? 'Fajr');
  }
  if (p == '/alarms') return const PrayerAlarmsScreen();
  if (p == '/sunnah-daily') return const DailySunnahScreen();
  // «المتون المشروحة», a text, or one lesson of an explanation (what the player bar opens while a
  // lesson plays). «/nuniyya» was the Nuniyya's own address before the other texts came.
  if (p == '/matn') return const MutunScreen();
  if (p.startsWith('/matn/') || p == '/nuniyya') {
    final q = Uri.parse(path).queryParameters;
    final id = p == '/nuniyya' ? 'nuniyya' : p.substring(6);
    final l = int.tryParse(q['l'] ?? '');
    return l == null ? MatnScreen(id: id, expl: q['e']) : MatnLessonScreen(id: id, expl: q['e'] ?? '1', n: l);
  }
  if (p == '/dua-guide') return const DuaGuideScreen();
  if (p.startsWith('/azkar/')) return AzkarReader(id: p.substring(7));
  if (p.startsWith('/duas/')) return DuaShelfScreen(id: p.substring(6), section: Uri.parse(path).queryParameters['s']);
  if (p.startsWith('/plans/')) return PlanScreen(id: p.substring(7));
  if (p.startsWith('/seasons/')) return SeasonScreen(id: p.substring(9));
  if (p == '/feelings') return FeelingsScreen(initial: Uri.parse(path).queryParameters['f']);
  // What the player bar opens: the reciter or the podcast of what plays.
  if (p == '/reciter') {
    final q = Uri.parse(path).queryParameters;
    return ReciterById(id: q['id'] ?? '', moshafId: int.tryParse(q['m'] ?? ''));
  }
  if (p == '/podcast') {
    final id = int.tryParse(Uri.parse(path).queryParameters['id'] ?? '');
    return id == null ? const PodcastsScreen() : PodcastScreen(id: id);
  }
  // What the player bar opens: the reciter or the podcast of what plays.
  if (p == '/reciter') {
    final q = Uri.parse(path).queryParameters;
    return ReciterById(id: q['id'] ?? '', moshafId: int.tryParse(q['m'] ?? ''));
  }
  if (p == '/podcast') {
    final id = int.tryParse(Uri.parse(path).queryParameters['id'] ?? '');
    return id == null ? const PodcastsScreen() : PodcastScreen(id: id);
  }
  return switch (p) {
    '/tasbih' => const TasbihScreen(),
    '/garden' => const GardenScreen(),
    '/lasting-deeds' => const LastingDeedsScreen(),
    '/tracker' => const TrackerScreen(),
    '/journey' => const JourneyScreen(),
    '/challenges' => const ChallengesScreen(),
    '/seasons' => const SeasonsScreen(),
    '/calendar' => const CalendarScreen(),
    '/ramadan' => const RamadanScreen(),
    '/nasiha' => const NasihaScreen(),
    '/blessed-times' => const BlessedTimesScreen(),
    '/did-you-know' => const DidYouKnowScreen(),
    '/settings' => const SettingsScreen(),
    '/adhan' => const AdhanScreen(),
    '/muezzins' => MuezzinsScreen(target: Uri.parse(path).queryParameters['for'] ?? 'all'),
    '/alert-sounds' => const AlertSoundsScreen(),
    '/custom-alerts' => const CustomAlertsScreen(),
    '/alert-check' => const AlertCheckScreen(),
    '/alert-log' => const AlertLogScreen(),
    '/learn' => const LearnScreen(),
    '/library' => const LibraryScreen(),
    '/prayer-guide' => const PrayerGuideScreen(),
    '/hisn' => const HisnScreen(),
    '/names' => const NamesScreen(),
    '/quiz' => const QuizScreen(),
    '/qibla' => const QiblaScreen(),
    '/mushaf' => const MushafScreen(),
    '/quran-search' => const QuranSearchScreen(),
    '/tafsir' => const TafsirIndexScreen(),
    '/khatma' => const KhatmaScreen(),
    '/zakat' => const ZakatScreen(),
    '/listen' => const ListenScreen(),
    '/radio' => const RadioScreen(),
    '/downloads' => const DownloadsScreen(),
    '/podcasts' => const PodcastsScreen(),
    '/lessons' || '/youtube' => const YoutubeScreen(),
    '/hadith' => const HadithBooksScreen(),
    '/hadith-check' => const HadithCheckScreen(),
    '/hifz' => const HifzScreen(),
    '/salawat' => const SalawatScreen(),
    '/ruqyah' => const RuqyahScreen(),
    '/quran-duas' => const QuranDuasScreen(),
    '/deeds' => const DeedsScreen(),
    '/deceased' => const DeceasedScreen(),
    '/duas' => const DuaLibraryScreen(),
    '/plans' => const PlansScreen(),
    '/azkar-search' || '/search' => const UniversalSearchScreen(),
    '/glossary' => const GlossaryScreen(),
    '/date-converter' => const DateConverterScreen(),
    '/qada' => const QadaScreen(),
    '/saved' => const SavedScreen(),
    '/about' => const AboutScreen(),
    '/prayer-times' => const PrayerTimesScreen(),
    '/imsakiya' => const PrayerTimesScreen(ramadan: true),
    '/prayer-calc' => const PrayerCalcScreen(),
    '/mosques' => const MosquesScreen(),
    '/manasik' => const ManasikScreen(),
    '/mawarith' => const MawarithScreen(),
    '/kaffarat' => const KaffaratScreen(),
    '/fasting' => const FastingScreen(),
    '/prophets' => const ProphetsScreen(),
    '/seerah' => const SeerahScreen(),
    '/my-duas' => const MyDuasScreen(),
    '/sahaba' => const SahabaScreen(),
    '/kids' => const KidsScreen(),
    '/kids-games' => const KidsGamesScreen(),
    '/kids-stories' => const KidsStoriesScreen(),
    '/kids-letters' => const KidsLettersScreen(),
    '/kids-tasbih' => const KidsTasbihScreen(),
    '/kids-bedtime' => const KidsBedtimeScreen(),
    '/kids-teacher' => const KidsTeacherScreen(),
    '/kids-asma' => const KidsAsmaScreen(),
    '/fawaid' => const FawaidScreen(),
    '/kids-draw' => const KidsDrawScreen(),
    '/kids-prayers' => const KidsPrayersScreen(),
    '/kids-azkar' => const KidsAzkarScreen(),
    '/family-quiz' => const FamilyQuizScreen(),
    '/muhasaba' => const MuhasabaScreen(),
    '/greetings' => const GreetingsScreen(),
    '/quran-stories' => const QuranStoriesScreen(),
    '/nawawi' => const NawawiScreen(),
    '/jumuah' => const JumuahScreen(),
    '/family-prayers' => const FamilyPrayersScreen(),
    '/baqara' => const BaqaraWirdScreen(),
    '/recite-write' => const ReciteWriteScreen(),
    '/reading-stats' => const ReadingStatsScreen(),
    '/arbaa' => const ArbaaScreen(),
    '/surah-cards' => const SurahCardsScreen(),
    '/ayah-clip' => const AyahClipScreen(),
    '/surah-quiz' => const SurahQuizScreen(),
    '/reading-map' => const ReadingMapScreen(),
    '/ayah-finder' => const AyahFinderScreen(),
    '/prayer-surahs' => const PrayerSurahsScreen(),
    '/prayer-map' => const PrayerMapScreen(),
    '/hijri-age' => const HijriAgeScreen(),
    '/names-quiz' => const NamesQuizScreen(),
    '/habit-map' => const HabitMapScreen(),
    '/glossary-quiz' => const GlossaryQuizScreen(),
    '/ayah-order' => const AyahOrderScreen(),
    '/month-report' => const MonthReportScreen(),
    '/seerah-order' => const SeerahOrderScreen(),
    '/missing-word' => const MissingWordScreen(),
    '/next-ayah' => const NextAyahScreen(),
    '/who-is' => const WhoIsScreen(),
    '/year-report' => const YearReportScreen(),
    '/records' => const RecordsScreen(),
    '/match' => const MatchScreen(),
    '/my-quizzes' => const MyQuizzesScreen(),
    '/flashcards' => const FlashcardsScreen(),
    '/read-quiz' => const ReadQuizScreen(),
    '/mistakes' => const MistakesScreen(),
    '/mixed-quiz' => const MixedQuizScreen(),
    '/surah-test' => const SurahTestScreen(),
    '/reading-progress' => const ReadingProgressScreen(),
    '/true-false' => const TrueFalseScreen(),
    '/minute-race' => const MinuteRaceScreen(),
    '/surah-order' => const SurahOrderScreen(),
    '/which-surah' => const WhichSurahScreen(),
    '/daily-challenge' => const DailyChallengeScreen(),
    '/guess-surah' => const GuessSurahScreen(),
    '/ayah-ending' => const AyahEndingScreen(),
    '/today-review' => const TodayReviewScreen(),
    '/quiz-activity' => const QuizActivityScreen(),
    '/khatma-forecast' => const KhatmaForecastScreen(),
    '/surah-progress' => const SurahProgressScreen(),
    '/week-pattern' => const WeekPatternScreen(),
    '/week-goals' => const WeekGoalsScreen(),
    '/day-log' => const DayLogScreen(),
    '/reading-log' => const ReadingLogScreen(),
    '/custom-quiz' => const CustomQuizScreen(),
    '/week-trend' => const WeekTrendScreen(),
    '/quiz-badges' => const QuizBadgesScreen(),
    '/juz-test' => const JuzTestScreen(),
    '/which-juz' => const WhichJuzScreen(),
    '/mistake-map' => const MistakeMapScreen(),
    '/hifz-quiz' => const HifzQuizScreen(),
    '/hifz-juz' => const HifzJuzScreen(),
    '/quiz-accuracy' => const QuizAccuracyScreen(),
      '/hifz-plan' => const HifzPlanScreen(),
      '/juz-start' => const JuzStartScreen(),
      '/calm' => const CalmScreen(),
      '/wallpapers' => const WallpapersScreen(),
      '/wasiyya' => const WasiyyaScreen(),
    '/safar' => const SafarScreen(),
    '/my-day' => const MyDayScreen(),
    '/janazah' => const JanazahScreen(),
    '/mawlud' => const MawludScreen(),
    '/sahw' => const SahwScreen(),
    '/sick' => const SickScreen(),
    '/udhiya' => const UdhiyaScreen(),
    '/ruya' => const RuyaScreen(),
    '/masbuq' => const MasbuqScreen(),
    '/istikhara' => const IstikharaScreen(),
      '/blessings' => const BlessingsScreen(),
      '/kin' => const KinScreen(),
      '/letters' => const LettersScreen(),
    '/weekly-report' => const WeeklyReportScreen(),
    '/sleep-sunnah' => const SleepSunnahScreen(),
    '/sadaqat-log' => const SadaqatLogScreen(),
    '/nawawi-hifz' => const NawawiHifzScreen(),
    '/qudsi' => const NawawiScreen(qudsi: true),
    '/surah-virtues' => const SurahVirtuesScreen(),
    '/tajweed' => const TajweedScreen(),
    '/mutashabihat' => const MutashabihatScreen(),
    '/amthal' => const AyatTopicsScreen(book: amthalBook),
    '/amakin' => const AyatTopicsScreen(book: amakinBook),
    '/nidaa' => const AyatTopicsScreen(book: nidaaBook),
    '/nidaa-nas' => const AyatTopicsScreen(book: nasBook),
    '/hayawan' => const AyatTopicsScreen(book: hayawanBook),
    '/nabat' => const AyatTopicsScreen(book: nabatBook),
    '/aqsam' => const AyatTopicsScreen(book: aqsamBook),
    '/asila' => const AyatTopicsScreen(book: asilaBook),
    '/wasaya' => const AyatTopicsScreen(book: wasayaBook),
    '/nisaa' => const AyatTopicsScreen(book: nisaaBook),
    '/malaika' => const AyatTopicsScreen(book: malaikaBook),
    '/sunan' => const AyatTopicsScreen(book: sunanBook),
    '/jannah' => const AyatTopicsScreen(book: jannahBook),
    '/qiyama' => const AyatTopicsScreen(book: qiyamaBook),
    '/kawn' => const AyatTopicsScreen(book: kawnBook),
    '/rasul' => const AyatTopicsScreen(book: rasulBook),
    '/qulub' => const AyatTopicsScreen(book: qulubBook),
    '/shaytan' => const AyatTopicsScreen(book: shaytanBook),
    '/nar' => const AyatTopicsScreen(book: narBook),
    '/tawba' => const AyatTopicsScreen(book: tawbaBook),
    '/ilm' => const AyatTopicsScreen(book: ilmBook),
    '/ayat-quiz' => const AllTopicsQuizScreen(),
    '/quran-topics' => const AyatBooksScreen(),
    '/sajdat' => const AyatTopicsScreen(book: sajdatBook),
    '/sunnah-stories' => const SunnahStoriesScreen(),
    '/shamail' => const ShamailScreen(),
    _ => null,
  };
}

Future<void> go(BuildContext context, Widget page) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
