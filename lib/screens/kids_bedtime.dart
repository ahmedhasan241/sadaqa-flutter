import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../routes.dart';
import '../services/store.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../widgets/kids_ui.dart';
import '../widgets/motion.dart';
import '../widgets/ui.dart';
import 'kids_stories.dart';

/// «قبل النوم مع نور»: a calm bedtime routine of the Prophet's ﷺ sleep sunnahs. The child ticks each
/// step (Store `kidsBedtime` {night: [ids]}, last 14 nights); a night with every step done goes into
/// Store `kidsBedtimeDays` (a list of nights) and earns a star. A «night» runs until 5 a.m.

const _night = Color(0xFF2B2F5E), _moon = Color(0xFFFFE08A), _blue = Color(0xFF5468C4);

/// (id, what the child did, icon, colour, why — with the authentic source)
const _steps = <(String, String, IconData, Color, String)>[
  ('teeth', 'نظّفتُ أسناني', Icons.brush_rounded, Color(0xFF4AA8D8), 'قال النبي ﷺ: «السِّواكُ مَطهرةٌ للفم، مَرضاةٌ للرب» (رواه النسائي).'),
  ('wudu', 'توضّأتُ قبل النوم', Icons.water_drop_rounded, Color(0xFF3A86A8), 'قال النبي ﷺ: «إذا أتيتَ مضجعك فتوضّأ وضوءك للصلاة» (متفق عليه).'),
  ('quls', 'قرأتُ المعوّذات', Icons.menu_book_rounded, Color(0xFF3FA37A), 'الإخلاص والفلق والناس، أنفث في كفّيّ وأمسح بهما جسمي ثلاث مرات، كما كان يفعل النبي ﷺ (رواه البخاري).'),
  ('kursi', 'قرأتُ آية الكرسي', Icons.shield_rounded, Color(0xFF8E6BC4), 'من قرأها عند نومه لا يزال عليه من الله حافظ حتى يصبح (رواه البخاري).'),
  ('tasbih', 'سبّحتُ الله', Icons.blur_circular_rounded, Color(0xFFE0893A), 'سبحان الله ٣٣، والحمد لله ٣٣، والله أكبر ٣٤؛ علّمها النبي ﷺ عليًّا وفاطمة رضي الله عنهما (متفق عليه).'),
  ('dua', 'نمتُ على جنبي الأيمن', Icons.bedtime_rounded, _blue, 'وأقول: «بِاسْمِكَ اللَّهُمَّ أَمُوتُ وَأَحْيَا» (رواه البخاري).'),
];

/// Tonight's key: a night runs until 5 a.m., so ticking at 1 a.m. still counts for the evening before.
String _tonight() => dateKey(DateTime.now().subtract(const Duration(hours: 5)));

/// Nights with every step done (one star each, counted in kidsHabitStars).
Future<int> kidsBedtimeNights() async => (await Store.get<List>('kidsBedtimeDays', [])).length;

/// Evening (7 p.m.–5 a.m.) and tonight's routine not finished yet: the hub shows a small invitation.
Future<bool> kidsBedtimeDue() async {
  final h = DateTime.now().hour;
  if (h >= 5 && h < 19) return false;
  return !(await Store.get<List>('kidsBedtimeDays', [])).contains(_tonight());
}

/// The hub's evening invitation: «حان وقت النوم؟».
class KidsBedtimeNudge extends StatelessWidget {
  final VoidCallback onTap;
  const KidsBedtimeNudge({super.key, required this.onTap});
  @override
  Widget build(BuildContext context) => PressScale(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: S.md, vertical: S.sm),
          decoration: BoxDecoration(
            gradient: const LinearGradient(colors: [Color(0xFF1E2250), Color(0xFF3C4490)]),
            borderRadius: BorderRadius.circular(22),
            boxShadow: raisedShadow,
          ),
          child: Row(children: [
            const Noor(size: 52, mood: NoorMood.sleepy),
            const SizedBox(width: S.sm),
            const Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('حان وقت النوم؟', maxLines: 1, style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 17)),
                Text('هيا نستعد للنوم مع نور 🌙', maxLines: 1, style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w700, fontSize: 13.5)),
              ]),
            ),
            const Pulse(child: Icon(Icons.nightlight_round, color: _moon, size: 30)),
            const SizedBox(width: 4),
            const Icon(Icons.chevron_right_rounded, color: Colors.white70),
          ]),
        ),
      );
}

