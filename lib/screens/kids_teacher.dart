import 'dart:async';
import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart' show ProcessingState;
import 'package:material_ui/material_ui.dart';
import '../data/repo.dart';
import '../services/player.dart';
import '../services/store.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../widgets/kids_ui.dart';
import '../widgets/motion.dart';
import '../widgets/ui.dart';
import 'prophets.dart' show surahName;

/// «احفظ مع المعلّم»: teaching recitations, one file per ayah (everyayah.com), so a child can hear an
/// ayah, repeat it, and follow along. Minshawi's «المصحف المعلّم» has children repeating after him;
/// Husary's pauses after each ayah for the listener to repeat. Each ayah is heard 1, 3 or 5 times
/// (Store `kidsTeacher` {teacher, reps}); the ayah being recited is highlighted and kept in view.
/// Learning the surah earns its star (`kidsStars` "surah:S").
///
/// The whole surah (from the chosen ayah, every repeat as its own track) goes to [Player] as one
/// queue, so it carries on in the background and the mini player can skip; track ids are
/// `kteach-S:A:R` (surah, ayah — 0 is the basmala — and repeat).

class _Teacher {
  final String id, name, short, folder, note;
  const _Teacher(this.id, this.name, this.short, this.folder, this.note);
}

const _teachers = [
  _Teacher('minshawi', 'المنشاوي مع الأطفال', 'المنشاوي', 'Minshawy_Teacher_128kbps', 'يقرأ الآية ويردّدها الأطفال خلفه'),
  _Teacher('husary', 'الحصري المعلّم', 'الحصري', 'Husary_Muallim_128kbps', 'يقرأ الآية ثم يسكت لتردّدها أنت'),
];

_Teacher _teacherOf(String id) => _teachers.firstWhere((t) => t.id == id, orElse: () => _teachers.first);

/// How many times each ayah is heard before the next one.
const _repeats = [1, 3, 5];

/// The surahs offered when the kids data hasn't loaded (same list and order as kids.json).
const _kidSurahs = [1, 114, 113, 112, 111, 110, 109, 108, 107, 106, 105, 104, 103, 102, 101, 100, 99, 97, 96, 95, 94, 93, 92, 91, 87];

/// Ayah 0 is «بسم الله الرحمن الرحيم» before every surah but al-Fatiha (where it is ayah 1) and at-Tawbah.
bool _hasBasmala(int s) => s != 1 && s != 9;

String _pad(int n) => n.toString().padLeft(3, '0');

String _teacherUrl(String folder, int s, int a) =>
    a == 0 ? 'https://everyayah.com/data/$folder/001001.mp3' : 'https://everyayah.com/data/$folder/${_pad(s)}${_pad(a)}.mp3';

/// `kteach-S:A:R` → (surah, ayah, repeat).
(int, int, int)? _parse(String? id) {
  if (id == null || !id.startsWith('kteach-')) return null;
  final p = id.substring(7).split(':').map(int.tryParse).toList();
  if (p.length != 3 || p.any((x) => x == null)) return null;
  return (p[0]!, p[1]!, p[2]!);
}

String _repLabel(int n) => n == 1 ? 'مرة' : '${toAr(n)} مرات';

const _blue = Color(0xFF3A86A8), _blueDark = Color(0xFF1F5F7D), _gold = Color(0xFFE0A93A), _green = Color(0xFF3FA37A);
const _folded = 8;

class KidsTeacherScreen extends StatefulWidget {
  /// The surah to open on (1–114); al-Fatiha when not given.
  final int? surah;
  const KidsTeacherScreen({super.key, this.surah});
  @override
  State<KidsTeacherScreen> createState() => _KidsTeacherScreenState();
}

class _KidsTeacherScreenState extends State<KidsTeacherScreen> {
  Map? quran;
  List<int> list = _kidSurahs;
  late int s = (widget.surah ?? 0) >= 1 && (widget.surah ?? 0) <= 114 ? widget.surah! : 1;
  String teacher = 'minshawi';
  int reps = 1;
  Set<String> stars = {};
  bool showAll = false;
  int? finished;
  bool playing = Player.audio.playing;
  StreamSubscription<bool>? _playSub;
  Track? _prev = Player.current.value;
  int? _scrolledTo;
  final _rows = <int, GlobalKey>{};

