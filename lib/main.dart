import 'package:flutter_localizations/flutter_localizations.dart' hide GlobalMaterialLocalizations;
import 'package:material_ui/material_ui.dart';
import 'routes.dart';
import 'screens/azkar.dart';
import 'screens/deceased.dart';
import 'screens/home.dart';
import 'screens/more.dart';
import 'screens/quran.dart';
import 'screens/listen.dart';
import 'services/crash.dart';
import 'services/notify.dart';
import 'widgets/intro.dart';
import 'services/player.dart';
import 'theme.dart';

final navKey = GlobalKey<NavigatorState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  Crash.install();
  await Notify.init();
  await Player.init();
  Player.wire();
  runApp(const SadaqaApp());
  // Plan the reminders once the first screen is up.
  Future.delayed(const Duration(seconds: 2), () => Notify.sync(ask: true));
}

class SadaqaApp extends StatelessWidget {
  const SadaqaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'صدقة جارية',
      debugShowCheckedModeBanner: false,
      navigatorKey: navKey,
      theme: buildTheme(),
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ],
      // The mini player sits under every screen while a surah, radio or podcast plays.
      builder: (context, child) => Column(children: [Expanded(child: child!), const MiniPlayer()]),
      home: const IntroOverlay(child: Shell()),
    );
  }
}

/// Bottom tabs: الرئيسية، القرآن، الأذكار، صدقة جارية، المزيد.
class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> with WidgetsBindingObserver {
  int tab = 0;
  final pages = const [HomeScreen(), QuranScreen(), AzkarScreen(), DeceasedScreen(), MoreScreen()];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    pendingRoute.addListener(_openPending);
    WidgetsBinding.instance.addPostFrameCallback((_) => _openPending());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    pendingRoute.removeListener(_openPending);
    super.dispose();
  }

  /// Coming back to the app: re-plan reminders (cheap, keeps prayer times and nudges fresh).
  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) Notify.syncIfStale();
  }

  void _openPending() {
    final r = pendingRoute.value;
    if (r == null) return;
    pendingRoute.value = null;
    final tabFor = {'/': 0, '/quran': 1, '/azkar': 2, '/deceased': 3, '/more': 4};
    if (tabFor.containsKey(r)) {
      setState(() => tab = tabFor[r]!);
      return;
    }
    final page = routeFor(r);
    if (page != null) navKey.currentState?.push(MaterialPageRoute(builder: (_) => page));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // Tabs keep their state (IndexedStack) and the newly picked one fades in.
      body: TweenAnimationBuilder<double>(
        key: ValueKey(tab),
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        builder: (_, v, child) => Opacity(opacity: v, child: Transform.translate(offset: Offset(0, 8 * (1 - v)), child: child)),
        child: IndexedStack(index: tab, children: pages),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: (i) => setState(() => tab = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home_rounded), label: 'الرئيسية'),
          NavigationDestination(icon: Icon(Icons.menu_book_outlined), selectedIcon: Icon(Icons.menu_book_rounded), label: 'القرآن'),
          NavigationDestination(icon: Icon(Icons.auto_awesome_outlined), selectedIcon: Icon(Icons.auto_awesome), label: 'الأذكار'),
          NavigationDestination(icon: Icon(Icons.favorite_outline), selectedIcon: Icon(Icons.favorite), label: 'صدقة جارية'),
          NavigationDestination(icon: Icon(Icons.grid_view_outlined), selectedIcon: Icon(Icons.grid_view_rounded), label: 'المزيد'),
        ],
      ),
    );
  }
}
