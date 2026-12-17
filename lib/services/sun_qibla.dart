import 'dart:math' as math;

/// «القبلة بالشمس» (v1.62.3): when the sun stands in the qibla direction (face it, your shadow behind you) or
/// right behind it (your shadow points to the qibla), and the two days a year the sun is straight above the
/// Kaaba. The sun's place comes from NOAA's solar equations (a minute or so of accuracy), the same maths as
/// the website's src/sunQibla.ts.

const kaabaLat = 21.4225, kaabaLng = 39.8262;

double _rad(double d) => d * math.pi / 180;
double _deg(double r) => r * 180 / math.pi;

/// Great-circle bearing from true north (clockwise) towards the Kaaba.
double qiblaBearingOf(double lat, double lng) {
  final dL = _rad(kaabaLng - lng);
  final y = math.sin(dL);
  final x = math.cos(_rad(lat)) * math.tan(_rad(kaabaLat)) - math.sin(_rad(lat)) * math.cos(dL);
  return (_deg(math.atan2(y, x)) + 360) % 360;
}

/// The sun's declination (degrees) and the equation of time (minutes) at an instant.
({double decl, double eot}) _sun(int ms) {
  final t = (ms / 86400000 + 2440587.5 - 2451545) / 36525;
  final l0 = (280.46646 + t * (36000.76983 + t * 0.0003032)) % 360;
  final m = 357.52911 + t * (35999.05029 - 0.0001537 * t);
  final e = 0.016708634 - t * (0.000042037 + 0.0000001267 * t);
  final c = math.sin(_rad(m)) * (1.914602 - t * (0.004817 + 0.000014 * t)) + math.sin(_rad(2 * m)) * (0.019993 - 0.000101 * t) + math.sin(_rad(3 * m)) * 0.000289;
  final omega = 125.04 - 1934.136 * t;
  final lambda = l0 + c - 0.00569 - 0.00478 * math.sin(_rad(omega));
  final eps = 23 + (26 + (21.448 - t * (46.815 + t * (0.00059 - t * 0.001813))) / 60) / 60 + 0.00256 * math.cos(_rad(omega));
  final decl = _deg(math.asin(math.sin(_rad(eps)) * math.sin(_rad(lambda))));
  final y = math.pow(math.tan(_rad(eps / 2)), 2).toDouble();
  final eot = 4 *
      _deg(y * math.sin(2 * _rad(l0)) -
          2 * e * math.sin(_rad(m)) +
          4 * e * y * math.sin(_rad(m)) * math.cos(2 * _rad(l0)) -
          0.5 * y * y * math.sin(4 * _rad(l0)) -
          1.25 * e * e * math.sin(2 * _rad(m)));
  return (decl: decl, eot: eot);
}

/// Where the sun is, seen from (lat, lng): azimuth from true north (clockwise) and elevation, in degrees.
({double azimuth, double elevation}) sunPosition(DateTime at, double lat, double lng) {
  final ms = at.millisecondsSinceEpoch;
  final s = _sun(ms);
  final utcMinutes = (ms % 86400000) / 60000;
  final hourAngle = _rad((utcMinutes + s.eot + 4 * lng) / 4 - 180);
  final phi = _rad(lat), d = _rad(s.decl);
  final cosZ = (math.sin(phi) * math.sin(d) + math.cos(phi) * math.cos(d) * math.cos(hourAngle)).clamp(-1.0, 1.0);
  final az = _deg(math.atan2(math.sin(hourAngle), math.cos(hourAngle) * math.sin(phi) - math.tan(d) * math.cos(phi))) + 180;
  return (azimuth: az % 360, elevation: 90 - _deg(math.acos(cosZ)));
}

/// face: the sun is in the qibla direction; back: it is right behind it (your shadow points to the qibla).
enum SunQiblaKind { face, back }

class SunQiblaMoment {
  final DateTime at;
  final SunQiblaKind kind;
  final double elevation;
  const SunQiblaMoment(this.at, this.kind, this.elevation);
}

/// Low sun gives no clear shadow, and a sun almost overhead no clear direction.
const _minElevation = 3.0, _maxElevation = 80.0;
const _step = Duration(minutes: 4);

