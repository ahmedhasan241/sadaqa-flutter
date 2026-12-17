import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sadaqa_flutter/widgets/feature_glyph.dart';
import 'package:sadaqa_flutter/widgets/feature_glyph_data.dart';
import 'package:sadaqa_flutter/widgets/intro.dart';
import 'package:sadaqa_flutter/widgets/ui.dart';

/// v1.62.3 «أيقونات حقيقية» and the new welcome «فجر الغرس».
void main() {
  group('real-shape icons', () {
    test('the path reader draws arcs, curves and relative moves where they belong', () {
      final circle = parseSvgPath('M2 12A10 10 0 1 0 22 12A10 10 0 1 0 2 12Z').getBounds();
      expect(circle.left, closeTo(2, 0.05));
      expect(circle.right, closeTo(22, 0.05));
      expect(circle.top, closeTo(2, 0.05));
      expect(circle.bottom, closeTo(22, 0.05));
      final box = parseSvgPath('m2 2h4v4h-4z m10 0 l2 0 0 2').getBounds();
      expect(box, const Rect.fromLTRB(2, 2, 14, 6));
      final curve = parseSvgPath('M0 0C0 10 10 10 10 0S20 -10 20 0Q25 5 30 0T40 0').getBounds();
      expect(curve.left, 0);
      expect(curve.right, 40);
    });

    test('every shape stays inside its 24 × 24 box', () {
      for (final MapEntry(key: name, value: parts) in featureGlyphs.entries) {
        for (final p in parts.where((p) => p.d != null)) {
          // The outline itself, not the curves' control points (which getBounds counts).
          for (final m in parseSvgPath(p.d!).computeMetrics()) {
            for (var d = 0.0; d <= m.length; d += 0.25) {
              final o = m.getTangentForOffset(d)!.position;
              expect(o.dx >= -0.05 && o.dy >= -0.05 && o.dx <= 24.05 && o.dy <= 24.05, isTrue, reason: '$name: $o');
            }
          }
        }
      }
    });

    test('a main feature gets its shape by name, tashkeel or not; others by their icon', () {
      expect(glyphFor(label: 'المساجد القريبة'), 'mosque');
      expect(glyphFor(label: 'القبلة', icon: Icons.explore_rounded), 'kaaba');
      expect(glyphFor(label: 'غِراس الجنة'), 'palm');
      expect(glyphFor(label: 'غراس الجنة'), 'palm');
      expect(glyphFor(label: 'صلة الرحم'), 'house');
      expect(glyphFor(label: 'أعمالٌ يجري أجرها'), 'well');
      expect(glyphFor(label: 'شيء آخر', icon: Icons.mosque_rounded), 'mosque');
      expect(glyphFor(label: 'شيء آخر', icon: Icons.settings_rounded), isNull);
      expect(glyphFor(), isNull);
    });

    test('every name and icon points at a shape that exists', () {
      for (final g in [...glyphLabels.values, ...glyphAppIcons.values]) {
        expect(featureGlyphs.containsKey(g), isTrue, reason: g);
      }
    });

    test('the website has the same shapes and the same names', () {
      final site = File('../sadaqa/src/components/featureGlyphData.ts');
      if (!site.existsSync()) return; // only where both repos sit side by side
      final ts = site.readAsStringSync();
      for (final name in featureGlyphs.keys) {
        expect(ts, contains('  $name: ['), reason: name);
      }
      for (final MapEntry(:key, :value) in glyphLabels.entries) {
        expect(ts, contains('"$key": \'$value\''), reason: key);
      }
    });

    test('every shape has its picture, here and on the website', () {
      expect(featurePictures, featureGlyphs.keys.toSet());
      for (final name in featurePictures) {
        final f = File('assets/pictures/$name.webp');
        expect(f.existsSync(), isTrue, reason: name);
        expect(f.lengthSync(), inInclusiveRange(1000, 12000), reason: '$name stays small');
        final site = File('../sadaqa/assets/pictures/$name.webp');
        if (site.existsSync()) expect(site.readAsBytesSync(), f.readAsBytesSync(), reason: '$name is the same picture');
      }
      final list = File('../sadaqa/src/components/featurePictures.ts');
      if (list.existsSync()) {
        for (final name in featurePictures) {
          expect(list.readAsStringSync(), contains("  $name: require('../../assets/pictures/$name.webp'),"), reason: name);
        }
      }
    });

    testWidgets('a tile shows the picture instead of the icon', (t) async {
      await t.pumpWidget(MaterialApp(
        home: Scaffold(
          body: Row(children: [
            Expanded(child: Tile(icon: Icons.explore_rounded, label: 'القبلة', onTap: () {})),
            Expanded(child: Tile(icon: Icons.settings_rounded, label: 'الإعدادات', onTap: () {})),
          ]),
        ),
      ));
      await t.pump(const Duration(seconds: 1));
      expect(find.byWidgetPredicate((w) => w is FeaturePicture && w.name == 'kaaba'), findsOneWidget);
      expect(find.byType(Image), findsOneWidget);
      expect(find.byIcon(Icons.explore_rounded), findsNothing);
      expect(find.byIcon(Icons.settings_rounded), findsOneWidget, reason: 'no shape for it, so the icon stays');
    });
  });

  group('the welcome «فجر الغرس»', () {
    testWidgets('plays, then leaves the app', (t) async {
      await t.pumpWidget(const MaterialApp(home: IntroOverlay(child: Text('التطبيق'))));
      await t.pump(const Duration(milliseconds: 2000));
      expect(find.text('غَرْس'), findsOneWidget);
      expect(find.text('البقرة: ١١٠'), findsOneWidget);
      await t.pump(const Duration(milliseconds: 700));
      await t.pump();
      expect(find.text('غَرْس'), findsNothing);
      expect(find.text('التطبيق'), findsOneWidget);
    });

    testWidgets('a tap skips it', (t) async {
      await t.pumpWidget(const MaterialApp(home: IntroOverlay(child: Text('التطبيق'))));
      await t.pump(const Duration(milliseconds: 400));
      await t.tapAt(const Offset(200, 300));
      await t.pump();
      expect(find.text('غَرْس'), findsNothing);
      await t.pump(const Duration(seconds: 5));
    });

    testWidgets('with reduced motion it is over in well under a second', (t) async {
      await t.pumpWidget(const MaterialApp(home: MediaQuery(data: MediaQueryData(disableAnimations: true), child: IntroOverlay(child: Text('التطبيق')))));
      await t.pump(const Duration(milliseconds: 100));
      expect(find.text('غَرْس'), findsOneWidget);
      await t.pump(const Duration(milliseconds: 600));
      await t.pump();
      expect(find.text('غَرْس'), findsNothing);
      await t.pump(const Duration(seconds: 5));
    });
  });
}
