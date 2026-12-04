import 'package:material_ui/material_ui.dart';
import 'screens/azkar.dart';
import 'screens/challenges.dart';
import 'screens/seasons.dart';
import 'screens/hadith.dart';
import 'screens/hifz.dart';
import 'screens/hisn.dart';
import 'screens/learn.dart';
import 'screens/library.dart';
import 'screens/listen.dart';
import 'screens/misc.dart';
import 'screens/podcasts.dart';
import 'screens/prayer_guide.dart';
import 'screens/quiz.dart';
import 'screens/salawat.dart';
import 'screens/deceased.dart';
import 'screens/watch.dart';
import 'screens/mushaf.dart';
import 'screens/quran_extra.dart';
import 'screens/deeds.dart';
import 'screens/quran_duas.dart';
import 'screens/settings.dart';
import 'screens/tasbih.dart';
import 'screens/tracker.dart';

/// Screens reachable from a notification or a link, by the same paths the RN app uses.
Widget? routeFor(String path) {
  final p = Uri.parse(path).path;
  if (p.startsWith('/azkar/')) return AzkarReader(id: p.substring(7));
  return switch (p) {
    '/tasbih' => const TasbihScreen(),
    '/tracker' => const TrackerScreen(),
    '/journey' => const JourneyScreen(),
    '/challenges' => const ChallengesScreen(),
    '/seasons' => const SeasonsScreen(),
    '/calendar' => const CalendarScreen(),
    '/ramadan' => const RamadanScreen(),
    '/nasiha' => const NasihaScreen(),
    '/settings' => const SettingsScreen(),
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
    '/podcasts' => const PodcastsScreen(),
    '/lessons' => const LessonsScreen(),
    '/hadith' => const HadithBooksScreen(),
    '/hadith-check' => const HadithCheckScreen(),
    '/hifz' => const HifzScreen(),
    '/salawat' => const SalawatScreen(),
    '/ruqyah' => const RuqyahScreen(),
    '/quran-duas' => const QuranDuasScreen(),
    '/deeds' => const DeedsScreen(),
    '/deceased' => const DeceasedScreen(),
    _ => null,
  };
}

Future<void> go(BuildContext context, Widget page) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
