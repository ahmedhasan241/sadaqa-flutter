import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/rendering.dart';
import 'package:flutter_localizations/flutter_localizations.dart' hide GlobalMaterialLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sadaqa_flutter/data/repo.dart';
import 'package:sadaqa_flutter/routes.dart';
import 'package:sadaqa_flutter/screens/deceased.dart';
import 'package:sadaqa_flutter/screens/home.dart';
import 'package:sadaqa_flutter/screens/listen.dart';
import 'package:sadaqa_flutter/screens/more.dart';
import 'package:sadaqa_flutter/screens/mushaf.dart';
import 'package:sadaqa_flutter/screens/quran.dart';
import 'package:sadaqa_flutter/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Every screen, on the light and the dark theme: no text may sit on a background it nearly
/// matches. (On the dark theme the surah index of the mushaf once drew its rows white, with the
/// theme's pale text on them, so the surah names vanished.)
///
/// It walks the painted tree: for each piece of text, the nearest solid colour under it (cards,
/// Material, coloured boxes; translucent ones blended down) against the text's own colour.
const _minRatio = 3.0;

double _lum(Color c) {
  double ch(double v) => v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * ch(c.r) + 0.7152 * ch(c.g) + 0.0722 * ch(c.b);
}

double contrast(Color a, Color b) {
  final x = _lum(a), y = _lum(b);
  return (math.max(x, y) + 0.05) / (math.min(x, y) + 0.05);
}

Color _over(Color top, Color under) => Color.alphaBlend(top, under);

/// The colour painted under [r], or null when it is a gradient, an image or unknown.
Color? backgroundOf(RenderObject r, Color page) {
  final layers = <Color>[];
  RenderObject child = r;
  RenderObject? o = r.parent;
  while (o != null) {
    Color? c;
    if (o is RenderTable) {
      // Table rows paint their own decoration (a header row, say).
      final pd = child.parentData;
      final rows = o.rowDecorations;
      if (pd is TableCellParentData && pd.y != null && pd.y! < rows.length) {
        final d = rows[pd.y!];
        if (d is BoxDecoration) {
          if (d.gradient != null || d.image != null) return null;
          c = d.color;
        }
      }
    } else if (o is RenderDecoratedBox) {
      final d = o.decoration;
      if (d is BoxDecoration) {
        if (d.gradient != null || d.image != null) return null;
        c = d.color;
      } else if (d is ShapeDecoration) {
        if (d.gradient != null || d.image != null) return null;
        c = d.color;
      }
    } else if (o is RenderPhysicalModel) {
      c = o.color;
    } else if (o is RenderPhysicalShape) {
      c = o.color;
    } else if (o is RenderImage) {
      return null;
    } else if (o.runtimeType.toString() == '_RenderColoredBox') {
      c = (o as dynamic).color as Color;
    }
    if (c != null && c.a > 0.02) {
      layers.add(c);
      if (c.a > 0.98) break;
    }
    child = o;
    o = o.parent;
  }
  var bg = layers.isNotEmpty && layers.last.a > 0.98 ? layers.removeLast() : page;
  for (final c in layers.reversed) {
    bg = _over(c, bg);
  }
  return bg;
}

