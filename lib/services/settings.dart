import 'store.dart';

/// Every reminder switch, with the same defaults as the React Native app.
class NotifySettings {
  bool prayers = true;
  bool prayerSticky = true; // the adhan alert stays until «صلّيت» / «إغلاق»
  int prayerNag = 15; // minutes after the adhan to ask «هل صلّيت؟» (twice); 0 = off
  int preReminder = 0;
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
  int salawatEvery = 2; // «صلِّ على سيدنا محمد ﷺ» every N minutes; 0 = off
  bool challenges = true;
  bool streak = true;
  bool seasons = true;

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
      ..seasons = v('seasons', s.seasons);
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
    return s;
  }
  Future<void> save() => Store.set('notify', toJson());
}
