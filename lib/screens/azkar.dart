import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../data/repo.dart';
import '../routes.dart';
import '../services/review.dart';
import '../services/store.dart';
import '../services/tracker.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../widgets/ui.dart';
import '../widgets/motion.dart';
import '../widgets/share_card.dart';
import 'hisn.dart';
import 'search.dart';
import 'tasbih.dart';

/// Adhkar tab: morning/evening cards, the other collections, and Hisn al-Muslim.
/// Gradients for the adhkar categories, in a fixed order.
const _tileColors = [
  [Color(0xFF557A2E), Color(0xFF2E4A17)],
  [Color(0xFF2B3A6B), Color(0xFF0B1226)],
  [Color(0xFF3A86A8), Color(0xFF1F4F68)],
  [Color(0xFF7BA05B), Color(0xFF4E7536)],
  [Color(0xFF7A4E9C), Color(0xFF4A2C66)],
  [Color(0xFFC2703D), Color(0xFF8A4420)],
];

class AzkarScreen extends StatefulWidget {
  const AzkarScreen({super.key});
  @override
  State<AzkarScreen> createState() => _AzkarScreenState();
}

class _AzkarScreenState extends State<AzkarScreen> {
  List<dynamic> cats = [];

  @override
  void initState() {
    super.initState();
    Repo.azkar().then((c) => mounted ? setState(() => cats = c) : null);
  }

  @override
  Widget build(BuildContext context) {
    final morning = cats.where((c) => c['id'] == 'morning').firstOrNull;
    final evening = cats.where((c) => c['id'] == 'evening').firstOrNull;
    final rest = cats.where((c) => c['id'] != 'morning' && c['id'] != 'evening').toList();
    return Scaffold(
      appBar: AppBar(title: const Text('الأذكار')),
      body: ListView(padding: const EdgeInsets.fromLTRB(S.lg, S.sm, S.lg, 40), children: [
        GestureDetector(
          onTap: () => go(context, const UniversalSearchScreen(group: SearchGroup.duas)),
          child: Container(
            margin: const EdgeInsets.only(bottom: S.md),
            padding: const EdgeInsets.symmetric(horizontal: S.md, vertical: 12),
            decoration: BoxDecoration(color: C.card, borderRadius: BorderRadius.circular(R.md), border: Border.all(color: C.border)),
            child: Row(children: [Icon(Icons.search_rounded, color: C.muted), SizedBox(width: 8), Text('ابحث في الأذكار والأدعية…', style: mutedStyle)]),
          ),
        ),
        if (morning != null && evening != null)
          Row(children: [
            Expanded(child: _BigCard(cat: morning, colors: G.gold, icon: Icons.wb_sunny_rounded)),
            const SizedBox(width: S.sm),
            Expanded(child: _BigCard(cat: evening, colors: G.night, icon: Icons.nightlight_round)),
          ]),
        const SizedBox(height: S.md),
        TileGrid(limit: 9, id: 'azkar-cats', [
          for (final (i, c) in rest.indexed) Tile(colors: _tileColors[i % _tileColors.length], icon: iconFor(c['icon']), label: c['title'], onTap: () => go(context, AzkarReader(id: c['id']))),
          Tile(colors: const [Color(0xFFCF7A4E), Color(0xFF9E4826)], icon: Icons.fingerprint_rounded, label: 'المسبحة', onTap: () => go(context, const TasbihScreen())),
          Tile(colors: const [Color(0xFFCF7A4E), Color(0xFF9E4826)], icon: Icons.star_rounded, label: 'المفضلة', onTap: () => go(context, const AzkarFavoritesScreen())),
        ]),
        const SectionTitle('حصن المسلم كاملًا'),
        const SizedBox(height: S.sm),
        AppCard(
          onTap: () => go(context, const HisnScreen()),
          child: Row(children: [
            const Float(distance: 2.5, ms: 2600, child: GradientIcon(Icons.shield_rounded, G.primary, size: 46)),
            const SizedBox(width: S.md),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('حصن المسلم', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 17)),
                Text('أذكار اليوم والليلة وكل المناسبات، مع الاستماع لكل ذكر', style: mutedStyle),
              ]),
            ),
            Icon(Icons.chevron_right_rounded, color: C.muted),
          ]),
        ),
      ]),
    );
  }
}

