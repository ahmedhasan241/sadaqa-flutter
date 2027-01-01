import '../util/ar.dart';
import 'prayer.dart';
import 'settings.dart';
import 'sounds.dart';
import '../util/days.dart';

/// Which Android channel (and so which sound) a planned alert uses.
enum Ch { prayer, nudge, azkar, reminders, alarm }

class Planned {
  final DateTime at;
  final String title, body;
  final Ch channel;
  final String? route; // screen to open when tapped
  final int? id; // fixed id for prayer alerts (found again when the prayer is logged)
  final String? prayerKey, prayerDay; // set on prayer alerts → «صلّيت» buttons
  final bool sticky;
  /// Alarms: they ring (looping) until stopped, at the latest until this moment (just before the adhan).
  final DateTime? until;
  /// The alerts the app sounds itself ([AlertSounds]): adhan | alarm | pre | iqama; null for the rest.
  final String? kind;
  Planned(this.at, this.title, this.body, this.channel, {this.route, this.id, this.prayerKey, this.prayerDay, this.sticky = false, this.until, this.kind});
}

/// Ids: prayer alerts are stable so their nudges can be cancelled when the prayer is logged.
const followUps = 2;
int _dayNum(String day) => daysBetween(DateTime(2025), DateTime.parse(day)) % 5000;
int prayerAlertId(String day, String prayer, [int follow = 0]) => 1000000 + _dayNum(day) * 100 + prayerKeys.indexOf(prayer) * 10 + follow;
int alarmId(String day, String prayer) => prayer == 'Qiyam' ? prayerAlertId(day, 'Isha', 8) : prayerAlertId(day, prayer, 9);
const dhikrIdBase = 3000000;
const salawatIdBase = 3500000;

class Ctx {
  final List<String> prayedToday;
  final int streak;
  final bool activeToday;
  final int challengesActive;
  final List<String> challengesPendingToday;
  const Ctx({this.prayedToday = const [], this.streak = 0, this.activeToday = false, this.challengesActive = 0, this.challengesPendingToday = const []});
}

/// Surat al-Baqarah in five portions of the Madinah mushaf, one after each prayer:
/// (after which prayer, first page, last page, first ayah, last ayah).
const baqaraPortions = [
  ('Fajr', 2, 11, 1, 76),
  ('Dhuhr', 12, 21, 77, 141),
  ('Asr', 22, 31, 142, 202),
  ('Maghrib', 32, 40, 203, 248),
  ('Isha', 41, 49, 249, 286),
];

DateTime _at(DateTime day, String hhmm, [int plus = 0]) {
  final p = hhmm.split(':');
  return DateTime(day.year, day.month, day.day, int.parse(p[0]), int.parse(p[1]) + plus);
}

int _dayOfYear(DateTime d) => dayOfYear(d) + 1;

