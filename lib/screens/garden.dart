import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../services/garden.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../widgets/motion.dart';
import '../widgets/ui.dart';

/// «غِراس الجنة»: a dhikr counter that plants a garden. Each «سبحان الله العظيم وبحمده» plants a
/// palm (Tirmidhi 3464, Albani: sahih) and each of «سبحان الله»، «الحمد لله»، «لا إله إلا الله»،
/// «الله أكبر» a plant (Tirmidhi 3462, Albani: hasan: these words are the plants of Jannah).
/// A big tap counter per dhikr, today's count, the garden as rows of tree icons (60 at most, then
/// «+N»; a full row of today's garden is celebrated), and today / last 7 days / total.
/// Store `garden` (see services/garden.dart). Same keys and wording as the web app's app/garden.tsx.

class _Dhikr {
  final String id, label, say, kind;
  const _Dhikr(this.id, this.label, this.say, this.kind);
}

/// The words to say, exactly as in the two hadith below.
const _dhikrs = [
  _Dhikr('palm', 'سبحان الله العظيم وبحمده', 'سُبْحَانَ اللَّهِ الْعَظِيمِ وَبِحَمْدِهِ', Garden.palm),
  _Dhikr('subhan', 'سبحان الله', 'سُبْحَانَ اللَّهِ', Garden.four),
  _Dhikr('hamd', 'الحمد لله', 'الْحَمْدُ لِلَّهِ', Garden.four),
  _Dhikr('tahlil', 'لا إله إلا الله', 'لاَ إِلَهَ إِلاَّ اللَّهُ', Garden.four),
  _Dhikr('takbir', 'الله أكبر', 'اللَّهُ أَكْبَرُ', Garden.four),
];

class _Hadith {
  final String kind, title, text, source, reflection;
  const _Hadith(this.kind, this.title, this.text, this.source, this.reflection);
}

/// Texts as on sunnah.com (Jami' at-Tirmidhi 3464 and 3462); grades by al-Albani in Sahih at-Tirmidhi
/// (dorar.net). Never reword them.
const _hadiths = [
  _Hadith(
    Garden.palm,
    'نخلة في الجنة',
    'مَنْ قَالَ: سُبْحَانَ اللَّهِ الْعَظِيمِ وَبِحَمْدِهِ، غُرِسَتْ لَهُ نَخْلَةٌ فِي الْجَنَّةِ',
    'عن جابر رضي الله عنه · رواه الترمذي (٣٤٦٤)، وصحّحه الألباني',
    'نخلةٌ في الجنة بكلماتٍ تقولها في ثوانٍ؛ اجعلها رفيقتك في طريقك وانتظارك.',
  ),
  _Hadith(
    Garden.four,
    'الكلمات الأربع غِراس الجنة',
    'لَقِيتُ إِبْرَاهِيمَ لَيْلَةَ أُسْرِيَ بِي، فَقَالَ: يَا مُحَمَّدُ، أَقْرِئْ أُمَّتَكَ مِنِّي السَّلاَمَ، وَأَخْبِرْهُمْ أَنَّ الْجَنَّةَ طَيِّبَةُ التُّرْبَةِ، عَذْبَةُ الْمَاءِ، وَأَنَّهَا قِيعَانٌ، وَأَنَّ غِرَاسَهَا: سُبْحَانَ اللَّهِ، وَالْحَمْدُ لِلَّهِ، وَلاَ إِلَهَ إِلاَّ اللَّهُ، وَاللَّهُ أَكْبَرُ',
    'عن ابن مسعود رضي الله عنه · رواه الترمذي (٣٤٦٢)، وحسّنه الألباني',
    'أرض الجنة قيعانٌ تنتظر غِراسك، وهذه الكلمات الأربع غِراسها؛ فأكثِر منها تكثُر حديقتك.',
  ),
];

const _perRow = 10;
const _maxIcons = 60;

