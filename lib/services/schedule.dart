import '../util/ar.dart';
import 'prayer.dart';
import 'settings.dart';

/// Which Android channel (and so which sound) a planned alert uses.
enum Ch { prayer, nudge, azkar, reminders }

class Planned {
  final DateTime at;
  final String title, body;
  final Ch channel;
  final String? route; // screen to open when tapped
  final int? id; // fixed id for prayer alerts (found again when the prayer is logged)
  final String? prayerKey, prayerDay; // set on prayer alerts → «صلّيت» buttons
  final bool sticky;
  Planned(this.at, this.title, this.body, this.channel, {this.route, this.id, this.prayerKey, this.prayerDay, this.sticky = false});
}

/// Ids: prayer alerts are stable so their nudges can be cancelled when the prayer is logged.
const followUps = 2;
int _dayNum(String day) => DateTime.parse(day).difference(DateTime(2025)).inDays % 5000;
int prayerAlertId(String day, String prayer, [int follow = 0]) => 1000000 + _dayNum(day) * 100 + prayerKeys.indexOf(prayer) * 10 + follow;
const dhikrIdBase = 3000000;

class Ctx {
  final List<String> prayedToday;
  final int streak;
  final bool activeToday;
  final int challengesActive;
  final List<String> challengesPendingToday;
  const Ctx({this.prayedToday = const [], this.streak = 0, this.activeToday = false, this.challengesActive = 0, this.challengesPendingToday = const []});
}

DateTime _at(DateTime day, String hhmm, [int plus = 0]) {
  final p = hhmm.split(':');
  return DateTime(day.year, day.month, day.day, int.parse(p[0]), int.parse(p[1]) + plus);
}

int _dayOfYear(DateTime d) => d.difference(DateTime(d.year)).inDays + 1;

/// Plans every dated notification for the given days (pure: easy to test, no scheduling here).
List<Planned> buildSchedule(NotifySettings s, List<PrayerDay> days, DateTime now, Ctx ctx, {List<dynamic> reminders = const [], List<dynamic> nasiha = const []}) {
  final out = <Planned>[];
  void add(Planned p) {
    if (p.at.isAfter(now.add(const Duration(seconds: 30)))) out.add(p);
  }

  for (var i = 0; i < days.length; i++) {
    final day = days[i];
    final t = day.t;
    final next = i + 1 < days.length ? days[i + 1] : null;
    final isFriday = day.weekday == 5;
    final dk = dateKey(day.date);

    if (s.prayers) {
      for (var pi = 0; pi < prayerKeys.length; pi++) {
        final key = prayerKeys[pi], name = prayerNames[key]!;
        final jumuah = isFriday && key == 'Dhuhr';
        final adhan = t[key]!;
        add(Planned(
          adhan,
          jumuah ? '🕌 حان موعد صلاة الجمعة' : '🕌 حان الآن موعد صلاة $name',
          key == 'Fajr' ? 'الصلاة خيرٌ من النوم' : (jumuah ? 'أنصت للخطبة، وبكّر إلى المسجد' : 'حيّ على الصلاة، حيّ على الفلاح'),
          Ch.prayer,
          route: '/',
          id: prayerAlertId(dk, key),
          prayerKey: key,
          prayerDay: dk,
          sticky: s.prayerSticky,
        ));
        if (s.preReminder > 0) {
          add(Planned(adhan.subtract(Duration(minutes: s.preReminder)), '⏳ اقترب موعد صلاة ${jumuah ? 'الجمعة' : name}',
              'باقٍ ${toAr(s.preReminder)} ${s.preReminder <= 10 ? 'دقائق' : 'دقيقة'} على الأذان — استعد للصلاة', Ch.prayer, route: '/'));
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
    if (s.deceased) add(Planned(_at(day.date, '21:00'), '🤍 لا تنسَ أحبابك من دعائك', 'دعوة منك اليوم صدقة جارية لهم', Ch.reminders, route: '/deceased'));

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
        add(Planned(t['Maghrib']!, '🍽️ حان موعد الإفطار', 'ذَهَبَ الظَّمَأُ وَابْتَلَّتِ الْعُرُوقُ وَثَبَتَ الْأَجْرُ إِنْ شَاءَ اللَّهُ', Ch.reminders));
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
