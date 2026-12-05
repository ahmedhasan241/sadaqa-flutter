import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../data/repo.dart';
import '../routes.dart';
import 'seasons.dart';
import 'quran_duas.dart';
import 'plans.dart';
import 'duas.dart';
import '../services/plans.dart';
import '../services/store.dart';
import '../services/tracker.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../widgets/ui.dart';
import '../widgets/motion.dart';
import '../widgets/share_card.dart';
import 'hisn.dart';
import 'tasbih.dart';

/// Adhkar tab: morning/evening cards, the other collections, and Hisn al-Muslim.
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
          onTap: () => go(context, const AzkarSearchScreen()),
          child: Container(
            margin: const EdgeInsets.only(bottom: S.md),
            padding: const EdgeInsets.symmetric(horizontal: S.md, vertical: 12),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(R.md), border: Border.all(color: C.border)),
            child: const Row(children: [Icon(Icons.search_rounded, color: C.muted), SizedBox(width: 8), Text('ابحث في الأذكار والأدعية…', style: mutedStyle)]),
          ),
        ),
        if (morning != null && evening != null)
          Row(children: [
            Expanded(child: _BigCard(cat: morning, colors: G.gold, icon: Icons.wb_sunny_rounded)),
            const SizedBox(width: S.sm),
            Expanded(child: _BigCard(cat: evening, colors: G.night, icon: Icons.nightlight_round)),
          ]),
        const SizedBox(height: S.md),
        TileGrid([
          for (final c in rest) Tile(icon: iconFor(c['icon']), label: c['title'], onTap: () => go(context, AzkarReader(id: c['id']))),
          Tile(icon: Icons.fingerprint_rounded, label: 'المسبحة', tint: C.gold, bg: C.goldSoft, onTap: () => go(context, const TasbihScreen())),
          Tile(icon: Icons.star_rounded, label: 'المفضلة', tint: C.gold, bg: C.goldSoft, onTap: () => go(context, const AzkarFavoritesScreen())),
        ]),
        const SectionTitle('حصن المسلم كاملًا'),
        const SizedBox(height: S.sm),
        AppCard(
          onTap: () => go(context, const HisnScreen()),
          child: Row(children: [
            const Float(distance: 2.5, ms: 2600, child: GradientIcon(Icons.shield_rounded, G.primary, size: 46)),
            const SizedBox(width: S.md),
            const Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('حصن المسلم', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 17)),
                Text('أذكار اليوم والليلة وكل المناسبات، مع الاستماع لكل ذكر', style: mutedStyle),
              ]),
            ),
            const Icon(Icons.chevron_left_rounded, color: C.muted),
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
              Text(arCount((cat['items'] as List).length, dhikrsN), style: const TextStyle(color: Colors.white70, fontSize: 12.5)),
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
  List<int> left = [];

  @override
  void initState() {
    super.initState();
    Repo.azkar().then((all) {
      final c = all.firstWhere((x) => x['id'] == widget.id, orElse: () => all.first);
      if (mounted) setState(() => (cat = c, left = [for (final i in c['items']) (i['count'] ?? 1) as int]));
    });
  }

  void _tap(int i) {
    if (left[i] == 0) return;
    HapticFeedback.selectionClick();
    setState(() => left[i]--);
    if (left.every((x) => x == 0)) {
      if (widget.id == 'morning' || widget.id == 'evening') Tracker.toggleHabit(dateKey(), '${widget.id}Azkar');
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('أتممت الأذكار — تقبّل الله منك 🤍')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = cat;
    if (c == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    final items = c['items'] as List;
    final done = left.where((x) => x == 0).length;
    return AppPage(
      title: c['title'],
      children: [
        LinearProgressIndicator(value: items.isEmpty ? 0 : done / items.length, color: C.gold, backgroundColor: C.goldSoft, minHeight: 6, borderRadius: BorderRadius.circular(99)),
        for (var i = 0; i < items.length; i++)
          AppCard(
            onTap: () => _tap(i),
            color: left[i] == 0 ? C.primarySoft : C.card,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(items[i]['text'], style: serifStyle),
              if (items[i]['note'] != null) Padding(padding: const EdgeInsets.only(top: 4), child: Text(items[i]['note'], style: mutedStyle)),
              Align(alignment: AlignmentDirectional.centerEnd, child: ShareCardButton(ShareContent(label: c['title'], text: items[i]['text'], source: items[i]['note'] ?? ''))),
              const SizedBox(height: S.sm),
              Row(children: [
                if (items[i]['fadl'] != null) Expanded(child: Text(items[i]['fadl'], style: mutedStyle.copyWith(color: C.gold))) else const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  decoration: BoxDecoration(color: left[i] == 0 ? C.primary : C.goldSoft, borderRadius: BorderRadius.circular(99)),
                  child: Text(
                    left[i] == 0 ? '✓ تم' : 'متبقٍ ${toAr(left[i])}',
                    style: TextStyle(fontWeight: FontWeight.w700, color: left[i] == 0 ? Colors.white : C.primary),
                  ),
                ),
              ]),
            ]),
          ),
      ],
    );
  }
}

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
        if (loaded && items.isEmpty) const Text('لا توجد أذكار في المفضلة بعد — اضغط النجمة بجانب أي ذكر في حصن المسلم.', textAlign: TextAlign.center, style: mutedStyle),
        for (final (c, it) in items)
          AppCard(
            onTap: () => go(context, HisnChapterScreen(chapter: c)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(c['title'], style: const TextStyle(color: C.gold, fontWeight: FontWeight.w700, fontSize: 12.5)),
              Text(it['text'], style: serifStyle.copyWith(fontSize: 19)),
            ]),
          ),
      ]);
}