IconData _iconOf(String kind) => kind == Garden.palm ? Icons.park_rounded : Icons.local_florist_rounded;
Color _colorOf(String kind) => kind == Garden.palm ? C.primary : C.gold;
Noun _nounOf(String kind) => kind == Garden.palm ? palmsN : plantsN;

class GardenScreen extends StatefulWidget {
  const GardenScreen({super.key});
  @override
  State<GardenScreen> createState() => _GardenScreenState();
}

class _GardenScreenState extends State<GardenScreen> {
  GardenLog? log;
  int sel = 0, burst = 0;
  String scope = 'today';

  /// Taps on each dhikr since the screen opened (the big counter); the garden keeps the rest.
  final session = <String, int>{};
  bool _marked = false;

  @override
  void initState() {
    super.initState();
    Garden.load().then((v) {
      if (mounted) setState(() => log = v);
    });
  }

  void _plant() {
    final l = log;
    if (l == null) return;
    final d = _dhikrs[sel];
    final next = Garden.plant(l, d.kind);
    // A full row of today's garden gets a stronger tick and a burst of stars.
    final row = Garden.today(next) % _perRow == 0;
    row ? HapticFeedback.mediumImpact() : HapticFeedback.selectionClick();
    setState(() {
      log = next;
      session[d.id] = (session[d.id] ?? 0) + 1;
      if (row) burst++;
    });
    Garden.save(next);
    if (!_marked) {
      _marked = true;
      Garden.markActive();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = log;
    if (l == null) return const LoadingPage(title: 'غِراس الجنة');
    final d = _dhikrs[sel];
    return AppPage(title: 'غِراس الجنة', children: [
      HeroBanner(
        kicker: 'اذكر الله واغرس',
        title: 'غِراس الجنة',
        subtitle: 'أذكارٌ أخبر النبي ﷺ أنها غِراسٌ في الجنة؛ عُدَّها هنا لتبقى حافزًا لك على الإكثار منها',
        icon: Icons.forest_rounded,
        child: Wrap(spacing: 6, runSpacing: 6, children: [
          _HeroPill(icon: Icons.today_rounded, text: 'اليوم: ${arCount(Garden.today(l), treesN)}'),
          _HeroPill(icon: Icons.date_range_rounded, text: 'آخر ٧ أيام: ${arCount(Garden.week(l), treesN)}'),
          _HeroPill(icon: Icons.forest_rounded, text: 'المجموع: ${arCount(Garden.total(l), treesN)}'),
        ]),
      ),
      ChipBar<int>(items: [for (final (i, x) in _dhikrs.indexed) (i, x.label)], value: sel, onChanged: (v) => setState(() => sel = v)),
      _counter(l, d),
      const SectionTitle('حديقتك'),
      _garden(l),
      const SectionTitle('من السنة'),
      for (final h in _hadiths) _HadithCard(h),
      Text(
        'العدّ هنا للتذكير والتحفيز، والأجر عند الله وحده. تُحفظ حديقتك على هذا الجهاز فقط.',
        textAlign: TextAlign.center,
        style: mutedStyle.copyWith(fontSize: 12.5),
      ),
    ]);
  }

  /// The words to say, the big tap circle (its ring fills toward the next row of today's garden),
  /// and how many of this kind were planted today.
  Widget _counter(GardenLog l, _Dhikr d) {
    final n = session[d.id] ?? 0;
    final today = Garden.today(l);
    final ring = today > 0 && today % _perRow == 0 ? 1.0 : (today % _perRow) / _perRow;
    return AppCard(
      child: Column(children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(d.say, maxLines: 1, style: serifStyle.copyWith(fontSize: 28, height: 1.7, color: C.primary)),
        ),
        const SizedBox(height: S.sm),
        Semantics(
          button: true,
          label: '${d.label}: ${toAr(n)}. اضغط مع كل مرة تقوله',
          excludeSemantics: true,
          child: PressScale(
            onTap: _plant,
            scale: 0.96,
            child: SizedBox(
              width: 212,
              height: 212,
              child: Stack(alignment: Alignment.center, clipBehavior: Clip.none, children: [
                SizedBox.expand(
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(end: ring),
                    duration: const Duration(milliseconds: 260),
                    curve: Curves.easeOutCubic,
                    builder: (_, v, _) => CircularProgressIndicator(value: v, strokeWidth: 8, strokeCap: StrokeCap.round, color: C.gold, backgroundColor: C.goldSoft),
                  ),
                ),
                Container(
                  width: 184,
                  height: 184,
                  decoration: BoxDecoration(color: C.primaryFill, shape: BoxShape.circle, boxShadow: C.dark ? null : raisedShadow),
                  alignment: Alignment.center,
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Icon(_iconOf(d.kind), size: 28, color: C.goldOnDark),
                    // Each tap bumps the number.
                    TweenAnimationBuilder<double>(
                      key: ValueKey('${d.id}$n'),
                      tween: Tween(begin: n > 0 ? 1.18 : 1.0, end: 1),
                      duration: const Duration(milliseconds: 260),
                      curve: Curves.easeOutBack,
                      builder: (_, s, child) => Transform.scale(scale: s, child: child),
                      child: Text(toAr(n), maxLines: 1, style: const TextStyle(color: Colors.white, fontSize: 52, fontWeight: FontWeight.w800, height: 1.2)),
                    ),
                    Text('اضغط مع كل ذكر', maxLines: 1, style: TextStyle(color: C.onPrimaryMuted, fontSize: 13)),
                  ]),
                ),
                Celebration(trigger: burst, count: 16, spread: 120),
              ]),
            ),
          ),
        ),
        const SizedBox(height: S.md),
        Row(children: [
          Icon(_iconOf(d.kind), size: 20, color: _colorOf(d.kind)),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              'في حديقتك اليوم: ${arCount(Garden.today(l, d.kind), _nounOf(d.kind))}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: C.text),
            ),
          ),
          TextButton.icon(
            onPressed: n == 0 ? null : () => setState(() => session[d.id] = 0),
            icon: const Icon(Icons.restart_alt_rounded, size: 18),
            label: const Text('تصفير العدّاد', maxLines: 1),
          ),
        ]),
      ]),
    );
  }

  /// Rows of tree icons, palms first: at most [_maxIcons] (shared by kind in proportion), then «+N».
  /// The open spots of the last row show as soil, so the garden visibly grows by rows.
  Widget _garden(GardenLog l) {
    int count(String kind) => switch (scope) {
          'today' => Garden.today(l, kind),
          'week' => Garden.week(l, kind),
          _ => Garden.total(l, kind),
        };
    final palms = count(Garden.palm), plants = count(Garden.four), all = palms + plants;
    var showPalms = palms, showPlants = plants;
    if (all > _maxIcons) {
      showPalms = (palms * _maxIcons / all).round();
      if (palms > 0) showPalms = showPalms.clamp(1, plants > 0 ? _maxIcons - 1 : _maxIcons);
      showPlants = (_maxIcons - showPalms).clamp(0, plants);
    }
    final shown = showPalms + showPlants, rest = all - shown;
    final soil = rest == 0 && shown % _perRow != 0 ? _perRow - shown % _perRow : 0;

    return AppCard(
      padding: const EdgeInsets.all(S.md),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          for (final (kind, n) in [(Garden.palm, palms), (Garden.four, plants)]) ...[
            Icon(_iconOf(kind), size: 18, color: _colorOf(kind)),
            const SizedBox(width: 4),
            Flexible(child: Text(arCount(n, _nounOf(kind)), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, color: C.text))),
            const SizedBox(width: S.md),
          ],
        ]),
        const SizedBox(height: S.sm),
        ChipBar<String>(
          items: const [('today', 'اليوم'), ('week', 'آخر ٧ أيام'), ('all', 'الكل')],
          value: scope,
          onChanged: (v) => setState(() => scope = v),
        ),
        const SizedBox(height: S.md),
        if (all == 0)
          Column(children: [
            Icon(Icons.grass_rounded, size: 40, color: C.muted),
            const SizedBox(height: S.xs),
            Text(
              scope == 'today' ? 'لم تغرس شيئًا اليوم بعد. اختر ذكرًا واضغط مع كل مرة تقوله.' : 'لم تغرس شيئًا بعد. اختر ذكرًا واضغط مع كل مرة تقوله.',
              textAlign: TextAlign.center,
              style: mutedStyle.copyWith(fontSize: 12.5),
            ),
          ])
        else
          LayoutBuilder(builder: (_, box) {
            final cell = (box.maxWidth / _perRow).floorToDouble();
            final size = (cell * 0.76).clamp(14.0, 30.0);
            Widget tree(String kind, int i) => SizedBox(
                  key: ValueKey('$kind$i'),
                  width: cell,
                  height: cell,
                  child: Center(child: Pop(child: Icon(_iconOf(kind), size: size, color: _colorOf(kind)))),
                );
            return Semantics(
              label: 'في حديقتك ${arCount(palms, palmsN)} و${arCount(plants, plantsN)}',
              excludeSemantics: true,
              child: Wrap(children: [
                for (var i = 0; i < showPalms; i++) tree(Garden.palm, i),
                for (var i = 0; i < showPlants; i++) tree(Garden.four, i),
                for (var i = 0; i < soil; i++)
                  SizedBox(
                    key: ValueKey('soil$i'),
                    width: cell,
                    height: cell,
                    child: Center(child: Container(width: 6, height: 6, decoration: BoxDecoration(color: C.border, shape: BoxShape.circle))),
                  ),
              ]),
            );
          }),
        if (rest > 0) ...[
          const SizedBox(height: S.sm),
          Center(
            child: Semantics(
              label: 'و${toAr(rest)} أخرى',
              excludeSemantics: true,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: S.md, vertical: 2),
                decoration: BoxDecoration(color: C.primarySoft, borderRadius: BorderRadius.circular(99)),
                child: Text('+${toAr(rest)}', maxLines: 1, textDirection: TextDirection.ltr, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: C.primary)),
              ),
            ),
          ),
        ],
      ]),
    );
  }
}

