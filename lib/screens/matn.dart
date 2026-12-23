import 'dart:async';

import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:material_ui/material_ui.dart';

import '../data/repo.dart';
import '../routes.dart';
import '../services/player.dart';
import '../services/store.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../util/search_match.dart';
import '../widgets/download_button.dart';
import '../widgets/highlight.dart';
import '../widgets/share_card.dart';
import '../widgets/ui.dart';
import 'listen.dart' show PlayerSeekBar, showNowPlaying;
import 'podcasts.dart' show formatDuration;

const versesN = Noun('بيت واحد', 'بيتان', 'أبيات', 'بيتًا');
const parasN = Noun('فقرة واحدة', 'فقرتان', 'فقرات', 'فقرة');
const lessonsN = Noun('درس واحد', 'درسان', 'دروس', 'درسًا');
const hoursN = Noun('ساعة واحدة', 'ساعتان', 'ساعات', 'ساعة');
const textsN = Noun('متن واحد', 'متنان', 'متون', 'متنًا');
const explsN = Noun('شرح واحد', 'شرحان', 'شروح', 'شرحًا');
const _mutunColors = [Color(0xFF6B4A2B), Color(0xFF452E18)];

Color _hex(String h) => Color(int.parse('FF${h.replaceAll('#', '')}', radix: 16));

/// An explanation of a text: who gives it, and its lessons.
class Explanation {
  final String id, sheikh, title, note;
  final List<MLesson> lessons;
  Explanation(this.id, this.sheikh, this.title, this.note, this.lessons);
}

/// One lesson of an explanation: its file, length, the units it explains, and where in it some
/// units are read ([marks], seconds → unit, found by listening to samples of the lesson).
class MLesson {
  final String matn, matnTitle, expl, sheikh;
  final int n, dur;
  final String url;
  final int? from, to;
  final String? note;
  final List<(double, int)> marks;

  /// It goes over again what earlier lessons explained (another sitting on the same units).
  final bool again;
  const MLesson({
    this.matn = 'nuniyya',
    this.matnTitle = 'النونية',
    this.expl = '1',
    this.sheikh = 'الشيخ محمد بن صالح العثيمين',
    required this.n,
    required this.dur,
    required this.url,
    this.from,
    this.to,
    this.note,
    this.marks = const [],
    this.again = false,
  });

  /// «الأبيات ٨ إلى ٢٥», or what the lesson holds when no unit was placed in it.
  String range(bool poem) =>
      from == null ? (note ?? '') : '${again ? 'يعيد فيه شرح ' : ''}${poem ? 'الأبيات' : 'الفقرات'} ${toAr(from! + 1)} إلى ${toAr(to! + 1)}';

  bool has(int u) => from != null && to != null && u >= from! && u <= to!;

  String get route => '/matn/$matn?e=$expl&l=$n';
  Track get track => Track(id: 'matn-$matn-$expl-$n', title: 'شرح $matnTitle: الدرس ${toAr(n)}', subtitle: sheikh, url: url, route: route);

  /// The unit explained about [s] seconds in: the last one heard, moving on between two far apart.
  int? unitAt(double s) {
    if (marks.isEmpty) return null;
    if (s < marks.first.$1) return from;
    for (var i = 0; i < marks.length; i++) {
      final (t, v) = marks[i];
      if (i + 1 == marks.length || marks[i + 1].$1 > s) {
        if (i + 1 == marks.length) return v;
        final (t2, v2) = marks[i + 1];
        if (v2 - v <= 1 || t2 <= t) return v;
        return v + ((s - t) / (t2 - t) * (v2 - v)).floor();
      }
    }
    return marks.last.$2;
  }

  /// About where in the lesson unit [v] is explained.
  double timeOf(int v) {
    if (marks.isEmpty) return 0;
    for (final (t, x) in marks) {
      if (x == v) return t;
    }
    final (t0, v0) = marks.first;
    if (v < v0) return from == null || v0 <= from! ? 0 : t0 * (v - from!) / (v0 - from!);
    for (var i = 0; i + 1 < marks.length; i++) {
      final (t, a) = marks[i];
      final (t2, b) = marks[i + 1];
      if (v > a && v < b) return t + (t2 - t) * (v - a) / (b - a);
    }
    final (tl, vl) = marks.last;
    final end = to ?? vl;
    return end <= vl ? tl : tl + (dur - tl) * (v - vl) / (end - vl + 1);
  }
}

/// What the list of texts shows of one, from assets/data/mutun.json.
class MatnInfo {
  final String id, title, full, by, hint;
  final bool poem;
  final List<Color> colors;
  final int units;
  final List<(String title, String sheikh, int lessons, double hours)> explanations;
  MatnInfo(this.id, this.title, this.full, this.by, this.hint, this.poem, this.colors, this.units, this.explanations);

  static List<MatnInfo>? _cache;
  static Future<List<MatnInfo>> all() async {
    if (_cache != null) return _cache!;
    return _cache = [
      for (final m in (await Repo.load('mutun')) as List)
        MatnInfo(
          '${m['id']}',
          '${m['title']}',
          '${m['full']}',
          '${m['by']}',
          '${m['hint']}',
          m['kind'] == 'poem',
          [for (final c in m['colors'] as List) _hex('$c')],
          (m['units'] as num).toInt(),
          [for (final e in m['explanations'] as List) ('${e['title']}', '${e['sheikh']}', (e['lessons'] as num).toInt(), (e['hours'] as num).toDouble())],
        ),
    ];
  }
}

/// A text with its explanations (assets/data/matn_ID.json (ID the text's id), built by tool/build_mutun.mjs): a poem's
/// units are verses of two halves, a prose text's are a sentence or two each.
class Matn {
  final String id, title, full, author, by, hint;
  final bool poem;
  final List<Color> colors;
  final List<(int, String)> sections;
  final List<List<String>> units;
  final List<Explanation> explanations;
  Matn(this.id, this.title, this.full, this.author, this.by, this.hint, this.poem, this.colors, this.sections, this.units, this.explanations);

  static final _cache = <String, Matn>{};
  static Future<Matn> load(String id) async {
    if (_cache[id] != null) return _cache[id]!;
    final j = await Repo.load('matn_$id') as Map;
    final title = '${j['title']}';
    return _cache[id] = Matn(
      id,
      title,
      '${j['full']}',
      '${j['author']}',
      '${j['by']}',
      '${j['hint']}',
      j['kind'] == 'poem',
      [for (final c in j['colors'] as List) _hex('$c')],
      [for (final s in j['sections'] as List) ((s[0] as num).toInt(), '${s[1]}')],
      [for (final u in j['units'] as List) u is List ? [for (final x in u) '$x'] : ['$u']],
      [
        for (final e in j['explanations'] as List)
          Explanation('${e['id']}', '${e['sheikh']}', '${e['title']}', '${e['note']}', [
            for (final l in e['lessons'] as List)
              MLesson(
                matn: id,
                matnTitle: title,
                expl: '${e['id']}',
                sheikh: '${e['sheikh']}',
                n: (l['n'] as num).toInt(),
                dur: (l['d'] as num).toInt(),
                url: '${e['base']}${l['f']}',
                from: (l['from'] as num?)?.toInt(),
                to: (l['to'] as num?)?.toInt(),
                note: l['note'] as String?,
                marks: [for (final m in (l['m'] as List?) ?? const []) ((m[0] as num).toDouble(), (m[1] as num).toInt())],
                again: l['again'] == 1,
              ),
          ]),
      ],
    );
  }

  /// Every text, in the list's order.
  static Future<List<Matn>> loadAll() async => [for (final i in await MatnInfo.all()) await load(i.id)];

  Explanation expl(String id) => explanations.firstWhere((e) => e.id == id, orElse: () => explanations.first);

  /// «البيت ٣» or «الفقرة ٣».
  String unitName(int u) => '${poem ? 'البيت' : 'الفقرة'} ${toAr(u + 1)}';
  Noun get unitsN => poem ? versesN : parasN;
  String get wholeLabel => poem ? 'القصيدة كاملة' : 'المتن كاملًا';
  String get source => '$full ل$author';

  List<Track> tracks(Explanation e) => [for (final l in e.lessons) l.track];

  /// The section unit [u] is in.
  String sectionOf(int u) {
    var t = '';
    for (final (first, title) in sections) {
      if (first > u) break;
      t = title;
    }
    return t;
  }

  MLesson? lessonFor(int u, [Explanation? e]) {
    for (final l in (e ?? explanations.first).lessons) {
      if (l.has(u)) return l;
    }
    return null;
  }

  /// Each unit as it is searched: a verse's halves apart, and joined (a word may run over the middle).
  late final List<String> keys = [for (final u in units) u.length == 2 ? '${searchKey(u.join(' '))} ${searchKey(u.join())}' : searchKey(u.join(' '))];

  String text(int u) => units[u].join('\n');

  String credit(Explanation e) =>
      'النص: «$full» ل$author رحمه الله، من مشروع OpenITI (CC BY-NC-SA 4.0).\n'
      'الشرح: ${e.sheikh} رحمه الله${explanations.length > 1 ? '، ${e.title}${e.note.isEmpty ? '' : ' (${e.note})'}' : ''}، والصوت من أرشيف الإنترنت.';
}

/// Plays [l] (the others of its explanation after it), from about where [unit] is explained when given.
Future<void> playLesson(Matn m, MLesson l, {int? unit}) async {
  unawaited(Store.set('matnLast.${m.id}.${l.expl}', l.n));
  if (Player.current.value?.id != l.track.id) await Player.play(l.track, queue: m.tracks(m.expl(l.expl)));
  if (unit != null) await Player.seek(Duration(milliseconds: (l.timeOf(unit) * 1000).round()));
  if (!Player.audio.playing) await Player.resume();
}

/// A section heading of a text, between two thin lines.
class SectionTitle extends StatelessWidget {
  final String title;
  const SectionTitle(this.title, {super.key});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: S.lg, bottom: S.sm),
        child: Row(children: [
          Expanded(child: Divider(color: C.border, height: 1)),
          Flexible(
            flex: 4,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: S.sm),
              child: Text(title, textAlign: TextAlign.center, style: TextStyle(color: C.primary, fontWeight: FontWeight.w800, fontSize: 14.5, height: 1.6)),
            ),
          ),
          Expanded(child: Divider(color: C.border, height: 1)),
        ]),
      );
}

