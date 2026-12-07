import '../data/repo.dart';
import '../util/ar.dart';
import 'prayer.dart';
import 'settings.dart';

/// «وقت مبارك الآن» / «أوقات الفضل اليوم»: the day from one Fajr to the next, cut into the parts
/// the Sunnah gives a deed or a dua to (after Fajr until sunrise, Duha, between adhan and iqama,
/// the last hour of Friday, the last third of the night…). What each part says is in
/// assets/data/blessed_times.json, keyed by [Blessed.id].
class Blessed {
  final String id;
  final DateTime start, end;
  /// The prayer of an «iqama» or «prep» part (its adhan or the one about to come).
  final String? prayer;
  const Blessed(this.id, this.start, this.end, {this.prayer});
  bool covers(DateTime t) => !t.isBefore(start) && t.isBefore(end);
  @override
  String toString() => '$id${prayer == null ? '' : '($prayer)'} $start–$end';
}

/// Every id [blessedDay] can give, for the content file and its test.
const blessedIds = ['prep', 'iqama', 'fajrSit', 'sunrise', 'duha', 'jumuahMorning', 'jumuahPrayer', 'afterJumuah', 'dhuhrAfter', 'asrAfter', 'jumuahHour', 'dusk', 'maghribIsha', 'night', 'lastThird'];

/// The parts of [d]'s day, from its Fajr to [next]'s Fajr, in order and without gaps or overlaps
/// (a part is clipped to start where the one before it ends). [iqama] gives the minutes from each
/// adhan to its iqama.
List<Blessed> blessedDay(PrayerDay d, PrayerDay next, {int Function(String prayer)? iqama}) {
  int iq(String k) => (iqama?.call(k) ?? 15).clamp(3, 45);
  final t = d.t;
  final friday = d.date.weekday == DateTime.friday;
  DateTime at(String k, [int min = 0]) => t[k]!.add(Duration(minutes: min));
  final raw = <Blessed>[];
  void add(String id, DateTime a, DateTime b, {String? prayer}) => raw.add(Blessed(id, a, b, prayer: prayer));

  final nextFajr = next.t['Fajr']!;
  // The night runs from Maghrib to Fajr; its last third starts two thirds of the way.
  final night = nextFajr.difference(at('Maghrib'));
  final third = nextFajr.subtract(Duration(seconds: night.inSeconds ~/ 3));

  add('iqama', at('Fajr'), at('Fajr', iq('Fajr')), prayer: 'Fajr');
  add('fajrSit', at('Fajr', iq('Fajr')), at('Sunrise'));
  add('sunrise', at('Sunrise'), at('Sunrise', 15));
  add(friday ? 'jumuahMorning' : 'duha', at('Sunrise', 15), at('Dhuhr', -10));
  add('prep', at('Dhuhr', -10), at('Dhuhr'), prayer: 'Dhuhr');
  if (friday) {
    add('jumuahPrayer', at('Dhuhr'), at('Dhuhr', 45));
    add('afterJumuah', at('Dhuhr', 45), at('Asr', -10));
  } else {
    add('iqama', at('Dhuhr'), at('Dhuhr', iq('Dhuhr')), prayer: 'Dhuhr');
    add('dhuhrAfter', at('Dhuhr', iq('Dhuhr')), at('Asr', -10));
  }
  add('prep', at('Asr', -10), at('Asr'), prayer: 'Asr');
  add('iqama', at('Asr'), at('Asr', iq('Asr')), prayer: 'Asr');
  if (friday) {
    // The hour of answer is sought until sunset itself.
    add('jumuahHour', at('Asr', iq('Asr')), at('Maghrib'));
  } else {
    add('asrAfter', at('Asr', iq('Asr')), at('Maghrib', -10));
    add('prep', at('Maghrib', -10), at('Maghrib'), prayer: 'Maghrib');
  }
  add('iqama', at('Maghrib'), at('Maghrib', iq('Maghrib')), prayer: 'Maghrib');
  // «إذا كان جنح الليل… فإذا ذهب ساعة من الليل فخلوهم»: the first hour after sunset.
  final duskEnd = at('Maghrib', 60).isBefore(at('Isha', -10)) ? at('Maghrib', 60) : at('Isha', -10);
  add('dusk', at('Maghrib', iq('Maghrib')), duskEnd);
  add('maghribIsha', duskEnd, at('Isha', -10));
  add('prep', at('Isha', -10), at('Isha'), prayer: 'Isha');
  add('iqama', at('Isha'), at('Isha', iq('Isha')), prayer: 'Isha');
  add('night', at('Isha', iq('Isha')), third);
  add('lastThird', third, nextFajr);

  // Short nights and late Ishas (high latitudes, summer) can make parts overlap: each one starts
  // where the one before ends, and a part with nothing left is dropped.
  final out = <Blessed>[];
  for (final b in raw) {
    final start = out.isEmpty || !b.start.isBefore(out.last.end) ? b.start : out.last.end;
    final end = b.end.isAfter(nextFajr) ? nextFajr : b.end;
    if (end.isAfter(start)) out.add(Blessed(b.id, start, end, prayer: b.prayer));
  }
  return out;
}

/// The parts around [now]: the cycle that holds it (yesterday's if it is before today's Fajr).
List<Blessed> blessedCycle(City c, DateTime now, {int Function(String prayer)? iqama}) {
  final today = Prayer.dayFor(c, now);
  final before = now.isBefore(today.t['Fajr']!);
  final day = before ? Prayer.dayFor(c, now.subtract(const Duration(days: 1))) : today;
  final next = before ? today : Prayer.dayFor(c, now.add(const Duration(days: 1)));
  return blessedDay(day, next, iqama: iqama);
}

/// The texts of assets/data/blessed_times.json, by id.
Future<Map<String, Map>> blessedTexts() async => {
      for (final e in ((await Repo.load('blessed_times'))['TIMES'] as Map).entries) e.key as String: e.value as Map,
    };

/// The city and the iqama minutes the user set: all [blessedCycle] needs from the settings.
Future<(City, int Function(String))> blessedInputs() async {
  final c = await Prayer.city();
  final ns = await NotifySettings.load();
  return (c, ns.iqamaMinutes);
}

/// «يبقى ١ س ٢٠ د» / «يبقى ١٢ د» / «يبقى أقل من دقيقة».
String leftLabel(Duration d) {
  final m = (d.inSeconds / 60).ceil();
  if (m <= 1) return d.inSeconds < 60 ? 'يبقى أقل من دقيقة' : 'تبقى دقيقة';
  final h = m ~/ 60, r = m % 60;
  if (h == 0) return 'يبقى ${toAr(r)} د';
  return r == 0 ? 'يبقى ${toAr(h)} س' : 'يبقى ${toAr(h)} س ${toAr(r)} د';
}
