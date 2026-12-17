import 'dart:math';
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
import 'kids_asma.dart';
import 'kids_bedtime.dart';
import 'kids_certificate.dart';
import 'kids_draw.dart';
import 'kids_games.dart';
import 'kids_letters.dart';
import 'kids_prayers.dart';
import 'kids_stickers.dart';
import 'kids_stories.dart';
import 'kids_tasbih.dart';
import 'kids_teacher.dart';
import 'mushaf.dart';
import 'prophets.dart';
import '../util/days.dart';

/// «ركن الطفل المسلم»: a playful hub for children (with a parent): «نور» the lantern greets them,
/// stars add up to levels, and big colourful sections open du'as, manners, short surahs, the pillars,
/// stories, games and a quiz (assets/data/kids.json, kids_stories.json). Every du'a, manner, surah or
/// story learnt earns a star (Store `kidsStars`); games keep their best stars in `kidsGameStars`.

const _levels = [
  (0, 'نجم صغير'),
  (5, 'مستكشف'),
  (15, 'متعلّم نشيط'),
  (30, 'حافظ صغير'),
  (50, 'بطل المعرفة'),
  (80, 'فارس النور'),
  (120, 'نجم ساطع'),
];

int _levelOf(int stars) => _levels.lastIndexWhere((l) => stars >= l.$1);

/// «مهامي اليوم»: a reward chart of small daily deeds. Store `kidsTasks` {date: [ids]} (last 60 days);
/// a day with every task done is a «sunny day» (Store `kidsSunny`, a list of dates) and earns a star.
const _tasks = [
  ('pray', 'صلّيتُ', Icons.mosque_rounded, Color(0xFF3FA37A)),
  ('quran', 'قرأتُ القرآن', Icons.menu_book_rounded, Color(0xFF3A86A8)),
  ('azkar', 'قلتُ أذكاري', Icons.wb_sunny_rounded, Color(0xFFE0A93A)),
  ('parents', 'ساعدتُ والديّ', Icons.family_restroom_rounded, Color(0xFFD45D79)),
  ('bismillah', 'قلتُ بسم الله', Icons.restaurant_rounded, Color(0xFFE0893A)),
  ('kind', 'كنتُ لطيفًا', Icons.sentiment_very_satisfied_rounded, Color(0xFF8E6BC4)),
];

class _Section {
  final String id, title, sub;
  final IconData icon;
  final List<Color> colors;
  const _Section(this.id, this.title, this.sub, this.icon, this.colors);
}

const _sections = [
  _Section('duas', 'أدعيتي', 'أدعية كل يوم', Icons.back_hand_rounded, [Color(0xFFF2A14A), Color(0xFFD9692E)]),
  _Section('stories', 'حكايات', 'قصص من القرآن', Icons.auto_stories_rounded, [Color(0xFF8E6BC4), Color(0xFF5E4290)]),
  _Section('games', 'ألعاب', 'نلعب ونتعلّم', Icons.sports_esports_rounded, [Color(0xFFD45D79), Color(0xFF9E3552)]),
  _Section('letters', 'حروفي', 'الحروف العربية', Icons.school_rounded, [Color(0xFF7BAE3F), Color(0xFF4F7F22)]),
  _Section('surahs', 'سور أحفظها', 'سور قصيرة', Icons.menu_book_rounded, [Color(0xFF3A86A8), Color(0xFF1F5F7D)]),
  _Section('adab', 'آدابي', 'أخلاق المسلم', Icons.emoji_people_rounded, [Color(0xFF3FA37A), Color(0xFF237A57)]),
  _Section('prayers', 'صلواتي', 'الصلوات الخمس', Icons.mosque_rounded, [Color(0xFF0F8B8D), Color(0xFF0A5F61)]),
  _Section('azkar', 'أذكاري', 'الصباح والمساء', Icons.wb_twilight_rounded, [Color(0xFFFF8A65), Color(0xFFE0603C)]),
  _Section('tasbih', 'سبّح مع نور', 'أذكار بعد الصلاة', Icons.blur_circular_rounded, [Color(0xFF4AA8D8), Color(0xFF2A78A8)]),
  _Section('draw', 'ارسم ولوّن', 'لوحتي الجميلة', Icons.palette_rounded, [Color(0xFFE06C9F), Color(0xFFB0436F)]),
  _Section('quiz', 'مسابقة', 'اختبر معلوماتك', Icons.quiz_rounded, [Color(0xFFE0A93A), Color(0xFFB57A1E)]),
  _Section('stickers', 'ملصقاتي', 'ألبوم الجوائز', Icons.emoji_emotions_rounded, [Color(0xFFB46CD6), Color(0xFF7E3FA6)]),
  _Section('pillars', 'أركان ديني', 'الإسلام والإيمان', Icons.mosque_rounded, [Color(0xFF4F9D9A), Color(0xFF2E6E6B)]),
  _Section('prophets', 'قصص الأنبياء', 'للكبار مع الصغار', Icons.auto_awesome_rounded, [Color(0xFF5468C4), Color(0xFF33429A)]),
  _Section('bedtime', 'قبل النوم', 'سنن النوم مع نور', Icons.bedtime_rounded, kidsBedtimeColors),
  _Section('teacher', 'احفظ مع المعلّم', 'اسمع الآية وردّدها', Icons.headphones_rounded, [Color(0xFF2E9C9A), Color(0xFF1D6E6C)]),
  _Section('asma', 'أسماء الله', 'الحسنى للصغار', Icons.auto_awesome_rounded, [Color(0xFFC9A227), Color(0xFF97761A)]),
];

class KidsScreen extends StatefulWidget {
  const KidsScreen({super.key});
  @override
  State<KidsScreen> createState() => _KidsScreenState();
}

class _KidsScreenState extends State<KidsScreen> {
  Map? data;
  Set<String> stars = {};
  int total = 0;
  int storyCount = 0;
  String name = '';
  Map<String, dynamic> tasks = {};
  List<String> sunny = [];
  int nights = 0;
  bool bedtimeDue = false;

