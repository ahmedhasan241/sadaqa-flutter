import 'package:material_ui/material_ui.dart';

/// The app's single design source — same palette, fonts and spacing as the React Native app.
class C {
  static const primary = Color(0xFF11695A);
  static const primaryDark = Color(0xFF0A4A40);
  static const primarySoft = Color(0xFFE2F0EB);
  static const gold = Color(0xFFC8963E);
  static const goldSoft = Color(0xFFF6EBD3);
  static const bg = Color(0xFFF5F2EA);
  static const card = Color(0xFFFFFFFF);
  static const paper = Color(0xFFFFFCF5);
  static const text = Color(0xFF1D2A27);
  static const muted = Color(0xFF6F7D78);
  static const border = Color(0xFFEAE3D3);
  static const danger = Color(0xFFB4413A);
  static const sky = Color(0xFF2D6E8E);
  static const skySoft = Color(0xFFE2EEF4);
  static const rose = Color(0xFFB0574E);
  static const roseSoft = Color(0xFFF7E7E3);
  static const onPrimaryMuted = Color(0xFFCFE6DE);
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
}

const cardShadow = [
  BoxShadow(color: Color(0x0A113C32), blurRadius: 2, offset: Offset(0, 1)),
  BoxShadow(color: Color(0x0F113C32), blurRadius: 14, offset: Offset(0, 4)),
];
const raisedShadow = [BoxShadow(color: Color(0x1F113C32), blurRadius: 20, offset: Offset(0, 6))];

ThemeData buildTheme() {
  final base = ThemeData(
    useMaterial3: true,
    fontFamily: F.ui,
    colorScheme: ColorScheme.fromSeed(seedColor: C.primary, primary: C.primary, secondary: C.gold, surface: C.bg),
    scaffoldBackgroundColor: C.bg,
  );
  return base.copyWith(
    // Pages slide and fade forward smoothly (Android 15 style), instead of the default zoom.
    pageTransitionsTheme: const PageTransitionsTheme(builders: {
      TargetPlatform.android: SoftPageTransitions(),
      TargetPlatform.iOS: SoftPageTransitions(),
    }),
    appBarTheme: const AppBarTheme(
      backgroundColor: C.bg,
      foregroundColor: C.text,
      elevation: 0,
      // A soft shadow appears under the title once the page scrolls under it.
      scrolledUnderElevation: 3,
      shadowColor: Color(0x33113C32),
      surfaceTintColor: Colors.transparent,
      centerTitle: true,
      titleTextStyle: TextStyle(fontFamily: F.ui, fontWeight: FontWeight.w700, fontSize: 18, color: C.text),
    ),
    textTheme: base.textTheme.apply(bodyColor: C.text, displayColor: C.text, fontFamily: F.ui),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: Colors.white,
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
      titleTextStyle: const TextStyle(fontFamily: F.ui, fontWeight: FontWeight.w700, fontSize: 19, color: C.text),
      contentTextStyle: const TextStyle(fontFamily: F.ui, fontSize: 15, height: 1.7, color: C.text),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: C.primaryDark,
      contentTextStyle: const TextStyle(fontFamily: F.ui, fontSize: 14, color: Colors.white),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(R.md)),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: C.paper,
      showDragHandle: true,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(R.xl))),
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
