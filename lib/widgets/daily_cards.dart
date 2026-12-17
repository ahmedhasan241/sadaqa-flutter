import 'dart:async';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../data/repo.dart';
import '../routes.dart';
import '../services/blessed.dart';
import '../services/prayer.dart';
import '../services/store.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../screens/ayat_topics.dart' show AyatTopicScreen, AyatTopics, sunanBook, topicGroups, topicItems, topicRef, wasayaBook;
import '../screens/blessed_times.dart';
import '../screens/did_you_know.dart';
import '../screens/duas.dart' show DuaLibrary, DuaShelfScreen;
import '../screens/misc.dart' show NamesScreen;
import 'motion.dart';
import 'share_card.dart';
import 'ui.dart';
import '../util/days.dart';

/// The cards of the home screen that change every day (v1.36): «وقت مبارك الآن», «اسم الله
/// اليوم», «هل تعلم؟», «وصية اليوم» (v1.43), «سنة من سنن الله» (v1.44), «عمل اليوم بأجر عظيم» and «دعاء اليوم». Each one loads
/// its own data, so the home screen only places them.

int _doy([DateTime? d]) {
  final n = d ?? DateTime.now();
  return dayOfYear(n);
}

/// '#3A86A8' → Color.
Color hexColor(String s) => Color(int.parse('FF${s.replaceFirst('#', '')}', radix: 16));

/// [c] darkened just enough that white text on it reads at 4.5:1 (for colours that come from data).
Color deepForWhite(Color c) {
  var x = c;
  for (var i = 0; i < 20 && (1.05 / (x.computeLuminance() + 0.05)) < 4.5; i++) {
    x = Color.lerp(x, Colors.black, 0.06)!;
  }
  return x;
}

IconData blessedIcon(String? name) => switch (name) {
      'water' => Icons.water_drop_rounded,
      'hands' => Icons.back_hand_rounded,
      'dawn' => Icons.wb_twilight_rounded,
      'sunrise' => Icons.wb_sunny_outlined,
      'sun' => Icons.wb_sunny_rounded,
      'mosque' => Icons.mosque_rounded,
      'heart' => Icons.favorite_rounded,
      'sunset' => Icons.wb_twilight_rounded,
      'moon' => Icons.nightlight_round,
      'bed' => Icons.bedtime_rounded,
      'stars' => Icons.auto_awesome_rounded,
      _ => Icons.access_time_filled_rounded,
    };

/// «بين أذان العصر وإقامتها», «استعد لصلاة المغرب», or the part's own title.
String blessedTitle(Blessed b, Map t) => switch (b.id) {
      'iqama' => 'بين أذان ${prayerNames[b.prayer] ?? ''} وإقامته',
      'prep' => 'استعد لصلاة ${prayerNames[b.prayer] ?? ''}',
      _ => '${t['title'] ?? ''}',
    };

TextStyle evidenceStyle(String text, {Color? color, double size = 15}) => text.startsWith('﴿')
    ? quranStyle.copyWith(fontSize: size + 2, color: color, height: 1.9)
    : TextStyle(fontFamily: F.serif, fontSize: size, height: 1.8, color: color);

// ---------------- وقت مبارك الآن ----------------

class BlessedNowCard extends StatefulWidget {
  const BlessedNowCard({super.key});
  @override
  State<BlessedNowCard> createState() => _BlessedNowCardState();
}

class _BlessedNowCardState extends State<BlessedNowCard> {
  List<Blessed> cycle = [];
  Map<String, Map> texts = {};
  Timer? tick;

  @override
  void initState() {
    super.initState();
    _load();
    Prayer.changed.addListener(_load);
    tick = Timer.periodic(const Duration(seconds: 20), (_) {
      if (!mounted) return;
      if (cycle.isNotEmpty && !DateTime.now().isBefore(cycle.last.end)) {
        _load();
      } else {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    Prayer.changed.removeListener(_load);
    tick?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    final (c, iq) = await blessedInputs();
    final t = await blessedTexts();
    if (!mounted) return;
    setState(() {
      cycle = blessedCycle(c, DateTime.now(), iqama: iq);
      texts = t;
    });
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final b = cycle.where((x) => x.covers(now)).firstOrNull;
    final t = b == null ? null : texts[b.id];
    if (b == null || t == null) return const SizedBox.shrink();
    final colors = [for (final c in (t['colors'] as List? ?? const ['#536729', '#2F3C17'])) deepForWhite(hexColor('$c'))];
    final span = b.end.difference(b.start).inSeconds;
    final text = '${t['text'] ?? ''}';
    final route = '${t['route'] ?? ''}';
    return AppCard(
      gradient: LinearGradient(colors: colors, begin: Alignment.topRight, end: Alignment.bottomLeft),
      shine: true,
      padding: EdgeInsets.zero,
      onTap: () => go(context, const BlessedTimesScreen()),
      child: Stack(children: [
        Positioned.fill(child: CustomPaint(painter: StarPattern(Colors.white.withValues(alpha: 0.07)))),
        Padding(
          padding: const EdgeInsets.all(S.lg),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(99)),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Pulse(scale: 1.4, ms: 1100, child: Container(width: 7, height: 7, decoration: const BoxDecoration(color: Color(0xFFF2C46D), shape: BoxShape.circle))),
                  const SizedBox(width: 6),
                  const Text('وقت مبارك الآن', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 12)),
                ]),
              ),
              const Spacer(),
              Text(leftLabel(b.end.difference(now)), style: const TextStyle(color: Colors.white70, fontSize: 12.5, fontWeight: FontWeight.w600)),
            ]),
            const SizedBox(height: S.sm),
            Row(children: [
              Float(distance: 3, ms: 3000, child: Icon(blessedIcon(t['icon'] as String?), color: Colors.white, size: 36)),
              const SizedBox(width: S.md),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(blessedTitle(b, t), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 19)),
                  Text('${t['what'] ?? ''}', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: C.onPrimaryMuted, fontSize: 13.5, height: 1.6)),
                ]),
              ),
            ]),
            const SizedBox(height: S.sm),
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(
                value: span <= 0 ? 0 : (now.difference(b.start).inSeconds / span).clamp(0.0, 1.0),
                minHeight: 4,
                color: const Color(0xFFF2C46D),
                backgroundColor: Colors.white.withValues(alpha: 0.18),
              ),
            ),
            const SizedBox(height: S.md),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: S.md, vertical: S.sm),
              decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(R.md)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(text, maxLines: 3, overflow: TextOverflow.ellipsis, style: evidenceStyle(text, color: Colors.white)),
                Text('${t['source'] ?? ''}', style: const TextStyle(color: Colors.white60, fontSize: 11.5)),
              ]),
            ),
            const SizedBox(height: S.md),
            Row(children: [
              if (routeFor(route) != null) ...[
                Expanded(
                  child: FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: colors.last, visualDensity: VisualDensity.compact),
                    onPressed: () => go(context, routeFor(route)!),
                    child: Text('${t['label'] ?? 'افتح'}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800)),
                  ),
                ),
                const SizedBox(width: S.sm),
              ],
              Expanded(
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: const BorderSide(color: Colors.white54), visualDensity: VisualDensity.compact),
                  onPressed: () => go(context, const BlessedTimesScreen()),
                  child: const Text('أوقات الفضل اليوم', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: FontWeight.w700)),
                ),
              ),
            ]),
          ]),
        ),
      ]),
    );
  }
}

