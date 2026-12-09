import 'dart:math' as math;
import 'package:flutter_localizations/flutter_localizations.dart' hide GlobalMaterialLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sadaqa_flutter/routes.dart';
import 'package:sadaqa_flutter/screens/duas.dart' show searchPlaces;
import 'package:sadaqa_flutter/screens/hifz_tools.dart' show memorizedSet;
import 'package:sadaqa_flutter/screens/plan_tools.dart';
import 'package:sadaqa_flutter/screens/record_tools.dart' show quizEntries;
import 'package:sadaqa_flutter/screens/surah_tools.dart' show SurahData;
import 'package:sadaqa_flutter/services/appearance.dart';
import 'package:sadaqa_flutter/services/prayer.dart' show gregMonths;
import 'package:sadaqa_flutter/services/store.dart';
import 'package:sadaqa_flutter/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// v1.51.0: «خطة الحفظ», «بداية الجزء» and the look that follows the clock («داكن ليلًا فقط»).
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

List<int> _upTo(int n) => [for (var a = 1; a <= n; a++) a];

void main() {
  late SurahData d;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    // The screens read the mushaf in the widget tests' fake time: load it here first, in real time.
    d = await SurahData.load();
  });

  group('«خطة الحفظ»', () {
    test('the target, what is left of it, and the days it takes', () {
      expect(planAyahs(d, 0), hasLength(6236));
      final last = planAyahs(d, 30);
      expect(last, hasLength(564));
      expect((last.first.$1.n, last.first.$2), (78, 1));
      expect(planLeft(last, {}), hasLength(564));
      final some = memorizedSet(d, {
        'memorized': {'78': _upTo(38), '2': _upTo(10)},
      });
      final left = planLeft(last, some);
      expect(left, hasLength(564 - 38));
      expect((left.first.$1.n, left.first.$2), (78, 39));
      expect([planDays(564, 5), planDays(7, 3), planDays(6, 3), planDays(0, 5), planDays(5, 0)], [113, 3, 2, 0, 0]);
      final today = DateTime(2026, 12, 9, 15);
      expect(planEnd(today, 1), DateTime(2026, 12, 9));
      expect(planEnd(today, 113), DateTime(2027, 3, 31));
      expect(planEnd(today, 0), DateTime(2026, 12, 9));
      // Never a hundred while something is left.
      expect([planPercent(562, 564), planPercent(564, 564), planPercent(0, 564), planPercent(282, 564), planPercent(0, 0)], [99, 100, 0, 50, 100]);
    });

    test('today\'s portion, as runs of one surah', () {
      final last = planAyahs(d, 30);
      final first = planPortion(last, 5);
      expect([for (final r in first) (r.surah.n, r.from, r.to)], [(78, 1, 5)]);
      expect(runLabel(first.single), 'سورة ${d.surahs[77].short}: من الآية ١ إلى ٥');
      // The end of one surah and the start of the next.
      final left = planLeft(last, memorizedSet(d, {'memorized': {'78': _upTo(38)}}));
      expect([for (final r in planPortion(left, 5)) (r.surah.n, r.from, r.to)], [(78, 39, 40), (79, 1, 3)]);
      // A memorized ayah in the middle breaks the run.
      final gap = planLeft(last, {78002});
      final runs = planPortion(gap, 3);
      expect([for (final r in runs) (r.surah.n, r.from, r.to)], [(78, 1, 1), (78, 3, 4)]);
      expect(runLabel(runs.first), 'سورة ${d.surahs[77].short}: الآية ١');
      expect(planPortion(const [], 5), isEmpty);
      expect(planPortion(last, 0), isEmpty);
    });
  });

  test('«بداية الجزء»: where each juz\' begins', () {
    final r = math.Random(13);
    final starts = {for (final j in d.juzStarts) j.$1: j.$3};
    final perSurah = <int, int>{};
    for (final s in starts.values) {
      perSurah[s] = (perSurah[s] ?? 0) + 1;
    }
    var bySurah = 0, byJuz = 0;
    for (var round = 0; round < 30; round++) {
      final qs = juzStartQuestions(d, r);
      expect(qs, hasLength(10));
      expect({for (final q in qs) q.note}, hasLength(10));
      for (final q in qs) {
        expect(q.options, hasLength(4));
        expect(q.options.toSet(), hasLength(4));
        expect(q.options, contains(q.answer));
        if (q.ask.startsWith('في أي سورة يبدأ')) {
          bySurah++;
          final j = starts.keys.firstWhere((j) => q.ask == 'في أي سورة يبدأ الجزء ${_ar(j)}؟');
          expect(q.answer, d.surahs[starts[j]! - 1].short);
        } else {
          byJuz++;
          final s = d.surahs.firstWhere((s) => q.ask == 'أي جزء يبدأ في سورة ${s.short}؟');
          // Asked only of a surah that one juz' begins in, so the answer is the only right one.
          expect(perSurah[s.n], 1);
          expect(q.answer, 'الجزء ${_ar(starts.keys.firstWhere((j) => starts[j] == s.n))}');
        }
      }
    }
    expect(bySurah, greaterThan(0));
    expect(byJuz, greaterThan(0));
  });

  test('«داكن ليلًا فقط»: dark from six in the evening to six in the morning', () {
    expect([for (final h in [0, 5, 6, 12, 17, 18, 23]) Appearance.isNight(DateTime(2026, 12, 9, h))], [true, true, false, false, false, true, true]);
    final was = Appearance.mode.value;
    C.dark = false;
    Appearance.mode.value = 'night';
    Appearance.apply(now: DateTime(2026, 12, 9, 21));
    expect(C.dark, isTrue);
    Appearance.apply(now: DateTime(2026, 12, 9, 10));
    expect(C.dark, isFalse);
    Appearance.mode.value = 'light';
    Appearance.apply(now: DateTime(2026, 12, 9, 21));
    expect(C.dark, isFalse);
    Appearance.mode.value = was;
    C.dark = false;
  });

  test('the two screens have routes and search entries; the quiz is in «اختباراتي»', () {
    for (final p in ['/hifz-plan', '/juz-start']) {
      expect(routeFor(p), isNotNull, reason: p);
      expect(searchPlaces.where((x) => x.$4 == p), hasLength(1), reason: p);
    }
    expect(quizEntries.where((q) => q.route == '/juz-start'), hasLength(1));
    expect({for (final q in quizEntries) q.route}, hasLength(quizEntries.length));
    expect({for (final q in quizEntries) q.title}, hasLength(quizEntries.length));
  });

  for (final dark in [false, true]) {
    final look = dark ? 'dark' : 'light';

    testWidgets('$look: «خطة الحفظ» counts the days and shows today\'s portion', (t) async {
      SharedPreferences.setMockInitialValues({});
      C.dark = dark;
      await t.binding.setSurfaceSize(const Size(390, 2800));
      final now = DateTime(2026, 12, 9, 15);
      await t.pumpWidget(_app(HifzPlanScreen(key: UniqueKey(), now: now)));
      await _settle(t);
      expect(find.text('هدفك: الجزء ٣٠. بهذا المعدّل تُتمّه في ١١٣ يومًا.'), findsOneWidget);
      expect(find.textContaining('٥٦٤ الباقي من الآيات'), findsOneWidget);
      expect(find.text('إن بدأت اليوم تُتمّه يوم ٣١ ${gregMonths[2]} ٢٠٢٧.'), findsOneWidget);
      expect(find.text('سورة ${d.surahs[77].short}: من الآية ١ إلى ٥'), findsOneWidget);
      await t.tap(find.text('١٠ آيات'));
      await _settle(t);
      expect(find.text('هدفك: الجزء ٣٠. بهذا المعدّل تُتمّه في ٥٧ يومًا.'), findsOneWidget);
      expect(find.text('سورة ${d.surahs[77].short}: من الآية ١ إلى ١٠'), findsOneWidget);
      expect(await Store.get<Map>('hifzPlan', {}), {'juz': 30, 'pace': 10});
      await t.tap(find.text('القرآن كله'));
      await _settle(t);
      expect(find.textContaining('٦٢٣٦ الباقي من الآيات'), findsOneWidget);
      expect(find.text('سورة ${d.surahs[0].short}: من الآية ١ إلى ٧'), findsOneWidget);
      expect(_errors(t), isEmpty);
      // The whole of the last juz' memorized: the kept target is done.
      await Store.set('hifzPlan', {'juz': 30, 'pace': 5});
      await Store.set('hifz', {
        'memorized': {for (var s = 78; s <= 114; s++) '$s': _upTo(d.surahs[s - 1].ayahs)},
        'reviewed': {},
      });
      await t.pumpWidget(_app(HifzPlanScreen(key: UniqueKey(), now: now)));
      await _settle(t);
      expect(find.text('أتممت حفظ الجزء ٣٠. اختر هدفًا آخر.'), findsOneWidget);
      expect(find.text('لا شيء باقٍ من هذا الهدف. بارك الله لك في حفظك.'), findsOneWidget);
      expect(find.text('١٠٠٪'), findsOneWidget);
      expect(find.textContaining('إن بدأت اليوم'), findsNothing);
      expect(_errors(t), isEmpty);
      await _close(t);
    });

    testWidgets('$look: «بداية الجزء» asks ten questions', (t) async {
      SharedPreferences.setMockInitialValues({});
      C.dark = dark;
      await t.binding.setSurfaceSize(const Size(390, 2800));
      await t.pumpWidget(_app(const JuzStartScreen()));
      await _settle(t);
      expect(find.text('السؤال ١ من ١٠'), findsOneWidget);
      expect(find.textContaining('عشرة من أجزاء المصحف الثلاثين'), findsOneWidget);
      expect(_errors(t), isEmpty);
      await _close(t);
    });
  }
}

String _ar(int n) => '$n'.split('').map((c) => '٠١٢٣٤٥٦٧٨٩'[int.parse(c)]).join();