class KidsBedtimeScreen extends StatefulWidget {
  const KidsBedtimeScreen({super.key});
  @override
  State<KidsBedtimeScreen> createState() => _KidsBedtimeScreenState();
}

class _KidsBedtimeScreenState extends State<KidsBedtimeScreen> {
  Map<String, dynamic> log = {};
  List<String> nights = [];
  String name = '';
  int burst = 0;

  @override
  void initState() {
    super.initState();
    Future.wait([Store.get<Map>('kidsBedtime', {}), Store.get<List>('kidsBedtimeDays', []), Store.get<String>('kidName', '')]).then((v) {
      if (!mounted) return;
      setState(() {
        log = Map<String, dynamic>.from(v[0] as Map);
        nights = [for (final x in v[1] as List) '$x'];
        name = (v[2] as String).trim();
      });
    });
  }

  Set<String> get done => {for (final x in (log[_tonight()] as List?) ?? const []) '$x'};

  Future<void> _toggle(String id) async {
    final key = _tonight(), set = done, was = set.length;
    set.contains(id) ? set.remove(id) : set.add(id);
    HapticFeedback.selectionClick();
    setState(() {
      log[key] = set.toList();
      if (set.length > was) burst++;
    });
    final keys = log.keys.toList()..sort();
    for (final k in keys.take((keys.length - 14).clamp(0, keys.length))) {
      log.remove(k);
    }
    await Store.set('kidsBedtime', log);
    if (set.length == _steps.length && !nights.contains(key)) {
      HapticFeedback.mediumImpact();
      setState(() => nights = [...nights, key]);
      await Store.set('kidsBedtimeDays', nights);
      if (!mounted) return;
      await celebrate(context, title: 'نومًا هنيئًا! 🌙', message: 'فعلتَ سنن النوم كلها، وأخذتَ نجمة الليلة. تصبح على خير${name.isEmpty ? '' : ' يا $name'}.', stars: 1, button: 'تصبح على خير');
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = done, all = d.length == _steps.length;
    final now = DateTime.now().subtract(const Duration(hours: 5));
    final week = [for (var i = 6; i >= 0; i--) DateTime(now.year, now.month, now.day - i)];
    const dayNames = ['ن', 'ث', 'ر', 'خ', 'ج', 'س', 'ح'];
    return AppPage(title: 'قبل النوم مع نور', children: [
      _NightSky(name: name, done: d.length, total: _steps.length, all: all),
      for (final (i, (id, title, icon, color, why)) in _steps.indexed)
        FadeIn(index: i, child: _StepCard(n: i + 1, title: title, icon: icon, color: color, why: why, on: d.contains(id), onTap: () => _toggle(id))),
      // The last seven nights: a lit moon for every night with all the steps.
      AppCard(
        padding: const EdgeInsets.all(S.md),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(child: Text('لياليّ هذا الأسبوع', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16, color: C.text))),
            Text('${toAr(nights.length)} 🌙', style: TextStyle(fontWeight: FontWeight.w900, color: C.muted)),
          ]),
          const SizedBox(height: S.sm),
          Row(children: [
            for (final n in week)
              Expanded(
                child: Column(children: [
                  Icon(Icons.nightlight_round, size: 26, color: nights.contains(dateKey(n)) ? const Color(0xFFF2B01E) : C.border),
                  const SizedBox(height: 2),
                  Text(dayNames[n.weekday - 1], style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5, color: dateKey(n) == _tonight() ? C.primary : C.muted)),
                ]),
              ),
          ]),
        ]),
      ),
      KidButton('حكاية قبل النوم', icon: Icons.auto_stories_rounded, color: const Color(0xFF8E6BC4), onTap: () => go(context, const KidsStoriesScreen())),
      Container(
        padding: const EdgeInsets.all(S.md),
        decoration: BoxDecoration(color: C.goldSoft, borderRadius: BorderRadius.circular(R.lg)),
        child: Text('للوالدين: اقرؤوا المعوّذات وآية الكرسي مع أطفالكم بصوت هادئ، فهي لحظة دافئة تربطهم بالقرآن، وكل ليلة تكتمل فيها الخطوات تمنح طفلكم نجمة.', style: TextStyle(fontSize: 13.5, height: 1.8, color: C.text)),
      ),
    ]);
  }
}

/// A calm night sky: twinkling stars, the moon, Noor getting sleepy, and one star per finished step.
class _NightSky extends StatelessWidget {
  final String name;
  final int done, total;
  final bool all;
  const _NightSky({required this.name, required this.done, required this.total, required this.all});

