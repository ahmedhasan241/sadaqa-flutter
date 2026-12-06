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

/// Overpass (every mosque mapped in OSM, the best source). Public servers are often busy: they ask
/// clients to wait and retry, so it tries twice with a pause, then a second server. Null = no answer.
Future<List<Mosque>?> _overpass(double lat, double lng, int radius) async {
  final q = '[out:json][timeout:20];'
      'nwr["amenity"="place_of_worship"]["religion"="muslim"](around:$radius,$lat,$lng);'
      'out center tags 150;';
  const tries = ['https://overpass-api.de/api/interpreter', 'https://overpass-api.de/api/interpreter'];
  for (var i = 0; i < tries.length; i++) {
    if (i > 0) await Future.delayed(Duration(seconds: 2 * i));
    try {
      final r = await http.post(Uri.parse(tries[i]), body: {'data': q}, headers: _ua).timeout(const Duration(seconds: 15));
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

/// Fallback: OSM's own search (Nominatim, "[mosque]" in a box around the point, at most 40 and
/// one request a second as its rules ask). Fewer results, but it is almost always up.
Future<List<Mosque>?> _nominatim(double lat, double lng, double d) async {
  try {
    final r = await http
        .get(
          Uri.parse('https://nominatim.openstreetmap.org/search?format=jsonv2&q=%5Bmosque%5D&bounded=1&limit=40&accept-language=ar'
              '&viewbox=${lng - d},${lat + d},${lng + d},${lat - d}'),
          headers: _ua,
        )
        .timeout(const Duration(seconds: 20));
    if (r.statusCode != 200) return null;
    return [
      for (final e in jsonDecode(utf8.decode(r.bodyBytes)) as List)
        _mosque(lat, lng, double.parse('${e['lat']}'), double.parse('${e['lon']}'), (e['name'] ?? '') as String, false),
    ];
  } catch (_) {
    return null;
  }
}

/// Mosques around a point from OpenStreetMap, nearest first; the circle widens when only a few are
/// close. Throws when neither service answers.
Future<List<Mosque>> nearbyMosques(double lat, double lng) async {
  // The fallback is asked at the same time. A busy Overpass gets 9 s; after that the fallback's
  // answer is shown, and Overpass is only awaited if the fallback found nothing.
  final fallback = _nominatim(lat, lng, 0.04);
  final first = _overpass(lat, lng, 3000);
  var out = await first.timeout(const Duration(seconds: 9), onTimeout: () => null);
  if (out != null && out.length < 5) out = await _overpass(lat, lng, 15000).timeout(const Duration(seconds: 12), onTimeout: () => null) ?? out;
  if (out == null) {
    out = await fallback;
    if (out == null || out.isEmpty) out = await first ?? out;
  }
  if (out != null && out.length < 5) {
    await Future.delayed(const Duration(milliseconds: 1100)); // Nominatim: one request a second
    out = await _nominatim(lat, lng, 0.15) ?? out;
  }
  if (out == null) throw Exception('no map service answered');
  // The same mosque can be both a point and a building outline.
  final seen = <String>{};
  out = [for (final m in out..sort((a, b) => a.meters.compareTo(b.meters))) if (seen.add('${m.name}|${(m.meters / 40).round()}')) m];
  return out.take(60).toList();
}

String distanceText(double m) => m < 1000 ? '${toAr(((m / 10).round() * 10))} م' : '${toAr((m / 1000).toStringAsFixed(m < 10000 ? 1 : 0))} كم';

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

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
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
      final r = await nearbyMosques(lat, lng);
      if (mounted) setState(() => list = r);
    } catch (_) {
      if (mounted) setState(() => error = 'تعذّر تحميل المساجد — تحقق من الاتصال وحاول مرة أخرى');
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
        const Padding(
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
                child: const IconCircle(Icons.arrow_upward_rounded, bg: C.primarySoft, color: C.primary),
              ),
              const SizedBox(width: S.md),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(m.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5)),
                  Text('${distanceText(m.meters)} · باتجاه ${directionText(m.bearing)}${m.jumuah ? ' · جامع' : ''}', style: mutedStyle),
                ]),
              ),
              IconButton(tooltip: 'الاتجاهات', onPressed: () => _open(m, directions: true), icon: const Icon(Icons.directions_walk_rounded, color: C.primary)),
            ]),
          ),
      ],
      const Text(
        'بيانات المساجد من OpenStreetMap © المساهمون فيها (ترخيص ODbL)، وقد لا تكون كل المساجد مسجّلة. الاتجاه محسوب من مكانك والسهم يشير إليه والشمال لأعلى.',
        style: TextStyle(color: C.muted, fontSize: 11.5, height: 1.6),
        textAlign: TextAlign.center,
      ),
    ]);
  }
}
