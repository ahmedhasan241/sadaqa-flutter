import 'dart:math' as math;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../data/repo.dart';
import '../services/store.dart';
import '../services/tracker.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../widgets/motion.dart';
import '../widgets/ui.dart';

/// «احفظ الأربعين»: memorise the Forty Nawawi (the app's own text, assets/data/nawawi_sharh.json).
/// Each hadith is «لم يبدأ» / «أحفظه» / «حفظته»; opening one shows its matn, then hides more and more of
/// its words (كامل، كل ثالثة كلمة، النصف، الكل) — a tap shows a hidden word. The narrator line, the
/// opening words before «…» (when short) and the source always stay visible.
/// «حفظته» brings the hadith back for review after 1, 3, 7, 14, then every 30 days; «راجع لاحقًا»
/// brings it back tomorrow. «مراجعة اليوم (n)» lists what is due.
///
/// Store `nawawiHifz` (shared with «الأربعون النووية», which ticks it too): [n, …] the memorised numbers.
/// Store `nawawiHifzReview` (same shape as the web app): `{"n": {level, step, last, next}}` keyed by the number —
/// level: how many words were hidden last time (0 كامل … 3 الكل); step: index into [1, 3, 7, 14, 30]
/// of the gap that led to `next`; last / next: 'YYYY-MM-DD' (null until the first «حفظته» / «راجع لاحقًا»).

const _doneKey = 'nawawiHifz';
const _reviewKey = 'nawawiHifzReview';
const _gaps = [1, 3, 7, 14, 30];
const _colors = [Color(0xFF7A4E9C), Color(0xFF4A2C66)];
const _levels = ['كامل', 'إخفاء كل ثالثة كلمة', 'إخفاء النصف', 'إخفاء الكل'];
const _hadithN = Noun('حديثًا واحدًا', 'حديثين', 'أحاديث', 'حديثًا');
const _wordsN = Noun('كلمة واحدة', 'كلمتان', 'كلمات', 'كلمة');
const _dueShown = 4;

enum _St { fresh, learning, done }

int _num(Map x) => (x['n'] as num?)?.toInt() ?? 0;

DateTime _utc(String k) {
  final p = k.split('-');
  return DateTime.utc(int.parse(p[0]), int.parse(p[1]), int.parse(p[2]));
}

String _plus(String k, int days) {
  final d = _utc(k);
  return dateKey(DateTime(d.year, d.month, d.day + days));
}

/// Days from today until `k` (negative when past).
int _until(String k) => _utc(k).difference(_utc(dateKey())).inDays;

/// «اليوم», «غدًا», «بعد ٣ أيام».
String _when(String k) {
  final d = _until(k);
  if (d <= 0) return 'اليوم';
  if (d == 1) return 'غدًا';
  return 'بعد ${arCount(d, daysN)}';
}

/// The text split into what stays visible (the short opening such as «قال: سمعت رسول الله ﷺ يقول:»)
/// and the matn's words. Long openings (a story or a question) belong to the matn and are hidden too.
(String, List<String>) _split(String text) {
  final q = text.indexOf('«');
  var lead = '', body = text;
  if (q > 0) {
    final pre = text.substring(0, q).trim();
    if (pre.split(RegExp(r'\s+')).length <= 16) {
      lead = pre;
      body = text.substring(q);
    }
  }
  return (lead, body.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList());
}

final _letter = RegExp('[ء-ي]');

/// Which words are hidden at [level]: every third, every other, or all (only words with letters).
Set<int> _hiddenAt(List<String> words, int level) {
  final out = <int>{};
  var k = 0;
  for (var i = 0; i < words.length; i++) {
    if (!_letter.hasMatch(stripTashkeel(words[i]))) continue;
    if (level == 3 || (level == 2 && k % 2 == 1) || (level == 1 && k % 3 == 2)) out.add(i);
    k++;
  }
  return out;
}

