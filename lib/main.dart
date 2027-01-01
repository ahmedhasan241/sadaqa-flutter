import 'package:flutter_localizations/flutter_localizations.dart' hide GlobalMaterialLocalizations;
import 'package:material_ui/material_ui.dart';
import 'dart:async';
import 'package:flutter/services.dart';
import 'routes.dart';
import 'screens/azkar.dart';
import 'screens/deceased.dart';
import 'screens/home.dart';
import 'screens/more.dart';
import 'screens/quran.dart';
import 'screens/listen.dart';
import 'services/anniversaries.dart';
import 'services/app_update.dart';
import 'services/adhan.dart';
import 'services/app_link.dart';
import 'services/appearance.dart';
import 'services/messenger.dart';
import 'services/time_colors.dart';
import 'services/crash.dart';
import 'services/home_widget.dart';
import 'services/notify.dart';
import 'widgets/intro.dart';
import 'widgets/ui.dart' show loadRecentTiles;
import 'services/player.dart';
import 'services/prayer.dart';
import 'services/review.dart';
import 'services/store.dart';
import 'services/usage.dart';
import 'theme.dart';

final navKey = GlobalKey<NavigatorState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  Crash.install();
  // The look and the recent tiles load while the audio service and the reminders start (the adhan
  // a tapped alert goes on with needs the audio service, so reminders wait for it).
  await Future.wait([
    Player.init().then((_) {
      Player.wire();
      return Notify.init();
    }),
    Appearance.load(),
    TimeColors.load(), // the colours of the part of the day, before the first frame
    loadRecentTiles(),
  ]);
  runApp(const SadaqaApp());
  Player.restore(); // the last surah or episode is back on the bar, paused where it stopped
  Review.noteOpen(); // counts days of use, so the rating prompt never comes too early
  Usage.ping(); // «opened today», once a day: the admin panel counts how many use the app
  // Once the first screen is up: find where the phone is (prayer times follow it), then plan the reminders.
  Future.delayed(const Duration(seconds: 2), () async {
    await Prayer.refreshAuto(ask: true, force: true);
    await Anniversaries.refresh(force: true); // whose death anniversary comes in the next days
    await Notify.sync(ask: true);
    await HomeWidget.update();
  });
  // New place, method or minutes: the home-screen widget shows the new times.
  Prayer.changed.addListener(HomeWidget.update);
}

class SadaqaApp extends StatefulWidget {
  const SadaqaApp({super.key});
  @override
  State<SadaqaApp> createState() => _SadaqaAppState();
}

class _SadaqaAppState extends State<SadaqaApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    Appearance.changed.addListener(_repaint);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    Appearance.changed.removeListener(_repaint);
    super.dispose();
  }

  /// iPhone: a ghars:// link was opened (the app was closed or in the background).
  @override
  Future<bool> didPushRouteInformation(RouteInformation info) async {
    if (info.uri.scheme != appScheme) return false;
    final r = linkRoute(info.uri);
    if (r != null) pendingRoute.value = r;
    return true;
  }

  /// The phone switched light/dark: «تلقائي» follows it.
  @override
  void didChangePlatformBrightness() => Appearance.apply();

  /// Colours are read while building, so every screen (open pages too) is built again.
  void _repaint() {
    setState(() {});
    void mark(Element e) {
      e.markNeedsBuild();
      e.visitChildren(mark);
    }

    (context as Element).visitChildren(mark);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'غَرْس',
      debugShowCheckedModeBanner: false,
      navigatorKey: navKey,
      scaffoldMessengerKey: messengerKey,
      theme: buildTheme(),
      // Soft, elastic scrolling everywhere (lists glide and settle instead of stopping hard).
      scrollBehavior: const SoftScroll(),
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ],
      // The mini player sits under every screen while a surah, radio or podcast plays (AppFrame).
      builder: (context, child) => ValueListenableBuilder<double>(
        valueListenable: Appearance.textScale,
        builder: (context, k, _) {
          final mq = MediaQuery.of(context);
          return MediaQuery(
            data: mq.copyWith(textScaler: TextScaler.linear((mq.textScaler.scale(10) / 10 * k).clamp(0.8, 2.0))),
            child: AppFrame(child: child!),
          );
        },
      ),
      home: const IntroOverlay(child: Shell()),
    );
  }
}

/// Every screen, with the mini player under it while something plays. The player then keeps clear of
/// the iPhone's home bar itself, so the screens above it lose that bottom inset: without this the tab
/// dock left the same room again above the player (a double gap, v1.60.1).
class AppFrame extends StatelessWidget {
  final Widget child;
  const AppFrame({super.key, required this.child});

