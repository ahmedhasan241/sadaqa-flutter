import 'package:material_ui/material_ui.dart';
import 'screens/azkar.dart';
import 'screens/hisn.dart';
import 'screens/learn.dart';
import 'screens/listen.dart';
import 'screens/misc.dart';
import 'screens/prayer_guide.dart';
import 'screens/mushaf.dart';
import 'screens/quran_extra.dart';
import 'screens/settings.dart';
import 'screens/tasbih.dart';
import 'screens/tracker.dart';

/// Screens reachable from a notification or a link, by the same paths the RN app uses.
Widget? routeFor(String path) {
  final p = Uri.parse(path).path;
  if (p.startsWith('/azkar/')) return AzkarReader(id: p.substring(7));
  return switch (p) {
    '/tasbih' => const TasbihScreen(),
    '/tracker' || '/journey' => const TrackerScreen(),
    '/nasiha' => const NasihaScreen(),
    '/settings' => const SettingsScreen(),
    '/learn' => const LearnScreen(),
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
    _ => null,
  };
}

Future<void> go(BuildContext context, Widget page) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
