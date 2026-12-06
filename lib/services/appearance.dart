import 'package:material_ui/material_ui.dart';
import '../theme.dart';
import 'store.dart';

/// Light or dark look: «تلقائي» follows the phone, or the user fixes one. Saved in Store `themeMode`.
class Appearance {
  /// 'system' | 'light' | 'dark'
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

  /// Picks light or dark from the choice (and the phone's own setting for «تلقائي»).
  static void apply() {
    final phoneDark = WidgetsBinding.instance.platformDispatcher.platformBrightness == Brightness.dark;
    final dark = mode.value == 'dark' || (mode.value == 'system' && phoneDark);
    if (dark == C.dark) return;
    C.dark = dark;
    changed.value++;
  }
}
