import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../data/repo.dart';
import '../services/store.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../util/recite_match.dart';
import '../widgets/motion.dart';
import '../widgets/ui.dart';
import 'prophets.dart' show surahName;

/// «التسميع بالكتابة»: test your memorisation by writing. The previous ayah is shown, the next one is
/// hidden word by word; type it from memory and each right word appears in its place (tashkeel and
/// hamza seats don't matter). «كلمة» reveals one word, «أظهر الآية» all of it. Resumes where you left
/// off (Store `reciteWrite` {s, a}).

class _Ayah {
  final int s, a;
  final String uthmani;
  final List<String> target; // normalised words to match
  final List<String> plain; // the same words as written (for hints typed into the field)
  final List<String> shown; // the words to display (Uthmani when they line up, else plain)
  _Ayah(this.s, this.a, this.uthmani, this.target, this.plain, this.shown);
}

class ReciteWriteScreen extends StatefulWidget {
  const ReciteWriteScreen({super.key});
  @override
  State<ReciteWriteScreen> createState() => _ReciteWriteScreenState();
}

class _ReciteWriteScreenState extends State<ReciteWriteScreen> {
  final Map<int, List<_Ayah>> bySurah = {};
  List<Map> surahs = [];
  int s = 1, a = 1; // surah, current ayah (1-based)
  bool started = false;
  final ctl = TextEditingController();
  final focus = FocusNode();
  int floor = 0; // words revealed by «كلمة» / «أظهر الآية»
  bool helped = false, done = false;
  int right = 0, helpedCount = 0, burst = 0;
  Map? resume;

  @override
  void initState() {
    super.initState();
    _load();
    ctl.addListener(_typed);
  }

  @override
  void dispose() {
    ctl.dispose();
    focus.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final v = await Future.wait([Repo.quran(), Repo.load('quran_search'), Store.get<Map>('reciteWrite', {})]);
    final q = v[0] as Map<String, dynamic>, qs = v[1] as List;
    final letter = RegExp('[ء-ي]');
    final pages = q['pages'] as List;
    for (var pi = 0; pi < pages.length; pi++) {
      final page = pages[pi] as List;
      for (var j = 0; j < page.length; j++) {
        final x = page[j] as List;
        final si = (x[0] as num).toInt(), ai = (x[1] as num).toInt();
        final p = '${(qs[pi] as List)[j]}';
        final basmala = ai == 1 && si != 1 && si != 9;
        final target = reciteWords(p, dropBasmala: basmala);
        var plainWords = p.split(' ').where((w) => letter.hasMatch(stripTashkeel(w))).toList();
        if (basmala && plainWords.length > target.length) plainWords = plainWords.sublist(plainWords.length - target.length);
        final uth = '${x[2]}'.split(' ').where((w) => letter.hasMatch(stripTashkeel(w))).toList();
        bySurah.putIfAbsent(si, () => []).add(_Ayah(si, ai, '${x[2]}', target, plainWords, uth.length == target.length ? uth : plainWords));
      }
    }
    if (!mounted) return;
    final r = v[2] as Map;
    setState(() {
      surahs = [for (final x in q['surahs'] as List) x as Map];
      if (r['s'] is num) {
        resume = r;
        s = (r['s'] as num).toInt();
        a = ((r['a'] as num?) ?? 1).toInt();
      }
    });
  }

  List<_Ayah> get ayat => bySurah[s] ?? const [];
  _Ayah? get cur => a >= 1 && a <= ayat.length ? ayat[a - 1] : null;
  int get shownWords {
    final c = cur;
    if (c == null) return 0;
    return matchedWords(c.target, ctl.text).clamp(floor, c.target.length);
  }

  void _typed() {
    final c = cur;
    if (c == null || done) return;
    if (shownWords >= c.target.length) {
      _complete();
    } else {
      setState(() {});
    }
  }

  void _complete() {
    HapticFeedback.mediumImpact();
    setState(() {
      done = true;
      if (helped) {
        helpedCount++;
      } else {
        right++;
        burst++;
      }
    });
  }

  void _hint() {
    final c = cur;
    if (c == null || done) return;
    HapticFeedback.selectionClick();
    final n = shownWords + 1;
    setState(() {
      helped = true;
      floor = n;
    });
    ctl.value = TextEditingValue(text: '${c.plain.take(n).join(' ')} ', selection: TextSelection.collapsed(offset: '${c.plain.take(n).join(' ')} '.length));
    if (n >= c.target.length) _complete();
  }

  void _reveal() {
    final c = cur;
    if (c == null || done) return;
    setState(() {
      helped = true;
      floor = c.target.length;
    });
    _complete();
  }

