import 'dart:ui' show DartPluginRegistrant;
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;
import '../data/repo.dart';
import '../util/ar.dart';
import 'challenges.dart';
import 'prayer.dart';
import 'schedule.dart';
import 'settings.dart';
import 'store.dart';
import 'tracker.dart';

final _plugin = FlutterLocalNotificationsPlugin();

const _actPrayed = 'prayed', _actJamaah = 'prayed_jamaah', _actClose = 'close';
const _icon = 'ic_stat_sadaqa';

/// Where a tapped notification wants to go; the app shell listens and navigates.
final ValueNotifier<String?> pendingRoute = ValueNotifier(null);

// Many phones refuse new alarms past ~500 per app: the daily adhkar and the dated plan share 420.
const _budget = 420, _datedMax = 180, _daysAhead = 14;

/// «صلّيت» / «صلّيت جماعة» / «إغلاق» — handled even when the app is closed (background isolate).
@pragma('vm:entry-point')
Future<void> onBackgroundResponse(NotificationResponse r) async {
  DartPluginRegistrant.ensureInitialized();
  await _handleAction(r);
}

Future<bool> _handleAction(NotificationResponse r) async {
  final p = r.payload ?? '';
  if (!p.startsWith('prayer|') || r.actionId == null) return false;
  final parts = p.split('|'); // prayer|2026-12-03|Asr
  final day = parts[1], key = parts[2];
  if (r.actionId == _actPrayed || r.actionId == _actJamaah) {
    if (prayerKeys.contains(key)) await Tracker.setPrayer(day, key, r.actionId == _actJamaah ? 2 : 1);
  }
  await clearPrayerAlerts(day, key);
  return true;
}

/// Takes the prayer's alert down and cancels its «هل صلّيت؟» nudges.
Future<void> clearPrayerAlerts(String day, String key) async {
  if (!prayerKeys.contains(key)) return;
  for (var f = 0; f <= followUps; f++) {
    await _plugin.cancel(id: prayerAlertId(day, key, f));
  }
}

class Notify {
  static bool _ready = false;

  static Future<void> init() async {
    if (_ready) return;
    tzdata.initializeTimeZones();
    try {
      tz.setLocalLocation(tz.getLocation((await FlutterTimezone.getLocalTimezone()).identifier));
    } catch (_) {
      tz.setLocalLocation(tz.getLocation('Africa/Cairo'));
    }
    await _plugin.initialize(
      settings: const InitializationSettings(android: AndroidInitializationSettings(_icon)),
      onDidReceiveNotificationResponse: (r) async {
        if (await _handleAction(r)) return;
        final p = r.payload ?? '';
        if (p.startsWith('route|')) pendingRoute.value = p.substring(6);
        if (p.startsWith('prayer|')) pendingRoute.value = '/';
      },
      onDidReceiveBackgroundNotificationResponse: onBackgroundResponse,
    );
    final launch = await _plugin.getNotificationAppLaunchDetails();
    final lr = launch?.notificationResponse;
    if (launch?.didNotificationLaunchApp == true && lr != null && !(await _handleAction(lr))) {
      final p = lr.payload ?? '';
      if (p.startsWith('route|')) pendingRoute.value = p.substring(6);
    }
    _ready = true;
  }

  static AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();

  /// Asks for notification permission (Android 13+) — channels are created first so the prompt shows.
  static Future<bool> ensurePermission() async {
    final a = _android;
    if (a == null) return false;
    await _ensureChannels(await NotifySettings.load());
    return await a.requestNotificationsPermission() ?? false;
  }

  static Future<bool> canExact() async => await _android?.canScheduleExactNotifications() ?? false;

  /// Opens «Alarms & reminders» so the adhan comes on the exact minute (Android 12+).
  static Future<void> requestExact() async => _android?.requestExactAlarmsPermission();

  // ---- Channels: Android fixes a channel's sound, so each kind × sound has its own ----

  static const _soundLabel = {'adhan': 'أذان', 'chime': 'نغمة هادئة', 'default': 'صوت الهاتف', 'silent': 'صامت', 'voice': 'بصوت'};

  static String _channel(Ch c, NotifySettings s) {
    final sound = switch (c) {
      Ch.prayer => s.prayerSound,
      Ch.nudge => s.reminderSound == 'silent' ? 'default' : s.reminderSound,
      _ => s.reminderSound,
    };
    // «prayer2»: the adhan channel plays on the alarm stream, so it is heard even with the ringer on vibrate.
    return '${c == Ch.prayer ? 'prayer2' : c.name}_$sound';
  }

