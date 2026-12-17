import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sadaqa_flutter/data/repo.dart';
import 'package:sadaqa_flutter/routes.dart';
import 'package:sadaqa_flutter/screens/home.dart';
import 'package:sadaqa_flutter/screens/more.dart';
import 'package:sadaqa_flutter/services/prayer.dart';
import 'package:sadaqa_flutter/services/time_colors.dart';
import 'package:sadaqa_flutter/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'contrast_test.dart' as ct;

/// v1.62.6 «ألوان حسب وقت الصلاة».
void main() {
  tearDown(() => C.time = DayTime.duha);

  test('every tone keeps the contrast of the olive', () {
    const white = Color(0xFFFFFFFF), cream = C.goldLight;
    for (final MapEntry(key: d, value: t) in dayTones.entries) {
      void atLeast(Color a, Color b, double min, String what) => expect(ct.contrast(a, b), greaterThanOrEqualTo(min), reason: '$d: $what');
      // Light: the main colour as text on every page colour, and white on it as a fill.
      for (final (bg, name) in [(white, 'card'), (t.bgL, 'page'), (t.paperL, 'paper'), (t.primarySoftL, 'soft'), (t.doneTintL, 'done')]) {
        atLeast(t.primaryL, bg, 4.5, 'primary on $name');
      }
      atLeast(white, t.primaryL, 4.5, 'white on the fill');
      for (final c in [...t.hero, ...t.dusk]) {
        atLeast(white, c, 4.5, 'white on a banner');
      }
      atLeast(cream, t.hero.first, 4.5, 'cream on the banner');
      // Dark.
      for (final (bg, name) in [(t.cardD, 'card'), (t.bgD, 'page'), (t.paperD, 'paper'), (t.primarySoftD, 'soft'), (t.doneTintD, 'done')]) {
        atLeast(t.primaryD, bg, 4.5, 'dark primary on $name');
      }
      atLeast(t.primaryDarkD, t.primaryD, 4.5, 'deep ink on the dark primary');
      // The other text colours on the tinted pages.
      C.time = d;
      for (final dark in [false, true]) {
        C.dark = dark;
        for (final ink in [C.text, C.muted, C.gold, C.sky, C.rose, C.danger]) {
          for (final bg in [C.bg, C.paper, C.card]) {
            atLeast(ink, bg, 4.5, '${dark ? 'dark' : 'light'} text $ink on $bg');
          }
        }
      }
      C.dark = false;
    }
  });

  test('the colours, the fill and the banners follow the part of the day', () {
    C.time = DayTime.isha;
    expect(C.primary, dayTones[DayTime.isha]!.primaryL);
    expect(C.fill(C.primary), dayTones[DayTime.isha]!.primaryL);
    expect(G.primary, dayTones[DayTime.isha]!.hero);
    expect(G.dusk, dayTones[DayTime.isha]!.dusk);
    C.time = DayTime.duha;
    expect(C.primary, const Color(0xFF556B2C));
    expect(G.primary, G.olive);
    expect(G.dusk, G.oliveDeep);
  });

  test('the part of the day comes from the day\'s prayer times', () {
    final day = Prayer.dayFor(cairo, DateTime(2027, 1, 10));
    final t = day.t;
    DateTime before(String k) => t[k]!.subtract(const Duration(minutes: 1));
    expect(TimeColors.partAt(before('Fajr'), t), DayTime.isha);
    expect(TimeColors.partAt(t['Fajr']!, t), DayTime.fajr);
    expect(TimeColors.partAt(before('Sunrise'), t), DayTime.fajr);
    expect(TimeColors.partAt(t['Sunrise']!, t), DayTime.duha);
    expect(TimeColors.partAt(before('Asr'), t), DayTime.dhuhr);
    expect(TimeColors.partAt(t['Asr']!, t), DayTime.asr);
    expect(TimeColors.partAt(t['Maghrib']!.add(const Duration(minutes: 5)), t), DayTime.maghrib);
    expect(TimeColors.partAt(t['Isha']!, t), DayTime.isha);
    final tomorrow = Prayer.dayFor(cairo, DateTime(2027, 1, 11)).t;
    expect(TimeColors.nextChange(t['Asr']!, t, tomorrow), t['Maghrib']);
    expect(TimeColors.nextChange(t['Isha']!.add(const Duration(minutes: 1)), t, tomorrow), tomorrow['Fajr']);
  });

  test('on by default; turned off, the olive stays all day', () async {
    SharedPreferences.setMockInitialValues({});
    final asr = Prayer.dayFor(cairo, DateTime(2027, 1, 10)).t['Asr']!.add(const Duration(minutes: 10));
    await TimeColors.load();
    expect(TimeColors.on.value, isTrue);
    await TimeColors.refresh(now: asr);
    expect(C.time, DayTime.asr);
    await TimeColors.set(false);
    await TimeColors.refresh(now: asr);
    expect(C.time, DayTime.duha);
    await TimeColors.set(true);
    await TimeColors.refresh(now: asr);
    expect(C.time, DayTime.asr);
    SharedPreferences.setMockInitialValues({'timeColors': 'false'});
    await TimeColors.load();
    expect(TimeColors.on.value, isFalse);
  });

  // Every screen once, in the tone and look its turn gives it (the olive has test/contrast_test.dart).
  final paths = {
    for (final m in RegExp(r"'(/[a-z0-9-]+)'").allMatches(File('lib/routes.dart').readAsStringSync())) m.group(1)!,
  }..removeAll(const {'/alarm', '/qibla', '/radio', '/recite-write', '/mosques', '/settings'});
  final screens = <String, Widget Function()>{
    'home': () => const HomeScreen(),
    'more': () => const MoreScreen(),
    for (final p in paths.toList()..sort())
      if (routeFor(p) != null) p: () => routeFor(p)!,
  };
  final tones = DayTime.values.where((d) => d != DayTime.duha).toList();

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    for (final f in Directory('assets/data').listSync().whereType<File>().where((f) => f.path.endsWith('.json'))) {
      await Repo.load(f.uri.pathSegments.last.replaceAll('.json', ''));
    }
  });

  var i = 0;
  for (final e in screens.entries) {
    final tone = tones[i % tones.length], dark = (i ~/ tones.length).isOdd;
    i++;
    testWidgets('${dayTimeNames[tone]} ${dark ? 'dark' : 'light'}: ${e.key} — every text stands out', (t) async {
      SharedPreferences.setMockInitialValues({});
      C.time = tone;
      C.dark = dark;
      await t.binding.setSurfaceSize(const Size(390, 844));
      await t.pumpWidget(ct.app(e.value()));
      await ct.settle(t);
      while (t.takeException() != null) {}
      final bad = ct.audit(t, C.bg);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(minutes: 5));
      while (t.takeException() != null) {}
      C.dark = false;
      expect(bad, isEmpty, reason: '${e.key} in ${dayTimeNames[tone]}');
    });
  }
}
