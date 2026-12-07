import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/scheduler.dart' show Ticker;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../data/repo.dart';
import '../routes.dart';
import '../services/store.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../widgets/kids_ui.dart';
import '../widgets/motion.dart';
import '../widgets/ui.dart';
import 'family_quiz.dart';
import 'kids_letters.dart' show LetterGame, WordGame;
import 'kids_play.dart' show CountGame, TrueFalseGame;
import 'kids_prayers.dart' show kidsHabitStars;
import 'kids_shadow.dart' show ShadowGame;
import 'prophets.dart' show surahName;

/// Little games for the children's corner. Each game keeps its best result (1–3 stars) in
/// Store `kidsGameStars` ({gameId: stars}); those stars count towards the child's level.

Future<Map<String, int>> kidsGameStars() async {
  final m = await Store.get<Map>('kidsGameStars', {});
  return {for (final e in m.entries) '${e.key}': (e.value as num?)?.toInt() ?? 0};
}

Future<int> _saveStars(String id, int stars) async {
  final m = await kidsGameStars();
  final best = math.max(m[id] ?? 0, stars);
  m[id] = best;
  await Store.set('kidsGameStars', m);
  return best;
}

/// Keeps a game's best result (games in other files use this).
Future<int> saveGameStars(String id, int stars) => _saveStars(id, stars);

/// Total stars a child has collected: one per du'a/manner/surah/story learnt, one per «sunny day»
/// (all daily tasks done), one per day of «سبّح مع نور» finished, plus the best stars of every game.
Future<int> kidsTotalStars() async {
  final learnt = await Store.get<List>('kidsStars', []);
  final sunny = await Store.get<List>('kidsSunny', []);
  final tasbih = await Store.get<List>('kidsTasbih', []);
  final games = await kidsGameStars();
  return learnt.length + sunny.length + tasbih.length + await kidsHabitStars() + games.values.fold<int>(0, (a, b) => a + b);
}

class _Game {
  final String id, title, sub;
  final IconData icon;
  final List<Color> colors;
  final Widget Function() page;
  const _Game(this.id, this.title, this.sub, this.icon, this.colors, this.page);
}

final _games = <_Game>[
  _Game('memory_easy', 'لعبة الذاكرة', 'ابحث عن الرسمات المتشابهة', Icons.style_rounded, const [Color(0xFFF2A14A), Color(0xFFD9692E)], () => const MemoryGame()),
  _Game('catch', 'اجمع الحسنات', 'التقط الأعمال الطيبة بسرعة', Icons.touch_app_rounded, const [Color(0xFF4F9D9A), Color(0xFF2E6E6B)], () => const CatchGame()),
  _Game('letters', 'أين الحرف؟', 'اختر الرسمة التي تبدأ بالحرف', Icons.school_rounded, const [Color(0xFF7BAE3F), Color(0xFF4F7F22)], () => const LetterGame()),
  _Game('words', 'كوّن الكلمة', 'رتّب حروف اسم الرسمة', Icons.spellcheck_rounded, const [Color(0xFF4AA8D8), Color(0xFF2A78A8)], () => const WordGame()),
  _Game('truefalse', 'صح ولا غلط؟', 'اسحب البطاقة يمينًا أو يسارًا', Icons.swipe_rounded, const [Color(0xFFE06C9F), Color(0xFFB0437A)], () => const TrueFalseGame()),
  _Game('count', 'عدّ معي', 'كم نجمة؟ كم سمكة؟ عدّها!', Icons.looks_one_rounded, const [Color(0xFFF2B01E), Color(0xFFC98A0A)], () => const CountGame()),
  _Game('shadow', 'ظلّ الرسمة', 'ظلّ مَن هذا؟ اختر صاحبه', Icons.contrast_rounded, const [Color(0xFF8E6BC4), Color(0xFF5E4290)], () => const ShadowGame()),
  _Game('ayah', 'أكمل الآية', 'ما الآية التالية في السورة؟', Icons.menu_book_rounded, const [Color(0xFF3FA37A), Color(0xFF237A57)], () => const NextAyahGame()),
  _Game('order_wudu', 'رتّب خطوات الوضوء', 'اضغط الخطوات بالترتيب', Icons.water_drop_rounded, const [Color(0xFF3A86A8), Color(0xFF1F5F7D)], () => const OrderGame(set: 'wudu')),
  _Game('order_salah', 'رتّب خطوات الصلاة', 'من التكبير حتى التسليم', Icons.mosque_rounded, const [Color(0xFF8E6BC4), Color(0xFF5E4290)], () => const OrderGame(set: 'salah')),
  _Game('order_iman', 'أركان الإيمان بالترتيب', 'كما علّمها جبريل عليه السلام', Icons.favorite_rounded, const [Color(0xFFD45D79), Color(0xFF9E3552)], () => const OrderGame(set: 'iman')),
  _Game('order_umrah', 'رتّب خطوات العمرة', 'من الإحرام حتى الحلق', Icons.sync_rounded, const [Color(0xFF2E9C9A), Color(0xFF1D6E6C)], () => const OrderGame(set: 'umrah')),
  _Game('order_hajj', 'رحلة الحج بالترتيب', 'من يوم التروية إلى الوداع', Icons.navigation_rounded, const [Color(0xFFC9A227), Color(0xFF97761A)], () => const OrderGame(set: 'hajj')),
  _Game('dua_match', 'اختر الدعاء المناسب', 'ماذا نقول عند النوم والأكل؟', Icons.back_hand_rounded, const [Color(0xFFE0893A), Color(0xFFB85A22)], () => const DuaMatchGame()),
  _Game('family', 'تحدي العائلة', 'العب مع أهلك بالدور', Icons.groups_rounded, const [Color(0xFF5468C4), Color(0xFF33429A)], () => const FamilyQuizScreen(kids: true)),
];

int get kidsGamesCount => _games.length;

/// The list of games, each with its best stars.
class KidsGamesScreen extends StatefulWidget {
  const KidsGamesScreen({super.key});
  @override
  State<KidsGamesScreen> createState() => _KidsGamesScreenState();
}