  @override
  void initState() {
    super.initState();
    _load(first: true);
    Repo.load('kids_stories').then((v) => mounted ? setState(() => storyCount = ((v as Map)['stories'] as List?)?.length ?? 0) : null).catchError((_) => null);
  }

  Future<void> _load({bool first = false}) async {
    final v = await Future.wait([
      if (data == null) Repo.load('kids') else Future.value(data),
      Store.get<List>('kidsStars', []),
      kidsTotalStars(),
      Store.get<int>('kidsLevel', 0),
      Store.get<String>('kidName', ''),
      Store.get<Map>('kidsTasks', {}),
      Store.get<List>('kidsSunny', []),
      kidsBedtimeNights(),
      kidsBedtimeDue(),
    ]);
    if (!mounted) return;
    final t = v[2] as int;
    setState(() {
      data = v[0] as Map;
      stars = {for (final x in v[1] as List) '$x'};
      total = t;
      name = v[4] as String;
      tasks = Map<String, dynamic>.from(v[5] as Map);
      sunny = [for (final x in v[6] as List) '$x'];
      nights = v[7] as int;
      bedtimeDue = v[8] as bool;
    });
    // A new level? Celebrate it once.
    final lv = _levelOf(t), was = v[3] as int;
    if (lv != was) await Store.set('kidsLevel', lv);
    if (!first && lv > was && mounted) {
      await celebrate(context, title: 'مستوى جديد: ${_levels[lv].$2}!', message: 'جمعتَ ${arCount(t, const Noun('نجمة', 'نجمتين', 'نجوم', 'نجمة'))}، ما شاء الله! واصل يا بطل.', stars: 3, button: 'هيا نكمل');
    }
    // A new sticker in the album? Say so once (not on the first visit, which only takes note).
    final got = stickersUnlocked(t), seen = await Store.get<int>('kidsStickersSeen', -1);
    if (got != seen) await Store.set('kidsStickersSeen', got);
    if (seen >= 0 && got > seen && mounted) {
      final s = kidsStickers[got - 1];
      await celebrate(context, title: 'ملصق جديد: «${s.$3}»!', message: 'أُضيف إلى ألبوم «ملصقاتي». افتحه لترى ما يعلّمك.', stars: 0, button: 'رائع!');
    }
  }

  Future<void> _open(_Section s) async {
    final d = data!;
    final page = switch (s.id) {
      'stories' => const KidsStoriesScreen(),
      'games' => const KidsGamesScreen(),
      'prophets' => const ProphetsScreen(),
      'letters' => const KidsLettersScreen(),
      'tasbih' => const KidsTasbihScreen(),
      'prayers' => const KidsPrayersScreen(),
      'azkar' => const KidsAzkarScreen(),
      'draw' => const KidsDrawScreen(),
      'bedtime' => const KidsBedtimeScreen(),
      'teacher' => const KidsTeacherScreen(),
      'asma' => const KidsAsmaScreen(),
      'stickers' => KidsStickersScreen(stars: total),
      _ => KidsSectionScreen(section: s.id, title: s.title, colors: s.colors, data: d),
    };
    await go(context, page);
    _load();
  }

  String? _badge(_Section s) {
    final d = data!;
    int count(String k) => ((d[k] as List?) ?? const []).length;
    int got(String prefix) => stars.where((x) => x.startsWith(prefix)).length;
    return switch (s.id) {
      'duas' => '${toAr(got('dua:'))} من ${toAr(count('duas'))} ⭐',
      'adab' => '${toAr(got('adab:'))} من ${toAr(count('adab'))} ⭐',
      'surahs' => '${toAr(got('surah:'))} من ${toAr(count('surahs'))} ⭐',
      'stories' => storyCount == 0 ? null : '${toAr(got('story:'))} من ${toAr(storyCount)} ⭐',
      'quiz' => arCount(count('quiz'), const Noun('سؤال', 'سؤالان', 'أسئلة', 'سؤالًا')),
      'games' => arCount(kidsGamesCount, const Noun('لعبة', 'لعبتان', 'ألعاب', 'لعبة')),
      'letters' => '${toAr(kidsLetters.length)} حرفًا',
      'stickers' => '${toAr(stickersUnlocked(total))} من ${toAr(kidsStickers.length)} 🎁',
      'bedtime' => nights == 0 ? 'كل ليلة نجمة' : '${toAr(nights)} 🌙',
      'asma' => got('asma:') == 0 ? null : '${toAr(got('asma:'))} من ٩٩ ⭐',
      _ => null,
    };
  }