// ---------------- اسم الله اليوم ----------------

class NameOfDayCard extends StatefulWidget {
  const NameOfDayCard({super.key});
  @override
  State<NameOfDayCard> createState() => _NameOfDayCardState();
}

class _NameOfDayCardState extends State<NameOfDayCard> {
  int? i;
  String name = '', meaning = '';

  @override
  void initState() {
    super.initState();
    Repo.load('asma').then((v) {
      final names = (v['ASMA'] as List?) ?? const [], meanings = (v['MEANINGS'] as List?) ?? const [];
      if (!mounted || names.isEmpty) return;
      final now = DateTime.now();
      final k = (_doy(now) + now.year) % names.length;
      setState(() {
        i = k;
        name = '${names[k]}';
        meaning = k < meanings.length ? '${meanings[k]}' : '';
      });
    }, onError: (_) {});
  }

  @override
  Widget build(BuildContext context) {
    final k = i;
    if (k == null) return const SizedBox.shrink();
    return AppCard(
      gradient: const LinearGradient(colors: [Color(0xFF1F3A57), Color(0xFF0E1E30)], begin: Alignment.topRight, end: Alignment.bottomLeft),
      shine: true,
      padding: EdgeInsets.zero,
      onTap: () => go(context, NamesScreen(open: k)),
      child: Stack(children: [
        Positioned.fill(child: CustomPaint(painter: StarPattern(const Color(0xFFF2C46D).withValues(alpha: 0.08)))),
        Padding(
          padding: const EdgeInsets.all(S.lg),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('اسم الله اليوم', style: TextStyle(color: Color(0xFFF2C46D), fontWeight: FontWeight.w800, fontSize: 13)),
                // The serif name's top marks reach above its line: keep them off the kicker.
                const SizedBox(height: 6),
                Text(name, maxLines: 1, style: const TextStyle(fontFamily: F.serif, fontWeight: FontWeight.w700, fontSize: 34, color: Colors.white, height: 1.6)),
                Text(meaning, maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white70, fontSize: 13.5, height: 1.7)),
                const SizedBox(height: 6),
                const Text('تأمّل معناه، وادعُ الله به اليوم ←', style: TextStyle(color: Color(0xFFF2C46D), fontWeight: FontWeight.w700, fontSize: 12.5)),
              ]),
            ),
            const SizedBox(width: S.md),
            Float(
              distance: 4,
              ms: 3600,
              child: Container(
                width: 58,
                height: 58,
                alignment: Alignment.center,
                decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: const Color(0xFFF2C46D), width: 1.5)),
                child: Text('${toAr(k + 1)}\nمن ٩٩', textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 11.5, height: 1.3)),
              ),
            ),
          ]),
        ),
      ]),
    );
  }
}