class _KidsGamesScreenState extends State<KidsGamesScreen> {
  Map<String, int> best = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final b = await kidsGameStars();
    if (mounted) setState(() => best = b);
  }

  int _bestOf(_Game g) => g.id == 'memory_easy' ? [best['memory_easy'] ?? 0, best['memory_mid'] ?? 0, best['memory_hard'] ?? 0].reduce(math.max) : best[g.id] ?? 0;

  @override
  Widget build(BuildContext context) => AppPage(title: 'ألعاب ممتعة', children: [
        const KidsHello('هيا نلعب ونتعلّم! كل لعبة تكسبك حتى ٣ نجوم ⭐'),
        for (final g in _games)
          KidsTile(
            title: g.title,
            sub: g.sub,
            icon: g.icon,
            colors: g.colors,
            stars: g.id == 'family' ? null : _bestOf(g),
            onTap: () async {
              await go(context, g.page());
              _load();
            },
          ),
      ]);
}

// ───────────────────────── Catch the good deeds ─────────────────────────

const _goodDeeds = <(IconData, String, Color)>[
  (Icons.mosque_rounded, 'الصلاة', Color(0xFF3FA37A)),
  (Icons.menu_book_rounded, 'قراءة القرآن', Color(0xFF3A86A8)),
  (Icons.volunteer_activism_rounded, 'الصدقة', Color(0xFF8E6BC4)),
  (Icons.sentiment_very_satisfied_rounded, 'الابتسامة', Color(0xFFE0A93A)),
  (Icons.family_restroom_rounded, 'برّ الوالدين', Color(0xFFD45D79)),
  (Icons.verified_rounded, 'الصدق', Color(0xFF4F9D9A)),
  (Icons.handshake_rounded, 'مساعدة الناس', Color(0xFFE0893A)),
  (Icons.favorite_rounded, 'ذكر الله', Color(0xFFE06C9F)),
  (Icons.waving_hand_rounded, 'إلقاء السلام', Color(0xFF5468C4)),
  (Icons.cleaning_services_rounded, 'النظافة', Color(0xFF4AA8D8)),
];

const _badDeeds = <(IconData, String, String)>[
  (Icons.do_not_disturb_on_rounded, 'الكذب', 'المسلم صادق، لا يكذب أبدًا'),
  (Icons.mood_bad_rounded, 'الغضب', 'قال النبي ﷺ: «لا تغضب»'),
  (Icons.front_hand_rounded, 'الضرب', 'نحن لا نؤذي أحدًا'),
  (Icons.delete_rounded, 'رمي القمامة', 'نضع القمامة في مكانها'),
  (Icons.record_voice_over_rounded, 'الغيبة', 'لا نتكلم عن أحد بما يكره'),
  (Icons.sentiment_dissatisfied_rounded, 'السخرية', 'لا نسخر من أحد، كلنا إخوة'),
];

const _bad = Color(0xFFD9534F);

class _Drop {
  final int kind; // ≥0: index into _goodDeeds; <0: -1 - index into _badDeeds
  final double x, speed; // x as a fraction of the width; speed in heights per second
  double y = -0.12;
  double? hitAt; // game time when tapped
  _Drop(this.kind, this.x, this.speed);
  bool get good => kind >= 0;
}

class _Float {
  final double x, y, at;
  final String text;
  final Color color;
  _Float(this.x, this.y, this.at, this.text, this.color);
}

/// «اجمع الحسنات»: good deeds and bad deeds fall from the sky for 40 seconds; tap the good ones
/// (+1) and leave the bad ones (−1, with a gentle reminder why).
class CatchGame extends StatefulWidget {
  const CatchGame({super.key});
  @override
  State<CatchGame> createState() => _CatchGameState();
}

class _CatchGameState extends State<CatchGame> with SingleTickerProviderStateMixin {
  static const length = 40.0;
  late final Ticker ticker = createTicker(_tick);
  final rnd = math.Random();
  final drops = <_Drop>[];
  final floats = <_Float>[];
  double now = 0, nextSpawn = 0, noteAt = 0;
  Duration last = Duration.zero;
  int score = 0, caught = 0, oops = 0;
  bool playing = false, played = false;
  String? note;

  @override
  void dispose() {
    ticker.dispose();
    super.dispose();
  }

  void _start() {
    drops.clear();
    floats.clear();
    now = 0;
    nextSpawn = 0.3;
    last = Duration.zero;
    score = caught = oops = 0;
    note = null;
    setState(() => playing = true);
    ticker
      ..stop()
      ..start();
  }

  void _tick(Duration elapsed) {
    // Clamp the step so a pause (app in the background) doesn't teleport everything.
    final dt = math.min((elapsed - last).inMicroseconds / 1e6, 0.05);
    last = elapsed;
    now += dt;
    final p = (now / length).clamp(0.0, 1.0); // it gets a little faster as time goes on
    if (now >= nextSpawn) {
      final good = rnd.nextDouble() < 0.68;
      final kind = good ? rnd.nextInt(_goodDeeds.length) : -1 - rnd.nextInt(_badDeeds.length);
      var x = 0.13 + rnd.nextDouble() * 0.74;
      if (drops.isNotEmpty && (drops.last.x - x).abs() < 0.2) x = x > 0.5 ? x - 0.3 : x + 0.3;
      drops.add(_Drop(kind, x, 0.16 + p * 0.15 + rnd.nextDouble() * 0.06));
      nextSpawn = now + 1.0 - p * 0.42;
    }
    for (final d in drops) {
      if (d.hitAt == null) d.y += d.speed * dt;
    }
    drops.removeWhere((d) => d.y > 1.15 || (d.hitAt != null && now - d.hitAt! > 0.4));
    floats.removeWhere((f) => now - f.at > 0.8);
    if (note != null && now - noteAt > 2.2) note = null;
    if (now >= length) {
      _end();
      return;
    }
    setState(() {});
  }

  void _hit(_Drop d) {
    if (!playing || d.hitAt != null) return;
    d.hitAt = now;
    if (d.good) {
      HapticFeedback.lightImpact();
      score++;
      caught++;
      floats.add(_Float(d.x, d.y, now, '+١', _goodDeeds[d.kind].$3));
    } else {
      HapticFeedback.heavyImpact();
      score = math.max(0, score - 1);
      oops++;
      final b = _badDeeds[-1 - d.kind];
      floats.add(_Float(d.x, d.y, now, '−١', _bad));
      note = '${b.$2}؟ لا! ${b.$3}';
      noteAt = now;
    }
  }