  @override
  Widget build(BuildContext context) {
    final d = data;
    if (d == null) return const LoadingPage(title: 'ركن الطفل');
    final duas = ((d['duas'] as List?) ?? const []).cast<Map>();
    final now = DateTime.now();
    final today = duas.isEmpty ? null : duas[dayOfYear(now) % duas.length];
    return AppPage(title: 'ركن الطفل المسلم', children: [
      _Hero(total: total, name: name, onName: _editName, onCertificate: _certificate),
      if (bedtimeDue) FadeIn(child: KidsBedtimeNudge(onTap: () => _open(_sections.firstWhere((s) => s.id == 'bedtime')))),
      _TasksCard(done: {for (final x in (tasks[dateKey()] as List?) ?? const []) '$x'}, sunny: sunny.toSet(), onToggle: _toggleTask),
      if (today != null) _DuaOfDay(dua: today, learnt: stars.contains('dua:${today['id']}'), onLearn: () => _learn('dua:${today['id']}')),
      const SectionTitle('ماذا نتعلّم اليوم؟'),
      _Grid(children: [
        for (final (i, s) in _sections.indexed)
          FadeIn(index: i, child: _HubTile(section: s, badge: _badge(s), onTap: () => _open(s))),
      ]),
      Container(
        padding: const EdgeInsets.all(S.md),
        decoration: BoxDecoration(color: C.goldSoft, borderRadius: BorderRadius.circular(R.lg)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Icons.family_restroom_rounded, color: C.gold, size: 26),
          const SizedBox(width: S.sm),
          Expanded(
            child: Text('للوالدين: ${d['intro'] ?? ''} كل دعاء أو أدب أو سورة أو حكاية يتعلّمها طفلك تمنحه نجمة، وكذلك يومه المشمس وتسبيحه بعد الصلاة وليلته التي يتمّ فيها سنن النوم، والألعاب تمنحه حتى ٣ نجوم، ومع النجوم يرتقي في المستويات ويفتح ملصقات جديدة في ألبومه.',
                style: TextStyle(fontSize: 13.5, height: 1.75, color: C.text)),
          ),
        ]),
      ),
    ]);
  }

  Future<void> _editName() async {
    final c = TextEditingController(text: name);
    final v = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('ما اسم البطل أو البطلة؟'),
        content: TextField(
          controller: c,
          autofocus: true,
          maxLength: 20,
          textInputAction: TextInputAction.done,
          onSubmitted: (s) => Navigator.pop(ctx, s),
          decoration: const InputDecoration(hintText: 'اكتب الاسم', counterText: ''),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(ctx, c.text), child: const Text('حفظ')),
        ],
      ),
    );
    c.dispose();
    if (v == null) return;
    await Store.set('kidName', v.trim());
    if (mounted) setState(() => name = v.trim());
  }

  Future<void> _certificate() async {
    if (name.isEmpty) await _editName();
    if (!mounted || name.isEmpty) return;
    final lv = _levelOf(total);
    await go(context, KidsCertificateScreen(name: name, level: _levels[lv].$2, levelNo: lv + 1, stars: total));
  }

  Future<void> _toggleTask(String id) async {
    final key = dateKey();
    final list = [for (final x in (tasks[key] as List?) ?? const []) '$x'];
    list.contains(id) ? list.remove(id) : list.add(id);
    HapticFeedback.selectionClick();
    final keys = tasks.keys.toList()..sort();
    setState(() {
      tasks[key] = list;
      for (final k in keys.take((keys.length - 60).clamp(0, keys.length))) {
        tasks.remove(k);
      }
    });
    await Store.set('kidsTasks', tasks);
    // Every task done today, for the first time: a sunny day and a star.
    if (list.length >= _tasks.length && !sunny.contains(key)) {
      sunny.add(key);
      await Store.set('kidsSunny', sunny);
      if (!mounted) return;
      await celebrate(context, title: 'يوم مشمس! ☀️', message: 'أنجزتَ كل مهامك اليوم، فأخذتَ نجمة. ما شاء الله عليك!', stars: 1);
      _load();
    }
  }

  Future<void> _learn(String id) async {
    if (stars.contains(id)) return;
    setState(() => stars.add(id));
    await Store.set('kidsStars', stars.toList());
    if (!mounted) return;
    await celebrate(context, title: 'أحسنت! نجمة جديدة', message: 'حفظتَ دعاء اليوم، بارك الله فيك.');
    _load();
  }
}

/// What «نور» says, one more line with every tap: encouragement and short authentic sayings.
List<String> _noorSays(String hello, int total) => [
      '$hello\nأنا «نور»، اضغط عليّ وسأقول لك شيئًا جميلًا!',
      total == 0 ? 'لم نجمع نجومًا بعد، هيا نبدأ معًا! 🌟' : 'معك ${arCount(total, const Noun('نجمة', 'نجمتان', 'نجوم', 'نجمة'))}، ما شاء الله! هيا نجمع المزيد 🌟',
      'قال النبي ﷺ: «الكلمة الطيبة صدقة» 💚',
      'قال النبي ﷺ: «تبسّمك في وجه أخيك لك صدقة» 😊',
      'قل «بسم الله» قبل أن تأكل، و«الحمد لله» إذا انتهيت 🍎',
      'قال النبي ﷺ: «أحبّ الأعمال إلى الله أدومها وإن قلّ» ✨',
      'قال النبي ﷺ: «من قال: سبحان الله العظيم وبحمده، غُرست له نخلة في الجنة» 🌴',
      'هل لعبتَ «اجمع الحسنات»؟ التقط الأعمال الطيبة بسرعة! 🎮',
      'كلما أنجزتَ عملًا طيبًا اضغط عليه في «مهامي اليوم» ☀️',
      'أنا أحبّك في الله يا صديقي! 💛',
    ];

/// The hub's sky-coloured header: «نور» says hello (tap it for more), clouds drift by, and the star
/// count and the level with its progress.
class _Hero extends StatefulWidget {
  final int total;
  final String name;
  final VoidCallback onName, onCertificate;
  const _Hero({required this.total, required this.name, required this.onName, required this.onCertificate});
  @override
  State<_Hero> createState() => _HeroState();
}

class _HeroState extends State<_Hero> {
  int say = 0;
  int get total => widget.total;
  String get name => widget.name;
  VoidCallback get onName => widget.onName;
  VoidCallback get onCertificate => widget.onCertificate;