// ---------------- وصية اليوم، سنة من سنن الله ----------------

/// Which of [n] items of an ayat book a daily card shows on [day]: a new one each day, all of them before any
/// repeats. Each card has its own [step], so two cards do not move in step.
int topicOfDay(int n, DateTime day, int step) => n == 0 ? 0 : (_doy(day) + day.year * step) % n;

/// Which of [n] commandments «وصية اليوم» shows on [day].
int wasiyyaOfDay(int n, DateTime day) => topicOfDay(n, day, 7);

/// Which of [n] laws «سنة من سنن الله» shows on [day].
int sunnahOfDay(int n, DateTime day) => topicOfDay(n, day, 11);

/// One commandment of «وصايا القرآن» a day; a tap opens its page (its ayat, meaning, previous and next).
class WasiyyaOfDayCard extends StatelessWidget {
  const WasiyyaOfDayCard({super.key});
  @override
  Widget build(BuildContext context) =>
      const TopicOfDayCard(book: wasayaBook, kicker: 'وصية اليوم من القرآن', more: 'اقرأ الوصية وآياتها', pick: wasiyyaOfDay);
}

/// One law of «سنن الله في القرآن» a day; a tap opens its page.
class SunnahOfDayCard extends StatelessWidget {
  const SunnahOfDayCard({super.key});
  @override
  Widget build(BuildContext context) =>
      const TopicOfDayCard(book: sunanBook, kicker: 'سنة من سنن الله في القرآن', more: 'اقرأ الآيات ومعناها', pick: sunnahOfDay);
}

/// A home card that shows one item of an ayat [book] a day ([pick] says which); a tap opens the item's page.
class TopicOfDayCard extends StatefulWidget {
  const TopicOfDayCard({super.key, required this.book, required this.kicker, required this.more, required this.pick});
  final AyatTopics book;
  final String kicker, more;
  final int Function(int n, DateTime day) pick;
  @override
  State<TopicOfDayCard> createState() => _TopicOfDayCardState();
}

class _TopicOfDayCardState extends State<TopicOfDayCard> {
  List<Map> items = [];
  Map<String, String> groups = {};
  String sources = '';