  Future<void> _end() async {
    ticker.stop();
    setState(() {
      playing = false;
      played = true;
      drops.clear();
      floats.clear();
      note = null;
    });
    final stars = score >= 18 ? 3 : (score >= 11 ? 2 : (score >= 4 ? 1 : 0));
    if (stars > 0) await _saveStars('catch', stars);
    if (!mounted) return;
    await celebrate(
      context,
      title: stars == 3 ? 'رائع جدًا يا بطل!' : (stars > 0 ? 'أحسنت!' : 'محاولة جميلة!'),
      message: 'التقطتَ ${arCount(caught, const Noun('حسنة واحدة', 'حسنتين', 'حسنات', 'حسنة'))}'
          '${oops == 0 ? ' ولم تلمس أي عمل سيئ، ما شاء الله!' : ' ولمستَ ${arCount(oops, const Noun('عملًا سيئًا واحدًا', 'عملين سيئين', 'أعمال سيئة', 'عملًا سيئًا'))} بالخطأ.'}',
      stars: stars,
      button: 'رائع!',
    );
  }

  @override
  Widget build(BuildContext context) {
    final remain = (length - now).clamp(0.0, length).ceil();
    return AppPage(title: 'اجمع الحسنات', children: [
      if (!playing) ...[
        KidsHello(played
            ? 'جمعتَ ${arCount(score, const Noun('نقطة واحدة', 'نقطتين', 'نقاط', 'نقطة'))}! هل تستطيع أن تجمع أكثر؟'
            : 'التقط الأعمال الطيبة قبل أن تسقط، وابتعد عن الأعمال السيئة! معك ٤٠ ثانية ⏱️'),
        KidButton(played ? 'العب مرة أخرى' : 'ابدأ اللعب', icon: played ? Icons.replay_rounded : Icons.play_arrow_rounded, color: const Color(0xFF3FA37A), onTap: _start),
        AppCard(
          padding: const EdgeInsets.all(S.md),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Text('التقطها ✓', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16, color: Color(0xFF3FA37A))),
            const SizedBox(height: S.sm),
            Wrap(spacing: 6, runSpacing: 6, children: [for (final g in _goodDeeds) _chip(g.$1, g.$2, g.$3)]),
            const SizedBox(height: S.md),
            const Text('ابتعد عنها ✗', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16, color: _bad)),
            const SizedBox(height: S.sm),
            Wrap(spacing: 6, runSpacing: 6, children: [for (final b in _badDeeds) _chip(b.$1, b.$2, _bad)]),
          ]),
        ),
      ] else ...[
        Row(children: [
          _Pill(icon: Icons.timer_rounded, text: '${toAr(remain)} ث', color: remain <= 10 ? _bad : const Color(0xFF3A86A8)),
          const Spacer(),
          _Pill(icon: Icons.star_rounded, text: toAr(score), color: const Color(0xFFE0A93A)),
        ]),
        LayoutBuilder(builder: (context, box) {
          final w = box.maxWidth;
          final h = math.min(MediaQuery.sizeOf(context).height * 0.68, 620.0);
          final size = math.min(86.0, w / 4.2);
          return ClipRRect(
            borderRadius: BorderRadius.circular(R.xl),
            child: Container(
              width: w,
              height: h,
              decoration: const BoxDecoration(
                gradient: LinearGradient(colors: [Color(0xFFBFE6F7), Color(0xFFEAF7FC)], begin: Alignment.topCenter, end: Alignment.bottomCenter),
              ),
              child: Stack(clipBehavior: Clip.none, children: [
                Positioned.fill(child: CustomPaint(painter: StarPattern(Colors.white.withValues(alpha: 0.6), step: 44, radius: 10))),
                Positioned(left: 0, right: 0, bottom: 0, height: 22, child: Container(color: const Color(0xFF9ED39A))),
                for (final d in drops) _drop(d, w, h, size),
                for (final f in floats) _float(f, w, h),
                if (note != null) Positioned(top: 10, left: 10, right: 10, child: Pop(key: ValueKey(noteAt), child: _noteBox(note!))),
              ]),
            ),
          );
        }),
      ],
    ]);
  }

  Widget _chip(IconData icon, String text, Color color) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(color: color.withValues(alpha: C.dark ? 0.25 : 0.12), borderRadius: BorderRadius.circular(99)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 4),
          Text(text, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: kidInk(color))),
        ]),
      );

  Widget _drop(_Drop d, double w, double h, double size) {
    final hit = d.hitAt != null;
    final k = hit ? ((now - d.hitAt!) / 0.4).clamp(0.0, 1.0) : 0.0;
    final good = d.good;
    final (icon, label, color) = good ? _goodDeeds[d.kind] : (_badDeeds[-1 - d.kind].$1, _badDeeds[-1 - d.kind].$2, _bad);
    // Good deeds grow and fade when caught; bad ones shake and shrink.
    final angle = hit ? (good ? 0.0 : math.sin(k * math.pi * 6) * 0.45) : math.sin(now * 3 + d.x * 10) * 0.12;
    return Positioned(
      left: d.x * w - size / 2,
      top: d.y * h - size / 2,
      width: size,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => _hit(d),
        child: Opacity(
          opacity: 1 - k,
          child: Transform.scale(
            scale: hit ? (good ? 1 + k * 0.6 : 1 - k * 0.4) : 1,
            child: Transform.rotate(
              angle: angle,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Container(
                  width: size * 0.72,
                  height: size * 0.72,
                  decoration: BoxDecoration(
                    color: good ? color : const Color(0xFFFBE9E9),
                    shape: BoxShape.circle,
                    border: Border.all(color: good ? Colors.white : _bad, width: 3),
                    boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 6, offset: Offset(0, 3))],
                  ),
                  child: Icon(icon, color: good ? Colors.white : _bad, size: size * 0.38),
                ),
                const SizedBox(height: 2),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                  decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.94), borderRadius: BorderRadius.circular(99)),
                  child: FittedBox(fit: BoxFit.scaleDown, child: Text(label, maxLines: 1, style: TextStyle(fontWeight: FontWeight.w900, fontSize: 12, color: good ? color : _bad))),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }

  Widget _float(_Float f, double w, double h) {
    final k = ((now - f.at) / 0.8).clamp(0.0, 1.0);
    return Positioned(
      left: f.x * w - 30,
      top: f.y * h - 46 - k * 44,
      width: 60,
      child: IgnorePointer(
        child: Opacity(
          opacity: 1 - k,
          child: Text(f.text, textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w900, fontSize: 26, color: f.color, shadows: const [Shadow(color: Colors.white, blurRadius: 4)])),
        ),
      ),
    );
  }

  Widget _noteBox(String text) => Container(
        padding: const EdgeInsets.symmetric(horizontal: S.md, vertical: S.sm),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: _bad, width: 2), boxShadow: cardShadow),
        child: Row(children: [
          const Icon(Icons.info_rounded, color: _bad),
          const SizedBox(width: S.sm),
          Expanded(child: Text(text, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14, height: 1.5, color: Color(0xFF3B2A1A)))),
        ]),
      );
}