class _BigCard extends StatelessWidget {
  final dynamic cat;
  final List<Color> colors;
  final IconData icon;
  const _BigCard({required this.cat, required this.colors, required this.icon});
  @override
  Widget build(BuildContext context) {
    final hour = DateTime.now().hour;
    final now = (cat['id'] == 'morning' && hour < 12) || (cat['id'] == 'evening' && hour >= 12);
    return PressScale(
      onTap: () => go(context, AzkarReader(id: cat['id'])),
      haptic: true,
      child: Container(
        height: 130,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(gradient: LinearGradient(colors: colors, begin: Alignment.topRight, end: Alignment.bottomLeft), borderRadius: BorderRadius.circular(R.lg), boxShadow: raisedShadow),
        child: Stack(children: [
          Positioned.fill(child: CustomPaint(painter: StarPattern(Colors.white.withValues(alpha: 0.08), step: 38, radius: 10))),
          if (now) const Shine(everyMs: 4000, opacity: 0.4),
          Padding(
            padding: const EdgeInsets.all(S.lg),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Float(distance: 3, ms: 2800, child: Icon(icon, color: Colors.white, size: 30)),
                const Spacer(),
                if (now)
                  Pulse(
                    scale: 1.08,
                    ms: 1400,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
                      decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.22), borderRadius: BorderRadius.circular(99)),
                      child: const Text('وقتها الآن', style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700)),
                    ),
                  ),
              ]),
              const Spacer(),
              Text(cat['title'], style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 18)),
              Text(arCount((cat['items'] as List).length, dhikrsN), style: const TextStyle(color: C.onFillSoft, fontSize: 12.5)),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// One collection, read dhikr by dhikr with a counter (tap the card to count).
class AzkarReader extends StatefulWidget {
  final String id;
  const AzkarReader({super.key, required this.id});
  @override
  State<AzkarReader> createState() => _AzkarReaderState();
}

class _AzkarReaderState extends State<AzkarReader> {
  dynamic cat;
  List<int> left = [], total = [];
  double font = 21;
  final keys = <GlobalKey>[];

  /// Today's progress in this category survives leaving the screen (Store azkarLeft, today only).
  String get _key => '${dateKey()}|${widget.id}';

  @override
  void initState() {
    super.initState();
    Future.wait([Repo.azkar(), Store.get<Map>('azkarLeft', {}), Store.get<num>('azkarFont', 21)]).then((v) {
      final all = v[0] as List;
      final c = all.firstWhere((x) => x['id'] == widget.id, orElse: () => all.first);
      final counts = [for (final i in c['items']) ((i['count'] ?? 1) as num).toInt()];
      final saved = (v[1] as Map)[_key];
      final restored = saved is List && saved.length == counts.length ? [for (final x in saved) (x as num).toInt()] : counts;
      if (!mounted) return;
      setState(() {
        cat = c;
        total = counts;
        left = [...restored];
        font = (v[2] as num).toDouble();
        keys.addAll([for (final _ in counts) GlobalKey()]);
      });
    });
  }

  Future<void> _save() async {
    final m = Map<String, dynamic>.from(await Store.get<Map>('azkarLeft', {}));
    m.removeWhere((k, _) => !k.startsWith(dateKey()));
    m[_key] = left;
    await Store.set('azkarLeft', m);
  }

