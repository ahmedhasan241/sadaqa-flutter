import 'dart:math' as math;
import 'package:flutter_localizations/flutter_localizations.dart' hide GlobalMaterialLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sadaqa_flutter/routes.dart';
import 'package:sadaqa_flutter/screens/duas.dart' show searchPlaces;
import 'package:sadaqa_flutter/screens/game_tools.dart';
import 'package:sadaqa_flutter/screens/progress_tools.dart' show MixedData, loadMixedData;
import 'package:sadaqa_flutter/screens/record_tools.dart' show quizEntries;
import 'package:sadaqa_flutter/services/mistakes.dart';
import 'package:sadaqa_flutter/services/store.dart';
import 'package:sadaqa_flutter/theme.dart';
import 'package:sadaqa_flutter/util/ar.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// v1.51.0: «صح أم خطأ», «سباق الدقيقة» and «رتّب السور».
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
  late MixedData m;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    m = await loadMixedData();
  });

  group('«صح أم خطأ»', () {
    test('a statement is true exactly when it puts the answer forward', () {
      final r = math.Random(11);
      var yes = 0, all = 0;
      for (var k = 0; k < 60; k++) {
        final sources = claimSources(m, r, glossary: true);
        expect(sources, hasLength(10));
        for (final q in sources) {
          // The answer put forward is drawn in plain type, so the source must not be one with mushaf options.
          expect(q.quranOptions, isFalse, reason: q.ask);
          final c = claimOf(q, r);
          expect(c.from, same(q));
          expect(c.shown.options, [sayTrue, sayFalse]);
          expect(q.options, contains(c.shown.claim));
          expect(c.shown.answer, c.shown.claim == q.answer ? sayTrue : sayFalse, reason: q.ask);
          expect(c.shown.ask, q.ask);
          expect(c.shown.quran, q.quran);
          if (c.shown.answer == sayFalse) expect(c.shown.note, 'الصحيح: ${q.answer}');
          if (c.shown.answer == sayTrue) yes++;
          all++;
        }
      }
      // True and false come up about as often as each other.
      expect(yes / all, inInclusiveRange(0.4, 0.6));
    });

    test('the race has many sources and none from the glossary', () {
      final r = math.Random(12);
      final terms = {for (final t in m.terms) '${(t as Map)['t']}'};
      for (var k = 0; k < 20; k++) {
        final sources = claimSources(m, r, glossary: false);
        expect(sources.length, greaterThanOrEqualTo(35));
        for (final q in sources) {
          expect(q.quranOptions, isFalse);
          expect(q.ask.startsWith('ما معنى «') && terms.any((t) => q.ask == 'ما معنى «$t»؟'), isFalse, reason: q.ask);
        }
      }
    });
  });

  test('«رتّب السور»: four different surahs in the mushaf\'s order, three hundred times', () {
    final r = math.Random(13);
    final firsts = <int>{};
    for (var k = 0; k < 300; k++) {
      final run = pickSurahs(m.d.surahs, r);
      expect(run, hasLength(4));
      for (var i = 1; i < run.length; i++) {
        expect(run[i].n, greaterThan(run[i - 1].n));
      }
      firsts.add(run.first.n);
    }
    expect(firsts.length, greaterThan(20));
  });

  test('the three screens have routes and search entries, and are in «اختباراتي»', () {
    for (final p in ['/true-false', '/minute-race', '/surah-order']) {
      expect(routeFor(p), isNotNull, reason: p);
      expect(searchPlaces.where((x) => x.$4 == p), hasLength(1), reason: p);
      expect(quizEntries.where((q) => q.route == p), hasLength(1), reason: p);
    }
    expect({for (final q in quizEntries) q.route}, hasLength(quizEntries.length));
    expect({for (final q in quizEntries) for (final k in q.keys) k}, hasLength([for (final q in quizEntries) ...q.keys].length));
  });

  for (final dark in [false, true]) {
    final look = dark ? 'dark' : 'light';

    testWidgets('$look: «صح أم خطأ» keeps the question behind a statement judged wrongly', (t) async {
      SharedPreferences.setMockInitialValues({});
      C.dark = dark;
      await t.binding.setSurfaceSize(const Size(390, 2800));
      await t.pumpWidget(_app(const TrueFalseScreen()));
      await _settle(t);
      expect(find.text('السؤال ١ من ١٠'), findsOneWidget);
      expect(find.text('الجواب المعروض'), findsOneWidget);
      // One round saying «صح» to all, one saying «خطأ» to all: some judgement is wrong unless the first round
      // was all true and the second all false.
      for (final say in [sayTrue, sayFalse]) {
        for (var i = 0; i < 10; i++) {
          await t.tap(find.text(say));
          await _settle(t);
          await t.tap(find.text(i == 9 ? 'النتيجة' : 'السؤال التالي'));
          await _settle(t);
        }
        expect(find.textContaining('من ١٠'), findsOneWidget);
        if (say == sayTrue) {
          await t.tap(find.text('اختبار جديد'));
          await _settle(t);
        }
      }
      final kept = await Mistakes.all();
      expect(kept, isNotEmpty);
      for (final k in kept) {
        expect(k['t'], 'صح أم خطأ');
        expect((k['options'] as List).length, greaterThanOrEqualTo(3));
        expect(k['options'], contains(k['answer']));
        expect([sayTrue, sayFalse], isNot(contains(k['answer'])));
      }
      expect(await Store.get<int>('trueFalseBest', 0), greaterThan(0));
      expect(_errors(t), isEmpty);
      await _close(t);
    });

    testWidgets('$look: «سباق الدقيقة» counts until the time is up', (t) async {
      SharedPreferences.setMockInitialValues({});
      C.dark = dark;
      await t.binding.setSurfaceSize(const Size(390, 2800));
      await t.pumpWidget(_app(MinuteRaceScreen(seconds: 5, random: math.Random(3))));
      await _settle(t);
      final state = t.state<MinuteRaceScreenState>(find.byType(MinuteRaceScreen));
      expect(state.running, isFalse);
      await t.tap(find.text('ابدأ'));
      await t.pump();
      expect(state.running, isTrue);
      expect(find.text('باقٍ ٥ ث'), findsOneWidget);
      // Two right judgements, then a wrong one.
      for (final right in [true, true, false]) {
        final a = state.now!.shown.answer;
        await t.tap(find.text(right ? a : (a == sayTrue ? sayFalse : sayTrue)));
        await t.pump();
      }
      expect([state.score, state.answered, state.wrongs.length], [2, 3, 1]);
      expect(find.text('إجابتك السابقة خطأ'), findsOneWidget);
      expect(find.text('صحيح: ٢'), findsOneWidget);
      final missed = state.wrongs.single.from;
      for (var s = 0; s < 5; s++) {
        await t.pump(const Duration(seconds: 1));
      }
      expect(state.over, isTrue);
      expect(find.text('٢ من ٣'), findsOneWidget);
      expect(find.text('ما أخطأت فيه'), findsOneWidget);
      final judgedTrue = state.wrongs.single.shown.claim != missed.answer;
      expect(find.text(judgedTrue ? 'الصحيح: ${missed.answer}' : 'الجواب المعروض صحيح: ${missed.answer}'), findsOneWidget);
      expect(await Store.get<int>('minuteRaceBest', 0), 2);
      expect([for (final k in await Mistakes.all()) '${k['t']}|${k['ask']}'], ['سباق الدقيقة|${missed.ask}']);
      // A judgement after the time is up does not count.
      state.judge(sayTrue);
      expect(state.answered, 3);
      await t.tap(find.text('سباق جديد'));
      await t.pump();
      expect([state.running, state.score, state.answered, state.left], [true, 0, 0, 5]);
      expect(_errors(t), isEmpty);
      await _close(t);
    });

    testWidgets('$look: «رتّب السور» counts a round without a mistake', (t) async {
      SharedPreferences.setMockInitialValues({});
      C.dark = dark;
      await t.binding.setSurfaceSize(const Size(390, 2400));
      await t.pumpWidget(_app(SurahOrderScreen(random: math.Random(5))));
      await _settle(t);
      final state = t.state<SurahOrderScreenState>(find.byType(SurahOrderScreen));
      expect(state.run, hasLength(4));
      // The second surah first: a mistake.
      await t.tap(find.text(state.run[1].name));
      await _settle(t);
      expect(state.mistakes, 1);
      expect(find.text('الأخطاء: ١'), findsOneWidget);
      for (final s in [...state.run]) {
        await t.tap(find.text(s.name));
        await _settle(t);
      }
      expect(find.text('الترتيب الصحيح'), findsOneWidget);
      for (final s in state.run) {
        expect(find.text('السورة رقم ${toAr(s.n)} في المصحف'), findsOneWidget);
      }
      expect([state.rounds, state.streak, state.best], [1, 0, 0]);
      await t.tap(find.text('جولة جديدة'));
      await _settle(t);
      for (final s in [...state.run]) {
        await t.tap(find.text(s.name));
        await _settle(t);
      }
      expect([state.rounds, state.streak, state.best], [2, 1, 1]);
      expect(await Store.get<int>('surahOrderBest', 0), 1);
      expect(find.text('أحسنت! رتّبتها بلا خطأ.'), findsOneWidget);
      expect(_errors(t), isEmpty);
      await _close(t);
    });
  }
}
