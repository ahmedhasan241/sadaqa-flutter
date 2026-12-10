import 'dart:math' as math;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// The app's colours. Each one has a light and a dark value; [dark] picks which (see Appearance).
class C {
  static bool dark = false;
  // «غَرْس» palette (v1.33): olive for the brand, clay as the warm accent (still called `gold`
  // so call sites keep their names), sand pages; a deep olive night for the dark look.
  // v1.51 made it easier on the eye: a lighter olive, softer ink, paler pages and tints, and a dark
  // look that is less black. Text still keeps 4.5:1 on every surface (test/contrast_test.dart).
  static Color get primary => dark ? const Color(0xFFA8BF7A) : const Color(0xFF556B2C);
  static Color get primaryDark => dark ? const Color(0xFF2A3516) : const Color(0xFF3D4E20);
  static Color get primarySoft => dark ? const Color(0xFF2B3320) : const Color(0xFFEDF1E2);
  static Color get gold => dark ? const Color(0xFFE39A72) : const Color(0xFFA84B26);
  static Color get goldSoft => dark ? const Color(0xFF3C2D24) : const Color(0xFFF8E9DF);
  static Color get bg => dark ? const Color(0xFF181B14) : const Color(0xFFF8F5EE);
  static Color get card => dark ? const Color(0xFF21251C) : const Color(0xFFFFFFFF);
  /// The thin edge around cards and panels (v1.32).
  static Color get hairline => dark ? const Color(0xFF30362A) : const Color(0xFFEBE5D8);
  static Color get paper => dark ? const Color(0xFF1E2219) : const Color(0xFFFFFDF8);
  static Color get text => dark ? const Color(0xFFE4E6DB) : const Color(0xFF2A2F22);
  static Color get muted => dark ? const Color(0xFFA7AC9E) : const Color(0xFF66695B);
  static Color get border => dark ? const Color(0xFF343A2D) : const Color(0xFFEAE3D5);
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
  static Color get doneTint => dark ? const Color(0xFF252D1C) : const Color(0xFFF4F7EC);
  static Color pick(Color light, Color darkColor) => dark ? darkColor : light;

  /// Solid fills that carry white text on both themes. The plain accents get lighter on the dark
  /// theme (so they read as text there), which made white button text on them fade.
  static const primaryFill = Color(0xFF556B2C), goldFill = Color(0xFFA9532F), skyFill = Color(0xFF2D6E8E), roseFill = Color(0xFFB0574E);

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
  static const primary = [Color(0xFF536729), Color(0xFF425420)];
  static const gold = [Color(0xFF984B29), Color(0xFF874023)];
  static const night = [Color(0xFF2A507A), Color(0xFF1D3D5E)];
  static const rose = [Color(0xFF954A41), Color(0xFF823B34)];
  static const sky = [Color(0xFF2D6680), Color(0xFF23556B)];
  static const dusk = [Color(0xFF465B2C), Color(0xFF364820)];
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
