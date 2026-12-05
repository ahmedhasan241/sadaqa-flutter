import 'dart:convert';
import 'package:adhan/adhan.dart' as ad;
import 'package:geolocator/geolocator.dart';
import 'package:hijri/hijri_calendar.dart';
import 'package:flutter/foundation.dart' show ValueNotifier;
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

  /// A city picked by hand (search) stops the automatic location; «موقعي» turns it back on.
  static Future<void> setCity(City c, {bool manual = true}) async {
    await Store.set('city', c.toJson());
    await Store.set('cityAuto', !manual);
    changed.value++;
  }

  /// True (the default) = prayer times follow where the phone is, checked on every open.
  static Future<bool> isAuto() => Store.get<bool>('cityAuto', true);

  /// Bumped whenever the place changes, so open screens reload their times.
  static final changed = ValueNotifier<int>(0);
  static DateTime? _lastCheck;

  /// Automatic mode: finds where the phone is now and switches the city when it moved more than
  /// ~3 km (travel, another city). Without location access it falls back to the city of the
  /// internet connection the first time. Returns true when the place changed.
  static Future<bool> refreshAuto({bool ask = false, bool force = false}) async {
    if (!await isAuto()) return false;
    final now = DateTime.now();
    if (!force && _lastCheck != null && now.difference(_lastCheck!).inMinutes < 2) return false;
    _lastCheck = now;
    final saved = await Store.get<Map?>('city', null);
    final old = saved == null ? null : City.fromJson(saved);
    Position? pos;
    try {
      if (await Geolocator.isLocationServiceEnabled()) {
        var perm = await Geolocator.checkPermission();
        if (perm == LocationPermission.denied && ask) perm = await Geolocator.requestPermission();
        if (perm == LocationPermission.always || perm == LocationPermission.whileInUse) {
          // A fresh reading (the last known one can be from before a trip); the last one only if that fails.
          pos = await _fix();
          if (pos == null) {
            final last = await Geolocator.getLastKnownPosition();
            if (last != null && now.difference(last.timestamp).inHours < 6) pos = last;
          }
        }
      }
    } catch (_) {}
    if (pos == null) {
      // No GPS: only guess (from the internet connection) when we have never known the place.
      if (old != null) return false;
      final c = await _approximate();
      if (c == null) return false;
      await setCity(c, manual: false);
      return true;
    }
    if (old != null && Geolocator.distanceBetween(old.lat, old.lng, pos.latitude, pos.longitude) < 3000) return false;
    final c = await _named(pos.latitude, pos.longitude, fallback: old);
    await setCity(c, manual: false);
    return true;
  }

  /// Where the phone is now. A real fix first (GPS/Wi‑Fi — the low-power mode can just hand back
  /// the cached place from before a trip), the low-power one only when that fails (indoors).
  /// Only one reading per open / 15 minutes, so the battery cost is small.
  static Future<Position?> _fix() async {
    for (final (acc, secs) in const [(LocationAccuracy.high, 20), (LocationAccuracy.low, 10)]) {
      try {
        return await Geolocator.getCurrentPosition(locationSettings: LocationSettings(accuracy: acc, timeLimit: Duration(seconds: secs)));
      } catch (_) {}
    }
    return null;
  }

  /// Names a position (Arabic city name + country code for the calculation method).
  static Future<City> _named(double lat, double lng, {City? fallback}) async {
    var name = 'موقعي', country = '';
    try {
      final r = await http
          .get(Uri.parse('https://api.bigdatacloud.net/data/reverse-geocode-client?latitude=$lat&longitude=$lng&localityLanguage=ar'))
          .timeout(const Duration(seconds: 8));
      final j = jsonDecode(r.body);
      name = (j['city'] as String?)?.isNotEmpty == true ? j['city'] : ((j['locality'] as String?)?.isNotEmpty == true ? j['locality'] : name);
      country = j['countryCode'] ?? '';
    } catch (_) {
      // Offline: keep the old name/country when the move is small, so the method doesn't change.
      if (fallback != null && Geolocator.distanceBetween(fallback.lat, fallback.lng, lat, lng) < 50000) (name, country) = (fallback.name, fallback.country);
    }
    return City(name, country, lat, lng);
  }

  /// The city of the internet connection (no location permission needed).
  static Future<City?> _approximate() async {
    try {
      final r = await http.get(Uri.parse('https://api.bigdatacloud.net/data/reverse-geocode-client?localityLanguage=ar')).timeout(const Duration(seconds: 8));
      final j = jsonDecode(r.body);
      if (j['latitude'] is! num || j['longitude'] is! num) return null;
      final name = (j['city'] as String?)?.isNotEmpty == true ? j['city'] : (j['locality'] ?? 'موقعي');
      return City(name, j['countryCode'] ?? '', (j['latitude'] as num).toDouble(), (j['longitude'] as num).toDouble());
    } catch (_) {
      return null;
    }
  }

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

  /// «موقعي»: uses the phone's location now, saves it and turns automatic mode back on.
  /// Returns null if location isn't allowed.
  static Future<City?> detect() async {
    if (!await Geolocator.isLocationServiceEnabled()) return null;
    var perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) perm = await Geolocator.requestPermission();
    if (perm == LocationPermission.denied || perm == LocationPermission.deniedForever) return null;
    final pos = await _fix();
    if (pos == null) return null;
    final saved = await Store.get<Map?>('city', null);
    final c = await _named(pos.latitude, pos.longitude, fallback: saved == null ? null : City.fromJson(saved));
    await setCity(c, manual: false);
    _lastCheck = DateTime.now();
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
