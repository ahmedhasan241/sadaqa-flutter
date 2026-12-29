import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sadaqa_flutter/services/plan_batch.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

const _plan = MethodChannel('sadaqa/plan'), _plugin = MethodChannel('dexterous.com/flutter/local_notifications');
const _details = AndroidNotificationDetails('dhikr_app_dhikr_03', 'أذكار', styleInformation: BigTextStyleInformation('نص', contentTitle: 'ع'), timeoutAfter: 900000,
    actions: [AndroidNotificationAction('pause_hour', '⏸ إيقاف ساعة', cancelNotification: true)]);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  tzdata.initializeTimeZones();
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final cairo = tz.getLocation('Africa/Cairo');
  setUp(() => debugDefaultTargetPlatformOverride = TargetPlatform.android);
  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    messenger.setMockMethodCallHandler(_plan, null);
    messenger.setMockMethodCallHandler(_plugin, null);
  });

  test('a notification is written down exactly as the plugin writes it', () async {
    Object? sent;
    messenger.setMockMethodCallHandler(_plugin, (c) async {
      sent = c.arguments;
      return null;
    });
    final at = tz.TZDateTime.now(cairo).add(const Duration(hours: 3));
    await AndroidFlutterLocalNotificationsPlugin().zonedSchedule(id: 7, title: 'ع', body: 'ن', scheduledDate: at, payload: 'route|/x', notificationDetails: _details, scheduleMode: AndroidScheduleMode.alarmClock);
    expect(sent, isNotNull);
    expect(PlanBatch.args(7, at, _details, AndroidScheduleMode.alarmClock, 'ع', 'ن', 'route|/x'), sent);
  });

  test('the plan goes in parts and nothing is lost', () async {
    final calls = <String>[];
    var got = 0;
    messenger.setMockMethodCallHandler(_plan, (c) async {
      calls.add(c.method);
      if (c.method == 'add') got += ((c.arguments as Map)['items'] as List).length;
      return c.method == 'commit' ? got : null;
    });
    final b = (await PlanBatch.begin())!;
    final at = tz.TZDateTime.now(cairo).add(const Duration(hours: 3));
    for (var i = 0; i < 95; i++) {
      await b.add(i, at, _details, AndroidScheduleMode.exactAllowWhileIdle, null, null, '');
    }
    expect(await b.commit(), 95);
    expect(calls, ['begin', 'add', 'add', 'add', 'commit']);
  });

  test('where Android does not answer, the plugin does it as before', () async {
    expect(await PlanBatch.begin(), isNull);
    expect(await PlanBatch.cancel([1]), isFalse);
  });

  test('the native side writes the plan off the main thread', () {
    final kt = File('android/app/src/main/kotlin/com/sadaqa/sadaqa_flutter/MainActivity.kt').readAsStringSync();
    expect(kt, contains('"sadaqa/plan", StandardMethodCodec.INSTANCE, messenger.makeBackgroundTaskQueue()'));
  });
}