  @override
  Widget build(BuildContext context) => Column(children: [
        Expanded(
          child: ValueListenableBuilder<Track?>(
            valueListenable: Player.current,
            builder: (context, t, page) => t == null ? page! : MediaQuery.removePadding(context: context, removeBottom: true, child: page!),
            child: _Readable(child: child),
          ),
        ),
        const MiniPlayer(),
      ]);
}

/// On tablets, unfolded phones and landscape the pages keep a comfortable reading width in the
/// middle instead of stretching cards and lines across the whole screen.
class _Readable extends StatelessWidget {
  final Widget child;
  const _Readable({required this.child});
  static const maxWidth = 720.0;
  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    if (mq.size.width <= maxWidth + 48) return child;
    final side = (mq.size.width - maxWidth) / 2;
    return ColoredBox(
      color: Theme.of(context).scaffoldBackgroundColor,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: side),
        child: MediaQuery(
          // Screens that size things from the screen width see the column they live in.
          data: mq.copyWith(size: Size(maxWidth, mq.size.height), padding: mq.padding.copyWith(left: 0, right: 0), viewPadding: mq.viewPadding.copyWith(left: 0, right: 0)),
          child: child,
        ),
      ),
    );
  }
}

/// Bottom tabs: الرئيسية، القرآن، الأذكار، أحبابنا، المزيد.
class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  int tab = 0;
  final pages = const [HomeScreen(), QuranScreen(), AzkarScreen(), DeceasedScreen(), MoreScreen()];
  // v1.57: a tab is built the first time it is opened and then kept (the app starts with the home
  // tab only), and the others' animations pause while they are out of sight.
  final _opened = <int>{0};
  // The picked tab fades in on one controller: no rebuild per frame, and the tabs keep their state.
  late final AnimationController _tabFade = AnimationController(vsync: this, duration: const Duration(milliseconds: 200), value: 1);
  late final Animation<double> _tabIn = CurvedAnimation(parent: _tabFade, curve: Curves.easeOutCubic);
  Timer? _where;

  void _pick(int i) {
    if (tab == i) return;
    setState(() {
      tab = i;
      _opened.add(i);
    });
    _tabFade.forward(from: 0);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    pendingRoute.addListener(_openPending);
    Notify.continuing.addListener(_adhanBar);
    Adhan.previewState.addListener(_adhanEnded);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _openPending();
      _adhanBar();
      // v1.62.2: names added before the death date was asked: ask for their dates (once a day), a moment after opening.
      Future.delayed(const Duration(seconds: 2), () async {
        if (mounted && await UndatedNames.shouldAsk() && mounted) await showUndatedSheet(context);
      });
      // v1.63: a newer version on the store: say so (at most once a day per version).
      Future.delayed(const Duration(seconds: 4), () {
        if (mounted) AppUpdate.askOnOpen(context);
      });
    });
    // While the app stays open (on a trip), look again every 15 minutes.
    _where = Timer.periodic(const Duration(minutes: 15), (_) => _followLocation());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    pendingRoute.removeListener(_openPending);
    Notify.continuing.removeListener(_adhanBar);
    Adhan.previewState.removeListener(_adhanEnded);
    _where?.cancel();
    _tabFade.dispose();
    super.dispose();
  }

  bool _barUp = false;

  /// iPhone: the rest of a tapped adhan plays in the app; this bar stops it (closing the bar stops it too).
  void _adhanBar() {
    final key = Notify.continuing.value;
    if (key == null || _barUp || !mounted) return;
    final m = ScaffoldMessenger.maybeOf(context);
    if (m == null) return;
    _barUp = true;
    m
        .showSnackBar(SnackBar(
          duration: const Duration(minutes: 6),
          content: Text('🕌 يكمل أذان ${prayerNames[key] ?? 'الصلاة'}'),
          persist: false, // with a button it would stay until tapped
          action: SnackBarAction(label: 'إيقاف', onPressed: () {}),
        ))
        .closed
        .then((r) {
      _barUp = false;
      Notify.continuing.value = null;
      if (r != SnackBarClosedReason.hide) Adhan.stopPreview();
    });
  }

  /// The adhan ended (or was stopped elsewhere): the bar goes.
  void _adhanEnded() {
    if (_barUp && Adhan.previewState.value == null && mounted) ScaffoldMessenger.maybeOf(context)?.hideCurrentSnackBar(reason: SnackBarClosedReason.hide);
  }

  /// Coming back to the app: re-plan reminders (cheap, keeps prayer times and nudges fresh).
  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) {
      Store.invalidate(); // notification buttons may have written while the app was away
      Appearance.apply(); // «داكن ليلًا فقط» follows the clock
      TimeColors.refresh(); // a prayer may have come while the app was away
      _followLocation();
      HomeWidget.update(); // keeps 30 days ahead in the widget
      Usage.ping(); // a new day may have begun while the app was in the background
    } else if (s == AppLifecycleState.paused) {
      Player.saveNow(); // the app may be swiped away from the recent apps now
    }
  }

  /// Automatic location: moved to another place → new prayer times and the adhan/alarms re-planned for it.
  Future<void> _followLocation() async {
    if (await Prayer.refreshAuto()) {
      await Notify.sync();
      final c = await Prayer.city();
      final ctx = navKey.currentContext;
      if (ctx != null && ctx.mounted) {
        ScaffoldMessenger.maybeOf(ctx)?.showSnackBar(SnackBar(content: Text('📍 مواقيت الصلاة الآن حسب ${c.name}')));
      }
    } else if (await Anniversaries.refresh()) {
      await Notify.sync(); // a new day, or a name's anniversary added
    } else {
      await Notify.syncIfStale();
    }
  }

  void _openPending() {
    final r = pendingRoute.value;
    if (r == null) return;
    pendingRoute.value = null;
    final tabFor = {'/': 0, '/quran': 1, '/azkar': 2, '/deceased': 3, '/more': 4};
    if (tabFor.containsKey(r)) {
      _pick(tabFor[r]!);
      return;
    }
    final page = routeFor(r);
    if (page != null) navKey.currentState?.push(MaterialPageRoute(builder: (_) => page));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // Tabs keep their state (IndexedStack) and the newly picked one fades in. (Until v1.56 the fade
      // was keyed by the tab, which rebuilt all five tabs from scratch on every switch.)
      body: FadeTransition(
        opacity: _tabIn,
        child: SlideTransition(
          position: Tween(begin: const Offset(0, 0.008), end: Offset.zero).animate(_tabIn),
          child: IndexedStack(index: tab, children: [
            for (final (i, page) in pages.indexed) TickerMode(enabled: i == tab, child: _opened.contains(i) ? page : const SizedBox.shrink()),
          ]),
        ),
      ),
      // A floating dock. v1.51: a light card on the light look (it was a deep olive bar), the picked tab
      // on a soft olive pill; on the dark look a night card whose picked tab glows clay.
      bottomNavigationBar: Container(
        color: C.bg,
        padding: EdgeInsets.fromLTRB(14, 4, 14, 10 + MediaQuery.paddingOf(context).bottom),
        child: Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: C.card,
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: C.hairline),
            boxShadow: C.dark ? null : const [BoxShadow(color: Color(0x1A2A3514), blurRadius: 22, offset: Offset(0, 8))],
          ),
          child: SizedBox(
            height: 64,
            child: Row(children: [
              for (final (i, icon, on, label) in const [
                (0, Icons.home_outlined, Icons.home_rounded, 'الرئيسية'),
                (1, Icons.menu_book_outlined, Icons.menu_book_rounded, 'القرآن'),
                (2, Icons.auto_awesome_outlined, Icons.auto_awesome, 'الأذكار'),
                (3, Icons.favorite_outline, Icons.favorite, 'أحبابنا'),
                (4, Icons.grid_view_outlined, Icons.grid_view_rounded, 'المزيد'),
              ])
                Expanded(
                  child: InkWell(
                    splashColor: C.primary.withValues(alpha: 0.06),
                    highlightColor: Colors.transparent,
                    onTap: () {
                      if (tab != i) HapticFeedback.selectionClick();
                      _pick(i);
                    },
                    child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 220),
                        curve: Curves.easeOutCubic,
                        padding: EdgeInsets.symmetric(horizontal: tab == i ? 18 : 0, vertical: 3),
                        decoration: BoxDecoration(color: tab == i ? (C.dark ? C.gold.withValues(alpha: 0.2) : C.primarySoft) : Colors.transparent, borderRadius: BorderRadius.circular(16)),
                        // The picked icon hops and grows a little.
                        child: AnimatedScale(
                          scale: tab == i ? 1.12 : 1,
                          duration: const Duration(milliseconds: 450),
                          curve: Curves.elasticOut,
                          child: AnimatedSlide(
                            offset: Offset(0, tab == i ? -0.06 : 0),
                            duration: const Duration(milliseconds: 450),
                            curve: Curves.elasticOut,
                            child: Icon(tab == i ? on : icon, size: 23, color: tab == i ? (C.dark ? C.goldLight : C.primary) : C.muted),
                          ),
                        ),
                      ),
                      const SizedBox(height: 3),
                      // Shrinks rather than cuts a long label on narrow phones or with large text.
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 2),
                        child: FittedBox(fit: BoxFit.scaleDown, child: Text(label, maxLines: 1, style: TextStyle(fontSize: 11, fontWeight: tab == i ? FontWeight.w800 : FontWeight.w500, color: tab == i ? (C.dark ? C.gold : C.primary) : C.muted))),
                      ),
                    ]),
                  ),
                ),
            ]),
          ),
        ),
      ),
    );
  }
}
