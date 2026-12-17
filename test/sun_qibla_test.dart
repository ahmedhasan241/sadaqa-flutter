import 'package:flutter_localizations/flutter_localizations.dart' hide GlobalMaterialLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sadaqa_flutter/screens/duas.dart' show searchPlaces;
import 'package:sadaqa_flutter/screens/qibla.dart';
import 'package:sadaqa_flutter/services/sun_qibla.dart';
import 'package:sadaqa_flutter/theme.dart';
import 'package:sadaqa_flutter/widgets/feature_glyph.dart';

/// v1.62.3 «القبلة بالشمس». The same places and instants were checked against the website's src/sunQibla.ts.
void main() {
  /// Within a minute of [utc] (the times are rounded to the minute) ("2026-12-17T06:52").
  Matcher near(String utc) => predicate<DateTime>((t) => t.toUtc().difference(DateTime.parse('${utc}Z')).inSeconds.abs() <= 60, 'near $utc UTC');

  test('the sun stands above the Kaaba on the known days: 27 May at 12:18 and 15 July at 12:27, Makkah time', () {
    final t = kaabaTransits(2025);
    expect(t[0], near('2025-05-27T09:18'));
    expect(t[1], near('2025-07-15T09:27'));
    for (final x in [...t, ...kaabaTransits(2026)]) {
      expect(sunPosition(x, kaabaLat, kaabaLng).elevation, greaterThan(89.5));
    }
    expect(kaabaTransits(2026)[0], near('2026-05-28T09:18'));
    // After 15 July comes next year's May.
    final after = nextKaabaTransits(DateTime.utc(2026, 7, 20));
    expect(after[0], near('2027-05-28T09:18'));
    expect(after[1], near('2027-07-16T09:27'));
  });

  test('the qibla bearing agrees with the compass screen', () {
    expect(qiblaBearingOf(30.0444, 31.2357), closeTo(136.14, 0.05));
    expect(qiblaBearingOf(51.5074, -0.1278), closeTo(118.99, 0.05));
  });

  test('Cairo: the sun is in the qibla direction at 8:53 this morning', () {
    final m = sunQiblaMoments(30.0444, 31.2357, DateTime(2026, 12, 17));
    expect(m, hasLength(1));
    expect(m.single.kind, SunQiblaKind.face);
    expect(m.single.at, near('2026-12-17T06:53'));
    expect(sunPosition(m.single.at, 30.0444, 31.2357).azimuth, closeTo(136.14, 0.1));
    expect(m.single.elevation, closeTo(21.6, 0.3));
  });

  test('Jakarta: the sun is right behind the qibla in the morning, your shadow points to it', () {
    final m = sunQiblaMoments(-6.2088, 106.8456, DateTime(2026, 12, 17));
    expect(m.first.kind, SunQiblaKind.back);
    expect(m.first.at, near('2026-12-17T01:29'));
    expect(sunPosition(m.first.at, -6.2088, 106.8456).azimuth, closeTo(115.15, 0.1));
  });

  test('a day with none says when the next one comes', () {
    // Riyadh in December: the sun reaches the qibla direction only just as it sets.
    expect(sunQiblaMoments(24.7136, 46.6753, DateTime(2026, 12, 17)), isEmpty);
    final r = nextSunQiblaDay(24.7136, 46.6753, DateTime(2026, 12, 18))!;
    expect(r.day, DateTime(2027, 1, 8));
    expect(r.moments.first.at, near('2027-01-08T14:02'));
    // London's winter sun rises south of the qibla; polar night in Tromsø.
    expect(nextSunQiblaDay(51.5074, -0.1278, DateTime(2026, 12, 18))!.day, DateTime(2027, 2, 8));
    expect(nextSunQiblaDay(69.6492, 18.9553, DateTime(2026, 12, 18))!.moments.first.at, near('2027-02-08T09:12'));
  });

  test('it is found by searching «الشمس»', () {
    expect(searchPlaces.any((p) => p.$4 == '/qibla' && p.$2.contains('تعامد')), isTrue);
    expect(glyphFor(label: 'القبلة بالشمس'), 'kaaba');
  });

  for (final dark in [false, true]) {
    testWidgets('${dark ? 'dark' : 'light'}: the card shows today, what has passed, and the Kaaba days', (t) async {
      C.dark = dark;
      await t.binding.setSurfaceSize(const Size(390, 1400));
      Future<void> show(double lat, double lng, DateTime now) async {
        await t.pumpWidget(MaterialApp(
          theme: buildTheme(),
          locale: const Locale('ar'),
          supportedLocales: const [Locale('ar')],
          localizationsDelegates: const [GlobalMaterialLocalizations.delegate, GlobalWidgetsLocalizations.delegate],
          home: Scaffold(backgroundColor: const Color(0xFF0E1F2E), body: ListView(children: [SunQiblaSection(key: UniqueKey(), lat: lat, lng: lng, now: now)])),
        ));
        await t.pump();
        // Only the harness's own note that Cupertino has no Arabic is allowed.
        final e = t.takeException();
        expect(e == null || '$e'.contains('is not supported by all of its localization'), isTrue, reason: '$e');
      }

      // Cairo before 8:52 local: today's moment is still to come.
      final cairoMoment = sunQiblaMoments(30.0444, 31.2357, DateTime(2026, 12, 17)).single.at;
      await show(30.0444, 31.2357, cairoMoment.subtract(const Duration(hours: 1)));
      expect(find.text('القبلة بالشمس، بلا بوصلة'), findsOneWidget);
      expect(find.text('اليوم'), findsOneWidget);
      expect(find.textContaining('مضى'), findsNothing);
      expect(find.text('الشمس في جهة القبلة: استقبلها، وظلّك خلفك'), findsOneWidget);
      expect(find.text('تعامد الشمس على الكعبة'), findsOneWidget);
      expect(find.textContaining('٢٨ مايو ٢٠٢٧'), findsOneWidget);
      expect(find.textContaining('١٦ يوليو ٢٠٢٧'), findsOneWidget);
      // After it: marked as passed, and the next day is given.
      await show(30.0444, 31.2357, cairoMoment.add(const Duration(hours: 1)));
      expect(find.textContaining('مضى'), findsOneWidget);
      expect(find.textContaining('التالي: ١٨ ديسمبر ٢٠٢٦'), findsOneWidget);
      // Riyadh: none today, the next day instead.
      await show(24.7136, 46.6753, DateTime(2026, 12, 17, 9));
      expect(find.text('لا تمرّ الشمس اليوم بجهة القبلة ولا خلفها وهي فوق الأفق في مدينتك.'), findsOneWidget);
      expect(find.text('أقرب يوم: ٨ يناير ٢٠٢٧'), findsOneWidget);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
      C.dark = false;
    });
  }
}
