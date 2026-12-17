import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sadaqa_flutter/theme.dart';
import 'package:sadaqa_flutter/widgets/feature_glyph.dart';
import 'package:sadaqa_flutter/widgets/feature_glyph_data.dart';
import 'package:sadaqa_flutter/widgets/feature_picture_data.dart';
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
      expect(glyphFor(label: 'شيء آخر', icon: Icons.settings_rounded), 'gear');
      expect(glyphFor(label: 'شيء آخر', icon: Icons.arrow_back_rounded), isNull, reason: 'controls keep their icon');
      expect(glyphFor(label: 'اختبار السور'), 'quizgold');
      expect(glyphFor(label: 'دقّتي في الاختبارات'), 'pie');
      expect(glyphFor(label: 'حيوانات في القرآن'), 'camel');
      expect(glyphFor(), isNull);
    });

    test('every name and icon points at a shape that exists', () {
      for (final g in [...glyphLabels.values, ...glyphAppIcons.values]) {
        expect(featureGlyphs.containsKey(g) || featurePictures.contains(g), isTrue, reason: g);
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
      expect(featurePictures.containsAll(featureGlyphs.keys), isTrue, reason: 'every flat shape has a picture too');
      expect(featurePictures.containsAll({...glyphLabels.values, ...glyphAppIcons.values}), isTrue, reason: 'every name and icon lands on a picture');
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
            Expanded(child: Tile(icon: Icons.arrow_back_rounded, label: 'رجوع', onTap: () {})),
          ]),
        ),
      ));
      await t.pump(const Duration(seconds: 1));
      expect(find.byWidgetPredicate((w) => w is FeaturePicture && w.name == 'kaaba'), findsOneWidget);
      expect(find.byType(Image), findsOneWidget);
      expect(find.byIcon(Icons.explore_rounded), findsNothing);
      expect(find.byIcon(Icons.arrow_back_rounded), findsOneWidget, reason: 'a control keeps its icon');
    });

    testWidgets('the picture answers a touch and settles back', (t) async {
      var taps = 0;
      await t.pumpWidget(MaterialApp(
        home: Scaffold(body: Center(child: SizedBox(width: 120, child: Tile(icon: Icons.explore_rounded, label: 'القبلة', onTap: () => taps++)))),
      ));
      await t.pump(const Duration(seconds: 1));
      // Leaning turns it (entries 0,2 and 1,2) and sinking shrinks it (0,0); at rest only the perspective is set.
      bool leaning() {
        final m = t.widget<Transform>(find.descendant(of: find.byType(FeaturePicture), matching: find.byType(Transform)).first).transform;
        return (m.entry(0, 0) - 1).abs() > 0.001 || m.entry(0, 2).abs() > 0.001 || m.entry(1, 2).abs() > 0.001;
      }
      expect(leaning(), isFalse, reason: 'still until touched');
      final pic = find.byType(FeaturePicture);
      final g = await t.startGesture(t.getCenter(pic) - const Offset(12, 12));
      await t.pump(); // the animation starts on the next frame
      await t.pump(const Duration(milliseconds: 200));
      expect(leaning(), isTrue, reason: 'it leans toward the finger');
      expect(find.byType(DecoratedBox).evaluate().any((e) => (e.widget as DecoratedBox).decoration is BoxDecoration && ((e.widget as DecoratedBox).decoration as BoxDecoration).gradient is LinearGradient), isTrue, reason: 'a gleam crosses it');
      await g.up();
      await t.pump();
      await t.pump(const Duration(seconds: 1));
      expect(leaning(), isFalse, reason: 'and settles back');
      expect(taps, 1, reason: 'the tile still opens');
    });

    testWidgets('a switched-off feature shows its picture greyed out', (t) async {
      await t.pumpWidget(MaterialApp(home: Scaffold(body: IconCircle(Icons.alarm_rounded, color: C.muted))));
      await t.pump();
      expect(find.byWidgetPredicate((w) => w is FeaturePicture && w.name == 'bell' && w.dimmed), findsOneWidget);
      expect(find.byType(ColorFiltered), findsOneWidget);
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