// ───────────────────────── Memory match ─────────────────────────

const _memoryItems = <(IconData, String, Color, String)>[
  (Icons.mosque_rounded, 'مسجد', Color(0xFF3FA37A), 'المسجد بيت الله، نحافظ على نظافته وهدوئه.'),
  (Icons.menu_book_rounded, 'مصحف', Color(0xFF3A86A8), 'القرآن كلام الله، نقرأ منه كل يوم ولو آية.'),
  (Icons.nightlight_round, 'هلال', Color(0xFFE0893A), 'برؤية الهلال نعرف بداية الشهر وقدوم رمضان.'),
  (Icons.star_rounded, 'نجمة', Color(0xFFE5A50A), 'النجوم زينة السماء، خلقها الله لنتفكّر فيها.'),
  (Icons.water_drop_rounded, 'ماء', Color(0xFF4AA8D8), 'نتوضأ بالماء قبل الصلاة لنكون أنقياء.'),
  (Icons.wb_sunny_rounded, 'شمس', Color(0xFFF29B38), 'الشمس آية من آيات الله، تشرق كل صباح بأمره.'),
  (Icons.park_rounded, 'شجرة', Color(0xFF4F9D9A), 'من زرع شجرة فأكل منها طير أو إنسان كانت له صدقة.'),
  (Icons.favorite_rounded, 'قلب', Color(0xFFD45D79), 'نحب الله ورسوله ﷺ، ونحب الخير لكل الناس.'),
  (Icons.volunteer_activism_rounded, 'صدقة', Color(0xFF8E6BC4), 'الصدقة تُفرح المحتاج ويحبها الله.'),
  (Icons.local_florist_rounded, 'زهرة', Color(0xFFE06C9F), 'الله خلق الزهور بألوانها الجميلة.'),
  (Icons.cloud_rounded, 'مطر', Color(0xFF6F8FD8), 'المطر رحمة، وندعو عنده: اللهم صيّبًا نافعًا.'),
  (Icons.home_rounded, 'بيت', Color(0xFF9E4826), 'نقول عند دخول البيت: بسم الله، ونسلّم على أهله.'),
];

class _Card {
  final int item;
  bool up = false, done = false;
  _Card(this.item);
}

class MemoryGame extends StatefulWidget {
  const MemoryGame({super.key});
  @override
  State<MemoryGame> createState() => _MemoryGameState();
}

class _MemoryGameState extends State<MemoryGame> {
  static const levels = [('memory_easy', 'سهل', 6, 3), ('memory_mid', 'متوسط', 8, 4), ('memory_hard', 'صعب', 10, 4)];
  int level = 0;
  List<_Card> cards = [];
  int? first;
  bool busy = false;
  int moves = 0, matched = 0;
  String? tip;

  @override
  void initState() {
    super.initState();
    _deal();
  }

  void _deal() {
    final pairs = levels[level].$3;
    final picks = List.generate(_memoryItems.length, (i) => i)..shuffle();
    cards = [for (final i in picks.take(pairs)) ...[_Card(i), _Card(i)]]..shuffle();
    first = null;
    busy = false;
    moves = 0;
    matched = 0;
    tip = null;
  }

  void _tap(int i) {
    final c = cards[i];
    if (busy || c.up || c.done) return;
    HapticFeedback.selectionClick();
    setState(() => c.up = true);
    final a = first;
    if (a == null) {
      first = i;
      return;
    }
    first = null;
    moves++;
    if (cards[a].item == c.item) {
      HapticFeedback.mediumImpact();
      setState(() {
        cards[a].done = c.done = true;
        matched++;
        tip = _memoryItems[c.item].$4;
      });
      if (matched == levels[level].$3) _finish();
    } else {
      busy = true;
      Timer(const Duration(milliseconds: 850), () {
        if (!mounted) return;
        setState(() {
          cards[a].up = false;
          c.up = false;
          busy = false;
        });
      });
    }
  }

  Future<void> _finish() async {
    final pairs = levels[level].$3;
    final stars = moves <= pairs * 1.5 ? 3 : (moves <= pairs * 2.2 ? 2 : 1);
    await _saveStars(levels[level].$1, stars);
    await Future.delayed(const Duration(milliseconds: 500));
    if (!mounted) return;
    await celebrate(context, title: 'أحسنت يا بطل!', message: 'وجدتَ كل الأزواج في ${arCount(moves, const Noun('محاولة', 'محاولتين', 'محاولات', 'محاولة'))}.', stars: stars, button: 'العب مرة أخرى');
    if (mounted) setState(_deal);
  }

  @override
  Widget build(BuildContext context) {
    final cols = levels[level].$4;
    return AppPage(title: 'لعبة الذاكرة', children: [
      ChipBar<int>(
        items: [for (final (i, l) in levels.indexed) (i, l.$2)],
        value: level,
        onChanged: (v) => setState(() {
          level = v;
          _deal();
        }),
      ),
      Row(children: [
        _Pill(icon: Icons.touch_app_rounded, text: 'المحاولات: ${toAr(moves)}', color: const Color(0xFF3A86A8)),
        const Spacer(),
        _Pill(icon: Icons.check_circle_rounded, text: '${toAr(matched)} من ${toAr(levels[level].$3)}', color: const Color(0xFF3FA37A)),
      ]),
      LayoutBuilder(builder: (context, box) {
        const gap = 10.0;
        final w = (box.maxWidth - gap * (cols - 1)) / cols;
        return Wrap(spacing: gap, runSpacing: gap, children: [
          for (final (i, c) in cards.indexed) SizedBox(width: w, height: w * 1.18, child: _MemoryCard(card: c, onTap: () => _tap(i))),
        ]);
      }),
      AnimatedSwitcher(
        duration: const Duration(milliseconds: 300),
        child: tip == null
            ? const SizedBox(key: ValueKey('none'))
            : Row(key: ValueKey(tip), crossAxisAlignment: CrossAxisAlignment.end, children: [
                const Noor(size: 54, mood: NoorMood.happy),
                const SizedBox(width: S.sm),
                Expanded(child: SpeechBubble(tip!, color: const Color(0xFFFFF4DC))),
              ]),
      ),
    ]);
  }
}

