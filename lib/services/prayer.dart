import 'dart:convert';
import 'package:adhan/adhan.dart' as ad;
import 'package:geolocator/geolocator.dart';
import 'package:hijri/hijri_calendar.dart';
import 'package:http/http.dart' as http;
import 'store.dart';

class City {
  final String name, country;
  final double lat, lng;
  const City(this.name, this.country, this.lat, this.lng);
  Map<String, dynamic> toJson() => {'name': name, 'country': country, 'lat': lat, 'lng': lng};
  static City fromJson(Map j) => City(j['name'] ?? '', j['country'] ?? '', (j['lat'] as num).toDouble(), (j['lng'] as num).toDouble());
}

const cairo = City('القاهرة', 'EG', 30.0444, 31.2357);

const prayerKeys = ['Fajr', 'Dhuhr', 'Asr', 'Maghrib', 'Isha'];
const prayerNames = {'Fajr': 'الفجر', 'Sunrise': 'الشروق', 'Dhuhr': 'الظهر', 'Asr': 'العصر', 'Maghrib': 'المغرب', 'Isha': 'العشاء'};

/// One day of prayer times plus its Hijri date.
class PrayerDay {
  final DateTime date; // local midnight
  final Map<String, DateTime> t; // Fajr, Sunrise, Dhuhr, Asr, Maghrib, Isha
  final int hijriDay, hijriMonth, hijriYear;
  PrayerDay(this.date, this.t, this.hijriDay, this.hijriMonth, this.hijriYear);
  int get weekday => date.weekday % 7; // 0 = Sunday … 5 = Friday (like JS)
}

/// The official calculation method of each country (same choices as the RN app / Aladhan).
ad.CalculationParameters _paramsFor(String country) {
  final ad.CalculationMethod m = switch (country) {
    'EG' || 'SD' || 'LY' || 'SY' || 'LB' || 'IQ' => ad.CalculationMethod.egyptian,
    'SA' || 'YE' || 'BH' || 'OM' => ad.CalculationMethod.umm_al_qura,
    'AE' => ad.CalculationMethod.dubai,
    'KW' => ad.CalculationMethod.kuwait,
    'QA' => ad.CalculationMethod.qatar,
    'TR' => ad.CalculationMethod.turkey,
    'PK' || 'IN' || 'BD' || 'AF' => ad.CalculationMethod.karachi,
    'SG' || 'MY' || 'ID' => ad.CalculationMethod.singapore,
    'US' || 'CA' => ad.CalculationMethod.north_america,
    'IR' => ad.CalculationMethod.tehran,
    _ => ad.CalculationMethod.muslim_world_league,
  };
  final p = m.getParameters();
  p.madhab = ad.Madhab.shafi;
  return p;
}

class Prayer {
  static Future<City> city() async {
    final j = await Store.get<Map?>('city', null);
    return j == null ? cairo : City.fromJson(j);
  }

  static Future<void> setCity(City c) => Store.set('city', c.toJson());

  /// Hijri day offset chosen in settings (−2…+2), for countries that sight the moon differently.
  static Future<int> hijriOffset() async => (await Store.get<num>('hijriOffset', 0)).toInt();

  static PrayerDay dayFor(City c, DateTime day, {int hijriOffset = 0}) {
    final d = DateTime(day.year, day.month, day.day);
    final pt = ad.PrayerTimes(ad.Coordinates(c.lat, c.lng), ad.DateComponents.from(d), _paramsFor(c.country));
    final h = HijriCalendar.fromDate(d.add(Duration(days: hijriOffset)));
    return PrayerDay(
      d,
      {'Fajr': pt.fajr, 'Sunrise': pt.sunrise, 'Dhuhr': pt.dhuhr, 'Asr': pt.asr, 'Maghrib': pt.maghrib, 'Isha': pt.isha},
      h.hDay,
      h.hMonth,
      h.hYear,
    );
  }

  static Future<List<PrayerDay>> days(int n) async {
    final c = await city();
    final off = await hijriOffset();
    final now = DateTime.now();
    return [for (var i = 0; i < n; i++) dayFor(c, now.add(Duration(days: i)), hijriOffset: off)];
  }

  /// The next prayer from now (rolls over to tomorrow's Fajr after Isha).
  static Future<(String key, DateTime at)> next() async {
    final ds = await days(2);
    final now = DateTime.now();
    for (final d in ds) {
      for (final k in prayerKeys) {
        if (d.t[k]!.isAfter(now)) return (k, d.t[k]!);
      }
    }
    return ('Fajr', ds.last.t['Fajr']!);
  }

  /// Uses the phone's location, names the place, and saves it. Returns null if not allowed.
  static Future<City?> detect() async {
    if (!await Geolocator.isLocationServiceEnabled()) return null;
    var perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) perm = await Geolocator.requestPermission();
    if (perm == LocationPermission.denied || perm == LocationPermission.deniedForever) return null;
    final pos = await Geolocator.getCurrentPosition(locationSettings: const LocationSettings(accuracy: LocationAccuracy.low));
    var name = 'موقعي', country = '';
    try {
      final r = await http
          .get(Uri.parse('https://api.bigdatacloud.net/data/reverse-geocode-client?latitude=${pos.latitude}&longitude=${pos.longitude}&localityLanguage=ar'))
          .timeout(const Duration(seconds: 8));
      final j = jsonDecode(r.body);
      name = (j['city'] as String?)?.isNotEmpty == true ? j['city'] : (j['locality'] ?? name);
      country = j['countryCode'] ?? '';
    } catch (_) {}
    final c = City(name, country, pos.latitude, pos.longitude);
    await setCity(c);
    return c;
  }

  /// City search (Open-Meteo geocoding, Arabic names).
  static Future<List<City>> search(String q) async {
    final r = await http
        .get(Uri.parse('https://geocoding-api.open-meteo.com/v1/search?name=${Uri.encodeComponent(q)}&language=ar&count=15'))
        .timeout(const Duration(seconds: 10));
    final list = (jsonDecode(r.body)['results'] as List?) ?? [];
    return [
      for (final x in list)
        City('${x['name']}${x['admin1'] != null ? '، ${x['admin1']}' : ''}', x['country_code'] ?? '', (x['latitude'] as num).toDouble(), (x['longitude'] as num).toDouble()),
    ];
  }

  static double qibla(City c) => ad.Qibla(ad.Coordinates(c.lat, c.lng)).direction;
}

const hijriMonths = ['محرم', 'صفر', 'ربيع الأول', 'ربيع الآخر', 'جمادى الأولى', 'جمادى الآخرة', 'رجب', 'شعبان', 'رمضان', 'شوال', 'ذو القعدة', 'ذو الحجة'];
const gregMonths = ['يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو', 'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر'];
const weekdays = ['الأحد', 'الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت'];
