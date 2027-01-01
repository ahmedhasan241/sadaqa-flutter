import 'store.dart';

/// Every reminder switch, with the same defaults as the React Native app.
class NotifySettings {
  bool prayers = true;
  bool prayerSticky = true; // the adhan alert stays until «صلّيت» / «إغلاق»
  int prayerNag = 15; // minutes after the adhan to ask «هل صلّيت؟» (twice); 0 = off
  int preReminder = 15; // «اقترب موعد الصلاة», minutes before the adhan; 0 = off (the default until v1.66.1)
  String prayerSound = 'adhan'; // adhan | chime | default | silent
  String reminderSound = 'chime'; // chime | default | silent
  bool morningAzkar = true;
  bool eveningAzkar = true;
  bool sleepAzkar = true;
  String sleepTime = '22:30';
  bool qiyam = false;
  bool friday = true;
  bool fasting = true;
  bool wird = true;
  String wirdTime = '20:00';
  bool deceased = true;
  int remindersPerDay = 3;
  bool nasiha = true;
  String nasihaTime = '08:30';
  int dhikrEvery = 15; // varied reminders (spoken adhkar, ayat, hadith, duas) every N minutes; 0 = off
  String dhikrSound = 'voice'; // voice | chime | silent
  bool dhikrNight = true;
  int salawatEvery = 15; // «صلِّ على سيدنا محمد ﷺ» every N minutes; 0 = off
  bool challenges = true;
  bool streak = true;
  bool seasons = true;
  // Alarms before each prayer: ring (looping) until the person stops them, on by default.
  bool alarms = true;
  List<String> alarmFor = const ['Fajr', 'Dhuhr', 'Asr', 'Maghrib', 'Isha'];
  int alarmFajrBefore = 30; // minutes before the Fajr adhan
  int alarmBefore = 15; // minutes before the other adhans
  bool qiyamAlarm = false; // an alarm at the start of the last third of the night
  String alarmSound = 'phone'; // phone (the phone's alarm tone) | chime
  // v1.28: «ورد البقرة» after each prayer, the iqama (minutes after the adhan; the home card counts
  // down to it, iqamaAlert also notifies a little before), and the start of Duha.
  bool baqara = false;
  int iqama = 15;
  bool iqamaAlert = false;
  bool duha = false;
  // v1.35: the iqama per prayer (minutes after the adhan; a missing prayer uses [iqama]), since
  // mosques wait longer at Fajr and less at Maghrib; and quiet hours, when the reminders, salawat and
  // adhkar hold back (never the adhan, the alarms or the person's own alerts).
  Map<String, int> iqamaBy = const {};
  bool quietHours = false;
  String quietFrom = '23:00';
  String quietTo = '06:00';
  // v1.64: full control of the sound of the salawat, the varied adhkar and the reminders.
  String salawatSound = 'voice'; // voice | chime | default | silent (was tied to [dhikrSound])
  List<String>? salawatForms; // the phrasings that take turns (salawat_forms.json); null = all of them
  int salawatVolume = 100, dhikrVolume = 100, reminderVolume = 100; // % of the phone's notification volume (Android: the app plays them)
  String busyMode = 'silent'; // during a call, a recording or audio playing: silent (shown without sound) | skip (not shown) | off
  bool quietHeadphones = true; // no sound while headphones are in (the shade still shows it)
  bool vibrate = true; // the salawat, adhkar and reminders vibrate (Android: the app does it, with their sound)
  bool salawatNight = true; // the salawat also from 11 pm to 6 am
  bool prayerQuiet = false; // no salawat or adhkar from the adhan until 10 minutes after the iqama
  int pauseUntil = 0; // ms since epoch: the salawat and adhkar are paused until then («⏸ إيقاف ساعة»)