/// Search everything: every dhikr and du'a (daily adhkar, all of Hisn al-Muslim, Quranic and
/// Prophetic du'as, du'as for the dead and of the seasons), the seasons and their acts, the plans,
/// and the app's own sections (so «قبلة» or «زكاة» opens the right screen). Offline.
class AzkarSearchScreen extends StatefulWidget {
  const AzkarSearchScreen({super.key});
  @override
  State<AzkarSearchScreen> createState() => _AzkarSearchScreenState();
}

typedef _Hit = ({String where, String text, String key, bool place, IconData? icon, VoidCallback open});

class _AzkarSearchScreenState extends State<AzkarSearchScreen> {
  List<_Hit> all = [];
  String q = '';

  static const _suggestions = ['الميت', 'الوالدين', 'رمضان', 'ليلة القدر', 'الكرب', 'الهم', 'السفر', 'المطر', 'المريض', 'النوم', 'الاستخارة', 'الأشهر الحرم', 'عرفة', 'الهداية', 'المغفرة'];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final out = <_Hit>[];
    void place(String title, String where, IconData icon, String extra, VoidCallback open) =>
        out.add((where: where, text: title, key: plain('$title $extra'), place: true, icon: icon, open: open));
    void text(String where, String t, String extra, VoidCallback open) => out.add((where: where, text: t, key: plain('$t $where $extra'), place: false, icon: null, open: open));
    void path(String p) {
      final page = routeFor(p);
      if (page != null) go(context, page);
    }

