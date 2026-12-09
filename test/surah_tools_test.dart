import 'dart:math' as math;
import 'package:flutter_localizations/flutter_localizations.dart' hide GlobalMaterialLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sadaqa_flutter/data/prayer_surahs.dart';
import 'package:sadaqa_flutter/data/repo.dart';
import 'package:sadaqa_flutter/routes.dart';
import 'package:sadaqa_flutter/screens/duas.dart' show searchPlaces;
import 'package:sadaqa_flutter/screens/mushaf.dart';
import 'package:sadaqa_flutter/screens/surah_tools.dart';
import 'package:sadaqa_flutter/services/store.dart';
import 'package:sadaqa_flutter/theme.dart';
import 'package:sadaqa_flutter/util/ar.dart';
import 'package:sadaqa_flutter/widgets/ui.dart' show ChipBar;
import 'package:shared_preferences/shared_preferences.dart';

/// v1.48.0: «بطاقات السور», «أوائل الأرباع», «اختبار السور» and the «الأرباع» tab of the mushaf index.
/// v1.49.0: «خريطة قراءتي», «موضع آية», «سور الصلوات» and the last-ayah question.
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

/// Exceptions a screen threw, minus the note that Cupertino has no Arabic strings (the app ships none either).
List<Object> _errors(WidgetTester t) {
  final out = <Object>[];
  for (Object? e = t.takeException(); e != null; e = t.takeException()) {
    if (!'$e'.contains('is not supported by all of its localization')) out.add(e);
  }
  return out;
}

Future<void> _close(WidgetTester t) async {
  await t.pumpWidget(const SizedBox());
  await t.pump(const Duration(minutes: 5));
}

