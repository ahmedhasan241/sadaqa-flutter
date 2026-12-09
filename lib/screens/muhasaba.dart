import 'dart:async';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../services/store.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../widgets/ui.dart';

/// «محاسبة النفس»: a short nightly review — what went well today with Allah, with oneself and with
/// people — plus one thing to do better tomorrow. Kept on the phone only (Store `muhasaba`:
/// { "2026-12-06": { "done": ["salah", …], "note": "…" } }).
class MuhasabaScreen extends StatefulWidget {
  const MuhasabaScreen({super.key});
  @override
  State<MuhasabaScreen> createState() => _MuhasabaScreenState();
}

const _groups = <(String, IconData, List<(String, String)>)>[
  ('مع الله', Icons.mosque_rounded, [
    ('salah', 'صلّيت الصلوات الخمس في وقتها'),
    ('quran', 'قرأت وردي من القرآن'),
    ('azkar', 'حافظت على أذكار الصباح والمساء'),
    ('dua', 'دعوت الله لنفسي ولغيري'),
    ('nafl', 'تقرّبت بنافلة: سنة راتبة أو ضحى أو وتر'),
  ]),
  ('مع نفسي', Icons.self_improvement_rounded, [
    ('tongue', 'حفظت لساني من الغيبة والكذب والكلام الجارح'),
    ('eyes', 'غضضت بصري عمّا لا يحل'),
    ('istighfar', 'استغفرت الله وتبت من تقصيري'),
    ('learn', 'تعلّمت شيئًا نافعًا في ديني أو دنياي'),
    ('time', 'لم أُضيّع وقتي فيما لا ينفع'),
  ]),
  ('مع الناس', Icons.diversity_3_rounded, [
    ('parents', 'بررت والديّ أو وصلت رحمي'),
    ('kindness', 'أحسنت إلى أحد أو أدخلت عليه السرور'),
    ('harm', 'لم أظلم أحدًا ولم أؤذه بقول أو فعل'),
    ('work', 'أدّيت عملي أو دراستي بأمانة وإتقان'),
    ('sadaqa', 'تصدّقت ولو بقليل أو بكلمة طيبة'),
  ]),
];

final _total = _groups.fold<int>(0, (n, g) => n + g.$3.length);

class _MuhasabaScreenState extends State<MuhasabaScreen> {
  Map<String, dynamic> all = {};
  bool loaded = false;
  int back = 0; // 0 today, 1 yesterday
  final note = TextEditingController();
  Timer? _debounce;

  String get _key => dateKey(DateTime.now().subtract(Duration(days: back)));

