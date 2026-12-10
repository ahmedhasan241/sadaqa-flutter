import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import '../data/repo.dart';
import '../routes.dart';
import '../services/player.dart';
import '../services/store.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../widgets/ui.dart';
import 'quran_extra.dart';

const totalAyahs = 6236;

const ayahReciters = [
  ('ar.alafasy', 'مشاري العفاسي', 128),
  ('ar.husary', 'محمود خليل الحصري', 128),
  ('ar.husarymujawwad', 'الحصري (مجوّد)', 128),
  ('ar.minshawi', 'محمد صديق المنشاوي', 128),
  ('ar.abdulsamad', 'عبد الباسط عبد الصمد', 64),
  ('ar.mahermuaiqly', 'ماهر المعيقلي', 128),
  ('ar.abdurrahmaansudais', 'عبد الرحمن السديس', 64),
  ('ar.saoodshuraym', 'سعود الشريم', 64),
  ('ar.shaatree', 'أبو بكر الشاطري', 128),
  ('ar.ahmedajamy', 'أحمد العجمي', 128),
  ('ar.hudhaify', 'علي الحذيفي', 128),
  ('ar.muhammadayyoub', 'محمد أيوب', 128),
  ('ar.muhammadjibreel', 'محمد جبريل', 128),
  ('ar.abdullahbasfar', 'عبد الله بصفر', 64),
];

/// Memorisation progress: memorized ayahs and last review per surah (same shape as RN).
class Hifz {
  static Future<Map<String, dynamic>> progress() async {
    final p = Map<String, dynamic>.from(await Store.get<Map>('hifz', {'memorized': {}, 'reviewed': {}}));
    p['memorized'] = Map<String, dynamic>.from(p['memorized'] ?? {});
    p['reviewed'] = Map<String, dynamic>.from(p['reviewed'] ?? {});
    return p;
  }

  static Future<Map<String, dynamic>> settings() async => {'reciter': 'ar.husary', 'ayahRepeat': 3, 'rangeRepeat': 2, 'speed': 1.0, 'display': 'full', ...Map<String, dynamic>.from(await Store.get<Map>('hifzSettings', {}))};

  static Future<Map<String, dynamic>> setMemorized(int s, List<int> ayahs, bool value) async {
    final p = await progress();
    final set = <int>{for (final a in (p['memorized']['$s'] as List?) ?? []) (a as num).toInt()};
    value ? set.addAll(ayahs) : set.removeAll(ayahs);
    p['memorized']['$s'] = set.toList()..sort();
    if (value) p['reviewed']['$s'] = DateTime.now().toIso8601String();
    await Store.set('hifz', p);
    return p;
  }

  static Future<void> markReviewed(int s) async {
    final p = await progress();
    p['reviewed']['$s'] = DateTime.now().toIso8601String();
    await Store.set('hifz', p);
  }

  static int count(Map p) => (p['memorized'] as Map).values.fold<int>(0, (n, a) => n + (a as List).length);

  /// Surahs with memorized ayahs, least recently reviewed first.
  static List<(int s, int count, int days)> reviewQueue(Map p) {
    final out = <(int, int, int)>[];
    (p['memorized'] as Map).forEach((s, a) {
      if ((a as List).isEmpty) return;
      final at = DateTime.tryParse((p['reviewed'] as Map)[s] ?? '');
      out.add((int.parse(s), a.length, at == null ? 999 : DateTime.now().difference(at).inDays));
    });
    out.sort((x, y) => y.$3.compareTo(x.$3));
    return out;
  }
}

class HifzScreen extends StatefulWidget {
  const HifzScreen({super.key});
  @override
  State<HifzScreen> createState() => _HifzScreenState();
}

