import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/prayer.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../widgets/ui.dart';

class Mosque {
  final String name;
  final double lat, lng, meters, bearing;
  final bool jumuah; // tagged as a jami' / Friday mosque in OpenStreetMap
  const Mosque(this.name, this.lat, this.lng, this.meters, this.bearing, this.jumuah);
}

const _ua = {'User-Agent': 'sadaqa-app (Flutter; free Islamic app)'};

Mosque _mosque(double lat, double lng, double la, double lo, String name, bool jami) => Mosque(
      name.isEmpty ? 'مسجد' : name,
      la,
      lo,
      Geolocator.distanceBetween(lat, lng, la, lo),
      Geolocator.bearingBetween(lat, lng, la, lo),
      jami || name.contains('جامع'),
    );

/// Overpass (every mosque mapped in OSM, the best source). The public server is often busy: it
/// queues a request for half a minute or more, or answers 429/50x and asks clients to retry, so it
/// is given 45 s and one retry. Null = no answer.
Future<List<Mosque>?> _overpass(double lat, double lng, int radius) async {
  final q = '[out:json][timeout:25];'
      'nwr["amenity"="place_of_worship"]["religion"="muslim"](around:$radius,$lat,$lng);'
      'out center tags 150;';
  final clock = Stopwatch()..start();
  for (var i = 0; i < 2; i++) {
    if (i > 0) await Future.delayed(const Duration(seconds: 3));
    final left = const Duration(seconds: 45) - clock.elapsed;
    if (left < const Duration(seconds: 5)) break;
    try {
      final r = await http.post(Uri.parse('https://overpass-api.de/api/interpreter'), body: {'data': q}, headers: _ua).timeout(left);
      if (r.statusCode != 200) continue;
      final els = jsonDecode(utf8.decode(r.bodyBytes))['elements'] as List; // an HTML error page fails here
      return [
        for (final e in els)
          if ((e['lat'] ?? e['center']?['lat']) != null)
            _mosque(
              lat,
              lng,
              ((e['lat'] ?? e['center']['lat']) as num).toDouble(),
              ((e['lon'] ?? e['center']['lon']) as num).toDouble(),
              ((e['tags']?['name:ar'] ?? e['tags']?['name'] ?? e['tags']?['name:en'] ?? '') as String),
              e['tags']?['mosque'] == 'jami',
            ),
      ];
    } catch (_) {}
  }
  return null;
}

final _mosqueName = RegExp(r'مسجد|مصلى|جامع|masjid|mosque|mesjid|musholl?a|cami|moschee|mosquée', caseSensitive: false);

/// A Nominatim result that is a mosque: a place of worship (or a mosque building) that is Muslim,
/// or, when its religion is not recorded, whose name says so.
bool _isMosque(Map e) {
  final place = (e['category'] == 'amenity' && e['type'] == 'place_of_worship') || e['type'] == 'mosque';
  if (!place) return false;
  final religion = e['extratags']?['religion'];
  return religion != null ? religion == 'muslim' : e['type'] == 'mosque' || _mosqueName.hasMatch('${e['name'] ?? ''}');
}

/// Fallback: OSM's own search (Nominatim) in a box around the point. Asking for "[mosque]" finds
/// only a few, so it asks for places of worship (kept when Muslim) and for «مسجد» by name: at most
/// 40 each, one request a second as its rules ask. Fewer results, but it is almost always up.
Future<List<Mosque>?> _nominatim(double lat, double lng, double d) async {
  Future<List?> ask(String q) async {
    try {
      final r = await http
          .get(
            Uri.parse('https://nominatim.openstreetmap.org/search?format=jsonv2&extratags=1&q=$q&bounded=1&limit=40&accept-language=ar'
                '&viewbox=${lng - d},${lat + d},${lng + d},${lat - d}'),
            headers: _ua,
          )
          .timeout(const Duration(seconds: 20));
      return r.statusCode == 200 ? jsonDecode(utf8.decode(r.bodyBytes)) as List : null;
    } catch (_) {
      return null;
    }
  }

  final places = await ask('%5Bplace_of_worship%5D');
  await Future.delayed(const Duration(milliseconds: 1100)); // one request a second
  final named = await ask(Uri.encodeQueryComponent('مسجد'));
  if (places == null && named == null) return null;
  return [
    for (final e in [...?places, ...?named])
      if (e is Map && _isMosque(e))
        _mosque(lat, lng, double.parse('${e['lat']}'), double.parse('${e['lon']}'), (e['name'] ?? '') as String, e['extratags']?['mosque'] == 'jami'),
  ];
}

