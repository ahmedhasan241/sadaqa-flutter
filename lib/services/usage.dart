import 'dart:io' show Platform;

import 'api.dart';
import 'store.dart';

/// Tells the server, at most once a UTC day, that the app was opened, so the admin panel can count
/// how many people use it. Only the platform and whether this is the install's first time are sent;
/// the server keeps a count per day and nothing that tells installs apart.
class Usage {
  static bool _sending = false;

  /// [now] and [platform] are for tests.
  static Future<void> ping({DateTime? now, String? platform}) async {
    if (_sending) return;
    final day = (now ?? DateTime.now()).toUtc().toIso8601String().substring(0, 10);
    if (await Store.get<String?>('usage:day', null) == day) return;
    _sending = true;
    try {
      final first = !(await Store.get<bool>('usage:counted', false));
      await Api.call('/api/ping', method: 'POST', cache: false, device: false, body: {'platform': platform ?? (Platform.isIOS ? 'ios' : 'android'), 'first': first});
      await Store.set('usage:day', day);
      await Store.set('usage:counted', true);
    } catch (_) {
      // Offline or the server is busy: the next opening tries again.
    } finally {
      _sending = false;
    }
  }
}