    for (final (title, kw, icon, href) in searchPlaces) {
      place(title, 'قسم في التطبيق', icon, kw, () => path(href));
    }
    for (final p in await loadPlans()) {
      place(p['title'], 'خطة جاهزة', Icons.checklist_rounded, p['subtitle'], () => go(context, PlanScreen(id: p['id'])));
    }
    final seasons = (await Repo.load('seasons'))['SEASONS'] as Map;
    for (final e in seasons.entries) {
      final sc = e.value as Map;
      void open() => go(context, e.key == 'ramadan' ? const RamadanScreen() : SeasonScreen(id: e.key));
      place(sc['title'], 'موسم طاعة', Icons.event_rounded, sc['subtitle'], open);
      for (final a in sc['acts'] as List) {
        text(sc['title'], '${a['title']}: ${a['detail']}', '', open);
      }
    }
    for (final c in await Repo.azkar()) {
      for (final it in c['items'] as List) {
        text(c['title'], it['text'], '', () => go(context, AzkarReader(id: c['id'])));
      }
    }
    final h = await Repo.hisn();
    for (final g in h['groups'] as List) {
      for (final c in g['chapters'] as List) {
        place(c['title'], 'باب من حصن المسلم · ${g['title']}', Icons.folder_open_rounded, '', () => go(context, HisnChapterScreen(chapter: c)));
        for (final it in c['items'] as List) {
          text('حصن المسلم · ${c['title']}', it['text'], '', () => go(context, HisnChapterScreen(chapter: c)));
        }
      }
    }
    for (final s in await DuaLibrary.sunnah()) {
      place(s.title, 'جوامع الدعاء من السنة', Icons.auto_awesome_rounded, s.sub, () => go(context, DuaShelfScreen(id: 'sunnah', section: s.id)));
      for (final d in s.items) {
        text('جوامع الدعاء · ${d['title']}', d['text'], s.title, () => go(context, DuaShelfScreen(id: 'sunnah', section: s.id)));
      }
    }
    for (final s in (await Repo.load('quran_duas'))['sections'] as List) {
      for (final d in s['items'] as List) {
        text('أدعية القرآن · ${d['title']}', d['text'], '', () => go(context, const QuranDuasScreen()));
      }
    }
    for (final s in await DuaLibrary.deceased()) {
      place(s.title, 'أدعية للميت', Icons.nightlight_round, s.sub, () => go(context, DuaShelfScreen(id: 'deceased', section: s.id)));
      for (final d in s.items) {
        text('أدعية للميت · ${d['title']}', d['text'], '${s.title} ${s.sub} ميت متوفي', () => go(context, DuaShelfScreen(id: 'deceased', section: s.id)));
      }
    }
    for (final s in await DuaLibrary.seasons()) {
      for (final d in s.items) {
        text('${s.title} · ${d['title']}', d['text'], '', () => go(context, DuaShelfScreen(id: 'seasons', section: s.id)));
      }
    }
    for (final g in (await Repo.load('sunnah_daily'))['groups'] as List) {
      for (final it in g['items'] as List) {
        text('السنن اليومية · ${g['title']}', '${it['title']}${it['detail'] != null ? ' — ${it['detail']}' : ''}', 'سنه', () => go(context, routeFor('/sunnah-daily')!));
      }
    }
    final guide = await Repo.load('dua_guide');
    for (final k in const ['times', 'adab']) {
      for (final it in guide[k] as List) {
        text(k == 'times' ? 'أوقات إجابة الدعاء' : 'آداب الدعاء', '${it['title']} — ${it['detail']}', 'دعاء اجابه', () => go(context, routeFor('/dua-guide')!));
      }
    }
    if (mounted) setState(() => all = out);
  }

  @override
  Widget build(BuildContext context) {
    // «الميت» also finds «ميت»: the article is dropped from longer words.
    final words = plain(q).split(RegExp(r'\s+')).where((w) => w.length > 1).map((w) => w.startsWith('ال') && w.length > 4 ? w.substring(2) : w).toList();
    final seen = <String>{};
    final res = words.isEmpty
        ? <_Hit>[]
        : ([...all.where((x) => x.place), ...all.where((x) => !x.place)].where((x) => words.every(x.key.contains)).where((x) => seen.add(x.place ? 'p${x.where}${x.text}' : plain(x.text).substring(0, plain(x.text).length.clamp(0, 60)))).take(80).toList());
    return AppPage(title: 'البحث في الأدعية وكل التطبيق', children: [
      TextField(
        autofocus: true,
        controller: _ctl,
        onChanged: (v) => setState(() => q = v.trim()),
        decoration: InputDecoration(hintText: 'دعاء، مناسبة، موسم، أو قسم في التطبيق…', prefixIcon: const Icon(Icons.search_rounded), filled: true, fillColor: Colors.white, border: OutlineInputBorder(borderRadius: BorderRadius.circular(R.md))),
      ),
      if (words.isEmpty)
        Wrap(spacing: S.sm, runSpacing: S.sm, children: [
          for (final s in _suggestions)
            ActionChip(
              avatar: const Icon(Icons.search_rounded, size: 16, color: C.primary),
              label: Text(s),
              onPressed: () => setState(() {
                _ctl.text = s;
                q = s;
              }),
            ),
        ]),
      if (words.isNotEmpty && res.isEmpty) const Text('لا توجد نتائج — جرّب كلمة أخرى', textAlign: TextAlign.center, style: mutedStyle),
      for (final r in res)
        AppCard(
          onTap: r.open,
          padding: const EdgeInsets.all(S.md),
          child: r.place
              ? Row(children: [
                  Icon(r.icon, color: C.gold),
                  const SizedBox(width: S.md),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(r.text, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                      Text(r.where, style: mutedStyle.copyWith(fontSize: 12.5)),
                    ]),
                  ),
                  const Icon(Icons.chevron_left_rounded, color: C.muted),
                ])
              : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Text(r.text, maxLines: 4, overflow: TextOverflow.ellipsis, style: serifStyle.copyWith(fontSize: 18)),
                  Text(r.where, style: const TextStyle(color: C.primary, fontWeight: FontWeight.w600, fontSize: 12.5)),
                ]),
        ),
    ]);
  }

  final _ctl = TextEditingController();

  @override
  void dispose() {
    _ctl.dispose();
    super.dispose();
  }
}