class _MemoryCard extends StatelessWidget {
  final _Card card;
  final VoidCallback onTap;
  const _MemoryCard({required this.card, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final (icon, word, color, _) = _memoryItems[card.item];
    return GestureDetector(
      onTap: onTap,
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: card.up || card.done ? 1 : 0),
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOut,
        builder: (_, v, _) {
          final front = v > 0.5;
          return Transform(
            alignment: Alignment.center,
            transform: Matrix4.identity()
              ..setEntry(3, 2, 0.0015)
              ..rotateY(v * math.pi),
            child: front
                ? Transform(
                    alignment: Alignment.center,
                    transform: Matrix4.rotationY(math.pi),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 250),
                      decoration: BoxDecoration(
                        color: card.done ? Color.alphaBlend(color.withValues(alpha: 0.16), C.card) : C.card,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: card.done ? color : C.border, width: card.done ? 2.5 : 1.5),
                        boxShadow: cardShadow,
                      ),
                      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                        Flexible(child: FittedBox(child: Padding(padding: const EdgeInsets.all(4), child: Icon(icon, color: color, size: 40)))),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 2),
                          child: FittedBox(fit: BoxFit.scaleDown, child: Text(word, style: TextStyle(fontWeight: FontWeight.w900, fontSize: 14, color: kidInk(color)))),
                        ),
                      ]),
                    ),
                  )
                : Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(colors: kidGrad(const [Color(0xFFF7B35E), Color(0xFFE0773A)]), begin: Alignment.topLeft, end: Alignment.bottomRight),
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: const [BoxShadow(color: Color(0xFFB85A22), offset: Offset(0, 3))],
                    ),
                    child: Stack(children: [
                      Positioned.fill(child: ClipRRect(borderRadius: BorderRadius.circular(16), child: CustomPaint(painter: StarPattern(Colors.white.withValues(alpha: 0.12), step: 30, radius: 8)))),
                      const Center(child: Icon(Icons.nightlight_round, color: Colors.white, size: 30)),
                    ]),
                  ),
          );
        },
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  final IconData icon;
  final String text;
  final Color color;
  const _Pill({required this.icon, required this.text, required this.color});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: S.md, vertical: 6),
        decoration: BoxDecoration(color: color.withValues(alpha: C.dark ? 0.25 : 0.12), borderRadius: BorderRadius.circular(99)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 6),
          Text(text, style: TextStyle(fontWeight: FontWeight.w800, color: kidInk(color), fontSize: 13.5)),
        ]),
      );
}

// ───────────────────────── Put the steps in order ─────────────────────────

const _orderSets = <String, (String, String, List<(IconData, String)>, String)>{
  'wudu': (
    'رتّب خطوات الوضوء',
    'كيف توضأ النبي ﷺ؟ اضغط على الخطوة الأولى، ثم التي بعدها…',
    [
      (Icons.record_voice_over_rounded, 'أنوي الوضوء وأقول: بسم الله'),
      (Icons.clean_hands_rounded, 'أغسل كفّيّ ثلاث مرات'),
      (Icons.water_drop_rounded, 'أتمضمض وأستنشق ثلاثًا'),
      (Icons.face_rounded, 'أغسل وجهي ثلاث مرات'),
      (Icons.back_hand_rounded, 'أغسل يديّ إلى المرفقين، اليمنى ثم اليسرى'),
      (Icons.self_improvement_rounded, 'أمسح رأسي وأذنيّ'),
      (Icons.directions_walk_rounded, 'أغسل رجليّ إلى الكعبين، اليمنى ثم اليسرى'),
    ],
    'صفة وضوء النبي ﷺ كما رواها عثمان رضي الله عنه: البخاري (159) ومسلم (226)',
  ),
  'salah': (
    'رتّب خطوات الصلاة',
    'من أول الصلاة إلى آخرها، ما الخطوة التالية؟',
    [
      (Icons.explore_rounded, 'أستقبل القبلة وأنوي الصلاة'),
      (Icons.waving_hand_rounded, 'أكبّر: الله أكبر'),
      (Icons.menu_book_rounded, 'أقرأ سورة الفاتحة وما تيسّر'),
      (Icons.accessibility_new_rounded, 'أركع وأقول: سبحان ربي العظيم'),
      (Icons.arrow_upward_rounded, 'أرفع: سمع الله لمن حمده، ربنا ولك الحمد'),
      (Icons.south_rounded, 'أسجد وأقول: سبحان ربي الأعلى'),
      (Icons.airline_seat_legroom_normal_rounded, 'أجلس بين السجدتين: ربِّ اغفر لي'),
      (Icons.favorite_rounded, 'أتشهّد في الجلسة الأخيرة'),
      (Icons.waving_hand_outlined, 'أسلّم: السلام عليكم ورحمة الله'),
    ],
    'من صفة صلاة النبي ﷺ، وفي حديث المسيء صلاته: البخاري (757) ومسلم (397)',
  ),
  'iman': (
    'أركان الإيمان بالترتيب',
    'سأل جبريلُ النبيَّ ﷺ: ما الإيمان؟ رتّبها كما في الحديث.',
    [
      (Icons.wb_sunny_rounded, 'الإيمان بالله'),
      (Icons.auto_awesome_rounded, 'وملائكته'),
      (Icons.menu_book_rounded, 'وكتبه'),
      (Icons.record_voice_over_rounded, 'ورسله'),
      (Icons.hourglass_bottom_rounded, 'واليوم الآخر'),
      (Icons.balance_rounded, 'وبالقدر خيره وشره'),
    ],
    '«أَنْ تُؤْمِنَ بِاللَّهِ، وَمَلَائِكَتِهِ، وَكُتُبِهِ، وَرُسُلِهِ، وَالْيَوْمِ الْآخِرِ، وَتُؤْمِنَ بِالْقَدَرِ خَيْرِهِ وَشَرِّهِ» رواه مسلم (8)',
  ),  'umrah': (
    'رتّب خطوات العمرة',
    'كيف يؤدّي المسلم العمرة؟ اضغط على الخطوة الأولى، ثم التي بعدها…',
    [
      (Icons.checkroom_rounded, 'أُحرم من الميقات وأنوي العمرة'),
      (Icons.campaign_rounded, 'أُلبّي: لبيك اللهم لبيك'),
      (Icons.mosque_rounded, 'أدخل المسجد الحرام'),
      (Icons.sync_rounded, 'أطوف حول الكعبة سبعة أشواط'),
      (Icons.explore_rounded, 'أصلّي ركعتين خلف مقام إبراهيم'),
      (Icons.swap_horiz_rounded, 'أسعى بين الصفا والمروة سبعة أشواط'),
      (Icons.content_cut_rounded, 'أحلق شعري أو أقصّره، وتمّت عمرتي'),
    ],
    'من صفة حجة النبي ﷺ في حديث جابر رضي الله عنه: رواه مسلم (1218)',
  ),
  'hajj': (
    'رحلة الحج بالترتيب',
    'من يوم التروية إلى طواف الوداع: ما الخطوة الأولى؟',
    [
      (Icons.checkroom_rounded, 'أُحرم بالحج يوم التروية وأذهب إلى منى'),
      (Icons.wb_sunny_rounded, 'أقف بعرفة أدعو الله حتى غروب الشمس'),
      (Icons.nightlight_round, 'أبيت في مزدلفة'),
      (Icons.lens_rounded, 'أرمي جمرة العقبة بسبع حصيات يوم العيد'),
      (Icons.content_cut_rounded, 'أحلق شعري أو أقصّره'),
      (Icons.sync_rounded, 'أطوف طواف الإفاضة وأسعى'),
      (Icons.more_horiz_rounded, 'أرمي الجمرات الثلاث في أيام التشريق'),
      (Icons.home_rounded, 'أطوف طواف الوداع قبل أن أسافر'),
    ],
    'من صفة حجة النبي ﷺ في حديث جابر رضي الله عنه: رواه مسلم (1218). ومن قدّم شيئًا من أعمال يوم العيد على غيره قال له النبي ﷺ: «افْعَلْ وَلَا حَرَجَ» (متفق عليه)',
  ),
};