  @override
  void initState() {
    super.initState();
    Repo.quran().then((v) {
      if (!mounted) return;
      setState(() => quran = v);
      final h = _here();
      if (h != null) _scrollTo(h.$2);
    });
    Repo.load('kids').then((d) {
      final l = [for (final x in ((d is Map ? d['surahs'] : null) as List?) ?? const []) if (x is Map) (x['s'] as num?)?.toInt()].whereType<int>().toList();
      if (l.isNotEmpty && mounted) setState(() => list = l);
    }).catchError((_) {});
    Store.get<Map>('kidsTeacher', {}).then((m) {
      if (!mounted) return;
      final r = (m['reps'] as num?)?.toInt();
      setState(() {
        teacher = _teacherOf('${m['teacher'] ?? ''}').id;
        reps = r != null && r >= 1 && r <= 10 ? r : 1;
      });
    });
    Store.get<List>('kidsStars', []).then((v) => mounted ? setState(() => stars = {for (final x in v) if (x is String) x}) : null);
    Player.current.addListener(_onTrack);
    _playSub = Player.audio.playingStream.listen((p) {
      if (mounted && p != playing) setState(() => playing = p);
    });
  }

  @override
  void dispose() {
    // Like the web app, the recitation carries on (mini player / notification) after leaving.
    Player.current.removeListener(_onTrack);
    _playSub?.cancel();
    super.dispose();
  }

  int _count(int surah) => (((quran?['surahs'] as List?)?[surah - 1] as Map?)?['ayahs'] as num?)?.toInt() ?? 0;

  /// The ayah of this surah being recited now (paused or playing), if any.
  (int, int, int)? _here() {
    final p = _parse(Player.current.value?.id);
    return p != null && p.$1 == s ? p : null;
  }

  void _onTrack() {
    final cur = Player.current.value;
    final was = _parse(_prev?.id);
    _prev = cur;
    if (!mounted) return;
    // The last ayah (its last repeat) ended on its own: the queue ran out.
    if (cur == null && was != null && quran != null && was.$2 == _count(was.$1) && Player.audio.processingState == ProcessingState.completed) {
      setState(() => finished = was.$1);
      _scrolledTo = null;
      celebrate(context, title: 'ما شاء الله!', message: 'استمعتَ إلى سورة ${surahName(was.$1)} كاملة مع المعلّم. ردّدها مرة أخرى حتى تحفظها.', stars: 1);
      return;
    }
    setState(() {});
    final h = _here();
    if (h == null) {
      _scrolledTo = null;
    } else if (h.$2 != _scrolledTo) {
      _scrollTo(h.$2);
    }
  }

