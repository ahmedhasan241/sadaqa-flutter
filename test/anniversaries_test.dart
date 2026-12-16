import 'dart:convert';

import 'package:flutter_localizations/flutter_localizations.dart' hide GlobalMaterialLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sadaqa_flutter/data/repo.dart';
import 'package:sadaqa_flutter/screens/deceased.dart';
import 'package:sadaqa_flutter/screens/group_khatma.dart';
import 'package:sadaqa_flutter/services/anniversaries.dart';
import 'package:sadaqa_flutter/services/notify.dart';
import 'package:sadaqa_flutter/services/prayer.dart';
import 'package:sadaqa_flutter/services/store.dart';
import 'package:sadaqa_flutter/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// v1.61: death dates, the reminder with each prayer on the anniversary, and «ختمة جماعية».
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
  for (Object? e = t.takeException(); e != null; e = t.takeException()) {
    if (!'$e'.contains('is not supported by all of its localization')) fail('$e');
  }
}

Future<void> _close(WidgetTester t) async {
  await t.pumpWidget(const SizedBox());
  await t.pump(const Duration(minutes: 5));
}

PrayerDay _day(DateTime d) {
  DateTime at(int h, int m) => DateTime(d.year, d.month, d.day, h, m);
  return PrayerDay(DateTime(d.year, d.month, d.day), {'Fajr': at(4, 55), 'Sunrise': at(6, 20), 'Dhuhr': at(11, 50), 'Asr': at(14, 40), 'Maghrib': at(17, 0), 'Isha': at(18, 25)}, 1, 1, 1448);
}

http.Response _json(Object o) => http.Response(jsonEncode(o), 200, headers: {'content-type': 'application/json; charset=utf-8'});

