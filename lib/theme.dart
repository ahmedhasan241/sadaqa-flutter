import 'dart:math' as math;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// v1.62.6: the parts of the day by the prayer times. The app's main colour, its pages and its banners
/// follow the part we are in (see TimeColors): «الضحى» keeps the olive of «غَرْس».
enum DayTime { fajr, duha, dhuhr, asr, maghrib, isha }

/// The name of each part, as the settings show it.
const dayTimeNames = {DayTime.fajr: 'الفجر', DayTime.duha: 'الضحى', DayTime.dhuhr: 'الظهر', DayTime.asr: 'العصر', DayTime.maghrib: 'المغرب', DayTime.isha: 'العشاء'};

/// One part's colours, light (L) and dark (D). Every tone keeps the olive's contrast (white on the
/// main colour about 6:1, the main colour on the dark cards about 7.7:1), so the text rules of
/// test/contrast_test.dart hold at every hour (test/time_colors_test.dart checks each pair).
class Tone {
  final Color primaryL, primaryD, primaryDarkL, primaryDarkD, primarySoftL, primarySoftD, doneTintL, doneTintD;
  final Color bgL, paperL, hairlineL, borderL, bgD, cardD, paperD, hairlineD, borderD;
  final List<Color> hero, dusk;
  const Tone({
    required this.primaryL,
    required this.primaryD,
    required this.primaryDarkL,
    required this.primaryDarkD,
    required this.primarySoftL,
    required this.primarySoftD,
    required this.doneTintL,
    required this.doneTintD,
    required this.bgL,
    required this.paperL,
    required this.hairlineL,
    required this.borderL,
    required this.bgD,
    required this.cardD,
    required this.paperD,
    required this.hairlineD,
    required this.borderD,
    required this.hero,
    required this.dusk,
  });
}

