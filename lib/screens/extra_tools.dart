import 'dart:math' as math;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../data/repo.dart';
import '../routes.dart';
import '../services/prayer.dart' show gregMonths, weekdays;
import '../services/store.dart';
import '../services/tracker.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../widgets/ui.dart';
import 'life_tools.dart' show DayGrid, weekRow;
import 'mushaf.dart';
import 'surah_tools.dart' show QuizPage, SurahData, SurahQuestion;

// ───────────────────────────── خريطة عاداتي ─────────────────────────────

/// What «خريطة عاداتي» shows for one habit, counted from the tracker log ({date: {habits: {quran: true}}}).
class HabitMapData {
  /// The days drawn, oldest first: whole weeks from a Saturday up to today.
  final List<DateTime> days;
  /// The date keys, among [days], on which the habit was done.
  final Set<String> done;
  /// Days in a row up to today (or up to yesterday, while today is not logged yet).
  final int streak;
  /// The longest run of days in a row in the whole log.
  final int longest;
  /// Days done in the window, for every habit.
  final Map<String, int> perHabit;
  const HabitMapData({required this.days, required this.done, required this.streak, required this.longest, required this.perHabit});
}

HabitMapData habitMap(Map<String, dynamic> all, DateTime now, String habit, {int weeks = 18}) {
  final today = DateTime(now.year, now.month, now.day);
  final start = DateTime(today.year, today.month, today.day - weekRow(today) - 7 * (weeks - 1));
  final days = [for (var d = start; !d.isAfter(today); d = DateTime(d.year, d.month, d.day + 1)) d];
  bool did(DateTime d, String h) => ((all[dateKey(d)] as Map?)?['habits'] as Map?)?[h] == true;

  var streak = 0;
  for (var d = did(today, habit) ? today : DateTime(today.year, today.month, today.day - 1); did(d, habit); d = DateTime(d.year, d.month, d.day - 1)) {
    streak++;
  }
  // The longest run over every logged day, also those before the window.
  final logged = [
    for (final k in all.keys)
      if (((all[k] as Map?)?['habits'] as Map?)?[habit] == true && DateTime.tryParse(k) != null) DateTime.parse(k),
  ]..sort();
  var longest = 0, run = 0;
  DateTime? prev;
  for (final d in logged) {
    run = prev != null && DateTime(prev.year, prev.month, prev.day + 1) == d ? run + 1 : 1;
    longest = math.max(longest, run);
    prev = d;
  }
  return HabitMapData(
    days: days,
    done: {for (final d in days) if (did(d, habit)) dateKey(d)},
    streak: streak,
    longest: longest,
    perHabit: {for (final h in habits) h.$1: days.where((d) => did(d, h.$1)).length},
  );
}

/// «خريطة عاداتي»: one habit from «متابعة العبادات» over the last eighteen weeks, with its run of days and how
/// the nine habits compare. Tap a day to see what was done on it.
class HabitMapScreen extends StatefulWidget {
  const HabitMapScreen({super.key});
  @override
  State<HabitMapScreen> createState() => _HabitMapScreenState();
}

class _HabitMapScreenState extends State<HabitMapScreen> {
  Map<String, dynamic>? all;
  String habit = habits.first.$1;
  late DateTime picked;

  @override
  void initState() {
    super.initState();
    final n = DateTime.now();
    picked = DateTime(n.year, n.month, n.day);
    _load();
  }

  Future<void> _load() async {
    final a = await Tracker.all();
    final h = await Store.get<String>('habitMapHabit', habits.first.$1);
    if (mounted) {
      setState(() {
        all = a;
        if (habits.any((x) => x.$1 == h)) habit = h;
      });
    }
  }

  String _dayName(DateTime d) => '${weekdays[d.weekday % 7]} ${toAr(d.day)} ${gregMonths[d.month - 1]}';

