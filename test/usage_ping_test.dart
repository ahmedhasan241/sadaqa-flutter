import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sadaqa_flutter/services/usage.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// v1.60.0: the app tells the server it was opened at most once a day, so the admin panel can
/// count how many people use it. Only the platform and «first time» are sent.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('once a UTC day, «first» only the first time, and tried again after a failure', () async {
    SharedPreferences.setMockInitialValues({});
    final sent = <Map>[];
    var fail = false;
    final client = MockClient((r) async {
      if (r.url.path != '/api/ping') return http.Response('{}', 404);
      expect(r.headers.containsKey('X-Device-Id'), isFalse, reason: 'nothing that tells installs apart');
      if (fail) return http.Response('{"error":"too_many_requests"}', 429);
      sent.add(jsonDecode(r.body) as Map);
      return http.Response('{"ok":true}', 200);
    });
    await http.runWithClient(() async {
      // Two openings on the same UTC day are counted once.
      await Usage.ping(now: DateTime.utc(2026, 12, 15, 0, 30), platform: 'android');
      await Usage.ping(now: DateTime.utc(2026, 12, 15, 21, 59), platform: 'android');
      expect(sent, [
        {'platform': 'android', 'first': true},
      ]);

      // Next day: counted again, no longer as a first open.
      fail = true;
      await Usage.ping(now: DateTime.utc(2026, 12, 16, 8), platform: 'android');
      expect(sent.length, 1, reason: 'refused by the server: nothing is remembered');
      fail = false;
      await Usage.ping(now: DateTime.utc(2026, 12, 16, 9), platform: 'android');
      await Usage.ping(now: DateTime.utc(2026, 12, 16, 23), platform: 'android');
      expect(sent, [
        {'platform': 'android', 'first': true},
        {'platform': 'android', 'first': false},
      ]);
    }, () => client);
  });
}