class OrderGame extends StatefulWidget {
  final String set;
  const OrderGame({super.key, required this.set});
  @override
  State<OrderGame> createState() => _OrderGameState();
}

class _OrderGameState extends State<OrderGame> {
  late List<int> pool;
  int next = 0, mistakes = 0;
  int? wrong;
  int shake = 0;

  (String, String, List<(IconData, String)>, String) get data => _orderSets[widget.set]!;

  @override
  void initState() {
    super.initState();
    _reset();
  }

  void _reset() {
    pool = List.generate(data.$3.length, (i) => i)..shuffle();
    next = 0;
    mistakes = 0;
    wrong = null;
  }

  Future<void> _tap(int step) async {
    if (step == next) {
      HapticFeedback.lightImpact();
      setState(() {
        next++;
        wrong = null;
      });
      if (next == data.$3.length) {
        final stars = mistakes == 0 ? 3 : (mistakes <= 2 ? 2 : 1);
        await _saveStars('order_${widget.set}', stars);
        await Future.delayed(const Duration(milliseconds: 350));
        if (!mounted) return;
        await celebrate(context,
            title: mistakes == 0 ? 'ممتاز! بلا أي خطأ' : 'أحسنت! رتّبتها كلها',
            message: mistakes == 0 ? 'ما شاء الله، أنت تعرفها جيدًا.' : 'أخطأتَ ${arCount(mistakes, timesN)}، جرّب مرة أخرى لتأخذ ٣ نجوم.',
            stars: stars,
            button: 'العب مرة أخرى');
        if (mounted) setState(_reset);
      }
    } else {
      HapticFeedback.heavyImpact();
      setState(() {
        mistakes++;
        wrong = step;
        shake++;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final (title, intro, steps, source) = data;
    final left = [for (final i in pool) if (i >= next) i];
    return AppPage(title: title, children: [
      Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        Noor(size: 56, mood: wrong != null ? NoorMood.think : NoorMood.happy),
        const SizedBox(width: S.sm),
        Expanded(child: SpeechBubble(wrong != null ? 'ليست هذه… فكّر: ما الذي يأتي بعد «${next == 0 ? 'البداية' : steps[next - 1].$2}»؟' : (next == 0 ? intro : 'أحسنت! والآن ما الخطوة رقم ${toAr(next + 1)}؟'), color: const Color(0xFFFFF4DC))),
      ]),
      ClipRRect(
        borderRadius: BorderRadius.circular(99),
        child: LinearProgressIndicator(value: next / steps.length, minHeight: 10, backgroundColor: C.border, color: const Color(0xFF3FA37A)),
      ),
      if (next > 0)
        AppCard(
          padding: const EdgeInsets.all(S.md),
          color: C.doneTint,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (var i = 0; i < next; i++)
              Pop(
                key: ValueKey('done$i'),
                child: Padding(
                  padding: EdgeInsets.only(top: i == 0 ? 0 : S.sm),
                  child: Row(children: [
                    Container(
                      width: 30,
                      height: 30,
                      alignment: Alignment.center,
                      decoration: const BoxDecoration(color: Color(0xFF3FA37A), shape: BoxShape.circle),
                      child: Text(toAr(i + 1), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900)),
                    ),
                    const SizedBox(width: S.sm),
                    Expanded(child: Text(steps[i].$2, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15, color: C.text, height: 1.5))),
                  ]),
                ),
              ),
          ]),
        ),
      if (left.isNotEmpty) Text('اختر الخطوة رقم ${toAr(next + 1)}:', style: TextStyle(fontWeight: FontWeight.w800, color: C.muted)),
      for (final i in left)
        _Shake(
          key: ValueKey('step$i'),
          trigger: wrong == i ? shake : 0,
          child: PressScale(
            onTap: () => _tap(i),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: S.md, vertical: S.md),
              decoration: BoxDecoration(
                color: wrong == i ? C.roseSoft : C.card,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: wrong == i ? C.rose : C.border, width: 1.5),
                boxShadow: cardShadow,
              ),
              child: Row(children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(gradient: LinearGradient(colors: [kidFace(kidTints[i % kidTints.length]), Color.lerp(kidFace(kidTints[i % kidTints.length]), Colors.black, 0.2)!]), borderRadius: BorderRadius.circular(14)),
                  child: Icon(steps[i].$1, color: Colors.white, size: 24),
                ),
                const SizedBox(width: S.md),
                Expanded(child: Text(steps[i].$2, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5, color: C.text, height: 1.5))),
              ]),
            ),
          ),
        ),
      Text(source, style: mutedStyle.copyWith(fontSize: 12)),
    ]);
  }
}

/// Shakes its child sideways whenever [trigger] changes to a non-zero value.
class _Shake extends StatelessWidget {
  final int trigger;
  final Widget child;
  const _Shake({super.key, required this.trigger, required this.child});
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        key: ValueKey(trigger),
        tween: Tween(begin: trigger == 0 ? 1 : 0, end: 1),
        duration: const Duration(milliseconds: 420),
        builder: (_, v, c) => Transform.translate(offset: Offset(math.sin(v * math.pi * 6) * 10 * (1 - v), 0), child: c),
        child: child,
      );
}

