import 'dart:math' as math;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../data/repo.dart';
import '../routes.dart';
import '../services/store.dart';
import '../services/story_audio.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../widgets/kids_ui.dart';
import '../widgets/motion.dart';
import '../widgets/story_listen.dart';
import '../widgets/ui.dart';
import 'prophets.dart' show surahName;

/// «حكايات للأطفال»: short stories of the prophets, the Qur'an, the seerah and the Companions,
/// retold for children from the app's verified data (assets/data/kids_stories.json). Each story
/// ends with a lesson and a question; answering it earns a star (`story:<id>` in Store `kidsStars`).

const storyIcons = <String, IconData>{
  'boat': Icons.sailing_rounded,
  'fire': Icons.local_fire_department_rounded,
  'star': Icons.star_rounded,
  'water': Icons.water_rounded,
  'fish': Icons.set_meal_rounded,
  'ant': Icons.emoji_nature_rounded,
  'mountain': Icons.landscape_rounded,
  'cave': Icons.terrain_rounded,
  'elephant': Icons.pets_rounded,
  'tree': Icons.park_rounded,
  'kaaba': Icons.mosque_rounded,
  'moon': Icons.nightlight_round,
  'sun': Icons.wb_sunny_rounded,
  'heart': Icons.favorite_rounded,
  'book': Icons.menu_book_rounded,
  'mosque': Icons.mosque_rounded,
  'camel': Icons.wb_twilight_rounded,
  'bird': Icons.flutter_dash_rounded,
  'key': Icons.key_rounded,
  'sparkles': Icons.auto_awesome_rounded,
};

const storyColors = <String, List<Color>>{
  'blue': [Color(0xFF3A86A8), Color(0xFF1F5F7D)],
  'green': [Color(0xFF3FA37A), Color(0xFF237A57)],
  'orange': [Color(0xFFF2A14A), Color(0xFFD9692E)],
  'purple': [Color(0xFF8E6BC4), Color(0xFF5E4290)],
  'teal': [Color(0xFF4F9D9A), Color(0xFF2E6E6B)],
  'rose': [Color(0xFFD45D79), Color(0xFF9E3552)],
  'gold': [Color(0xFFE0A93A), Color(0xFFB57A1E)],
  'indigo': [Color(0xFF5468C4), Color(0xFF33429A)],
};

List<Color> _colorsOf(Map s) => storyColors['${s['color']}'] ?? kidColors;
IconData _iconOf(Map s) => storyIcons['${s['icon']}'] ?? Icons.auto_stories_rounded;

class KidsStoriesScreen extends StatefulWidget {
  const KidsStoriesScreen({super.key});
  @override
  State<KidsStoriesScreen> createState() => _KidsStoriesScreenState();
}

class _KidsStoriesScreenState extends State<KidsStoriesScreen> {
  Map? data;
  Set<String> stars = {};
  bool failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final v = await Future.wait([Repo.load('kids_stories'), Store.get<List>('kidsStars', [])]);
      if (!mounted) return;
      setState(() {
        data = v[0] as Map;
        stars = {for (final x in v[1] as List) '$x'};
      });
    } catch (_) {
      if (mounted) setState(() => failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (failed) return const AppPage(title: 'حكايات للأطفال', children: [KidsHello('الحكايات في الطريق إليك… جرّب لاحقًا إن شاء الله.', mood: NoorMood.think)]);
    final d = data;
    if (d == null) return const LoadingPage(title: 'حكايات للأطفال');
    final list = ((d['stories'] as List?) ?? const []).cast<Map>();
    final read = list.where((s) => stars.contains('story:${s['id']}')).length;
    return AppPage(title: 'حكايات للأطفال', children: [
      KidsHello('${d['intro'] ?? 'اقرأ مع طفلك، ثم اسأله السؤال في آخر الحكاية.'}\nقرأتَ ${toAr(read)} من ${toAr(list.length)} حكاية.'),
      for (final s in list)
        KidsTile(
          title: '${s['title'] ?? ''}',
          sub: '${s['hero'] ?? ''}',
          icon: _iconOf(s),
          colors: _colorsOf(s),
          badge: stars.contains('story:${s['id']}') ? 'قرأتُها ⭐' : arCount(((s['pages'] as List?) ?? const []).length, const Noun('صفحة', 'صفحتان', 'صفحات', 'صفحة')),
          onTap: () async {
            await go(context, StoryReader(story: s));
            final v = await Store.get<List>('kidsStars', []);
            if (mounted) setState(() => stars = {for (final x in v) '$x'});
          },
        ),
    ]);
  }
}

/// Reads one story page by page, then shows its ayah, lesson and question.
class StoryReader extends StatefulWidget {
  final Map story;
  const StoryReader({super.key, required this.story});
  @override
  State<StoryReader> createState() => _StoryReaderState();
}