  Map<String, dynamic> toJson() => {
    'prayers': prayers,
    'prayerSticky': prayerSticky,
    'prayerNag': prayerNag,
    'preReminder': preReminder,
    'prayerSound': prayerSound,
    'reminderSound': reminderSound,
    'morningAzkar': morningAzkar,
    'eveningAzkar': eveningAzkar,
    'sleepAzkar': sleepAzkar,
    'sleepTime': sleepTime,
    'qiyam': qiyam,
    'friday': friday,
    'fasting': fasting,
    'wird': wird,
    'wirdTime': wirdTime,
    'deceased': deceased,
    'remindersPerDay': remindersPerDay,
    'nasiha': nasiha,
    'nasihaTime': nasihaTime,
    'dhikrEvery': dhikrEvery,
    'dhikrSound': dhikrSound,
    'dhikrNight': dhikrNight,
    'salawatEvery': salawatEvery,
    'challenges': challenges,
    'streak': streak,
    'seasons': seasons,
    'alarms': alarms,
    'alarmFor': alarmFor,
    'alarmFajrBefore': alarmFajrBefore,
    'alarmBefore': alarmBefore,
    'alarmSound': alarmSound,
    'qiyamAlarm': qiyamAlarm,
    'baqara': baqara,
    'iqama': iqama,
    'iqamaAlert': iqamaAlert,
    'duha': duha,
    'iqamaBy': iqamaBy,
    'quietHours': quietHours,
    'quietFrom': quietFrom,
    'quietTo': quietTo,
    'salawatSound': salawatSound,
    if (salawatForms != null) 'salawatForms': salawatForms,
    'salawatVolume': salawatVolume,
    'dhikrVolume': dhikrVolume,
    'reminderVolume': reminderVolume,
    'busyMode': busyMode,
    'quietHeadphones': quietHeadphones,
    'vibrate': vibrate,
    'salawatNight': salawatNight,
    'prayerQuiet': prayerQuiet,
    'pauseUntil': pauseUntil,
  };

  static NotifySettings fromJson(Map<String, dynamic> j) {
    final s = NotifySettings();
    T v<T>(String k, T d) => j[k] is T ? j[k] as T : d;
    s
      ..prayers = v('prayers', s.prayers)
      ..prayerSticky = v('prayerSticky', s.prayerSticky)
      ..prayerNag = v('prayerNag', s.prayerNag)
      ..preReminder = v('preReminder', s.preReminder)
      ..prayerSound = v('prayerSound', s.prayerSound)
      ..reminderSound = v('reminderSound', s.reminderSound)
      ..morningAzkar = v('morningAzkar', s.morningAzkar)
      ..eveningAzkar = v('eveningAzkar', s.eveningAzkar)
      ..sleepAzkar = v('sleepAzkar', s.sleepAzkar)
      ..sleepTime = v('sleepTime', s.sleepTime)
      ..qiyam = v('qiyam', s.qiyam)
      ..friday = v('friday', s.friday)
      ..fasting = v('fasting', s.fasting)
      ..wird = v('wird', s.wird)
      ..wirdTime = v('wirdTime', s.wirdTime)
      ..deceased = v('deceased', s.deceased)
      ..remindersPerDay = v('remindersPerDay', s.remindersPerDay)
      ..nasiha = v('nasiha', s.nasiha)
      ..nasihaTime = v('nasihaTime', s.nasihaTime)
      ..dhikrEvery = v('dhikrEvery', s.dhikrEvery)
      ..dhikrSound = v('dhikrSound', s.dhikrSound)
      ..dhikrNight = v('dhikrNight', s.dhikrNight)
      ..salawatEvery = v('salawatEvery', s.salawatEvery)
      ..challenges = v('challenges', s.challenges)
      ..streak = v('streak', s.streak)
      ..seasons = v('seasons', s.seasons)
      ..alarms = v('alarms', s.alarms)
      ..alarmFor = j['alarmFor'] is List ? [for (final x in j['alarmFor'] as List) x.toString()] : s.alarmFor
      ..alarmFajrBefore = v('alarmFajrBefore', s.alarmFajrBefore)
      ..alarmBefore = v('alarmBefore', s.alarmBefore)
      ..alarmSound = v('alarmSound', s.alarmSound)
      ..qiyamAlarm = v('qiyamAlarm', s.qiyamAlarm)
      ..baqara = v('baqara', s.baqara)
      ..iqama = v('iqama', s.iqama)
      ..iqamaAlert = v('iqamaAlert', s.iqamaAlert)
      ..duha = v('duha', s.duha)
      ..iqamaBy = j['iqamaBy'] is Map ? {for (final e in (j['iqamaBy'] as Map).entries) '${e.key}': (e.value as num).toInt()} : s.iqamaBy
      ..quietHours = v('quietHours', s.quietHours)
      ..quietFrom = v('quietFrom', s.quietFrom)
      ..quietTo = v('quietTo', s.quietTo)
      // Before v1.64 the salawat had the sound of the varied adhkar.
      ..salawatSound = v('salawatSound', s.dhikrSound == 'silent' ? 'silent' : (s.dhikrSound == 'chime' ? 'chime' : 'voice'))
      ..salawatForms = j['salawatForms'] is List ? [for (final x in j['salawatForms'] as List) x.toString()] : null
      ..salawatVolume = v('salawatVolume', s.salawatVolume)
      ..dhikrVolume = v('dhikrVolume', s.dhikrVolume)
      ..reminderVolume = v('reminderVolume', s.reminderVolume)
      ..busyMode = v('busyMode', s.busyMode)
      ..quietHeadphones = v('quietHeadphones', s.quietHeadphones)
      ..vibrate = v('vibrate', s.vibrate)
      ..salawatNight = v('salawatNight', s.salawatNight)
      ..prayerQuiet = v('prayerQuiet', s.prayerQuiet)
      ..pauseUntil = v('pauseUntil', s.pauseUntil);
    return s;
  }

