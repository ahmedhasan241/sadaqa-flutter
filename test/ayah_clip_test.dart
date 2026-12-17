import 'package:flutter_localizations/flutter_localizations.dart' hide GlobalMaterialLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sadaqa_flutter/data/repo.dart';
import 'package:sadaqa_flutter/routes.dart';
import 'package:sadaqa_flutter/screens/ayah_clip_screen.dart';
import 'package:sadaqa_flutter/screens/duas.dart' show searchPlaces;
import 'package:sadaqa_flutter/screens/mushaf.dart';
import 'package:sadaqa_flutter/services/ayah_clip.dart';
import 'package:sadaqa_flutter/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// v1.60.0: «مقطع من القرآن» and «تحديد آيات» in the mushaf: ayat shared as text, an image or a video.
Widget _app(Widget home) => MaterialApp(
      theme: buildTheme(),
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar')],
      localizationsDelegates: const [GlobalMaterialLocalizations.delegate, GlobalWidgetsLocalizations.delegate],
      home: home,
    );

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 8; i++) {
    await t.pump(const Duration(milliseconds: 250));
  }
}

Future<void> _close(WidgetTester t) async {
  await t.pumpWidget(const SizedBox());
  await t.pump(const Duration(minutes: 5));
}

void main() {
  late List<String> names;
  late Map<String, dynamic> q;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    q = await Repo.quran();
    names = await AyahTexts.surahNames();
  });

  String text(int s, int a) {
    for (final p in q['pages'] as List) {
      for (final x in p as List) {
        if (x[0] == s && x[1] == a) return x[2] as String;
      }
    }
    throw StateError('$s:$a');
  }

  test('picked ayat stay one unbroken run: 29 then 31 picks 30 too', () {
    expect(pickStep(null, null, 29, isPicked: false), PickStep.add, reason: 'the first one');
    expect(pickStep(29, 29, 30, isPicked: false), PickStep.add, reason: 'the next one');
    expect(pickStep(29, 29, 31, isPicked: false), PickStep.fill, reason: 'skipping 30 fills it');
    expect(pickStep(29, 31, 28, isPicked: false), PickStep.before, reason: 'none before the first');
    expect(pickStep(29, 31, 30, isPicked: true), PickStep.middle, reason: 'letting 30 go would break the run');
    expect(pickStep(29, 31, 29, isPicked: true), PickStep.remove);
    expect(pickStep(29, 31, 31, isPicked: true), PickStep.remove);
    expect(pickStep(1, 1, 300, isPicked: false), PickStep.fill);
    expect(pickStep(1, 1, 301, isPicked: false), PickStep.tooMany);
  });

  test('ayah numbers fold into runs', () {
    expect(ayahRuns([1, 2, 3, 5, 7, 8]), '١–٣، ٥، ٧–٨');
    expect(ayahRuns([255]), '٢٥٥');
    expect(ayahRuns([3, 1, 2]), '١–٣');
  });

  test('ranges read the mushaf text, across pages and surahs', () async {
    final kursi = await AyahTexts.range(2, 255, 2, 257);
    expect(kursi.map((a) => a.a), [255, 256, 257]);
    expect(kursi.first.text, text(2, 255));
    final across = await AyahTexts.range(1, 6, 2, 2);
    expect(across.map((a) => a.key), ['1:6', '1:7', '2:1', '2:2']);
    expect((await AyahTexts.range(2, 1, 2, 286)).length, 286);
    expect((await AyahTexts.range(2, 1, 3, 200, max: 300)).length, 300);
    expect(await AyahTexts.ayahCount(2), 286);
  });

  test('the shared text keeps every ayah, its number and its surah', () async {
    final picked = [...await AyahTexts.range(112, 1, 112, 4), ...await AyahTexts.range(2, 255, 2, 255)];
    final t = clipText(picked.reversed, names);
    // In mushaf order whatever the order picked: al-Baqara first.
    expect(t.indexOf(text(2, 255)), lessThan(t.indexOf(text(112, 1))));
    for (final a in picked) {
      expect(t, contains('${a.text} ('), reason: a.key);
    }
    expect(t, contains('[البَقَرَةِ: ٢٥٥]'));
    expect(t, contains('١–٤]'));
    expect(t, contains('«غَرْس»'));
    expect(clipText(picked, names, credit: false), isNot(contains('«غَرْس»')));
    expect(clipTitle(picked, names), contains('سورة البَقَرَةِ، الآية ٢٥٥'));
    expect(clipTitle(picked, names), contains('الآيات ١–٤'));
  });

  test('a video has a title, the basmala where a surah starts, every ayah and the end', () async {
    final r = clipReciters.first;
    final baqara = await AyahTexts.range(2, 1, 2, 3);
    final slides = planSlides(baqara, names, r);
    expect(slides.map((s) => s.kind), [SlideKind.intro, SlideKind.ayah, SlideKind.ayah, SlideKind.ayah, SlideKind.ayah, SlideKind.outro]);
    expect(slides[1].ayah!.text, basmala);
    expect(slides[1].audioUrl, 'https://everyayah.com/data/${r.folder}/001001.mp3');
    expect(slides[2].audioUrl, 'https://everyayah.com/data/${r.folder}/002001.mp3');
    expect(slides[4].audioUrl, endsWith('/002003.mp3'));
    // al-Fatiha's basmala is its first ayah; at-Tawba has none.
    expect(planSlides(await AyahTexts.range(1, 1, 1, 2), names, r).where((s) => s.ayah?.a == 0), isEmpty);
    expect(planSlides(await AyahTexts.range(9, 1, 9, 2), names, r).where((s) => s.ayah?.a == 0), isEmpty);
    // Mid-surah: no basmala.
    expect(planSlides(await AyahTexts.range(2, 255, 2, 256), names, r).where((s) => s.ayah?.a == 0), isEmpty);
    // Without a reciter every slide has a time long enough to read it, and no sound.
    final silent = planSlides(baqara, names, null);
    expect(silent.every((s) => s.audioUrl == null && s.ms >= 2600), isTrue);
    expect(readingMs(text(2, 282)), 16000);
  });

  test('reciters are distinct and every address is an EveryAyah folder', () {
    expect(clipReciters.map((r) => r.folder).toSet(), hasLength(clipReciters.length));
    expect(clipReciters.map((r) => r.label).toSet(), hasLength(clipReciters.length));
    expect(clipReciter('nope').folder, clipReciters.first.folder);
    expect(clipAudioUrl(clipReciters.first, 2, 255), 'https://everyayah.com/data/Minshawy_Murattal_128kbps/002255.mp3');
  });

  test('«مقطع من القرآن» has a route and a search entry', () {
    expect(routeFor('/ayah-clip'), isNotNull);
    expect(searchPlaces.where((x) => x.$4 == '/ayah-clip'), hasLength(1));
  });

  for (final dark in [false, true]) {
    final look = dark ? 'dark' : 'light';

    testWidgets('$look: «مقطع من القرآن» shows al-Fatiha with its sharing tools', (t) async {
      SharedPreferences.setMockInitialValues({});
      C.dark = dark;
      await t.binding.setSurfaceSize(const Size(390, 844));
      await t.pumpWidget(_app(const AyahClipScreen()));
      await _settle(t);
      expect(find.text('مقطع من القرآن'), findsOneWidget);
      expect(find.textContaining(text(1, 2)), findsOneWidget);
      expect(find.text('فيديو بصوت قارئ'), findsOneWidget);
      expect(find.text('محمد صديق المنشاوي'), findsOneWidget);
      await t.scrollUntilVisible(find.text('اصنع الفيديو'), 200, scrollable: find.byType(Scrollable).first);
      expect(find.text('اصنع الفيديو'), findsOneWidget);
      await t.tap(find.text('نسخ'));
      await _settle(t);
      expect(find.text('نُسخت الآيات'), findsOneWidget);
      for (Object? e = t.takeException(); e != null; e = t.takeException()) {
        expect('$e', contains('is not supported by all of its localization'));
      }
      await _close(t);
    });

    testWidgets('$look: the mushaf picks ayat and shares them', (t) async {
      SharedPreferences.setMockInitialValues({});
      C.dark = dark;
      await t.binding.setSurfaceSize(const Size(390, 844));
      // The test font draws every letter as a full square, so the mushaf's bars overflow here and not on a phone.
      final seen = <String>[];
      final keep = FlutterError.onError;
      FlutterError.onError = (e) => seen.add(e.exceptionAsString());
      await t.pumpWidget(_app(const MushafScreen(page: 50)));
      await _settle(t);
      final markers = find.byWidgetPredicate((w) => w.runtimeType.toString() == '_AyahMarker');
      expect(markers, findsWidgets);
      await t.tap(markers.first, warnIfMissed: false);
      await _settle(t);
      await t.tap(find.text('تحديد آيات'));
      await _settle(t);
      expect(find.text('حدّدت آية واحدة'), findsOneWidget);
      // v1.62.2: skipping one picks it too, so the picked ayat are never broken.
      await t.tap(markers.at(2), warnIfMissed: false);
      await _settle(t);
      expect(find.text('حدّدت ٣ آيات'), findsOneWidget);
      expect(find.text('حُدّدت معها الآيات التي بينهما'), findsOneWidget);
      expect(find.text('تحديد ما بينها'), findsNothing);
      await t.pump(const Duration(seconds: 5)); // the message bar covers the page's foot for a few seconds
      await _settle(t);
      await t.tap(find.text('مشاركة'));
      await _settle(t);
      expect(find.text('مشاركة الآيات'), findsOneWidget);
      expect(find.text('فيديو بصوت قارئ'), findsOneWidget);
      FlutterError.onError = keep;
      expect(seen.where((e) => !e.contains('is not supported by all of its localization') && !e.contains('A RenderFlex overflowed')), isEmpty);
      await _close(t);
    });

    testWidgets('$look: picked ayat stay one unbroken run, in order', (t) async {
      SharedPreferences.setMockInitialValues({});
      C.dark = dark;
      await t.binding.setSurfaceSize(const Size(390, 844));
      // The test font draws every letter as a full square, so the mushaf's bars overflow here and not on a phone.
      final seen = <String>[];
      final keep = FlutterError.onError;
      FlutterError.onError = (e) => seen.add(e.exceptionAsString());
      Future<void> settle() => _settle(t);
      try {
        await t.pumpWidget(_app(const MushafScreen(page: 50)));
        await settle();
        final markers = find.byWidgetPredicate((w) => w.runtimeType.toString() == '_AyahMarker');
        Future<void> tapAyah(int i) async {
          await t.tap(markers.at(i), warnIfMissed: false);
          await settle();
        }

        // The message bar covers the page's foot for a few seconds.
        Future<void> barGone() async {
          await t.pump(const Duration(seconds: 5));
          await settle();
        }

        await tapAyah(0);
        await t.tap(find.text('تحديد آيات'));
        await settle();
        // Skipping one picks it too.
        await tapAyah(2);
        expect(find.text('حدّدت ٣ آيات'), findsOneWidget);
        await barGone();
        // The middle one can't be let go: the run would break.
        await tapAyah(1);
        expect(find.text('الآيات المحدّدة متتالية: ألغِ من أولها أو من آخرها'), findsOneWidget);
        expect(find.text('حدّدت ٣ آيات'), findsOneWidget);
        await barGone();
        // The last and the first can.
        await tapAyah(2);
        expect(find.text('حدّدت آيتين'), findsOneWidget);
        await tapAyah(0);
        expect(find.text('حدّدت آية واحدة'), findsOneWidget);
        // None before the first picked.
        await tapAyah(0);
        expect(find.text('اختر آية بعد آخر آية حدّدتها'), findsOneWidget);
        expect(find.text('حدّدت آية واحدة'), findsOneWidget);
        await barGone();
        await tapAyah(2);
        expect(find.text('حدّدت آيتين'), findsOneWidget);
      } finally {
        FlutterError.onError = keep;
      }
      expect(seen.where((e) => !e.contains('is not supported by all of its localization') && !e.contains('overflowed')), isEmpty);
      await _close(t);
    });
  }
}
