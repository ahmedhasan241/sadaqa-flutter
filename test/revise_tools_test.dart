import 'dart:math' as math;
import 'package:flutter_localizations/flutter_localizations.dart' hide GlobalMaterialLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sadaqa_flutter/data/repo.dart';
import 'package:sadaqa_flutter/routes.dart';
import 'package:sadaqa_flutter/screens/duas.dart' show searchPlaces;
import 'package:sadaqa_flutter/screens/revise_tools.dart';
import 'package:sadaqa_flutter/screens/surah_tools.dart' show QuizPage, SurahData, SurahQuestion;
import 'package:sadaqa_flutter/services/mistakes.dart';
import 'package:sadaqa_flutter/services/store.dart';
import 'package:sadaqa_flutter/theme.dart';
import 'package:sadaqa_flutter/util/ar.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// v1.51.0: «بطاقات المراجعة», «اختبر ما قرأت» and «أخطائي».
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

const _q = SurahQuestion(ask: 'كم عدد آيات سورة الفاتحة؟', answer: '٧', options: ['٥', '٦', '٧', '٨']);

void main() {
  late SurahData d;
  late Map<String, List<FlashCard>> decks;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    d = await SurahData.load();
    final asma = await Repo.load('asma') as Map, g = await Repo.load('glossary') as Map;
    decks = {
      'names': nameCards((asma['ASMA'] as List).cast<String>(), (asma['MEANINGS'] as List).cast<String>()),
      'glossary': glossaryCards(g['TERMS'] as List, g['CATEGORIES'] as List),
      'people': peopleCards(await Repo.load('prophets') as Map, await Repo.load('sahaba') as Map),
    };
  });

  group('«بطاقات المراجعة»', () {
    test('the three decks are whole, each card with its own id', () {
      expect(decks['names'], hasLength(99));
      expect(decks['glossary'], hasLength(342));
      expect(decks['people'], hasLength(57));
      for (final deck in decks.values) {
        expect({for (final c in deck) c.id}, hasLength(deck.length));
        for (final c in deck) {
          expect([c.front, c.back, c.label].every((x) => x.trim().isNotEmpty), isTrue, reason: c.id);
        }
      }
    });

    test('the queue leaves out the cards known', () {
      final deck = decks['names']!;
      final known = {'0', '5', '98'};
      final q = flashQueue(deck, known, math.Random(1));
      expect(q, hasLength(96));
      expect(q.any((c) => known.contains(c.id)), isFalse);
      expect(flashQueue(deck, {for (final c in deck) c.id}, math.Random(1)), isEmpty);
    });
  });

  group('«اختبر ما قرأت»', () {
    final now = DateTime(2026, 12, 9, 15);
    final log = {
      '2026-12-09': [604, 603],
      '2026-12-05': [1, 2, 604],
      '2026-12-03': [50],
      '2026-12-02': [300],
    };

    test('the pages read today, and in the last seven days', () {
      expect(pagesInScope(log, now, week: false), {603, 604});
      // Seven days: from the third to the ninth.
      expect(pagesInScope(log, now, week: true), {1, 2, 50, 603, 604});
      expect(pagesInScope({}, now, week: true), isEmpty);
    });

    test('the ayahs on a page', () {
      expect([for (final (s, a) in ayahsOnPages(d, {1})) '${s.n}:$a'], [for (var a = 1; a <= 7; a++) '1:$a']);
      // The last page: الإخلاص (4), الفلق (5), الناس (6).
      final last = ayahsOnPages(d, {604});
      expect({for (final (s, _) in last) s.n}, {112, 113, 114});
      expect(last, hasLength(15));
      expect(ayahsOnPages(d, {}), isEmpty);
    });

    test('the questions stay on the pages read, a hundred times', () {
      final r = math.Random(8);
      final pages = {for (var p = 595; p <= 604; p++) p};
      final onPages = {for (final (s, _) in ayahsOnPages(d, pages)) s.short};
      var words = 0, nexts = 0;
      for (var k = 0; k < 100; k++) {
        final qs = readQuestions(d, r, pages);
        expect(qs, hasLength(10));
        expect({for (final q in qs) '${q.ask}|${q.quran}'}, hasLength(10));
        for (final q in qs) {
          expect(q.options.toSet(), hasLength(4), reason: q.ask);
          expect(q.options, contains(q.answer));
          expect(onPages.any((s) => q.ask.endsWith('من سورة $s؟')), isTrue, reason: 'surah: ${q.ask}');
        }
        words += qs.where((q) => q.ask.startsWith('ما الكلمة الناقصة')).length;
        nexts += qs.where((q) => q.ask.startsWith('ما الآية التي تأتي بعد')).length;
      }
      // Both kinds are asked, neither far more than the other (short ayahs have no word worth leaving out).
      expect(words + nexts, 1000);
      expect(words, greaterThan(300));
      expect(nexts, greaterThan(300));
      expect(readQuestions(d, r, {}), isEmpty);
      expect(readQuestions(d, r, {604}), isNotEmpty);
    });
  });

  group('«أخطائي»', () {
    test('a question is kept once, newest first, and the list is capped', () async {
      SharedPreferences.setMockInitialValues({});
      await Mistakes.add(_q.toJson('اختبار السور'));
      await Mistakes.add(const SurahQuestion(ask: 'آخر', answer: 'ب', options: ['أ', 'ب', 'ج', 'د']).toJson('اختبار'));
      await Mistakes.add(_q.toJson('اختبار السور'));
      var all = await Mistakes.all();
      expect([for (final m in all) m['ask']], [_q.ask, 'آخر']);
      for (var i = 0; i < Mistakes.keep + 5; i++) {
        await Mistakes.add(SurahQuestion(ask: 'سؤال $i', answer: 'ب', options: const ['أ', 'ب', 'ج', 'د']).toJson('اختبار'));
      }
      all = await Mistakes.all();
      expect(all, hasLength(Mistakes.keep));
      expect(all.first['ask'], 'سؤال ${Mistakes.keep + 4}');
      await Mistakes.remove(all.first);
      expect(await Mistakes.all(), hasLength(Mistakes.keep - 1));
      await Mistakes.clear();
      expect(await Mistakes.all(), isEmpty);
    });

    test('a question comes back from the store as it went in', () {
      const q = SurahQuestion(ask: 'س', answer: 'ب', options: ['أ', 'ب', 'ج', 'د'], quran: 'نص', note: 'ملاحظة', quranOptions: true, wrapOptions: true);
      final back = SurahQuestion.fromJson(q.toJson('عنوان'));
      expect([back.ask, back.answer, back.quran, back.note, back.quranOptions, back.wrapOptions], [q.ask, q.answer, q.quran, q.note, true, true]);
      expect(back.options, q.options);
      expect(q.toJson('عنوان')['t'], 'عنوان');
    });
  });

  test('the three screens have routes and search entries', () {
    for (final p in ['/flashcards', '/read-quiz', '/mistakes']) {
      expect(routeFor(p), isNotNull, reason: p);
      expect(searchPlaces.where((x) => x.$4 == p), hasLength(1), reason: p);
    }
  });

  for (final dark in [false, true]) {
    final look = dark ? 'dark' : 'light';

    testWidgets('$look: «بطاقات المراجعة» turns a card and keeps what is known', (t) async {
      SharedPreferences.setMockInitialValues({});
      C.dark = dark;
      await t.binding.setSurfaceSize(const Size(390, 2400));
      await t.pumpWidget(_app(FlashcardsScreen(random: math.Random(2))));
      await _settle(t);
      final state = t.state<FlashcardsScreenState>(find.byType(FlashcardsScreen));
      final first = state.queue.first;
      expect(find.text(first.front), findsOneWidget);
      expect(find.text(first.back), findsNothing);
      await t.tap(find.text('اقلب البطاقة'));
      await _settle(t);
      expect(find.text(first.back), findsOneWidget);
      await t.tap(find.text('أراجعها لاحقًا'));
      await _settle(t);
      expect(state.queue.last, first);
      expect(state.queue, hasLength(99));
      final second = state.queue.first;
      await t.tap(find.text(second.front));
      await _settle(t);
      await t.tap(find.text('أعرفها'));
      await _settle(t);
      expect((await Store.get<Map>('flashKnown', {}))['names'], [second.id]);
      expect(state.queue, hasLength(98));
      await t.tap(find.text('المصطلحات'));
      await _settle(t);
      expect(state.queue, hasLength(342));
      expect(await Store.get<String>('flashDeck', ''), 'glossary');
      await t.ensureVisible(find.text('الأسماء الحسنى'));
      await t.pump();
      await t.tap(find.text('الأسماء الحسنى'));
      await _settle(t);
      await t.tap(find.text('ابدأ من جديد'));
      await _settle(t);
      expect(state.queue, hasLength(99));
      expect(_errors(t), isEmpty);
      await _close(t);
    });

    testWidgets('$look: «اختبر ما قرأت» asks only once pages are read', (t) async {
      SharedPreferences.setMockInitialValues({});
      C.dark = dark;
      await t.binding.setSurfaceSize(const Size(390, 2800));
      await t.pumpWidget(_app(const ReadQuizScreen()));
      await _settle(t);
      expect(find.textContaining('لم تُسجَّل صفحات قرأتها اليوم'), findsOneWidget);
      expect(find.text('افتح المصحف'), findsOneWidget);
      expect(_errors(t), isEmpty);
      await _close(t);

      final now = DateTime.now();
      await Store.set('pagesRead', {
        dateKey(now): [603, 604],
        dateKey(DateTime(now.year, now.month, now.day - 3)): [600, 601, 602],
      });
      await t.pumpWidget(_app(const ReadQuizScreen()));
      await _settle(t);
      expect(find.textContaining('السؤال ١ من'), findsOneWidget);
      expect(find.text('الأسئلة من صفحتين قرأتها اليوم.'), findsOneWidget);
      await t.tap(find.text('آخر ٧ أيام'));
      await _settle(t);
      expect(find.text('الأسئلة من ٥ صفحات قرأتها في آخر ٧ أيام.'), findsOneWidget);
      expect(await Store.get<bool>('readQuizWeek', false), isTrue);
      expect(_errors(t), isEmpty);
      await _close(t);
    });

    testWidgets('$look: a wrong answer goes to «أخطائي», a right one in its review takes it out', (t) async {
      SharedPreferences.setMockInitialValues({});
      C.dark = dark;
      await t.binding.setSurfaceSize(const Size(390, 2400));
      await t.pumpWidget(_app(QuizPage(title: 'اختبار السور', bestKey: 'testBest', make: (_) => [_q])));
      await _settle(t);
      await t.tap(find.text('٥'));
      await _settle(t);
      expect([for (final m in await Mistakes.all()) '${m['t']}: ${m['ask']}'], ['اختبار السور: ${_q.ask}']);
      expect(_errors(t), isEmpty);
      await _close(t);

      await t.pumpWidget(_app(const MistakesScreen()));
      await _settle(t);
      expect(find.text(_q.ask), findsOneWidget);
      expect(find.text('اختبار السور'), findsOneWidget);
      expect(find.text('٧'), findsOneWidget);
      await t.tap(find.text('اختبرني فيها'));
      await _settle(t);
      expect(find.text('السؤال ١ من ١'), findsOneWidget);
      // A wrong answer in the review does not add it again, a right one drops it.
      await t.tap(find.text('٧'));
      await _settle(t);
      expect(await Mistakes.all(), isEmpty);
      t.state<NavigatorState>(find.byType(Navigator)).pop();
      await _settle(t);
      expect(find.textContaining('لا أسئلة محفوظة'), findsOneWidget);
      expect(_errors(t), isEmpty);
      await _close(t);
    });
  }
}