  Widget _pill(IconData icon, String text, VoidCallback onTap) => PressScale(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: S.md, vertical: 8),
          decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.18), borderRadius: BorderRadius.circular(99), border: Border.all(color: Colors.white54)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, color: Colors.white, size: 18),
            const SizedBox(width: 6),
            Flexible(child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 13.5))),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final h = DateTime.now().hour;
    final who = name.isEmpty ? 'يا بطل' : 'يا $name';
    final hello = h < 12 ? 'صباح الخير $who! ☀️' : (h < 18 ? 'أهلًا $who! 👋' : 'مساء الخير $who! 🌙');
    final says = _noorSays(hello, total);
    final lv = _levelOf(total);
    final next = lv + 1 < _levels.length ? _levels[lv + 1] : null;
    final from = _levels[lv].$1;
    final progress = next == null ? 1.0 : (total - from) / (next.$1 - from);
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: kidGrad(const [Color(0xFF6CC3E8), Color(0xFF3A86A8)]), begin: Alignment.topCenter, end: Alignment.bottomCenter),
        borderRadius: BorderRadius.circular(R.xl),
        boxShadow: raisedShadow,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(R.xl),
        child: Stack(children: [
          Positioned.fill(child: CustomPaint(painter: StarPattern(Colors.white.withValues(alpha: 0.1), step: 40, radius: 10))),
          const Positioned.fill(child: IgnorePointer(child: _Clouds())),
          // Soft hills at the bottom.
          Positioned(left: -40, right: -40, bottom: -70, child: Container(height: 120, decoration: const BoxDecoration(color: Color(0x553FA37A), shape: BoxShape.circle))),
          Padding(
            padding: const EdgeInsets.fromLTRB(S.lg, S.lg, S.lg, S.lg),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              // Grows or shrinks smoothly when the next line is longer or shorter.
              AnimatedSize(
                duration: const Duration(milliseconds: 320),
                curve: Curves.easeOutCubic,
                alignment: Alignment.bottomCenter,
                child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Noor(size: 88, mood: NoorMood.happy, onTap: () => setState(() => say++)),
                const SizedBox(width: S.sm),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: S.lg),
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 380),
                      transitionBuilder: (child, a) => ScaleTransition(
                        scale: CurvedAnimation(parent: a, curve: Curves.easeOutBack),
                        alignment: Alignment.bottomRight,
                        child: FadeTransition(opacity: a, child: child),
                      ),
                      layoutBuilder: (cur, prev) => Stack(alignment: AlignmentDirectional.bottomStart, children: [...prev, ?cur]),
                      child: SpeechBubble(says[say % says.length], key: ValueKey(say)),
                    ),
                  ),
                ),
                ]),
              ),
              const SizedBox(height: S.md),
              Row(children: [
                // Bounces whenever the count goes up, and counts up to the new number.
                TweenAnimationBuilder<double>(
                  key: ValueKey(total),
                  tween: Tween(begin: 1.35, end: 1),
                  duration: const Duration(milliseconds: 750),
                  curve: Curves.elasticOut,
                  builder: (_, s, child) => Transform.scale(scale: s, child: child),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: S.md, vertical: 6),
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(99)),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      const Pulse(scale: 1.18, ms: 1600, child: Icon(Icons.star_rounded, color: Color(0xFFF2B01E), size: 24)),
                      const SizedBox(width: 4),
                      CountUp(total, format: toAr, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18, color: Color(0xFF3B2A1A))),
                    ]),
                  ),
                ),
                const SizedBox(width: S.sm),
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerStart,
                    child: Text('المستوى ${toAr(lv + 1)}: ${_levels[lv].$2}', maxLines: 1, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 16.5)),
                  ),
                ),
                const Icon(Icons.workspace_premium_rounded, color: Color(0xFFFFD54A), size: 30),
              ]),
              const SizedBox(height: S.sm),
              ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: LinearProgressIndicator(value: progress.clamp(0.0, 1.0), minHeight: 12, backgroundColor: Colors.white.withValues(alpha: 0.3), color: const Color(0xFFFFD54A)),
              ),
              const SizedBox(height: 6),
              Text(
                next == null ? 'وصلتَ لأعلى مستوى، ما شاء الله!' : 'باقي ${arCount(next.$1 - total, const Noun('نجمة', 'نجمتان', 'نجوم', 'نجمة'))} للمستوى التالي: ${next.$2}',
                style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: S.md),
              Row(children: [
                Flexible(child: _pill(Icons.edit_rounded, name.isEmpty ? 'اكتب اسمك' : name, onName)),
                const SizedBox(width: S.sm),
                Flexible(child: _pill(Icons.workspace_premium_rounded, 'شهادتي', onCertificate)),
              ]),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// Soft clouds drifting slowly across the hero's sky (still when animations are off).
class _Clouds extends StatelessWidget {
  const _Clouds();
  // (start offset, top, width, laps per loop) — whole laps keep the loop seamless.
  static const _all = [(0.0, 6.0, 70.0, 1), (0.45, 60.0, 50.0, 2), (0.72, 118.0, 86.0, 1)];
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (_, box) {
        final w = box.maxWidth;
        return Loop(
          period: const Duration(seconds: 60),
          reverse: false,
          builder: (_, t, _) => Stack(clipBehavior: Clip.none, children: [
            for (final (off, top, size, laps) in _all)
              Positioned(
                left: ((t * laps + off) % 1) * (w + size) - size,
                top: top,
                child: CustomPaint(size: Size(size, size * 0.55), painter: const _CloudPainter()),
              ),
          ]),
        );
      });
}