  @override
  void initState() {
    super.initState();
    Repo.load(widget.book.data).then((d) {
      if (!mounted) return;
      setState(() {
        items = topicItems(d);
        groups = topicGroups(d);
        sources = '${d['sources'] ?? ''}';
      });
    }, onError: (_) {});
  }

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    final book = widget.book;
    final k = widget.pick(items.length, DateTime.now());
    final it = items[k];
    return AppCard(
      gradient: LinearGradient(colors: book.colors, begin: Alignment.topRight, end: Alignment.bottomLeft),
      shine: true,
      onTap: () => go(context, AyatTopicScreen(book: book, items: items, index: k, groups: groups, sources: sources)),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            // White, not the daily gold: a book's own banner can be too light at its top for gold text (3:1).
            Text(widget.kicker, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 13)),
            const SizedBox(height: 4),
            Text('${it['title']}', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 18, height: 1.5)),
            Text([if (groups[it['g']] != null) groups[it['g']]!, topicRef(it)].join(' — '), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white70, fontSize: 12.5)),
            const SizedBox(height: 6),
            Text('${it['body']}', maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(color: C.onPrimaryMuted, fontSize: 13.5, height: 1.7)),
            const SizedBox(height: 6),
            Text('${widget.more} ←', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 12.5)),
          ]),
        ),
        const SizedBox(width: S.md),
        Float(distance: 4, ms: 3400, child: Icon(book.icon, color: Colors.white, size: 40)),
      ]),
    );
  }
}

// ---------------- هل تعلم؟ ----------------

/// The three facts of [day] (spread over the bank so they come from different topics).
List<Map> factsOfDay(List<Map> all, DateTime day) {
  if (all.isEmpty) return const [];
  final d = _doy(day) + day.year * 3;
  return [for (var k = 0; k < 3 && k < all.length; k++) all[((d * 3 + k) * 37) % all.length]];
}

class DidYouKnowCard extends StatefulWidget {
  const DidYouKnowCard({super.key});
  @override
  State<DidYouKnowCard> createState() => _DidYouKnowCardState();
}

class _DidYouKnowCardState extends State<DidYouKnowCard> {
  List<Map> facts = [];
  Map<String, String> cats = {};
  int at = 0;

  @override
  void initState() {
    super.initState();
    Repo.load('did_you_know').then((v) {
      if (!mounted) return;
      setState(() {
        facts = factsOfDay(((v['FACTS'] as List?) ?? const []).cast<Map>(), DateTime.now());
        cats = {for (final c in ((v['CATEGORIES'] as List?) ?? const []).cast<Map>()) '${c['id']}': '${c['title']}'};
      });
    }, onError: (_) {});
  }

  void _step(int by) {
    HapticFeedback.selectionClick();
    setState(() => at = (at + by) % facts.length);
  }

  @override
  Widget build(BuildContext context) {
    if (facts.isEmpty) return const SizedBox.shrink();
    final f = facts[at % facts.length];
    return AppCard(
      color: C.skySoft,
      padding: const EdgeInsets.fromLTRB(S.lg, S.md, S.lg, S.sm),
      onTap: () => go(context, DidYouKnowScreen(open: '${f['id']}')),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          const Float(distance: 3, ms: 2600, child: GradientIcon(Icons.tips_and_updates_rounded, [Color(0xFF3A86A8), Color(0xFF1F4F68)], size: 40)),
          const SizedBox(width: S.sm),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('هل تعلم؟', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18, color: C.sky)),
              Text(cats['${f['c']}'] ?? '', style: mutedStyle.copyWith(fontSize: 12)),
            ]),
          ),
          TextButton(onPressed: () => go(context, const DidYouKnowScreen()), child: const Text('المزيد ←')),
        ]),
        const SizedBox(height: 6),
        GestureDetector(
          onHorizontalDragEnd: (e) {
            final v = e.primaryVelocity ?? 0;
            if (v.abs() > 120) _step(v > 0 ? 1 : facts.length - 1); // right to left: a swipe to the right brings the next one
          },
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 320),
            transitionBuilder: (c, a) => FadeTransition(opacity: a, child: SizeTransition(sizeFactor: a, alignment: AlignmentDirectional.topCenter, child: c)),
            child: Column(
              key: ValueKey(f['id']),
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('${f['text']}', style: const TextStyle(fontSize: 15.5, height: 1.8, fontWeight: FontWeight.w600)),
                const SizedBox(height: 2),
                Text('${f['source']}', style: mutedStyle.copyWith(fontSize: 12, color: C.sky)),
              ],
            ),
          ),
        ),
        Row(children: [
          for (var k = 0; k < facts.length; k++)
            GestureDetector(
              onTap: () => setState(() => at = k),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                margin: const EdgeInsetsDirectional.only(end: 5),
                width: k == at ? 18 : 7,
                height: 7,
                decoration: BoxDecoration(color: k == at ? C.sky : C.sky.withValues(alpha: 0.3), borderRadius: BorderRadius.circular(99)),
              ),
            ),
          const Spacer(),
          ShareCardButton(ShareContent(label: 'هل تعلم؟', text: '${f['text']}', source: '${f['source']}'), color: C.sky),
          IconButton(
            tooltip: 'التالية',
            visualDensity: VisualDensity.compact,
            onPressed: () => _step(1),
            icon: Icon(Icons.arrow_forward_rounded, color: C.sky),
          ),
        ]),
      ]),
    );
  }
}