class _StoryReaderState extends State<StoryReader> {
  final pc = PageController();
  int page = 0;
  int? picked;
  bool solved = false;

  List<String> get pages => ((widget.story['pages'] as List?) ?? const []).map((e) => '$e').toList();

  @override
  void dispose() {
    pc.dispose();
    super.dispose();
  }

  void _goTo(int p) => pc.animateToPage(p, duration: const Duration(milliseconds: 380), curve: Curves.easeOutCubic);

  Future<void> _answer(int i, int right) async {
    if (solved) return;
    setState(() => picked = i);
    if (i != right) {
      HapticFeedback.heavyImpact();
      return;
    }
    setState(() => solved = true);
    final id = 'story:${widget.story['id']}';
    final list = [for (final x in await Store.get<List>('kidsStars', [])) '$x'];
    final fresh = !list.contains(id);
    if (fresh) await Store.set('kidsStars', [...list, id]);
    if (!mounted) return;
    await celebrate(context, title: 'إجابة صحيحة!', message: fresh ? 'أخذتَ نجمة جديدة على حكاية «${widget.story['title']}».' : 'أحسنت، أنت تتذكّر الحكاية جيدًا.', stars: 1);
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.story;
    final colors = _colorsOf(s);
    final total = pages.length + 1;
    final tint = Color.alphaBlend(colors.first.withValues(alpha: C.dark ? 0.16 : 0.09), C.bg);
    return Scaffold(
      backgroundColor: tint,
      appBar: AppBar(title: Text('${s['title'] ?? ''}'), backgroundColor: tint),
      body: Column(children: [
        Expanded(
          child: PageView.builder(
            controller: pc,
            itemCount: total,
            onPageChanged: (p) => setState(() => page = p),
            itemBuilder: (_, i) => i < pages.length ? _page(i, colors) : _end(colors),
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(S.lg, S.sm, S.lg, S.md),
            child: Row(children: [
              SizedBox(
                width: 56,
                child: page > 0 ? IconButton.filledTonal(tooltip: 'السابقة', onPressed: () => _goTo(page - 1), icon: const Icon(Icons.arrow_back_rounded)) : null,
              ),
              Expanded(
                child: Wrap(alignment: WrapAlignment.center, spacing: 5, runSpacing: 5, children: [
                  for (var i = 0; i < total; i++)
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 250),
                      width: i == page ? 22 : 9,
                      height: 9,
                      decoration: BoxDecoration(color: i == page ? colors.first : colors.first.withValues(alpha: 0.25), borderRadius: BorderRadius.circular(99)),
                    ),
                ]),
              ),
              SizedBox(
                width: 56,
                child: page < total - 1 ? IconButton.filled(style: IconButton.styleFrom(backgroundColor: colors.first), tooltip: 'التالية', onPressed: () => _goTo(page + 1), icon: const Icon(Icons.arrow_forward_rounded)) : null,
              ),
            ]),
          ),
        ),
      ]),
    );
  }

  Widget _page(int i, List<Color> colors) => ListView(
        padding: const EdgeInsets.fromLTRB(S.lg, S.md, S.lg, S.lg),
        children: [
          Center(child: _Art(icon: _iconOf(widget.story), colors: colors, seed: i)),
          const SizedBox(height: S.lg),
          Container(
            padding: const EdgeInsets.all(S.lg),
            decoration: BoxDecoration(color: C.card, borderRadius: BorderRadius.circular(R.lg), boxShadow: cardShadow),
            child: Text(pages[i], style: TextStyle(fontSize: 20, height: 1.95, fontWeight: FontWeight.w600, color: C.text)),
          ),
          const SizedBox(height: S.sm),
          Text('صفحة ${toAr(i + 1)} من ${toAr(pages.length)}', textAlign: TextAlign.center, style: mutedStyle),
        ],
      );

  Widget _end(List<Color> colors) {
    final s = widget.story;
    final ayah = s['ayah'] as Map?;
    final q = s['question'] as Map?;
    final options = ((q?['options'] as List?) ?? const []).map((e) => '$e').toList();
    final right = (q?['answer'] as num?)?.toInt() ?? 0;
    return ListView(padding: const EdgeInsets.fromLTRB(S.lg, S.md, S.lg, S.lg), children: [
      if (ayah != null && '${ayah['text'] ?? ''}'.isNotEmpty) ...[
        Container(
          padding: const EdgeInsets.fromLTRB(S.lg, S.md, S.lg, S.md),
          decoration: BoxDecoration(gradient: LinearGradient(colors: kidGrad(colors), begin: Alignment.topRight, end: Alignment.bottomLeft), borderRadius: BorderRadius.circular(R.lg), boxShadow: raisedShadow),
          child: Column(children: [
            const Text('قال الله تعالى', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
            const SizedBox(height: S.xs),
            Text('﴿${'${ayah['text']}'.replaceFirst(RegExp(r'^۞\s*'), '')}﴾', textAlign: TextAlign.center, style: quranStyle.copyWith(color: Colors.white, fontSize: 21, height: 1.9)),
            const SizedBox(height: S.xs),
            Text('سورة ${surahName(ayah['s'])}، الآية ${toAr((ayah['a'] as num?)?.toInt() ?? 0)}', style: const TextStyle(color: Colors.white, fontSize: 12.5)),
          ]),
        ),
        const SizedBox(height: S.md),
      ],
      Container(
        padding: const EdgeInsets.all(S.md),
        decoration: BoxDecoration(color: C.goldSoft, borderRadius: BorderRadius.circular(R.lg)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Noor(size: 50),
          const SizedBox(width: S.sm),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('ماذا نتعلّم؟', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 17, color: C.text)),
              const SizedBox(height: 2),
              Text('${s['lesson'] ?? ''}', style: TextStyle(fontSize: 16, height: 1.8, color: C.text)),
            ]),
          ),
        ]),
      ),
      if (q != null && options.isNotEmpty) ...[
        const SizedBox(height: S.lg),
        Text('${q['q'] ?? ''}', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18, height: 1.6, color: C.text)),
        const SizedBox(height: S.sm),
        for (final (i, o) in options.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: S.sm),
            child: PressScale(
              onTap: solved ? null : () => _answer(i, right),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                padding: const EdgeInsets.symmetric(horizontal: S.md, vertical: 14),
                decoration: BoxDecoration(
                  color: solved && i == right ? C.doneTint : (picked == i && i != right ? C.roseSoft : C.card),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: solved && i == right ? const Color(0xFF3FA37A) : (picked == i && i != right ? C.rose : C.border), width: 2),
                ),
                child: Row(children: [
                  Container(
                    width: 30,
                    height: 30,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: kidTints[i % kidTints.length], shape: BoxShape.circle),
                    child: Text(const ['أ', 'ب', 'ج'][i % 3], style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900)),
                  ),
                  const SizedBox(width: S.md),
                  Expanded(child: Text(o, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16, color: C.text))),
                  if (solved && i == right) const Icon(Icons.check_circle_rounded, color: Color(0xFF3FA37A)),
                  if (!solved && picked == i && i != right) Icon(Icons.replay_rounded, color: C.rose),
                ]),
              ),
            ),
          ),
        if (picked != null && !solved) Text('ليست هذه، حاول مرة أخرى 💪', style: TextStyle(color: C.rose, fontWeight: FontWeight.w700)),
      ],
      // v1.62.1: the prophets' and the Qur'an's stories told aloud, to hear together.
      const SizedBox(height: S.md),
      StoryListen(key: ValueKey('kids-${s['id']}'), title: 'اسمع الحكاية كاملة مع أهلك', load: () => StoryAudio.kidsStory('${s['id']}')),
      if ('${s['source'] ?? ''}'.isNotEmpty) ...[
        const SizedBox(height: S.md),
        Text('للوالدين: ${s['source']}', style: mutedStyle.copyWith(fontSize: 12)),
      ],
    ]);
  }
}

