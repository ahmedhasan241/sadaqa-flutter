import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../data/repo.dart';
import '../services/player.dart';
import '../services/quran_tools.dart';
import '../services/store.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../widgets/motion.dart';
import '../widgets/share_card.dart';
import '../widgets/ui.dart';

String _today() {
  final d = DateTime.now();
  return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}

/// Salawat said per day ({"2026-12-04": 120}) — also counted from the 5-minute reminder screen.
class SalawatLog {
  static Future<Map<String, int>> all() async => {for (final e in (await Store.get<Map>('salawatLog', {})).entries) e.key as String: (e.value as num).toInt()};
  static Future<int> today() async => (await all())[_today()] ?? 0;
  static Future<int> add([int n = 1]) async {
    final m = await all();
    m[_today()] = (m[_today()] ?? 0) + n;
    await Store.set('salawatLog', m);
    return m[_today()]!;
  }
}

const _forms = [
  ('الصلاة الإبراهيمية', 'اللَّهُمَّ صَلِّ عَلَى مُحَمَّدٍ وَعَلَى آلِ مُحَمَّدٍ، كَمَا صَلَّيْتَ عَلَى إِبْرَاهِيمَ وَعَلَى آلِ إِبْرَاهِيمَ، إِنَّكَ حَمِيدٌ مَجِيدٌ، اللَّهُمَّ بَارِكْ عَلَى مُحَمَّدٍ وَعَلَى آلِ مُحَمَّدٍ، كَمَا بَارَكْتَ عَلَى إِبْرَاهِيمَ وَعَلَى آلِ إِبْرَاهِيمَ، إِنَّكَ حَمِيدٌ مَجِيدٌ', 'رواه البخاري (3370)'),
  ('على أزواجه وذريته', 'اللَّهُمَّ صَلِّ عَلَى مُحَمَّدٍ وَأَزْوَاجِهِ وَذُرِّيَّتِهِ، كَمَا صَلَّيْتَ عَلَى آلِ إِبْرَاهِيمَ، وَبَارِكْ عَلَى مُحَمَّدٍ وَأَزْوَاجِهِ وَذُرِّيَّتِهِ، كَمَا بَارَكْتَ عَلَى آلِ إِبْرَاهِيمَ، إِنَّكَ حَمِيدٌ مَجِيدٌ', 'متفق عليه'),
  ('عبدك ورسولك', 'اللَّهُمَّ صَلِّ عَلَى مُحَمَّدٍ عَبْدِكَ وَرَسُولِكَ، كَمَا صَلَّيْتَ عَلَى إِبْرَاهِيمَ، وَبَارِكْ عَلَى مُحَمَّدٍ وَعَلَى آلِ مُحَمَّدٍ، كَمَا بَارَكْتَ عَلَى إِبْرَاهِيمَ', 'رواه البخاري (6358)'),
  ('صيغة مختصرة', 'اللَّهُمَّ صَلِّ وَسَلِّمْ وَبَارِكْ عَلَى نَبِيِّنَا مُحَمَّدٍ', 'تكفي في الإكثار طوال اليوم'),
];

const _virtues = [
  ('﴿إِنَّ اللَّهَ وَمَلَائِكَتَهُ يُصَلُّونَ عَلَى النَّبِيِّ ۚ يَا أَيُّهَا الَّذِينَ آمَنُوا صَلُّوا عَلَيْهِ وَسَلِّمُوا تَسْلِيمًا﴾', 'الأحزاب: 56'),
  ('«مَنْ صَلَّى عَلَيَّ وَاحِدَةً صَلَّى اللَّهُ عَلَيْهِ بِهَا عَشْرًا»', 'رواه مسلم (408)'),
  ('«إِنَّ لِلَّهِ مَلَائِكَةً سَيَّاحِينَ فِي الْأَرْضِ يُبَلِّغُونِي مِنْ أُمَّتِي السَّلَامَ»', 'رواه النسائي (1282)، وصححه الألباني'),
  ('«الْبَخِيلُ مَنْ ذُكِرْتُ عِنْدَهُ فَلَمْ يُصَلِّ عَلَيَّ»', 'رواه الترمذي (3546)، وصححه الألباني'),
  ('«إِنَّ مِنْ أَفْضَلِ أَيَّامِكُمْ يَوْمَ الْجُمُعَةِ… فَأَكْثِرُوا عَلَيَّ مِنَ الصَّلَاةِ فِيهِ، فَإِنَّ صَلَاتَكُمْ مَعْرُوضَةٌ عَلَيَّ»', 'رواه أبو داود (1047)، وصححه الألباني'),
];