// ---------------- عمل اليوم بأجر عظيم ----------------

/// Today's deed is the one «أعمال بأجور عظيمة» shows on top, and its check is the same
/// (Store `deedsDone`: {date: [titles]}). The days it was done are kept in `deedOfDayDays`.
class DeedOfDayCard extends StatefulWidget {
  const DeedOfDayCard({super.key});
  @override
  State<DeedOfDayCard> createState() => _DeedOfDayCardState();
}

class _DeedOfDayCardState extends State<DeedOfDayCard> {
  Map? deed;
  bool done = false;
  int days = 0;
  int cheer = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final d = await Repo.load('deeds');
    final all = [for (final s in (d['sections'] as List).cast<Map>()) ...(s['items'] as List).cast<Map>()];
    final m = await Store.get<Map>('deedsDone', {});
    final log = (await Store.get<List>('deedOfDayDays', const [])).length;
    if (!mounted || all.isEmpty) return;
    final pick = all[_doy() % all.length];
    setState(() {
      deed = pick;
      done = ((m[dateKey()] as List?) ?? const []).contains(pick['title']);
      days = log;
    });
  }

  Future<void> _toggle() async {
    final x = deed;
    if (x == null) return;
    final now = !done;
    now ? HapticFeedback.mediumImpact() : HapticFeedback.selectionClick();
    final m = await Store.get<Map>('deedsDone', {});
    final list = ((m[dateKey()] as List?) ?? const []).cast<String>().toSet();
    now ? list.add('${x['title']}') : list.remove('${x['title']}');
    await Store.set('deedsDone', {dateKey(): list.toList()});
    final log = (await Store.get<List>('deedOfDayDays', const [])).cast<String>().toSet();
    now ? log.add(dateKey()) : log.remove(dateKey());
    await Store.set('deedOfDayDays', log.toList()..sort());
    if (!mounted) return;
    setState(() {
      done = now;
      days = log.length;
      if (now) cheer++;
    });
  }

  @override
  Widget build(BuildContext context) {
    final x = deed;
    if (x == null) return const SizedBox.shrink();
    return Stack(clipBehavior: Clip.none, children: [
      AppCard(
        color: C.goldSoft,
        onTap: () async {
          await go(context, routeFor('/deeds')!);
          _load();
        },
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            const Float(distance: 3, ms: 2400, child: GradientIcon(Icons.workspace_premium_rounded, [Color(0xFFCF7A4E), Color(0xFF9E4826)], size: 40)),
            const SizedBox(width: S.sm),
            Expanded(child: Text('عمل اليوم بأجر عظيم', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16, color: C.gold))),
            if ('${x['reward'] ?? ''}'.isNotEmpty)
              Flexible(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(color: C.card, borderRadius: BorderRadius.circular(99)),
                  child: Text('${x['reward']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: C.gold, fontWeight: FontWeight.w800, fontSize: 11.5)),
                ),
              ),
          ]),
          const SizedBox(height: S.sm),
          Text('${x['title']}', style: TextStyle(fontFamily: F.serif, fontWeight: FontWeight.w700, fontSize: 21, color: C.primary)),
          Text('${x['text']}', maxLines: 3, overflow: TextOverflow.ellipsis, style: evidenceStyle('${x['text']}', size: 14.5)),
          Text('${x['source'] ?? ''}', style: mutedStyle.copyWith(fontSize: 11.5)),
          const SizedBox(height: S.sm),
          Row(children: [
            Expanded(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 250),
                child: done
                    ? FilledButton.icon(
                        key: const ValueKey('done'),
                        style: FilledButton.styleFrom(backgroundColor: C.primaryFill, visualDensity: VisualDensity.compact),
                        onPressed: _toggle,
                        icon: const Icon(Icons.check_circle_rounded, size: 19),
                        label: const Text('عملتُه اليوم — تقبّل الله', style: TextStyle(fontWeight: FontWeight.w800)),
                      )
                    : OutlinedButton.icon(
                        key: const ValueKey('todo'),
                        style: OutlinedButton.styleFrom(foregroundColor: C.gold, side: BorderSide(color: C.gold), visualDensity: VisualDensity.compact),
                        onPressed: _toggle,
                        icon: const Icon(Icons.radio_button_unchecked_rounded, size: 19),
                        label: const Text('عملتُه اليوم', style: TextStyle(fontWeight: FontWeight.w800)),
                      ),
              ),
            ),
            if (days > 0) ...[
              const SizedBox(width: S.sm),
              Tooltip(
                message: 'الأيام التي أنجزت فيها عمل اليوم',
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.local_fire_department_rounded, color: C.gold, size: 20),
                  Text(toAr(days), style: TextStyle(color: C.gold, fontWeight: FontWeight.w900, fontSize: 15)),
                ]),
              ),
            ],
          ]),
        ]),
      ),
      Celebration(trigger: cheer, spread: 150),
    ]);
  }
}