  /// (x, y, size, delay) — kept in the top part of the sky, above Noor and the text.
  static const _twinkles = [(0.08, 0.10, 10.0, 0), (0.30, 0.06, 7.0, 700), (0.52, 0.20, 9.0, 1300), (0.18, 0.34, 6.0, 400), (0.66, 0.36, 8.0, 1000), (0.42, 0.04, 5.0, 1700)];

  @override
  Widget build(BuildContext context) {
    // A no-break space keeps «ﷺ» with «النبي» (and the emoji with its word) when the line wraps.
    final hello = all ? 'أحسنت! نم الآن مطمئنًا في حفظ الله 💤' : (name.isEmpty ? 'هيا نستعد للنوم كما كان يفعل النبي ﷺ' : 'هيا يا $name نستعد للنوم كما كان يفعل النبي ﷺ');
    return Container(
      height: 210,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF1E2250), Color(0xFF3C4490)]),
        borderRadius: BorderRadius.circular(28),
        boxShadow: raisedShadow,
      ),
      child: LayoutBuilder(
        builder: (context, box) => Stack(children: [
          for (final (x, y, s, delay) in _twinkles)
            Positioned(
              left: box.maxWidth * x,
              top: box.maxHeight * y,
              child: Loop(
                period: const Duration(milliseconds: 2400),
                delay: Duration(milliseconds: delay),
                reverse: true,
                builder: (_, v, c) => Opacity(opacity: 0.35 + 0.65 * v, child: c),
                child: Icon(Icons.star_rounded, size: s * 2, color: Colors.white),
              ),
            ),
          // The moon in the top right corner, clear of the stars.
          const Positioned(top: 16, right: 18, child: Float(distance: 4, ms: 4200, child: Icon(Icons.nightlight_round, size: 54, color: _moon))),
          PositionedDirectional(
            start: S.md,
            end: S.md,
            bottom: S.md,
            child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Noor(size: 74, mood: all ? NoorMood.sleepy : NoorMood.happy),
              const SizedBox(width: S.sm),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text(hello, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 16.5, height: 1.6)),
                  const SizedBox(height: 6),
                  Row(children: [
                    for (var i = 0; i < total; i++)
                      Padding(
                        padding: const EdgeInsetsDirectional.only(end: 2),
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 350),
                          transitionBuilder: (c, a) => ScaleTransition(scale: CurvedAnimation(parent: a, curve: Curves.elasticOut), child: c),
                          child: Icon(i < done ? Icons.star_rounded : Icons.star_outline_rounded, key: ValueKey(i < done), size: 24, color: i < done ? _moon : Colors.white38),
                        ),
                      ),
                  ]),
                ]),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _StepCard extends StatelessWidget {
  final int n;
  final String title, why;
  final IconData icon;
  final Color color;
  final bool on;
  final VoidCallback onTap;
  const _StepCard({required this.n, required this.title, required this.icon, required this.color, required this.why, required this.on, required this.onTap});

  @override
  Widget build(BuildContext context) => PressScale(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          padding: const EdgeInsets.all(S.md),
          decoration: BoxDecoration(
            color: on ? Color.alphaBlend(color.withValues(alpha: C.dark ? 0.22 : 0.12), C.card) : C.card,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: on ? color : C.border, width: 2),
            boxShadow: cardShadow,
          ),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Stack(clipBehavior: Clip.none, children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                width: 50,
                height: 50,
                decoration: BoxDecoration(color: on ? color : color.withValues(alpha: 0.15), shape: BoxShape.circle),
                child: Icon(icon, color: on ? Colors.white : color, size: 26),
              ),
              Celebration(trigger: on ? 1 : 0, count: 10, spread: 56),
            ]),
            const SizedBox(width: S.md),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${toAr(n)}. $title', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18, color: C.text)),
                const SizedBox(height: 2),
                Text(why, style: TextStyle(fontSize: 13.5, height: 1.7, color: C.muted)),
              ]),
            ),
            const SizedBox(width: S.sm),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 300),
              transitionBuilder: (c, a) => ScaleTransition(scale: CurvedAnimation(parent: a, curve: Curves.elasticOut), child: c),
              child: on
                  ? const Icon(Icons.star_rounded, key: ValueKey('on'), color: Color(0xFFF2B01E), size: 34)
                  : Icon(Icons.radio_button_unchecked_rounded, key: const ValueKey('off'), color: C.border, size: 30),
            ),
          ]),
        ),
      );
}

/// The night-blue colours of this section, for the hub tile.
const kidsBedtimeColors = [_blue, _night];
