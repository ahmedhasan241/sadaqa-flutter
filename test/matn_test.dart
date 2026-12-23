import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart' hide GlobalMaterialLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sadaqa_flutter/routes.dart';
import 'package:sadaqa_flutter/screens/duas.dart' show searchPlaces;
import 'package:sadaqa_flutter/screens/matn.dart';
import 'package:sadaqa_flutter/theme.dart';
import 'package:sadaqa_flutter/widgets/feature_glyph.dart';
import 'package:shared_preferences/shared_preferences.dart';

String ar(int n) => '$n'.replaceAllMapped(RegExp(r'\d'), (m) => '٠١٢٣٤٥٦٧٨٩'[int.parse(m[0]!)]);

/// v1.63 «المتون المشروحة»: texts with Sheikh Ibn Uthaymeen's audio explanations, «النونية» first.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const ch = MethodChannel('com.ryanheise.just_audio.methods');
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(ch, (_) async => {});
  final index = (jsonDecode(File('assets/data/mutun.json').readAsStringSync()) as List).cast<Map>();
  final raw = {for (final m in index) m['id']: File('assets/data/matn_${m['id']}.json').readAsStringSync()};
  final data = {for (final e in raw.entries) e.key: jsonDecode(e.value) as Map};
  final nuniyya = data['nuniyya']!;
  final verses = (nuniyya['units'] as List).cast<List>();
  final lessons = ((nuniyya['explanations'] as List).first['lessons'] as List).cast<Map>();
  // Read outside the test clock: the files are decoded on another isolate.
  setUpAll(() async {
    await Matn.loadAll();
  });

  test('the app and the website carry the same texts, and the list says what each file holds', () {
    expect(File('../sadaqa/public/data/mutun.json').readAsStringSync(), File('assets/data/mutun.json').readAsStringSync());
    for (final m in index) {
      final id = m['id'];
      expect(File('../sadaqa/public/data/matn_$id.json').readAsStringSync(), raw[id], reason: '$id');
      final d = data[id]!;
      expect(m['units'], (d['units'] as List).length);
      expect([for (final e in m['explanations'] as List) e['lessons']], [for (final e in d['explanations'] as List) (e['lessons'] as List).length]);
      for (final u in d['units'] as List) {
        if (d['kind'] == 'poem') {
          expect(u, hasLength(2));
          expect('${u[0]}'.trim(), isNotEmpty);
          expect('${u[1]}'.trim(), isNotEmpty);
        } else {
          expect('$u'.trim(), isNotEmpty);
          // The edition's marks are gone; its words stay.
          expect('$u', isNot(matches(RegExp(r'@[A-Z]+@|PageV\d|\bms\d|[0-9]|\|'))), reason: '$id: $u');
        }
      }
      final firsts = [for (final s in d['sections'] as List) (s[0] as num).toInt()];
      for (var i = 1; i < firsts.length; i++) {
        expect(firsts[i], greaterThanOrEqualTo(firsts[i - 1]));
      }
    }
    expect(index.first['id'], 'nuniyya');
  });

  test('the Nuniyya, whole, in two halves a verse', () {
    expect(verses.length, greaterThan(5800));
    for (final v in verses) {
      expect('${v[0]}${v[1]}', isNot(contains('...')));
    }
    expect(verses.first, ['حكم المحبة ثابت الأركان', 'ما للصدود بفسخ ذاك يدان']);
    // The halves a page break had parted, put back together from the source's own words.
    expect(verses.any((v) => v[0] == 'أيصح في المعقول يا أهل النهى' && v[1] == 'ذاتان لا بالغير قائمتان'), isTrue);
    expect(verses.any((v) => v[0] == 'يأتي يجادل عنك يوم الحشر للر' && v[1] == 'حمان كي ينجيك من نيران'), isTrue);
  });

  test('every explanation streams from the Internet Archive, its lessons reading the text in order', () {
    for (final d in data.values) {
      final count = (d['units'] as List).length;
      for (final e in d['explanations'] as List) {
        expect('${e['base']}', startsWith('https://archive.org/download/'));
        final ls = (e['lessons'] as List).cast<Map>();
        expect(ls, isNotEmpty);
        // The lessons that read on (not one going over earlier units again) cover the text once, in order.
        final chain = [for (final l in ls) if (l['from'] != null && l['again'] == null) l]..sort((a, b) => (a['from'] as num).compareTo(b['from'] as num));
        int? prevTo;
        for (final l in ls) {
          expect('${l['f']}', endsWith('.mp3'));
          expect(l['d'], greaterThan(600));
          if (l['from'] == null) {
            expect(l['note'], isNotEmpty);
            continue;
          }
          final from = (l['from'] as num).toInt(), to = (l['to'] as num).toInt();
          expect(to, greaterThanOrEqualTo(from));
          expect(to, lessThan(count));
          double last = -1;
          for (final m in l['m'] as List) {
            expect((m[0] as num).toDouble(), greaterThan(last));
            expect((m[0] as num).toDouble(), lessThanOrEqualTo((l['d'] as num).toDouble()));
            expect((m[1] as num).toInt(), inInclusiveRange(from, to));
            last = (m[0] as num).toDouble();
          }
        }
        // In order and never twice; with no gap, but in a series that skips part of the text (the
        // Nuniyya's second explanation leaves out whole stretches of verses).
        final skips = d['id'] == 'nuniyya' && e['id'] == '2';
        for (final l in chain) {
          final reason = '${d['id']} ${e['id']} lesson ${l['n']}';
          if (prevTo != null) skips ? expect(l['from'], greaterThan(prevTo), reason: reason) : expect(l['from'], prevTo + 1, reason: reason);
          prevTo = (l['to'] as num).toInt();
        }
      }
    }
    expect(nuniyya['explanations'][0]['base'], 'https://archive.org/download/alnooniyah_1_othaimeen_C_39/');
    expect(lessons, hasLength(60));
    expect(lessons.first['note'], contains('مقدمة ابن القيم النثرية'));
    expect(lessons.where((l) => l['from'] != null), hasLength(59));
    // The second explanation: 34 lessons from the start to the end of the poem, skipping stretches.
    final second = (nuniyya['explanations'] as List)[1] as Map;
    expect(second['base'], 'https://archive.org/download/alnooniyah_2_othaimeen_C_23/');
    final placed = [for (final l in second['lessons'] as List) if (l['from'] != null) l as Map];
    expect(second['lessons'], hasLength(34));
    expect(placed.map((l) => l['from']).reduce((a, b) => a < b ? a : b), 0);
    expect(placed.map((l) => l['to']).reduce((a, b) => a > b ? a : b), verses.length - 1);
    // «كتاب التوحيد»: 54 lessons reading the whole book.
    final tawhid = data['tawhid']!;
    final tl = ((tawhid['explanations'] as List).single['lessons'] as List).cast<Map>();
    expect(tl, hasLength(54));
    expect(tl.first['from'], 0);
    expect(tl.map((l) => l['to'] as int).reduce((a, b) => a > b ? a : b), (tawhid['units'] as List).length - 1);
  });

  test('the unit being explained, and where a unit is explained', () {
    const l = MLesson(n: 2, dur: 1000, url: 'u', from: 8, to: 25, marks: [(100, 10), (200, 12), (400, 20)]);
    expect(l.unitAt(50), 8);
    expect(l.unitAt(100), 10);
    expect(l.unitAt(150), 11);
    expect(l.unitAt(300), 16);
    expect(l.unitAt(900), 20);
    expect(l.timeOf(10), 100);
    expect(l.timeOf(11), 150);
    expect(l.timeOf(9), 50);
    expect(l.timeOf(22), 600);
    expect(l.has(25), isTrue);
    expect(l.has(26), isFalse);
    expect(l.track.route, '/matn/nuniyya?e=1&l=2');
    expect(l.track.id, 'matn-nuniyya-1-2');
    expect(l.track.title, 'شرح النونية: الدرس ٢');
    expect(l.range(true), 'الأبيات ٩ إلى ٢٦');
    expect(const MLesson(n: 3, dur: 9, url: 'u', from: 0, to: 4, again: true).range(false), 'يعيد فيه شرح الفقرات ١ إلى ٥');
    expect(const MLesson(n: 1, dur: 60, url: 'u').unitAt(30), isNull);
  });

  test('it is in the menu and in search, the old address still opens it, and it has its picture', () {
    expect(routeFor('/matn'), isA<MutunScreen>());
    expect(routeFor('/matn/nuniyya'), isA<MatnScreen>().having((s) => s.id, 'id', 'nuniyya'));
    expect(routeFor('/matn/nuniyya?e=1&l=3'), isA<MatnLessonScreen>().having((s) => s.n, 'n', 3).having((s) => s.expl, 'e', '1'));
    expect(routeFor('/nuniyya'), isA<MatnScreen>().having((s) => s.id, 'id', 'nuniyya'));
    expect(routeFor('/nuniyya?l=3'), isA<MatnLessonScreen>().having((s) => s.n, 'n', 3).having((s) => s.id, 'id', 'nuniyya'));
    expect(searchPlaces.any((p) => p.$4 == '/matn' && p.$2.contains('متون')), isTrue);
    expect(searchPlaces.any((p) => p.$4 == '/matn/nuniyya' && p.$2.contains('نونيه')), isTrue);
    for (final m in index) {
      expect(searchPlaces.any((p) => p.$4 == '/matn/${m['id']}'), isTrue, reason: '${m['id']}');
    }
    expect(glyphFor(label: 'المتون المشروحة', icon: Icons.history_edu_rounded), 'inkwell');
    expect(File('lib/screens/more.dart').readAsStringSync(), contains("label: 'المتون المشروحة'"));
  });

  Future<void> open(WidgetTester tt, Widget home, bool dark) async {
    SharedPreferences.setMockInitialValues({});
    C.dark = dark;
    await tt.binding.setSurfaceSize(const Size(390, 2400));
    await tt.pumpWidget(MaterialApp(
      theme: buildTheme(),
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar')],
      localizationsDelegates: const [GlobalMaterialLocalizations.delegate, GlobalWidgetsLocalizations.delegate],
      home: home,
    ));
    for (var i = 0; i < 10; i++) {
      await tt.pump(const Duration(milliseconds: 250));
    }
    final e = tt.takeException();
    expect(e == null || '$e'.contains('is not supported by all of its localization'), isTrue, reason: '$e');
  }

  String texts(WidgetTester tt) => find.byType(RichText).evaluate().map((x) => (x.widget as RichText).text.toPlainText()).join('\n');

  Future<void> close(WidgetTester tt) async {
    expect(tt.takeException(), isNull);
    await tt.pumpWidget(const SizedBox());
    await tt.pump(const Duration(seconds: 5));
    C.dark = false;
  }

  for (final dark in [false, true]) {
    testWidgets('${dark ? 'dark' : 'light'}: the list of texts, and a search through all of them', (tt) async {
      await open(tt, const MutunScreen(), dark);
      for (final m in index) {
        expect(find.text('${m['title']}'), findsOneWidget);
      }
      await tt.enterText(find.byType(TextField), 'ذاتان لا بالغير');
      for (var i = 0; i < 6; i++) {
        await tt.pump(const Duration(milliseconds: 250));
      }
      expect(texts(tt), contains('أيصح في المعقول يا أهل النهى'));
      expect(texts(tt), contains('نتيجة واحدة'));
      await close(tt);
    });

    testWidgets('${dark ? 'dark' : 'light'}: the Nuniyya: its lessons, a search in the verses, and the whole poem', (tt) async {
      await open(tt, const MatnScreen(id: 'nuniyya'), dark);
      expect(find.text('الدرس ١'), findsOneWidget);
      expect(texts(tt), contains('مقدمة ابن القيم النثرية'));

      await tt.enterText(find.byType(TextField), 'ذاتان لا بالغير');
      await tt.pump(const Duration(milliseconds: 300));
      expect(texts(tt), contains('أيصح في المعقول يا أهل النهى'));
      expect(texts(tt), contains('بيت واحد'));

      await tt.enterText(find.byType(TextField), '');
      await tt.pump(const Duration(milliseconds: 300));
      await tt.tap(find.text('القصيدة كاملة'));
      await tt.pump(const Duration(milliseconds: 300));
      expect(texts(tt), contains('حكم المحبة ثابت الأركان'));
      await close(tt);
    });

    testWidgets('${dark ? 'dark' : 'light'}: a lesson shows the verses it explains', (tt) async {
      final l = lessons.firstWhere((l) => l['from'] != null);
      final n = (l['n'] as num).toInt(), from = (l['from'] as num).toInt();
      await open(tt, MatnLessonScreen(id: 'nuniyya', n: n), dark);
      expect(find.text('شرح النونية: الدرس ${ar(n)}'), findsWidgets); // the bar and the player
      expect(texts(tt), contains('${verses[from][0]}'));
      expect(find.text('الدرس ${ar(n - 1)}'), findsOneWidget);
      await close(tt);
    });

    for (final m in index.where((m) => m['kind'] == 'prose')) {
      testWidgets('${dark ? 'dark' : 'light'}: ${m['id']}: the text, and a lesson with its paragraphs', (tt) async {
        final d = data[m['id']]!;
        final units = (d['units'] as List).cast<String>();
        await open(tt, MatnScreen(id: '${m['id']}'), dark);
        await tt.tap(find.text('المتن كاملًا'));
        await tt.pump(const Duration(milliseconds: 300));
        expect(texts(tt), contains(units.first));
        await close(tt);

        final l = ((d['explanations'] as List).first['lessons'] as List).cast<Map>().firstWhere((l) => l['from'] != null);
        await open(tt, MatnLessonScreen(id: '${m['id']}', n: (l['n'] as num).toInt()), dark);
        expect(texts(tt), contains(units[(l['from'] as num).toInt()]));
        await close(tt);
      });
    }
  }
}
