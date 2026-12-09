import 'package:material_ui/material_ui.dart';
import '../theme.dart';
import 'store.dart';

/// Light or dark look: «تلقائي» follows the phone, «ليلًا فقط» follows the clock, or the user fixes one.
/// Saved in Store `themeMode`.
class Appearance {
  /// 'system' | 'night' | 'light' | 'dark'
  static final mode = ValueNotifier<String>('system');

  /// Bumped whenever [C.dark] flips, so the app can repaint every screen.
  static final changed = ValueNotifier<int>(0);

  /// Text size across the app, on top of the phone's own font size (1 = normal).
  static final textScale = ValueNotifier<double>(1);

  static Future<void> load() async {
    mode.value = await Store.get<String>('themeMode', 'system');
    textScale.value = (await Store.get<num>('textScale', 1)).toDouble();
    apply();
  }

  static Future<void> set(String m) async {
    mode.value = m;
    await Store.set('themeMode', m);
    apply();
  }

  static Future<void> setTextScale(double v) async {
    textScale.value = v;
    await Store.set('textScale', v);
  }

  /// «ليلًا فقط»: the hours that get the dark look, from six in the evening to six in the morning.
  static bool isNight(DateTime t) => t.hour >= 18 || t.hour < 6;

  /// Picks light or dark from the choice (the phone's own setting for «تلقائي», the clock for «ليلًا فقط»).
  static void apply({DateTime? now}) {
    final phoneDark = WidgetsBinding.instance.platformDispatcher.platformBrightness == Brightness.dark;
    final dark = mode.value == 'dark' || (mode.value == 'system' && phoneDark) || (mode.value == 'night' && isNight(now ?? DateTime.now()));
    if (dark == C.dark) return;
    C.dark = dark;
    changed.value++;
  }
}