class _HifzScreenState extends State<HifzScreen> {
  Map<String, dynamic>? p;
  List surahs = [];
  String q = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final pr = await Hifz.progress();
    final d = await Repo.quran();
    if (mounted) setState(() => (p = pr, surahs = d['surahs']));
  }

  @override
  Widget build(BuildContext context) {
    final pr = p;
    if (pr == null) return const LoadingPage();
    final total = Hifz.count(pr);
    final queue = Hifz.reviewQueue(pr);
    // Short surahs first, like the RN app (from An-Nas upward).
    final list = [for (final s in surahs.reversed) if (q.isEmpty || plain(s['name']).contains(plain(q))) s];
    return AppPage(title: 'حفظ القرآن', children: [
      HeroBanner(
        kicker: 'محفوظك من القرآن',
        title: '${arCount(total, ayahsN)}، ${toAr((total / totalAyahs * 100).toStringAsFixed(1))}٪',
        icon: Icons.school_rounded,
        child: LinearProgressIndicator(value: total / totalAyahs, color: C.goldOnDark, backgroundColor: Colors.white24, minHeight: 8, borderRadius: BorderRadius.circular(99)),
      ),
      AppCard(
        padding: const EdgeInsets.symmetric(horizontal: S.md, vertical: S.sm),
        onTap: () => go(context, routeFor('/recite-write')!),
        child: Row(children: [
          IconCircle(Icons.edit_note_rounded, size: 38, bg: C.primarySoft),
          const SizedBox(width: S.md),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('التسميع بالكتابة', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5)),
              Text('اكتب الآية من حفظك وتظهر كلماتها كلما أصبت', maxLines: 1, overflow: TextOverflow.ellipsis, style: mutedStyle),
            ]),
          ),
          Icon(Icons.chevron_right_rounded, color: C.muted),
        ]),
      ),
      if (queue.isNotEmpty) ...[
        const SectionTitle('راجع اليوم'),
        for (final (s, count, days) in queue.take(5))
          AppCard(
            padding: const EdgeInsets.symmetric(horizontal: S.md, vertical: S.sm),
            onTap: () async {
              await go(context, HifzSession(s: s, review: true));
              _load();
            },
            child: Row(children: [
              IconCircle(Icons.refresh_rounded, size: 38, bg: C.goldSoft),
              const SizedBox(width: S.md),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(surahs[s - 1]['name'], style: const TextStyle(fontFamily: F.quran, fontSize: 19, height: 1.9)),
                  Text('${arCount(count, ayahsN)} محفوظة · ${days == 0 ? 'روجعت اليوم' : days >= 999 ? 'لم تُراجع' : 'آخر مراجعة قبل ${arCount(days, daysN)}'}', style: mutedStyle),
                ]),
              ),
            ]),
          ),
      ],
      const SectionTitle('اختر سورة للحفظ'),
      TextField(
        onChanged: (v) => setState(() => q = v.trim()),
        decoration: InputDecoration(hintText: 'ابحث عن سورة…', filled: true, fillColor: C.card, border: OutlineInputBorder(borderRadius: BorderRadius.circular(R.md), borderSide: BorderSide(color: C.border))),
      ),
      for (final s in list)
        Builder(builder: (_) {
          final mem = ((pr['memorized']['${s['n']}'] as List?) ?? []).length;
          final n = s['ayahs'] as int;
          return AppCard(
            padding: const EdgeInsets.symmetric(horizontal: S.md, vertical: S.sm),
            onTap: () async {
              await go(context, HifzSession(s: s['n']));
              _load();
            },
            child: Row(children: [
              Container(width: 36, height: 36, alignment: Alignment.center, decoration: BoxDecoration(color: C.goldSoft, shape: BoxShape.circle), child: Text(toAr(s['n']), style: TextStyle(color: C.primary, fontWeight: FontWeight.w700, fontSize: 12))),
              const SizedBox(width: S.md),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(s['name'], style: const TextStyle(fontFamily: F.quran, fontSize: 19, height: 1.9)),
                  LinearProgressIndicator(value: mem / n, color: C.primary, backgroundColor: C.goldSoft, minHeight: 4, borderRadius: BorderRadius.circular(99)),
                ]),
              ),
              const SizedBox(width: S.sm),
              Text('${toAr(mem)}/${toAr(n)}', style: mutedStyle),
            ]),
          );
        }),
    ]);
  }
}