/// Dawn violet, the olive of the morning, the midday teal, the amber of the afternoon, the sunset rose
/// and the night blue.
const dayTones = {
  DayTime.fajr: Tone(
    primaryL: Color(0xFF6359A6),
    primaryD: Color(0xFFB1ACD7),
    primaryDarkL: Color(0xFF2A2546),
    primaryDarkD: Color(0xFF1C192E),
    primarySoftL: Color(0xFFE7E5F3),
    primarySoftD: Color(0xFF221F32),
    doneTintL: Color(0xFFF0EFF8),
    doneTintD: Color(0xFF1E1B2C),
    bgL: Color(0xFFF0EFF8),
    paperL: Color(0xFFFBFAFF),
    hairlineL: Color(0xFFDBDAE9),
    borderL: Color(0xFFD8D7E7),
    bgD: Color(0xFF14141A),
    cardD: Color(0xFF1D1D26),
    paperD: Color(0xFF191820),
    hairlineD: Color(0xFF2C2B36),
    borderD: Color(0xFF2E2D39),
    hero: [Color(0xFF5D539A), Color(0xFF4B4384)],
    dusk: [Color(0xFF524B7E), Color(0xFF413B69)],
  ),
  DayTime.duha: Tone(
    primaryL: Color(0xFF556B2C),
    primaryD: Color(0xFFA8BF7A),
    primaryDarkL: Color(0xFF3D4E20),
    primaryDarkD: Color(0xFF2A3516),
    primarySoftL: Color(0xFFEDF1E2),
    primarySoftD: Color(0xFF2B3320),
    doneTintL: Color(0xFFF4F7EC),
    doneTintD: Color(0xFF252D1C),
    bgL: Color(0xFFF8F5EE),
    paperL: Color(0xFFFFFDF8),
    hairlineL: Color(0xFFEBE5D8),
    borderL: Color(0xFFEAE3D5),
    bgD: Color(0xFF181B14),
    cardD: Color(0xFF21251C),
    paperD: Color(0xFF1E2219),
    hairlineD: Color(0xFF30362A),
    borderD: Color(0xFF343A2D),
    hero: [Color(0xFF536729), Color(0xFF425420)],
    dusk: [Color(0xFF465B2C), Color(0xFF364820)],
  ),
  DayTime.dhuhr: Tone(
    primaryL: Color(0xFF246C7B),
    primaryD: Color(0xFF75C2D1),
    primaryDarkL: Color(0xFF184953),
    primaryDarkD: Color(0xFF103137),
    primarySoftL: Color(0xFFE2F2F5),
    primarySoftD: Color(0xFF1F2F32),
    doneTintL: Color(0xFFEDF8FA),
    doneTintD: Color(0xFF1B292C),
    bgL: Color(0xFFEFF7F8),
    paperL: Color(0xFFFAFEFF),
    hairlineL: Color(0xFFDAE8E9),
    borderL: Color(0xFFD7E6E7),
    bgD: Color(0xFF141A1A),
    cardD: Color(0xFF1D2526),
    paperD: Color(0xFF181F20),
    hairlineD: Color(0xFF2B3536),
    borderD: Color(0xFF2D3839),
    hero: [Color(0xFF216573), Color(0xFF19535E)],
    dusk: [Color(0xFF215964), Color(0xFF194750)],
  ),
  DayTime.asr: Tone(
    primaryL: Color(0xFF885A16),
    primaryD: Color(0xFFD4B17D),
    primaryDarkL: Color(0xFF5C3D0F),
    primaryDarkD: Color(0xFF3D290A),
    primarySoftL: Color(0xFFF5EEE2),
    primarySoftD: Color(0xFF322B1F),
    doneTintL: Color(0xFFFAF5ED),
    doneTintD: Color(0xFF2C251B),
    bgL: Color(0xFFFAF6ED),
    paperL: Color(0xFFFFFDFA),
    hairlineL: Color(0xFFE9E4DA),
    borderL: Color(0xFFE7E2D7),
    bgD: Color(0xFF1A1814),
    cardD: Color(0xFF26231D),
    paperD: Color(0xFF201D18),
    hairlineD: Color(0xFF36322B),
    borderD: Color(0xFF39352D),
    hero: [Color(0xFF7E5415), Color(0xFF68440F)],
    dusk: [Color(0xFF6E4B16), Color(0xFF583B10)],
  ),
  DayTime.maghrib: Tone(
    primaryL: Color(0xFF9C4669),
    primaryD: Color(0xFFDAA3B9),
    primaryDarkL: Color(0xFF4A2131),
    primaryDarkD: Color(0xFF311621),
    primarySoftL: Color(0xFFF4E4EA),
    primarySoftD: Color(0xFF321F27),
    doneTintL: Color(0xFFF9EEF2),
    doneTintD: Color(0xFF2C1B22),
    bgL: Color(0xFFF9EEF1),
    paperL: Color(0xFFFFFAFB),
    hairlineL: Color(0xFFE9DADE),
    borderL: Color(0xFFE7D7DB),
    bgD: Color(0xFF1A1415),
    cardD: Color(0xFF261D1F),
    paperD: Color(0xFF20181A),
    hairlineD: Color(0xFF362B2E),
    borderD: Color(0xFF392D30),
    hero: [Color(0xFF924262), Color(0xFF7B3350)],
    dusk: [Color(0xFF7B3E57), Color(0xFF652F45)],
  ),
  DayTime.isha: Tone(
    primaryL: Color(0xFF4262A2),
    primaryD: Color(0xFF9FB3DC),
    primaryDarkL: Color(0xFF1F2E4C),
    primaryDarkD: Color(0xFF151F33),
    primarySoftL: Color(0xFFE3E9F5),
    primarySoftD: Color(0xFF1F2632),
    doneTintL: Color(0xFFEEF2F9),
    doneTintD: Color(0xFF1B212C),
    bgL: Color(0xFFEFF2F8),
    paperL: Color(0xFFFAFCFF),
    hairlineL: Color(0xFFDADFE9),
    borderL: Color(0xFFD7DCE7),
    bgD: Color(0xFF14161A),
    cardD: Color(0xFF1D2026),
    paperD: Color(0xFF181B20),
    hairlineD: Color(0xFF2B2F36),
    borderD: Color(0xFF2D3139),
    hero: [Color(0xFF3E5B97), Color(0xFF304B7F)],
    dusk: [Color(0xFF3A517F), Color(0xFF2C4068)],
  ),
};

/// The app's colours. Each one has a light and a dark value; [dark] picks which (see Appearance).
class C {
  static bool dark = false;