/// A unit: its number in a ring, then a verse's two halves (the first at the start, the second at the
/// end) or a paragraph. [now] is the unit being explained (gold ring and edge), [past] one already
/// explained (dimmed).
class UnitRow extends StatelessWidget {
  final Matn m;
  final int u;
  final bool now, past;
  final List<String> words;
  final VoidCallback? onTap;
  const UnitRow(this.m, this.u, {super.key, this.now = false, this.past = false, this.words = const [], this.onTap});

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      fontFamily: F.serif,
      fontSize: m.poem ? 19 : 18,
      height: m.poem ? 1.75 : 1.9,
      color: past ? C.muted : C.text,
      fontWeight: now ? FontWeight.w700 : FontWeight.w400,
    );
    final unit = m.units[u];
    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      decoration: BoxDecoration(
        color: now ? C.goldSoft : Colors.transparent,
        borderRadius: BorderRadius.circular(R.md),
        border: BorderDirectional(start: BorderSide(color: now ? C.gold : Colors.transparent, width: 3)),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(R.md),
          onTap: onTap,
          onLongPress: () => unitActions(context, m, u),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: S.sm, vertical: 8),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(
                width: 30,
                height: 30,
                margin: const EdgeInsets.only(top: 4),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: now ? C.gold : null,
                  border: Border.all(color: now ? C.gold : C.border),
                ),
                child: FittedBox(
                  child: Padding(
                    padding: const EdgeInsets.all(3),
                    child: Text(toAr(u + 1), style: TextStyle(color: now ? Colors.white : C.muted, fontSize: 11, fontWeight: FontWeight.w700)),
                  ),
                ),
              ),
              const SizedBox(width: S.sm),
              Expanded(
                child: unit.length == 2
                    ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        Text.rich(highlighted(unit[0], words, style), textAlign: TextAlign.start),
                        Text.rich(highlighted(unit[1], words, style), textAlign: TextAlign.end),
                      ])
                    : Text.rich(highlighted(unit.join(' '), words, style), textAlign: TextAlign.start),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// A long press on a unit: hear its explanation, share it as a picture, copy it.