/// What the user has memorised and when each hadith comes back.
class _Hifz {
  final Set<int> done;
  final Map<String, Map<String, dynamic>> review;
  _Hifz(this.done, this.review);

  static Future<_Hifz> load() async {
    final v = await Future.wait([Store.get<List>(_doneKey, []), Store.get<Map>(_reviewKey, {})]);
    return _Hifz(
      {for (final x in v[0] as List) if (x is num) x.toInt()},
      {for (final e in (v[1] as Map).entries) if (e.value is Map) '${e.key}': Map<String, dynamic>.from(e.value as Map)},
    );
  }

  Future<void> save() => Future.wait([Store.set(_doneKey, done.toList()..sort()), Store.set(_reviewKey, review)]);

  _St status(int n) => done.contains(n) ? _St.done : (review.containsKey('$n') ? _St.learning : _St.fresh);
  String? next(int n) => review['$n']?['next'] as String?;
  int level(int n) => ((review['$n']?['level'] as num?) ?? 0).toInt().clamp(0, 3);

  /// Due today: its review date has come, or it was ticked memorised (in «الأربعون النووية») and never reviewed here.
  bool due(int n, String today) {
    final nx = next(n);
    return nx != null ? nx.compareTo(today) <= 0 : done.contains(n);
  }

  void setLevel(int n, int l) {
    final r = review['$n'];
    if (r != null) {
      r['level'] = l;
    } else if (l > 0) {
      review['$n'] = {'level': l, 'step': 0, 'last': null, 'next': null};
    }
  }

  /// «حفظته»: the first time it comes back tomorrow; on a due review, after the next gap (1, 3, 7, 14, 30, 30…).
  /// Before its review date the schedule stays as it is. Returns the message to show.
  String memorised(int n, int l) {
    final today = dateKey();
    final r = review['$n'];
    final wasDone = done.contains(n);
    if (wasDone && r != null && r['next'] is String && !due(n, today)) {
      review['$n'] = {...r, 'level': l, 'last': today};
      return 'أحسنت! موعد مراجعته ${_when(r['next'] as String)}';
    }
    final step = wasDone && r != null && r['next'] is String ? math.min(((r['step'] as num?) ?? 0).toInt() + 1, _gaps.length - 1) : 0;
    final next = _plus(today, _gaps[step]);
    done.add(n);
    review['$n'] = {'level': l, 'step': step, 'last': today, 'next': next};
    return wasDone ? 'أحسنت! المراجعة القادمة ${_when(next)}' : 'بارك الله فيك! يعود إليك للمراجعة غدًا';
  }

  /// «راجع لاحقًا»: not firm yet — back to «أحفظه», and it comes back tomorrow.
  String later(int n, int l) {
    final today = dateKey();
    done.remove(n);
    review['$n'] = {'level': l, 'step': 0, 'last': today, 'next': _plus(today, 1)};
    return 'لا بأس، يعود إليك للمراجعة غدًا بإذن الله';
  }
}

class NawawiHifzScreen extends StatefulWidget {
  const NawawiHifzScreen({super.key});
  @override
  State<NawawiHifzScreen> createState() => _NawawiHifzScreenState();
}