  /// The part of the day whose colours are on (TimeColors sets it; «الضحى», the olive, when they are off).
  static DayTime time = DayTime.duha;
  static Tone get _t => dayTones[time]!;
  // «غَرْس» palette (v1.33): olive for the brand, clay as the warm accent (still called `gold`
  // so call sites keep their names), sand pages; a deep olive night for the dark look.
  // v1.51 made it easier on the eye: a lighter olive, softer ink, paler pages and tints, and a dark
  // look that is less black. Text still keeps 4.5:1 on every surface (test/contrast_test.dart).
  static Color get primary => dark ? _t.primaryD : _t.primaryL;
  static Color get primaryDark => dark ? _t.primaryDarkD : _t.primaryDarkL;
  static Color get primarySoft => dark ? _t.primarySoftD : _t.primarySoftL;
  static Color get gold => dark ? const Color(0xFFE39A72) : const Color(0xFFA84B26);
  static Color get goldSoft => dark ? const Color(0xFF3C2D24) : const Color(0xFFF8E9DF);
  static Color get bg => dark ? _t.bgD : _t.bgL;
  static Color get card => dark ? _t.cardD : const Color(0xFFFFFFFF);
  /// The thin edge around cards and panels (v1.32).
  static Color get hairline => dark ? _t.hairlineD : _t.hairlineL;
  static Color get paper => dark ? _t.paperD : _t.paperL;
  static Color get text => dark ? const Color(0xFFE4E6DB) : const Color(0xFF2A2F22);
  static Color get muted => dark ? const Color(0xFFA7AC9E) : const Color(0xFF66695B);
  static Color get border => dark ? _t.borderD : _t.borderL;
  static Color get danger => dark ? const Color(0xFFE2726A) : const Color(0xFFB4413A);
  static Color get sky => dark ? const Color(0xFF63A9C9) : const Color(0xFF2D6E8E);
  static Color get skySoft => dark ? const Color(0xFF1B333D) : const Color(0xFFE6F0F5);
  static Color get rose => dark ? const Color(0xFFD9877D) : const Color(0xFF9E4A41);
  static Color get roseSoft => dark ? const Color(0xFF3B2927) : const Color(0xFFF8EBE8);
  static const onPrimaryMuted = Color(0xFFE6ECD6);
  /// Secondary white text on a deep fill or banner: 90% so it keeps 4.5:1 (white70 dropped to ~3.5:1).
  static const onFillSoft = Color(0xE6FFFFFF);
  /// Cream for text on olive or dark banners (stays light on both themes).
  static const goldLight = Color(0xFFF7EBDD);
  /// Light clay for icons and marks on olive or dark banners (stays bright in both modes). Paler since
  /// v1.51, so a mark still keeps 3:1 on the lighter olive fill.
  static const goldOnDark = Color(0xFFF6B897);
  /// Tint for a done / selected card.
  static Color get doneTint => dark ? _t.doneTintD : _t.doneTintL;
  static Color pick(Color light, Color darkColor) => dark ? darkColor : light;

  /// Solid fills that carry white text on both themes. The plain accents get lighter on the dark
  /// theme (so they read as text there), which made white button text on them fade.
  static Color get primaryFill => _t.primaryL;
  static const goldFill = Color(0xFFA9532F), skyFill = Color(0xFF2D6E8E), roseFill = Color(0xFFB0574E);

  /// The fill for white text, for an accent colour (other colours pass through).
  static Color fill(Color c) => c == primary ? primaryFill : c == gold ? goldFill : c == sky ? skyFill : c == rose ? roseFill : c;

  static double _ratio(Color a, Color b) {
    final x = a.computeLuminance(), y = b.computeLuminance();
    return (math.max(x, y) + 0.05) / (math.min(x, y) + 0.05);
  }

  static Color _until(Color c, Color against, double step) {
    var h = HSLColor.fromColor(c);
    for (var i = 0; i < 200 && _ratio(h.toColor(), against) < 4.5; i++) {
      h = h.withLightness((h.lightness + step).clamp(0.0, 1.0));
    }
    return h.toColor();
  }

  /// A colour from content (a time of day, a season) made deep enough to carry white text (4.5:1).
  static Color deep(Color c) => _until(c, Colors.white, -0.01);

  /// The same colour as text on a card: deepened on the light theme, lightened on the dark one.
  static Color ink(Color c) => _until(c, card, dark ? 0.01 : -0.01);
}