Future<void> unitActions(BuildContext context, Matn m, int u, [Explanation? e]) => showModalBottomSheet(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) {
        final ex = e ?? m.explanations.first;
        final l = m.lessonFor(u, ex);
        final source = '${m.source}، ${m.unitName(u)}';
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(S.lg, 0, S.lg, S.lg),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('${m.title}، ${m.unitName(u)}', style: TextStyle(color: C.gold, fontWeight: FontWeight.w800)),
              Text(m.text(u), style: TextStyle(fontFamily: F.serif, fontSize: 19, height: 1.8, color: C.text)),
              const SizedBox(height: S.md),
              if (l != null) ...[
                AppButton('اسمع شرحه في الدرس ${toAr(l.n)}', icon: Icons.headphones_rounded, onPressed: () {
                  Navigator.pop(ctx);
                  go(context, MatnLessonScreen(id: m.id, expl: ex.id, n: l.n, unit: u, autoplay: true));
                }),
                const SizedBox(height: S.sm),
              ],
              AppButton('شاركه صورة', icon: Icons.image_rounded, outline: true, onPressed: () {
                Navigator.pop(ctx);
                shareCard(context, ShareContent(label: 'من ${m.title}', text: m.text(u), source: source));
              }),
              const SizedBox(height: S.sm),
              AppButton('انسخه', icon: Icons.copy_rounded, outline: true, onPressed: () {
                Clipboard.setData(ClipboardData(text: '${m.text(u)}\n($source)'));
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m.poem ? 'نُسخ البيت' : 'نُسخت الفقرة'), duration: const Duration(seconds: 2)));
              }),
            ]),
          ),
        );
      },
    );

InputDecoration _searchBox(String hint, String q, VoidCallback clear) => InputDecoration(
      hintText: hint,
      prefixIcon: const Icon(Icons.search_rounded),
      suffixIcon: q.isEmpty ? null : IconButton(onPressed: clear, icon: const Icon(Icons.close_rounded)),
      filled: true,
      fillColor: C.card,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(R.md), borderSide: BorderSide(color: C.border)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(R.md), borderSide: BorderSide(color: C.border)),
    );

