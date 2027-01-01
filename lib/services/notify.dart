import 'dart:io' show File;
import 'dart:ui' show Color, DartPluginRegistrant;
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;
import '../data/repo.dart';
import '../util/ar.dart';
import 'adhan.dart';
import 'anniversaries.dart';
import 'app_link.dart';
import 'challenges.dart';
import 'custom_alerts.dart';
import 'muezzins.dart';
import 'plan_batch.dart';
import 'prayer.dart';
import 'schedule.dart';
import 'settings.dart';
import 'sounds.dart';
import 'store.dart';
import 'tracker.dart';
import '../util/days.dart';

final _plugin = FlutterLocalNotificationsPlugin();
const _iosPrayerCategory = 'prayer';

const _actPrayed = 'prayed', _actJamaah = 'prayed_jamaah', _actAzkar = 'azkar', _actStop = 'alarm_stop', _actSnooze = 'alarm_snooze', _actPause = 'pause_hour';

/// Android FLAG_INSISTENT: the sound loops until the alarm is stopped.
const _insistent = 4;

/// The prayer alert's «📿 أذكار بعد الصلاة» button opens this screen.
const afterPrayerAzkar = '/azkar/prayer';

/// Where a tapped prayer alert (or one of its buttons that opens the app) leads.
String prayerTapRoute(String? actionId) => actionId == _actAzkar ? afterPrayerAzkar : '/';
const snoozeMinutes = 5;
const _icon = 'ic_stat_sadaqa';

/// Where a tapped notification wants to go; the app shell listens and navigates.
final ValueNotifier<String?> pendingRoute = ValueNotifier(null);

// Many phones refuse new alarms past ~500 per app: the daily adhkar and the dated plan share 420.
/// Android allows ~500 pending alarms per app; stay under it.
const _budget = 470, _datedMax = 180, _daysAhead = 14;
/// Death anniversaries: one reminder on the day, [annivAfter] after Dhuhr, for all the names of that day.
const annivIdBase = 4600000, annivAfter = Duration(minutes: 10), annivPrayer = 'Dhuhr';
/// v1.62.2: names in «أحبابي» with no death date: one reminder a day, [undatedAfter] after Asr, until all have it.
const undatedIdBase = 4660000, undatedAfter = Duration(minutes: 20), undatedPrayer = 'Asr';

/// «صلّيت» / «صلّيت جماعة» / «إغلاق» — handled even when the app is closed (background isolate).
@pragma('vm:entry-point')
Future<void> onBackgroundResponse(NotificationResponse r) async {
  DartPluginRegistrant.ensureInitialized();
  await _handleAction(r);
}

Future<bool> _handleAction(NotificationResponse r) async {
  final p = r.payload ?? '';
  // «⏸ إيقاف ساعة» on the salawat or a dhikr: none of them for an hour (also with the app closed).
  if (r.actionId == _actPause) {
    await Notify.pause(const Duration(hours: 1));
    return true;
  }
  if (p.startsWith('alarm|')) {
    if (r.actionId == _actSnooze) await Notify.snooze(p);
    return r.actionId != null; // «إيقاف» is handled by Android (the notification is removed)
  }
  // «أذكار بعد الصلاة» opens the app: the caller routes it; the alert itself goes like after «صلّيت».
  if (!p.startsWith('prayer|') || r.actionId == null) return false;
  if (r.actionId == _actAzkar) {
    final x = p.split('|');
    await clearPrayerAlerts(x[1], x[2]);
    return false;
  }
  final parts = p.split('|'); // prayer|2026-12-03|Asr
  final day = parts[1], key = parts[2];
  if (r.actionId == _actPrayed || r.actionId == _actJamaah) {
    if (prayerKeys.contains(key)) await Tracker.setPrayer(day, key, r.actionId == _actJamaah ? 2 : 1);
  }
  await clearPrayerAlerts(day, key);
  return true;
}

/// Takes notifications down, shown or planned: off the main thread where the app is open on Android.
Future<void> _cancel(List<int> ids) async {
  if (await PlanBatch.cancel(ids)) return;
  for (final id in ids) {
    await _plugin.cancel(id: id);
  }
}