class _NawawiHifzScreenState extends State<NawawiHifzScreen> {
  List<Map>? all;
  _Hifz? hifz;
  bool failed = false, allDue = false;
  String filter = 'all';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final v = await Future.wait([Repo.load('nawawi_sharh'), _Hifz.load()]);
      if (!mounted) return;
      setState(() {
        all = (((v[0] as Map)['hadith'] as List?) ?? const []).cast<Map>();
        hifz = v[1] as _Hifz;
      });
    } catch (_) {
      if (mounted) setState(() => failed = true);
    }
  }

  Future<void> _open(int n, {List<int>? queue}) async {
    final list = all;
    if (list == null) return;
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => _HifzSession(all: list, n: n, queue: queue)));
    final h = await _Hifz.load();
    if (mounted) setState(() => hifz = h);
  }

  @override
  Widget build(BuildContext context) {
    final list = all, h = hifz;
    if (failed) {
      return AppPage(title: 'احفظ الأربعين', children: [
        AppCard(child: Text('تعذّر تحميل الأحاديث، أعد فتح الصفحة.', textAlign: TextAlign.center, style: mutedStyle)),
      ]);
    }
    if (list == null || h == null) return const LoadingPage(title: 'احفظ الأربعين');
    final today = dateKey();
    int count(_St s) => list.where((x) => h.status(_num(x)) == s).length;
    final doneN = count(_St.done), learningN = count(_St.learning), freshN = count(_St.fresh);
    final due = [for (final x in list) if (h.due(_num(x), today)) x]..sort((a, b) => (h.next(_num(a)) ?? '').compareTo(h.next(_num(b)) ?? ''));
    final queue = [for (final x in due) _num(x)];
    final shown = filter == 'all' ? list : list.where((x) => h.status(_num(x)).name == filter).toList();

    return AppPage(title: 'احفظ الأربعين', children: [
      HeroBanner(
        kicker: 'الأربعون النووية',
        title: 'احفظ الأربعين',
        subtitle: 'أخفِ كلمات الحديث شيئًا فشيئًا حتى تحفظه، ثم راجعه في موعده ليثبت',
        icon: Icons.psychology_rounded,
        colors: _colors,
        child: Row(children: [
          SizedBox(
            width: 76,
            height: 76,
            child: Stack(alignment: Alignment.center, children: [
              SizedBox.expand(
                child: TweenAnimationBuilder<double>(
                  tween: Tween(end: list.isEmpty ? 0 : doneN / list.length),
                  duration: const Duration(milliseconds: 800),
                  curve: Curves.easeOutCubic,
                  builder: (_, v, _) => CircularProgressIndicator(value: v, strokeWidth: 7, strokeCap: StrokeCap.round, color: C.goldOnDark, backgroundColor: Colors.white24),
                ),
              ),
              Column(mainAxisSize: MainAxisSize.min, children: [
                Text(toAr(doneN), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 22, height: 1.1)),
                Text('من ${toAr(list.length)}', style: const TextStyle(color: C.onPrimaryMuted, fontSize: 11.5, height: 1.3)),
              ]),
            ]),
          ),
          const SizedBox(width: S.md),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: Text(doneN == 0 ? 'ابدأ بالحديث الأول' : 'حفظتَ ${arCount(doneN, _hadithN)}', maxLines: 1, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16)),
              ),
              Text('أحفظه: ${toAr(learningN)} · لم يبدأ: ${toAr(freshN)}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: C.onPrimaryMuted, fontSize: 12.5)),
            ]),
          ),
        ]),
      ),
      SectionTitle('مراجعة اليوم (${toAr(due.length)})'),
      if (due.isEmpty)
        AppCard(
          child: Row(children: [
            Icon(doneN == 0 ? Icons.schedule_rounded : Icons.task_alt_rounded, color: C.primary),
            const SizedBox(width: S.md),
            Expanded(
              child: Text(
                doneN == 0 && learningN == 0
                    ? 'ما تحفظه يعود إليك للمراجعة بعد يوم، ثم ٣ أيام، ثم أسبوع، ثم أسبوعين، ثم شهر.'
                    : 'لا مراجعة اليوم، بارك الله فيك.${_nextHint(list, h)}',
                style: mutedStyle,
              ),
            ),
          ]),
        )
      else ...[
        for (final x in allDue ? due : due.take(_dueShown)) _row(x, h, today, queue: queue),
        if (due.length > _dueShown && !allDue) Center(child: TextButton(onPressed: () => setState(() => allDue = true), child: Text('عرض الكل (${toAr(due.length)})', maxLines: 1))),
        if (due.length > 1) AppButton('ابدأ المراجعة', icon: Icons.play_arrow_rounded, onPressed: () => _open(queue.first, queue: queue)),
      ],
      SectionTitle('الأحاديث'),
      ChipBar<String>(
        items: [
          ('all', 'الكل (${toAr(list.length)})'),
          ('fresh', 'لم يبدأ (${toAr(freshN)})'),
          ('learning', 'أحفظه (${toAr(learningN)})'),
          ('done', 'حفظته (${toAr(doneN)})'),
        ],
        value: filter,
        onChanged: (v) => setState(() => filter = v),
      ),
      if (shown.isEmpty) Text('لا أحاديث هنا بعد.', textAlign: TextAlign.center, style: mutedStyle.copyWith(fontSize: 12.5)),
      for (final x in shown) _row(x, h, today),
      Text('النص من «الأربعون النووية» في التطبيق، وعلامة «حفظته» مشتركة بينهما.', textAlign: TextAlign.center, style: mutedStyle.copyWith(fontSize: 11.5)),
    ]);
  }

  /// « أقرب مراجعة: غدًا» when something is scheduled.
  String _nextHint(List<Map> list, _Hifz h) {
    final next = [for (final x in list) ?h.next(_num(x))]..sort();
    return next.isEmpty ? '' : ' أقرب مراجعة: ${_when(next.first)}.';
  }

  Widget _row(Map x, _Hifz h, String today, {List<int>? queue}) {
    final n = _num(x);
    final st = h.status(n);
    final nx = h.next(n);
    final hint = h.due(n, today)
        ? 'للمراجعة اليوم'
        : nx != null
            ? 'المراجعة ${_when(nx)}'
            : st == _St.learning
                ? _levels[h.level(n)]
                : '';
    return AppCard(
      key: ValueKey('${queue != null ? 'due' : 'h'}$n'),
      padding: const EdgeInsets.all(S.md),
      onTap: () => _open(n, queue: queue),
      child: Row(children: [
        Container(
          width: 42,
          height: 42,
          alignment: Alignment.center,
          decoration: BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(colors: st == _St.done ? G.primary : _colors)),
          child: st == _St.done
              ? const Icon(Icons.check_rounded, color: Colors.white)
              : Text(toAr(n), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 15)),
        ),
        const SizedBox(width: S.md),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${x['title'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: C.text)),
            const SizedBox(height: 2),
            Row(children: [
              _StatusPill(st),
              if (hint.isNotEmpty) ...[
                const SizedBox(width: 6),
                Flexible(child: Text(hint, maxLines: 1, overflow: TextOverflow.ellipsis, style: mutedStyle.copyWith(fontSize: 12, color: h.due(n, today) ? C.gold : C.muted))),
              ],
            ]),
          ]),
        ),
        Icon(Icons.chevron_right_rounded, color: C.muted),
      ]),
    );
  }
}