  @override
  void initState() {
    super.initState();
    Store.get<Map>('muhasaba', {}).then((v) {
      if (!mounted) return;
      setState(() {
        all = Map<String, dynamic>.from(v);
        loaded = true;
        note.text = _day(_key)['note'] ?? '';
      });
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    note.dispose();
    super.dispose();
  }

  Map<String, dynamic> _day(String k) => Map<String, dynamic>.from((all[k] as Map?) ?? const {});
  Set<String> _done(String k) => {for (final x in (_day(k)['done'] as List?) ?? const []) '$x'};

  void _put(Map<String, dynamic> d) {
    all[_key] = d;
    // Keep the last 120 days.
    final keys = all.keys.toList()..sort();
    for (final k in keys.take((keys.length - 120).clamp(0, keys.length))) {
      all.remove(k);
    }
    Store.set('muhasaba', all);
  }

  void _toggle(String id) {
    HapticFeedback.selectionClick();
    final d = _day(_key);
    final done = _done(_key);
    done.contains(id) ? done.remove(id) : done.add(id);
    d['done'] = done.toList();
    setState(() => _put(d));
  }

  void _setBack(int b) {
    setState(() {
      back = b;
      note.text = _day(_key)['note'] ?? '';
    });
  }

  int _streak() {
    var n = 0;
    for (var i = 0; i < 120; i++) {
      final k = dateKey(DateTime.now().subtract(Duration(days: i)));
      if (_done(k).isNotEmpty) {
        n++;
      } else if (i > 0) {
        break;
      }
    }
    return n;
  }

  @override
  Widget build(BuildContext context) {
    if (!loaded) return const LoadingPage(title: 'محاسبة النفس');
    final done = _done(_key);
    final pct = (done.length / _total * 100).round();
    final week = [for (var i = 6; i >= 0; i--) DateTime.now().subtract(Duration(days: i))];
    return AppPage(title: 'محاسبة النفس', children: [
      HeroBanner(
        kicker: '﴿وَلْتَنظُرْ نَفْسٌۭ مَّا قَدَّمَتْ لِغَدٍۢ﴾ [الحشر: ١٨]',
        title: 'محاسبة النفس',
        subtitle: 'دقيقتان قبل النوم: احمد الله على ما وُفّقت إليه، واستغفره مما قصّرت فيه، واعزم على خيرٍ غدًا.',
        icon: Icons.nights_stay_rounded,
        colors: G.night,
        stats: [(done.length, 'من ${toAr(_total)} اليوم')],
        child: Row(children: [
          SizedBox(
            width: 54,
            height: 54,
            child: Stack(alignment: Alignment.center, children: [
              SizedBox.expand(
                child: TweenAnimationBuilder<double>(
                  tween: Tween(end: done.length / _total),
                  duration: const Duration(milliseconds: 600),
                  curve: Curves.easeOutCubic,
                  builder: (_, v, _) => CircularProgressIndicator(value: v, strokeWidth: 5, strokeCap: StrokeCap.round, color: C.goldOnDark, backgroundColor: Colors.white24),
                ),
              ),
              Text('${toAr(pct)}٪', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 13)),
            ]),
          ),
          const SizedBox(width: S.md),
          Expanded(
            child: Text(
              pct >= 80
                  ? 'يوم مبارك — الحمد لله الذي بنعمته تتم الصالحات'
                  : pct >= 40
                      ? 'خير كثير، واستعن بالله على ما بقي'
                      : 'لا تيأس؛ كل يوم بداية جديدة، والتوبة تجبّ ما قبلها',
              style: const TextStyle(color: C.onPrimaryMuted, fontSize: 13.5, height: 1.6),
            ),
          ),
        ]),
      ),
      if (_streak() > 1)
        Text('🔥 سلسلة محاسبتك: ${arCount(_streak(), daysN)} — ثبّتك الله', textAlign: TextAlign.center, style: TextStyle(color: C.gold, fontWeight: FontWeight.w700)),
      ChipBar<int>(items: const [(0, 'اليوم'), (1, 'أمس')], value: back, onChanged: _setBack),
      for (final g in _groups)
        AppCard(
          padding: const EdgeInsets.fromLTRB(S.md, S.md, S.md, S.sm),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Icon(g.$2, color: C.gold, size: 20),
              const SizedBox(width: S.sm),
              Expanded(child: Text(g.$1, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: C.primary))),
              Text('${toAr(g.$3.where((x) => done.contains(x.$1)).length)}/${toAr(g.$3.length)}', style: mutedStyle),
            ]),
            const SizedBox(height: 4),
            for (final (id, label) in g.$3)
              InkWell(
                borderRadius: BorderRadius.circular(R.sm),
                onTap: () => _toggle(id),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 7),
                  child: Row(children: [
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      width: 24,
                      height: 24,
                      decoration: BoxDecoration(
                        color: done.contains(id) ? C.primaryFill : Colors.transparent,
                        borderRadius: BorderRadius.circular(7),
                        border: Border.all(color: done.contains(id) ? C.primary : C.border, width: 2),
                      ),
                      child: done.contains(id) ? const Icon(Icons.check_rounded, color: Colors.white, size: 17) : null,
                    ),
                    const SizedBox(width: S.md),
                    Expanded(
                      child: Text(label,
                          style: TextStyle(fontSize: 14.5, height: 1.5, color: done.contains(id) ? C.text : C.text.withValues(alpha: 0.85), fontWeight: done.contains(id) ? FontWeight.w700 : FontWeight.w500)),
                    ),
                  ]),
                ),
              ),
          ]),
        ),
      AppCard(
        padding: const EdgeInsets.all(S.md),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('ماذا أُحسّن غدًا؟', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5, color: C.primary)),
          const SizedBox(height: S.sm),
          TextField(
            controller: note,
            minLines: 2,
            maxLines: 5,
            decoration: const InputDecoration(hintText: 'نيّة واحدة صغيرة لغدٍ أفضل…'),
            onChanged: (v) {
              _debounce?.cancel();
              _debounce = Timer(const Duration(milliseconds: 500), () {
                final d = _day(_key)..['note'] = v.trim();
                _put(d);
              });
            },
          ),
        ]),
      ),
      const SectionTitle('آخر سبعة أيام'),
      AppCard(
        padding: const EdgeInsets.fromLTRB(S.md, S.lg, S.md, S.md),
        child: SizedBox(
          height: 120,
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            for (final d in week)
              Expanded(
                child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                  Text(toAr(_done(dateKey(d)).length), style: mutedStyle.copyWith(fontSize: 11)),
                  const SizedBox(height: 2),
                  TweenAnimationBuilder<double>(
                    tween: Tween(end: _done(dateKey(d)).length / _total),
                    duration: const Duration(milliseconds: 700),
                    curve: Curves.easeOutCubic,
                    builder: (_, v, _) => Container(
                      width: 18,
                      height: 4 + 70 * v,
                      decoration: BoxDecoration(
                        color: dateKey(d) == dateKey() ? C.gold : C.primary,
                        borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(const ['ن', 'ث', 'ر', 'خ', 'ج', 'س', 'ح'][d.weekday - 1], style: mutedStyle.copyWith(fontSize: 12, fontWeight: dateKey(d) == dateKey() ? FontWeight.w800 : null)),
                ]),
              ),
          ]),
        ),
      ),
      Text('محاسبتك على هاتفك فقط، لا يراها أحد غيرك.', textAlign: TextAlign.center, style: mutedStyle.copyWith(fontSize: 12)),
    ]);
  }
}