  Future<void> _next() async {
    if (a < ayat.length) {
      setState(() {
        a++;
        floor = 0;
        helped = false;
        done = false;
      });
      ctl.clear();
      focus.requestFocus();
      await Store.set('reciteWrite', {'s': s, 'a': a});
      return;
    }
    // The end of the surah.
    await Store.set('reciteWrite', {'s': s < 114 ? s + 1 : 1, 'a': 1});
    if (!mounted) return;
    focus.unfocus();
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: Pop(child: Icon(Icons.emoji_events_rounded, color: C.gold, size: 54)),
        title: Text('أتممت تسميع سورة ${surahName(s)}'),
        content: Text('من حفظك: ${toAr(right)} · بمساعدة: ${toAr(helpedCount)}', textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w800)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إنهاء')),
          if (s < 114)
            FilledButton(
              onPressed: () {
                Navigator.pop(ctx);
                _start(s + 1, 1);
              },
              child: Text('سورة ${surahName(s + 1)}'),
            ),
        ],
      ),
    );
  }

  void _start(int surah, int ayah) {
    setState(() {
      s = surah;
      a = ayah.clamp(1, (bySurah[surah] ?? const []).length);
      started = true;
      floor = 0;
      helped = false;
      done = false;
      right = 0;
      helpedCount = 0;
    });
    ctl.clear();
    Store.set('reciteWrite', {'s': s, 'a': a});
    WidgetsBinding.instance.addPostFrameCallback((_) => focus.requestFocus());
  }

  Future<void> _pickSurah() async {
    final v = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => SizedBox(
        height: MediaQuery.sizeOf(ctx).height * 0.75,
        child: ListView.builder(
          itemCount: surahs.length,
          itemBuilder: (_, i) {
            final x = surahs[i];
            final n = (x['n'] as num).toInt();
            return ListTile(
              selected: n == s,
              leading: CircleAvatar(radius: 16, backgroundColor: C.primarySoft, child: Text(toAr(n), style: TextStyle(fontSize: 12, color: C.primary, fontWeight: FontWeight.w800))),
              title: Text('سورة ${surahName(n)}', style: const TextStyle(fontWeight: FontWeight.w800)),
              trailing: Text(arCount((x['ayahs'] as num).toInt(), const Noun('آية', 'آيتان', 'آيات', 'آية')), style: mutedStyle),
              onTap: () => Navigator.pop(ctx, n),
            );
          },
        ),
      ),
    );
    if (v != null) setState(() => (s = v, a = 1));
  }

  @override
  Widget build(BuildContext context) {
    if (bySurah.isEmpty) return const LoadingPage(title: 'التسميع بالكتابة');
    return AppPage(title: 'التسميع بالكتابة', children: started ? _session() : _setup());
  }

  List<Widget> _setup() {
    final count = ayat.length;
    return [
      Container(
        padding: const EdgeInsets.all(S.lg),
        decoration: BoxDecoration(gradient: const LinearGradient(begin: Alignment.topRight, end: Alignment.bottomLeft, colors: G.primary), borderRadius: BorderRadius.circular(R.xl), boxShadow: raisedShadow),
        child: Row(children: [
          Float(child: Icon(Icons.edit_note_rounded, color: C.goldOnDark, size: 48)),
          const SizedBox(width: S.md),
          const Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('سمّع حفظك بالكتابة', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 20)),
              SizedBox(height: 4),
              Text('تُخفى الآية، فتكتبها من حفظك وتظهر كل كلمة صحيحة في مكانها. لا يهم التشكيل.', style: TextStyle(color: C.onPrimaryMuted, height: 1.6)),
            ]),
          ),
        ]),
      ),
      if (resume != null)
        AppCard(
          onTap: () => _start((resume!['s'] as num).toInt(), ((resume!['a'] as num?) ?? 1).toInt()),
          child: Row(children: [
            Icon(Icons.history_rounded, color: C.primary),
            const SizedBox(width: S.md),
            Expanded(child: Text('تابع: سورة ${surahName(resume!['s'])} — الآية ${toAr(resume!['a'] ?? 1)}', style: const TextStyle(fontWeight: FontWeight.w800))),
            Icon(Icons.chevron_right_rounded, color: C.muted),
          ]),
        ),
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('السورة', style: mutedStyle),
          const SizedBox(height: 4),
          OutlinedButton.icon(
            onPressed: _pickSurah,
            icon: const Icon(Icons.keyboard_arrow_down_rounded),
            label: Text('سورة ${surahName(s)}', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
          ),
          const SizedBox(height: S.md),
          Text('ابدأ من الآية', style: mutedStyle),
          Row(children: [
            IconButton.filledTonal(onPressed: a > 1 ? () => setState(() => a--) : null, icon: const Icon(Icons.remove_rounded)),
            Expanded(child: Text('${toAr(a)} من ${toAr(count)}', textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18))),
            IconButton.filledTonal(onPressed: a < count ? () => setState(() => a++) : null, icon: const Icon(Icons.add_rounded)),
          ]),
          const SizedBox(height: S.md),
          AppButton('ابدأ التسميع', icon: Icons.play_arrow_rounded, onPressed: () => _start(s, a)),
        ]),
      ),
      Text('تُكتب الآية التالية بعد الآية الظاهرة — ابدأ من الآية الأولى لتسمّع السورة كلها.', textAlign: TextAlign.center, style: mutedStyle.copyWith(fontSize: 12.5, height: 1.7)),
    ];
  }

  List<Widget> _session() {
    final c = cur!;
    final prev = a > 1 ? ayat[a - 2] : null;
    final n = shownWords;
    final ok = done || onTrack(c.target, ctl.text);
    return [
      Row(children: [
        Expanded(child: Text('سورة ${surahName(s)} · الآية ${toAr(a)} من ${toAr(ayat.length)}', maxLines: 1, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15.5))),
        _Chip(icon: Icons.check_circle_rounded, text: toAr(right), color: C.primary),
        const SizedBox(width: 6),
        _Chip(icon: Icons.lightbulb_rounded, text: toAr(helpedCount), color: C.gold),
      ]),
      ClipRRect(
        borderRadius: BorderRadius.circular(99),
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: (a - 1 + (done ? 1 : 0)) / ayat.length),
          duration: const Duration(milliseconds: 400),
          builder: (_, v, _) => LinearProgressIndicator(value: v, minHeight: 8, color: C.primary, backgroundColor: C.border),
        ),
      ),
      // The ayah before, as the cue.
      Container(
        padding: const EdgeInsets.all(S.md),
        decoration: BoxDecoration(color: C.primarySoft, borderRadius: BorderRadius.circular(R.lg)),
        child: prev == null
            ? Text('بداية السورة — اكتب الآية الأولى', textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w800, color: C.primary))
            : Text('${prev.uthmani} ﴿${toAr(prev.a)}﴾', textAlign: TextAlign.center, style: serifStyle.copyWith(fontSize: 21, height: 2, color: C.text)),
      ),
      // The hidden ayah: right words appear in their place.
      AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        padding: const EdgeInsets.all(S.md),
        decoration: BoxDecoration(
          color: done ? Color.alphaBlend((helped ? C.gold : C.primary).withValues(alpha: 0.1), C.card) : C.card,
          borderRadius: BorderRadius.circular(R.lg),
          border: Border.all(color: done ? (helped ? C.gold : C.primary) : C.border, width: done ? 2 : 1),
          boxShadow: cardShadow,
        ),
        child: Stack(alignment: Alignment.center, clipBehavior: Clip.none, children: [
          Wrap(alignment: WrapAlignment.center, spacing: 8, runSpacing: 10, children: [
            for (var i = 0; i < c.shown.length; i++)
              i < n
                  ? Pop(key: ValueKey('w$a-$i'), child: Text(c.shown[i], style: serifStyle.copyWith(fontSize: 23, height: 1.7, color: i < floor && helped ? C.gold : C.primary)))
                  : Container(
                      margin: const EdgeInsets.only(top: 14),
                      width: 10.0 + c.target[i].length * 9,
                      height: 14,
                      decoration: BoxDecoration(color: C.border.withValues(alpha: 0.7), borderRadius: BorderRadius.circular(6)),
                    ),
            if (done) Text('﴿${toAr(a)}﴾', style: serifStyle.copyWith(fontSize: 21, height: 1.8, color: C.muted)),
          ]),
          Celebration(trigger: burst, count: 16, spread: 120),
        ]),
      ),
      if (!done)
        TextField(
          controller: ctl,
          focusNode: focus,
          minLines: 2,
          maxLines: 4,
          textDirection: TextDirection.rtl,
          style: const TextStyle(fontSize: 18, height: 1.7),
          decoration: InputDecoration(
            hintText: 'اكتب الآية من حفظك…',
            filled: true,
            fillColor: C.card,
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(R.lg), borderSide: BorderSide(color: ok ? C.border : C.danger, width: ok ? 1 : 2)),
            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(R.lg), borderSide: BorderSide(color: ok ? C.primary : C.danger, width: 2)),
            helperText: ok ? '${toAr(n)} من ${toAr(c.target.length)} كلمة' : 'راجع الكلمة الأخيرة',
            helperStyle: TextStyle(color: ok ? C.muted : C.danger, fontWeight: FontWeight.w700),
          ),
        ),
      if (!done)
        Row(children: [
          Expanded(child: AppButton('كلمة', icon: Icons.lightbulb_rounded, outline: true, onPressed: _hint)),
          const SizedBox(width: S.sm),
          Expanded(child: AppButton('أظهر الآية', icon: Icons.visibility_rounded, outline: true, onPressed: _reveal)),
        ])
      else ...[
        Text(helped ? 'أكملتها بمساعدة — راجعها مرة أخرى' : 'ما شاء الله! من حفظك تمامًا', textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w900, color: helped ? C.gold : C.primary)),
        Pop(child: AppButton(a < ayat.length ? 'الآية التالية' : 'إنهاء السورة', icon: Icons.arrow_forward_rounded, iconEnd: true, onPressed: _next)),
      ],
      TextButton(onPressed: () => setState(() => started = false), child: const Text('تغيير السورة')),
    ];
  }
}

class _Chip extends StatelessWidget {
  final IconData icon;
  final String text;
  final Color color;
  const _Chip({required this.icon, required this.text, required this.color});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
        decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(99)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [Icon(icon, size: 16, color: color), const SizedBox(width: 4), Text(text, style: TextStyle(fontWeight: FontWeight.w900, color: color))]),
      );
}