class _HadithCard extends StatelessWidget {
  final _Hadith h;
  const _HadithCard(this.h);

  @override
  Widget build(BuildContext context) {
    final palm = h.kind == Garden.palm;
    final soft = palm ? C.primarySoft : C.goldSoft;
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          IconCircle(_iconOf(h.kind), size: 36, color: _colorOf(h.kind), bg: soft),
          const SizedBox(width: S.sm + 2),
          Expanded(child: Text(h.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5, color: C.text))),
        ]),
        const SizedBox(height: S.sm),
        Text('قال رسول الله ﷺ:', maxLines: 1, style: mutedStyle.copyWith(fontSize: 12.5, fontWeight: FontWeight.w700)),
        Text('«${h.text}»', style: serifStyle.copyWith(fontSize: 20, height: 1.9)),
        Text(h.source, style: mutedStyle.copyWith(fontSize: 12.5)),
        const SizedBox(height: S.sm),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: S.md, vertical: S.sm),
          decoration: BoxDecoration(color: soft, borderRadius: BorderRadius.circular(R.md)),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(padding: const EdgeInsets.only(top: 3), child: Icon(Icons.auto_awesome_rounded, size: 18, color: _colorOf(h.kind))),
            const SizedBox(width: 6),
            Expanded(child: Text(h.reflection, style: TextStyle(fontSize: 13.5, height: 1.7, color: C.text))),
          ]),
        ),
      ]),
    );
  }
}

class _HeroPill extends StatelessWidget {
  final IconData icon;
  final String text;
  const _HeroPill({required this.icon, required this.text});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
        decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(99)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 15, color: C.goldOnDark),
          const SizedBox(width: 5),
          Text(text, maxLines: 1, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 12.5)),
        ]),
      );
}