/// «المتون المشروحة»: the texts with a sheikh's audio explanation, and a search through all of them.
class MutunScreen extends StatefulWidget {
  const MutunScreen({super.key});
  @override
  State<MutunScreen> createState() => _MutunScreenState();
}

class _MutunScreenState extends State<MutunScreen> {
  List<MatnInfo>? list;
  List<Matn>? texts; // loaded for the first search
  String? error;
  String q = '';
  final ctl = TextEditingController();

  @override
  void initState() {
    super.initState();
    MatnInfo.all().then((x) {
      if (mounted) setState(() => list = x);
    }).catchError((Object _) {
      if (mounted) setState(() => error = 'تعذّر تحميل المتون، أعد فتح التطبيق.');
    });
  }

  @override
  void dispose() {
    ctl.dispose();
    super.dispose();
  }

  void _search(String v) {
    setState(() => q = v);
    if (texts == null && v.trim().isNotEmpty) {
      Matn.loadAll().then((x) {
        if (mounted) setState(() => texts = x);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final list = this.list;
    if (list == null) return error == null ? const LoadingPage(title: 'المتون المشروحة') : AppPage(title: 'المتون المشروحة', children: [Text(error!, style: mutedStyle)]);
    final words = searchWords(q);
    final texts = this.texts;
    final hits = <(Matn, int)>[if (words.isNotEmpty && texts != null) for (final m in texts) for (var u = 0; u < m.units.length; u++) (m, u)];
    final found = words.isEmpty || texts == null ? null : findIn(hits, words, key: (h) => h.$1.keys[h.$2], phrase: searchKey(q), limit: 300);
    return AppPage(
      title: 'المتون المشروحة',
      children: [
        HeroBanner(
          kicker: 'اسمع الشرح والنص أمامك',
          title: 'المتون المشروحة',
          subtitle: 'متون العقيدة بشرح الشيخ محمد بن صالح العثيمين رحمه الله صوتًا، يتلوّن ما يشرحه الشيخ وهو يتكلم، وكل كلمة فيها تُبحث',
          icon: Icons.history_edu_rounded,
          colors: _mutunColors,
          stats: [(list.length, 'متون'), (list.fold(0, (a, m) => a + m.explanations.fold(0, (b, e) => b + e.$3)), 'درسًا')],
        ),
        TextField(
          controller: ctl,
          onChanged: _search,
          decoration: _searchBox('ابحث في كل المتون: التوحيد، الشفاعة، العرش…', q, () {
            ctl.clear();
            _search('');
          }),
        ),
        if (words.isNotEmpty && found == null)
          const Center(child: Padding(padding: EdgeInsets.all(S.lg), child: CircularProgressIndicator()))
        else if (found != null) ...[
          Text(found.total == 0 ? 'لا توجد نتائج بهذه الكلمات، جرّب كلمة أخرى' : arCount(found.total, const Noun('نتيجة واحدة', 'نتيجتان', 'نتائج', 'نتيجة')), style: mutedStyle),
          for (final (m, u) in found.items) _result(m, u, words),
        ] else
          for (final i in list) _MatnCard(i),
      ],
    );
  }

  Widget _result(Matn m, int u, List<String> words) {
    final l = m.lessonFor(u);
    return AppCard(
      padding: const EdgeInsets.fromLTRB(S.sm, S.sm, S.sm, S.xs),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: S.sm),
          child: Text(
            [m.title, m.sectionOf(u)].where((x) => x.isNotEmpty).join('، '),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: C.gold, fontWeight: FontWeight.w700, fontSize: 12),
          ),
        ),
        UnitRow(m, u, words: words, onTap: () => unitActions(context, m, u)),
        if (l != null)
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: TextButton.icon(
              onPressed: () => go(context, MatnLessonScreen(id: m.id, expl: l.expl, n: l.n, unit: u, autoplay: true)),
              icon: const Icon(Icons.headphones_rounded, size: 18),
              label: Text('اسمع شرحه: الدرس ${toAr(l.n)}'),
            ),
          ),
      ]),
    );
  }
}