  /// Keep the ayah being recited in the middle of the screen.
  void _scrollTo(int a) {
    _scrolledTo = a;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _rows[a]?.currentContext;
      if (!mounted || ctx == null) return;
      final still = MediaQuery.of(context).disableAnimations;
      Scrollable.ensureVisible(ctx, alignment: 0.5, duration: still ? Duration.zero : const Duration(milliseconds: 450), curve: Curves.easeOutCubic);
    });
  }

  /// Plays the surah from ayah [a] to its end: each ayah [reps] times (the basmala once).
  Future<void> _start(int a) async {
    final total = _count(s);
    if (total == 0) return;
    setState(() => finished = null);
    final t = _teacherOf(teacher), name = surahName(s);
    final queue = <Track>[
      for (var x = a; x <= total; x++)
        for (var r = 1; r <= (x == 0 ? 1 : reps); r++)
          Track(
            id: 'kteach-$s:$x:$r',
            title: x == 0 ? 'سورة $name — البسملة' : 'سورة $name — آية ${toAr(x)}${reps > 1 ? ' (${toAr(r)}/${toAr(reps)})' : ''}',
            subtitle: t.name,
            url: _teacherUrl(t.folder, s, x),
            route: '/kids-teacher',
          ),
    ];
    try {
      await Player.play(queue.first, queue: queue);
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تعذّر تشغيل التلاوة — تحقق من الاتصال')));
    }
  }

  void _setPref({String? teacher, int? reps}) {
    HapticFeedback.selectionClick();
    setState(() {
      if (teacher != null) this.teacher = teacher;
      if (reps != null) this.reps = reps;
    });
    Store.set('kidsTeacher', {'teacher': this.teacher, 'reps': this.reps});
    // Switching teacher or repeats while listening carries on from the same ayah.
    final h = _here();
    if (h != null) _start(h.$2);
  }

  void _choose(int n) {
    HapticFeedback.selectionClick();
    if (_here() != null) Player.stop();
    setState(() {
      finished = null;
      s = n;
      _rows.clear();
      _scrolledTo = null;
    });
  }

  Future<void> _toggleStar() async {
    final id = 'surah:$s', name = surahName(s);
    // Read the list again first, so stars earned elsewhere meanwhile are kept.
    final all = {for (final x in await Store.get<List>('kidsStars', [])) if (x is String) x};
    final on = !stars.contains(id);
    on ? all.add(id) : all.remove(id);
    if (!mounted) return;
    setState(() => stars = all);
    await Store.set('kidsStars', all.toList());
    if (on && mounted) {
      HapticFeedback.mediumImpact();
      await celebrate(context, title: 'أحسنت! نجمة جديدة', message: 'حفظتَ سورة $name.', stars: 1);
    }
  }

  /// [(ayah, text)] of surah [n] from the Mushaf data.
  List<(int, String)> _ayahsOf(int n) {
    final q = quran!;
    final surahs = q['surahs'] as List, pages = q['pages'] as List;
    final out = <(int, String)>[];
    for (var p = (surahs[n - 1]['page'] as num).toInt(); p <= pages.length; p++) {
      for (final x in pages[p - 1] as List) {
        final ss = (x[0] as num).toInt();
        if (ss > n) return out;
        if (ss == n) out.add(((x[1] as num).toInt(), '${x[2]}'));
      }
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    if (quran == null) return const LoadingPage(title: 'احفظ مع المعلّم');
    final here = _here();
    final isPlaying = here != null && playing;
    final name = surahName(s);
    final learnt = stars.contains('surah:$s');
    final t = _teacherOf(teacher);
    final say = finished == s
        ? 'أحسنت! أكملتَ سورة $name. هل حفظتها؟ اضغط النجمة'
        : here != null
            ? (here.$2 == 0 ? 'نبدأ بالبسملة… ردّدها مع الشيخ' : 'ردّد مع الشيخ الآية ${toAr(here.$2)}')
            : 'اختر سورة، ثم اضغط «ابدأ». اسمع الشيخ وردّد بعده!';
    final shown = showAll ? list : list.take(_folded).toList();
    final startAt = _hasBasmala(s) ? 0 : 1;
    final basmala = '${((quran!['pages'] as List).first as List).first[2]}';

    return AppPage(title: 'احفظ مع المعلّم', children: [
      KidsHello(say, mood: finished == s ? NoorMood.cheer : (here != null ? NoorMood.happy : NoorMood.think)),
      Row(children: [
        for (final (i, x) in _teachers.indexed) ...[
          if (i > 0) const SizedBox(width: S.sm),
          Expanded(child: _teacherCard(x)),
        ],
      ]),
      Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, spacing: S.sm, runSpacing: S.sm, children: [
        Text('كم مرة تُعاد الآية؟', style: TextStyle(fontWeight: FontWeight.w800, color: C.muted, fontSize: 14)),
        Row(mainAxisSize: MainAxisSize.min, children: [
          for (final (i, n) in _repeats.indexed) ...[
            if (i > 0) const SizedBox(width: 6),
            _repPill(n),
          ],
        ]),
      ]),
      Wrap(spacing: 6, runSpacing: 6, children: [
        for (final n in shown) _surahChip(n),
        if (list.length > _folded)
          _chip(
            onTap: () => setState(() => showAll = !showAll),
            border: _blue.withValues(alpha: 0.55),
            child: Text(showAll ? 'عرض أقل' : 'كل السور (${toAr(list.length)})', maxLines: 1, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: kidInk(_blue))),
          ),
      ]),
      Container(
        padding: const EdgeInsets.all(S.lg),
        decoration: BoxDecoration(
          gradient: LinearGradient(colors: kidGrad(const [_blue, _blueDark]), begin: Alignment.topRight, end: Alignment.bottomLeft),
          borderRadius: BorderRadius.circular(R.lg),
          boxShadow: raisedShadow,
        ),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: Text('سورة $name', maxLines: 1, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 22, height: 1.6)),
              ),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: Text('${arCount(_count(s), ayahsN)}، ${t.short}', maxLines: 1, style: TextStyle(color: Colors.white, fontSize: 13)),
              ),
            ]),
          ),
          const SizedBox(width: S.md),
          _StarToggle(on: learnt, onTap: _toggleStar),
        ]),
      ),
      Row(children: [
        Expanded(
          child: isPlaying
              ? KidButton('إيقاف مؤقت', icon: Icons.pause_rounded, color: _gold, onTap: () => Player.toggle())
              : here != null
                  ? KidButton('أكمل', icon: Icons.play_arrow_rounded, color: _green, onTap: () => Player.toggle())
                  : KidButton('ابدأ', icon: Icons.play_arrow_rounded, color: _green, onTap: () => _start(startAt)),
        ),
        if (here != null) ...[
          const SizedBox(width: S.sm),
          Expanded(child: KidButton('من الأول', icon: Icons.replay_rounded, color: _blue, onTap: () => _start(startAt))),
        ],
      ]),
      Column(children: [
        if (_hasBasmala(s)) _ayahRow(0, basmala, here?.$2 == 0, isPlaying),
        for (final (a, text) in _ayahsOf(s)) ...[
          const SizedBox(height: S.sm),
          _ayahRow(a, text, here?.$2 == a, isPlaying),
        ],
      ]),
      Container(
        padding: const EdgeInsets.all(S.md),
        decoration: BoxDecoration(color: C.goldSoft, borderRadius: BorderRadius.circular(R.lg)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Icons.favorite_rounded, color: C.gold, size: 24),
          const SizedBox(width: S.sm),
          Expanded(
            child: Text('للوالدين: اجلس مع طفلك واستمعا معًا؛ اختر «٣ مرات» ليسمع كل آية أكثر من مرة قبل أن ينتقل. التلاوات من موقع everyayah.com.',
                style: TextStyle(fontSize: 13.5, height: 1.8, color: C.text)),
          ),
        ]),
      ),
    ]);
  }

  Widget _teacherCard(_Teacher x) {
    final on = teacher == x.id;
    return Semantics(
      button: true,
      selected: on,
      inMutuallyExclusiveGroup: true,
      child: PressScale(
        onTap: () => _setPref(teacher: x.id),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          padding: const EdgeInsets.all(S.md),
          decoration: BoxDecoration(
            color: on ? Color.alphaBlend(_blue.withValues(alpha: 0.1), C.card) : C.card,
            borderRadius: BorderRadius.circular(R.lg),
            border: Border.all(color: on ? _blue : C.border, width: 2),
          ),
          child: Row(children: [
            Icon(on ? Icons.radio_button_checked_rounded : Icons.radio_button_unchecked_rounded, size: 20, color: on ? _blue : C.muted),
            const SizedBox(width: S.sm),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(x.name, maxLines: 1, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5, height: 1.6, color: on ? kidInk(_blue) : C.text)),
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(x.note, maxLines: 1, style: TextStyle(color: on ? C.text : C.muted, fontSize: 11.5, height: 1.5)),
                ),
              ]),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _repPill(int n) {
    final on = reps == n;
    return Semantics(
      button: true,
      selected: on,
      inMutuallyExclusiveGroup: true,
      child: PressScale(
        scale: 0.92,
        onTap: () => _setPref(reps: n),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          padding: const EdgeInsets.symmetric(horizontal: S.md, vertical: 4),
          decoration: BoxDecoration(
            color: on ? kidFace(_gold) : C.card,
            borderRadius: BorderRadius.circular(99),
            border: Border.all(color: on ? kidFace(_gold) : C.border, width: 1.5),
          ),
          child: Text(_repLabel(n), maxLines: 1, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5, color: on ? Colors.white : C.text)),
        ),
      ),
    );
  }

  Widget _chip({required VoidCallback onTap, required Widget child, Color? color, Color? border}) => PressScale(
        scale: 0.94,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          padding: const EdgeInsets.symmetric(horizontal: S.md, vertical: 5),
          decoration: BoxDecoration(
            color: color ?? C.card,
            borderRadius: BorderRadius.circular(99),
            border: Border.all(color: border ?? C.border, width: 1.5),
          ),
          child: child,
        ),
      );

  Widget _surahChip(int n) {
    final on = n == s;
    final star = stars.contains('surah:$n');
    return Semantics(
      button: true,
      selected: on,
      child: _chip(
        onTap: () => _choose(n),
        color: on ? kidFace(_blue) : null,
        border: on ? _blue : null,
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (star) ...[Icon(Icons.star_rounded, size: 15, color: on ? Colors.white : _gold), const SizedBox(width: 3)],
          Text(surahName(n), maxLines: 1, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: on ? Colors.white : C.text)),
        ]),
      ),
    );
  }

  Widget _ayahRow(int a, String text, bool active, bool isPlaying) {
    final ink = kidInk(_blue);
    return KeyedSubtree(
      key: _rows.putIfAbsent(a, GlobalKey.new),
      child: Semantics(
        button: true,
        label: a == 0 ? 'البسملة' : 'الآية ${toAr(a)}',
        child: PressScale(
          scale: 0.98,
          onTap: () => _start(a),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 260),
            padding: const EdgeInsets.all(S.md),
            decoration: BoxDecoration(
              color: active ? Color.alphaBlend(_blue.withValues(alpha: 0.12), C.card) : C.card,
              borderRadius: BorderRadius.circular(R.lg),
              border: Border.all(color: active ? _blue : C.border, width: 1.5),
            ),
            child: Row(children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 260),
                width: 36,
                height: 36,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: active ? kidFace(_blue) : _blue.withValues(alpha: 0.14), shape: BoxShape.circle),
                child: active
                    ? Pulse(active: isPlaying, scale: 1.15, ms: 900, child: Icon(isPlaying ? Icons.volume_up_rounded : Icons.pause_rounded, size: 17, color: Colors.white))
                    : a == 0
                        ? Icon(Icons.auto_awesome_rounded, size: 16, color: ink)
                        : Text(toAr(a), style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14, height: 1.5, color: ink)),
              ),
              const SizedBox(width: S.md),
              Expanded(child: Text(text, textAlign: a == 0 ? TextAlign.center : TextAlign.start, style: quranStyle.copyWith(fontSize: 24, height: 2.05))),
            ]),
          ),
        ),
      ),
    );
  }
}

/// The «نجمة؟ / حفظتُه» pill, as on the surah cards of the children's corner.
class _StarToggle extends StatelessWidget {
  final bool on;
  final VoidCallback onTap;
  const _StarToggle({required this.on, required this.onTap});
  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        checked: on,
        label: on ? 'حفظتُه' : 'حفظتُه؟ خذ نجمة',
        child: PressScale(
          scale: 0.9,
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: on ? const Color(0xFFFFF1C7) : C.paper,
              borderRadius: BorderRadius.circular(99),
              border: Border.all(color: on ? const Color(0xFFF2B01E) : C.border, width: 1.5),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(on ? Icons.star_rounded : Icons.star_outline_rounded, color: on ? const Color(0xFFF2B01E) : C.muted, size: 24),
              const SizedBox(width: 2),
              Text(on ? 'حفظتُه' : 'نجمة؟', maxLines: 1, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5, color: on ? const Color(0xFF9C6A22) : C.muted)),
            ]),
          ),
        ),
      );
}