/// Hero gradients (top → bottom).
/// Banner gradients. The light end stays dark enough for cream and white text (v1.33.2); the dark end
/// was lifted in v1.51 so the banners sit lighter on the page.
class G {
  /// The fixed olive banners, for content that keeps the brand colour whatever the hour (the «زيتوني»
  /// share themes, greeting cards, podcast categories).
  static const olive = [Color(0xFF536729), Color(0xFF425420)];
  static const oliveDeep = [Color(0xFF465B2C), Color(0xFF364820)];

  /// The main banner, in the colours of the part of the day.
  static List<Color> get primary => C._t.hero;
  static const gold = [Color(0xFF984B29), Color(0xFF874023)];
  static const night = [Color(0xFF2A507A), Color(0xFF1D3D5E)];
  static const rose = [Color(0xFF954A41), Color(0xFF823B34)];
  static const sky = [Color(0xFF2D6680), Color(0xFF23556B)];
  /// The deeper banner, in the colours of the part of the day.
  static List<Color> get dusk => C._t.dusk;
}

class F {
  static const ui = 'Cairo';
  static const serif = 'Amiri';
  static const quran = 'AmiriQuran';
}

/// 4-point spacing scale and radii.
class S {
  static const xs = 4.0, sm = 8.0, md = 12.0, lg = 16.0, xl = 24.0, xxl = 32.0;
}

class R {
  static const sm = 10.0, md = 14.0, lg = 20.0, xl = 28.0;
  /// v1.32 shapes: cards and panels, tile icons, buttons.
  static const card = 22.0, tile = 18.0, button = 16.0;
}

const cardShadow = [
  BoxShadow(color: Color(0x082A3514), blurRadius: 2, offset: Offset(0, 1)),
  BoxShadow(color: Color(0x0D2A3514), blurRadius: 20, offset: Offset(0, 8)),
];
const raisedShadow = [BoxShadow(color: Color(0x172A3514), blurRadius: 20, offset: Offset(0, 6))];

ThemeData buildTheme() {
  final base = ThemeData(
    useMaterial3: true,
    fontFamily: F.ui,
    brightness: C.dark ? Brightness.dark : Brightness.light,
    colorScheme: ColorScheme.fromSeed(
      seedColor: const Color(0xFF556B2C),
      brightness: C.dark ? Brightness.dark : Brightness.light,
      primary: C.primary,
      onPrimary: Colors.white,
      secondary: C.gold,
      surface: C.bg,
      onSurface: C.text,
    ),
    scaffoldBackgroundColor: C.bg,
  );
  return base.copyWith(
    // v1.57: spinners in the app's olive with round ends (a pull-to-refresh disc on the card colour).
    progressIndicatorTheme: ProgressIndicatorThemeData(color: C.primary, strokeCap: StrokeCap.round, refreshBackgroundColor: C.card),
    pageTransitionsTheme: _pageTransitions,
    // v1.55: the header is its own band (card colour, hairline under it) instead of melting into the
    // page, and the back arrow sits in a soft olive circle so it reads as a button at a glance.
    appBarTheme: AppBarTheme(
      backgroundColor: C.card,
      foregroundColor: C.text,
      systemOverlayStyle: (C.dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark).copyWith(statusBarColor: Colors.transparent),
      elevation: 0,
      // A soft shadow appears under the title once the page scrolls under it.
      scrolledUnderElevation: 3,
      shadowColor: C.dark ? Colors.black : const Color(0x1F2A3514),
      surfaceTintColor: Colors.transparent,
      shape: Border(bottom: BorderSide(color: C.hairline)),
      toolbarHeight: 60,
      centerTitle: false,
      titleSpacing: 6,
      iconTheme: IconThemeData(color: C.primary, size: 22),
      actionsIconTheme: IconThemeData(color: C.primary, size: 22),
      titleTextStyle: TextStyle(fontFamily: F.ui, fontWeight: FontWeight.w800, fontSize: 19.5, height: 1.3, color: C.text),
    ),
    actionIconTheme: ActionIconThemeData(
      backButtonIconBuilder: (_) => Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(color: C.primarySoft, shape: BoxShape.circle),
        child: Icon(Icons.arrow_back_rounded, color: C.primary, size: 21),
      ),
    ),
    dividerColor: C.hairline,
    dividerTheme: DividerThemeData(color: C.hairline, thickness: 1, space: 1),
    cardColor: C.card,
    canvasColor: C.bg,
    popupMenuTheme: PopupMenuThemeData(color: C.paper, textStyle: TextStyle(fontFamily: F.ui, color: C.text)),
    inputDecorationTheme: InputDecorationTheme(hintStyle: TextStyle(color: C.muted)),
    listTileTheme: ListTileThemeData(iconColor: C.muted, textColor: C.text),
    textTheme: base.textTheme.apply(bodyColor: C.text, displayColor: C.text, fontFamily: F.ui),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: C.card,
      indicatorColor: C.primarySoft,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (s) => TextStyle(
          fontFamily: F.ui,
          fontSize: 11.5,
          fontWeight: s.contains(WidgetState.selected) ? FontWeight.w700 : FontWeight.w400,
          color: s.contains(WidgetState.selected) ? C.primary : C.muted,
        ),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: C.paper,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(R.xl)),
      titleTextStyle: TextStyle(fontFamily: F.ui, fontWeight: FontWeight.w700, fontSize: 19, color: C.text),
      contentTextStyle: TextStyle(fontFamily: F.ui, fontSize: 15, height: 1.7, color: C.text),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: C.primaryDark,
      contentTextStyle: const TextStyle(fontFamily: F.ui, fontSize: 14, color: Colors.white),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(R.button)),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: C.paper,
      showDragHandle: true,
      dragHandleColor: C.border,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(R.xl))),
    ),
    // Filled buttons keep the deep olive fill on the dark theme too: there C.primary turns pale (to
    // read as text), and white button text on it faded to about 2:1.
    filledButtonTheme: FilledButtonThemeData(style: FilledButton.styleFrom(backgroundColor: C.primaryFill, foregroundColor: Colors.white)),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? Colors.white : null),
      trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? C.primary : null),
    ),
  );
}

