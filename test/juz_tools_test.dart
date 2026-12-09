import 'dart:math' as math;
import 'package:flutter_localizations/flutter_localizations.dart' hide GlobalMaterialLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sadaqa_flutter/routes.dart';
import 'package:sadaqa_flutter/screens/duas.dart' show searchPlaces;
import 'package:sadaqa_flutter/screens/juz_tools.dart';
import 'package:sadaqa_flutter/screens/record_tools.dart' show quizEntries;
import 'package:sadaqa_flutter/screens/surah_tools.dart' show SurahData;
import 'package:sadaqa_flutter/services/store.dart';
import 'package:sadaqa_flutter/theme.dart';
import 'package:sadaqa_flutter/util/ar.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// v1.51.0: «اختبر جزءًا», «في أي جزء؟» and «أين أخطئ؟».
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

Map<String, dynamic> _mistake(String title, int i) => {'t': title, 'ask': 'سؤال $title $i', 'quran': null, 'answer': 'أ', 'options': ['أ', 'ب', 'ج', 'د'], 'note': null, 'qo': false, 'wo': false};

void main() {
  late SurahData d;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    // The screens read the mushaf in the widget tests' fake time: load it here first, in real time.
    d = await SurahData.load();
  });

  group('«اختبر جزءًا»', () {
    test('the thirty juz\' hold every ayah once, each in its own juz\'', () {
      var total = 0;
      for (var j = 1; j <= 30; j++) {
        final ayahs = juzAyahs(d, j);
        total += ayahs.length;
        for (final (s, a) in ayahs) {
          expect(d.juzOf(s.n, a), j, reason: '${s.n}:$a');
        }
      }
      expect(total, 6236);
      // The first ends before «سَيَقُولُ ٱلسُّفَهَآءُ» (2:142); the last is from An-Naba' to An-Nas.
      final first = juzAyahs(d, 1), last = juzAyahs(d, 30);
      expect((first.length, first.first.$1.n, first.first.$2, first.last.$1.n, first.last.$2), (148, 1, 1, 2, 141));
      expect((last.length, last.first.$1.n, last.first.$2, last.last.$1.n, last.last.$2), (564, 78, 1, 114, 6));
    });

    test('ten sound questions from every juz\'', () {
      final r = math.Random(51);
      for (var j = 1; j <= 30; j++) {
        final qs = juzTestQuestions(d, r, j);
        expect(qs, hasLength(10), reason: 'juz $j');
        for (final q in qs) {
          expect(q.options, contains(q.answer), reason: 'juz $j: ${q.ask}');
          expect(q.options.toSet(), hasLength(q.options.length));
        }
      }
    });
  });

  group('«في أي جزء؟»', () {
    test('the ayahs shown are of a fitting length and come once in the mushaf', () {
      final pool = whichJuzPool(d);
      expect(pool.length, greaterThan(2000));
      final texts = [for (final (s, a) in pool) d.ayah(s.n, a)!.$2];
      expect(texts.toSet(), hasLength(texts.length));
      for (final t in texts) {
        expect(t.length, inInclusiveRange(whichJuzShortest, whichJuzLongest));
      }
      // «وَيَقُولُونَ مَتَىٰ هَٰذَا ٱلْوَعْدُ إِن كُنتُمْ صَٰدِقِينَ» is in six juz': never asked.
      expect(d.ayah(10, 48)!.$2, d.ayah(67, 25)!.$2);
      expect(pool.where((x) => (x.$1.n == 10 && x.$2 == 48) || (x.$1.n == 67 && x.$2 == 25)), isEmpty);
      // Every juz' has ayahs to ask about.
      expect({for (final (s, a) in pool) d.juzOf(s.n, a)}, hasLength(30));
    });

    test('four juz\' near each other, in order, the answer among them', () {
      final r = math.Random(52);
      for (var round = 0; round < 300; round++) {
        final answer = 1 + r.nextInt(30);
        final c = juzChoices(answer, r);
        expect(c.toSet(), hasLength(4));
        expect(c, contains(answer));
        expect(c, [...c]..sort());
        for (final j in c) {
          expect(j, inInclusiveRange(1, 30));
          expect((j - answer).abs(), lessThanOrEqualTo(4));
        }
      }
    });

    test('ten questions, each with the juz\' of its ayah', () {
      final r = math.Random(53);
      for (var round = 0; round < 20; round++) {
        final qs = whichJuzQuestions(d, r);
        expect(qs, hasLength(10));
        expect({for (final q in qs) q.quran}, hasLength(10));
        for (final q in qs) {
          expect(q.options, hasLength(4));
          expect(q.options, contains(q.answer));
        }
      }
      // Ayat al-Kursi is in the third juz', on page 42.
      final q = whichJuzQuestions(d, r, pool: [(d.surahs[1], 255)]).single;
      expect((q.ask, q.answer, q.note), ('في أي جزء هذه الآية؟', 'الجزء ٣', '${d.surahs[1].short}، آية ٢٥٥، ص ٤٢'));
      expect(q.quran, d.ayah(2, 255)!.$2);
    });
  });

  test('«أين أخطئ؟»: the mistakes by quiz, the most first', () {
    final g = mistakeGroups([
      _mistake('مَن هو؟', 1),
      for (var i = 0; i < 3; i++) _mistake('الكلمة الناقصة', i),
      _mistake('اختبار قديم', 1),
      {'ask': 'بلا عنوان'},
    ]);
    expect([for (final x in g) x.title], ['الكلمة الناقصة', 'اختبار قديم', 'مَن هو؟']);
    expect([for (final x in g) x.count], [3, 1, 1]);
    expect([for (final x in g) x.route], ['/missing-word', null, '/who-is']);
    expect(mistakeGroups([]), isEmpty);
  });

  test('the three screens have routes and search entries; the quizzes are in «اختباراتي»', () {
    for (final p in ['/juz-test', '/which-juz', '/mistake-map']) {
      expect(routeFor(p), isNotNull, reason: p);
      expect(searchPlaces.where((x) => x.$4 == p), hasLength(1), reason: p);
    }
    for (final p in ['/juz-test', '/which-juz']) {
      expect(quizEntries.where((q) => q.route == p), hasLength(1), reason: p);
    }
    expect({for (final q in quizEntries) q.route}, hasLength(quizEntries.length));
    expect({for (final q in quizEntries) q.title}, hasLength(quizEntries.length));
  });

  for (final dark in [false, true]) {
    final look = dark ? 'dark' : 'light';

    testWidgets('$look: «اختبر جزءًا» moves between the juz\' and remembers the one picked', (t) async {
      SharedPreferences.setMockInitialValues({});
      C.dark = dark;
      await t.binding.setSurfaceSize(const Size(390, 2800));
      await t.pumpWidget(_app(const JuzTestScreen()));
      await _settle(t);
      final state = t.state<JuzTestScreenState>(find.byType(JuzTestScreen));
      expect(state.n, 30);
      expect(find.text('السؤال ١ من ١٠'), findsOneWidget);
      expect(find.textContaining('الأسئلة من الجزء ٣٠، ويبدأ من سورة ${d.surahs[77].short}، آية ١'), findsOneWidget);
      // The last juz' has none after it.
      expect(find.text('الجزء التالي'), findsNothing);
      await t.tap(find.text('الجزء ٢٩'));
      await _settle(t);
      expect(state.n, 29);
      expect(await Store.get<num>('juzTestJuz', 0), 29);
      expect(find.text('الجزء ٣٠'), findsOneWidget);
      expect(find.text('الجزء ٢٨'), findsOneWidget);
      expect(find.textContaining('الأسئلة من الجزء ٢٩، ويبدأ من سورة ${d.surahs[66].short}، آية ١'), findsOneWidget);
      expect(find.text('السؤال ١ من ١٠'), findsOneWidget);
      expect(_errors(t), isEmpty);
      // It opens on the juz' asked for; the first has none before it.
      await t.pumpWidget(_app(JuzTestScreen(key: UniqueKey(), juz: 1)));
      await _settle(t);
      expect(t.state<JuzTestScreenState>(find.byType(JuzTestScreen)).n, 1);
      expect(find.text('الجزء السابق'), findsNothing);
      expect(find.text('الجزء ٢'), findsOneWidget);
      expect(_errors(t), isEmpty);
      await _close(t);
    });

    testWidgets('$look: «في أي جزء؟» shows an ayah and four juz\'', (t) async {
      SharedPreferences.setMockInitialValues({});
      C.dark = dark;
      await t.binding.setSurfaceSize(const Size(390, 2800));
      await t.pumpWidget(_app(const WhichJuzScreen()));
      await _settle(t);
      expect(find.text('في أي جزء هذه الآية؟'), findsOneWidget);
      expect(find.text('السؤال ١ من ١٠'), findsOneWidget);
      final options = find.textContaining(RegExp('^الجزء [٠-٩]+\$'));
      expect(options, findsNWidgets(4));
      await t.tap(options.first);
      await _settle(t);
      // The note says where the ayah is.
      expect(find.textContaining(RegExp('، آية [٠-٩]+، ص [٠-٩]+')), findsOneWidget);
      expect(_errors(t), isEmpty);
      await _close(t);
    });

    testWidgets('$look: «أين أخطئ؟» counts the mistakes by quiz and opens the quiz', (t) async {
      SharedPreferences.setMockInitialValues({});
      C.dark = dark;
      await t.binding.setSurfaceSize(const Size(390, 2800));
      await t.pumpWidget(_app(MistakeMapScreen(key: UniqueKey())));
      await _settle(t);
      expect(find.text('لا أخطاء محفوظة الآن. ما تخطئ فيه في الاختبارات يظهر هنا.'), findsOneWidget);
      expect(find.text('راجع أخطائي'), findsNothing);
      expect(_errors(t), isEmpty);
      await Store.set('quizMistakes', [
        _mistake('مَن هو؟', 1),
        for (var i = 0; i < 3; i++) _mistake('اختبر جزءًا', i),
        _mistake('اختبار قديم', 1),
      ]);
      await t.pumpWidget(_app(MistakeMapScreen(key: UniqueKey())));
      await _settle(t);
      expect(find.text('أكثر أخطائك المحفوظة في «اختبر جزءًا».'), findsOneWidget);
      expect(find.textContaining('${toAr(5)} خطأ محفوظ'), findsOneWidget);
      expect(find.text('٣'), findsOneWidget);
      expect(find.text('١'), findsNWidgets(2));
      expect(find.text('راجع أخطائي'), findsOneWidget);
      // A quiz that is no longer in «اختباراتي» has no arrow.
      expect(find.byIcon(Icons.chevron_left_rounded), findsNWidgets(2));
      await t.tap(find.text('اختبر جزءًا'));
      await _settle(t);
      expect(find.byType(JuzTestScreen), findsOneWidget);
      expect(_errors(t), isEmpty);
      await _close(t);
    });
  }
}
