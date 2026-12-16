import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sadaqa_flutter/screens/mosques.dart';

/// «المساجد القريبة»: Overpass has every mosque but its public server is often slow or busy, and
/// Nominatim's "[mosque]" search found only one or two mosques around Mecca. The search now asks
/// Nominatim for places of worship and for «مسجد» by name, and takes Overpass's list when it
/// comes late.
void main() {
  const lat = 21.4225, lng = 39.8262;

  // A mosque Overpass knows, [i] × 100 m north of the point.
  Map node(int i) => {'type': 'node', 'lat': lat + i * 0.0009, 'lon': lng, 'tags': {'name': 'مسجد $i', 'amenity': 'place_of_worship', 'religion': 'muslim'}};
  String overpassJson(int n) => jsonEncode({'elements': [for (var i = 1; i <= n; i++) node(i)]});

  // What Nominatim answers to «[place_of_worship]» and to «مسجد».
  final places = [
    {'lat': '${lat + 0.001}', 'lon': '$lng', 'name': 'مسجد الكرم', 'category': 'amenity', 'type': 'place_of_worship', 'extratags': {'religion': 'muslim'}},
    {'lat': '${lat + 0.002}', 'lon': '$lng', 'name': 'كنيسة', 'category': 'amenity', 'type': 'place_of_worship', 'extratags': {'religion': 'christian'}},
    {'lat': '${lat + 0.003}', 'lon': '$lng', 'name': '', 'category': 'amenity', 'type': 'place_of_worship', 'extratags': {'religion': 'muslim'}},
    {'lat': '${lat + 0.004}', 'lon': '$lng', 'name': 'Masjid Al Malik', 'category': 'amenity', 'type': 'place_of_worship', 'extratags': <String, String>{}},
    {'lat': '${lat + 0.005}', 'lon': '$lng', 'name': 'مكان بلا ديانة', 'category': 'amenity', 'type': 'place_of_worship', 'extratags': <String, String>{}},
  ];
  final named = [
    places[0], // the same mosque again: shown once
    {'lat': '${lat + 0.006}', 'lon': '$lng', 'name': 'مسجد القزاز', 'category': 'building', 'type': 'mosque', 'extratags': <String, String>{}},
    {'lat': '${lat + 0.007}', 'lon': '$lng', 'name': 'طريق مسجد التنعيم', 'category': 'highway', 'type': 'primary', 'extratags': <String, String>{}},
  ];

  MockClient client({required Future<http.Response> Function() overpass, List<String>? asked}) => MockClient((r) async {
        if (r.url.host == 'overpass-api.de') return overpass();
        asked?.add(r.url.queryParameters['q']!);
        final q = r.url.queryParameters['q'];
        return http.Response.bytes(utf8.encode(jsonEncode(q == '[place_of_worship]' ? places : q == 'مسجد' ? named : [])), 200);
      });

  test('distances in Arabic digits, with the Arabic decimal sign', () {
    expect(distanceText(343), '٣٤٠ م');
    expect(distanceText(1340), '١٫٣ كم');
    expect(distanceText(17200), '١٧ كم');
  });

  test('Overpass answers in time: its list, nearest first', () async {
    final out = await http.runWithClient(() => nearbyMosques(lat, lng), () => client(overpass: () async => http.Response.bytes(utf8.encode(overpassJson(7)), 200)));
    expect(out.map((m) => m.name), ['مسجد 1', 'مسجد 2', 'مسجد 3', 'مسجد 4', 'مسجد 5', 'مسجد 6', 'مسجد 7']);
    expect(out.first.meters, closeTo(100, 2));
  });

  test('Overpass down: Nominatim places of worship and «مسجد» by name, Muslim ones only, each once', () async {
    final asked = <String>[];
    final out = await http.runWithClient(
      () => nearbyMosques(lat, lng),
      () => client(overpass: () async => http.Response('<html>busy</html>', 502), asked: asked),
    );
    expect(out.map((m) => m.name), ['مسجد الكرم', 'مسجد', 'Masjid Al Malik', 'مسجد القزاز']);
    expect(asked.toSet(), {'[place_of_worship]', 'مسجد'});
  }, timeout: const Timeout(Duration(seconds: 60)));

  test('Overpass late: Nominatim first, then the full list', () async {
    final better = Completer<List<Mosque>>();
    final out = await http.runWithClient(
      () => nearbyMosques(lat, lng, onBetter: better.complete),
      () => client(overpass: () => Future.delayed(const Duration(seconds: 11), () => http.Response.bytes(utf8.encode(overpassJson(9)), 200))),
    );
    expect(out.length, 4, reason: 'Nominatim, after 9 s');
    expect((await better.future).length, 9, reason: 'Overpass when it answers');
  }, timeout: const Timeout(Duration(seconds: 60)));
}
