import 'muezzins.dart';
import '../util/ar.dart';
import 'schedule.dart';
import 'settings.dart';
import 'store.dart';

/// How each kind of sounding alert sounds: the muezzin (for all prayers, for Fajr, or for one prayer),
/// how much of the adhan, the volume of each kind apart from the phone's, a gentle rise, repeating until
/// stopped, vibration, turning the phone over to stop it. Played by the app itself ([Adhan]).
///
/// A sound is a reference the player understands: `raw:NAME` (in the app), `muezzin:ID`, `tone:alarm`,
/// `tone:ringtone`, `tone:notification` (the phone's own), `uri:CONTENT_URI` (a tone picked from the phone),
/// `file:PATH` (an audio file copied into the app) or `none` (vibration only).
class AlertSounds {
  // The adhan.
  String muezzin = Muezzins.bundledId;
  String fajrMuezzin = ''; // '' = the same muezzin
  Map<String, String> prayerMuezzin = {}; // a muezzin for one prayer ('' = as above)
  Map<String, String> adhanMode = {}; // full | short | silent (default full)
  int adhanVolume = -1; // -1 = the phone's alarm volume, else 1..100 %
  int adhanFade = 0; // seconds to rise from low to full
  bool adhanRepeat = false; // repeat until «إيقاف» (off by default since v1.63: it plays once)
  bool adhanVibrate = false;
  bool flipToStop = true; // turning the phone face down stops what rings
  bool adhanDua = true; // the dua after the adhan in its notification

  // «اقترب موعد الصلاة» (minutes before the adhan).
  String preSound = 'raw:chime';
  int preVolume = -1;
  bool preVibrate = true;
  bool preRepeat = false;

  // The alarm before the prayer.
  String alarmTone = 'tone:alarm';
  int alarmVolume = -1;
  int alarmFade = 0;
  bool alarmVibrate = true;
  int snooze = 5; // minutes; 0 = no «غفوة»
  String fajrMission = 'none'; // none | tasbih | dua: the Fajr alarm stops only after this, in the app

  // A little before the iqama.
  String iqamaSound = 'raw:chime';
  int iqamaVolume = -1;
  bool iqamaVibrate = true;

  /// Names of the tones and files the person picked (by reference).
  Map<String, String> names = {};

  String muezzinFor(String prayer) {
    final own = prayerMuezzin[prayer] ?? '';
    if (own.isNotEmpty) return own;
    if (prayer == 'Fajr' && fajrMuezzin.isNotEmpty) return fajrMuezzin;
    return muezzin;
  }

  /// The alert before the adhan has a sound of the person's own (a recitation, an adhan, a tone), not a
  /// short chime: it can take the alarm's place.
  bool get preIsOwn => !const {'raw:chime', 'tone:notification', 'none'}.contains(preSound);

  /// [prayer]'s alarm and the alert before its adhan fall on the same minute, and the alert rings in the
  /// alarm's place. An alarm with a wake-up task is never replaced.
  bool replacesAlarm(NotifySettings s, String prayer) => s.prayers && s.preReminder > 0 && s.preReminder == s.alarmMinutes(prayer) && preIsOwn && missionFor(prayer).isEmpty;

  /// iPhone: the alert sound made from the recitation [ref] (a name in Library/Sounds). Only the file's
  /// name counts: the app's folder moves with every update.
  static String recitationCaf(String ref) => 'q_${ref.split('/').last.replaceAll(RegExp(r'\.\w+$'), '')}.caf';

  String modeFor(String prayer) => adhanMode[prayer] ?? 'full';

  Map<String, dynamic> toJson() => {
        'muezzin': muezzin,
        'fajrMuezzin': fajrMuezzin,
        'prayerMuezzin': prayerMuezzin,
        'adhanMode': adhanMode,
        'adhanVolume': adhanVolume,
        'adhanFade': adhanFade,
        'adhanRepeat': adhanRepeat,
        'adhanVibrate': adhanVibrate,
        'flipToStop': flipToStop,
        'adhanDua': adhanDua,
        'preSound': preSound,
        'preVolume': preVolume,
        'preVibrate': preVibrate,
        'preRepeat': preRepeat,
        'alarmTone': alarmTone,
        'alarmVolume': alarmVolume,
        'alarmFade': alarmFade,
        'alarmVibrate': alarmVibrate,
        'snooze': snooze,
        'fajrMission': fajrMission,
        'iqamaSound': iqamaSound,
        'iqamaVolume': iqamaVolume,
        'iqamaVibrate': iqamaVibrate,
        'names': names,
      };