  @override
  Widget build(BuildContext context) {
    final a = all;
    if (a == null) return const LoadingPage(title: 'خريطة عاداتي');
    final m = habitMap(a, DateTime.now(), habit);
    final name = habits.firstWhere((h) => h.$1 == habit).$2;
    final day = ((a[dateKey(picked)] as Map?)?['habits'] as Map?) ?? const {};
    final top = m.perHabit.values.fold(0, math.max);
    return AppPage(title: 'خريطة عاداتي', children: [
      HeroBanner(
        kicker: 'آخر ${toAr(m.days.length ~/ 7 + (m.days.length % 7 == 0 ? 0 : 1))} أسبوعًا',
        title: name,
        subtitle: 'كل مربع يوم، ويتلوّن اليوم الذي سجّلت فيه هذا العمل في «متابعة العبادات».',
        icon: Icons.grid_view_rounded,
        colors: G.dusk,
        stats: [(m.done.length, 'يوم'), (m.streak, 'متتالية الآن'), (m.longest, 'أطول سلسلة')],
      ),
      ChipBar<String>(
        items: [for (final h in habits) (h.$1, h.$2)],
        value: habit,
        onChanged: (h) {
          setState(() => habit = h);
          Store.set('habitMapHabit', h);
        },
      ),
      AppCard(
        padding: const EdgeInsets.all(S.md),
        child: DayGrid(
          days: m.days,
          picked: picked,
          onPick: (d) => setState(() => picked = d),
          level: (d) => m.done.contains(dateKey(d)) ? 5 : 0,
          label: (d) => '${_dayName(d)}: ${m.done.contains(dateKey(d)) ? 'تم' : 'لم يُسجَّل'}',
        ),
      ),
      AppCard(
        padding: const EdgeInsets.all(S.md),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(_dayName(picked), style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5, color: C.text)),
          const SizedBox(height: S.sm),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final h in habits) _HabitMark(name: h.$2, on: day[h.$1] == true),
          ]),
        ]),
      ),
      const SectionTitle('عاداتك كلها'),
      AppCard(
        padding: const EdgeInsets.symmetric(horizontal: S.md, vertical: S.sm),
        child: Column(children: [
          for (final h in habits)
            Semantics(
              button: true,
              selected: h.$1 == habit,
              child: InkWell(
                onTap: () {
                  setState(() => habit = h.$1);
                  Store.set('habitMapHabit', h.$1);
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 7),
                  child: Row(children: [
                    SizedBox(
                      width: 118,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: AlignmentDirectional.centerStart,
                        child: Text(h.$2, maxLines: 1, style: TextStyle(fontWeight: h.$1 == habit ? FontWeight.w900 : FontWeight.w700, color: h.$1 == habit ? C.primary : C.text)),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(child: LinearProgressIndicator(value: top == 0 ? 0 : m.perHabit[h.$1]! / top, minHeight: 8, borderRadius: BorderRadius.circular(9), backgroundColor: C.border)),
                    SizedBox(width: 40, child: Text(toAr(m.perHabit[h.$1]!), textAlign: TextAlign.end, style: mutedStyle.copyWith(fontSize: 13))),
                  ]),
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.only(top: 2, bottom: 4),
            child: Align(alignment: AlignmentDirectional.centerStart, child: Text('عدد الأيام التي سجّلت فيها كل عمل في هذه المدة. اضغط عملًا لتعرض خريطته.', style: mutedStyle.copyWith(fontSize: 12.5))),
          ),
        ]),
      ),
      AppButton('سجّل أعمال اليوم', icon: Icons.checklist_rounded, onPressed: () async {
        await go(context, routeFor('/tracker')!);
        _load();
      }),
      Text('الخريطة تعرض ما سجّلته أنت فقط، وهي محفوظة على هاتفك.', style: mutedStyle.copyWith(fontSize: 12)),
    ]);
  }
}

class _HabitMark extends StatelessWidget {
  final String name;
  final bool on;
  const _HabitMark({required this.name, required this.on});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(color: on ? C.primarySoft : C.card, borderRadius: BorderRadius.circular(R.md), border: Border.all(color: C.border)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(on ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded, size: 16, color: on ? C.primary : C.muted),
          const SizedBox(width: 6),
          Text(name, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: on ? C.text : C.muted)),
        ]),
      );
}

// ───────────────────────────── اختبار المصطلحات ─────────────────────────────

String _bare(String s) => s.replaceAll(RegExp('[ً-ٰٟـ]'), '').replaceAll(RegExp('[أإآٱ]'), 'ا');

/// Two terms where one holds the other («التوحيد» and «توحيد الربوبية»): never offered against each other.
bool termsClose(String a, String b) {
  final x = _bare(a), y = _bare(b);
  String core(String s) => s.startsWith('ال') ? s.substring(2) : s;
  return x.contains(core(y)) || y.contains(core(x));
}

