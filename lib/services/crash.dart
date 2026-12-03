import 'package:flutter/foundation.dart';
import 'api.dart';

/// Sends uncaught errors to the server (/api/crash) so they show in the admin panel, like the RN app.
class Crash {
  static const version = 'flutter-1.0.0';

  static void install() {
    final prev = FlutterError.onError;
    FlutterError.onError = (d) {
      prev?.call(d);
      report(d.exception, d.stack, kind: 'render');
    };
    PlatformDispatcher.instance.onError = (e, s) {
      report(e, s, kind: 'async', fatal: true);
      return true;
    };
  }

  static void report(Object e, StackTrace? s, {String kind = 'error', bool fatal = false}) {
    if (kDebugMode) return;
    Api.call('/api/crash', method: 'POST', cache: false, body: {
      'version': version,
      'platform': 'android-flutter',
      'device': defaultTargetPlatform.name,
      'items': [
        {'message': e.toString(), 'stack': s?.toString(), 'kind': kind, 'fatal': fatal},
      ],
    }).catchError((_) => null);
  }
}