/// Android: pages slide and fade forward (Android 15 style), instead of the default zoom.
/// iPhone (v1.57): the system's own slide, which also brings back the swipe from the edge to go back
/// (a custom transition turns that gesture off). It is taken from Flutter's default transitions,
/// whose iOS entry is that slide, since the class itself lives in a package this app does not list.
final _pageTransitions = PageTransitionsTheme(builders: {
  TargetPlatform.android: const SoftPageTransitions(),
  TargetPlatform.iOS: const PageTransitionsTheme().builders[TargetPlatform.iOS]!,
});

/// New pages glide in from the reading side and fade up; going back plays it in reverse. The page
/// underneath drifts a little the other way, so the two read as one motion.
/// v1.57: shorter (300 ms), the fade is over in the first half (an opaque page needs no extra layer
/// for the rest), and no scale, which made the whole page redraw on every frame.
class SoftPageTransitions extends PageTransitionsBuilder {
  const SoftPageTransitions();

  @override
  Duration get transitionDuration => const Duration(milliseconds: 300);

  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 250);

  @override
  Widget buildTransitions<T>(PageRoute<T> route, BuildContext context, Animation<double> animation, Animation<double> secondaryAnimation, Widget child) {
    final dir = Directionality.of(context) == TextDirection.rtl ? -1.0 : 1.0;
    final a = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic);
    final under = CurvedAnimation(parent: secondaryAnimation, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic);
    // The page's own colour stays put behind the drifting page, so its edge never shows a dark strip.
    return FadeTransition(
      opacity: CurvedAnimation(parent: animation, curve: const Interval(0, 0.5, curve: Curves.easeOut)),
      child: SlideTransition(
        position: Tween(begin: Offset(0.12 * dir, 0), end: Offset.zero).animate(a),
        child: ColoredBox(
          color: C.bg,
          child: SlideTransition(position: Tween(begin: Offset.zero, end: Offset(-0.05 * dir, 0)).animate(under), child: child),
        ),
      ),
    );
  }
}

/// Elastic, iOS-like scrolling on every list (no hard stop or glow at the edges).
class SoftScroll extends MaterialScrollBehavior {
  const SoftScroll();
  @override
  ScrollPhysics getScrollPhysics(BuildContext context) => const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics());
  @override
  Widget buildOverscrollIndicator(BuildContext context, Widget child, ScrollableDetails details) => child;
}