class _CloudPainter extends CustomPainter {
  const _CloudPainter();
  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width, h = s.height;
    // One path, so the overlapping puffs are filled once with an even tint.
    final p = Path()
      ..addOval(Rect.fromLTWH(0, h * 0.35, w * 0.5, h * 0.65))
      ..addOval(Rect.fromLTWH(w * 0.22, 0, w * 0.5, h * 0.9))
      ..addOval(Rect.fromLTWH(w * 0.5, h * 0.25, w * 0.5, h * 0.75))
      ..addRRect(RRect.fromLTRBR(w * 0.12, h * 0.55, w * 0.9, h, Radius.circular(h * 0.25)));
    canvas.drawPath(p, Paint()..color = Colors.white.withValues(alpha: 0.3));
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

/// Today's small deeds as big round toggles, with this week's sunny days underneath.
class _TasksCard extends StatelessWidget {
  final Set<String> done, sunny;
  final ValueChanged<String> onToggle;
  const _TasksCard({required this.done, required this.sunny, required this.onToggle});

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final week = [for (var i = 6; i >= 0; i--) now.subtract(Duration(days: i))];
    const dayNames = ['ن', 'ث', 'ر', 'خ', 'ج', 'س', 'ح']; // Monday … Sunday
    final all = done.length >= _tasks.length;
    return Container(
      padding: const EdgeInsets.all(S.md),
      decoration: BoxDecoration(
        color: all ? Color.alphaBlend(const Color(0xFFFFD54A).withValues(alpha: C.dark ? 0.12 : 0.18), C.card) : C.card,
        borderRadius: BorderRadius.circular(R.xl),
        boxShadow: cardShadow,
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Swing(child: Icon(Icons.wb_sunny_rounded, color: const Color(0xFFF2A14A), size: all ? 32 : 26)),
          const SizedBox(width: S.sm),
          Expanded(child: Text('مهامي اليوم', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18, color: C.text))),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
            decoration: BoxDecoration(color: all ? const Color(0xFF3FA37A) : C.paper, borderRadius: BorderRadius.circular(99), border: Border.all(color: all ? const Color(0xFF3FA37A) : C.border)),
            child: Text('${toAr(done.length)} من ${toAr(_tasks.length)}', style: TextStyle(fontWeight: FontWeight.w900, color: all ? Colors.white : C.muted)),
          ),
        ]),
        const SizedBox(height: S.md),
        LayoutBuilder(builder: (_, box) {
          const gap = S.sm;
          final w = (box.maxWidth - gap * 2) / 3;
          return Wrap(spacing: gap, runSpacing: gap, children: [
            for (final (id, label, icon, color) in _tasks)
              SizedBox(
                width: w,
                child: Semantics(
                  button: true,
                  toggled: done.contains(id),
                  label: label,
                  child: PressScale(
                    onTap: () => onToggle(id),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 250),
                      padding: const EdgeInsets.symmetric(vertical: S.sm, horizontal: 4),
                      decoration: BoxDecoration(
                        color: done.contains(id) ? color.withValues(alpha: C.dark ? 0.3 : 0.14) : C.paper,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: done.contains(id) ? color : C.border, width: done.contains(id) ? 2 : 1),
                      ),
                      child: Column(children: [
                        Stack(clipBehavior: Clip.none, children: [
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 250),
                            width: 46,
                            height: 46,
                            decoration: BoxDecoration(color: done.contains(id) ? color : color.withValues(alpha: 0.15), shape: BoxShape.circle),
                            child: Icon(icon, color: done.contains(id) ? Colors.white : color, size: 24),
                          ),
                          if (done.contains(id))
                            const PositionedDirectional(end: -6, top: -6, child: Pop(child: Icon(Icons.star_rounded, color: Color(0xFFF2B01E), size: 22))),
                          // A little burst of stars the moment a deed is ticked.
                          Celebration(trigger: done.contains(id) ? 1 : 0, count: 10, spread: 52),
                        ]),
                        const SizedBox(height: 6),
                        // Same label box on every tile, so the grid stays even at any text size.
                        SizedBox(
                          height: MediaQuery.textScalerOf(context).scale(12.5) * 1.35 * 2 + 2,
                          child: Center(child: Text(label, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5, height: 1.35, color: C.text))),
                        ),
                      ]),
                    ),
                  ),
                ),
              ),
          ]);
        }),
        const SizedBox(height: S.md),
        Row(children: [
          Text('أيامي المشمسة:', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: C.muted)),
          const SizedBox(width: S.sm),
          for (final d in week)
            Expanded(
              child: Column(children: [
                Icon(sunny.contains(dateKey(d)) ? Icons.wb_sunny_rounded : Icons.wb_sunny_outlined, size: 22, color: sunny.contains(dateKey(d)) ? const Color(0xFFF2A14A) : C.border),
                Text(dayNames[d.weekday - 1], style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: dateKey(d) == dateKey() ? C.primary : C.muted)),
              ]),
            ),
        ]),
      ]),
    );
  }
}

class _DuaOfDay extends StatelessWidget {
  final Map dua;
  final bool learnt;
  final VoidCallback onLearn;
  const _DuaOfDay({required this.dua, required this.learnt, required this.onLearn});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(S.lg),
        decoration: BoxDecoration(
          color: C.card,
          borderRadius: BorderRadius.circular(R.xl),
          border: Border.all(color: const Color(0xFFF2A14A), width: 2),
          boxShadow: cardShadow,
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Text('${dua['emoji'] ?? '🤲'}', style: const TextStyle(fontSize: 30)),
            const SizedBox(width: S.sm),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('دعاء اليوم', style: TextStyle(color: kidInk(const Color(0xFFD9692E)), fontWeight: FontWeight.w900, fontSize: 13)),
                Text('${dua['title'] ?? ''}', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18, color: C.text)),
              ]),
            ),
          ]),
          const SizedBox(height: S.sm),
          Text('${dua['text'] ?? ''}', textAlign: TextAlign.center, style: serifStyle.copyWith(fontSize: 22, height: 1.9)),
          if ('${dua['meaning'] ?? ''}'.isNotEmpty) ...[
            const SizedBox(height: S.xs),
            Text('${dua['meaning']}', textAlign: TextAlign.center, style: TextStyle(fontSize: 14, height: 1.7, color: C.muted)),
          ],
          const SizedBox(height: S.md),
          learnt
              ? Container(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(color: C.doneTint, borderRadius: BorderRadius.circular(18)),
                  child: const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Icon(Icons.star_rounded, color: Color(0xFFF2B01E)),
                    SizedBox(width: 6),
                    Text('حفظتَه، أحسنت!', style: TextStyle(fontWeight: FontWeight.w900, color: Color(0xFF237A57), fontSize: 15.5)),
                  ]),
                )
              : KidButton('حفظتُه! أعطني نجمة', icon: Icons.star_rounded, onTap: onLearn),
        ]),
      );
}

/// Two columns of hub tiles; tiles in a row share one height.
class _Grid extends StatelessWidget {
  final List<Widget> children;
  const _Grid({required this.children});
  @override
  Widget build(BuildContext context) {
    const gap = S.md;
    return Column(children: [
      for (var r = 0; r < children.length; r += 2) ...[
        if (r > 0) const SizedBox(height: gap),
        IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Expanded(child: children[r]),
            if (r + 1 < children.length) ...[const SizedBox(width: gap), Expanded(child: children[r + 1])],
          ]),
        ),
      ],
    ]);
  }
}