/// Plans every dated notification for the given days (pure: easy to test, no scheduling here).
/// [sounds] is given when the app plays the alerts itself: the one before the adhan may then ring in the
/// alarm's place ([AlertSounds.replacesAlarm]). iPhone has no alarms ([alarmsRing] false).
List<Planned> buildSchedule(NotifySettings s, List<PrayerDay> days, DateTime now, Ctx ctx, {List<dynamic> reminders = const [], List<dynamic> nasiha = const [], AlertSounds? sounds, bool alarmsRing = true}) {
  final out = <Planned>[];
  // What the app sounds itself (a kind) is handed over up to its very moment: a re-plan in the half
  // minute before the adhan used to drop it, and it never rang. A notification needs a margin.
  void add(Planned p) {
    if (p.at.isAfter(now.add(Duration(seconds: p.kind != null ? 0 : 30)))) out.add(p);
  }

  for (var i = 0; i < days.length; i++) {
    final day = days[i];
    final t = day.t;
    final next = i + 1 < days.length ? days[i + 1] : null;
    final isFriday = day.weekday == 5;
    final dk = dateKey(day.date);

    // Alarms before the prayers: on by default; Fajr earlier. Each stops itself only a minute
    // before the adhan, so it never sounds over it.
    for (final key in prayerKeys) {
      final mins = s.alarmMinutes(key);
      if (mins <= 0 || (sounds?.replacesAlarm(s, key) ?? false)) continue;
      final adhan = t[key]!;
      final name = isFriday && key == 'Dhuhr' ? 'الجمعة' : prayerNames[key]!;
      add(Planned(
        adhan.subtract(Duration(minutes: mins)),
        key == 'Fajr' ? '⏰ منبه الفجر — الصلاة خيرٌ من النوم' : '⏰ منبه صلاة $name',
        'باقٍ ${arCount(mins, minutesN)} على أذان $name — قم وتوضأ',
        Ch.alarm,
        route: '/alarm?p=$key&d=$dk',
        id: alarmId(dk, key),
        prayerKey: key,
        prayerDay: dk,
        until: adhan.subtract(const Duration(minutes: adhanQuietBefore)),
        kind: 'alarm',
      ));
    }

    if (s.prayers) {
      for (var pi = 0; pi < prayerKeys.length; pi++) {
        final key = prayerKeys[pi], name = prayerNames[key]!;
        final jumuah = isFriday && key == 'Dhuhr';
        // In Ramadan the Maghrib adhan is the iftar: one alert, on the minute (a separate iftar alert
        // used to be moved five minutes later, out of the adhan's quiet window).
        final iftar = s.fasting && day.hijriMonth == 9 && key == 'Maghrib';
        final adhan = t[key]!;
        add(Planned(
          adhan,
          iftar ? '🍽️ حان موعد الإفطار وصلاة المغرب' : (jumuah ? '🕌 حان موعد صلاة الجمعة' : '🕌 حان الآن موعد صلاة $name'),
          iftar
              ? 'ذَهَبَ الظَّمَأُ وَابْتَلَّتِ الْعُرُوقُ وَثَبَتَ الْأَجْرُ إِنْ شَاءَ اللَّهُ'
              : (key == 'Fajr' ? 'الصلاة خيرٌ من النوم' : (jumuah ? 'أنصت للخطبة، وبكّر إلى المسجد' : 'حيّ على الصلاة، حيّ على الفلاح')),
          Ch.prayer,
          route: '/',
          id: prayerAlertId(dk, key),
          prayerKey: key,
          prayerDay: dk,
          sticky: s.prayerSticky,
          kind: 'adhan',
        ));
        // It rings for a prayer with an alarm too; only on the very same minute does one of them ring.
        final sameMinute = alarmsRing && s.alarmMinutes(key) == s.preReminder;
        if (s.preReminder > 0 && (!sameMinute || (sounds?.replacesAlarm(s, key) ?? false))) {
          add(Planned(adhan.subtract(Duration(minutes: s.preReminder)), '⏳ اقترب موعد صلاة ${jumuah ? 'الجمعة' : name}',
              'باقٍ ${toAr(s.preReminder)} ${s.preReminder <= 10 ? 'دقائق' : 'دقيقة'} على الأذان — استعد للصلاة', Ch.prayer, route: '/', kind: 'pre'));
        }
        // «هل صلّيت؟» nudges: next two days only, never past 10 min before the next prayer.
        final logged = dk == dateKey(now) && ctx.prayedToday.contains(key);
        if (s.prayerNag > 0 && !logged && i < 2) {
          final nextAdhan = pi < prayerKeys.length - 1 ? t[prayerKeys[pi + 1]]! : _at(day.date, '23:59');
          final who = jumuah ? 'الجمعة' : name;
          for (var f = 1; f <= followUps; f++) {
            final when = adhan.add(Duration(minutes: f * s.prayerNag));
            if (when.isAfter(nextAdhan.subtract(const Duration(minutes: 10)))) break;
            add(Planned(
              when,
              f == 1 ? '⏰ هل صلّيت $who؟' : '🕌 لا تؤخّر صلاة $who',
              f == 1
                  ? 'سُئل النبي ﷺ: أي العمل أحب إلى الله؟ قال: «الصلاة على وقتها» متفق عليه — اضغط «صلّيت» بعد أن تصلي'
                  : 'قم الآن وتوضأ — ﴿إِنَّ الصَّلَاةَ كَانَتْ عَلَى الْمُؤْمِنِينَ كِتَابًا مَوْقُوتًا﴾',
              Ch.nudge,
              route: '/',
              id: prayerAlertId(dk, key, f),
              prayerKey: key,
              prayerDay: dk,
            ));
          }
        }
      }
    }

    // The iqama: a short alert two minutes before it (the adhan alert itself is unchanged); each
    // prayer has its own wait.
    if (s.iqamaAlert) {
      for (final key in prayerKeys) {
        final wait = s.iqamaMinutes(key);
        if (wait <= 2) continue;
        final name = isFriday && key == 'Dhuhr' ? 'الجمعة' : prayerNames[key]!;
        add(Planned(t[key]!.add(Duration(minutes: wait - 2)), '🕌 اقتربت إقامة صلاة $name', 'بعد دقيقتين تقريبًا — «صلاة الجماعة تفضل صلاة الفذّ بسبع وعشرين درجة» متفق عليه', Ch.reminders, route: '/', kind: 'iqama'));
      }
    }
    // Duha: twenty minutes after sunrise.
    if (s.duha) add(Planned(t['Sunrise']!.add(const Duration(minutes: 20)), '☀️ دخل وقت صلاة الضحى', '«ويُجزئ من ذلك ركعتان يركعهما من الضحى» رواه مسلم', Ch.reminders, route: '/prayer-times'));
    // «ورد البقرة»: its portion half an hour after each adhan.
    if (s.baqara) {
      for (final (n, (key, from, to, a1, a2)) in baqaraPortions.indexed) {
        add(Planned(t[key]!.add(const Duration(minutes: 30)), '📖 ورد البقرة: الجزء ${toAr(n + 1)} من ٥', 'الآيات ${toAr(a1)}–${toAr(a2)} (الصفحات ${toAr(from)}–${toAr(to)}) بعد صلاة ${prayerNames[key]}', Ch.reminders, route: '/baqara'));
      }
    }
    if (s.morningAzkar) add(Planned(t['Fajr']!.add(const Duration(minutes: 20)), '☀️ أذكار الصباح', 'حصّن يومك بأذكار الصباح', Ch.azkar, route: '/azkar/morning'));
    if (s.eveningAzkar) add(Planned(t['Asr']!.add(const Duration(minutes: 20)), '🌙 أذكار المساء', 'لا تنسَ أذكار المساء', Ch.azkar, route: '/azkar/evening'));
    if (s.sleepAzkar) add(Planned(_at(day.date, s.sleepTime), '😴 أذكار النوم', 'نم على ذكر الله: آية الكرسي والمعوذات', Ch.azkar, route: '/azkar/sleep'));
    if (s.wird) add(Planned(_at(day.date, s.wirdTime), '📖 وردك من القرآن', 'خصص دقائق لوردك اليومي من القرآن الكريم', Ch.reminders, route: '/quran'));
    if (s.nasiha && nasiha.isNotEmpty) {
      final n = nasiha[_dayOfYear(day.date) % nasiha.length];
      add(Planned(_at(day.date, s.nasihaTime), '💡 نصيحة اليوم: ${n['title']}', n['body'] ?? '', Ch.reminders, route: '/nasiha'));
    }
    if (s.challenges && ctx.challengesActive > 0) {
      final isToday = dk == dateKey(now);
      if (!isToday || ctx.challengesPendingToday.isNotEmpty) {
        add(Planned(_at(day.date, '19:30'), '🏆 تحدياتك الإيمانية',
            isToday ? 'لم تُنجز بعد: ${ctx.challengesPendingToday.join('، ')} — عملٌ قليل تداوم عليه' : 'هل أنجزت تحدي اليوم؟ «أَحَبُّ الأَعْمَالِ إِلَى اللَّهِ أَدْوَمُهَا وَإِنْ قَلَّ»',
            Ch.reminders, route: '/challenges'));
      }
    }
    if (s.streak && ctx.streak >= 2) {
      final isToday = dk == dateKey(now);
      if (!isToday || !ctx.activeToday) {
        add(Planned(_at(day.date, '20:45'), '🔥 حافظ على سلسلة أيامك',
            isToday ? '${arCount(ctx.streak, daysN)} على التوالي من الطاعة — ذكرٌ أو صفحة من القرآن تحفظها اليوم' : 'عملٌ صغير اليوم يحفظ سلسلتك: ذكرٌ، أو صفحة من القرآن، أو ركعتان',
            Ch.reminders, route: '/tracker'));
      }
    }
    if (s.deceased) add(Planned(_at(day.date, '21:00'), '🤍 لا تنسَ أحبابك من دعائك', 'دعوة منك اليوم تصلهم بإذن الله', Ch.reminders, route: '/deceased'));

    // Qiyam alarm: rings at the start of the last third of the night for up to 10 minutes.
    if (s.qiyamAlarm && next != null) {
      final start = t['Maghrib']!, end = next.t['Fajr']!;
      final at = start.add(end.difference(start) * 2 ~/ 3);
      add(Planned(at, '⏰ منبه قيام الليل', '«ينزل ربنا كل ليلة إلى السماء الدنيا حين يبقى ثلث الليل الآخر» — قم فصلِّ ركعتين', Ch.alarm,
          route: '/alarm?p=Qiyam&d=$dk', id: alarmId(dk, 'Qiyam'), prayerKey: 'Qiyam', prayerDay: dk, until: at.add(const Duration(minutes: 10)), kind: 'alarm'));
    }

    if (s.qiyam && next != null) {
      final start = t['Maghrib']!, end = next.t['Fajr']!;
      add(Planned(start.add(end.difference(start) * 2 ~/ 3), '✨ الثلث الأخير من الليل',
          '«يَنْزِلُ رَبُّنَا تَبَارَكَ وَتَعَالَى كُلَّ لَيْلَةٍ إِلَى السَّمَاءِ الدُّنْيَا حِينَ يَبْقَى ثُلُثُ اللَّيْلِ الْآخِرُ» متفق عليه', Ch.reminders));
    }

    if (s.friday) {
      if (day.weekday == 4) add(Planned(t['Maghrib']!.add(const Duration(minutes: 15)), '🌙 ليلة الجمعة', 'أكثروا من الصلاة على النبي ﷺ', Ch.reminders));
      if (isFriday) {
        add(Planned(_at(day.date, '09:00'), '📖 سورة الكهف', 'يوم الجمعة — اقرأ سورة الكهف', Ch.reminders, route: '/quran'));
        add(Planned(t['Maghrib']!.subtract(const Duration(minutes: 60)), '🤲 ساعة الاستجابة', 'آخر ساعة من يوم الجمعة — أكثر من الدعاء', Ch.reminders));
      }
    }

    if (s.seasons && next != null) {
      final nm = next.hijriMonth, nd = next.hijriDay, tm = day.hijriMonth, td = day.hijriDay;
      final heads = [
        (tm == 8 && td == 23, '🌙 رمضان بعد أسبوع', 'اللهم بلّغنا رمضان — جهّز خطة الختمة وعزمك على الطاعة', '/ramadan'),
        (nm == 9 && nd == 1, '🌙 رمضان يبدأ غدًا بإذن الله', 'انوِ الصيام، وتسحّر فإن في السحور بركة — رمضان كريم', '/ramadan'),
        (nm == 9 && nd == 21, '✨ العشر الأواخر تبدأ الليلة', 'تحرَّ ليلة القدر، وأكثر من: اللهم إنك عفو تحب العفو فاعفُ عني', '/seasons'),
        (nm == 10 && nd == 1, '🎉 عيد الفطر غدًا بإذن الله', 'أخرج زكاة الفطر قبل صلاة العيد، وكبّر الله من الليلة', '/seasons'),
        (nm == 10 && nd == 2, '📅 صيام ست من شوال', 'من الغد تبدأ أيام صيام الست من شوال', '/seasons'),
        (nm == 12 && nd == 1, '✨ العشر من ذي الحجة تبدأ غدًا', 'أفضل أيام الدنيا: أكثر من التكبير والتهليل والعمل الصالح', '/seasons'),
        (nm == 12 && nd == 10, '🎉 عيد الأضحى غدًا بإذن الله', 'كبّر الله، والأضحية بعد صلاة العيد — تقبّل الله منا ومنكم', '/seasons'),
        (nm == 1 && nd == 1, '📅 بداية عام هجري جديد', 'شهر الله المحرم: أفضل الصيام بعد رمضان', '/seasons'),
      ];
      for (final (hit, title, body, route) in heads) {
        if (hit) add(Planned(t['Asr']!.add(const Duration(minutes: 30)), title, body, Ch.reminders, route: route));
      }
    }

    if (s.fasting) {
      if (day.hijriMonth == 9) {
        add(Planned(t['Fajr']!.subtract(const Duration(minutes: 45)), '🌙 السحور', '«تَسَحَّرُوا فَإِنَّ فِي السَّحُورِ بَرَكَةً» متفق عليه', Ch.reminders));
        // With the prayer alerts on, the Maghrib adhan alert says it (above).
        if (!s.prayers) add(Planned(t['Maghrib']!, '🍽️ حان موعد الإفطار', 'ذَهَبَ الظَّمَأُ وَابْتَلَّتِ الْعُرُوقُ وَثَبَتَ الْأَجْرُ إِنْ شَاءَ اللَّهُ', Ch.reminders));
      }
      if (next != null) {
        final tm = next.hijriMonth, td = next.hijriDay;
        final reasons = <String>[];
        if (tm == 12 && td == 9) reasons.add('يوم عرفة');
        if (tm == 1 && (td == 9 || td == 10)) reasons.add(td == 10 ? 'يوم عاشوراء' : 'تاسوعاء');
        if ([13, 14, 15].contains(td) && tm != 9 && !(tm == 12 && td == 13)) reasons.add('من الأيام البيض');
        if (next.weekday == 1) reasons.add('الاثنين');
        if (next.weekday == 4) reasons.add('الخميس');
        final forbidden = (tm == 10 && td == 1) || (tm == 12 && td >= 10 && td <= 13);
        if (reasons.isNotEmpty && tm != 9 && !forbidden) {
          add(Planned(_at(day.date, '21:30'), '🌙 تذكير بالصيام', 'غدًا ${reasons.join(' و')} — هل تنوي الصيام؟', Ch.reminders));
        }
      }
    }

    if (s.remindersPerDay > 0 && reminders.isNotEmpty) {
      final n = s.remindersPerDay;
      const from = 9 * 60 + 30, to = 20 * 60 + 30;
      for (var k = 0; k < n; k++) {
        final minute = n == 1 ? 14 * 60 : (from + (to - from) * k / (n - 1)).round();
        final r = reminders[(_dayOfYear(day.date) * n + k) % reminders.length];
        add(Planned(day.date.add(Duration(minutes: minute)), r['title'], r['body'], Ch.reminders, route: r['url']));
      }
    }
  }
  out.sort((a, b) => a.at.compareTo(b.at));
  return out;
}