  /// Android fixes a channel's sound once created, so a new sound needs a new channel id.
  static const _salawatChannel = 'salawat_voice_salawat_sheikh';

  static AndroidNotificationChannel _channelSpec(String id) {
    final parts = id.split('_');
    final alarm = parts.first == 'prayer2';
    final kind = alarm ? 'prayer' : parts.first;
    final sound = parts.sublist(1).join('_');
    final names = {'prayer': 'مواقيت الصلاة', 'nudge': 'هل صلّيت؟ (بعد الأذان)', 'azkar': 'الأذكار', 'reminders': 'تذكيرات إسلامية', 'dhikr': 'أذكار متنوعة', 'salawat': 'صلّي على محمد ﷺ'};
    final importance = sound == 'silent' ? Importance.low : (kind == 'prayer' ? Importance.max : (kind == 'reminders' || kind == 'dhikr' || kind == 'salawat' ? Importance.defaultImportance : Importance.high));
    AndroidNotificationSound? snd;
    if (sound == 'adhan') snd = const RawResourceAndroidNotificationSound('adhan');
    if (sound == 'chime') snd = const RawResourceAndroidNotificationSound('chime');
    if (sound.startsWith('voice')) snd = RawResourceAndroidNotificationSound(sound.replaceFirst('voice_', ''));
    return AndroidNotificationChannel(
      id,
      kind == 'salawat' ? names[kind]! : '${names[kind] ?? kind} — ${_soundLabel[sound.startsWith('voice') ? 'voice' : sound] ?? sound}${sound.startsWith('voice_') ? ' ${sound.substring(sound.length - 2)}' : ''}',
      importance: importance,
      playSound: sound != 'silent',
      sound: snd,
      enableVibration: sound != 'silent',
      audioAttributesUsage: alarm ? AudioAttributesUsage.alarm : AudioAttributesUsage.notification,
    );
  }

  static Future<void> _ensureChannels(NotifySettings s, {List<dynamic> voiced = const []}) async {
    final a = _android;
    if (a == null) return;
    final ids = {for (final c in Ch.values) _channel(c, s)};
    await a.deleteNotificationChannel(channelId: 'salawat_voice_salawat'); // v1.4.1's computer voice
    for (final old in const ['prayer_adhan', 'prayer_chime', 'prayer_default', 'prayer_silent']) {
      await a.deleteNotificationChannel(channelId: old); // before v1.5 the adhan used the notification stream
    }
    if (s.salawatEvery > 0) ids.add(s.dhikrSound == 'silent' ? 'dhikr_silent' : _salawatChannel);
    if (s.dhikrEvery > 0 || s.salawatEvery > 0) {
      ids.add('dhikr_chime');
      ids.add('dhikr_silent');
      if (s.dhikrSound == 'voice') {
        for (final d in voiced) {
          ids.add('dhikr_voice_${d['sound']}');
        }
      } else {
        ids.add('dhikr_${s.dhikrSound}');
      }
    }
    for (final id in ids) {
      await a.createNotificationChannel(_channelSpec(id));
    }
  }

  /// [lastsMinutes]: the alert takes itself down after that long (the varied adhkar make way for the next one
  /// instead of piling up in the shade). Prayer alerts get their own group so Android never folds them —
  /// and their «صلّيت» buttons — into the bundle of adhkar.
  static AndroidNotificationDetails _details(String channel, {bool sticky = false, bool prayerButtons = false, String? big, int? lastsMinutes}) {
    final spec = _channelSpec(channel);
    return AndroidNotificationDetails(
      groupKey: prayerButtons ? 'sadaqa.prayer' : null,
      timeoutAfter: lastsMinutes != null && lastsMinutes > 0 ? lastsMinutes * 60000 : null,
      channel,
      spec.name,
      importance: spec.importance,
      priority: sticky ? Priority.max : Priority.high,
      sound: spec.sound,
      playSound: spec.playSound,
      audioAttributesUsage: spec.audioAttributesUsage,
      ongoing: sticky,
      autoCancel: !sticky,
      category: sticky ? AndroidNotificationCategory.reminder : null,
      visibility: NotificationVisibility.public,
      styleInformation: big != null ? BigTextStyleInformation(big) : null,
      actions: prayerButtons
          ? const [
              AndroidNotificationAction(_actPrayed, '✅ صلّيت', cancelNotification: true),
              AndroidNotificationAction(_actJamaah, '🕌 صلّيت جماعة', cancelNotification: true),
              AndroidNotificationAction(_actClose, 'إغلاق', cancelNotification: true),
            ]
          : null,
    );
  }

