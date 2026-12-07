import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// The app's colours. Each one has a light and a dark value; [dark] picks which (see Appearance).
class C {
  static bool dark = false;
  static Color get primary => dark ? const Color(0xFF2C9C81) : const Color(0xFF11695A);
  static Color get primaryDark => dark ? const Color(0xFF0E3A33) : const Color(0xFF0A4A40);
  static Color get primarySoft => dark ? const Color(0xFF17332D) : const Color(0xFFE2F0EB);
  static Color get gold => dark ? const Color(0xFFD8A957) : const Color(0xFF9C6C22);
  static Color get goldSoft => dark ? const Color(0xFF372C1A) : const Color(0xFFF6EBD3);
  static Color get bg => dark ? const Color(0xFF0B110F) : const Color(0xFFF4F2EC);
  static Color get card => dark ? const Color(0xFF151D1A) : const Color(0xFFFFFFFF);
  /// The thin edge around cards and panels (v1.32).
  static Color get hairline => dark ? const Color(0xFF223029) : const Color(0xFFEAE5D9);
  static Color get paper => dark ? const Color(0xFF141B19) : const Color(0xFFFFFCF5);
  static Color get text => dark ? const Color(0xFFE6ECE9) : const Color(0xFF1D2A27);
  static Color get muted => dark ? const Color(0xFF9DACA7) : const Color(0xFF5E6C67);
  static Color get border => dark ? const Color(0xFF27322F) : const Color(0xFFEAE3D3);
  static Color get danger => dark ? const Color(0xFFE2726A) : const Color(0xFFB4413A);
  static Color get sky => dark ? const Color(0xFF63A9C9) : const Color(0xFF2D6E8E);
  static Color get skySoft => dark ? const Color(0xFF16303B) : const Color(0xFFE2EEF4);
  static Color get rose => dark ? const Color(0xFFD9877D) : const Color(0xFFB0574E);
  static Color get roseSoft => dark ? const Color(0xFF3A2523) : const Color(0xFFF7E7E3);
  static const onPrimaryMuted = Color(0xFFCFE6DE);
  /// Pale gold for text on green or dark banners (stays light on both themes).
  static const goldLight = Color(0xFFF6EBD3);
  /// Gold for icons and marks on green or dark banners (stays bright in both modes).
  static const goldOnDark = Color(0xFFE2B865);
  /// Tint for a done / selected card.
  static Color get doneTint => dark ? const Color(0xFF15302A) : const Color(0xFFF1F9F5);
  static Color pick(Color light, Color darkColor) => dark ? darkColor : light;

  /// Solid fills that carry white text on both themes. The plain accents get lighter on the dark
  /// theme (so they read as text there), which made white button text on them fade.
  static const primaryFill = Color(0xFF11695A), goldFill = Color(0xFFA6772A), skyFill = Color(0xFF2D6E8E), roseFill = Color(0xFFB0574E);

  /// The fill for white text, for an accent colour (other colours pass through).
  static Color fill(Color c) => c == primary ? primaryFill : c == gold ? goldFill : c == sky ? skyFill : c == rose ? roseFill : c;
}

/// Hero gradients (top → bottom).
class G {
  static const primary = [Color(0xFF147A68), Color(0xFF0A4A40)];
  static const gold = [Color(0xFFD9A955), Color(0xFFB8822E)];
  static const night = [Color(0xFF24486B), Color(0xFF12273D)];
  static const rose = [Color(0xFFC4685E), Color(0xFF8C3B33)];
  static const sky = [Color(0xFF3A86A8), Color(0xFF1F4F68)];
  static const dusk = [Color(0xFF1B5E55), Color(0xFF123E39)];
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
  BoxShadow(color: Color(0x08113C32), blurRadius: 2, offset: Offset(0, 1)),
  BoxShadow(color: Color(0x0D113C32), blurRadius: 20, offset: Offset(0, 8)),
];
const raisedShadow = [BoxShadow(color: Color(0x1F113C32), blurRadius: 20, offset: Offset(0, 6))];

ThemeData buildTheme() {
  final base = ThemeData(
    useMaterial3: true,
    fontFamily: F.ui,
    brightness: C.dark ? Brightness.dark : Brightness.light,
    colorScheme: ColorScheme.fromSeed(
      seedColor: const Color(0xFF11695A),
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
    // Pages slide and fade forward smoothly (Android 15 style), instead of the default zoom.
    pageTransitionsTheme: const PageTransitionsTheme(builders: {
      TargetPlatform.android: SoftPageTransitions(),
      TargetPlatform.iOS: SoftPageTransitions(),
    }),
    appBarTheme: AppBarTheme(
      backgroundColor: C.bg,
      foregroundColor: C.text,
      systemOverlayStyle: C.dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      elevation: 0,
      // A soft shadow appears under the title once the page scrolls under it.
      scrolledUnderElevation: 3,
      shadowColor: C.dark ? Colors.black : const Color(0x33113C32),
      surfaceTintColor: Colors.transparent,
      centerTitle: false,
      titleSpacing: 4,
      titleTextStyle: TextStyle(fontFamily: F.ui, fontWeight: FontWeight.w800, fontSize: 19, color: C.text),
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
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? Colors.white : null),
      trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? C.primary : null),
    ),
  );
}

/// New pages glide in from the reading side and fade up; going back plays it in reverse.
/// Short (340 ms) with an ease-out curve so screens feel quick but never jump.
class SoftPageTransitions extends PageTransitionsBuilder {
  const SoftPageTransitions();

  @override
  Duration get transitionDuration => const Duration(milliseconds: 340);

  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 280);

  @override
  Widget buildTransitions<T>(PageRoute<T> route, BuildContext context, Animation<double> animation, Animation<double> secondaryAnimation, Widget child) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final a = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic);
    return FadeTransition(
      opacity: CurvedAnimation(parent: animation, curve: const Interval(0, 0.7, curve: Curves.easeOut)),
      child: SlideTransition(
        position: Tween(begin: Offset(rtl ? -0.14 : 0.14, 0), end: Offset.zero).animate(a),
        child: ScaleTransition(scale: Tween(begin: 0.985, end: 1.0).animate(a), child: child),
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