class _MatnCard extends StatelessWidget {
  final MatnInfo m;
  const _MatnCard(this.m);
  @override
  Widget build(BuildContext context) {
    final lessons = m.explanations.fold(0, (a, e) => a + e.$3);
    final hours = m.explanations.fold(0.0, (a, e) => a + e.$4);
    return AppCard(
      padding: const EdgeInsets.all(S.md),
      onTap: () => go(context, MatnScreen(id: m.id)),
      child: Row(children: [
        Container(
          width: 54,
          height: 54,
          alignment: Alignment.center,
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(R.md), gradient: LinearGradient(colors: m.colors)),
          child: Icon(m.poem ? Icons.history_edu_rounded : Icons.menu_book_rounded, color: Colors.white, size: 28),
        ),
        const SizedBox(width: S.md),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(m.title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
            Text(m.by, style: TextStyle(color: C.primary, fontWeight: FontWeight.w700, fontSize: 12.5)),
            Text(
              [
                arCount(m.units, m.poem ? versesN : parasN),
                arCount(lessons, lessonsN),
                if (m.explanations.length > 1) arCount(m.explanations.length, explsN),
                '${arCount(hours.round(), hoursN)} تقريبًا',
              ].join('، '),
              style: mutedStyle.copyWith(fontSize: 12),
            ),
          ]),
        ),
        Icon(Icons.chevron_left_rounded, color: C.muted),
      ]),
    );
  }
}

/// One text: its lessons, the whole text with its sections, and a search through it. With more than
/// one explanation, chips choose whose lessons show.
class MatnScreen extends StatefulWidget {
  final String id;
  final String? expl;
  const MatnScreen({super.key, required this.id, this.expl});
  @override
  State<MatnScreen> createState() => _MatnScreenState();
}

class _MatnScreenState extends State<MatnScreen> {
  Matn? m;
  String? error;
  late String expl = widget.expl ?? '1';
  int tab = 0;
  int? last;
  String q = '';
  final ctl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    ctl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final x = await Matn.load(widget.id);
      final chosen = widget.expl ?? await Store.get<String>('matnExpl.${widget.id}', x.explanations.first.id);
      final l = await Store.get<int?>('matnLast.${widget.id}.$chosen', null);
      if (!mounted) return;
      setState(() {
        m = x;
        expl = x.expl(chosen).id;
        last = l;
      });
    } catch (_) {
      if (mounted) setState(() => error = 'تعذّر تحميل المتن، أعد فتح التطبيق.');
    }
  }

  Future<void> _choose(String id) async {
    unawaited(Store.set('matnExpl.${widget.id}', id));
    final l = await Store.get<int?>('matnLast.${widget.id}.$id', null);
    if (mounted) {
      setState(() {
        expl = id;
        last = l;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final m = this.m;
    if (m == null) return error == null ? const LoadingPage(title: 'المتون المشروحة') : AppPage(title: 'المتون المشروحة', children: [Text(error!, style: mutedStyle)]);
    final e = m.expl(expl);
    final words = searchWords(q);
    final found = words.isEmpty ? null : findIn(List<int>.generate(m.units.length, (i) => i), words, key: (u) => m.keys[u], phrase: searchKey(q), limit: 300);
    // The rows under the header: search results, the lessons, or the text with its sections.
    final List<Widget Function()> rows;
    if (found != null) {
      rows = [for (final u in found.items) () => _result(m, e, u, words)];
    } else if (tab == 0) {
      rows = [for (final l in e.lessons) () => _LessonCard(m, l, last: l.n == last, onBack: _load)];
    } else {
      rows = [];
      var s = 0;
      for (var u = 0; u < m.units.length; u++) {
        while (s < m.sections.length && m.sections[s].$1 == u) {
          final title = m.sections[s].$2;
          rows.add(() => SectionTitle(title));
          s++;
        }
        final x = u;
        rows.add(() => UnitRow(m, x, onTap: () => unitActions(context, m, x, e)));
      }
    }
    return Scaffold(
      appBar: AppBar(title: Text(m.title)),
      body: ListView.builder(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.fromLTRB(S.lg, S.sm, S.lg, 48),
        itemCount: rows.length + 2,
        itemBuilder: (_, i) {
          if (i == 0) return _header(m, e, found);
          if (i == rows.length + 1) return Padding(padding: const EdgeInsets.only(top: S.lg), child: Text(m.credit(e), style: mutedStyle.copyWith(fontSize: 11.5)));
          return Padding(padding: EdgeInsets.only(bottom: found == null && tab == 1 ? 0 : S.md), child: rows[i - 1]());
        },
      ),
    );
  }

  Widget _header(Matn m, Explanation e, ({int total, List<int> items})? found) {
    final lastLesson = last == null ? null : e.lessons.where((l) => l.n == last).firstOrNull;
    return Padding(
      padding: const EdgeInsets.only(bottom: S.md),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        HeroBanner(
          kicker: m.by,
          title: m.title,
          subtitle: '${m.full}، بشرح ${e.sheikh} رحمه الله صوتًا، و${m.poem ? 'الأبيات' : 'المتن'} أمامك وهو يشرح',
          icon: m.poem ? Icons.history_edu_rounded : Icons.menu_book_rounded,
          colors: m.colors,
          stats: [(m.units.length, m.poem ? 'بيتًا' : 'فقرة'), (e.lessons.length, 'درسًا')],
        ),
        if (m.explanations.length > 1) ...[
          const SizedBox(height: S.md),
          Text('اختر الشرح', style: mutedStyle.copyWith(fontSize: 12.5)),
          const SizedBox(height: S.xs),
          ChipBar<String>(items: [for (final x in m.explanations) (x.id, x.title)], value: e.id, onChanged: _choose),
          if (e.note.isNotEmpty) Text('${e.sheikh}، ${e.note}، ${arCount(e.lessons.length, lessonsN)}', style: mutedStyle.copyWith(fontSize: 12)),
        ],
        if (lastLesson != null) ...[
          const SizedBox(height: S.md),
          AppButton('أكمل الاستماع: الدرس ${toAr(lastLesson.n)}', icon: Icons.play_arrow_rounded, onPressed: () async {
            await go(context, MatnLessonScreen(id: m.id, expl: e.id, n: lastLesson.n, autoplay: true));
            _load();
          }),
        ],
        const SizedBox(height: S.md),
        TextField(
          controller: ctl,
          onChanged: (v) => setState(() => q = v),
          decoration: _searchBox(m.hint, q, () => setState(() {
                ctl.clear();
                q = '';
              })),
        ),
        const SizedBox(height: S.sm),
        if (found != null)
          Text(found.total == 0 ? 'لا توجد نتائج بهذه الكلمات، جرّب كلمة أخرى' : arCount(found.total, m.unitsN), style: mutedStyle)
        else
          ChipBar<int>(items: [(0, 'الدروس الصوتية'), (1, m.wholeLabel)], value: tab, onChanged: (v) => setState(() => tab = v)),
        if (found == null && tab == 1) ...[
          const SizedBox(height: S.sm),
          Text('اضغط أي ${m.poem ? 'بيت' : 'فقرة'} لتسمع شرحه${m.poem ? '' : 'ا'} أو تشاركه${m.poem ? '' : 'ا'} صورة.', style: mutedStyle),
        ],
      ]),
    );
  }

  Widget _result(Matn m, Explanation e, int u, List<String> words) {
    final l = m.lessonFor(u, e);
    return AppCard(
      padding: const EdgeInsets.fromLTRB(S.sm, S.sm, S.sm, S.xs),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (m.sectionOf(u).isNotEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: S.sm),
            child: Text(m.sectionOf(u), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: C.gold, fontWeight: FontWeight.w700, fontSize: 12)),
          ),
        UnitRow(m, u, words: words, onTap: () => unitActions(context, m, u, e)),
        if (l != null)
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: TextButton.icon(
              onPressed: () => go(context, MatnLessonScreen(id: m.id, expl: e.id, n: l.n, unit: u, autoplay: true)),
              icon: const Icon(Icons.headphones_rounded, size: 18),
              label: Text('اسمع شرحه: الدرس ${toAr(l.n)}'),
            ),
          ),
      ]),
    );
  }
}