/// «اختبار المصطلحات»: ten questions from «معجم المصطلحات الشرعية»: the meaning of a term, or the term for a
/// meaning. The wrong options come from the same field, so they are worth reading.
List<SurahQuestion> glossaryQuestions(List<dynamic> terms, List<dynamic> cats, math.Random r) {
  final order = List.generate(terms.length, (i) => i)..shuffle(r);
  String t(int i) => terms[i]['t'] as String;
  String d(int i) => terms[i]['d'] as String;
  String cat(int i) => (cats.where((c) => c['id'] == terms[i]['c']).firstOrNull?['title'] ?? '') as String;
  return [
    for (var i = 0; i < 10 && i < order.length; i++)
      () {
        final k = order[i];
        final far = [
          for (var j = 0; j < terms.length; j++)
            if (j != k && !termsClose(t(k), t(j))) j,
        ]..shuffle(r);
        final same = far.where((j) => terms[j]['c'] == terms[k]['c']).toList();
        final others = [...same, ...far.where((j) => terms[j]['c'] != terms[k]['c'])].take(3).toList();
        final note = 'من باب: ${cat(k)}';
        // A meaning that names its own term would give the answer away: ask for the meaning instead.
        final gives = _bare(d(k)).contains(_bare(t(k)).replaceAll(RegExp(r'\s*\(.*\)$'), ''));
        return i.isEven || gives
            ? SurahQuestion(ask: 'ما معنى «${t(k)}»؟', answer: d(k), options: [d(k), for (final j in others) d(j)]..shuffle(r), note: note, wrapOptions: true)
            : SurahQuestion(ask: 'أي مصطلح معناه: «${d(k)}»؟', answer: t(k), options: [t(k), for (final j in others) t(j)]..shuffle(r), note: note);
      }(),
  ];
}

class GlossaryQuizScreen extends StatefulWidget {
  const GlossaryQuizScreen({super.key});
  @override
  State<GlossaryQuizScreen> createState() => _GlossaryQuizScreenState();
}

class _GlossaryQuizScreenState extends State<GlossaryQuizScreen> {
  Map? data;

  @override
  void initState() {
    super.initState();
    Repo.load('glossary').then((v) => mounted ? setState(() => data = v as Map) : null);
  }

  @override
  Widget build(BuildContext context) {
    final g = data;
    if (g == null) return const LoadingPage(title: 'اختبار المصطلحات');
    return QuizPage(title: 'اختبار المصطلحات', bestKey: 'glossaryQuizBest', make: (r) => glossaryQuestions(g['TERMS'] as List, g['CATEGORIES'] as List, r));
  }
}

// ───────────────────────────── رتّب الآيات ─────────────────────────────

/// A few ayahs that follow each other in one surah, for «رتّب الآيات».
class AyahRun {
  final int surah, from, page;
  final List<String> texts;
  const AyahRun({required this.surah, required this.from, required this.page, required this.texts});
}

/// A run of [size] ayahs, each of them different from the others and short enough to read on a card. With
/// [juzAmma] it comes from the last juz' only.
AyahRun pickRun(SurahData d, math.Random r, {required bool juzAmma, int size = 4}) {
  final pool = d.surahs.where((s) => s.ayahs >= size && (!juzAmma || s.n >= 78)).toList();
  AyahRun? last;
  for (var tries = 0; tries < 300; tries++) {
    final s = pool[r.nextInt(pool.length)];
    final from = 1 + r.nextInt(s.ayahs - size + 1);
    final ayahs = [for (var i = 0; i < size; i++) d.ayah(s.n, from + i)];
    if (ayahs.any((a) => a == null)) continue;
    final texts = [for (final a in ayahs) a!.$2];
    if (texts.map(_bare).toSet().length < size) continue;
    last = AyahRun(surah: s.n, from: from, page: ayahs.first!.$1, texts: texts);
    // Long ayahs make cards that are hard to compare: keep looking, but settle for them in the end.
    if (texts.every((t) => t.length <= 110)) return last;
  }
  return last!;
}

/// «رتّب الآيات»: four ayahs that follow each other, shuffled; tap them in their order in the mushaf.
class AyahOrderScreen extends StatefulWidget {
  /// A fixed source of chance, for tests.
  final math.Random? random;
  const AyahOrderScreen({super.key, this.random});
  @override
  State<AyahOrderScreen> createState() => AyahOrderScreenState();
}

class AyahOrderScreenState extends State<AyahOrderScreen> {
  late final math.Random _r = widget.random ?? math.Random();
  SurahData? data;
  AyahRun? run;
  /// The cards as drawn: indexes into the run's ayahs.
  List<int> order = [];
  int placed = 0, mistakes = 0;
  int? wrong;
  bool juzAmma = true;
  int rounds = 0, streak = 0, best = 0;