/// Nearest first, the same mosque once (it can be both a point and a building outline), at most 60.
List<Mosque> _tidy(List<Mosque> out) {
  final seen = <String>{};
  return [for (final m in [...out]..sort((a, b) => a.meters.compareTo(b.meters))) if (seen.add('${m.name}|${(m.meters / 40).round()}')) m].take(60).toList();
}

/// Mosques around a point from OpenStreetMap, nearest first; the circle widens when only a few are
/// close. Throws when neither service answers.
///
/// Overpass has every mosque mapped but is often slow, so Nominatim is asked at the same time. If
/// Overpass has not answered in 9 s, Nominatim's answer is returned, and Overpass's full list goes
/// to [onBetter] if it comes later with more mosques.
Future<List<Mosque>> nearbyMosques(double lat, double lng, {void Function(List<Mosque> better)? onBetter}) async {
  final fallback = _nominatim(lat, lng, 0.04);
  final first = _overpass(lat, lng, 3000);
  Future<List<Mosque>?> widened(List<Mosque>? o) async =>
      o != null && o.length < 5 ? await _overpass(lat, lng, 15000).timeout(const Duration(seconds: 30), onTimeout: () => null) ?? o : o;

  final quick = await first.timeout(const Duration(seconds: 9), onTimeout: () => null);
  if (quick != null) return _tidy((await widened(quick))!);

  var out = await fallback;
  final waited = out == null || out.isEmpty;
  if (waited) out = await widened(await first) ?? out;
  if (out != null && out.length < 5) {
    await Future.delayed(const Duration(milliseconds: 1100)); // Nominatim: one request a second
    final wider = await _nominatim(lat, lng, 0.15);
    if (wider != null && wider.length > out.length) out = wider;
  }
  if (out == null) throw Exception('no map service answered');
  final shown = _tidy(out);
  if (!waited && onBetter != null) {
    unawaited(first.then(widened).then((o) {
      // On a timer, so it always lands after the quick answer even when Overpass was just in time.
      if (o != null && o.length > shown.length) Timer.run(() => onBetter(_tidy(o)));
    }));
  }
  return shown;
}

/// «٣٤٠ م», «١٫٣ كم» (the Arabic decimal sign, as on the site), «١٧ كم».
String distanceText(double m) => m < 1000 ? '${toAr(((m / 10).round() * 10))} م' : '${toAr((m / 1000).toStringAsFixed(m < 10000 ? 1 : 0)).replaceAll('.', '٫')} كم';

String directionText(double bearing) {
  const names = ['شمال', 'شمال شرق', 'شرق', 'جنوب شرق', 'جنوب', 'جنوب غرب', 'غرب', 'شمال غرب'];
  return names[(((bearing % 360) + 360) % 360 / 45).round() % 8];
}

/// «المساجد القريبة»: the closest mosques with distance and direction; a tap opens the map.
class MosquesScreen extends StatefulWidget {
  const MosquesScreen({super.key});
  @override
  State<MosquesScreen> createState() => _MosquesScreenState();
}

