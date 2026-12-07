import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// The notifications are written as a local time in this zone and read back by Android with its own
/// rules: both must agree on Egypt's summer time (back since 2023), or summer alerts ring an hour off.
void main() {
  test("the bundled time zone data knows Egypt's summer time", () {
    tzdata.initializeTimeZones();
    final cairo = tz.getLocation('Africa/Cairo');
    expect(tz.TZDateTime.from(DateTime.utc(2026, 7, 1, 9), cairo).timeZoneOffset, const Duration(hours: 3));
    expect(tz.TZDateTime.from(DateTime.utc(2026, 12, 1, 9), cairo).timeZoneOffset, const Duration(hours: 2));
  });
}