// ---------------- دعاء اليوم ----------------

class DuaOfDayCard extends StatefulWidget {
  const DuaOfDayCard({super.key});
  @override
  State<DuaOfDayCard> createState() => _DuaOfDayCardState();
}

class _DuaOfDayCardState extends State<DuaOfDayCard> {
  Map? dua;

  @override
  void initState() {
    super.initState();
    // The same du'a as «دعاء اليوم» in «موسوعة الأدعية».
    DuaLibrary.ofTheDay().then((d) => mounted ? setState(() => dua = d) : null, onError: (_) {});
  }

  @override
  Widget build(BuildContext context) {
    final d = dua;
    if (d == null) return const SizedBox.shrink();
    final text = '${d['text']}';
    return AppCard(
      color: C.paper,
      onTap: () => go(context, const DuaShelfScreen(id: 'sunnah')),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          IconCircle(Icons.back_hand_rounded, size: 38, bg: C.roseSoft, color: C.rose),
          const SizedBox(width: S.sm),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${d['title'] ?? 'دعاء اليوم'}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15.5, color: C.rose)),
              Text('من جوامع دعاء النبي ﷺ', style: mutedStyle.copyWith(fontSize: 11.5)),
            ]),
          ),
          IconButton(
            tooltip: 'نسخ',
            visualDensity: VisualDensity.compact,
            onPressed: () {
              Clipboard.setData(ClipboardData(text: '$text\n(${d['source'] ?? ''})'));
              ScaffoldMessenger.of(context)
                ..hideCurrentSnackBar()
                ..showSnackBar(const SnackBar(content: Text('نُسخ الدعاء')));
            },
            icon: Icon(Icons.copy_rounded, size: 19, color: C.muted),
          ),
          ShareCardButton(ShareContent(label: 'دعاء اليوم', text: text, source: '${d['source'] ?? ''}'), color: C.rose),
        ]),
        const SizedBox(height: S.sm),
        Text(text, textAlign: TextAlign.center, style: TextStyle(fontFamily: F.serif, fontSize: 18.5, height: 1.9, color: C.text, fontWeight: FontWeight.w700)),
        const SizedBox(height: 4),
        Text('${d['source'] ?? ''}', textAlign: TextAlign.center, style: mutedStyle.copyWith(fontSize: 11.5)),
      ]),
    );
  }
}
