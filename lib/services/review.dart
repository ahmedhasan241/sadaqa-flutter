import 'package:in_app_review/in_app_review.dart';
import 'store.dart';

/// Asks for a store rating at a good moment (after finishing a set of azkar), never on first use and rarely.
/// The system sheet itself is rate-limited by Apple and Google too, so a call may show nothing.
class Review {
  static const _key = 'review';

  /// App Store id of «غَرْس» (App Store Connect › App Information › Apple ID).
  static const appStoreId = '6844809621';

  static const minDays = 5; // distinct days the app was opened
  static const minAge = Duration(days: 3); // since the first open
  static const gap = Duration(days: 120); // between two asks
  static const maxAsks = 3;

  static String _day(DateTime d) => '${d.year}-${d.month}-${d.day}';

  /// Called once per launch: counts the distinct days the app was used.
  static Future<void> noteOpen() async {
    final s = Map<String, dynamic>.from(await Store.get<Map>(_key, {}));
    final now = DateTime.now();
    s['first'] ??= now.toIso8601String();
    if (s['lastDay'] != _day(now)) {
      s['lastDay'] = _day(now);
      s['days'] = ((s['days'] as num?) ?? 0) + 1;
    }
    await Store.set(_key, s);
  }

  /// Whether the rules allow asking now (pure, for tests).
  static bool due(Map s, DateTime now) {
    final first = DateTime.tryParse(s['first'] as String? ?? '');
    if (first == null || now.difference(first) < minAge) return false;
    if (((s['days'] as num?) ?? 0) < minDays) return false;
    if (((s['asks'] as num?) ?? 0) >= maxAsks) return false;
    final asked = DateTime.tryParse(s['askedAt'] as String? ?? '');
    return asked == null || now.difference(asked) >= gap;
  }

  /// Shows the system rating sheet when [due]; otherwise does nothing.
  static Future<void> maybeAsk() async {
    try {
      final s = Map<String, dynamic>.from(await Store.get<Map>(_key, {}));
      final now = DateTime.now();
      if (!due(s, now)) return;
      if (!await InAppReview.instance.isAvailable()) return;
      s['askedAt'] = now.toIso8601String();
      s['asks'] = ((s['asks'] as num?) ?? 0) + 1;
      await Store.set(_key, s);
      await InAppReview.instance.requestReview();
    } catch (_) {
      // A rating prompt must never break the screen that asked for it.
    }
  }

  /// Opens the app's page in the store (the «قيّم غَرْس» button).
  static Future<void> openStore() => InAppReview.instance.openStoreListing(appStoreId: appStoreId);
}