  void _tap(int i) {
    if (left[i] == 0) return;
    HapticFeedback.selectionClick();
    setState(() => left[i]--);
    _save();
    if (left[i] > 0) return;
    HapticFeedback.lightImpact();
    if (left.every((x) => x == 0)) {
      _finished();
      return;
    }
    // On to the next dhikr still to say.
    final next = [for (var k = i + 1; k < left.length; k++) k, for (var k = 0; k < i; k++) k].firstWhere((k) => left[k] > 0);
    Future.delayed(const Duration(milliseconds: 350), () {
      final ctx = keys[next].currentContext;
      if (mounted && ctx != null && ctx.mounted) Scrollable.ensureVisible(ctx, alignment: 0.06, duration: const Duration(milliseconds: 450), curve: Curves.easeOutCubic);
    });
  }

  Future<void> _finished() async {
    if (widget.id == 'morning' || widget.id == 'evening') Tracker.setHabit(dateKey(), '${widget.id}Azkar', true);
    HapticFeedback.mediumImpact();
    final again = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: Pop(child: Icon(Icons.verified_rounded, color: C.gold, size: 54)),
        title: Text('أتممت ${cat['title']}', textAlign: TextAlign.center),
        content: const Text('تقبّل الله منك، وجعلها لك حصنًا وأجرًا.', textAlign: TextAlign.center),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('أعِدها من البداية')),
          FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('الحمد لله')),
        ],
      ),
    );
    if (again == true) {
      _reset();
    } else {
      Review.maybeAsk(); // a good moment for the store rating sheet (rare, see Review)
    }
  }

  void _reset() {
    setState(() => left = [...total]);
    _save();
    final ctx = keys.firstOrNull?.currentContext;
    if (ctx != null) Scrollable.ensureVisible(ctx, duration: const Duration(milliseconds: 400));
  }

  void _font(double d) {
    setState(() => font = (font + d).clamp(16.0, 34.0));
    Store.set('azkarFont', font);
  }

  @override
  Widget build(BuildContext context) {
    final c = cat;
    if (c == null) return const LoadingPage();
    final items = c['items'] as List;
    final done = left.where((x) => x == 0).length;
    return AppPage(
      title: c['title'],
      actions: [
        IconButton(tooltip: 'تصغير الخط', onPressed: () => _font(-2), icon: const Icon(Icons.text_decrease_rounded)),
        IconButton(tooltip: 'تكبير الخط', onPressed: () => _font(2), icon: const Icon(Icons.text_increase_rounded)),
        IconButton(tooltip: 'من البداية', onPressed: done == 0 ? null : _reset, icon: const Icon(Icons.restart_alt_rounded)),
      ],
      children: [
        Row(children: [
          Expanded(
            child: TweenAnimationBuilder<double>(
              tween: Tween(end: items.isEmpty ? 0 : done / items.length),
              duration: const Duration(milliseconds: 500),
              curve: Curves.easeOutCubic,
              builder: (_, v, _) => LinearProgressIndicator(value: v, color: C.gold, backgroundColor: C.goldSoft, minHeight: 6, borderRadius: BorderRadius.circular(99)),
            ),
          ),
          const SizedBox(width: S.sm),
          Text('${toAr(done)} من ${toAr(items.length)}', style: mutedStyle.copyWith(fontWeight: FontWeight.w700)),
        ]),
        Text('اضغط على الذكر بعد قوله، وينتقل وحده إلى ما بعده', textAlign: TextAlign.center, style: mutedStyle.copyWith(fontSize: 12)),
        for (var i = 0; i < items.length; i++)
          AnimatedOpacity(
            key: keys[i],
            duration: const Duration(milliseconds: 400),
            opacity: left[i] == 0 ? 0.72 : 1,
            child: AppCard(
              onTap: () => _tap(i),
              color: left[i] == 0 ? C.primarySoft : C.card,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(items[i]['text'], style: serifStyle.copyWith(fontSize: font)),
                if (items[i]['note'] != null) Padding(padding: const EdgeInsets.only(top: 4), child: Text(items[i]['note'], style: mutedStyle)),
                Align(alignment: AlignmentDirectional.centerEnd, child: ShareCardButton(ShareContent(label: c['title'], text: items[i]['text'], source: items[i]['note'] ?? ''))),
                const SizedBox(height: S.sm),
                Row(children: [
                  if (items[i]['fadl'] != null)
                    ActionChip(
                      avatar: Icon(Icons.auto_awesome_rounded, size: 16, color: C.gold),
                      label: const Text('فضل الذكر', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
                      visualDensity: VisualDensity.compact,
                      backgroundColor: C.goldSoft,
                      side: BorderSide.none,
                      shape: const StadiumBorder(),
                      onPressed: () => showFadl(context, items[i]['fadl']),
                    ),
                  const Spacer(),
                  _Counter(left: left[i], total: total[i]),
                ]),
              ]),
            ),
          ),
      ],
    );
  }
}

