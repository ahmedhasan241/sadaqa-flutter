import 'package:flutter_test/flutter_test.dart';
import 'package:sadaqa_flutter/util/mawarith.dart';

/// «حاسبة المواريث»: textbook cases of الفرائض on the majority view. The web runs the same cases
/// (sadaqa/scripts/mawarith-check.ts).
void main() {
  Map<Heir, Frac> parts(Division d) => {for (final s in d.shares) s.heir: s.total};
  Frac f(int n, int d) => Frac(n, d);

  test('wife, son and daughter: the eighth, then two to one; base 8, whole in 24', () {
    final d = divide({Heir.wife: 1, Heir.son: 1, Heir.daughter: 1});
    expect(parts(d), {Heir.wife: f(1, 8), Heir.son: f(7, 12), Heir.daughter: f(7, 24)});
    expect(d.base, 8);
    expect(d.finalBase, 24);
    expect(d.awlTo, isNull);
  });

  test('husband and two full sisters: increase from 6 to 7', () {
    final d = divide({Heir.husband: 1, Heir.fullSister: 2});
    expect(parts(d), {Heir.husband: f(3, 7), Heir.fullSister: f(4, 7)});
    expect(d.base, 6);
    expect(d.awlTo, 7);
  });

  test('«المنبرية»: wife, two daughters, father, mother: 24 increases to 27', () {
    final d = divide({Heir.wife: 1, Heir.daughter: 2, Heir.father: 1, Heir.mother: 1});
    expect(d.base, 24);
    expect(d.awlTo, 27);
    expect(parts(d), {Heir.wife: f(3, 27), Heir.daughter: f(16, 27), Heir.father: f(4, 27), Heir.mother: f(4, 27)});
  });

  test('«العمريتان»: the mother takes a third of what the spouse leaves', () {
    expect(parts(divide({Heir.husband: 1, Heir.father: 1, Heir.mother: 1})), {Heir.husband: f(1, 2), Heir.father: f(1, 3), Heir.mother: f(1, 6)});
    expect(parts(divide({Heir.wife: 1, Heir.father: 1, Heir.mother: 1})), {Heir.wife: f(1, 4), Heir.father: f(1, 2), Heir.mother: f(1, 4)});
    // With the grandfather instead of the father, the mother takes a third of the whole.
    expect(parts(divide({Heir.husband: 1, Heir.grandfather: 1, Heir.mother: 1})), {Heir.husband: f(1, 2), Heir.grandfather: f(1, 6), Heir.mother: f(1, 3)});
  });

  test('a daughter, a son\'s daughter and a full sister (Ibn Mas\'ud\'s case, al-Bukhari 6736)', () {
    final d = divide({Heir.daughter: 1, Heir.sonsDaughter: 1, Heir.fullSister: 1});
    expect(parts(d), {Heir.daughter: f(1, 2), Heir.sonsDaughter: f(1, 6), Heir.fullSister: f(1, 3)});
    expect(d.shares.firstWhere((s) => s.heir == Heir.fullSister).basis, contains('مع البنات'));
  });

  test('siblings blocked by the father still bring the mother down to a sixth', () {
    final d = divide({Heir.father: 1, Heir.mother: 1, Heir.fullBrother: 2});
    expect(parts(d), {Heir.father: f(5, 6), Heir.mother: f(1, 6), Heir.fullBrother: Frac.zero});
    expect(d.shares.firstWhere((s) => s.heir == Heir.fullBrother).blocked, isTrue);
  });

  test('return (الرد): mother and daughter, base 6 made whole in 4', () {
    final d = divide({Heir.mother: 1, Heir.daughter: 1});
    expect(parts(d), {Heir.mother: f(1, 4), Heir.daughter: f(3, 4)});
    expect(d.radd, isTrue);
    expect(d.finalBase, 4);
  });

  test('return never goes to a spouse: husband and daughter', () {
    expect(parts(divide({Heir.husband: 1, Heir.daughter: 1})), {Heir.husband: f(1, 4), Heir.daughter: f(3, 4)});
  });

  test('a wife alone: a quarter, and the rest is named as left', () {
    final d = divide({Heir.wife: 1});
    expect(parts(d), {Heir.wife: f(1, 4)});
    expect(d.left, f(3, 4));
  });

  test('return in fifths: full sister, paternal sister and mother', () {
    final d = divide({Heir.fullSister: 1, Heir.patSister: 1, Heir.mother: 1});
    expect(parts(d), {Heir.mother: f(1, 5), Heir.fullSister: f(3, 5), Heir.patSister: f(1, 5)});
  });

  test('«المشتركة»: full brother shares the third with the maternal siblings', () {
    final d = divide({Heir.husband: 1, Heir.mother: 1, Heir.matBrother: 2, Heir.fullBrother: 1});
    expect(parts(d), {Heir.husband: f(1, 2), Heir.mother: f(1, 6), Heir.matBrother: f(2, 9), Heir.fullBrother: f(1, 9)});
    expect(d.notes.first, contains('المشتركة'));
  });

  test('without «المشتركة» the residuary may be left with nothing', () {
    final d = divide({Heir.husband: 1, Heir.mother: 1, Heir.matSister: 1, Heir.fullUncle: 1});
    expect(parts(d), {Heir.husband: f(1, 2), Heir.mother: f(1, 3), Heir.matSister: f(1, 6), Heir.fullUncle: Frac.zero});
    expect(d.shares.firstWhere((s) => s.heir == Heir.fullUncle).blocked, isFalse);
  });

  test('a son\'s son makes his sister a residuary after two daughters', () {
    final d = divide({Heir.daughter: 2, Heir.sonsSon: 1, Heir.sonsDaughter: 1});
    expect(parts(d), {Heir.daughter: f(2, 3), Heir.sonsSon: f(2, 9), Heir.sonsDaughter: f(1, 9)});
    final alone = divide({Heir.daughter: 2, Heir.sonsDaughter: 1});
    expect(alone.shares.firstWhere((s) => s.heir == Heir.sonsDaughter).blocked, isTrue);
  });

  test('two full sisters, then paternal siblings take the rest two to one', () {
    final d = divide({Heir.fullSister: 2, Heir.patBrother: 1, Heir.patSister: 1});
    expect(parts(d), {Heir.fullSister: f(2, 3), Heir.patBrother: f(2, 9), Heir.patSister: f(1, 9)});
  });

  test('the father takes a sixth and the rest with daughters only', () {
    expect(parts(divide({Heir.daughter: 1, Heir.father: 1})), {Heir.daughter: f(1, 2), Heir.father: f(1, 2)});
    expect(parts(divide({Heir.son: 1, Heir.father: 1})), {Heir.son: f(5, 6), Heir.father: f(1, 6)});
  });

  test('grandmothers share a sixth; the father blocks his mother, not the mother\'s mother', () {
    expect(parts(divide({Heir.grandmotherF: 1, Heir.grandmotherM: 1, Heir.son: 1})),
        {Heir.son: f(5, 6), Heir.grandmotherF: f(1, 12), Heir.grandmotherM: f(1, 12)});
    final d = divide({Heir.grandmotherF: 1, Heir.grandmotherM: 1, Heir.father: 1});
    expect(parts(d), {Heir.father: f(5, 6), Heir.grandmotherF: Frac.zero, Heir.grandmotherM: f(1, 6)});
  });

  test('maternal siblings: one takes a sixth, more share a third alike; children block them', () {
    expect(parts(divide({Heir.matBrother: 1, Heir.matSister: 1, Heir.fullUncle: 1})),
        {Heir.matBrother: f(1, 6), Heir.matSister: f(1, 6), Heir.fullUncle: f(2, 3)});
    expect(divide({Heir.matBrother: 1, Heir.daughter: 1}).shares.firstWhere((s) => s.heir == Heir.matBrother).blocked, isTrue);
  });

  test('sisters with daughters block the paternal brother and the uncles', () {
    final d = divide({Heir.daughter: 1, Heir.fullSister: 1, Heir.patBrother: 1, Heir.fullUncle: 1});
    expect(parts(d), {Heir.daughter: f(1, 2), Heir.fullSister: f(1, 2), Heir.patBrother: Frac.zero, Heir.fullUncle: Frac.zero});
  });

  test('the nearest residuary blocks the farther ones', () {
    final d = divide({Heir.fullNephew: 1, Heir.patNephew: 2, Heir.fullUncle: 1, Heir.patCousin: 3});
    expect(parts(d)[Heir.fullNephew], Frac.one);
    expect(d.shares.where((s) => s.blocked).map((s) => s.heir), [Heir.patNephew, Heir.fullUncle, Heir.patCousin]);
  });

  test('sons alone: base is the heads, males count twice', () {
    final d = divide({Heir.son: 2, Heir.daughter: 1});
    expect(d.base, 5);
    expect(d.shares.first.each, f(2, 5));
  });

  test('the grandfather with full or paternal siblings is not computed', () {
    expect(divide({Heir.grandfather: 1, Heir.fullBrother: 1}).unsupported, isNotNull);
    expect(divide({Heir.grandfather: 1, Heir.daughter: 1, Heir.patSister: 1}).unsupported, isNotNull);
    // A son blocks the siblings anyway, so this one is computed.
    expect(divide({Heir.grandfather: 1, Heir.son: 1, Heir.fullBrother: 1}).unsupported, isNull);
    // The father blocks the grandfather, so it is computed too.
    expect(divide({Heir.grandfather: 1, Heir.father: 1, Heir.fullBrother: 1}).unsupported, isNull);
  });

  test('every answer adds up to the whole estate', () {
    final cases = <Map<Heir, int>>[
      {Heir.husband: 1, Heir.mother: 1, Heir.daughter: 2, Heir.fullSister: 1},
      {Heir.wife: 4, Heir.son: 3, Heir.daughter: 5, Heir.father: 1, Heir.mother: 1},
      {Heir.husband: 1, Heir.fullSister: 1, Heir.patSister: 1, Heir.matBrother: 2, Heir.mother: 1},
      {Heir.wife: 2, Heir.grandmotherM: 1, Heir.fullBrother: 3, Heir.fullSister: 2},
      {Heir.sonsDaughter: 3, Heir.grandfather: 1, Heir.wife: 1},
    ];
    for (final m in cases) {
      final d = divide(m);
      final sum = d.shares.fold(Frac.zero, (a, s) => a + s.total) + d.left;
      expect(sum, Frac.one, reason: '$m');
    }
  });
}
