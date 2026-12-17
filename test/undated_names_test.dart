import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sadaqa_flutter/screens/deceased.dart';
import 'package:sadaqa_flutter/services/anniversaries.dart';
import 'package:sadaqa_flutter/services/notify.dart';
import 'package:sadaqa_flutter/services/prayer.dart';
import 'package:sadaqa_flutter/services/store.dart';
import 'package:sadaqa_flutter/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// v1.62.2: names added to «أحبابي» before the death date was asked are asked for it when the app opens (once a
/// day), and reminded of daily after Asr until every one has its date.
PrayerDay _day(DateTime d) => PrayerDay(d, {'Dhuhr': d.add(const Duration(hours: 12)), 'Asr': d.add(const Duration(hours: 15))}, 1, 1, 1448);

final _names = [
  {'id': '1', 'name': 'محمد علي', 'gender': 'm', 'prayers': 0, 'date': '2019-05-01'},
  {'id': '2', 'name': 'أحمد حسن', 'gender': 'm', 'prayers': 0},
  {'id': '3', 'name': 'فاطمة محمود', 'gender': 'f', 'prayers': 0, 'date': 'رمضان ١٤٤٠'}, // an old free-text date
];

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    Store.invalidate();
    await Store.set('deceased', _names);
  });

  test('only names with no real date are asked for', () async {
    expect([for (final x in await UndatedNames.all()) x['name']], ['أحمد حسن', 'فاطمة محمود']);
  });

  test('asked once a day, and not once all have their dates', () async {
    final day = DateTime(2026, 12, 17, 9);
    expect(await UndatedNames.shouldAsk(day), isTrue);
    expect(await UndatedNames.shouldAsk(day.add(const Duration(hours: 5))), isFalse, reason: 'the same day');
    expect(await UndatedNames.shouldAsk(day.add(const Duration(days: 1))), isTrue, reason: 'the next day');
    await UndatedNames.setDate('2', DateTime(2020, 3, 4));
    await UndatedNames.setDate('3', DateTime(2019, 5, 6));
    expect(await UndatedNames.all(), isEmpty);
    expect(await UndatedNames.shouldAsk(day.add(const Duration(days: 2))), isFalse);
    final saved = await Store.get<List>('deceased', []);
    expect([for (final x in saved) (x as Map)['date']], ['2019-05-01', '2020-03-04', '2019-05-06'], reason: 'the order and the others kept');
  });

  test('a daily reminder after Asr until the dates are in', () async {
    final d = DateTime.now();
    final days = [_day(DateTime(d.year, d.month, d.day)), _day(DateTime(d.year, d.month, d.day + 1))];
    final plan = await Notify.undatedPlan(days);
    expect(plan, hasLength(2));
    expect(plan.first.at, days.first.t['Asr']!.add(undatedAfter));
    expect(plan.first.title, 'أضف تاريخ وفاة أحبابك');
    expect(plan.first.body, startsWith('أحمد حسن وفاطمة محمود بلا تاريخ وفاة'));
    expect(plan.first.route, '/deceased');
    expect(plan.map((p) => p.id).toSet(), hasLength(2), reason: 'one id a day');
    await UndatedNames.setDate('2', DateTime(2020, 3, 4));
    await UndatedNames.setDate('3', DateTime(2019, 5, 6));
    expect(await Notify.undatedPlan(days), isEmpty);
  });

  test('the reminder names a few and counts the rest', () {
    Map n(String s) => {'name': s};
    expect(undatedNote([n('أحمد')]).$2, startsWith('أحمد بلا تاريخ وفاة'));
    expect(undatedNote([n('أحمد'), n('علي'), n('حسن')]).$2, startsWith('أحمد وعلي واسم آخر بلا'));
    expect(undatedNote([n('أحمد'), n('علي'), n('حسن'), n('سعد'), n('زيد')]).$2, startsWith('أحمد وعلي و٣ أسماء أخرى بلا'));
  });

  testWidgets('the sheet lists them, each with «أضف التاريخ», and «لاحقًا»', (t) async {
    t.view.physicalSize = const Size(360 * 3, 800 * 3);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(
      theme: buildTheme(),
      home: Builder(builder: (c) => Scaffold(body: TextButton(onPressed: () => showUndatedSheet(c), child: const Text('open')))),
    ));
    await t.tap(find.text('open'));
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 200));
    }
    expect(find.text('أضف تواريخ وفاة أحبابك'), findsOneWidget);
    expect(find.text('أحمد حسن'), findsOneWidget);
    expect(find.text('فاطمة محمود'), findsOneWidget);
    expect(find.text('محمد علي'), findsNothing, reason: 'it has its date');
    expect(find.text('أضف التاريخ'), findsNWidgets(2));
    expect(find.text('لاحقًا'), findsOneWidget);
  });
}