/// The dhikr's count: a ring that fills with each repetition, «✓» once done.
class _Counter extends StatelessWidget {
  final int left, total;
  const _Counter({required this.left, required this.total});

  @override
  Widget build(BuildContext context) {
    final done = left == 0;
    return SizedBox(
      width: 50,
      height: 50,
      child: Stack(alignment: Alignment.center, children: [
        SizedBox.expand(
          child: TweenAnimationBuilder<double>(
            tween: Tween(end: total == 0 ? 1 : (total - left) / total),
            duration: const Duration(milliseconds: 300),
            builder: (_, v, _) => CircularProgressIndicator(value: v, strokeWidth: 4, strokeCap: StrokeCap.round, color: done ? C.primary : C.gold, backgroundColor: C.goldSoft),
          ),
        ),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 250),
          transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
          child: done
              ? Icon(Icons.check_rounded, key: const ValueKey('done'), color: C.primary, size: 26)
              : Text(toAr(left), key: ValueKey(left), style: TextStyle(fontWeight: FontWeight.w900, fontSize: left >= 100 ? 13 : 16, color: C.primary)),
        ),
      ]),
    );
  }
}

/// «فضل الذكر»: the authentic hadith on a dhikr's reward, in a sheet.
void showFadl(BuildContext context, String text) => showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (_) => Padding(
        padding: const EdgeInsets.fromLTRB(S.lg, 0, S.lg, S.xl),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Icon(Icons.auto_awesome_rounded, color: C.gold),
            const SizedBox(width: S.sm),
            const Text('فضل الذكر', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18)),
          ]),
          const SizedBox(height: S.md),
          Text(text, style: TextStyle(fontSize: 15.5, height: 1.9, color: C.text)),
        ]),
      ),
    );

/// «المفضلة»: the Hisn adhkar starred by the person.
class AzkarFavoritesScreen extends StatefulWidget {
  const AzkarFavoritesScreen({super.key});
  @override
  State<AzkarFavoritesScreen> createState() => _AzkarFavoritesScreenState();
}

class _AzkarFavoritesScreenState extends State<AzkarFavoritesScreen> {
  List<(Map, Map)> items = []; // (chapter, item)
  bool loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final ids = [for (final x in await Store.get<List>('favDuas', [])) (x as num).toInt()];
    final h = await Repo.hisn();
    final all = <int, (Map, Map)>{
      for (final g in h['groups'] as List)
        for (final c in g['chapters'] as List)
          for (final it in c['items'] as List) it['id'] as int: (c as Map, it as Map),
    };
    if (mounted) setState(() => (items = [for (final id in ids) if (all[id] != null) all[id]!], loaded = true));
  }

  @override
  Widget build(BuildContext context) => AppPage(title: 'المفضلة', children: [
        if (loaded && items.isEmpty) Text('لا توجد أذكار في المفضلة بعد — اضغط النجمة بجانب أي ذكر في حصن المسلم.', textAlign: TextAlign.center, style: mutedStyle),
        for (final (c, it) in items)
          AppCard(
            onTap: () => go(context, HisnChapterScreen(chapter: c)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(c['title'], style: TextStyle(color: C.gold, fontWeight: FontWeight.w700, fontSize: 12.5)),
              Text(it['text'], style: serifStyle.copyWith(fontSize: 19)),
            ]),
          ),
      ]);
}