// ───────────────────────── What comes next? (short surahs) ─────────────────────────

class NextAyahGame extends StatefulWidget {
  const NextAyahGame({super.key});
  @override
  State<NextAyahGame> createState() => _NextAyahGameState();
}

class _NextAyahGameState extends State<NextAyahGame> {
  static const rounds = 6;
  Map<int, List<String>> ayat = {};
  List<int> surahs = [];
  final rnd = math.Random();
  int round = 0, score = 0;
  int? picked;
  late (int, int, List<String>, int) q; // surah, ayah index, options, answer index
  bool ready = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final kids = await Repo.load('kids') as Map;
    final quran = await Repo.quran();
    final want = {for (final x in (kids['surahs'] as List? ?? const [])) (x['s'] as num).toInt()};
    final map = <int, List<String>>{};
    for (final page in (quran['pages'] as List)) {
      for (final e in page as List) {
        final s = (e[0] as num).toInt();
        if (want.contains(s)) (map[s] ??= []).add('${e[2]}'.replaceFirst(RegExp(r'^۞\s*'), ''));
      }
    }
    if (!mounted) return;
    setState(() {
      ayat = map;
      surahs = [for (final s in want) if ((map[s]?.length ?? 0) >= 3) s];
      ready = surahs.isNotEmpty;
      if (ready) _ask();
    });
  }

  void _ask() {
    final s = surahs[rnd.nextInt(surahs.length)];
    final list = ayat[s]!;
    final k = rnd.nextInt(list.length - 1);
    final right = list[k + 1];
    final others = [for (var i = 0; i < list.length; i++) if (i != k && i != k + 1 && list[i] != right) list[i]]..shuffle(rnd);
    // Short surahs may not have two other ayat; borrow from another surah then.
    while (others.length < 2) {
      final o = surahs[rnd.nextInt(surahs.length)];
      if (o == s) continue;
      final t = ayat[o]![rnd.nextInt(ayat[o]!.length)];
      if (!others.contains(t) && t != right) others.add(t);
    }
    final options = [right, others[0], others[1]]..shuffle(rnd);
    q = (s, k, options, options.indexOf(right));
    picked = null;
  }

  Future<void> _pick(int i) async {
    if (picked != null) return;
    final ok = i == q.$4;
    ok ? HapticFeedback.mediumImpact() : HapticFeedback.heavyImpact();
    setState(() {
      picked = i;
      if (ok) score++;
    });
  }

  Future<void> _next() async {
    if (round + 1 < rounds) {
      setState(() {
        round++;
        _ask();
      });
      return;
    }
    final stars = score == rounds ? 3 : (score >= rounds - 2 ? 2 : (score > 0 ? 1 : 0));
    if (stars > 0) await _saveStars('ayah', stars);
    if (!mounted) return;
    await celebrate(context,
        title: stars == 3 ? 'ما شاء الله! حافظ ممتاز' : (stars > 0 ? 'أحسنت!' : 'لا بأس، نحاول مرة أخرى'),
        message: 'أجبتَ ${toAr(score)} من ${toAr(rounds)} إجابات صحيحة.',
        stars: stars,
        button: 'جولة جديدة');
    if (mounted) {
      setState(() {
        round = 0;
        score = 0;
        _ask();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!ready) return const LoadingPage(title: 'أكمل الآية');
    final (s, k, options, answer) = q;
    final quranText = quranStyle.copyWith(fontSize: 21, height: 1.9);
    return AppPage(title: 'أكمل الآية', children: [
      Row(children: [
        Text('السؤال ${toAr(round + 1)} من ${toAr(rounds)}', style: TextStyle(fontWeight: FontWeight.w800, color: C.muted)),
        const Spacer(),
        for (var i = 0; i < rounds; i++)
          Padding(
            padding: const EdgeInsets.only(left: 2),
            child: Icon(i < score ? Icons.star_rounded : Icons.star_outline_rounded, size: 20, color: i < score ? const Color(0xFFF2B01E) : C.border),
          ),
      ]),
      Container(
        padding: const EdgeInsets.fromLTRB(S.lg, S.md, S.lg, S.lg),
        decoration: BoxDecoration(
          gradient: LinearGradient(colors: kidGrad(const [Color(0xFF3FA37A), Color(0xFF237A57)]), begin: Alignment.topRight, end: Alignment.bottomLeft),
          borderRadius: BorderRadius.circular(R.lg),
          boxShadow: raisedShadow,
        ),
        child: Column(children: [
          Text('سورة ${surahName(s)}، الآية ${toAr(k + 1)}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
          const SizedBox(height: S.sm),
          Text(ayat[s]![k], textAlign: TextAlign.center, style: quranText.copyWith(color: Colors.white)),
        ]),
      ),
      Row(children: [
        const Noor(size: 46, mood: NoorMood.think),
        const SizedBox(width: S.sm),
        Expanded(child: Text('ما الآية التي تأتي بعدها؟', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 17, color: C.text))),
      ]),
      for (final (i, o) in options.indexed)
        PressScale(
          onTap: picked == null ? () => _pick(i) : null,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            padding: const EdgeInsets.symmetric(horizontal: S.md, vertical: S.md),
            decoration: BoxDecoration(
              color: picked == null ? C.card : (i == answer ? C.doneTint : (i == picked ? C.roseSoft : C.card)),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: picked == null ? C.border : (i == answer ? const Color(0xFF3FA37A) : (i == picked ? C.rose : C.border)), width: picked != null && (i == answer || i == picked) ? 2.5 : 1.5),
              boxShadow: cardShadow,
            ),
            child: Row(children: [
              Expanded(child: Text(o, textAlign: TextAlign.center, style: quranText.copyWith(fontSize: 19, color: C.text))),
              if (picked != null && i == answer) const Padding(padding: EdgeInsetsDirectional.only(start: S.sm), child: Icon(Icons.check_circle_rounded, color: Color(0xFF3FA37A), size: 28)),
              if (picked == i && i != answer) Padding(padding: const EdgeInsetsDirectional.only(start: S.sm), child: Icon(Icons.cancel_rounded, color: C.rose, size: 28)),
            ]),
          ),
        ),
      if (picked != null)
        Pop(
          child: KidButton(round + 1 < rounds ? (picked == answer ? 'أحسنت! السؤال التالي' : 'السؤال التالي') : 'النتيجة', icon: Icons.arrow_forward_rounded, iconEnd: true, color: const Color(0xFF3FA37A), onTap: _next),
        ),
      Text('الآيات من المصحف برواية حفص، وكلها من السور القصيرة في «سور أحفظها».', style: mutedStyle.copyWith(fontSize: 12)),
    ]);
  }
}