  static AlertSounds fromJson(Map j) {
    final a = AlertSounds();
    T v<T>(String k, T d) => j[k] is T ? j[k] as T : d;
    Map<String, String> m(String k) => {for (final e in ((j[k] as Map?) ?? {}).entries) '${e.key}': '${e.value}'};
    a.muezzin = v('muezzin', a.muezzin);
    a.fajrMuezzin = v('fajrMuezzin', a.fajrMuezzin);
    a.prayerMuezzin = m('prayerMuezzin');
    a.adhanMode = m('adhanMode');
    a.adhanVolume = v('adhanVolume', a.adhanVolume);
    a.adhanFade = v('adhanFade', a.adhanFade);
    a.adhanRepeat = v('adhanRepeat', a.adhanRepeat);
    a.adhanVibrate = v('adhanVibrate', a.adhanVibrate);
    a.flipToStop = v('flipToStop', a.flipToStop);
    a.adhanDua = v('adhanDua', a.adhanDua);
    a.preSound = v('preSound', a.preSound);
    a.preVolume = v('preVolume', a.preVolume);
    a.preVibrate = v('preVibrate', a.preVibrate);
    a.preRepeat = v('preRepeat', a.preRepeat);
    a.alarmTone = v('alarmTone', a.alarmTone);
    a.alarmVolume = v('alarmVolume', a.alarmVolume);
    a.alarmFade = v('alarmFade', a.alarmFade);
    a.alarmVibrate = v('alarmVibrate', a.alarmVibrate);
    a.snooze = v('snooze', a.snooze);
    a.fajrMission = v('fajrMission', a.fajrMission);
    a.iqamaSound = v('iqamaSound', a.iqamaSound);
    a.iqamaVolume = v('iqamaVolume', a.iqamaVolume);
    a.iqamaVibrate = v('iqamaVibrate', a.iqamaVibrate);
    a.names = m('names');
    return a;
  }

  static Future<AlertSounds> load() async {
    final j = await Store.get<Map?>('sounds', null);
    if (j != null) {
      final a = fromJson(j);
      // v1.63: the adhan plays once instead of repeating until stopped, for everyone (it was the default).
      if (!await Store.get<bool>('soundsV163', false)) {
        a.adhanRepeat = false;
        await a.save();
        await Store.set('soundsV163', true);
      }
      return a;
    }
    await Store.set('soundsV163', true);
    // Before v1.34 the alarm's tone was chosen in «منبهات الصلاة» (phone | chime).
    final n = await Store.get<Map?>('notify', null);
    final a = AlertSounds();
    if (n?['alarmSound'] == 'chime') a.alarmTone = 'raw:chime';
    return a;
  }

  Future<void> save() => Store.set('sounds', toJson());

  /// Resolves `muezzin:<id>` to the file the player plays.
  static String resolve(String ref, {bool fajr = false}) => ref.startsWith('muezzin:') ? Muezzins.ref(ref.substring(8), fajr: fajr) : ref;

  /// How long an alarm rings before it stops by itself.
  static const alarmRingMs = 60000;

  // ---- The events the player is given ----

  static const dua = '«اللَّهُمَّ رَبَّ هَذِهِ الدَّعْوَةِ التَّامَّةِ، وَالصَّلَاةِ الْقَائِمَةِ، آتِ مُحَمَّدًا الْوَسِيلَةَ وَالْفَضِيلَةَ، وَابْعَثْهُ مَقَامًا مَحْمُودًا الَّذِي وَعَدْتَهُ» رواه البخاري — وقل مثل ما يقول المؤذن';

  /// The adhan of [prayer] at [at]; null when it is silent for that prayer.
  Map<String, dynamic>? adhanEvent(String prayer, DateTime at, String title) {
    final mode = modeFor(prayer);
    if (mode == 'silent') return null;
    final loop = adhanRepeat && mode == 'full';
    return {
      'at': at.millisecondsSinceEpoch,
      'kind': 'adhan',
      'prayer': prayer,
      'title': title,
      'body': loop
          ? 'يتكرر الأذان حتى توقفه أنت${flipToStop ? ' — أو اقلب الهاتف على وجهه' : ''}'
          : 'الأذان يُرفع الآن${mode == 'short' ? '' : '، ويكمل حتى آخره'}',
      if (adhanDua) 'extra': 'بعد الأذان: $dua',
      'sound': Muezzins.ref(muezzinFor(prayer), fajr: prayer == 'Fajr'),
      'volume': adhanVolume,
      'fade': adhanFade,
      'loop': loop,
      'maxMs': mode == 'short' ? 30000 : 0,
      'vibrate': adhanVibrate,
      'flip': flipToStop,
      'route': '/',
    };
  }

  /// The wake-up task of an alarm for [prayer] ('' = none): only the Fajr alarm has one.
  String missionFor(String? prayer) => prayer == 'Fajr' && fajrMission != 'none' ? fajrMission : '';