class _LessonCard extends StatelessWidget {
  final Matn m;
  final MLesson l;
  final bool last;
  final VoidCallback onBack;
  const _LessonCard(this.m, this.l, {this.last = false, required this.onBack});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<Track?>(
        valueListenable: Player.current,
        builder: (context, cur, _) {
          final on = cur?.id == l.track.id;
          final range = l.range(m.poem);
          return AppCard(
            padding: const EdgeInsets.all(S.md),
            color: on || last ? C.paper : null,
            onTap: () async {
              await go(context, MatnLessonScreen(id: m.id, expl: l.expl, n: l.n));
              onBack();
            },
            child: Row(children: [
              Container(
                width: 44,
                height: 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(colors: m.colors)),
                child: on
                    ? const Icon(Icons.graphic_eq_rounded, color: Colors.white)
                    : Text(toAr(l.n), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 15)),
              ),
              const SizedBox(width: S.md),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('الدرس ${toAr(l.n)}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5)),
                  if (range.isNotEmpty) Text(range, style: TextStyle(color: C.primary, fontWeight: FontWeight.w700, fontSize: 12.5)),
                  if (l.from != null) Text(m.units[l.from!].first, maxLines: 1, overflow: TextOverflow.ellipsis, style: mutedStyle.copyWith(fontFamily: F.serif, fontSize: 14)),
                  Text(formatDuration(l.dur), style: mutedStyle.copyWith(fontSize: 11.5)),
                ]),
              ),
              DownloadButton(l.track, size: 22),
            ]),
          );
        },
      );
}

/// Lesson [n] of explanation [expl] of text [id] (the player bar's way back to what plays): the
/// units it explains, the one being explained marked and followed.
class MatnLessonScreen extends StatefulWidget {
  final String id, expl;
  final int n;

  /// Opened for this unit: shown first, and the lesson plays from about where it is explained.
  final int? unit;
  final bool autoplay;
  const MatnLessonScreen({super.key, required this.id, this.expl = '1', required this.n, this.unit, this.autoplay = false});
  @override
  State<MatnLessonScreen> createState() => _MatnLessonScreenState();
}

