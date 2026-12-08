/// «حاسبة المواريث»: Islamic inheritance (الفرائض) for the common heirs, on the view of the majority of
/// scholars. Pure Dart, unit-tested in test/mawarith_test.dart; the web has the same rules in
/// sadaqa/src/mawarith.ts.
///
/// Covered: the spouses, sons, daughters, a son's children, the father, the mother, the paternal grandfather,
/// both grandmothers, full, paternal and maternal siblings, the sons of full and paternal brothers, full and
/// paternal uncles and their sons. Blocking (الحجب), fixed shares (الفروض), residuaries (التعصيب) including
/// sisters with daughters, «العمريتان», «المشتركة», increase (العول) and return (الرد).
/// Not computed: the grandfather together with full or paternal siblings (a known difference among the
/// scholars) — [divide] says so instead of guessing.
library;

/// An exact fraction of the estate.
class Frac implements Comparable<Frac> {
  final int n, d;
  const Frac._(this.n, this.d);
  factory Frac(int n, [int d = 1]) {
    if (d < 0) {
      n = -n;
      d = -d;
    }
    final g = _gcd(n.abs(), d);
    return Frac._(n ~/ g, d ~/ g);
  }
  static const zero = Frac._(0, 1);
  static const one = Frac._(1, 1);
  Frac operator +(Frac o) => Frac(n * o.d + o.n * d, d * o.d);
  Frac operator -(Frac o) => Frac(n * o.d - o.n * d, d * o.d);
  Frac operator *(Frac o) => Frac(n * o.n, d * o.d);
  Frac operator /(Frac o) => Frac(n * o.d, d * o.n);
  bool get isZero => n == 0;
  double get value => n / d;
  @override
  int compareTo(Frac other) => (n * other.d).compareTo(other.n * d);
  bool operator >(Frac o) => compareTo(o) > 0;
  bool operator <(Frac o) => compareTo(o) < 0;
  @override
  bool operator ==(Object other) => other is Frac && other.n == n && other.d == d;
  @override
  int get hashCode => Object.hash(n, d);
  @override
  String toString() => '$n/$d';
}

int _gcd(int a, int b) => b == 0 ? (a == 0 ? 1 : a) : _gcd(b, a % b);
int _lcm(int a, int b) => a ~/ _gcd(a, b) * b;

/// The heirs the calculator knows, in the order they are listed. [max] is how many there can be.
enum Heir {
  husband('الزوج', 'الزوج', 'الزوج', male: true, max: 1),
  wife('الزوجة', 'الزوجتان', 'الزوجات', max: 4),
  son('الابن', 'الابنان', 'الأبناء', male: true),
  daughter('البنت', 'البنتان', 'البنات'),
  sonsSon('ابن الابن', 'ابنا الابن', 'أبناء الابن', male: true),
  sonsDaughter('بنت الابن', 'بنتا الابن', 'بنات الابن'),
  father('الأب', 'الأب', 'الأب', male: true, max: 1),
  mother('الأم', 'الأم', 'الأم', max: 1),
  grandfather('الجد أبو الأب', 'الجد', 'الجد', male: true, max: 1),
  grandmotherF('الجدة أم الأب', 'الجدة', 'الجدة', max: 1),
  grandmotherM('الجدة أم الأم', 'الجدة', 'الجدة', max: 1),
  fullBrother('الأخ الشقيق', 'الأخوان الشقيقان', 'الإخوة الأشقاء', male: true),
  fullSister('الأخت الشقيقة', 'الأختان الشقيقتان', 'الأخوات الشقيقات'),
  patBrother('الأخ لأب', 'الأخوان لأب', 'الإخوة لأب', male: true),
  patSister('الأخت لأب', 'الأختان لأب', 'الأخوات لأب'),
  matBrother('الأخ لأم', 'الأخوان لأم', 'الإخوة لأم', male: true),
  matSister('الأخت لأم', 'الأختان لأم', 'الأخوات لأم'),
  fullNephew('ابن الأخ الشقيق', 'ابنا الأخ الشقيق', 'أبناء الأخ الشقيق', male: true),
  patNephew('ابن الأخ لأب', 'ابنا الأخ لأب', 'أبناء الأخ لأب', male: true),
  fullUncle('العم الشقيق', 'العمّان الشقيقان', 'الأعمام الأشقاء', male: true),
  patUncle('العم لأب', 'العمّان لأب', 'الأعمام لأب', male: true),
  fullCousin('ابن العم الشقيق', 'ابنا العم الشقيق', 'أبناء العم الشقيق', male: true),
  patCousin('ابن العم لأب', 'ابنا العم لأب', 'أبناء العم لأب', male: true);