/// Takes the prayer's alert down and cancels its «هل صلّيت؟» nudges.
Future<void> clearPrayerAlerts(String day, String key) async {
  if (!prayerKeys.contains(key)) return;
  await _cancel([for (var f = 0; f <= followUps; f++) prayerAlertId(day, key, f)]);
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
      settings: InitializationSettings(
        android: const AndroidInitializationSettings(_icon),
        // iPhone: permission is asked when reminders are turned on (sync(ask: true)), not at launch.
        iOS: DarwinInitializationSettings(requestAlertPermission: false, requestBadgePermission: false, requestSoundPermission: false, notificationCategories: [
          // Long-press a prayer alert: «أذكار بعد الصلاة» opens them.
          DarwinNotificationCategory(_iosPrayerCategory, actions: [
            DarwinNotificationAction.plain(_actAzkar, '📿 أذكار بعد الصلاة', options: {DarwinNotificationActionOption.foreground}),
          ]),
        ]),
      ),
      onDidReceiveNotificationResponse: (r) async {
        if (await _handleAction(r)) return;
        final p = r.payload ?? '';
        if (p.startsWith('route|')) pendingRoute.value = p.substring(6);
        if (p.startsWith('prayer|')) {
          pendingRoute.value = prayerTapRoute(r.actionId);
          if (r.actionId == null) _continueAdhan(p);
        }
        if (p.startsWith('alarm|')) pendingRoute.value = alarmRoute(p);
      },
      onDidReceiveBackgroundNotificationResponse: onBackgroundResponse,
    );
    final launch = await _plugin.getNotificationAppLaunchDetails();
    final lr = launch?.notificationResponse;
    if (launch?.didNotificationLaunchApp == true && lr != null && !(await _handleAction(lr))) {
      final p = lr.payload ?? '';
      if (p.startsWith('route|')) pendingRoute.value = p.substring(6);
      if (p.startsWith('prayer|')) {
        if (lr.actionId != null) pendingRoute.value = prayerTapRoute(lr.actionId);
        if (lr.actionId == null) _continueAdhan(p);
      }
      if (p.startsWith('alarm|')) pendingRoute.value = alarmRoute(p);
    }
    // A ringing alert played by the app (tapped, or the alarm shown over the lock screen).
    // Android also passes an opened ghars:// link here.
    void open(String? r) {
      final to = routeOrLink(r);
      if (to != null) pendingRoute.value = to;
    }

    Adhan.listen(open);
    open(await Adhan.takeRoute());
    _ready = true;
  }

  /// iPhone: the prayer whose adhan the app is playing after its alert was tapped (the bar with «إيقاف»).
  static final ValueNotifier<String?> continuing = ValueNotifier(null);

  /// iPhone sounds only the first half-minute of an alert. The adhan's alert tapped within five minutes
  /// (`prayer|day|key|atMs`): the app plays the rest of it, from where the alert's sound stopped.
  static Future<void> _continueAdhan(String payload) async {
    if (defaultTargetPlatform != TargetPlatform.iOS) return;
    final x = payload.split('|');
    if (x.length < 4) return;
    final late = DateTime.now().difference(DateTime.fromMillisecondsSinceEpoch(int.tryParse(x[3]) ?? 0));
    if (late.inSeconds < -60 || late > const Duration(minutes: 5)) return;
    final key = x[2];
    final s = await NotifySettings.load();
    final a = await AlertSounds.load();
    if (s.prayerSound != 'adhan' || a.modeFor(key) == 'silent') return;
    await Muezzins.init();
    continuing.value = key;
    await Adhan.preview(Muezzins.ref(a.muezzinFor(key), fajr: key == 'Fajr'), -1, start: late.inMilliseconds.clamp(0, 29000) / 1000);
  }

  /// `alarm|2026-12-06|Fajr|untilMs` → the alarm screen.
  static String alarmRoute(String payload) {
    final x = payload.split('|');
    return '/alarm?d=${x[1]}&p=${x[2]}';
  }

  static AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();

  static IOSFlutterLocalNotificationsPlugin? get _ios =>
      _plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();

  /// Asks for notification permission (Android 13+) — channels are created first so the prompt shows.
  /// On iPhone the system asks once; after that this only says whether it was allowed.
  static Future<bool> ensurePermission() async {
    final i = _ios;
    if (i != null) return await i.requestPermissions(alert: true, sound: true) ?? false;
    final a = _android;
    if (a == null) return false;
    await _ensureChannels(await NotifySettings.load());
    return await a.requestNotificationsPermission() ?? false;
  }

  static Future<bool> canExact() async => await _android?.canScheduleExactNotifications() ?? false;

  /// Opens «Alarms & reminders» so the adhan comes on the exact minute (Android 12+).
  static Future<void> requestExact() async => _android?.requestExactAlarmsPermission();

  /// Lets the prayer alarm light up the screen over the lock screen, like a clock alarm (Android 14+).
  static Future<void> requestFullScreen() async => _android?.requestFullScreenIntentPermission();

  /// Stops a ringing (or upcoming) alarm for this prayer and day.
  static Future<void> stopAlarm(String day, String key) async {
    await init();
    await _cancel([alarmId(day, key), _snoozeId]);
  }

  /// Is an alarm sounding right now? (Shown in the tray.)
  static Future<bool> alarmShowing() async {
    final list = await _android?.getActiveNotifications() ?? [];
    return list.any((n) => (n.payload ?? '').startsWith('alarm|'));
  }

  static const _snoozeId = 4100000;

  /// «غفوة»: the alarm comes back in [snoozeMinutes], unless the adhan is too close by then.
  static Future<void> snooze(String payload) async {
    final x = payload.split('|');
    final until = DateTime.fromMillisecondsSinceEpoch(int.tryParse(x.length > 3 ? x[3] : '') ?? 0);
    final when = DateTime.now().add(const Duration(minutes: snoozeMinutes));
    if (!when.isBefore(until)) return;
    tzdata.initializeTimeZones();
    try {
      tz.setLocalLocation(tz.getLocation((await FlutterTimezone.getLocalTimezone()).identifier));
    } catch (_) {
      tz.setLocalLocation(tz.getLocation('Africa/Cairo'));
    }
    final s = await NotifySettings.load();
    final name = x[2] == 'Qiyam' ? 'قيام الليل' : prayerNames[x[2]] ?? 'الصلاة';
    await _plugin.zonedSchedule(
      id: _snoozeId,
      scheduledDate: tz.TZDateTime.from(when, tz.local),
      notificationDetails: NotificationDetails(android: _alarmDetails(_channel(Ch.alarm, s), until.difference(when))),
      androidScheduleMode: AndroidScheduleMode.alarmClock,
      title: '⏰ منبه ${x[2] == 'Qiyam' ? '' : 'صلاة '}$name (بعد الغفوة)',
      body: 'قم الآن وتوضأ — اقترب الأذان',
      payload: payload,
    );
  }

  /// A real alarm: full screen over the lock screen, alarm volume, the tone loops until «إيقاف»
  /// (or until just before the adhan, so it never sounds over it).
  static AndroidNotificationDetails _alarmDetails(String channel, Duration rings) {
    final spec = _channelSpec(channel);
    return AndroidNotificationDetails(
      channel,
      spec.name,
      icon: _icon,
      color: const Color(0xFF2B3A6B),
      largeIcon: const DrawableResourceAndroidBitmap('notif_alarm'),
      subText: 'منبه الصلاة',
      importance: Importance.max,
      priority: Priority.max,
      sound: spec.sound,
      playSound: true,
      enableVibration: true,
      vibrationPattern: Int64List.fromList([0, 800, 600, 800, 600, 800]),
      audioAttributesUsage: AudioAttributesUsage.alarm,
      category: AndroidNotificationCategory.alarm,
      fullScreenIntent: true,
      ongoing: true,
      autoCancel: false,
      visibility: NotificationVisibility.public,
      additionalFlags: Int32List.fromList([_insistent]),
      timeoutAfter: rings.inMilliseconds > 60000 ? rings.inMilliseconds : 60000,
      actions: const [
        AndroidNotificationAction(_actStop, '⏹ إيقاف المنبه', cancelNotification: true, showsUserInterface: false),
        AndroidNotificationAction(_actSnooze, '💤 غفوة ٥ دقائق', cancelNotification: true),
      ],
    );
  }

  // ---- Channels: Android fixes a channel's sound, so each kind × sound has its own ----

  static const _soundLabel = {'phone': 'نغمة منبه الهاتف', 'adhan': 'أذان', 'byapp': 'الأذان كاملًا', 'chime': 'نغمة هادئة', 'default': 'صوت الهاتف', 'silent': 'صامت', 'voice': 'بصوت'};

  /// With «الأذان» chosen, the app plays the adhan itself ([Adhan]) and the prayer alert is silent:
  /// as the alert's sound, Android cut the adhan on any touch, the shade or another app.
  static const _byApp = 'prayer2_byapp';

  /// The «اقترب موعد الصلاة» alert never plays the adhan (it isn't prayer time yet).
  static String _preChannel(NotifySettings s) => s.prayerSound == 'adhan' ? 'prayer2_chime' : _channel(Ch.prayer, s);

  static String _channel(Ch c, NotifySettings s) {
    final sound = switch (c) {
      Ch.prayer => s.prayerSound,
      Ch.nudge => s.reminderSound == 'silent' ? 'default' : s.reminderSound,
      _ => s.reminderSound,
    };
    if (c == Ch.alarm) return 'alarm_${s.alarmSound}';
    if (c != Ch.prayer && sound != 'silent') return _snd(c.name, sound);
    // «prayer2»: the adhan channel plays on the alarm stream, so it is heard even with the ringer on vibrate.
    return '${c == Ch.prayer ? 'prayer2' : c.name}_$sound';
  }

  /// Android 9+ (v1.64): the salawat, the varied adhkar and the reminders come on silent channels
  /// (`KIND_app_SOUND`) and the app plays their sound itself (LateNotificationGate.kt, NotifSound.kt),
  /// at the volume chosen for each, and not during a call, a recording, audio or with headphones in.
  static bool _appPlays = false;

  /// The channel of [kind] with [sound]: a sound in res/raw (salawat_sheikh, dhikr_03), chime or default.
  static String _snd(String kind, String sound) {
    if (_appPlays) return '${kind}_app_$sound';
    return sound == 'chime' || sound == 'default' ? '${kind}_$sound' : '${kind}_voice_$sound';
  }

  /// The salawat's channel: the sheikh's voice only says [spoken] phrasings, the others get the chime.
  static String _salawatCh(NotifySettings s, bool spoken) => switch (s.salawatSound) {
        'silent' => 'salawat_silent',
        'voice' => _snd('salawat', spoken ? 'salawat_sheikh' : 'chime'),
        'default' => _snd('salawat', 'default'),
        _ => _snd('salawat', 'chime'),
      };

  static String _dhikrCh(NotifySettings s, String? voice) => switch (s.dhikrSound) {
        'silent' => 'dhikr_silent',
        'voice' when voice != null => _snd('dhikr', voice),
        _ => _snd('dhikr', 'chime'),
      };

  /// The phrasings of the salawat that take turns: those chosen in the settings (all by default).
  static Future<List<Map>> salawatForms(NotifySettings s) async {
    final all = await Repo.salawatForms();
    final on = s.salawatForms;
    final pick = on == null ? all : all.where((f) => on.contains(f['id'])).toList();
    return pick.isEmpty ? all.take(1).toList() : pick;
  }

  /// No salawat or adhkar for [d] (zero: they come again now). Android's gate holds back the ones
  /// already set (NotifSound.kt), and the next plan leaves the time out.
  static Future<void> pause(Duration d) async {
    final s = await NotifySettings.load();
    s.pauseUntil = d == Duration.zero ? 0 : DateTime.now().add(d).millisecondsSinceEpoch;
    await s.save();
    await _audio(s);
  }

  /// What the native side needs to play the sounds: the volumes and the busy rules (NotifSound.kt).
  static Future<void> _audio(NotifySettings s) async {
    // The app plays the sounds only where its gate is in place (Android 9+, with the component factory).
    // A plan made in the background can't ask the activity: it goes by what it last told.
    final st = await Adhan.status();
    if (st.containsKey('gate')) await Store.set('androidGate', st['gate'] == true);
    _appPlays = await Store.get<bool>('androidGate', false);
    await Store.set('notifyAudio', {
      'salawat': s.salawatVolume,
      'dhikr': s.dhikrVolume,
      'reminders': s.reminderVolume,
      'busy': s.busyMode,
      'headphones': s.quietHeadphones,
      'vibrate': s.vibrate,
      'pauseUntil': s.pauseUntil,
    });
  }

  /// Android fixes a channel's sound once created, so a new sound needs a new channel id.
  static AndroidNotificationChannel _channelSpec(String id) {
    final parts = id.split('_');
    final alarm = parts.first == 'prayer2' || parts.first == 'alarm';
    final kind = parts.first == 'prayer2' ? 'prayer' : parts.first;
    final sound = parts.sublist(1).join('_');
    final app = sound.startsWith('app_'); // the app plays the sound itself
    final base = app ? sound.substring(4) : sound;
    final voice = base.startsWith('voice_') ? base.substring(6) : (app && base != 'chime' && base != 'default' ? base : null);
    final names = {'prayer': 'مواقيت الصلاة', 'nudge': 'هل صلّيت؟ (بعد الأذان)', 'azkar': 'الأذكار', 'reminders': 'تذكيرات إسلامية', 'dhikr': 'أذكار متنوعة', 'salawat': 'صلّي على محمد ﷺ', 'alarm': 'منبه قبل الصلاة'};
    final importance = base == 'silent' ? Importance.low : (kind == 'prayer' || kind == 'alarm' ? Importance.max : (kind == 'reminders' || kind == 'dhikr' || kind == 'salawat' ? Importance.defaultImportance : Importance.high));
    AndroidNotificationSound? snd;
    if (sound == 'phone') snd = const UriAndroidNotificationSound('content://settings/system/alarm_alert');
    if (sound == 'adhan') snd = const RawResourceAndroidNotificationSound('adhan');
    if (sound == 'chime') snd = const RawResourceAndroidNotificationSound('chime');
    if (sound.startsWith('voice')) snd = RawResourceAndroidNotificationSound(sound.replaceFirst('voice_', ''));
    final label = voice == null ? (_soundLabel[base] ?? base) : (kind == 'salawat' ? null : '${_soundLabel['voice']} ${voice.substring(voice.length - 2)}');
    return AndroidNotificationChannel(
      id,
      label == null ? names[kind] ?? kind : '${names[kind] ?? kind} — $label',
      importance: importance,
      playSound: !app && sound != 'silent' && sound != 'byapp',
      sound: snd,
      // The app vibrates with the sounds it plays itself, when so chosen.
      enableVibration: !app && sound != 'silent',
      audioAttributesUsage: alarm ? AudioAttributesUsage.alarm : AudioAttributesUsage.notification,
    );
  }

  static Future<void> _ensureChannels(NotifySettings s, {List<dynamic> voiced = const []}) async {
    final a = _android;
    if (a == null) return;
    await _audio(s);
    // A kind someone turned off in Android's own settings stays off on its new channels.
    final blocked = <String>{};
    if (_appPlays) {
      try {
        for (final c in await a.getNotificationChannels() ?? const <AndroidNotificationChannel>[]) {
          if (c.importance == Importance.none && !c.id.contains('_app_')) blocked.add(c.id.split('_').first);
        }
      } catch (_) {}
      // The channels that played the sound themselves (before v1.64) go: their alerts now come silent.
      for (final old in [
        'salawat_voice_salawat_sheikh', 'dhikr_chime', 'dhikr_voice',
        for (final k in const ['nudge', 'azkar', 'reminders']) ...['${k}_chime', '${k}_default'],
        for (final d in voiced) 'dhikr_voice_${d['sound']}',
      ]) {
        await a.deleteNotificationChannel(channelId: old);
      }
    }
    final ids = {for (final c in Ch.values) _channel(c, s), _preChannel(s), if (s.prayerSound == 'adhan') _byApp};
    await a.deleteNotificationChannel(channelId: 'salawat_voice_salawat'); // v1.4.1's computer voice
    for (final old in const ['prayer_adhan', 'prayer_chime', 'prayer_default', 'prayer_silent']) {
      await a.deleteNotificationChannel(channelId: old); // before v1.5 the adhan used the notification stream
    }
    if (s.salawatEvery > 0) ids.addAll({_salawatCh(s, true), _salawatCh(s, false)});
    if (s.dhikrEvery > 0) {
      ids.add(_dhikrCh(s, null));
      if (s.dhikrSound == 'voice') {
        for (final d in voiced) {
          ids.add(_dhikrCh(s, d['sound'] as String));
        }
      }
    }
    for (final id in ids) {
      final c = _channelSpec(id);
      await a.createNotificationChannel(id.contains('_app_') && blocked.contains(c.id.split('_').first)
          ? AndroidNotificationChannel(c.id, c.name, importance: Importance.none, playSound: false, enableVibration: false)
          : c);
    }
  }

  /// [lastsMinutes]: the alert takes itself down after that long (the varied adhkar make way for the next one
  /// instead of piling up in the shade). Prayer alerts get their own group so Android never folds them —
  /// and their «صلّيت» buttons — into the bundle of adhkar.
  /// How each kind of alert looks: a coloured picture beside the text, the accent colour of the
  /// small icon and buttons, and a short label under the app name.
  static ({String icon, Color color, String label}) _look(String channel) {
    final kind = channel.split('_').first;
    return switch (kind) {
      'prayer2' || 'prayer' => (icon: 'notif_prayer', color: const Color(0xFF4A5D23), label: 'مواقيت الصلاة'),
      'nudge' => (icon: 'notif_prayer', color: const Color(0xFF4A5D23), label: 'هل صلّيت؟'),
      'alarm' => (icon: 'notif_alarm', color: const Color(0xFF2B3A6B), label: 'منبه الصلاة'),
      'azkar' => (icon: 'notif_azkar', color: const Color(0xFF9E4826), label: 'الأذكار'),
      'salawat' => (icon: 'notif_salawat', color: const Color(0xFFB0574E), label: 'الصلاة على النبي ﷺ'),
      'dhikr' => (icon: 'notif_azkar', color: const Color(0xFF9E4826), label: 'ذكر'),
      _ => (icon: 'notif_reminder', color: const Color(0xFF2D6E8E), label: 'تذكير'),
    };
  }

  static AndroidNotificationDetails _details(String channel, {bool sticky = false, bool prayerButtons = false, String? big, int? lastsMinutes, String? title, String? route, bool pause = false}) {
    final spec = _channelSpec(channel);
    var look = _look(channel);
    // Qur'an reminders get the book picture.
    if (route != null && (route.startsWith('/quran') || route.startsWith('/mushaf') || route.startsWith('/khatma'))) look = (icon: 'notif_quran', color: const Color(0xFF24486B), label: 'القرآن الكريم');
    if (route != null && route.startsWith('/salawat')) look = _look('salawat');
    return AndroidNotificationDetails(
      icon: _icon,
      color: look.color,
      largeIcon: DrawableResourceAndroidBitmap(look.icon),
      subText: look.label,
      ticker: title,
      showWhen: true,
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
      styleInformation: big != null ? BigTextStyleInformation(big, contentTitle: title, summaryText: look.label) : null,
      actions: prayerButtons
          ? const [
              AndroidNotificationAction(_actPrayed, '✅ صلّيت', cancelNotification: true),
              AndroidNotificationAction(_actJamaah, '🕌 صلّيت جماعة', cancelNotification: true),
              // Android shows three buttons at most: the azkar took «إغلاق»'s place (swiping still closes it).
              AndroidNotificationAction(_actAzkar, '📿 الأذكار', cancelNotification: true, showsUserInterface: true),
            ]
          : (pause ? const [AndroidNotificationAction(_actPause, '⏸ إيقاف ساعة', cancelNotification: true)] : null),
    );
  }

  static Future<int>? _running, _again;

  static const _salawatTitle = 'صلّي على محمد ﷺ';

  /// The title and text of a salawat alert: a short reminder («صلّي على محمد ﷺ» …) is the title alone.
  static (String, String?) salawatNote(Map f) => f['short'] == true ? (f['text'] as String, null) : (_salawatTitle, f['text'] as String);

  /// Replaces every scheduled reminder with a fresh plan. Returns how many were scheduled.
  /// A call that comes while a plan is being written (a setting changed again, the app came back)
  /// is not dropped any more: one more plan follows with the newest settings. Before v1.35 such a
  /// change was lost until the next plan, often half an hour later, so alarms rang at their old times.
  static Future<int> sync({bool ask = false}) {
    final ios = defaultTargetPlatform == TargetPlatform.iOS;
    if (!ios && defaultTargetPlatform != TargetPlatform.android) return Future.value(0);
    final running = _running;
    if (running == null) {
      final f = ios ? _syncIos(ask: ask) : _syncOnce(ask: ask);
      _running = f;
      f.whenComplete(() {
        if (identical(_running, f)) _running = null;
      });
      return f;
    }
    return _again ??= running.then((_) {
      _again = null;
      return sync(ask: ask);
    });
  }

  /// One notification. A moment that passed while the plan was being written is skipped: Android
  /// refuses it, and that used to abort the whole plan (the salawat and adhkar were never set).
  static Future<bool> _put(int id, DateTime at, AndroidNotificationDetails d, AndroidScheduleMode mode, String? title, String? body, String payload, PlanBatch? batch) async {
    if (!at.isAfter(DateTime.now().add(const Duration(seconds: 1)))) return false;
    try {
      if (batch != null) {
        await batch.add(id, tz.TZDateTime.from(at, tz.local), d, mode, title, body, payload);
        return true;
      }
      await _plugin.zonedSchedule(id: id, scheduledDate: tz.TZDateTime.from(at, tz.local), notificationDetails: NotificationDetails(android: d), androidScheduleMode: mode, title: title, body: body, payload: payload);
      return true;
    } catch (e) {
      debugPrint('notify: skipped $id at $at: $e');
      return false;
    }
  }

  static Future<int> _syncOnce({bool ask = false}) async {
    try {
      await init();
      final s = await NotifySettings.load();
      await Repo.preload();
      final voiced = await Repo.voicedDhikr();
      await _ensureChannels(s, voiced: voiced);
      if ((ask && !await ensurePermission()) || !(await _android?.areNotificationsEnabled() ?? false)) {
        await Adhan.plan(const []); // alerts not allowed: no adhan either (it would play with no «إيقاف»)
        return 0;
      }

      final days = await Prayer.days(_daysAhead);
      // Varied reminders: spoken adhkar interleaved with ayat, hadith and duas.
      final hourly = (await Repo.load('hourly')) as Map;
      final pool = (hourly['HOURLY'] as List).cast<Map>();
      final varied = <Map>[];
      for (var i = 0; i < voiced.length || i < pool.length; i++) {
        if (i < voiced.length) varied.add({...voiced[i] as Map, 'route': '/tasbih'});
        if (i < pool.length) varied.add(pool[i]);
      }
      final exact = await canExact();
      // The app sounds the adhan, the alarms, the alerts before the prayer and the iqama, and the person's
      // own alerts itself ([Adhan]), each with its own sound and volume, to the end. Without exact alarms
      // (Android 12 with the permission taken back) they stay notification sounds, as before.
      final native = exact && await Adhan.available();
      var plan = await _dated(s, days, sounds: native ? await AlertSounds.load() : null);
      if (plan.length > _datedMax) plan = plan.sublist(0, _datedMax);
      // The anniversary reminders come whatever the settings: they have no switch in the app.
      plan = [...plan, ...await anniversaryPlan(days), ...await undatedPlan(days)]..sort((a, b) => a.at.compareTo(b.at));
      final mode = exact ? AndroidScheduleMode.exactAllowWhileIdle : AndroidScheduleMode.inexactAllowWhileIdle;
      // One timeline: the adhan gets a quiet window, every alert its own minute, and salawat/adhkar
      // fill the free minutes for as many hours as the alarm budget allows (re-planned on every open).
      // What the app plays itself keeps its exact minute: it never cuts another sound off.
      final t = spaceOut(plan,
          salawatEvery: s.salawatEvery,
          dhikrEvery: s.dhikrEvery,
          dhikrNight: s.dhikrNight,
          now: DateTime.now(),
          dhikrCount: varied.length,
          dayOffset: dayOfYear(DateTime.now()),
          budget: _budget - plan.length,
          keepKinds: native,
          quiet: s.quietHours ? (s.quietFrom, s.quietTo) : null,
          salawatNight: s.salawatNight,
          hush: [
            if (s.pauseUntil > 0) (DateTime.now(), DateTime.fromMillisecondsSinceEpoch(s.pauseUntil)),
            if (s.prayerQuiet) ...prayerHush(s, days),
          ]);
      plan = t.plan;
      final filler = t.filler;

      final snd = await AlertSounds.load();
      await Muezzins.init();
      final byApp = native && s.prayerSound == 'adhan';
      // First the sounds the app plays itself: they matter most and must not wait for the hundreds of
      // notifications below (writing those takes Android a while).
      final events = <Map<String, dynamic>>[];
      final notes = <Planned>[];
      for (final p in plan) {
        if (native && p.kind != null && p.kind != 'adhan') {
          final e = snd.eventFor(p);
          if (e != null) {
            events.add(e);
            continue;
          }
        }
        if (byApp && p.prayerKey != null && p.channel == Ch.prayer) {
          final e = snd.adhanEvent(p.prayerKey!, p.at, p.title); // null: silent for this prayer
          if (e != null) events.add(e);
        }
        notes.add(p);
      }
      // «تنبيهاتي»: the person's own alerts.
      final custom = CustomAlerts.occurrences(await CustomAlerts.load(), days, DateTime.now());
      if (native) {
        for (final c in custom) {
          events.add(CustomAlerts.event(c.a, c.at, snd));
        }
      }
      await Adhan.plan(native ? events : const []);

      // Only what is planned: a ringing alarm or a prayer alert waiting for «صلّيت» stays in the tray.
      // Written in one go off the main thread ([PlanBatch]); one by one only where that doesn't answer.
      final batch = await PlanBatch.begin();
      if (batch == null) await _plugin.cancelAllPendingNotifications();
      var other = 2000000, count = 0;
      for (final p in notes) {
        if (p.channel == Ch.alarm) {
          if (await _put(p.id ?? other++, p.at, _alarmDetails(_channel(Ch.alarm, s), (p.until ?? p.at).difference(p.at)), exact ? AndroidScheduleMode.alarmClock : mode, p.title, p.body,
              'alarm|${p.prayerDay}|${p.prayerKey}|${(p.until ?? p.at).millisecondsSinceEpoch}', batch)) {
            count++;
          }
          continue;
        }
        final isPrayer = p.prayerKey != null;
        // The adhan itself is an alarm clock: exact to the minute and never held back by battery saving.
        final adhan = isPrayer && p.channel == Ch.prayer;
        final ch = adhan && byApp ? _byApp : (p.channel == Ch.prayer && !adhan ? _preChannel(s) : _channel(p.channel, s));
        if (await _put(p.id ?? other++, p.at, _details(ch, sticky: p.sticky, prayerButtons: isPrayer, big: p.body, title: p.title, route: p.route), adhan && exact ? AndroidScheduleMode.alarmClock : mode, p.title, p.body,
            isPrayer ? 'prayer|${p.prayerDay}|${p.prayerKey}' : 'route|${p.route ?? '/'}', batch)) {
          count++;
        }
      }
      if (!native) {
        for (final (i, c) in custom.take(40).indexed) {
          // As notifications they share Android's ~500 alarms with the rest.
          if (await _put(4500000 + i, c.at, _details(_channel(Ch.reminders, s), big: c.a.note, title: c.a.title, route: c.a.route), mode, c.a.title, c.a.note.isEmpty ? c.a.whenText : c.a.note,
              'route|${c.a.route.isEmpty ? '/' : c.a.route}', batch)) {
            count++;
          }
        }
      }
      // Salawat (the chosen phrasings in turn, the sheikh's voice with the one he says) and the varied
      // adhkar, each on its own free minute. Each one leaves the tray by itself before the next, so they don't pile up.
      final forms = await salawatForms(s);
      var turn = dayOfYear(DateTime.now()) * 31;
      for (var i = 0; i < filler.length; i++) {
        final sl = filler[i];
        if (sl.salawat) {
          final f = forms[turn++ % forms.length];
          final (title, text) = salawatNote(f);
          if (await _put(salawatIdBase + i, sl.at, _details(_salawatCh(s, f['voice'] != null), big: text, lastsMinutes: s.salawatEvery, title: title, route: '/salawat', pause: true), mode, title, text, 'route|/salawat', batch)) count++;
          continue;
        }
        final d = varied[sl.index];
        final ch = _dhikrCh(s, d['sound'] as String?);
        if (await _put(dhikrIdBase + i, sl.at, _details(ch, big: d['text'], lastsMinutes: s.dhikrEvery, title: d['title'], pause: true), mode, d['title'], d['text'], 'route|${d['route'] ?? '/tasbih'}', batch)) count++;
      }
      if (batch != null) count = await batch.commit();
      await Store.set('notifySyncedAt', DateTime.now().toIso8601String());
      return count + events.length;
    } catch (e) {
      debugPrint('notify sync failed: $e');
      return 0;
    }
  }

  /// From each adhan until 10 minutes after its iqama: no salawat or adhkar while one prays.
  static List<(DateTime, DateTime)> prayerHush(NotifySettings s, List<PrayerDay> days) => [
        for (final d in days)
          for (final k in const ['Fajr', 'Dhuhr', 'Asr', 'Maghrib', 'Isha'])
            if (d.t[k] case final at?) (at, at.add(Duration(minutes: s.iqamaMinutes(k) + 10))),
      ];

  /// The death anniversaries in [days] ([Anniversaries]): on such a day, one reminder [annivAfter]
  /// after Dhuhr (v1.61: the user wanted it once, not with every prayer) to pray for the names of that
  /// day (published names for everyone, and this phone's own). Tapping it opens «أحبابنا».
  static Future<List<Planned>> anniversaryPlan(List<PrayerDay> days) async {
    if (days.isEmpty) return const [];
    final list = await Anniversaries.upcoming(days.first.date, days.length);
    final out = <Planned>[];
    for (final d in days) {
      final ofDay = list.where((a) => a.on.year == d.date.year && a.on.month == d.date.month && a.on.day == d.date.day).toList();
      if (ofDay.isEmpty) continue;
      final at = d.t[annivPrayer];
      if (at == null) continue;
      final (title, body) = anniversaryNote(ofDay);
      out.add(Planned(at.add(annivAfter), title, body, Ch.nudge, route: '/deceased', id: annivIdBase + daysBetween(DateTime(2025), d.date) % 50000));
    }
    return out;
  }

  /// While some of this phone's own names have no death date ([UndatedNames]): one reminder a day, [undatedAfter]
  /// after Asr, that opens «أحبابنا». The plan is written again on every open, so it stops once the dates are in.
  static Future<List<Planned>> undatedPlan(List<PrayerDay> days) async {
    final names = await UndatedNames.all();
    if (names.isEmpty || days.isEmpty) return const [];
    final (title, body) = undatedNote(names);
    return [
      for (final d in days)
        if (d.t[undatedPrayer] case final at?)
          Planned(at.add(undatedAfter), title, body, Ch.nudge, route: '/deceased', id: undatedIdBase + daysBetween(DateTime(2025), d.date) % 50000),
    ];
  }

  /// The dated plan for [days]: the prayers and the alerts around them, the adhkar and the reminders.
  static Future<List<Planned>> _dated(NotifySettings s, List<PrayerDay> days, {AlertSounds? sounds, bool alarmsRing = true}) async {
    final act = await Tracker.activity();
    final chList = await Repo.challenges();
    final chStore = await Challenges.store();
    final tracker = await Tracker.all();
    final active = chList.where((c) => chStore[c['id']] != null).toList();
    final pending = active.where((c) {
      final p = Challenges.progress(c, chStore[c['id']], tracker);
      return !p.finished && p.todayCounts && !p.todayDone;
    }).map((c) => c['title'] as String).toList();
    return buildSchedule(s, days, DateTime.now(), Ctx(prayedToday: await Tracker.prayedOn(dateKey()), streak: s.streak ? act.$1 : 0, activeToday: act.$2, challengesActive: active.length, challengesPendingToday: pending),
        reminders: await Repo.reminders(), nasiha: await Repo.nasiha(), sounds: sounds, alarmsRing: alarmsRing);
  }

  /// iPhone keeps at most 64 waiting notifications and plays at most 30 seconds of a notification's sound.
  /// So [_iosAdhan] adhans (a week) come first, the rest of the plan fills what is left in time order, and
  /// «صلّي على محمد ﷺ» is one notification that repeats. Alarms, the varied adhkar and «تنبيهاتي الخاصة»
  /// are Android only (`androidAlerts`). The plan is written again on every open, as on Android.
  static const _iosMax = 60, _iosAdhan = 35, _iosDays = 8, _iosAnniv = 8, _iosUndated = 3;

  static Future<int> _syncIos({bool ask = false}) async {
    try {
      await init();
      final i = _ios;
      if (i == null) return 0;
      final s = await NotifySettings.load();
      await Repo.preload();
      final allowed = ask ? (await i.requestPermissions(alert: true, sound: true) ?? false) : ((await i.checkPermissions())?.isEnabled ?? false);
      // The repeating salawat is kept when nothing about it changed: written again, its clock would
      // start over on every open and an hourly reminder might never come.
      final sal = s.salawatEvery > 0 && allowed ? s.salawatEvery : 0;
      // One phrasing a day (the chosen ones in turn), with its sound and volume.
      final forms = await salawatForms(s);
      final form = forms[dayOfYear(DateTime.now()) % forms.length];
      await Muezzins.init();
      final salSound = await _iosSalawatSound(s, form['voice'] != null);
      final salKey = '$sal|$salSound|${form['id']}';
      final keepSal = sal > 0 && await Store.get<String>('iosSalawatKey', '') == salKey;
      for (final r in await _plugin.pendingNotificationRequests()) {
        if (!(keepSal && r.id == salawatIdBase)) await _plugin.cancel(id: r.id);
      }
      if (!allowed) return 0;

      final a = await AlertSounds.load();
      final chime = await _iosLevel('chime', s.reminderVolume);
      final now = DateTime.now();
      final days = await Prayer.days(_iosDays);
      bool ahead(Planned p) => p.at.isAfter(now.add(const Duration(seconds: 5)));
      // The death anniversaries first (the next three days of them at most), then the adhans, then the rest.
      final anniv = [
        ...(await anniversaryPlan(days)).where(ahead).take(_iosAnniv),
        ...(await undatedPlan(days)).where(ahead).take(_iosUndated),
      ];
      final plan = [...(await _dated(s, days, alarmsRing: false)).where((p) => p.channel != Ch.alarm && ahead(p)), ...anniv]..sort((a, b) => a.at.compareTo(b.at));
      bool isAdhan(Planned p) => p.prayerKey != null && p.channel == Ch.prayer;
      final free = _iosMax - (sal > 0 ? 1 : 0) - anniv.length;
      final adhans = plan.where(isAdhan).take(free < _iosAdhan ? free : _iosAdhan).toSet();
      final room = free - adhans.length;
      final keep = {...anniv, ...adhans, ...plan.where((p) => !adhans.contains(p) && !anniv.contains(p)).take(room < 0 ? 0 : room)};
      var other = 2000000, count = 0;
      for (final p in plan) {
        if (!keep.contains(p)) continue;
        final adhan = isAdhan(p);
        try {
          await _plugin.zonedSchedule(
            id: p.id ?? other++,
            scheduledDate: tz.TZDateTime.from(p.at, tz.local),
            notificationDetails: NotificationDetails(iOS: _darwin(_iosReminder(p) && _iosSound(p, s, a) == 'chime' ? chime : _iosSound(p, s, a), thread: p.prayerKey != null ? 'prayer' : 'reminders')),
            androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
            title: p.title,
            body: adhan && a.adhanDua ? '${p.body}\nبعد الأذان: ${AlertSounds.dua}' : p.body,
            // The adhan's own minute rides along, so tapping it soon after plays the rest ([_continueAdhan]).
            payload: p.prayerKey != null ? 'prayer|${p.prayerDay}|${p.prayerKey}${adhan ? '|${p.at.millisecondsSinceEpoch}' : ''}' : 'route|${p.route ?? '/'}',
          );
          count++;
        } catch (e) {
          debugPrint('notify: skipped ${p.id} at ${p.at}: $e');
        }
      }
      if (sal > 0 && !keepSal) {
        await _plugin.periodicallyShowWithDuration(
          id: salawatIdBase,
          repeatDurationInterval: Duration(minutes: sal),
          notificationDetails: NotificationDetails(iOS: _darwin(salSound, thread: 'salawat')),
          title: salawatNote(form).$1,
          body: salawatNote(form).$2,
          payload: 'route|/salawat',
        );
      }
      await Store.set('iosSalawatKey', salKey);
      await Store.set('notifySyncedAt', DateTime.now().toIso8601String());
      return count + (sal > 0 ? 1 : 0);
    } catch (e) {
      debugPrint('notify ios sync failed: $e');
      return 0;
    }
  }

  /// The sound a planned alert has on iPhone: the prayer's muezzin for the adhan, the sounds chosen in
  /// «الأذان والمؤذن» before the adhan and the iqama, and otherwise the same as its Android channel.
  static String _iosSound(Planned p, NotifySettings s, AlertSounds a) => switch (p.channel) {
        Ch.prayer when p.prayerKey != null => _iosAdhanSound(p.prayerKey!, s, a),
        _ when p.kind == 'pre' => _iosTone(a.preSound),
        _ when p.kind == 'iqama' => _iosTone(a.iqamaSound),
        Ch.prayer => s.prayerSound == 'adhan' ? 'chime' : s.prayerSound,
        Ch.nudge => s.reminderSound == 'silent' ? 'default' : s.reminderSound,
        _ => s.reminderSound,
      };

  /// A reminder (not about a prayer): its chime has the reminders' volume.
  static bool _iosReminder(Planned p) => p.channel != Ch.prayer && p.channel != Ch.alarm && p.kind == null;

  /// The salawat's sound on iPhone, at its volume: the sheikh says [spoken] phrasings, the others chime.
  static Future<String> _iosSalawatSound(NotifySettings s, bool spoken) async => switch (s.salawatSound) {
        'silent' => 'silent',
        'default' => 'default',
        'voice' when spoken => await _iosLevel('salawat', s.salawatVolume),
        _ => await _iosLevel('chime', s.salawatVolume),
      };

  /// iPhone plays a notification's sound as the file is: a lower volume is a quieter copy of [name]
  /// (salawat | chime), made once in Library/Sounds. Below 5 % it is silent.
  static Future<String> _iosLevel(String name, int volume) async {
    if (volume >= 100) return name;
    if (volume < 5) return 'silent';
    final dir = Muezzins.soundsDir;
    if (dir == null) return name;
    final file = '${name}_v$volume.caf';
    if (File('$dir/$file').existsSync() || await Adhan.makeLevel(name, '$dir/$file', volume / 100)) return file;
    return name;
  }

  /// The adhan of [prayer] on iPhone: the first half-minute of its muezzin (made when he was downloaded).
  static String _iosAdhanSound(String prayer, NotifySettings s, AlertSounds a) {
    if (s.prayerSound != 'adhan') return s.prayerSound;
    if (a.modeFor(prayer) == 'silent') return 'silent';
    return Muezzins.alertSound(a.muezzinFor(prayer));
  }

  /// The sounds iPhone can give the alerts before the adhan and the iqama ([AlertSounds.preSound] …).
  static const iosTones = [('raw:chime', '🔔 نغمة هادئة'), ('tone:notification', '📱 صوت الهاتف'), ('none', '🔕 صامت')];

  static String _iosTone(String ref) => switch (ref) {
        'none' => 'silent',
        'tone:notification' || 'tone:ringtone' || 'tone:alarm' => 'default',
        _ when ref.startsWith('file:') && _hasSound(AlertSounds.recitationCaf(ref)) => AlertSounds.recitationCaf(ref),
        _ => 'chime',
      };

  static bool _hasSound(String file) => Muezzins.soundsDir != null && File('${Muezzins.soundsDir}/$file').existsSync();

  /// iPhone: makes the recitation [ref] an alert sound (its first half-minute, all iPhone plays).
  static Future<bool> makeRecitation(String ref) async {
    await Muezzins.init();
    final dir = Muezzins.soundsDir, caf = AlertSounds.recitationCaf(ref);
    if (dir == null) return false;
    return _hasSound(caf) || await Adhan.makeSound(ref.substring(5), '$dir/$caf');
  }

  /// adhan | chime | salawat play a file bundled in the app (`ios/Runner/*.caf`, 30 s at most), and
  /// NAME.caf one in Library/Sounds (a muezzin's, [Muezzins.alertSound]); silent plays nothing; anything
  /// else is the phone's own notification sound.
  static DarwinNotificationDetails _darwin(String sound, {String? thread}) => DarwinNotificationDetails(
        categoryIdentifier: thread == 'prayer' ? _iosPrayerCategory : null,
        presentAlert: true,
        presentBanner: true,
        presentList: true,
        presentSound: sound != 'silent',
        sound: sound.endsWith('.caf') ? sound : switch (sound) { 'adhan' => 'adhan.caf', 'chime' => 'chime.caf', 'salawat' => 'salawat.caf', _ => null },
        threadIdentifier: thread,
      );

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
    // Five seconds from when it is scheduled, not from now: sounds and texts load first.
    tz.TZDateTime when() => tz.TZDateTime.now(tz.local).add(const Duration(seconds: 5));
    if (_ios != null) {
      final a = await AlertSounds.load();
      await Muezzins.init();
      final at = when().millisecondsSinceEpoch;
      final dhuhr = _iosAdhanSound('Dhuhr', s, a), fajr = _iosAdhanSound('Fajr', s, a);
      String more(String sound) => sound.endsWith('.caf') ? ' — اضغط عليه ليكمل الأذان' : '';
      final forms = await salawatForms(s);
      final form = forms[DateTime.now().millisecond % forms.length];
      final salSound = await _iosSalawatSound(s, form['voice'] != null);
      final remind = await _iosLevel('chime', s.reminderVolume);
      final (title, body, sound, payload) = switch (kind) {
        'salawat' => (salawatNote(form).$1, salawatNote(form).$2 ?? '', salSound, 'route|/salawat'),
        'prayer' || 'adhan' => ('🕌 تجربة: حان موعد الصلاة', 'هكذا سيصلك تنبيه الصلاة${more(dhuhr)}', dhuhr, 'prayer|${dateKey()}|Dhuhr|$at'),
        'fajr' => ('🕌 تجربة: أذان الفجر', 'هكذا سيصلك أذان الفجر${more(fajr)}', fajr, 'prayer|${dateKey()}|Fajr|$at'),
        'pre' => ('⏳ تجربة: اقترب موعد الصلاة', 'هكذا يصلك التنبيه قبل الأذان', _iosTone(a.preSound), 'route|/adhan'),
        'iqama' => ('🕌 تجربة: اقتربت الإقامة', 'هكذا يصلك التنبيه قبل الإقامة', _iosTone(a.iqamaSound), 'route|/adhan'),
        _ => ('🔔 تجربة التنبيهات', 'سبحان الله وبحمده، سبحان الله العظيم', s.reminderSound == 'chime' ? remind : s.reminderSound, 'route|/settings'),
      };
      await _plugin.zonedSchedule(id: 4000000, scheduledDate: when(), notificationDetails: NotificationDetails(iOS: _darwin(sound)), androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle, title: title, body: body, payload: payload);
      return true;
    }
    final mode = await canExact() ? AndroidScheduleMode.exactAllowWhileIdle : AndroidScheduleMode.inexactAllowWhileIdle;
    if (kind == 'salawat') {
      await _ensureChannels(s, voiced: await Repo.voicedDhikr());
      final forms = await salawatForms(s);
      // The sheikh's phrasing first when his voice is chosen, so «جرّب» lets him be heard.
      final spoken = forms.where((f) => f['voice'] != null).toList();
      final f = s.salawatSound == 'voice' && spoken.isNotEmpty ? spoken.first : forms[DateTime.now().millisecond % forms.length];
      final (title, text) = salawatNote(f);
      await _plugin.zonedSchedule(id: 4000002, scheduledDate: when(), notificationDetails: NotificationDetails(android: _details(_salawatCh(s, f['voice'] != null), big: text, title: title, pause: true)), androidScheduleMode: mode, title: title, body: text, payload: 'route|/salawat');
      return true;
    }
    if (kind == 'dhikr') {
      final voiced = await Repo.voicedDhikr();
      await _ensureChannels(s, voiced: voiced);
      final d = voiced[DateTime.now().millisecond % voiced.length];
      final ch = _dhikrCh(s, d['sound'] as String?);
      await _plugin.zonedSchedule(id: 4000001, scheduledDate: when(), notificationDetails: NotificationDetails(android: _details(ch)), androidScheduleMode: mode, title: d['title'], body: d['text'], payload: 'route|/tasbih');
      return true;
    }
    if (kind == 'alarm' && await testSound('alarm')) return true;
    if (kind == 'alarm') {
      await _ensureChannels(s);
      final until = DateTime.now().add(const Duration(minutes: 3));
      await _plugin.zonedSchedule(
        id: alarmId(dateKey(), 'Fajr'),
        scheduledDate: when(),
        notificationDetails: NotificationDetails(android: _alarmDetails(_channel(Ch.alarm, s), const Duration(minutes: 2))),
        androidScheduleMode: await canExact() ? AndroidScheduleMode.alarmClock : mode,
        title: '⏰ تجربة: منبه الفجر',
        body: 'هكذا يرن المنبه قبل الصلاة — يظل يرن حتى تضغط «إيقاف»',
        payload: 'alarm|${dateKey()}|Fajr|${until.millisecondsSinceEpoch}',
      );
      return true;
    }
    final prayer = kind == 'prayer';
    if (prayer) await _ensureChannels(s);
    // The same way as the real adhan: played by the app, to the end, whatever the user does.
    final byApp = prayer && s.prayerSound == 'adhan' && await testSound('adhan', at: when());
    await _plugin.zonedSchedule(
      id: 4000000,
      scheduledDate: when(),
      notificationDetails: NotificationDetails(android: _details(byApp ? _byApp : _channel(prayer ? Ch.prayer : Ch.reminders, s), sticky: prayer && s.prayerSticky, prayerButtons: prayer)),
      androidScheduleMode: prayer && await canExact() ? AndroidScheduleMode.alarmClock : mode,
      title: prayer ? '🕌 تجربة: حان موعد الصلاة' : '🔔 تجربة التنبيهات',
      body: prayer ? 'هكذا سيصلك تنبيه الصلاة — جرّب زر «صلّيت»' : 'سبحان الله وبحمده، سبحان الله العظيم',
      payload: prayer ? 'prayer|${dateKey()}|Sample' : 'route|/settings',
    );
    return true;
  }

  /// «جرّب»: a kind's sound (adhan | fajr | alarm | pre | iqama), or [event], a few seconds from now,
  /// played the way the real one will be. False where the app can't play it itself.
  static Future<bool> testSound(String kind, {Map<String, dynamic>? event, DateTime? at}) async {
    await init();
    if (!await ensurePermission() || !await canExact() || !await Adhan.available()) return false;
    await Muezzins.init();
    final when = at ?? DateTime.now().add(const Duration(seconds: 3));
    final e = event ?? (await AlertSounds.load()).sample(kind, when);
    if (e == null) return false;
    return Adhan.test(when, e);
  }
}
