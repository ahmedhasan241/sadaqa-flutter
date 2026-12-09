import 'dart:math' as math;
import 'package:flutter_localizations/flutter_localizations.dart' hide GlobalMaterialLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sadaqa_flutter/data/repo.dart';
import 'package:sadaqa_flutter/routes.dart';
import 'package:sadaqa_flutter/screens/ayat_topics.dart' show ayatTopicBooks, topicItems;
import 'package:sadaqa_flutter/screens/duas.dart' show searchPlaces;
import 'package:sadaqa_flutter/screens/progress_tools.dart';
import 'package:sadaqa_flutter/screens/record_tools.dart' show quizEntries;
import 'package:sadaqa_flutter/screens/study_tools.dart' show people;
import 'package:sadaqa_flutter/screens/surah_tools.dart' show SurahData;
import 'package:sadaqa_flutter/services/store.dart';
import 'package:sadaqa_flutter/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// v1.51.0: «الاختبار المنوّع», «اختبر سورة» and «تقدّمي في القراءة».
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

SetProgress _p(String title, int read, int total) => (title: title, route: '/x', icon: Icons.book, total: total, read: read);

void main() {
  late SurahData d;
  late MixedData m;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    d = await SurahData.load();
    final asma = await Repo.load('asma') as Map, g = await Repo.load('glossary') as Map;
    m = (
      d: d,
      names: (asma['ASMA'] as List).cast<String>(),
      meanings: (asma['MEANINGS'] as List).cast<String>(),
      evidence: (asma['EVIDENCE'] as List?) ?? const [],
      terms: g['TERMS'] as List,
      cats: g['CATEGORIES'] as List,
      prophets: people(await Repo.load('prophets') as Map, 'prophets'),
      sahaba: people(await Repo.load('sahaba') as Map, 'sahaba'),
    );
  });

  test('«الاختبار المنوّع»: ten sound questions, a hundred times', () {
    expect(mixedShare.reduce((a, b) => a + b), 10);
    final r = math.Random(4);
    final first = <String>{};
    for (var k = 0; k < 100; k++) {
      final qs = mixedQuestions(m, r);
      expect(qs, hasLength(10));
      expect({for (final q in qs) '${q.ask}|${q.quran}|${q.answer}'}, hasLength(10));
      for (final q in qs) {
        expect(q.options, contains(q.answer), reason: q.ask);
        expect(q.options.toSet(), hasLength(q.options.length), reason: q.ask);
        expect(q.options.length, greaterThanOrEqualTo(3), reason: q.ask);
      }
      // Both ayah questions are there, from the last juz'.
      expect(qs.where((q) => q.ask.startsWith('ما الكلمة الناقصة')), hasLength(1));
      expect(qs.where((q) => q.ask.startsWith('ما الآية التي تأتي بعد')), hasLength(1));
      first.add(qs.first.ask);
    }
    // The order is mixed: the first question is not always of the same quiz.
    expect(first.length, greaterThan(10));
  });

  group('«اختبر سورة»', () {
    test('every surah gives questions, all of them about it', () {
      final r = math.Random(6);
      for (final s in d.surahs) {
        final qs = surahTestQuestions(d, r, s);
        expect(qs, isNotEmpty, reason: s.name);
        expect(qs.length, lessThanOrEqualTo(10));
        expect({for (final q in qs) '${q.ask}|${q.quran}'}, hasLength(qs.length), reason: s.name);
        for (final q in qs) {
          expect(q.ask.endsWith('من سورة ${s.short}؟'), isTrue, reason: '${s.name}: ${q.ask}');
          expect(q.options, contains(q.answer));
          expect(q.options.toSet(), hasLength(4), reason: q.ask);
        }
      }
    });

    test('a long surah gives ten, of both kinds', () {
      final r = math.Random(7);
      for (final n in [2, 18, 36, 67, 78]) {
        final qs = surahTestQuestions(d, r, d.surahs[n - 1]);
        expect(qs, hasLength(10), reason: '$n');
        expect(qs.any((q) => q.ask.startsWith('ما الكلمة الناقصة')), isTrue);
        expect(qs.any((q) => q.ask.startsWith('ما الآية التي تأتي بعد')), isTrue);
      }
    });
  });

  group('«تقدّمي في القراءة»', () {
    test('only ids still in the data are counted, each once', () {
      expect(readCount(['a', 'b', 'c'], ['a', 'c', 'gone', 'a']), 2);
      expect(readCount([1, 2, 3], ['1', 3]), 2);
      expect(readCount(['a'], []), 0);
      expect(readCount([], ['a']), 0);
    });

    test('what to go on with', () {
      // Begun and not finished: the one with the least left.
      expect(nextUp([_p('أ', 0, 10), _p('ب', 3, 30), _p('ج', 8, 10), _p('د', 5, 5)])!.title, 'ج');
      // Nothing begun: the first not finished.
      expect(nextUp([_p('أ', 4, 4), _p('ب', 0, 30), _p('ج', 0, 10)])!.title, 'ب');
      expect(nextUp([_p('أ', 4, 4), _p('ب', 30, 30)]), isNull);
      expect(nextUp([]), isNull);
    });

    test('every set names a list with ids, a route and a search entry', () async {
      final totals = <String, int>{};
      for (final s in readSets) {
        final list = ((await Repo.load(s.file) as Map)[s.listKey] as List).cast<Map>();
        expect(list, isNotEmpty, reason: s.file);
        expect({for (final it in list) '${it['id']}'}, hasLength(list.length), reason: s.file);
        expect(routeFor(s.route), isNotNull, reason: s.route);
        expect(searchPlaces.where((x) => x.$4 == s.route && x.$1 == s.title), hasLength(1), reason: s.title);
        totals[s.readKey] = list.length;
      }
      expect(totals, {'prophetsRead': 25, 'sahabaRead': 32, 'qStoriesRead': 20, 'sunnahStoriesRead': 34, 'shamailRead': 14, 'tajweedRead': 31});
      expect({for (final s in readSets) s.readKey}, hasLength(readSets.length));
      expect(routeFor('/quran-topics'), isNotNull);
    });
  });

  test('the three screens have routes and search entries, the two quizzes are in «اختباراتي»', () {
    for (final p in ['/mixed-quiz', '/surah-test', '/reading-progress']) {
      expect(routeFor(p), isNotNull, reason: p);
      expect(searchPlaces.where((x) => x.$4 == p), hasLength(1), reason: p);
    }
    expect(quizEntries.where((q) => q.route == '/mixed-quiz' || q.route == '/surah-test'), hasLength(2));
    expect({for (final q in quizEntries) q.route}, hasLength(quizEntries.length));
  });

  for (final dark in [false, true]) {
    final look = dark ? 'dark' : 'light';

    testWidgets('$look: «الاختبار المنوّع» asks ten', (t) async {
      SharedPreferences.setMockInitialValues({});
      C.dark = dark;
      await t.binding.setSurfaceSize(const Size(390, 2800));
      await t.pumpWidget(_app(const MixedQuizScreen()));
      await _settle(t);
      expect(find.text('السؤال ١ من ١٠'), findsOneWidget);
      expect(find.textContaining('عشرة أسئلة من اختبارات التطبيق'), findsOneWidget);
      expect(_errors(t), isEmpty);
      await _close(t);
    });

    testWidgets('$look: «اختبر سورة» moves between surahs and remembers the last', (t) async {
      SharedPreferences.setMockInitialValues({});
      C.dark = dark;
      await t.binding.setSurfaceSize(const Size(390, 3000));
      await t.pumpWidget(_app(const SurahTestScreen()));
      await _settle(t);
      final naba = d.surahs[77], next = d.surahs[78], prev = d.surahs[76];
      expect(find.textContaining('الأسئلة من سورة ${naba.short}'), findsOneWidget);
      expect(find.text('السؤال ١ من ١٠'), findsOneWidget);
      expect(find.text(prev.short), findsOneWidget);
      await t.tap(find.text(next.short));
      await _settle(t);
      expect(find.textContaining('الأسئلة من سورة ${next.short}'), findsOneWidget);
      expect(await Store.get<int>('surahTestSurah', 0), 79);
      // The list of surahs.
      await t.tap(find.text('اختر سورة'));
      await _settle(t);
      expect(find.text(d.surahs[0].name), findsOneWidget);
      await t.tap(find.text(d.surahs[1].name));
      await _settle(t);
      expect(find.textContaining('الأسئلة من سورة ${d.surahs[1].short}'), findsOneWidget);
      expect(await Store.get<int>('surahTestSurah', 0), 2);
      expect(_errors(t), isEmpty);
      await _close(t);

      // Opened on a surah from its card: the last surah has no next.
      await t.pumpWidget(_app(const SurahTestScreen(surah: 114)));
      await _settle(t);
      expect(find.textContaining('الأسئلة من سورة ${d.surahs[113].short}'), findsOneWidget);
      expect(find.text('السورة التالية'), findsNothing);
      expect(find.text('السورة السابقة'), findsOneWidget);
      expect(await Store.get<int>('surahTestSurah', 0), 114);
      expect(_errors(t), isEmpty);
      await _close(t);
    });

    testWidgets('$look: «تقدّمي في القراءة» counts what is read', (t) async {
      SharedPreferences.setMockInitialValues({});
      C.dark = dark;
      await t.binding.setSurfaceSize(const Size(390, 2800));
      await t.pumpWidget(_app(const ReadingProgressScreen()));
      await _settle(t);
      expect(find.text('ابدأ من هنا'), findsOneWidget);
      expect(find.text('قرأت ٠ من ٢٥'), findsOneWidget);
      expect(find.text('موضوعات القرآن'), findsOneWidget);
      expect(_errors(t), isEmpty);
      await _close(t);

      final shamail = [for (final c in ((await Repo.load('shamail') as Map)['chapters'] as List)) (c as Map)['id']];
      final amthal = [for (final it in topicItems(await Repo.load(ayatTopicBooks.first.data) as Map)) it['id']];
      await Store.set('prophetsRead', ['adam', 'nuh', 'gone']);
      await Store.set('shamailRead', shamail);
      await Store.set('tajweedRead', ['tajweed']);
      await Store.set(ayatTopicBooks.first.readKey, amthal.take(3).toList());
      await t.pumpWidget(_app(const ReadingProgressScreen()));
      await _settle(t);
      expect(find.text('قرأت ٢ من ٢٥'), findsOneWidget);
      expect(find.text('أتممتها: ١٤ من ١٤'), findsOneWidget);
      expect(find.text('قرأت ١ من ٣١'), findsOneWidget);
      expect(find.textContaining('قرأت ٣ من'), findsOneWidget);
      // Of the sets begun, the prophets' stories have the least left.
      expect(find.text('الأقرب إلى الإتمام'), findsOneWidget);
      expect(find.text('باقٍ منها ٢٣ من ٢٥'), findsOneWidget);
      expect(find.text('قصص الأنبياء'), findsNWidgets(2));
      expect(_errors(t), isEmpty);
      await _close(t);
    });
  }
}