/// The story's «picture»: a big gradient disc with its icon, gentle stars and a floating motion.
class _Art extends StatelessWidget {
  final IconData icon;
  final List<Color> colors;
  final int seed;
  const _Art({required this.icon, required this.colors, required this.seed});
  @override
  Widget build(BuildContext context) {
    final r = math.Random(seed * 7 + 3);
    return SizedBox(
      width: 190,
      height: 170,
      child: Stack(alignment: Alignment.center, children: [
        Container(
          width: 150,
          height: 150,
          decoration: BoxDecoration(
            gradient: LinearGradient(colors: kidGrad(colors), begin: Alignment.topRight, end: Alignment.bottomLeft),
            shape: BoxShape.circle,
            boxShadow: [BoxShadow(color: colors.last.withValues(alpha: 0.4), blurRadius: 24, offset: const Offset(0, 10))],
          ),
          child: ClipOval(child: CustomPaint(painter: StarPattern(Colors.white.withValues(alpha: 0.12), step: 34, radius: 9))),
        ),
        Float(distance: 6, child: Icon(icon, size: 78, color: Colors.white)),
        for (var k = 0; k < 4; k++)
          Positioned(
            left: r.nextDouble() * 170,
            top: r.nextDouble() * 150,
            child: Pulse(scale: 1.25, child: Icon(Icons.star_rounded, size: 12 + r.nextDouble() * 10, color: const Color(0xFFF2B01E).withValues(alpha: 0.85))),
          ),
      ]),
    );
  }
}