/// «الصلاة على النبي ﷺ»: a big counter with a daily goal, the authentic forms and their virtues.
class SalawatScreen extends StatefulWidget {
  const SalawatScreen({super.key});
  @override
  State<SalawatScreen> createState() => _SalawatScreenState();
}

class _SalawatScreenState extends State<SalawatScreen> {
  int today = 0, goal = 100, week = 0;
  double pulse = 1;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final all = await SalawatLog.all();
    final g = (await Store.get<num>('salawatGoal', 100)).toInt();
    final now = DateTime.now();
    var w = 0;
    for (var i = 0; i < 7; i++) {
      final d = now.subtract(Duration(days: i));
      w += all['${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}'] ?? 0;
    }
    if (mounted) setState(() => (today = all[_today()] ?? 0, goal = g, week = w));
  }

  Future<void> _tap() async {
    final before = today;
    HapticFeedback.lightImpact();
    setState(() => (today++, week++, pulse = 0.92));
    Future.delayed(const Duration(milliseconds: 90), () => mounted ? setState(() => pulse = 1) : null);
    await SalawatLog.add();
    if (before < goal && today >= goal) {
      HapticFeedback.heavyImpact();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('بلغت هدفك اليوم: ${toAr(goal)} صلاة على النبي ﷺ — زادك الله نورًا 🤍')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final friday = DateTime.now().weekday == DateTime.friday;
    final p = (today / goal).clamp(0.0, 1.0);
    return AppPage(title: 'الصلاة على النبي ﷺ', children: [
      if (friday)
        AppCard(
          color: C.goldSoft,
          child: const Row(children: [
            Icon(Icons.star_rounded, color: C.gold),
            SizedBox(width: S.sm),
            Expanded(child: Text('اليوم الجمعة — «فَأَكْثِرُوا عَلَيَّ مِنَ الصَّلَاةِ فِيهِ»', style: TextStyle(fontWeight: FontWeight.w700))),
          ]),
        ),
      Container(
        padding: const EdgeInsets.all(S.xl),
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: G.primary, begin: Alignment.topRight, end: Alignment.bottomLeft),
          borderRadius: BorderRadius.circular(R.xl),
          boxShadow: raisedShadow,
        ),
        child: Column(children: [
          const Text('اللَّهُمَّ صَلِّ وَسَلِّمْ عَلَى نَبِيِّنَا مُحَمَّدٍ', textAlign: TextAlign.center, style: TextStyle(fontFamily: F.serif, color: Colors.white, fontSize: 22, height: 1.8)),
          const SizedBox(height: S.lg),
          GestureDetector(
            onTap: _tap,
            child: AnimatedScale(
              scale: pulse,
              duration: const Duration(milliseconds: 90),
              child: SizedBox(
                width: 200,
                height: 200,
                child: Stack(alignment: Alignment.center, children: [
                  SizedBox(
                    width: 200,
                    height: 200,
                    child: CircularProgressIndicator(value: p, strokeWidth: 10, color: C.gold, backgroundColor: Colors.white.withValues(alpha: 0.15), strokeCap: StrokeCap.round),
                  ),
                  Container(
                    width: 168,
                    height: 168,
                    decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white.withValues(alpha: 0.1), border: Border.all(color: Colors.white24)),
                    child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                      Text(toAr(today), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 46, height: 1.2)),
                      Text('من ${toAr(goal)} اليوم', style: const TextStyle(color: C.goldSoft, fontSize: 13)),
                      const SizedBox(height: 4),
                      const Text('اضغط للعدّ', style: TextStyle(color: Colors.white54, fontSize: 11.5)),
                    ]),
                  ),
                ]),
              ),
            ),
          ),
          const SizedBox(height: S.md),
          Text('هذا الأسبوع: ${toAr(week)}', style: const TextStyle(color: C.onPrimaryMuted)),
        ]),
      ),
      ChipBar<int>(
        items: const [(33, 'هدف ٣٣'), (100, 'هدف ١٠٠'), (300, 'هدف ٣٠٠'), (1000, 'هدف ١٠٠٠')],
        value: goal,
        onChanged: (v) {
          Store.set('salawatGoal', v);
          setState(() => goal = v);
        },
      ),
      const SectionTitle('صيغ الصلاة على النبي ﷺ'),
      for (final (t, text, src) in _forms)
        AppCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(t, style: const TextStyle(color: C.primary, fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text(text, textAlign: TextAlign.center, style: serifStyle.copyWith(fontSize: 19.5)),
            Row(children: [
              Expanded(child: Text(src, style: mutedStyle.copyWith(fontSize: 12))),
              ShareCardButton(ShareContent(label: 'الصلاة على النبي ﷺ', text: text, source: src)),
            ]),
          ]),
        ),
      const SectionTitle('فضل الصلاة على النبي ﷺ'),
      for (final (text, src) in _virtues)
        AppCard(
          color: C.paper,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(text, textAlign: TextAlign.center, style: serifStyle.copyWith(fontSize: 18.5)),
            Text(src, textAlign: TextAlign.center, style: mutedStyle.copyWith(fontSize: 12)),
          ]),
        ),
    ]);
  }
}