class _MatnLessonScreenState extends State<MatnLessonScreen> {
  Matn? m;
  late int n = widget.n;
  int? now; // the unit being explained
  bool follow = true;
  final keys = <int, GlobalKey>{};
  final scroll = ScrollController();
  StreamSubscription<Duration>? sub;

  Explanation? get ex => m?.expl(widget.expl);
  MLesson? get lesson => ex?.lessons.where((l) => l.n == n).firstOrNull;
  bool get playing => Player.current.value?.id == lesson?.track.id;

  @override
  void initState() {
    super.initState();
    Matn.load(widget.id).then((x) async {
      if (!mounted) return;
      setState(() => m = x);
      final l = lesson;
      if (l == null) return;
      if (widget.unit != null) WidgetsBinding.instance.addPostFrameCallback((_) => _show(widget.unit!));
      if (widget.autoplay) await playLesson(x, l, unit: widget.unit);
    });
    sub = Player.positionStream.listen(_moved);
    Player.current.addListener(_track);
  }

  @override
  void dispose() {
    sub?.cancel();
    Player.current.removeListener(_track);
    scroll.dispose();
    super.dispose();
  }

  /// When the queue moves on to the next lesson, this screen follows it.
  void _track() {
    final id = Player.current.value?.id ?? '';
    final mm = RegExp('^matn-${RegExp.escape(widget.id)}-${RegExp.escape(widget.expl)}-(\\d+)\$').firstMatch(id);
    if (mm != null && int.parse(mm[1]!) != n && mounted) {
      setState(() {
        n = int.parse(mm[1]!);
        now = null;
        keys.clear();
      });
      if (scroll.hasClients) scroll.jumpTo(0);
    } else if (mounted) {
      setState(() {});
    }
  }

  void _moved(Duration p) {
    final l = lesson;
    if (l == null || !playing) return;
    final u = l.unitAt(p.inMilliseconds / 1000);
    if (u == now || !mounted) return;
    setState(() => now = u);
    if (follow && u != null) WidgetsBinding.instance.addPostFrameCallback((_) => _show(u));
  }

  void _show(int u) {
    final c = keys[u]?.currentContext;
    if (c != null) Scrollable.ensureVisible(c, alignment: 0.3, duration: const Duration(milliseconds: 400), curve: Curves.easeOut);
  }

  void _open(int to) {
    final e = ex;
    if (e == null || to < 1 || to > e.lessons.length) return;
    setState(() {
      n = to;
      now = null;
      keys.clear();
    });
    if (scroll.hasClients) scroll.jumpTo(0);
  }