/// The khatma as the server shows it, with [taken] (by this phone) and [done] juz'.
Map<String, dynamic> _khatma({Set<int> taken = const {}, Set<int> done = const {}}) => {
      'code': 'abcd2345',
      'name': 'محمد علي',
      'gender': 'm',
      'deceasedId': 7,
      'round': 1,
      'done': done.length,
      'completed': done.length == 30 ? 1 : 0,
      'readers': taken.isEmpty && done.isEmpty ? 0 : 1,
      'parts': [
        for (var j = 1; j <= 30; j++)
          {'juz': j, 'state': done.contains(j) ? 'done' : (taken.contains(j) ? 'taken' : 'free'), 'mine': taken.contains(j) || done.contains(j)},
      ],
    };

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await Repo.load('deceased');
    await Repo.load('deceased_duas');
  });

  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('death dates', () {
    test('only a real YYYY-MM-DD is a death date', () {
      expect(deathDay('2019-05-01'), DateTime(2019, 5, 1));
      for (final bad in [null, '', '2019', '1/5/2019', '2019-5-1', 42]) {
        expect(deathDay(bad), isNull, reason: '$bad');
      }
      expect(isoDay(DateTime(2019, 5, 1)), '2019-05-01');
      expect(arDay(DateTime(2019, 5, 1)), '١ مايو ٢٠١٩');
    });

    test('the anniversary: same day and month, from a year on; 29 February on the 28th in other years', () {
      expect(anniversaryYears(DateTime(2019, 5, 1), DateTime(2026, 5, 1)), 7);
      expect(anniversaryYears(DateTime(2019, 5, 1), DateTime(2019, 5, 1)), isNull, reason: 'the day itself');
      expect(anniversaryYears(DateTime(2019, 5, 1), DateTime(2026, 5, 2)), isNull);
      expect(anniversaryYears(DateTime(2024, 2, 29), DateTime(2027, 2, 28)), 3);
      expect(anniversaryYears(DateTime(2024, 2, 29), DateTime(2028, 2, 28)), isNull, reason: 'a leap year has the 29th');
      expect(anniversaryYears(DateTime(2024, 2, 29), DateTime(2028, 2, 29)), 4);
    });

    test('the reminder names one person, or several at once', () {
      final d = DateTime(2019, 5, 1), on = DateTime(2026, 5, 1);
      final (t1, b1) = anniversaryNote([Anniversary(name: 'فاطمة حسن', gender: 'f', died: d, on: on, years: 7)], 'Maghrib');
      expect(t1, 'ذكرى وفاة فاطمة حسن رحمها الله');
      expect(b1, contains('بعد صلاة المغرب'));
      expect(b1, contains('اللَّهُمَّ اغْفِرْ لَهَا وَارْحَمْهَا'));
      final five = [for (final n in ['أحمد', 'محمود', 'علي', 'حسن', 'سعيد']) Anniversary(name: n, gender: 'm', died: d, on: on, years: 7)];
      final (t2, b2) = anniversaryNote(five, 'Fajr');
      expect(t2, 'ذكرى وفاة ٥ من أحبابنا');
      expect(b2, contains('أحمد، محمود، علي و٢ غيرهم'));
      expect(b2, contains('اللَّهُمَّ اغْفِرْ لَهُمْ وَارْحَمْهُمْ'));
    });
  });

  test('anniversary reminders: ten minutes after each of the five prayers, own and published names together', () async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final tomorrow = DateTime(now.year, now.month, now.day + 1);
    await Store.set('deceased', [
      {'id': '1', 'name': 'محمد علي', 'gender': 'm', 'prayers': 0, 'date': isoDay(DateTime(today.year - 3, tomorrow.month, tomorrow.day)), 'serverId': 7, 'publicStatus': 'approved'},
      {'id': '2', 'name': 'بلا تاريخ', 'gender': 'm', 'prayers': 0},
    ]);
    await Store.set('anniversaries', {
      'at': now.toIso8601String(),
      'from': isoDay(today),
      'items': [
        {'id': 7, 'name': 'محمد علي', 'gender': 'm', 'date': isoDay(DateTime(today.year - 3, tomorrow.month, tomorrow.day))}, // the same, published
        {'id': 8, 'name': 'فاطمة حسن', 'gender': 'f', 'date': isoDay(DateTime(today.year - 5, tomorrow.month, tomorrow.day))},
      ],
    });
    final plan = await Notify.anniversaryPlan([_day(today), _day(tomorrow)]);
    expect(plan, hasLength(5), reason: 'only tomorrow, once per prayer, never at sunrise');
    expect(plan.map((p) => p.at), [for (final (h, m) in [(5, 5), (12, 0), (14, 50), (17, 10), (18, 35)]) DateTime(tomorrow.year, tomorrow.month, tomorrow.day, h, m)]);
    expect(plan.first.title, 'ذكرى وفاة ٢ من أحبابنا', reason: 'محمد علي is counted once');
    expect(plan.every((p) => p.route == '/deceased'), isTrue);
    expect(plan.map((p) => p.id).toSet(), hasLength(5));
    final todays = await Anniversaries.upcoming(tomorrow, 1);
    expect([for (final a in todays) (a.name, a.years, a.localId, a.serverId)], [('محمد علي', 3, '1', 7), ('فاطمة حسن', 5, null, 8)]);
  });

  test('a khatma link or code is understood', () {
    expect(GroupKhatmas.codeIn('https://sadaqa-zeta.vercel.app/khatma/abcd2345'), 'abcd2345');
    expect(GroupKhatmas.codeIn('📖 ختمة جماعية\nhttps://sadaqa-zeta.vercel.app/khatma/ABCD2345 '), 'abcd2345');
    expect(GroupKhatmas.codeIn('abcd2345'), 'abcd2345');
    expect(GroupKhatmas.codeIn('https://example.com'), isNull);
  });

  for (final dark in [false, true]) {
    testWidgets('${dark ? 'dark' : 'light'}: «ختمة جماعية»: take a juz\', and see it read', (t) async {
      C.dark = dark;
      await t.binding.setSurfaceSize(const Size(390, 844));
      final log = <String>[];
      var view = _khatma(done: {3});
      await http.runWithClient(() async {
        await t.pumpWidget(_app(const GroupKhatmaScreen(code: 'abcd2345')));
        await _settle(t);
        expect(find.text('محمد علي'), findsOneWidget);
        expect(find.text('قُرئ ١ من ٣٠ جزءًا'), findsOneWidget);
        expect(find.text('متاح'), findsNWidgets(29));
        await t.tap(find.text('١'));
        await _settle(t);
        view = _khatma(taken: {1}, done: {3});
        await t.tap(find.text('سأقرأ هذا الجزء'));
        await _settle(t);
        expect(log, contains('POST /api/khatma/abcd2345/take {"juz":1}'));
        expect(find.text('جزئي'), findsOneWidget);
        expect((await GroupKhatmas.all()).single['serverId'], 7, reason: 'kept in «ختماتي الجماعية»');
        await _close(t);
      }, () => MockClient((r) async {
            log.add('${r.method} ${r.url.path}${r.method == 'POST' ? ' ${r.body}' : ''}');
            return _json(view);
          }));
    });
  }

  testWidgets('all thirty read: «تمّت الختمة» and the next one starts', (t) async {
    await t.binding.setSurfaceSize(const Size(390, 844));
    final log = <String>[];
    await http.runWithClient(() async {
      await t.pumpWidget(_app(const GroupKhatmaScreen(code: 'abcd2345')));
      await _settle(t);
      expect(find.text('تمّت الختمة ✓ تقبّل الله'), findsOneWidget);
      await t.tap(find.text('ابدأ ختمة جديدة'));
      await _settle(t);
      expect(log, contains('POST /api/khatma/abcd2345/next {}'));
      await _close(t);
    }, () => MockClient((r) async {
          log.add('${r.method} ${r.url.path}${r.method == 'POST' ? ' ${r.body}' : ''}');
          return _json(r.method == 'POST' ? _khatma() : _khatma(done: {for (var j = 1; j <= 30; j++) j}));
        }));
  });

  testWidgets('a published name\'s dua page: its date, and every way to ask others to pray', (t) async {
    await t.binding.setSurfaceSize(const Size(390, 844));
    await http.runWithClient(() async {
      await t.pumpWidget(_app(const DuaScreen(person: {'id': 'pub-7', 'serverId': 7, 'name': 'محمد علي', 'gender': 'm', 'public': true, 'date': '2019-05-01'})));
      await _settle(t);
      expect(find.text('تُوفّي في ١ مايو ٢٠١٩'), findsOneWidget);
      await t.tap(find.byTooltip('شارك ليدعو الناس'));
      await _settle(t);
      for (final s in ['رابط الدعاء', 'بطاقة دعاء', 'ختمة جماعية', 'فيديو قرآن له']) {
        expect(find.text(s), findsWidgets, reason: s);
      }
      await _close(t);
    }, () => MockClient((r) async => _json({})));
  });

  testWidgets('a name of «أحبابي» not published has no link to share', (t) async {
    await t.binding.setSurfaceSize(const Size(390, 844));
    await http.runWithClient(() async {
      await t.pumpWidget(_app(const DuaScreen(person: {'id': '1', 'name': 'فاطمة حسن', 'gender': 'f', 'prayers': 0})));
      await _settle(t);
      await t.tap(find.byTooltip('شارك ليدعو الناس'));
      await _settle(t);
      expect(find.text('رابط الدعاء'), findsNothing);
      expect(find.text('فيديو قرآن لها'), findsOneWidget);
      await _close(t);
    }, () => MockClient((r) async => _json({})));
  });
}
