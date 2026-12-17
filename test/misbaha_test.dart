import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sadaqa_flutter/widgets/misbaha.dart';

void main() {
  group('the misbaha', () {
    test('turns one place a bead, and one more as the head bead passes at the end of a round', () {
      expect(Misbaha.turnsFor(0), 0);
      expect(Misbaha.turnsFor(1), 1);
      expect(Misbaha.turnsFor(33), 33, reason: 'the 33rd bead at the bottom, the head next to it');
      expect(Misbaha.turnsFor(34), 35, reason: 'the head passes, and the first bead comes round again');
      expect(Misbaha.turnsFor(66), 67);
      expect(Misbaha.turnsFor(67), 69);
      // After every round the loop is back where it started, plus the new beads.
      expect(Misbaha.turnsFor(34) % 34, 1);
      expect(Misbaha.turnsFor(67) % 34, 1);
    });

    test('a round turns its beads gold one by one, then starts over', () {
      expect(Misbaha.countedFor(0), 0);
      expect(Misbaha.countedFor(1), 1);
      expect(Misbaha.countedFor(33), 33);
      expect(Misbaha.countedFor(34), 1);
      expect(Misbaha.countedFor(100), 1);
    });

    Future<ValueNotifier<int>> pump(WidgetTester t) async {
      final n = ValueNotifier(0);
      await t.pumpWidget(MaterialApp(
        home: Scaffold(
          body: Center(
            child: ValueListenableBuilder<int>(
              valueListenable: n,
              builder: (_, c, _) => Misbaha(count: c, onBead: () => n.value++, progress: 0, semanticsLabel: 'سبّح', child: const SizedBox()),
            ),
          ),
        ),
      ));
      return n;
    }

    testWidgets('a tap counts one bead', (t) async {
      final n = await pump(t);
      await t.tap(find.byType(Misbaha));
      await t.pumpAndSettle();
      await t.tap(find.byType(Misbaha));
      await t.pumpAndSettle();
      expect(n.value, 2);
    });

    // Moves a finger along the beads from [from] to [to] degrees (clockwise is growing), [by] degrees at a time.
    Future<void> pull(WidgetTester t, double from, double to, {double by = 2}) async {
      final c = t.getCenter(find.byType(Misbaha));
      Offset at(double deg) => c + Offset(108 * math.cos(deg * math.pi / 180), 108 * math.sin(deg * math.pi / 180));
      final g = await t.startGesture(at(from));
      final dir = to > from ? by : -by;
      for (var d = from + dir; dir > 0 ? d <= to : d >= to; d += dir) {
        await g.moveTo(at(d));
        await t.pump(const Duration(milliseconds: 16));
      }
      await g.up();
      await t.pumpAndSettle();
    }

    testWidgets('pulling the beads round counts each bead that passes', (t) async {
      final n = await pump(t);
      // 60° is 5⅔ places of the 34 on the string: five beads.
      await pull(t, 0, 60);
      expect(n.value, 5);
    });

    testWidgets('a fast pull still counts every bead that passes', (t) async {
      final n = await pump(t);
      // Two big moves of 60°: 11⅓ places, eleven beads.
      await pull(t, 0, 120, by: 60);
      expect(n.value, 11);
    });

    testWidgets('pulling them back the other way counts nothing', (t) async {
      final n = await pump(t);
      await pull(t, 60, 0);
      expect(n.value, 0);
    });
  });
}