  @override
  Widget build(BuildContext context) {
    final m = this.m, e = ex, l = lesson;
    if (m == null || e == null || l == null) return LoadingPage(title: 'الدرس ${toAr(n)}');
    final word = m.poem ? 'البيت' : 'الفقرة';
    return Scaffold(
      appBar: AppBar(title: Text('شرح ${m.title}: الدرس ${toAr(n)}')),
      floatingActionButton: follow || !playing || now == null
          ? null
          : FloatingActionButton.extended(
              onPressed: () {
                setState(() => follow = true);
                _show(now!);
              },
              icon: const Icon(Icons.my_location_rounded),
              label: Text(m.poem ? 'البيت الذي يُشرح الآن' : 'الفقرة التي تُشرح الآن'),
            ),
      body: NotificationListener<UserScrollNotification>(
        onNotification: (_) {
          if (follow && playing) setState(() => follow = false);
          return false;
        },
        child: SingleChildScrollView(
          controller: scroll,
          padding: const EdgeInsets.fromLTRB(S.lg, S.sm, S.lg, 96),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _player(m, e, l),
            const SizedBox(height: S.md),
            if (l.from == null)
              Text(l.note ?? 'لم نحدّد موضع هذا الدرس من النص بعد.', style: bodyStyle)
            else ...[
              Row(children: [
                Icon(Icons.info_outline_rounded, size: 16, color: C.muted),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    l.marks.isEmpty
                        ? 'ما يشرحه هذا الدرس من ${m.poem ? 'الأبيات' : 'المتن'}.'
                        : 'يتلوّن $word الذي يشرحه الشيخ الآن، بالتقريب. اضغط ${m.poem ? 'أي بيت' : 'أي فقرة'} لتسمع شرح${m.poem ? 'ه' : 'ها'}.',
                    style: mutedStyle.copyWith(fontSize: 12.5),
                  ),
                ),
              ]),
              const SizedBox(height: S.sm),
              // The section the lesson opens in, when it opens inside one.
              if (!m.sections.any((s) => s.$1 == l.from) && m.sectionOf(l.from!).isNotEmpty) SectionTitle(m.sectionOf(l.from!)),
              for (var u = l.from!; u <= l.to!; u++) ...[
                for (final (first, title) in m.sections)
                  if (first == u) SectionTitle(title),
                UnitRow(
                  m,
                  u,
                  key: keys.putIfAbsent(u, GlobalKey.new),
                  now: playing && u == now,
                  past: playing && now != null && u < now!,
                  onTap: () {
                    setState(() => follow = true);
                    playLesson(m, l, unit: u);
                  },
                ),
              ],
            ],
            const SizedBox(height: S.lg),
            PrevNextBar(
              prevTitle: n > 1 ? 'الدرس ${toAr(n - 1)}' : null,
              nextTitle: n < e.lessons.length ? 'الدرس ${toAr(n + 1)}' : null,
              onPrev: n > 1 ? () => _open(n - 1) : null,
              onNext: n < e.lessons.length ? () => _open(n + 1) : null,
            ),
            const SizedBox(height: S.lg),
            Text(m.credit(e), style: mutedStyle.copyWith(fontSize: 11.5)),
          ]),
        ),
      ),
    );
  }

  Widget _player(Matn m, Explanation e, MLesson l) {
    const gold = C.goldOnDark;
    final white70 = Colors.white.withValues(alpha: 0.75);
    return Container(
      padding: const EdgeInsets.all(S.lg),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: m.colors, begin: AlignmentDirectional.topStart, end: AlignmentDirectional.bottomEnd),
        borderRadius: BorderRadius.circular(R.xl),
        boxShadow: [BoxShadow(color: m.colors.last.withValues(alpha: 0.3), blurRadius: 18, offset: const Offset(0, 6))],
      ),
      child: StreamBuilder<bool>(
        stream: Player.audio.playingStream,
        initialData: Player.audio.playing,
        builder: (context, s) {
          final on = playing && (s.data ?? false);
          final u = playing ? now : null;
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(m.explanations.length > 1 ? '${e.sheikh}، ${e.title}' : e.sheikh, style: const TextStyle(color: gold, fontWeight: FontWeight.w800, fontSize: 12.5)),
            Text('شرح ${m.title}: الدرس ${toAr(l.n)}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 19, height: 1.5)),
            Text(
              l.from == null ? formatDuration(l.dur) : '${l.range(m.poem)}، ${formatDuration(l.dur)}',
              style: TextStyle(color: white70, fontSize: 12.5),
            ),
            if (u != null) ...[
              const SizedBox(height: S.sm),
              Material(
                color: Colors.white.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(R.md),
                child: InkWell(
                  borderRadius: BorderRadius.circular(R.md),
                  onTap: () {
                    setState(() => follow = true);
                    _show(u);
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: S.md, vertical: S.sm),
                    decoration: const BoxDecoration(border: BorderDirectional(start: BorderSide(color: gold, width: 3))),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${m.poem ? 'يُشرح' : 'تُشرح'} الآن، ${m.unitName(u)}', style: const TextStyle(color: gold, fontWeight: FontWeight.w800, fontSize: 11.5)),
                      Text(m.units[u].first, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: F.serif, color: Colors.white, fontSize: 16, height: 1.7)),
                    ]),
                  ),
                ),
              ),
            ],
            if (playing) ...[
              const SizedBox(height: S.xs),
              const PlayerSeekBar(onDark: true),
            ] else
              const SizedBox(height: S.md),
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              _round(Icons.tune_rounded, 'السرعة والتكرار والمؤقت', playing ? () => showNowPlaying(context) : null),
              IconButton(
                tooltip: 'رجوع ١٠ ثوانٍ',
                onPressed: playing ? () => Player.skip(-10) : null,
                icon: Icon(Icons.replay_10_rounded, size: 30, color: playing ? Colors.white : Colors.white38),
              ),
              Material(
                color: Colors.white,
                shape: const CircleBorder(),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: () => on ? Player.toggle() : playLesson(m, l),
                  child: SizedBox(
                    width: 64,
                    height: 64,
                    child: Icon(on ? Icons.pause_rounded : Icons.play_arrow_rounded, size: 36, color: m.colors.first, semanticLabel: on ? 'إيقاف مؤقت' : 'تشغيل'),
                  ),
                ),
              ),
              IconButton(
                tooltip: 'تقديم ١٠ ثوانٍ',
                onPressed: playing ? () => Player.skip(10) : null,
                icon: Icon(Icons.forward_10_rounded, size: 30, color: playing ? Colors.white : Colors.white38),
              ),
              Container(
                decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.92), shape: BoxShape.circle),
                child: DownloadButton(l.track),
              ),
            ]),
          ]);
        },
      ),
    );
  }

  Widget _round(IconData icon, String tip, VoidCallback? onTap) => IconButton(
        tooltip: tip,
        onPressed: onTap,
        style: IconButton.styleFrom(backgroundColor: Colors.white.withValues(alpha: 0.12)),
        icon: Icon(icon, color: onTap == null ? Colors.white38 : Colors.white),
      );
}