  final String one, two, many;
  final bool male;
  final int max;
  const Heir(this.one, this.two, this.many, {this.male = false, this.max = 20});

  /// «البنت»، «البنتان»، «٣ من البنات» style name for [n] heirs.
  String named(int n) => n <= 1 ? one : (n == 2 ? two : many);
}

/// One heir's part of the estate.
class HeirShare {
  final Heir heir;
  final int count;

  /// What all of them take together, as a part of the whole estate.
  final Frac total;

  /// How they inherit, in Arabic: «فرضًا: الثمن»، «تعصيبًا»، «محجوب بالابن»…
  final String basis;

  /// Why, in Arabic (may be empty).
  final String why;
  final bool blocked;
  const HeirShare(this.heir, this.count, this.total, this.basis, this.why, {this.blocked = false});

  /// What each one of them takes.
  Frac get each => total / Frac(count);
}

/// The whole answer.
class Division {
  final List<HeirShare> shares;

  /// «أصل المسألة»: the common denominator of the fixed shares (or the heads of the residuaries).
  final int base;

  /// «عالت إلى»: the increased base when the fixed shares are more than the estate.
  final int? awlTo;

  /// «تصح من»: the smallest base in which every heir's part is whole.
  final int finalBase;
  final bool radd;

  /// What no listed heir takes (only a spouse, or nobody, is left).
  final Frac left;
  final List<String> notes;

  /// Set when the case is not computed (the grandfather with siblings).
  final String? unsupported;
  const Division({
    this.shares = const [],
    this.base = 0,
    this.awlTo,
    this.finalBase = 0,
    this.radd = false,
    this.left = Frac.zero,
    this.notes = const [],
    this.unsupported,
  });
}

/// The fraction's Arabic name, for the fixed shares.
String fracName(Frac f) => switch ((f.n, f.d)) {
      (1, 2) => 'النصف',
      (1, 4) => 'الربع',
      (1, 8) => 'الثمن',
      (2, 3) => 'الثلثان',
      (1, 3) => 'الثلث',
      (1, 6) => 'السدس',
      _ => '${f.n}/${f.d}',
    };