/// A memorisation session: pick ayahs, repeat each and the passage, hide the text to test yourself,
/// record your own recitation and compare.
class HifzSession extends StatefulWidget {
  final int s;
  final bool review;
  const HifzSession({super.key, required this.s, this.review = false});
  @override
  State<HifzSession> createState() => _HifzSessionState();
}

class _HifzSessionState extends State<HifzSession> {
  Map<String, dynamic>? cfg;
  int from = 1, to = 5, total = 1;
  List<List> ayahs = []; // [a, text]
  Set<int> memorized = {}, revealed = {};
  String name = '', msg = '';
  bool showReciters = false;
  final rec = AudioRecorder();
  bool recording = false;
  String? recPath;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    rec.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final q = await Repo.quran();
    final s = widget.s;
    final info = (q['surahs'] as List)[s - 1];
    final list = <List>[];
    for (final page in q['pages'] as List) {
      for (final a in page as List) {
        if (a[0] == s) list.add([a[1], a[2]]);
      }
    }
    final settings = await Hifz.settings();
    final p = await Hifz.progress();
    final mem = <int>{for (final a in (p['memorized']['$s'] as List?) ?? []) (a as num).toInt()};
    final n = info['ayahs'] as int;
    var f = 1, t = 5.clamp(1, n);
    if (widget.review && mem.isNotEmpty) {
      f = mem.reduce((a, b) => a < b ? a : b);
      t = mem.reduce((a, b) => a > b ? a : b);
    } else {
      f = list.firstWhere((x) => !mem.contains(x[0]), orElse: () => list.first)[0];
      t = (f + 4).clamp(1, n);
    }
    if (widget.review) settings['display'] = 'hidden';
    if (mounted) setState(() => (cfg = settings, ayahs = list, total = n, memorized = mem, from = f, to = t, name = info['name']));
  }

  void _update(String k, Object v) {
    setState(() => cfg![k] = v);
    final save = Map<String, dynamic>.from(cfg!);
    Store.set('hifzSettings', save);
  }

  (String id, String name, int kbps) get _reciter => ayahReciters.firstWhere((r) => r.$1 == cfg!['reciter'], orElse: () => ayahReciters.first);

  Future<void> _start(int a) async {
    final q = await Repo.quran();
    final start = (q['surahs'] as List)[widget.s - 1]['start'] as int;
    final r = _reciter;
    final reps = (cfg!['ayahRepeat'] as num).toInt();
    final rounds = (cfg!['rangeRepeat'] as num).toInt() >= 99 ? 30 : (cfg!['rangeRepeat'] as num).toInt();
    final tracks = <Track>[];
    for (var round = 1; round <= rounds; round++) {
      for (var x = round == 1 ? a : from; x <= to; x++) {
        for (var k = 1; k <= reps; k++) {
          tracks.add(Track(
            id: 'hifz-${widget.s}-$x-$round-$k',
            title: 'حفظ: ${shortSurah(name)} — آية ${toAr(x)} (${toAr(k)}/${toAr(reps)})',
            subtitle: '${r.$2} · المقطع ${toAr(round)}/${(cfg!['rangeRepeat'] as num) >= 99 ? '∞' : toAr(rounds)}',
            url: 'https://cdn.islamic.network/quran/audio/${r.$3}/${r.$1}/${start + x}.mp3',
            route: '/hifz',
          ));
        }
      }
    }
    await Store.set('hifzLast', {'s': widget.s, 'from': from, 'to': to});
    await Player.audio.setSpeed((cfg!['speed'] as num).toDouble());
    await Player.play(tracks.first, queue: tracks);
  }

  String _textFor(int a, String text) {
    if (cfg!['display'] == 'full' || revealed.contains(a)) return text;
    if (cfg!['display'] == 'hint') return '${text.split(' ').take(2).join(' ')} …';
    return '';
  }

  Future<void> _toggleRecord() async {
    if (recording) {
      final path = await rec.stop();
      setState(() => (recording = false, recPath = path));
      return;
    }
    if (!await rec.hasPermission()) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('اسمح للتطبيق باستخدام الميكروفون لتسجيل تلاوتك')));
      return;
    }
    await Player.stop();
    final dir = await getTemporaryDirectory();
    final path = '${dir.path}/hifz-${widget.s}.m4a';
    await rec.start(const RecordConfig(numChannels: 1, bitRate: 64000), path: path);
    setState(() => recording = true);
  }

  Widget _chips<T>(String label, T value, List<(T, String)> items, String key) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 4),
        ChipBar<T>(items: items, value: value, onChanged: (v) => _update(key, v as Object), fill: C.bg),
      ]);

  Widget _stepper(String label, int v, ValueChanged<int> on) => Row(children: [
        Expanded(child: Text(label, style: const TextStyle(fontWeight: FontWeight.w700))),
        IconButton.filledTonal(onPressed: () => on(v + 1), icon: const Icon(Icons.add_rounded)),
        SizedBox(width: 44, child: Text(toAr(v), textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 18))),
        IconButton.filledTonal(onPressed: () => on(v - 1), icon: const Icon(Icons.remove_rounded)),
      ]);

  @override
  Widget build(BuildContext context) {
    final c = cfg;
    if (c == null) return const LoadingPage();
    final inRange = ayahs.where((x) => x[0] >= from && x[0] <= to).toList();
    return ValueListenableBuilder<Track?>(
      valueListenable: Player.current,
      builder: (_, cur, _) {
        final playing = cur?.id.startsWith('hifz-${widget.s}-') == true ? int.tryParse(cur!.id.split('-')[2]) : null;
        return AppPage(title: '${widget.review ? 'مراجعة' : 'حفظ'} $name', children: [
          AppCard(
            child: Column(children: [
              _stepper('من آية', from, (v) => setState(() => from = v.clamp(1, to))),
              _stepper('إلى آية', to, (v) => setState(() => to = v.clamp(from, total))),
              Text('${arCount(to - from + 1, ayahsN)}، محفوظ من السورة ${toAr(memorized.length)}/${toAr(total)}', style: mutedStyle),
            ]),
          ),
          AppCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              _chips<int>('تكرار كل آية', (c['ayahRepeat'] as num).toInt(), [for (final n in [1, 3, 5, 7, 10]) (n, '${toAr(n)}×')], 'ayahRepeat'),
              const SizedBox(height: S.sm),
              _chips<int>('تكرار المقطع كاملًا', (c['rangeRepeat'] as num).toInt(), const [(1, '١×'), (2, '٢×'), (3, '٣×'), (5, '٥×'), (99, 'بلا توقف')], 'rangeRepeat'),
              const SizedBox(height: S.sm),
              _chips<double>('السرعة', (c['speed'] as num).toDouble(), const [(0.75, 'بطيء'), (1.0, 'عادي'), (1.25, 'سريع')], 'speed'),
              const SizedBox(height: S.sm),
              _chips<String>('عرض النص', c['display'], const [('full', 'النص كاملًا'), ('hint', 'أول الكلمات'), ('hidden', 'مخفي (اختبر نفسك)')], 'display'),
              const SizedBox(height: S.sm),
              InkWell(
                onTap: () => setState(() => showReciters = !showReciters),
                child: Row(children: [Expanded(child: Text('القارئ: ${_reciter.$2}', style: const TextStyle(fontWeight: FontWeight.w700))), Icon(showReciters ? Icons.expand_less : Icons.expand_more, color: C.muted)]),
              ),
              if (showReciters) ChipBar<String>(items: [for (final r in ayahReciters) (r.$1, r.$2)], value: c['reciter'], onChanged: (v) => _update('reciter', v), fill: C.bg),
            ]),
          ),
          AppButton(playing != null ? 'إيقاف / متابعة' : '▶ ابدأ التكرار', color: playing != null ? C.gold : C.primary, onPressed: () => playing != null ? Player.toggle() : _start(from)),
          for (final x in inRange)
            AppCard(
              color: playing == x[0] ? C.goldSoft : C.card,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                GestureDetector(
                  onTap: () => setState(() => revealed.contains(x[0]) ? revealed.remove(x[0]) : revealed.add(x[0])),
                  child: _textFor(x[0], x[1]).isEmpty
                      ? Container(
                          padding: const EdgeInsets.all(S.md),
                          decoration: BoxDecoration(color: C.bg, borderRadius: BorderRadius.circular(R.md)),
                          child: Text('آية ${toAr(x[0])} — اضغط لإظهارها', textAlign: TextAlign.center, style: mutedStyle),
                        )
                      : Text('${_textFor(x[0], x[1])} ﴿${toAr(x[0])}﴾', style: quranStyle.copyWith(fontSize: 21)),
                ),
                Row(children: [
                  TextButton.icon(onPressed: () => _start(x[0]), icon: const Icon(Icons.play_arrow_rounded), label: const Text('من هنا')),
                  const Spacer(),
                  FilterChip(
                    selected: memorized.contains(x[0]),
                    onSelected: (v) async {
                      final p = await Hifz.setMemorized(widget.s, [x[0]], v);
                      setState(() => memorized = {for (final a in p['memorized']['${widget.s}']) (a as num).toInt()});
                    },
                    label: Text(memorized.contains(x[0]) ? 'محفوظة' : 'حفظتها'),
                    selectedColor: C.primaryFill,
                    checkmarkColor: Colors.white,
                    labelStyle: TextStyle(color: memorized.contains(x[0]) ? Colors.white : C.primary),
                  ),
                ]),
              ]),
            ),
          AppCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const Text('سجّل تلاوتك وقارنها', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
              Text('اقرأ المقطع من حفظك، ثم استمع لتسجيلك وقارنه بتلاوة القارئ.', style: mutedStyle),
              const SizedBox(height: S.sm),
              Row(children: [
                Expanded(child: AppButton(recording ? '⏹ إيقاف التسجيل' : '🎙 سجّل', color: recording ? C.danger : C.primary, onPressed: _toggleRecord)),
                if (recPath != null && !recording) ...[
                  const SizedBox(width: S.sm),
                  Expanded(child: AppButton('▶ استمع لتسجيلك', outline: true, onPressed: () => Player.play(Track(id: 'rec', title: 'تسجيلك', subtitle: name, url: Uri.file(recPath!).toString())))),
                ],
              ]),
            ]),
          ),
          AppButton(widget.review ? '✓ أنهيت المراجعة' : '✓ أتممت حفظ هذا المقطع', color: C.gold, onPressed: () async {
            if (widget.review) {
              await Hifz.markReviewed(widget.s);
              setState(() => msg = '✓ سُجّلت المراجعة — بارك الله فيك');
              return;
            }
            final p = await Hifz.setMemorized(widget.s, [for (final x in inRange) x[0] as int], true);
            setState(() {
              memorized = {for (final a in p['memorized']['${widget.s}']) (a as num).toInt()};
              msg = '✓ تم تسجيل حفظ المقطع';
              if (to < total) {
                from = to + 1;
                to = (to + 5).clamp(1, total);
              }
            });
          }),
          if (msg.isNotEmpty) Text(msg, textAlign: TextAlign.center, style: TextStyle(color: C.primary, fontWeight: FontWeight.w700)),
        ]);
      },
    );
  }
}