  static bool _syncing = false;

  /// Replaces every scheduled reminder with a fresh plan. Returns how many were scheduled.
  static Future<int> sync({bool ask = false}) async {
    if (_syncing || defaultTargetPlatform != TargetPlatform.android) return 0;
    _syncing = true;
    try {
      await init();
      final s = await NotifySettings.load();
      await Repo.preload();
      final voiced = await Repo.voicedDhikr();
      await _ensureChannels(s, voiced: voiced);
      if (ask && !await ensurePermission()) return 0;
      if (!(await _android?.areNotificationsEnabled() ?? false)) return 0;

      final days = await Prayer.days(_daysAhead);
      final act = await Tracker.activity();
      // Varied reminders: spoken adhkar interleaved with ayat, hadith and duas.
      final hourly = (await Repo.load('hourly')) as Map;
      final pool = (hourly['HOURLY'] as List).cast<Map>();
      final varied = <Map>[];
      for (var i = 0; i < voiced.length || i < pool.length; i++) {
        if (i < voiced.length) varied.add({...voiced[i] as Map, 'route': '/tasbih'});
        if (i < pool.length) varied.add(pool[i]);
      }
      final slots = dhikrSlots(s.dhikrEvery, s.dhikrNight, varied.length, DateTime.now().difference(DateTime(DateTime.now().year)).inDays);
      final chList = await Repo.challenges();
      final chStore = await Challenges.store();
      final tracker = await Tracker.all();
      final active = chList.where((c) => chStore[c['id']] != null).toList();
      final pending = active.where((c) {
        final p = Challenges.progress(c, chStore[c['id']], tracker);
        return !p.finished && p.todayCounts && !p.todayDone;
      }).map((c) => c['title'] as String).toList();
      var plan = buildSchedule(s, days, DateTime.now(), Ctx(prayedToday: await Tracker.prayedOn(dateKey()), streak: s.streak ? act.$1 : 0, activeToday: act.$2, challengesActive: active.length, challengesPendingToday: pending),
          reminders: await Repo.reminders(), nasiha: await Repo.nasiha());
      final room = (_budget - slots.length).clamp(0, _datedMax);
      if (plan.length > room) plan = plan.sublist(0, room);

      await _plugin.cancelAll();
      final exact = await canExact();
      final mode = exact ? AndroidScheduleMode.exactAllowWhileIdle : AndroidScheduleMode.inexactAllowWhileIdle;
      var other = 2000000;
      for (final p in plan) {
        final isPrayer = p.prayerKey != null;
        // The adhan itself is an alarm clock: exact to the minute and never held back by battery saving.
        final adhan = isPrayer && p.channel == Ch.prayer;
        await _plugin.zonedSchedule(
          id: p.id ?? other++,
          scheduledDate: tz.TZDateTime.from(p.at, tz.local),
          notificationDetails: NotificationDetails(android: _details(_channel(p.channel, s), sticky: p.sticky, prayerButtons: isPrayer, big: p.body)),
          androidScheduleMode: adhan && exact ? AndroidScheduleMode.alarmClock : mode,
          title: p.title,
          body: p.body,
          payload: isPrayer ? 'prayer|${p.prayerDay}|${p.prayerKey}' : 'route|${p.route ?? '/'}',
        );
      }
      // «صلِّ على سيدنا محمد ﷺ» every N minutes (default 2): one repeating alert that replaces itself,
      // outside the schedule budget, with one fixed wording and no counts. With the voice setting it is said aloud.
      if (s.salawatEvery > 0) {
        const f = {'title': 'صلّي على محمد ﷺ', 'text': 'اللَّهُمَّ صَلِّ وَسَلِّمْ وَبَارِكْ عَلَى سَيِّدِنَا مُحَمَّدٍ'};
        // Its own channel with the spoken «صلّي على محمد» clip (res/raw/salawat_sheikh.mp3, the sheikh from Hisn al-Muslim), whatever the adhkar sound is.
        final ch = s.dhikrSound == 'silent' ? 'dhikr_silent' : _salawatChannel;
        await _plugin.periodicallyShowWithDuration(
          id: 3999999,
          repeatDurationInterval: Duration(minutes: s.salawatEvery < 1 ? 1 : s.salawatEvery),
          notificationDetails: NotificationDetails(android: _details(ch, big: f['text'])),
          androidScheduleMode: mode,
          title: f['title'],
          body: f['text'],
          payload: 'route|/salawat',
        );
      }
      // Varied adhkar: each time of day repeats daily, so they keep coming even if the app stays closed.
      final now = tz.TZDateTime.now(tz.local);
      for (var i = 0; i < slots.length; i++) {
        final sl = slots[i];
        final d = varied[sl.index];
        final spoken = d['sound'] != null;
        var when = tz.TZDateTime(tz.local, now.year, now.month, now.day, sl.hour, sl.minute);
        if (!when.isAfter(now)) when = when.add(const Duration(days: 1));
        final ch = s.dhikrSound == 'voice' ? (spoken ? 'dhikr_voice_${d['sound']}' : 'dhikr_chime') : 'dhikr_${s.dhikrSound}';
        await _plugin.zonedSchedule(
          id: dhikrIdBase + i,
          scheduledDate: when,
          notificationDetails: NotificationDetails(android: _details(ch, big: d['text'], lastsMinutes: s.dhikrEvery)),
          androidScheduleMode: mode,
          title: d['title'],
          body: d['text'],
          payload: 'route|${d['route'] ?? '/tasbih'}',
          matchDateTimeComponents: DateTimeComponents.time,
        );
      }
      await Store.set('notifySyncedAt', DateTime.now().toIso8601String());
      return plan.length + slots.length + (s.salawatEvery > 0 ? 1 : 0);
    } catch (e) {
      debugPrint('notify sync failed: $e');
      return 0;
    } finally {
      _syncing = false;
    }
  }