// ---------------- الرقية الشرعية ----------------

class _Ruqya {
  final String title, source;
  final List<(int, int, int)> ayat; // surah, from, to
  final String? text;
  final int times;
  const _Ruqya(this.title, this.source, {this.ayat = const [], this.text, this.times = 1});
}

const _ruqya = [
  _Ruqya('سورة الفاتحة', 'رقى بها الصحابي فشُفي اللديغ، وقال ﷺ: «وَمَا يُدْرِيكَ أَنَّهَا رُقْيَةٌ» — متفق عليه', ayat: [(1, 1, 7)]),
  _Ruqya('آية الكرسي', '«لَمْ يَزَلْ عَلَيْكَ مِنَ اللَّهِ حَافِظٌ، وَلَا يَقْرَبُكَ شَيْطَانٌ حَتَّى تُصْبِحَ» — رواه البخاري', ayat: [(2, 255, 255)]),
  _Ruqya('خواتيم سورة البقرة', '«مَنْ قَرَأَ بِالْآيَتَيْنِ مِنْ آخِرِ سُورَةِ الْبَقَرَةِ فِي لَيْلَةٍ كَفَتَاهُ» — متفق عليه', ayat: [(2, 285, 286)]),
  _Ruqya('سورة الإخلاص', 'كان ﷺ ينفث بالمعوذات في كفيه ويمسح بهما جسده — رواه البخاري', ayat: [(112, 1, 4)], times: 3),
  _Ruqya('سورة الفلق', 'رواه البخاري', ayat: [(113, 1, 5)], times: 3),
  _Ruqya('سورة الناس', 'رواه البخاري', ayat: [(114, 1, 6)], times: 3),
  _Ruqya('ضع يدك على موضع الألم', 'رواه مسلم (2202)', text: 'بِسْمِ اللَّهِ (ثَلَاثًا)، أَعُوذُ بِاللَّهِ وَقُدْرَتِهِ مِنْ شَرِّ مَا أَجِدُ وَأُحَاذِرُ', times: 7),
  _Ruqya('رقية النبي ﷺ', 'رواه البخاري (5743)', text: 'اللَّهُمَّ رَبَّ النَّاسِ، أَذْهِبِ الْبَاسَ، اشْفِهِ وَأَنْتَ الشَّافِي، لَا شِفَاءَ إِلَّا شِفَاؤُكَ، شِفَاءً لَا يُغَادِرُ سَقَمًا'),
  _Ruqya('رقية جبريل عليه السلام', 'رواه مسلم (2186)', text: 'بِسْمِ اللَّهِ أَرْقِيكَ، مِنْ كُلِّ شَيْءٍ يُؤْذِيكَ، مِنْ شَرِّ كُلِّ نَفْسٍ أَوْ عَيْنِ حَاسِدٍ، اللَّهُ يَشْفِيكَ، بِسْمِ اللَّهِ أَرْقِيكَ'),
  _Ruqya('عند زيارة المريض', 'رواه أبو داود (3106) والترمذي، وصححه الألباني', text: 'أَسْأَلُ اللَّهَ الْعَظِيمَ، رَبَّ الْعَرْشِ الْعَظِيمِ، أَنْ يَشْفِيَكَ', times: 7),
  _Ruqya('التحصين من كل شر', 'رواه مسلم (2708)', text: 'أَعُوذُ بِكَلِمَاتِ اللَّهِ التَّامَّاتِ مِنْ شَرِّ مَا خَلَقَ', times: 3),
  _Ruqya('للحفظ من كل ضر', '«لَمْ يَضُرَّهُ شَيْءٌ» — رواه أبو داود والترمذي، وصححه الألباني', text: 'بِسْمِ اللَّهِ الَّذِي لَا يَضُرُّ مَعَ اسْمِهِ شَيْءٌ فِي الْأَرْضِ وَلَا فِي السَّمَاءِ، وَهُوَ السَّمِيعُ الْعَلِيمُ', times: 3),
];

/// «الرقية الشرعية» from the Quran and the authentic Sunnah, with a counter for the repeated ones.
class RuqyahScreen extends StatefulWidget {
  const RuqyahScreen({super.key});
  @override
  State<RuqyahScreen> createState() => _RuqyahScreenState();
}