class _MosquesScreenState extends State<MosquesScreen> {
  List<Mosque>? list;
  String? error;
  String where = '';
  bool fromCity = false;
  int _run = 0; // a reload drops answers still coming for the one before

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final run = ++_run;
    setState(() => (list = null, error = null));
    double? lat, lng;
    try {
      if (await Geolocator.isLocationServiceEnabled()) {
        var perm = await Geolocator.checkPermission();
        if (perm == LocationPermission.denied) perm = await Geolocator.requestPermission();
        if (perm == LocationPermission.always || perm == LocationPermission.whileInUse) {
          // A fix from the last few minutes is good enough and instant; otherwise ask for a fresh one.
          final last = await Geolocator.getLastKnownPosition();
          final p = last != null && DateTime.now().difference(last.timestamp).inMinutes < 10
              ? last
              : await Geolocator.getCurrentPosition(locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 15)))
                  .catchError((_) async => last!);
          (lat, lng) = (p.latitude, p.longitude);
        }
      }
    } catch (_) {}
    final c = await Prayer.city();
    fromCity = lat == null;
    if (lat == null || lng == null) (lat, lng) = (c.lat, c.lng);
    where = fromCity ? 'حول ${c.name} (لم يتم السماح بالموقع، فالمسافات من وسط المدينة)' : 'حول مكانك الحالي';
    try {
      final r = await nearbyMosques(lat, lng, onBetter: (better) {
        if (mounted && run == _run && error == null) setState(() => list = better);
      });
      if (mounted && run == _run) setState(() => list = r);
    } catch (_) {
      if (mounted && run == _run) setState(() => error = 'تعذّر تحميل المساجد — تحقق من الاتصال وحاول مرة أخرى');
    }
  }

  Future<void> _open(Mosque m, {bool directions = false}) async {
    final name = Uri.encodeComponent(m.name);
    final uri = directions
        ? Uri.parse('https://www.google.com/maps/dir/?api=1&destination=${m.lat},${m.lng}&travelmode=walking')
        : Uri.parse('geo:${m.lat},${m.lng}?q=${m.lat},${m.lng}($name)');
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      await launchUrl(Uri.parse('https://www.openstreetmap.org/?mlat=${m.lat}&mlon=${m.lng}#map=18/${m.lat}/${m.lng}'), mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = list;
    return AppPage(title: 'المساجد القريبة', actions: [
      IconButton(tooltip: 'تحديث', onPressed: _load, icon: const Icon(Icons.refresh_rounded)),
    ], children: [
      if (error != null) ...[
        Text(error!, textAlign: TextAlign.center),
        AppButton('إعادة المحاولة', outline: true, icon: Icons.refresh_rounded, onPressed: _load),
      ] else if (l == null)
        Padding(
          padding: EdgeInsets.all(S.xl),
          child: Column(children: [CircularProgressIndicator(), SizedBox(height: S.md), Text('نبحث عن المساجد حولك…', style: mutedStyle)]),
        )
      else ...[
        Text('${l.isEmpty ? 'لم نجد مساجد مسجّلة' : '${toAr(l.length)} مسجدًا'} $where', style: mutedStyle),
        for (final m in l)
          AppCard(
            padding: const EdgeInsets.all(S.md),
            onTap: () => _open(m),
            child: Row(children: [
              Transform.rotate(
                angle: m.bearing * math.pi / 180,
                child: IconCircle(Icons.arrow_upward_rounded, bg: C.primarySoft, color: C.primary),
              ),
              const SizedBox(width: S.md),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(m.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5)),
                  Text('${distanceText(m.meters)} · باتجاه ${directionText(m.bearing)}${m.jumuah ? ' · جامع' : ''}', style: mutedStyle),
                ]),
              ),
              IconButton(tooltip: 'الاتجاهات', onPressed: () => _open(m, directions: true), icon: Icon(Icons.directions_walk_rounded, color: C.primary)),
            ]),
          ),
      ],
      Text(
        'بيانات المساجد من OpenStreetMap © المساهمون فيها (ترخيص ODbL)، وقد لا تكون كل المساجد مسجّلة. الاتجاه محسوب من مكانك والسهم يشير إليه والشمال لأعلى.',
        style: TextStyle(color: C.muted, fontSize: 11.5, height: 1.6),
        textAlign: TextAlign.center,
      ),
    ]);
  }
}