  Map<String, dynamic> alarmEvent(DateTime at, String title, String body, {required String route, DateTime? until, String? prayer}) => {
        'at': at.millisecondsSinceEpoch,
        'kind': 'alarm',
        'title': title,
        'body': body,
        'sound': resolve(alarmTone),
        'volume': alarmVolume,
        'fade': alarmFade,
        // Rings for a minute at most (it used to ring until the adhan), then leaves its notification;
        // a Fajr alarm with a wake-up task still rings until the task is done (or the adhan is near).
        'loop': true,
        'maxMs': missionFor(prayer).isNotEmpty
            ? (until == null ? 0 : until.difference(at).inMilliseconds.clamp(60000, 3 * 3600000))
            : (until == null ? alarmRingMs : until.difference(at).inMilliseconds.clamp(30000, alarmRingMs)),
        'keep': true,
        'vibrate': alarmVibrate,
        // With a wake-up task it stops only in the app, once the task is done: not by turning the phone over.
        'flip': flipToStop && missionFor(prayer).isEmpty,
        if (missionFor(prayer).isNotEmpty) 'mission': missionFor(prayer),
        'snooze': snooze,
        if (until != null) 'until': until.millisecondsSinceEpoch,
        'route': route,
        'fullScreen': true,
      };

  Map<String, dynamic> preEvent(DateTime at, String title, String body) => {
        'at': at.millisecondsSinceEpoch,
        'kind': 'pre',
        'title': title,
        'body': body,
        'sound': resolve(preSound),
        'volume': preVolume,
        'loop': preRepeat,
        'maxMs': preRepeat ? 5 * 60000 : 0,
        'vibrate': preVibrate,
        'flip': flipToStop,
        'route': '/',
        'keep': true,
      };

  Map<String, dynamic> iqamaEvent(DateTime at, String title, String body) => {
        'at': at.millisecondsSinceEpoch,
        'kind': 'iqama',
        'title': title,
        'body': body,
        'sound': resolve(iqamaSound),
        'volume': iqamaVolume,
        'vibrate': iqamaVibrate,
        'flip': flipToStop,
        'route': '/',
        'keep': true,
      };

  /// The event for a planned alert the app plays itself, or null (it stays a plain notification).
  Map<String, dynamic>? eventFor(Planned p) => switch (p.kind) {
        'adhan' => adhanEvent(p.prayerKey!, p.at, p.title),
        'alarm' => alarmEvent(p.at, p.title, p.body, route: p.route ?? '/alarm', until: p.until, prayer: p.prayerKey),
        'pre' => preEvent(p.at, p.title, p.body),
        'iqama' => iqamaEvent(p.at, p.title, p.body),
        _ => null,
      };

  /// A sample of a kind, a few seconds from now («جرّب»).
  Map<String, dynamic>? sample(String kind, DateTime at) {
    final dk = dateKey(at);
    return switch (kind) {
      'adhan' => adhanEvent('Dhuhr', at, '🕌 تجربة: الأذان'),
      'fajr' => adhanEvent('Fajr', at, '🕌 تجربة: أذان الفجر'),
      'alarm' => alarmEvent(at, '⏰ تجربة: منبه الفجر', 'هكذا يرن المنبه قبل الصلاة — يظل يرن حتى تضغط «إيقاف»', route: '/alarm?p=Fajr&d=$dk', until: at.add(const Duration(minutes: 12)), prayer: 'Fajr'),
      'pre' => preEvent(at, '⏳ تجربة: اقترب موعد الصلاة', 'هكذا يصلك التنبيه قبل الأذان'),
      'iqama' => iqamaEvent(at, '🕌 تجربة: اقتربت الإقامة', 'هكذا يصلك التنبيه قبل الإقامة'),
      _ => null,
    };
  }
}

/// Names for the sounds one can choose, by reference.
String soundName(String ref, AlertSounds a, [List<Muezzin> muezzins = const []]) {
  if (ref.startsWith('muezzin:')) {
    final id = ref.substring(8);
    final m = muezzins.where((x) => x.id == id).firstOrNull;
    return 'أذان: ${m?.nameAr ?? 'المؤذن'}';
  }
  return switch (ref) {
    'raw:adhan' => 'الأذان المرفق بالتطبيق',
    'raw:chime' => 'نغمة هادئة',
    'raw:salawat_sheikh' => 'الصلاة على النبي ﷺ (بصوت)',
    'tone:alarm' => 'نغمة منبه الهاتف',
    'tone:ringtone' => 'نغمة رنين الهاتف',
    'tone:notification' => 'نغمة إشعارات الهاتف',
    'none' => 'بلا صوت (اهتزاز فقط)',
    _ => a.names[ref] ?? 'نغمة مختارة',
  };
}

String volumeLabel(int v) => v < 0 ? 'حسب صوت المنبه في الهاتف' : (v == 0 ? 'صامت' : '${toAr(v)}٪');