void main() {
  late SurahData d;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await Repo.load('quran');
    d = await SurahData.load();
  });

  group('facts counted from the mushaf', () {
    test('114 surahs, 6236 ayahs, 240 quarters', () {
      expect(d.surahs, hasLength(114));
      expect(d.surahs.fold(0, (a, s) => a + s.ayahs), 6236);
      expect(d.quarters, hasLength(240));
      expect(d.surahs.where((s) => s.makki), hasLength(86));
    });

    test('al-Baqara: pages 2–49, juz 1–3, longest', () {
      final b = d.surahs[1];
      expect([b.firstPage, b.lastPage, b.pages], [2, 49, 48]);
      expect([b.fromJuz, b.toJuz], [1, 3]);
      expect(b.lengthRank, 1);
      expect(b.sajdas, isEmpty);
    });

    test('al-Fatiha, al-Hajj, al-Kawthar and an-Nas', () {
      final f = d.surahs[0];
      expect([f.firstPage, f.lastPage, f.fromJuz, f.toJuz], [1, 1, 1, 1]);
      expect(f.first, startsWith('بِسْمِ'));
      expect(d.surahs[21].sajdas, [18, 77]);
      // Three surahs have three ayahs (al-Asr, al-Kawthar, an-Nasr): all three share the last-but-two rank.
      expect(d.surahs[107].lengthRank, 112);
      expect(d.surahs[113].fromJuz, 30);
      expect(d.surahs[113].lastPage, 604);
    });

    test('a surah with a sajda shows it, fifteen in all', () {
      expect(d.surahs.fold(0, (a, s) => a + s.sajdas.length), 15);
    });

    test('where an ayah is: page, juz\' and quarter', () {
      // Ayat al-Kursi: page 42, juz' 3, the first quarter of hizb 5.
      expect(d.ayah(2, 255)!.$1, 42);
      expect(d.juzOf(2, 255), 3);
      expect(d.quarterOf(2, 255).hizb, 5);
      expect(d.quarterOf(2, 255).label, 'الحزب ٥');
      expect(d.ayah(2, 287), isNull);
      expect(d.ayah(114, 6)!.$1, 604);
      expect([d.juzOf(1, 1), d.juzOf(114, 6)], [1, 30]);
      // Every page sits in one juz', and the thirty add up to 604 pages.
      final byJuz = <int, int>{};
      for (var p = 1; p <= 604; p++) {
        byJuz[d.juzOfPage(p)] = (byJuz[d.juzOfPage(p)] ?? 0) + 1;
      }
      expect(byJuz.keys.toList()..sort(), List.generate(30, (i) => i + 1));
      expect(byJuz.values.fold(0, (a, b) => a + b), 604);
    });

    test('quarters: label and juz', () {
      expect(d.quarters[0].label, 'الحزب ١');
      expect(d.quarters[11].label, 'ثلاثة أرباع الحزب ٣');
      expect([d.quarters[11].s, d.quarters[11].a, d.quarters[11].page], [2, 189, 29]);
      expect(d.quarters[11].words, isNot(startsWith('۞')));
      expect(d.quarters[239].juz, 30);
    });
  });

  group('quizzes', () {
    void checkOne(SurahQuestion q) {
      expect(q.options.toSet(), hasLength(q.options.length), reason: q.ask);
      expect(q.options, contains(q.answer), reason: q.ask);
      expect(q.options.length, inInclusiveRange(2, 4), reason: q.ask);
    }

    test('«اختبار السور»: ten clear questions, a hundred times', () {
      final r = math.Random(7);
      for (var k = 0; k < 100; k++) {
        final qs = surahQuestions(d, r);
        expect(qs, hasLength(10));
        for (final q in qs) {
          checkOne(q);
          // The ayah shown opens (or closes) exactly one surah, and that is the answer.
          if (q.quran != null && q.ask.contains('أول')) {
            expect(d.surahs.where((s) => s.first == q.quran).map((s) => s.short), [q.answer]);
          }
          if (q.quran != null && q.ask.contains('آخر')) {
            expect(d.surahs.where((s) => d.ayah(s.n, s.ayahs)!.$2 == q.quran).map((s) => s.short), [q.answer]);
          }
        }
      }
    });

    test('quarters quiz: every juz, no quarter asked by words shared with another', () {
      final r = math.Random(3);
      for (var j = 1; j <= 30; j++) {
        for (var k = 0; k < 10; k++) {
          final qs = arbaaQuestions(d, j, r);
          expect(qs, hasLength(10));
          for (final q in qs) {
            checkOne(q);
            if (q.quran != null) expect(d.quarters.where((x) => x.words == q.quran && (x.juz - j).abs() <= 1), hasLength(1));
          }
        }
      }
    });
  });

  test('«سور الصلوات»: every reference points at a real surah or ayah', () {
    final groups = {for (final g in prayerSurahGroups) g.$1};
    expect(prayerSurahs, hasLength(14));
    for (final e in prayerSurahs) {
      expect(groups, contains(e.group), reason: e.title);
      expect(e.source, startsWith('رواه'), reason: e.title);
      expect(e.refs, isNotEmpty, reason: e.title);
      for (final r in e.refs) {
        expect(r.$1, inInclusiveRange(1, 114), reason: e.title);
        if (r.$2 != null) expect(d.ayah(r.$1, r.$2!), isNotNull, reason: '${e.title} ${r.$1}:${r.$2}');
      }
    }
    // The single ayahs named in the text are the ones the refs open.
    String plain(int s, int a) => d.ayah(s, a)!.$2.replaceAll(RegExp('[ً-ٰٟۖ-ۭ]'), '').replaceAll('ٱ', 'ا');
    expect(plain(81, 17), contains('عسعس'));
    expect(plain(2, 136), startsWith('قولوا'));
    expect(plain(3, 52), contains('مسلمون'));
    expect(plain(3, 64), contains('تعالوا'));
    // A few whole surahs by name.
    final fri = prayerSurahs.firstWhere((e) => e.title == 'فجر يوم الجمعة');
    expect(fri.refs.map((r) => r.$1), [32, 76]);
    expect(prayerSurahs.firstWhere((e) => e.title == 'الوتر').refs.map((r) => r.$1), [87, 109, 112]);
  });

  test('the new screens have routes and search entries', () {
    for (final p in ['/surah-cards', '/arbaa', '/surah-quiz', '/reading-map', '/ayah-finder', '/prayer-surahs']) {
      expect(routeFor(p), isNotNull, reason: p);
      expect(searchPlaces.where((x) => x.$4 == p), hasLength(1), reason: p);
    }
  });

  for (final dark in [false, true]) {
    final look = dark ? 'dark' : 'light';

    testWidgets('$look: «بطاقات السور» opens al-Baqara', (t) async {
      SharedPreferences.setMockInitialValues({});
      C.dark = dark;
      await t.binding.setSurfaceSize(const Size(390, 844));
      await t.pumpWidget(_app(const SurahCardsScreen()));
      await _settle(t);
      await t.enterText(find.byType(TextField), 'البقره');
      await _settle(t);
      expect(find.text('سُورَةُ البَقَرَةِ'), findsOneWidget);
      expect(find.text('سُورَةُ ٱلْفَاتِحَةِ'), findsNothing);
      await t.tap(find.text('سُورَةُ البَقَرَةِ'));
      await _settle(t);
      expect(find.text('من ٢ إلى ٤٩'), findsOneWidget);
      expect(find.text('من ١ إلى ٣'), findsOneWidget);
      expect(find.text('اقرأها في المصحف'), findsOneWidget);
      expect(_errors(t), isEmpty);
      await _close(t);
    });

    testWidgets('$look: «أوائل الأرباع» ticks a quarter', (t) async {
      SharedPreferences.setMockInitialValues({});
      C.dark = dark;
      await t.binding.setSurfaceSize(const Size(390, 844));
      await t.pumpWidget(_app(const ArbaaScreen()));
      await _settle(t);
      expect(find.text('الحزب ١'), findsOneWidget);
      await t.tap(find.byTooltip('لم أحفظه بعد').first);
      await _settle(t);
      expect(await Store.get<List>('arbaaKnown', []), [1]);
      expect(find.byTooltip('أحفظه'), findsOneWidget);
      expect(_errors(t), isEmpty);
      await _close(t);
    });

    testWidgets('$look: «اختبار السور» counts a right answer', (t) async {
      SharedPreferences.setMockInitialValues({});
      C.dark = dark;
      await t.binding.setSurfaceSize(const Size(390, 2800));
      await t.pumpWidget(_app(const SurahQuizScreen()));
      await _settle(t);
      expect(find.text('السؤال ${toAr(1)} من ${toAr(10)}'), findsOneWidget);
      // The first question shows the first ayah of a surah: tap the surah whose first ayah it is. The first
      // ayahs of Ta-Ha and Ya-Sin are their names too, so an option alone does not count as the ayah shown.
      final names = d.surahs.map((s) => s.short).toSet();
      final shown = d.surahs.firstWhere((s) => find.text(s.first).evaluate().length > (names.contains(s.first) ? 1 : 0));
      // The surface is tall so that a long ayah does not push the options out of what the list builds; the
      // option is the last text with the name.
      await t.ensureVisible(find.text(shown.short).last);
      await t.pump();
      await t.tap(find.text(shown.short).last);
      await _settle(t);
      expect(find.text('صحيح: ١'), findsOneWidget);
      expect(find.text('السؤال التالي'), findsOneWidget);
      expect(_errors(t), isEmpty);
      await _close(t);
    });

    testWidgets('$look: «خريطة قراءتي» fills the pages read', (t) async {
      SharedPreferences.setMockInitialValues({});
      C.dark = dark;
      await Store.set('pagesRead', {
        '2026-12-01': [1, 2, 3],
        '2026-12-02': [3, 4],
      });
      await t.binding.setSurfaceSize(const Size(390, 844));
      await t.pumpWidget(_app(const ReadingMapScreen()));
      await _settle(t);
      expect(find.text('قرأت ٤ من ٦٠٤ صفحة'), findsOneWidget);
      expect(find.bySemanticsLabel('الجزء ١: قرأت ٤ من ٢١ صفحة'), findsOneWidget);
      expect(find.bySemanticsLabel('الجزء ٣٠: قرأت ٠ من ٢٣ صفحة'), findsOneWidget);
      expect(_errors(t), isEmpty);
      await _close(t);
    });

    testWidgets('$look: «موضع آية» finds Ayat al-Kursi', (t) async {
      SharedPreferences.setMockInitialValues({});
      C.dark = dark;
      await t.binding.setSurfaceSize(const Size(390, 844));
      // Tall enough that the whole page is built.
      await t.binding.setSurfaceSize(const Size(390, 2400));
      await t.pumpWidget(_app(const AyahFinderScreen()));
      await _settle(t);
      await t.enterText(find.byType(TextField).first, '٢:٢٥٥');
      await _settle(t);
      expect(find.textContaining('الآية ٢٥٥'), findsWidgets);
      expect(find.text('٤٢'), findsOneWidget);
      expect(find.text('الحزب ٥'), findsNothing);
      expect(find.textContaining('في الحزب ٥'), findsOneWidget);
      // «سورة» before the name is fine; the ayah after the last of al-Baqara is the first of Al Imran.
      await t.enterText(find.byType(TextField).first, 'سورة البقرة ٢٨٦');
      await _settle(t);
      expect(find.textContaining('الآية ٢٨٦'), findsWidgets);
      await t.ensureVisible(find.text('التالية'));
      await t.tap(find.text('التالية'));
      await _settle(t);
      expect(find.textContaining('${d.surahs[2].name}، الآية ١'), findsOneWidget);
      expect(_errors(t), isEmpty);
      await _close(t);
    });

    testWidgets('$look: «سور الصلوات» lists and filters', (t) async {
      SharedPreferences.setMockInitialValues({});
      C.dark = dark;
      await t.binding.setSurfaceSize(const Size(390, 844));
      await t.pumpWidget(_app(const PrayerSurahsScreen()));
      await _settle(t);
      // The chips scroll sideways and build lazily.
      await t.scrollUntilVisible(find.text('المغرب والعشاء'), 120,
          scrollable: find.descendant(of: find.byType(ChipBar<String>), matching: find.byType(Scrollable)));
      await t.pump();
      await t.tap(find.text('المغرب والعشاء'));
      await _settle(t);
      expect(find.text('صلاة المغرب'), findsWidgets);
      expect(find.text('ركعتا سنة الفجر'), findsNothing);
      expect(find.text(d.surahs[51].short), findsOneWidget);
      expect(_errors(t), isEmpty);
      await _close(t);
    });

    testWidgets('$look: mushaf index «الأرباع» tab and page jump', (t) async {
      SharedPreferences.setMockInitialValues({});
      C.dark = dark;
      await t.binding.setSurfaceSize(const Size(390, 844));
      // Errors one by one (several at once reach takeException as a single summary). A RenderFlex overflow
      // is let through: the test font draws every letter as a full square, far wider than Arabic, so the
      // mushaf's bottom bar overflows here and not on a phone.
      final seen = <String>[];
      final keep = FlutterError.onError;
      FlutterError.onError = (e) => seen.add(e.exceptionAsString());
      await t.pumpWidget(_app(const MushafScreen(page: 7)));
      await _settle(t);
      await t.tap(find.byTooltip('الفهرس'));
      await _settle(t);
      // On the surahs tab a number up to 114 is a surah, not a page; past it, a page.
      await t.enterText(find.byType(TextField).last, '٢');
      await _settle(t);
      expect(find.text('صفحة ٢'), findsNothing);
      expect(find.text('سُورَةُ البَقَرَةِ'), findsWidgets);
      await t.enterText(find.byType(TextField).last, '٣٠٠');
      await _settle(t);
      expect(find.text('صفحة ٣٠٠'), findsOneWidget);
      await t.tap(find.text('الأرباع'));
      await _settle(t);
      expect(find.textContaining('ربع الحزب ١،'), findsOneWidget);
      await t.enterText(find.byType(TextField).last, '٥٠');
      await _settle(t);
      expect(find.text('صفحة ٥٠'), findsOneWidget);
      FlutterError.onError = keep;
      expect(seen.where((e) => !e.contains('is not supported by all of its localization') && !e.contains('A RenderFlex overflowed')), isEmpty);
      await _close(t);
    });
  }
}