  static Future<NotifySettings> load() async {
    final s = fromJson(Map<String, dynamic>.from(await Store.get<Map>('notify', {})));
    // v1.3: salawat every 5 minutes and varied reminders hourly, also for people who installed before.
    if (!await Store.get<bool>('notifyV13', false)) {
      s.salawatEvery = 5;
      s.dhikrEvery = 60;
      await s.save();
      await Store.set('notifyV13', true);
    }
    // v1.4: salawat every 2 minutes.
    if (!await Store.get<bool>('notifyV14', false)) {
      s.salawatEvery = 2;
      await s.save();
      await Store.set('notifyV14', true);
    }
    // v1.5: varied adhkar every 15 minutes instead of hourly (kept if someone chose more often or turned them off).
    if (!await Store.get<bool>('notifyV15', false)) {
      if (s.dhikrEvery > 15) s.dhikrEvery = 15;
      await s.save();
      await Store.set('notifyV15', true);
    }
    // v1.63: salawat every 15 minutes for everyone who had it more often (people found every 2 minutes
    // too much); kept off for those who turned it off, and kept for those who chose less often.
    if (!await Store.get<bool>('notifyV163', false)) {
      if (s.salawatEvery > 0 && s.salawatEvery < 15) s.salawatEvery = 15;
      await s.save();
      await Store.set('notifyV163', true);
    }
    // v1.66.1: the alert before the adhan is on, 15 minutes ahead, also for people who installed before
    // (it was off by default); not for those who turned the alarms off or moved them, who chose their own.
    if (!await Store.get<bool>('notifyV1661', false)) {
      if (s.preReminder == 0 && s.alarms && s.alarmBefore == 15) s.preReminder = 15;
      await s.save();
      await Store.set('notifyV1661', true);
    }
    return s;
  }

  /// Minutes the alarm for [prayer] rings ahead of its adhan (0 = no alarm).
  int alarmMinutes(String prayer) => !alarms || !alarmFor.contains(prayer) ? 0 : (prayer == 'Fajr' ? alarmFajrBefore : alarmBefore);

  /// Minutes from [prayer]'s adhan to its iqama.
  int iqamaMinutes(String prayer) => iqamaBy[prayer] ?? iqama;

  /// The minute of the day [hhmm] stands for.
  static int minuteOfDay(String hhmm) {
    final p = hhmm.split(':');
    return (int.tryParse(p[0]) ?? 0) * 60 + (int.tryParse(p.length > 1 ? p[1] : '0') ?? 0);
  }

  Future<void> save() => Store.set('notify', toJson());
}