/// Text pieces that are hard to read: "text → ratio".
List<String> audit(WidgetTester t, Color page) {
  final bad = <String>[];
  for (final e in find.byType(RichText).evaluate()) {
    final r = e.renderObject;
    // A disabled button is drawn faint on purpose (and WCAG leaves disabled controls out).
    var disabled = false;
    // Chips paint their own background on the canvas: read it from the chip.
    Color? chip;
    var inChip = false;
    e.visitAncestorElements((a) {
      final w = a.widget;
      if (w is ButtonStyleButton && !w.enabled) disabled = true;
      if (w is RawChip && !inChip) {
        inChip = true;
        chip = w.selected ? w.selectedColor : w.backgroundColor;
      }
      return !disabled;
    });
    if (inChip && chip == null) continue;
    if (!disabled && r is RenderParagraph && r.hasSize && r.size.width > 1 && r.size.height > 1) {
      final bg = chip != null && chip!.a > 0.98 ? chip : backgroundOf(r, page);
      if (bg != null) {
        final root = r.text;
        void span(InlineSpan s, Color? inherited) {
          final c = s.style?.color ?? inherited;
          if (s is TextSpan) {
            // Icons are glyphs of a private-use font: faint ones (an empty tick, a locked badge)
            // are drawn faint on purpose, so only words are checked.
            final words = String.fromCharCodes((s.text ?? '').runes.where((r) => r < 0xE000 || r > 0xF8FF && r < 0xF0000)).trim();
            if (words.isNotEmpty && c != null && c.a > 0.35) {
              final shown = Color.alphaBlend(c, bg);
              final k = contrast(shown, bg);
              if (k < _minRatio) bad.add('«${words.length > 30 ? words.substring(0, 30) : words}» ${k.toStringAsFixed(2)}');
            }
            for (final child in s.children ?? const <InlineSpan>[]) {
              span(child, c);
            }
          }
        }

        span(root, null);
      }
    }
  }
  return bad;
}

Widget app(Widget home) => MaterialApp(
      theme: buildTheme(),
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar')],
      localizationsDelegates: const [GlobalMaterialLocalizations.delegate, GlobalWidgetsLocalizations.delegate],
      home: home,
    );

Future<void> settle(WidgetTester t) async {
  for (var i = 0; i < 8; i++) {
    await t.pump(const Duration(milliseconds: 250));
  }
}

/// Screens that need a phone (audio, compass, location, video, the notification plugin) to open.
const _skip = {'/alarm', '/qibla', '/radio', '/recite-write', '/mosques', '/settings'};

void main() {
  final paths = {
    for (final m in RegExp(r"'(/[a-z0-9-]+)'").allMatches(File('lib/routes.dart').readAsStringSync())) m.group(1)!,
  }..removeAll(_skip);

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    // Load every bundled file up front (big ones decode on an isolate, which a widget test's fake
    // clock never lets finish), so each screen finds its data at once.
    for (final f in Directory('assets/data').listSync().whereType<File>().where((f) => f.path.endsWith('.json'))) {
      await Repo.load(f.uri.pathSegments.last.replaceAll('.json', ''));
    }
  });

  for (final dark in [true, false]) {
    final look = dark ? 'dark' : 'light';
    final screens = <String, Widget Function()>{
      'home': () => const HomeScreen(),
      'quran': () => const QuranScreen(),
      'listen': () => const ListenScreen(),
      'more': () => const MoreScreen(),
      'deceased': () => const DeceasedScreen(),
      for (final p in paths)
        if (routeFor(p) != null) p: () => routeFor(p)!,
      '/azkar/morning': () => routeFor('/azkar/morning')!,
    };

    for (final e in screens.entries) {
      testWidgets('$look: ${e.key} — every text stands out from its background', (t) async {
        SharedPreferences.setMockInitialValues({});
        C.dark = dark;
        await t.binding.setSurfaceSize(const Size(390, 844));
        await t.pumpWidget(app(e.value()));
        await settle(t);
        while (t.takeException() != null) {}
        final bad = audit(t, C.bg);
        await t.pumpWidget(const SizedBox());
        await t.pump(const Duration(minutes: 5));
        while (t.takeException() != null) {}
        expect(bad, isEmpty, reason: '${e.key} on the $look theme');
      });
    }

    testWidgets('$look: the mushaf index (surahs, juz, bookmarks) can be read', (t) async {
      SharedPreferences.setMockInitialValues({});
      C.dark = dark;
      await t.binding.setSurfaceSize(const Size(390, 844));
      await t.pumpWidget(app(const MushafScreen(page: 2)));
      await settle(t);
      await t.tap(find.byTooltip('الفهرس'));
      await settle(t);
      while (t.takeException() != null) {}
      expect(find.text('سُورَةُ ٱلْفَاتِحَةِ'), findsWidgets);
      final bad = audit(t, C.paper);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(minutes: 5));
      while (t.takeException() != null) {}
      expect(bad, isEmpty, reason: 'mushaf index on the $look theme');
    });
  }
}