double _off(double az, double target) => ((az - target + 540) % 360) - 180;

/// Shown to the minute, so rounded to the nearest one (12:17:40 reads 12:18, as the published times do).
DateTime _roundMinute(DateTime t) => DateTime.fromMillisecondsSinceEpoch((t.millisecondsSinceEpoch / 60000).round() * 60000, isUtc: t.isUtc);

/// The moments of [day] (local, midnight to midnight) when the sun, above the horizon, is in the qibla
/// direction or right behind it, in time order.
List<SunQiblaMoment> sunQiblaMoments(double lat, double lng, DateTime day) {
  final qibla = qiblaBearingOf(lat, lng);
  final start = DateTime(day.year, day.month, day.day), end = DateTime(day.year, day.month, day.day + 1);
  final out = <SunQiblaMoment>[];
  for (final kind in SunQiblaKind.values) {
    final target = kind == SunQiblaKind.face ? qibla : (qibla + 180) % 360;
    double f(DateTime t) => _off(sunPosition(t, lat, lng).azimuth, target);
    var a = start, fa = f(a);
    while (a.isBefore(end)) {
      final b = a.add(_step), fb = f(b);
      if (fa.sign != fb.sign && (fa - fb).abs() < 90) {
        // Halve the four minutes down to a few seconds.
        var lo = a, hi = b, flo = fa;
        for (var i = 0; i < 9; i++) {
          final mid = lo.add(Duration(milliseconds: hi.difference(lo).inMilliseconds ~/ 2)), fm = f(mid);
          if (fm.sign == flo.sign) {
            lo = mid;
            flo = fm;
          } else {
            hi = mid;
          }
        }
        final el = sunPosition(lo, lat, lng).elevation;
        if (el >= _minElevation && el <= _maxElevation && !out.any((m) => m.kind == kind && m.at.difference(lo).inMinutes.abs() < 15)) {
          out.add(SunQiblaMoment(_roundMinute(lo), kind, el));
        }
      }
      a = b;
      fa = fb;
    }
  }
  return out..sort((x, y) => x.at.compareTo(y.at));
}

/// The first day from [from] (up to a year on) that has such moments, for places where today has none.
({DateTime day, List<SunQiblaMoment> moments})? nextSunQiblaDay(double lat, double lng, DateTime from, {int maxDays = 366}) {
  for (var i = 0; i < maxDays; i++) {
    final d = DateTime(from.year, from.month, from.day + i);
    final m = sunQiblaMoments(lat, lng, d);
    if (m.isNotEmpty) return (day: d, moments: m);
  }
  return null;
}

/// The two instants of [year] when the sun is straight above the Kaaba (late May and mid July): the Kaaba's
/// solar noon on the day the sun's declination is nearest its latitude.
List<DateTime> kaabaTransits(int year) {
  DateTime noonOn(DateTime day) {
    var ms = DateTime.utc(day.year, day.month, day.day, 12).millisecondsSinceEpoch - (4 * kaabaLng * 60000).round();
    for (var i = 0; i < 2; i++) {
      final eot = _sun(ms).eot;
      ms = DateTime.utc(day.year, day.month, day.day, 12).millisecondsSinceEpoch - ((4 * kaabaLng + eot) * 60000).round();
    }
    return DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true);
  }

  DateTime best(DateTime from, DateTime to) {
    DateTime? pick;
    var gap = double.infinity;
    for (var d = from; !d.isAfter(to); d = DateTime.utc(d.year, d.month, d.day + 1)) {
      final noon = noonOn(d);
      final g = (_sun(noon.millisecondsSinceEpoch).decl - kaabaLat).abs();
      if (g < gap) {
        gap = g;
        pick = noon;
      }
    }
    return _roundMinute(pick!);
  }

  return [best(DateTime.utc(year, 5, 1), DateTime.utc(year, 6, 20)), best(DateTime.utc(year, 6, 22), DateTime.utc(year, 8, 15))];
}

/// The next two times the sun stands above the Kaaba, from [now] on.
List<DateTime> nextKaabaTransits(DateTime now) =>
    [...kaabaTransits(now.year), ...kaabaTransits(now.year + 1)].where((t) => t.isAfter(now)).take(2).toList();