class _HubTile extends StatelessWidget {
  final _Section section;
  final String? badge;
  final VoidCallback onTap;
  const _HubTile({required this.section, this.badge, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = section.colors;
    return PressScale(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.fromLTRB(S.md, S.md, S.md, S.md),
        decoration: BoxDecoration(
          gradient: LinearGradient(colors: kidGrad(c), begin: Alignment.topRight, end: Alignment.bottomLeft),
          borderRadius: BorderRadius.circular(24),
          boxShadow: [BoxShadow(color: c.last.withValues(alpha: 0.35), blurRadius: 12, offset: const Offset(0, 6))],
        ),
        child: Stack(clipBehavior: Clip.none, children: [
          PositionedDirectional(end: -14, bottom: -16, child: Icon(section.icon, size: 74, color: Colors.white.withValues(alpha: 0.14))),
          Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            // Each icon bobs on its own beat, so the grid feels alive.
            Float(
              distance: 4,
              ms: 2600 + _sections.indexOf(section) * 260,
              delayMs: _sections.indexOf(section) * 180,
              child: Container(
                width: 52,
                height: 52,
                decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle, boxShadow: [BoxShadow(color: Color(0x22000000), blurRadius: 6, offset: Offset(0, 3))]),
                child: Icon(section.icon, color: c.first, size: 28),
              ),
            ),
            const SizedBox(height: S.sm),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: Text(section.title, maxLines: 1, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 18, height: 1.35)),
            ),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: Text(section.sub, maxLines: 1, style: TextStyle(color: Colors.white, fontSize: 12.5, height: 1.5)),
            ),
            if (badge != null) ...[
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.18), borderRadius: BorderRadius.circular(99)),
                child: Text(badge!, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 12)),
              ),
            ],
          ]),
        ]),
      ),
    );
  }
}

/// One section of the children's corner: du'as, manners, surahs, the pillars, or the quiz.
class KidsSectionScreen extends StatefulWidget {
  final String section, title;
  final List<Color> colors;
  final Map data;
  const KidsSectionScreen({super.key, required this.section, required this.title, required this.colors, required this.data});
  @override
  State<KidsSectionScreen> createState() => _KidsSectionScreenState();
}

class _KidsSectionScreenState extends State<KidsSectionScreen> {
  Map? quran;
  Set<String> stars = {};

  // Quiz state.
  List<int> order = [];
  int qi = 0, score = 0;
  int? picked;

  Map get d => widget.data;

  @override
  void initState() {
    super.initState();
    Store.get<List>('kidsStars', []).then((v) => mounted ? setState(() => stars = {for (final x in v) '$x'}) : null);
    if (widget.section == 'surahs') Repo.load('quran').then((v) => mounted ? setState(() => quran = v as Map) : null);
    _newQuiz();
  }

  void _newQuiz() {
    final n = ((d['quiz'] as List?) ?? const []).length;
    order = List.generate(n, (i) => i)..shuffle(Random());
    if (order.length > 10) order = order.sublist(0, 10);
    qi = 0;
    score = 0;
    picked = null;
  }

  Future<void> _star(String id, String what) async {
    final on = !stars.contains(id);
    if (on) HapticFeedback.mediumImpact();
    setState(() => on ? stars.add(id) : stars.remove(id));
    await Store.set('kidsStars', stars.toList());
    if (on && mounted) {
      final n = stars.where((x) => x.startsWith(id.split(':').first)).length;
      await celebrate(context, title: 'أحسنت! نجمة جديدة', message: '$what\nعندك الآن ${arCount(n, const Noun('نجمة', 'نجمتان', 'نجوم', 'نجمة'))} في «${widget.title}».');
    }
  }

  Color _tint(int i) => kidTints[i % kidTints.length];

  @override
  Widget build(BuildContext context) {
    List<Map> listOf(String k) => ((d[k] as List?) ?? const []).cast<Map>();
    return AppPage(title: widget.title, children: [
      ...switch (widget.section) {
        'adab' => _adab(listOf('adab')),
        'surahs' => _surahs(listOf('surahs')),
        'pillars' => _pillars(listOf('pillars')),
        'quiz' => _quiz(listOf('quiz')),
        _ => _duas(listOf('duas')),
      },
    ]);
  }