/// Times of day for the varied spoken adhkar; each slot repeats daily. Consecutive slots differ.
class DhikrSlot {
  final int hour, minute, index;
  const DhikrSlot(this.hour, this.minute, this.index);
}

List<DhikrSlot> dhikrSlots(int every, bool night, int count, [int dayOffset = 0]) {
  if (every <= 0 || count <= 0) return [];
  final step = every < 5 ? 5 : every;
  final out = <DhikrSlot>[];
  for (var m = 3, k = 0; m < 24 * 60; m += step, k++) {
    if (!night && (m >= 23 * 60 || m < 6 * 60)) continue;
    out.add(DhikrSlot(m ~/ 60, m % 60, (k + dayOffset) % count));
  }
  return out;
}

/// Nothing else may sound from a minute before the adhan until it has finished (~2.5 min) with a margin.
const adhanQuietBefore = 1, adhanQuietAfter = 4;

/// A salawat or varied-dhikr alert placed on the timeline; [index] picks the dhikr.
class FillerSlot {
  final DateTime at;
  final bool salawat;
  final int index;
  const FillerSlot(this.at, this.salawat, this.index);
}

bool isAdhan(Planned p) => p.channel == Ch.prayer && p.prayerKey != null;
bool isAlarm(Planned p) => p.channel == Ch.alarm;