/// Divides an estate among [input] (how many of each heir are alive).
Division divide(Map<Heir, int> input) {
  int c(Heir h) => (input[h] ?? 0).clamp(0, h.max);
  final sons = c(Heir.son), daughters = c(Heir.daughter), ss = c(Heir.sonsSon), sd = c(Heir.sonsDaughter);
  final husband = c(Heir.husband) > 0, wives = c(Heir.wife);
  final fatherAlive = c(Heir.father) > 0, motherAlive = c(Heir.mother) > 0;
  final gfInherits = c(Heir.grandfather) > 0 && !fatherAlive;
  final fullB = c(Heir.fullBrother), fullS = c(Heir.fullSister), patB = c(Heir.patBrother), patS = c(Heir.patSister);
  final matB = c(Heir.matBrother), matS = c(Heir.matSister);
  final present = [for (final h in Heir.values) if (c(h) > 0) h];
  if (present.isEmpty) return const Division();
  if (husband && wives > 0) {
    return const Division(unsupported: 'لا يجتمع زوج وزوجة: اختر هل المتوفى رجل أم امرأة.');
  }
  if (gfInherits && c(Heir.son) + c(Heir.sonsSon) == 0 && fullB + fullS + patB + patS > 0) {
    return const Division(
      unsupported: 'ميراث الجد مع الإخوة الأشقاء أو لأب من المسائل التي اختلف فيها الصحابة والعلماء: '
          'فأبو بكر الصديق وأبو حنيفة يجعلون الجد كالأب فيحجب الإخوة، والجمهور يورّثونهم معه على تفصيل. '
          'لذلك لا تحسبها الحاسبة؛ اسأل أهل العلم أو المحكمة المختصة في بلدك.',
    );
  }

  final maleDesc = sons + ss > 0;
  final anyDesc = sons + daughters + ss + sd > 0;
  final femaleDescOnly = anyDesc && !maleDesc;
  final siblingsAll = fullB + fullS + patB + patS + matB + matS;

  // ── Blocking (الحجب). The first blocker that is there is the one named.
  final blockedBy = <Heir, String>{};
  void block(Heir h, List<(bool, String)> by) {
    if (c(h) == 0) return;
    for (final (yes, name) in by) {
      if (yes) {
        blockedBy[h] = name;
        return;
      }
    }
  }

  final hasSon = sons > 0, hasSs = ss > 0 && !hasSon;
  block(Heir.sonsSon, [(hasSon, 'بالابن')]);
  block(Heir.sonsDaughter, [(hasSon, 'بالابن'), (daughters >= 2 && ss == 0, 'باستكمال البنات الثلثين')]);
  block(Heir.grandfather, [(fatherAlive, 'بالأب')]);
  block(Heir.grandmotherM, [(motherAlive, 'بالأم')]);
  block(Heir.grandmotherF, [(motherAlive, 'بالأم'), (fatherAlive, 'بالأب')]);
  for (final h in [Heir.matBrother, Heir.matSister]) {
    block(h, [(anyDesc, 'بالفرع الوارث'), (fatherAlive, 'بالأب'), (gfInherits, 'بالجد')]);
  }
  final aboveSiblings = [(hasSon, 'بالابن'), (hasSs, 'بابن الابن'), (fatherAlive, 'بالأب')];
  block(Heir.fullBrother, aboveSiblings);
  block(Heir.fullSister, aboveSiblings);
  final fullSisterWithDaughters = fullS > 0 && !blockedBy.containsKey(Heir.fullSister) && fullB == 0 && femaleDescOnly;
  final fullBInherits = fullB > 0 && !blockedBy.containsKey(Heir.fullBrother);
  block(Heir.patBrother, [...aboveSiblings, (fullBInherits, 'بالأخ الشقيق'), (fullSisterWithDaughters, 'بالأخت الشقيقة؛ فهي عصبة مع البنات')]);
  block(Heir.patSister, [
    ...aboveSiblings,
    (fullBInherits, 'بالأخ الشقيق'),
    (fullSisterWithDaughters, 'بالأخت الشقيقة؛ فهي عصبة مع البنات'),
    (fullS >= 2 && patB == 0, 'باستكمال الشقيقات الثلثين'),
  ]);
  final patBInherits = patB > 0 && !blockedBy.containsKey(Heir.patBrother);
  final patSisterWithDaughters = patS > 0 && !blockedBy.containsKey(Heir.patSister) && patB == 0 && femaleDescOnly;
  final chain = <(bool, String)>[
    ...aboveSiblings,
    (gfInherits, 'بالجد'),
    (fullBInherits, 'بالأخ الشقيق'),
    (patBInherits, 'بالأخ لأب'),
    (fullSisterWithDaughters, 'بالأخت الشقيقة؛ فهي عصبة مع البنات'),
    (patSisterWithDaughters, 'بالأخت لأب؛ فهي عصبة مع البنات'),
  ];
  const far = [
    (Heir.fullNephew, 'بابن الأخ الشقيق'),
    (Heir.patNephew, 'بابن الأخ لأب'),
    (Heir.fullUncle, 'بالعم الشقيق'),
    (Heir.patUncle, 'بالعم لأب'),
    (Heir.fullCousin, 'بابن العم الشقيق'),
    (Heir.patCousin, 'بابن العم لأب'),
  ];
  for (final (h, name) in far) {
    block(h, chain);
    chain.add((c(h) > 0 && !blockedBy.containsKey(h), name));
  }
  bool inherits(Heir h) => c(h) > 0 && !blockedBy.containsKey(h);

  // ── Fixed shares (الفروض): group totals.
  final fard = <Heir, Frac>{};
  final why = <Heir, String>{};
  if (husband) {
    fard[Heir.husband] = anyDesc ? Frac(1, 4) : Frac(1, 2);
    why[Heir.husband] = anyDesc ? 'لوجود الفرع الوارث' : 'لعدم وجود الفرع الوارث';
  }
  if (wives > 0) {
    fard[Heir.wife] = anyDesc ? Frac(1, 8) : Frac(1, 4);
    why[Heir.wife] = (anyDesc ? 'لوجود الفرع الوارث' : 'لعدم وجود الفرع الوارث') + (wives > 1 ? '، يقتسمنه بالتساوي' : '');
  }
  if (motherAlive) {
    if (anyDesc || siblingsAll >= 2) {
      fard[Heir.mother] = Frac(1, 6);
      why[Heir.mother] = anyDesc ? 'لوجود الفرع الوارث' : 'لوجود اثنين فأكثر من الإخوة';
    } else if (fatherAlive && (husband || wives > 0)) {
      // «العمريتان»: a third of what is left after the spouse.
      fard[Heir.mother] = husband ? Frac(1, 6) : Frac(1, 4);
      why[Heir.mother] = 'ثلث الباقي بعد فرض ${husband ? 'الزوج' : 'الزوجة'}، وهي إحدى «العُمَريتين»';
    } else {
      fard[Heir.mother] = Frac(1, 3);
      why[Heir.mother] = 'لعدم وجود الفرع الوارث وجمع من الإخوة';
    }
  }
  for (final h in [if (fatherAlive) Heir.father, if (gfInherits) Heir.grandfather]) {
    if (anyDesc) {
      fard[h] = Frac(1, 6);
      why[h] = maleDesc ? 'لوجود الفرع الوارث المذكر' : 'لأن الفرع الوارث إناث فقط';
    }
  }
  final grandmas = [for (final h in [Heir.grandmotherF, Heir.grandmotherM]) if (inherits(h)) h];
  for (final h in grandmas) {
    fard[h] = Frac(1, 6 * grandmas.length);
    why[h] = grandmas.length > 1 ? 'تشترك الجدتان في السدس' : 'فرض الجدة السدس';
  }
  if (daughters > 0 && sons == 0) {
    fard[Heir.daughter] = daughters == 1 ? Frac(1, 2) : Frac(2, 3);
    why[Heir.daughter] = daughters == 1 ? 'لانفرادها وعدم المعصِّب' : 'لتعددهن وعدم المعصِّب';
  }
  if (inherits(Heir.sonsDaughter) && ss == 0) {
    if (daughters == 0) {
      fard[Heir.sonsDaughter] = sd == 1 ? Frac(1, 2) : Frac(2, 3);
      why[Heir.sonsDaughter] = 'لعدم وجود البنات والمعصِّب';
    } else {
      fard[Heir.sonsDaughter] = Frac(1, 6);
      why[Heir.sonsDaughter] = 'تكملة للثلثين مع البنت';
    }
  }
  if (inherits(Heir.fullSister) && fullB == 0 && !fullSisterWithDaughters) {
    fard[Heir.fullSister] = fullS == 1 ? Frac(1, 2) : Frac(2, 3);
    why[Heir.fullSister] = 'لعدم وجود الفرع الوارث والأصل الوارث المذكر والمعصِّب';
  }
  if (inherits(Heir.patSister) && patB == 0 && !patSisterWithDaughters) {
    if (fullS == 0) {
      fard[Heir.patSister] = patS == 1 ? Frac(1, 2) : Frac(2, 3);
      why[Heir.patSister] = 'لعدم وجود الشقيقات والمعصِّب';
    } else {
      fard[Heir.patSister] = Frac(1, 6);
      why[Heir.patSister] = 'تكملة للثلثين مع الأخت الشقيقة';
    }
  }
  final mat = [for (final h in [Heir.matBrother, Heir.matSister]) if (inherits(h)) h];
  final matHeads = mat.fold(0, (a, h) => a + c(h));
  final matTotal = matHeads == 0 ? Frac.zero : (matHeads == 1 ? Frac(1, 6) : Frac(1, 3));
  for (final h in mat) {
    fard[h] = matTotal * Frac(c(h), matHeads);
    why[h] = matHeads == 1 ? 'لانفراده وعدم الفرع والأصل الوارث المذكر' : 'الإخوة لأم يقتسمون الثلث بالتساوي، الذكر كالأنثى';
  }

  var sumFard = fard.values.fold(Frac.zero, (a, b) => a + b);
  final notes = <String>[];

  // «المشتركة»: husband, mother or grandmother, two or more maternal siblings and full brothers, with
  // nothing left: the full siblings share the third with the maternal siblings, all alike.
  var musharraka = false;
  if (husband && fullBInherits && matHeads >= 2 && sumFard == Frac.one && (motherAlive || grandmas.isNotEmpty)) {
    musharraka = true;
    final heads = matHeads + fullB + fullS;
    for (final h in [...mat, Heir.fullBrother, if (fullS > 0) Heir.fullSister]) {
      fard[h] = Frac(1, 3) * Frac(c(h), heads);
      why[h] = 'المسألة «المشتركة»: يشترك الأشقاء مع الإخوة لأم في الثلث بالتساوي';
    }
    notes.add('هذه المسألة «المشتركة» (الحِمارية): قضى فيها عمر رضي الله عنه بتشريك الأشقاء مع الإخوة لأم في الثلث، '
        'وهو مذهب المالكية والشافعية، وعليه الحساب هنا. وعند الحنفية والحنابلة لا شيء للأشقاء لأن الفروض استغرقت التركة.');
  }

  // The base before any increase.
  var base = fard.isEmpty ? 0 : fard.values.fold(1, (a, f) => _lcm(a, f.d));

  // ── Residuaries (العصبة): the first group that is there takes what is left.
  final List<(List<Heir>, String)> order = [
    ([Heir.son, Heir.daughter], 'بالبنوة'),
    ([Heir.sonsSon, if (inherits(Heir.sonsDaughter)) Heir.sonsDaughter], 'بالبنوة'),
    ([Heir.father], 'بالأبوة'),
    ([Heir.grandfather], 'بالأبوة'),
    ([Heir.fullBrother, if (inherits(Heir.fullSister)) Heir.fullSister], 'بالأخوة'),
    ([Heir.fullSister], 'مع البنات'),
    ([Heir.patBrother, if (inherits(Heir.patSister)) Heir.patSister], 'بالأخوة'),
    ([Heir.patSister], 'مع البنات'),
    for (final (h, _) in far) ([h], ''),
  ];
  List<Heir>? asaba;
  String asabaHow = '';
  for (final (group, how) in order) {
    final head = group.first;
    if (!inherits(head)) continue;
    if (how == 'مع البنات' && !(head == Heir.fullSister ? fullSisterWithDaughters : patSisterWithDaughters)) continue;
    if ((head == Heir.father || head == Heir.grandfather) && maleDesc) continue;
    if (musharraka && head == Heir.fullBrother) break;
    asaba = group;
    asabaHow = how;
    break;
  }

  final totals = <Heir, Frac>{};
  int? awlTo;
  var radd = false;
  var left = Frac.zero;
  if (sumFard > Frac.one) {
    // «العول»: every fixed share shrinks in proportion.
    awlTo = sumFard.n * (base ~/ sumFard.d);
    for (final e in fard.entries) {
      totals[e.key] = e.value / sumFard;
    }
    notes.add('زادت الفروض على التركة فـ«عالت» المسألة من ${_ar(base)} إلى ${_ar(awlTo)}: نقص نصيب كل صاحب فرض بقدر حصته.');
  } else {
    totals.addAll(fard);
    final rest = Frac.one - sumFard;
    if (asaba != null) {
      final heads = asaba.fold(0, (a, h) => a + c(h) * (h.male ? 2 : 1));
      for (final h in asaba) {
        totals[h] = (totals[h] ?? Frac.zero) + rest * Frac(c(h) * (h.male ? 2 : 1), heads);
      }
      if (fard.isEmpty) base = heads;
    } else if (rest > Frac.zero) {
      // «الرد»: what is left goes back to the fixed-share heirs other than the spouses, in proportion.
      final back = [for (final h in fard.keys) if (h != Heir.husband && h != Heir.wife) h];
      final sumBack = back.fold(Frac.zero, (a, h) => a + fard[h]!);
      if (back.isNotEmpty) {
        radd = true;
        for (final h in back) {
          totals[h] = fard[h]! + rest * fard[h]! / sumBack;
        }
        notes.add('بقي بعد الفروض شيء ولا عاصب، فـ«رُدّ» الباقي على أصحاب الفروض غير الزوجين بنسبة فروضهم.');
      } else {
        left = rest;
        notes.add('بقي ${_frac(rest)} من التركة ولا وارث غير ${husband ? 'الزوج' : 'الزوجة'}: يُعطى لذوي الأرحام (كأولاد البنات والأخوال والخالات) إن وُجدوا، '
            'وإلا رُدّ على ${husband ? 'الزوج' : 'الزوجة'} عند كثير من المتأخرين وبه العمل في محاكم كثيرة.');
      }
    }
  }

  // ── The rows.
  final shares = <HeirShare>[];
  for (final h in present) {
    final n = c(h);
    if (blockedBy.containsKey(h)) {
      shares.add(HeirShare(h, n, Frac.zero, 'محجوب ${blockedBy[h]}', 'لا يرث مع وجوده', blocked: true));
      continue;
    }
    final total = totals[h] ?? Frac.zero;
    final isAsaba = asaba?.contains(h) ?? false;
    final f = fard[h];
    String basis;
    var w = why[h] ?? '';
    if (f != null && isAsaba && awlTo == null) {
      basis = 'السدس فرضًا والباقي تعصيبًا';
    } else if (f != null) {
      final String name;
      if (musharraka && (h == Heir.fullBrother || h == Heir.fullSister || mat.contains(h))) {
        name = 'يشتركون في الثلث';
      } else if (grandmas.length > 1 && grandmas.contains(h)) {
        name = 'السدس بين الجدتين';
      } else if (mat.contains(h)) {
        name = mat.length > 1 ? 'الثلث بين الإخوة لأم' : fracName(matTotal);
      } else if (h == Heir.mother && why[h]!.contains('العمريتين')) {
        name = 'ثلث الباقي';
      } else {
        name = fracName(f);
      }
      basis = 'فرضًا: $name';
      if (radd && h != Heir.husband && h != Heir.wife) basis += ' والباقي ردًّا';
    } else if (isAsaba) {
      final mixed = asaba!.length > 1 && asaba.where((x) => c(x) > 0).length > 1;
      basis = asabaHow == 'مع البنات' ? 'تعصيبًا مع البنات' : 'تعصيبًا';
      w = asabaHow == 'مع البنات'
          ? 'الأخوات مع البنات عصبة، يأخذن ما بقي'
          : (mixed ? 'للذكر مثل حظ الأنثيين' : (total.isZero ? '' : 'يأخذ ما بقي بعد أصحاب الفروض'));
      if (total.isZero) w = 'عصبة، ولم يبق له شيء بعد أصحاب الفروض';
    } else {
      // A residuary of a lower rank than the one that takes the rest (cannot happen after blocking).
      basis = 'لا شيء';
    }
    if (awlTo != null && f != null) w = w.isEmpty ? 'ونقص بالعول' : '$w، ونقص بالعول';
    shares.add(HeirShare(h, n, total, basis, w));
  }

  // «تصح من»: the smallest base in which every heir's part is whole.
  var finalBase = 1;
  for (final s in shares) {
    if (!s.total.isZero) finalBase = _lcm(finalBase, s.each.d);
  }
  if (!left.isZero) finalBase = _lcm(finalBase, left.d);
  if (base == 0) base = finalBase;

  notes.add('تُقسم التركة بعد تجهيز الميت، ثم قضاء ديونه، ثم تنفيذ وصيته في حدود الثلث لغير وارث.');
  return Division(shares: shares, base: base, awlTo: awlTo, finalBase: finalBase, radd: radd, left: left, notes: notes);
}

const _digits = '٠١٢٣٤٥٦٧٨٩';
String _ar(int n) => '$n'.split('').map((d) => _digits[int.parse(d)]).join();
String _frac(Frac f) => '${_ar(f.n)}/${_ar(f.d)}';