  Widget _starButton(String id, String what) {
    final on = stars.contains(id);
    return Semantics(
      button: true,
      label: on ? 'حفظتُه' : 'حفظتُه؟ خذ نجمة',
      child: PressScale(
        onTap: () => _star(id, what),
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
            Text(on ? 'حفظتُه' : 'نجمة؟', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5, color: on ? const Color(0xFF9C6A22) : C.muted)),
          ]),
        ),
      ),
    );
  }

  Widget _emoji(String e, Color c) => Container(
        width: 52,
        height: 52,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: c.withValues(alpha: C.dark ? 0.25 : 0.14), shape: BoxShape.circle, border: Border.all(color: c.withValues(alpha: 0.35), width: 2)),
        child: Text(e, style: const TextStyle(fontSize: 26)),
      );

  /// A friendly card with a coloured top band, used for du'as and manners.
  Widget _kidCard({required Color color, required Widget child}) => Container(
        decoration: BoxDecoration(color: C.card, borderRadius: BorderRadius.circular(22), boxShadow: cardShadow),
        clipBehavior: Clip.antiAlias,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Container(height: 6, color: color),
          Padding(padding: const EdgeInsets.fromLTRB(S.md, S.md, S.md, S.md), child: child),
        ]),
      );

  List<Widget> _intro(String text) => [KidsHello(text)];

  List<Widget> _duas(List<Map> list) => [
        ..._intro('اقرأ الدعاء مع ماما أو بابا، وحين تحفظه اضغط النجمة ⭐'),
        for (final (i, x) in list.indexed)
          _kidCard(
            color: _tint(i),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                _emoji('${x['emoji'] ?? '🤲'}', _tint(i)),
                const SizedBox(width: S.sm),
                Expanded(child: Text('${x['title'] ?? ''}', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 17, color: _tint(i)))),
                const SizedBox(width: S.xs),
                _starButton('dua:${x['id']}', 'حفظتَ دعاء «${x['title']}».'),
              ]),
              const SizedBox(height: S.sm),
              Text('${x['text'] ?? ''}', textAlign: TextAlign.center, style: _isAyah('${x['text']}') ? quranStyle.copyWith(fontSize: 22) : serifStyle.copyWith(fontSize: 23, height: 1.9)),
              if ((x['meaning'] ?? '').toString().isNotEmpty)
                Container(
                  margin: const EdgeInsets.only(top: S.sm),
                  padding: const EdgeInsets.all(S.md),
                  decoration: BoxDecoration(color: _tint(i).withValues(alpha: C.dark ? 0.16 : 0.07), borderRadius: BorderRadius.circular(16)),
                  child: Text('معناه: ${x['meaning']}', style: TextStyle(fontSize: 14.5, height: 1.75, color: C.text)),
                ),
              if ((x['source'] ?? '').toString().isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text('${x['source']}', style: mutedStyle.copyWith(fontSize: 11.5))),
            ]),
          ),
      ];

  List<Widget> _adab(List<Map> list) => [
        ..._intro('المسلم الصغير مؤدّب ولطيف. اقرأ الأدب، وطبّقه اليوم، ثم خذ نجمتك ⭐'),
        for (final (i, x) in list.indexed)
          _kidCard(
            color: _tint(i),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                _emoji('${x['emoji'] ?? '🌟'}', _tint(i)),
                const SizedBox(width: S.sm),
                Expanded(child: Text('${x['title'] ?? ''}', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 17, color: _tint(i)))),
                const SizedBox(width: S.xs),
                _starButton('adab:${x['id']}', 'تعلّمتَ أدب «${x['title']}».'),
              ]),
              Padding(padding: const EdgeInsets.only(top: S.sm), child: Text('${x['body'] ?? ''}', style: bodyStyle.copyWith(fontSize: 15.5, height: 1.8))),
              if ((x['evidence'] ?? '').toString().isNotEmpty)
                Container(
                  margin: const EdgeInsets.only(top: S.sm),
                  padding: const EdgeInsets.all(S.md),
                  decoration: BoxDecoration(color: C.goldSoft, borderRadius: BorderRadius.circular(16)),
                  child: Text('${x['evidence']}', style: TextStyle(fontSize: 13.5, height: 1.75, color: C.text)),
                ),
            ]),
          ),
      ];

  List<Widget> _surahs(List<Map> list) {
    final info = ((quran?['surahs'] as List?) ?? const []).cast<Map>();
    Map? of(Object? n) => info.where((s) => '${s['n']}' == '$n').firstOrNull;
    return [
      ..._intro('ابدأ بهذه السور القصيرة، سورةً سورة، واقرأها في صلاتك. اضغط السورة لتقرأها من المصحف، أو السمّاعة لتحفظها مع المعلّم.'),
      for (final (i, x) in list.indexed)
        PressScale(
          onTap: of(x['s']) == null ? null : () => go(context, MushafScreen(page: of(x['s'])!['page'])),
          child: Container(
            padding: const EdgeInsetsDirectional.fromSTEB(S.md, S.md, S.sm, S.md),
            decoration: BoxDecoration(color: C.card, borderRadius: BorderRadius.circular(22), boxShadow: cardShadow),
            child: Row(children: [
              Container(
                width: 50,
                height: 50,
                alignment: Alignment.center,
                decoration: BoxDecoration(gradient: LinearGradient(colors: [kidFace(_tint(i)), Color.lerp(kidFace(_tint(i)), Colors.black, 0.2)!]), borderRadius: BorderRadius.circular(16)),
                child: Text(toAr(i + 1), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 19)),
              ),
              const SizedBox(width: S.md),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('سورة ${surahName(x['s'])}', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 17, color: C.text)),
                  if ((x['why'] ?? '').toString().isNotEmpty) Text('${x['why']}', style: TextStyle(fontSize: 13.5, height: 1.6, color: C.text)),
                  if (of(x['s']) != null && of(x['s'])!['ayahs'] != null) Text('${arCount((of(x['s'])!['ayahs'] as num).toInt(), ayahsN)}، اضغط لتقرأها', style: mutedStyle.copyWith(fontSize: 12)),
                ]),
              ),
              IconButton(
                tooltip: 'احفظ مع المعلّم',
                onPressed: () => go(context, KidsTeacherScreen(surah: (x['s'] as num).toInt())),
                icon: const Icon(Icons.headphones_rounded, color: Color(0xFF2E9C9A)),
              ),
              _starButton('surah:${x['s']}', 'حفظتَ سورة ${surahName(x['s'])}.'),
            ]),
          ),
        ),
    ];
  }

  List<Widget> _pillars(List<Map> list) {
    Widget card(int i, Map x, Color c) => Container(
          padding: const EdgeInsets.all(S.md),
          decoration: BoxDecoration(color: C.card, borderRadius: BorderRadius.circular(22), boxShadow: cardShadow, border: BorderDirectional(start: BorderSide(color: c, width: 5))),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(
              width: 38,
              height: 38,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: c, shape: BoxShape.circle),
              child: Text(toAr(i + 1), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 17)),
            ),
            const SizedBox(width: S.md),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${x['title'] ?? ''}', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 17, color: kidInk(c))),
                const SizedBox(height: 2),
                Text('${x['body'] ?? ''}', style: TextStyle(fontSize: 15, height: 1.8, color: C.text)),
              ]),
            ),
          ]),
        );
    // Each pillar says whether it belongs to Islam (5) or iman (6).
    final islam = list.where((x) => x['group'] == 'islam').toList(), iman = list.where((x) => x['group'] == 'iman').toList();
    if (islam.isNotEmpty && iman.isNotEmpty) {
      return [
        ..._intro('ديننا مبنيّ على أركان مثل البيت القوي. هيا نتعرّف عليها، ثم العب «أركان الإيمان بالترتيب» في الألعاب!'),
        const SectionTitle('أركان الإسلام الخمسة'),
        for (final (i, x) in islam.indexed) card(i, x, const Color(0xFF3FA37A)),
        const SectionTitle('أركان الإيمان الستة'),
        for (final (i, x) in iman.indexed) card(i, x, const Color(0xFF3A86A8)),
      ];
    }
    return [for (final (i, x) in list.indexed) card(i, x, _tint(i))];
  }

  Future<void> _quizDone() async {
    final stars = score == order.length ? 3 : (score >= order.length * 0.7 ? 2 : (score >= order.length / 2 ? 1 : 0));
    if (stars > 0) {
      final m = await kidsGameStars();
      if ((m['quiz'] ?? 0) < stars) {
        m['quiz'] = stars;
        await Store.set('kidsGameStars', m);
      }
      if (!mounted) return;
      await celebrate(context, title: stars == 3 ? 'ممتاز! العلامة الكاملة' : 'أحسنت!', message: 'أجبتَ ${toAr(score)} من ${toAr(order.length)} إجابات صحيحة.', stars: stars);
    }
  }

  List<Widget> _quiz(List<Map> list) {
    if (order.isEmpty) return [Text('لا أسئلة', style: mutedStyle)];
    if (qi >= order.length) {
      final full = score == order.length;
      final good = score >= order.length / 2;
      return [
        AppCard(
          padding: const EdgeInsets.all(S.xl),
          child: Column(children: [
            Noor(size: 96, mood: good ? NoorMood.cheer : NoorMood.think),
            const SizedBox(height: S.sm),
            Text('${toAr(score)} من ${toAr(order.length)}', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 28, color: C.primary)),
            const SizedBox(height: S.xs),
            Text(full ? 'ممتاز! ما شاء الله تبارك الله' : (good ? 'أحسنت! واصل التعلم' : 'لا بأس، حاول مرة أخرى وستتحسن'), textAlign: TextAlign.center, style: bodyStyle.copyWith(color: C.text)),
            const SizedBox(height: S.lg),
            KidButton('مسابقة جديدة', icon: Icons.replay_rounded, color: widget.colors.first, onTap: () => setState(_newQuiz)),
          ]),
        ),
      ];
    }
    final q = list[order[qi]];
    final options = ((q['options'] as List?) ?? const []).map((e) => '$e').toList();
    final answer = (q['answer'] as num?)?.toInt() ?? 0;
    return [
      Row(children: [
        Text('السؤال ${toAr(qi + 1)} من ${toAr(order.length)}', style: TextStyle(fontWeight: FontWeight.w800, color: C.muted)),
        const Spacer(),
        const Icon(Icons.star_rounded, color: Color(0xFFF2B01E), size: 22),
        const SizedBox(width: 2),
        Text(toAr(score), style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16, color: C.gold)),
      ]),
      ClipRRect(
        borderRadius: BorderRadius.circular(99),
        child: LinearProgressIndicator(value: qi / order.length, minHeight: 10, backgroundColor: C.border, color: widget.colors.first),
      ),
      Container(
        padding: const EdgeInsets.all(S.lg),
        decoration: BoxDecoration(gradient: LinearGradient(colors: kidGrad(widget.colors), begin: Alignment.topRight, end: Alignment.bottomLeft), borderRadius: BorderRadius.circular(R.lg), boxShadow: raisedShadow),
        child: Text('${q['q'] ?? ''}', textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 19, height: 1.7, color: Colors.white)),
      ),
      for (final (k, o) in options.indexed)
        PressScale(
          onTap: picked != null
              ? null
              : () {
                  k == answer ? HapticFeedback.mediumImpact() : HapticFeedback.heavyImpact();
                  setState(() {
                    picked = k;
                    if (k == answer) score++;
                  });
                },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            padding: const EdgeInsets.symmetric(horizontal: S.md, vertical: 14),
            decoration: BoxDecoration(
              color: picked == null ? C.card : (k == answer ? C.doneTint : (k == picked ? C.roseSoft : C.card)),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: picked == null ? C.border : (k == answer ? const Color(0xFF3FA37A) : (k == picked ? C.rose : C.border)), width: 2),
              boxShadow: cardShadow,
            ),
            child: Row(children: [
              Container(
                width: 32,
                height: 32,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: _tint(k), shape: BoxShape.circle),
                child: Text(const ['أ', 'ب', 'ج', 'د'][k % 4], style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900)),
              ),
              const SizedBox(width: S.md),
              Expanded(child: Text(o, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16.5, color: C.text))),
              if (picked != null && k == answer) const Icon(Icons.check_circle_rounded, color: Color(0xFF3FA37A), size: 28),
              if (picked == k && k != answer) Icon(Icons.cancel_rounded, color: C.rose, size: 28),
            ]),
          ),
        ),
      if (picked != null) ...[
        if ((q['explain'] ?? '').toString().isNotEmpty)
          Container(
            padding: const EdgeInsets.all(S.md),
            decoration: BoxDecoration(color: C.goldSoft, borderRadius: BorderRadius.circular(R.md)),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Noor(size: 44, mood: picked == answer ? NoorMood.cheer : NoorMood.think),
              const SizedBox(width: S.sm),
              Expanded(child: Text('${picked == answer ? 'أحسنت! ' : ''}${q['explain']}', style: TextStyle(fontSize: 14.5, height: 1.75, color: C.text))),
            ]),
          ),
        KidButton(qi == order.length - 1 ? 'النتيجة' : 'السؤال التالي', icon: Icons.arrow_forward_rounded, iconEnd: true, color: widget.colors.first, onTap: () {
          setState(() {
            qi++;
            picked = null;
          });
          if (qi >= order.length) _quizDone();
        }),
      ],
    ];
  }
}

/// Ayat copied from the Mushaf data carry Uthmani marks that need the Quran font.
bool _isAyah(String t) => t.contains('﴿') || t.contains('ٱ') || RegExp('[ۖ-ۭ]').hasMatch(t);