/// Quiet hours: the most a reminder is held back to their end; one further inside them is skipped.
const quietDelayMax = 120;
int _minuteOf(DateTime d) => d.millisecondsSinceEpoch ~/ 60000;
DateTime _fromMinute(int m) => DateTime.fromMillisecondsSinceEpoch(m * 60000);

/// One timeline for every alert, so no sound ever cuts another one off:
/// each adhan owns its minute plus a quiet window around it; every other dated alert gets a minute
/// of its own (all other clips are under 15 s), moved to the nearest free minute when needed; then
/// salawat and the varied adhkar fill free minutes only, up to [budget] alerts. An adhkar slot that
/// lands on a busy minute waits for the next free one; salawat keeps its rhythm.
/// [keepKinds]: the alerts the app plays itself (adhan, alarm, pre, iqama) keep their exact minute —
/// they never cut another sound off — and other alerts keep out of it. [quiet]: quiet hours
/// ('23:00', '06:00'): salawat and adhkar skip them; a reminder that falls in them waits for their end
/// when that is at most [quietDelayMax] minutes away (morning adhkar before 6:00), otherwise it is
/// skipped (sleep adhkar or the last third of the night make no sense the next morning). The prayer's
/// own alerts (adhan, alarm, before the adhan, iqama, «هل صلّيت؟») are never held back.
/// v1.64: [salawatNight] false keeps the salawat out of 11 pm–6 am too, and no salawat or adhkar
/// fall inside [hush] (the pause, and the time of each prayer when so chosen).
({List<Planned> plan, List<FillerSlot> filler}) spaceOut(List<Planned> plan,
    {required int salawatEvery, required int dhikrEvery, required bool dhikrNight, required DateTime now, required int dhikrCount, required int dayOffset, required int budget, int horizonHours = 24, bool keepKinds = false, (String, String)? quiet, bool salawatNight = true, List<(DateTime, DateTime)> hush = const []}) {
  final nowMin = _minuteOf(now);
  final adhans = [for (final p in plan) if (isAdhan(p)) _minuteOf(p.at)];
  // While an alarm may be ringing (from its minute until just before the adhan) nothing else sounds.
  final ringing = [for (final p in plan) if (isAlarm(p)) (_minuteOf(p.at), _minuteOf(p.until ?? p.at))];
  bool hushed(int m) => adhans.any((a) => m >= a - adhanQuietBefore && m <= a + adhanQuietAfter) || ringing.any((r) => m >= r.$1 && m <= r.$2);
  bool fixed(Planned p) => isAdhan(p) || isAlarm(p) || (keepKinds && p.kind != null);
  final taken = <int>{...adhans, for (final r in ringing) r.$1, for (final p in plan) if (fixed(p)) _minuteOf(p.at)};
  bool busy(int m) => taken.contains(m) || hushed(m);
  final qFrom = quiet == null ? 0 : NotifySettings.minuteOfDay(quiet.$1), qTo = quiet == null ? 0 : NotifySettings.minuteOfDay(quiet.$2);
  bool inQuiet(int m) {
    if (quiet == null || qFrom == qTo) return false;
    final d = _fromMinute(m), x = d.hour * 60 + d.minute;
    return qFrom < qTo ? x >= qFrom && x < qTo : x >= qFrom || x < qTo;
  }

  bool prayerish(Planned p) => p.prayerKey != null || p.kind != null;

  final placed = <Planned>[];
  for (final p in plan) {
    if (fixed(p)) {
      placed.add(p);
      continue;
    }
    var m0 = _minuteOf(p.at);
    // Quiet hours: a reminder waits for their end if it is near, else it is skipped (the prayer's own
    // alerts are never held back).
    if (!prayerish(p) && inQuiet(m0)) {
      var m = m0;
      while (inQuiet(m) && m < m0 + 24 * 60) {
        m++;
      }
      if (m - m0 > quietDelayMax) continue;
      m0 = m;
    }
    int? found;
    // Nearest free minute: 0, +1, −1, +2, −2… (a heads-up before the adhan stays before it).
    for (var k = 0; k < 240 && found == null; k++) {
      for (final m in k == 0 ? [m0] : [m0 + k, m0 - k]) {
        // Its own minute may be the current one (it is still ahead, by seconds).
        if ((m > nowMin || (k == 0 && m == _minuteOf(p.at))) && !busy(m) && (prayerish(p) || !inQuiet(m))) {
          found = m;
          break;
        }
      }
    }
    if (found == null) {
      placed.add(p);
      continue;
    }
    taken.add(found);
    placed.add(found == _minuteOf(p.at) ? p : Planned(_fromMinute(found), p.title, p.body, p.channel, route: p.route, id: p.id, prayerKey: p.prayerKey, prayerDay: p.prayerDay, sticky: p.sticky, until: p.until, kind: p.kind));
  }

  final filler = <FillerSlot>[];
  final end = nowMin + horizonHours * 60;
  final sal = salawatEvery > 0 ? salawatEvery : 0;
  final every = dhikrEvery > 0 ? (dhikrEvery < 5 ? 5 : dhikrEvery) : 0;
  var lastSal = nowMin - sal;
  var waiting = false;
  var k = 0;
  for (var m = nowMin + 1; m <= end && filler.length < budget; m++) {
    final d = _fromMinute(m);
    final mod = d.hour * 60 + d.minute;
    final night = mod >= 23 * 60 || mod < 6 * 60;
    if (inQuiet(m) || hush.any((h) => !d.isBefore(h.$1) && d.isBefore(h.$2))) {
      waiting = false; // a dhikr due in the quiet hours is skipped, not saved up for their end
      continue;
    }
    if (every > 0 && dhikrCount > 0 && (dhikrNight || !night) && ((mod - 3) % every + every) % every == 0) waiting = true;
    if (busy(m)) continue;
    if (waiting) {
      filler.add(FillerSlot(d, false, (k++ + dayOffset) % dhikrCount));
      waiting = false;
      continue;
    }
    if (sal > 0 && m - lastSal >= sal && (salawatNight || !night)) {
      filler.add(FillerSlot(d, true, 0));
      lastSal = m;
    }
  }
  placed.sort((a, b) => a.at.compareTo(b.at));
  return (plan: placed, filler: filler);
}