  @override
  void initState() {
    super.initState();
    Future.wait([SurahData.load(), Store.get<bool>('ayahOrderAmma', true), Store.get<int>('ayahOrderBest', 0)]).then((v) {
      if (!mounted) return;
      setState(() {
        data = v[0] as SurahData;
        juzAmma = v[1] as bool;
        best = v[2] as int;
        _next();
      });
    });
  }

  void _next() {
    final x = pickRun(data!, _r, juzAmma: juzAmma);
    final o = List.generate(x.texts.length, (i) => i);
    do {
      o.shuffle(_r);
    } while (o.indexed.every((e) => e.$1 == e.$2));
    run = x;
    order = o;
    placed = 0;
    mistakes = 0;
    wrong = null;
  }

  void _tap(int i) {
    final x = run!;
    if (placed >= x.texts.length || i < placed) return;
    if (i != placed) {
      HapticFeedback.heavyImpact();
      setState(() {
        wrong = i;
        mistakes++;
      });
      return;
    }
    HapticFeedback.selectionClick();
    setState(() {
      wrong = null;
      placed++;
      if (placed == x.texts.length) {
        rounds++;
        streak = mistakes == 0 ? streak + 1 : 0;
        if (streak > best) {
          best = streak;
          Store.set('ayahOrderBest', best);
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final d = data, x = run;
    if (d == null || x == null) return const LoadingPage(title: 'رتّب الآيات');
    final s = d.surahs[x.surah - 1];
    final done = placed == x.texts.length;
    // Once done, the ayahs are shown in their order, to be read as they are in the mushaf.
    final cards = done ? List.generate(x.texts.length, (i) => i) : order;
    return AppPage(title: 'رتّب الآيات', children: [
      HeroBanner(
        kicker: 'لعبة للحفظ والمراجعة',
        title: 'رتّب الآيات',
        subtitle: 'أربع آيات متتالية من سورة واحدة. اضغطها بترتيبها في المصحف.',
        icon: Icons.sort_rounded,
        colors: G.sky,
        stats: [(rounds, 'جولة'), (streak, 'بلا خطأ الآن'), (best, 'أفضل سلسلة')],
      ),
      ChipBar<bool>(
        items: const [(true, 'جزء عمّ'), (false, 'كل المصحف')],
        value: juzAmma,
        onChanged: (v) {
          Store.set('ayahOrderAmma', v);
          setState(() {
            juzAmma = v;
            _next();
          });
        },
      ),
      Row(children: [
        Expanded(child: Text('من سورة ${s.short}', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5, color: C.text))),
        Text('الأخطاء: ${toAr(mistakes)}', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, color: mistakes == 0 ? C.muted : C.danger)),
      ]),
      for (final i in cards)
        Semantics(
          button: !done && i >= placed,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => _tap(i),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: S.md, vertical: 10),
              decoration: BoxDecoration(
                color: i < placed ? C.primarySoft : (wrong == i ? C.roseSoft : C.card),
                borderRadius: BorderRadius.circular(R.md),
                border: Border.all(color: i < placed ? C.primary : (wrong == i ? C.danger : C.border), width: 1.5),
              ),
              child: Row(children: [
                Container(
                  width: 28,
                  height: 28,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: i < placed ? C.primaryFill : null, border: i < placed ? null : Border.all(color: C.border, width: 1.5)),
                  child: i < placed ? Text(toAr(done ? x.from + i : i + 1), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 12.5)) : null,
                ),
                const SizedBox(width: 10),
                Expanded(child: Text(x.texts[i], style: quranStyle.copyWith(fontSize: 19, height: 1.8))),
              ]),
            ),
          ),
        ),
      if (done) ...[
        AppCard(
          color: C.primarySoft,
          padding: const EdgeInsets.all(S.md),
          child: Text(
            '${mistakes == 0 ? 'أحسنت! رتّبتها بلا خطأ.' : 'تم الترتيب.'} سورة ${s.short}، الآيات ${toAr(x.from)} إلى ${toAr(x.from + x.texts.length - 1)}.',
            style: TextStyle(fontWeight: FontWeight.w700, color: C.text, height: 1.6),
          ),
        ),
        AppButton('جولة جديدة', icon: Icons.refresh_rounded, onPressed: () => setState(_next)),
        AppButton('افتحها في المصحف', icon: Icons.menu_book_rounded, outline: true, onPressed: () => go(context, MushafScreen(page: x.page))),
      ] else
        AppButton('آيات أخرى', icon: Icons.shuffle_rounded, outline: true, onPressed: () => setState(_next)),
      Text('الآيات من نص المصحف الذي يعرضه التطبيق (رواية حفص عن عاصم).', style: mutedStyle.copyWith(fontSize: 12)),
    ]);
  }
}