class _RuqyahScreenState extends State<RuqyahScreen> {
  Map<String, String> text = {}; // "s:a" → ayah
  final counts = <int, int>{};
  int? playing;

  @override
  void initState() {
    super.initState();
    Repo.quran().then((q) {
      final m = <String, String>{};
      for (final page in q['pages'] as List) {
        for (final a in page as List) {
          m['${a[0]}:${a[1]}'] = a[2] as String;
        }
      }
      if (mounted) setState(() => text = m);
    });
  }

  String _ayat(_Ruqya r) => [
        for (final (s, from, to) in r.ayat)
          for (var a = from; a <= to; a++) '${text['$s:$a'] ?? ''} ﴿${toAr(a)}﴾',
      ].join(' ');

  Future<void> _listen(int i, _Ruqya r) async {
    if (playing == i) {
      await Player.stop();
      setState(() => playing = null);
      return;
    }
    setState(() => playing = i);
    for (final (s, from, to) in r.ayat) {
      for (var a = from; a <= to && playing == i; a++) {
        try {
          await Player.playOnce(Track(id: 'ruqya-$s-$a', title: r.title, subtitle: 'مشاري العفاسي', url: await QuranTools.ayahAudioUrl(s, a)));
        } catch (_) {
          break;
        }
        if (Player.current.value?.id != 'ruqya-$s-$a') break;
      }
    }
    if (mounted && playing == i) setState(() => playing = null);
  }

  @override
  Widget build(BuildContext context) {
    return AppPage(title: 'الرقية الشرعية', children: [
      const HeroBanner(
        kicker: 'من القرآن والسنة الصحيحة',
        title: 'الرقية الشرعية',
        subtitle: 'اقرأها على نفسك أو على المريض بيقين، وانفث في كفيك وامسح بهما جسدك',
        icon: Icons.healing_rounded,
        colors: G.sky,
      ),
      for (final (i, r) in _ruqya.indexed)
        AppCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Container(
                width: 28,
                height: 28,
                alignment: Alignment.center,
                decoration: const BoxDecoration(gradient: LinearGradient(colors: G.sky), shape: BoxShape.circle),
                child: Text(toAr(i + 1), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13)),
              ),
              const SizedBox(width: S.sm),
              Expanded(child: Text(r.title, style: const TextStyle(color: C.sky, fontWeight: FontWeight.w700, fontSize: 16))),
              if (r.ayat.isNotEmpty)
                IconButton(
                  tooltip: 'استماع',
                  onPressed: () => _listen(i, r),
                  icon: Icon(playing == i ? Icons.stop_circle_rounded : Icons.play_circle_rounded, color: C.primary, size: 30),
                ),
            ]),
            const SizedBox(height: S.sm),
            if (r.ayat.isNotEmpty)
              Text(text.isEmpty ? '…' : _ayat(r), textAlign: TextAlign.center, style: quranStyle.copyWith(fontSize: 21))
            else
              Text(r.text!, textAlign: TextAlign.center, style: serifStyle.copyWith(fontSize: 20)),
            const SizedBox(height: 4),
            Text(r.source, textAlign: TextAlign.center, style: mutedStyle.copyWith(fontSize: 12)),
            if (r.times > 1) ...[
              const Divider(color: C.border),
              Row(children: [
                Text('تُكرَّر ${arCount(r.times, timesN)}', style: const TextStyle(fontWeight: FontWeight.w700)),
                const Spacer(),
                PressScale(
                  onTap: () {
                    HapticFeedback.selectionClick();
                    setState(() => counts[i] = ((counts[i] ?? 0) + 1) > r.times ? 0 : (counts[i] ?? 0) + 1);
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                    decoration: BoxDecoration(color: (counts[i] ?? 0) >= r.times ? C.primary : C.skySoft, borderRadius: BorderRadius.circular(99)),
                    child: Text(
                      (counts[i] ?? 0) >= r.times ? 'تمّ ✓' : '${toAr(counts[i] ?? 0)} / ${toAr(r.times)}',
                      style: TextStyle(fontWeight: FontWeight.w700, color: (counts[i] ?? 0) >= r.times ? Colors.white : C.sky),
                    ),
                  ),
                ),
              ]),
            ],
          ]),
        ),
      const AppCard(
        color: C.goldSoft,
        child: Text('الرقية سبب، والشافي هو الله وحده. لا تُغني عن مراجعة الطبيب، وقد قال ﷺ: «تَدَاوَوْا، فَإِنَّ اللَّهَ لَمْ يَضَعْ دَاءً إِلَّا وَضَعَ لَهُ دَوَاءً» — رواه أبو داود والترمذي.', style: TextStyle(fontSize: 13.5, height: 1.8)),
      ),
    ]);
  }
}