  /// Re-plans only if the last plan is older than [minutes] (cheap to call on every app resume).
  static Future<void> syncIfStale({int minutes = 30}) async {
    final at = DateTime.tryParse(await Store.get<String>('notifySyncedAt', '') );
    if (at == null || DateTime.now().difference(at).inMinutes >= minutes) await sync();
  }

  static Future<int> pendingCount() async => (await _plugin.pendingNotificationRequests()).length;

  /// Samples from settings: the prayer one looks exactly like the real alert (stays + buttons).
  static Future<bool> test(String kind) async {
    await init();
    if (!await ensurePermission()) return false;
    final s = await NotifySettings.load();
    final when = tz.TZDateTime.now(tz.local).add(const Duration(seconds: 5));
    final mode = await canExact() ? AndroidScheduleMode.exactAllowWhileIdle : AndroidScheduleMode.inexactAllowWhileIdle;
    if (kind == 'salawat') {
      await _ensureChannels(s, voiced: await Repo.voicedDhikr());
      final ch = s.dhikrSound == 'silent' ? 'dhikr_silent' : _salawatChannel;
      await _plugin.zonedSchedule(id: 4000002, scheduledDate: when, notificationDetails: NotificationDetails(android: _details(ch)), androidScheduleMode: mode, title: 'صلّي على محمد ﷺ', body: 'اللَّهُمَّ صَلِّ وَسَلِّمْ وَبَارِكْ عَلَى سَيِّدِنَا مُحَمَّدٍ', payload: 'route|/salawat');
      return true;
    }
    if (kind == 'dhikr') {
      final voiced = await Repo.voicedDhikr();
      await _ensureChannels(s, voiced: voiced);
      final d = voiced[DateTime.now().millisecond % voiced.length];
      final ch = s.dhikrSound == 'voice' ? 'dhikr_voice_${d['sound']}' : 'dhikr_${s.dhikrSound}';
      await _plugin.zonedSchedule(id: 4000001, scheduledDate: when, notificationDetails: NotificationDetails(android: _details(ch)), androidScheduleMode: mode, title: d['title'], body: d['text'], payload: 'route|/tasbih');
      return true;
    }
    final prayer = kind == 'prayer';
    if (prayer) await _ensureChannels(s);
    await _plugin.zonedSchedule(
      id: 4000000,
      scheduledDate: when,
      notificationDetails: NotificationDetails(android: _details(_channel(prayer ? Ch.prayer : Ch.reminders, s), sticky: prayer && s.prayerSticky, prayerButtons: prayer)),
      androidScheduleMode: prayer && await canExact() ? AndroidScheduleMode.alarmClock : mode,
      title: prayer ? '🕌 تجربة: حان موعد الصلاة' : '🔔 تجربة التنبيهات',
      body: prayer ? 'هكذا سيصلك تنبيه الصلاة — جرّب زر «صلّيت»' : 'سبحان الله وبحمده، سبحان الله العظيم',
      payload: prayer ? 'prayer|${dateKey()}|Sample' : 'route|/settings',
    );
    return true;
  }
}