class _StatusPill extends StatelessWidget {
  final _St st;
  const _StatusPill(this.st);
  @override
  Widget build(BuildContext context) {
    final (label, fg, bg) = switch (st) {
      _St.fresh => ('لم يبدأ', C.muted, C.border),
      _St.learning => ('أحفظه', C.gold, C.goldSoft),
      _St.done => ('حفظته', C.primary, C.primarySoft),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: S.sm, vertical: 1),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(99)),
      child: Text(label, maxLines: 1, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 11.5, color: fg)),
    );
  }
}

/// One hadith in memorise mode. With [queue] (the review of today) it leads on to the next one.
class _HifzSession extends StatefulWidget {
  final List<Map> all;
  final int n;
  final List<int>? queue;
  const _HifzSession({required this.all, required this.n, this.queue});
  @override
  State<_HifzSession> createState() => _HifzSessionState();
}

class _HifzSessionState extends State<_HifzSession> {
  late int n = widget.n;
  _Hifz? h;
  int level = 0, burst = 0;
  Set<int> revealed = {};
  String? result; // the message after «حفظته» / «راجع لاحقًا»
  final scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _Hifz.load().then((v) {
      if (mounted) setState(() => (h = v, level = _startLevel(v, n)));
    });
  }

  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  /// A due review starts with everything hidden; otherwise where the user left off.
  int _startLevel(_Hifz v, int k) => v.due(k, dateKey()) && v.done.contains(k) ? 3 : v.level(k);

  Map? get cur => widget.all.where((x) => _num(x) == n).firstOrNull;

  void _setLevel(int l) {
    final v = h;
    if (v == null) return;
    setState(() {
      level = l;
      revealed = {};
    });
    v.setLevel(n, l);
    v.save();
  }

  void _choose(bool memorised) {
    final v = h;
    if (v == null) return;
    final msg = memorised ? v.memorised(n, level) : v.later(n, level);
    v.save();
    if (memorised) Tracker.markActive();
    HapticFeedback.mediumImpact();
    setState(() {
      result = msg;
      if (memorised) burst++;
    });
  }

  void _goTo(int k) {
    final v = h;
    if (v == null) return;
    setState(() {
      n = k;
      result = null;
      revealed = {};
      level = _startLevel(v, k);
    });
    if (scroll.hasClients) scroll.jumpTo(0);
  }

  /// The next hadith: in a review, the next one due; otherwise the next number.
  int? get _following {
    final q = widget.queue;
    if (q != null) {
      final i = q.indexOf(n);
      return i >= 0 && i + 1 < q.length ? q[i + 1] : null;
    }
    final i = widget.all.indexWhere((x) => _num(x) == n);
    return i >= 0 && i + 1 < widget.all.length ? _num(widget.all[i + 1]) : null;
  }

  @override
  Widget build(BuildContext context) {
    final v = h, x = cur;
    if (v == null || x == null) return LoadingPage(title: 'الحديث ${toAr(n)}');
    final (lead, words) = _split('${x['text'] ?? ''}');
    final hidden = _hiddenAt(words, level);
    final left = hidden.where((i) => !revealed.contains(i)).length;
    final st = v.status(n);
    final q = widget.queue;
    final next = _following;
    final nx = v.next(n);
    final narrator = '${x['narrator'] ?? ''}', source = '${x['source'] ?? ''}';
    final wordStyle = serifStyle.copyWith(fontSize: 21, height: 1.8);

    final children = <Widget>[
      Row(children: [
        Expanded(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text('${x['title'] ?? ''}', maxLines: 1, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18, color: C.text)),
          ),
        ),
        const SizedBox(width: S.sm),
        _StatusPill(st),
      ]),
      if (q != null && q.length > 1 && q.contains(n))
        ClipRRect(
          borderRadius: BorderRadius.circular(99),
          child: TweenAnimationBuilder<double>(
            tween: Tween(end: (q.indexOf(n) + (result != null ? 1 : 0)) / q.length),
            duration: const Duration(milliseconds: 400),
            builder: (_, p, _) => LinearProgressIndicator(value: p, minHeight: 6, color: C.gold, backgroundColor: C.border),
          ),
        ),
      ChipBar<int>(items: [for (final (i, l) in _levels.indexed) (i, l)], value: level, onChanged: _setLevel),
      AppCard(
        padding: const EdgeInsets.fromLTRB(S.lg, S.md, S.lg, S.md),
        child: Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
          Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (narrator.isNotEmpty) Text(narrator, style: TextStyle(color: C.primary, fontWeight: FontWeight.w700, fontSize: 13.5, height: 1.7)),
            if (lead.isNotEmpty) Text(lead, style: wordStyle.copyWith(color: C.muted)),
            const SizedBox(height: 2),
            Wrap(spacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
              for (var i = 0; i < words.length; i++)
                if (!hidden.contains(i))
                  Text(words[i], style: wordStyle)
                else if (revealed.contains(i))
                  Pop(key: ValueKey('w$n-$level-$i'), child: Text(words[i], style: wordStyle.copyWith(color: C.gold)))
                else
                  Semantics(
                    button: true,
                    label: 'كلمة مخفية',
                    excludeSemantics: true,
                    child: PressScale(
                      scale: 0.9,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() => revealed = {...revealed, i});
                      },
                      child: Container(
                        margin: const EdgeInsets.symmetric(vertical: 8),
                        width: (12.0 + stripTashkeel(words[i]).length * 9).clamp(26.0, 150.0),
                        height: 22,
                        decoration: BoxDecoration(
                          color: C.primarySoft,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: C.primary.withValues(alpha: 0.3)),
                        ),
                      ),
                    ),
                  ),
            ]),
            if (source.isNotEmpty) ...[const SizedBox(height: 4), Text(source, style: mutedStyle.copyWith(fontSize: 12))],
          ]),
          Celebration(trigger: burst, count: 18, spread: 130),
        ]),
      ),
      Row(children: [
        Icon(level == 0 ? Icons.menu_book_rounded : Icons.touch_app_rounded, size: 18, color: C.muted),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            level == 0 ? 'اقرأه مرات، ثم أخفِ بعض كلماته' : (left == 0 ? 'ظهرت الكلمات كلها' : 'اضغط الكلمة المخفية لتظهر'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: mutedStyle.copyWith(fontSize: 12.5),
          ),
        ),
        if (left > 0)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: S.sm, vertical: 1),
            decoration: BoxDecoration(color: C.primarySoft, borderRadius: BorderRadius.circular(99)),
            child: Text('مخفي: ${arCount(left, _wordsN)}', maxLines: 1, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12, color: C.primary)),
          ),
      ]),
      Row(children: [
        Expanded(
          child: AppButton(
            level < 3 ? 'أخفِ أكثر' : 'أخفِ من جديد',
            icon: Icons.visibility_off_rounded,
            outline: true,
            onPressed: level < 3 ? () => _setLevel(level + 1) : (revealed.isEmpty ? null : () => setState(() => revealed = {})),
          ),
        ),
        const SizedBox(width: S.sm),
        Expanded(
          child: AppButton('اكشف الكل', icon: Icons.visibility_rounded, outline: true, onPressed: left == 0 ? null : () => setState(() => revealed = {...hidden})),
        ),
      ]),
      if (result == null)
        Row(children: [
          Expanded(child: AppButton('حفظته', icon: Icons.check_circle_rounded, onPressed: () => _choose(true))),
          const SizedBox(width: S.sm),
          Expanded(child: AppButton('راجع لاحقًا', icon: Icons.schedule_rounded, color: C.gold, onPressed: () => _choose(false))),
        ])
      else
        Pop(
          key: ValueKey('result$n'),
          child: AppCard(
            color: st == _St.done ? C.primarySoft : C.goldSoft,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(result!, textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: st == _St.done ? C.primary : C.gold)),
              const SizedBox(height: S.md),
              if (next != null) ...[
                AppButton(q != null ? 'المراجعة التالية' : 'الحديث التالي', icon: Icons.arrow_forward_rounded, iconEnd: true, onPressed: () => _goTo(next)),
                const SizedBox(height: S.sm),
              ],
              AppButton('القائمة', icon: Icons.format_list_bulleted_rounded, outline: true, onPressed: () => Navigator.of(context).maybePop()),
            ]),
          ),
        ),
      if (nx != null && result == null)
        Text('موعد المراجعة: ${_when(nx)}', textAlign: TextAlign.center, style: mutedStyle.copyWith(fontSize: 12.5)),
      Text('ما تحفظه يعود إليك للمراجعة بعد يوم، ثم ٣ أيام، ثم أسبوع، ثم أسبوعين، ثم شهر.', textAlign: TextAlign.center, style: mutedStyle.copyWith(fontSize: 11.5)),
    ];

    return Scaffold(
      appBar: AppBar(title: Text('الحديث ${toAr(n)}')),
      body: ListView.separated(
        controller: scroll,
        padding: const EdgeInsets.fromLTRB(S.lg, S.sm, S.lg, 48),
        itemCount: children.length,
        separatorBuilder: (_, _) => const SizedBox(height: S.md),
        itemBuilder: (_, k) => children[k],
      ),
    );
  }
}