// ───────────────────────── Which du'a do we say? ─────────────────────────

/// Shows a moment of the day (from the children's du'as) and three du'as; the child picks the one we say then.
class DuaMatchGame extends StatefulWidget {
  const DuaMatchGame({super.key});
  @override
  State<DuaMatchGame> createState() => _DuaMatchGameState();
}

class _DuaMatchGameState extends State<DuaMatchGame> {
  static const rounds = 6;
  List<Map> duas = [];
  final rnd = math.Random();
  final used = <int>{};
  int round = 0, score = 0;
  int? picked;
  late (int, List<int>, int) q; // du'a index, option du'a indices, answer position

  @override
  void initState() {
    super.initState();
    Repo.load('kids').then((v) {
      final list = (((v as Map)['duas'] as List?) ?? const []).cast<Map>().where((d) => '${d['text'] ?? ''}'.isNotEmpty).toList();
      if (!mounted || list.length < 3) return;
      setState(() {
        duas = list;
        _ask();
      });
    });
  }

  void _ask() {
    if (used.length >= duas.length) used.clear();
    int i;
    do {
      i = rnd.nextInt(duas.length);
    } while (used.contains(i));
    used.add(i);
    final others = [for (var k = 0; k < duas.length; k++) if (k != i && duas[k]['text'] != duas[i]['text']) k]..shuffle(rnd);
    final options = [i, others[0], others[1]]..shuffle(rnd);
    q = (i, options, options.indexOf(i));
    picked = null;
  }

  void _pick(int k) {
    if (picked != null) return;
    final ok = k == q.$3;
    ok ? HapticFeedback.mediumImpact() : HapticFeedback.heavyImpact();
    setState(() {
      picked = k;
      if (ok) score++;
    });
  }

  Future<void> _next() async {
    if (round + 1 < rounds) {
      setState(() {
        round++;
        _ask();
      });
      return;
    }
    final stars = score == rounds ? 3 : (score >= rounds - 2 ? 2 : (score > 0 ? 1 : 0));
    if (stars > 0) await _saveStars('dua_match', stars);
    if (!mounted) return;
    await celebrate(context,
        title: stars == 3 ? 'ما شاء الله! تعرف أدعيتك' : (stars > 0 ? 'أحسنت!' : 'لا بأس، نتعلّمها معًا'),
        message: 'أجبتَ ${toAr(score)} من ${toAr(rounds)} إجابات صحيحة.',
        stars: stars,
        button: 'جولة جديدة');
    if (mounted) {
      setState(() {
        round = 0;
        score = 0;
        _ask();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (duas.isEmpty) return const LoadingPage(title: 'اختر الدعاء المناسب');
    final (i, options, answer) = q;
    final d = duas[i];
    return AppPage(title: 'اختر الدعاء المناسب', children: [
      Row(children: [
        Text('السؤال ${toAr(round + 1)} من ${toAr(rounds)}', style: TextStyle(fontWeight: FontWeight.w800, color: C.muted)),
        const Spacer(),
        for (var k = 0; k < rounds; k++)
          Padding(
            padding: const EdgeInsets.only(left: 2),
            child: Icon(k < score ? Icons.star_rounded : Icons.star_outline_rounded, size: 20, color: k < score ? const Color(0xFFF2B01E) : C.border),
          ),
      ]),
      Container(
        padding: const EdgeInsets.all(S.lg),
        decoration: BoxDecoration(
          gradient: LinearGradient(colors: kidGrad(const [Color(0xFFF2A14A), Color(0xFFD9692E)]), begin: Alignment.topRight, end: Alignment.bottomLeft),
          borderRadius: BorderRadius.circular(R.lg),
          boxShadow: raisedShadow,
        ),
        child: Column(children: [
          Pop(key: ValueKey(i), child: Text('${d['emoji'] ?? '🤲'}', style: const TextStyle(fontSize: 52))),
          const SizedBox(height: S.xs),
          Text('${d['title'] ?? ''}', textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 22)),
          const Text('ماذا نقول؟', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 15)),
        ]),
      ),
      for (final (k, o) in options.indexed)
        PressScale(
          onTap: picked == null ? () => _pick(k) : null,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            padding: const EdgeInsets.symmetric(horizontal: S.md, vertical: S.md),
            decoration: BoxDecoration(
              color: picked == null ? C.card : (k == answer ? C.doneTint : (k == picked ? C.roseSoft : C.card)),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: picked == null ? C.border : (k == answer ? const Color(0xFF3FA37A) : (k == picked ? C.rose : C.border)), width: picked != null && (k == answer || k == picked) ? 2.5 : 1.5),
              boxShadow: cardShadow,
            ),
            child: Row(children: [
              Container(
                width: 30,
                height: 30,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: kidTints[k % kidTints.length], shape: BoxShape.circle),
                child: Text(const ['أ', 'ب', 'ج'][k % 3], style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900)),
              ),
              const SizedBox(width: S.md),
              Expanded(child: Text('${duas[o]['text'] ?? ''}', style: serifStyle.copyWith(fontSize: 18, height: 1.8, color: C.text))),
              if (picked != null && k == answer) const Padding(padding: EdgeInsetsDirectional.only(start: S.xs), child: Icon(Icons.check_circle_rounded, color: Color(0xFF3FA37A), size: 26)),
              if (picked == k && k != answer) Padding(padding: const EdgeInsetsDirectional.only(start: S.xs), child: Icon(Icons.cancel_rounded, color: C.rose, size: 26)),
            ]),
          ),
        ),
      if (picked != null) ...[
        if ('${d['meaning'] ?? ''}'.isNotEmpty)
          Container(
            padding: const EdgeInsets.all(S.md),
            decoration: BoxDecoration(color: C.goldSoft, borderRadius: BorderRadius.circular(R.md)),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Noor(size: 44, mood: picked == answer ? NoorMood.cheer : NoorMood.think),
              const SizedBox(width: S.sm),
              Expanded(child: Text('${picked == answer ? 'أحسنت! ' : 'الدعاء الصحيح هو الأخضر. '}معناه: ${d['meaning']}', style: TextStyle(fontSize: 14.5, height: 1.75, color: C.text))),
            ]),
          ),
        Pop(child: KidButton(round + 1 < rounds ? 'السؤال التالي' : 'النتيجة', icon: Icons.arrow_forward_rounded, iconEnd: true, color: const Color(0xFFE0893A), onTap: _next)),
      ],
    ]);
  }
}
