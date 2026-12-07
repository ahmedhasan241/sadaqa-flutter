import 'dart:math' as math;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';
import '../routes.dart';
import '../services/prayer.dart';
import '../services/store.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../widgets/motion.dart';
import '../widgets/share_card.dart' show appLink;
import '../widgets/ui.dart';
import 'azkar.dart' show AzkarReader;

/// «صلاة الأسرة»: the family follows its prayers together on one phone — no account, nothing leaves
/// the device. Each member ticks today's five prayers; «ذكر أسرتك» notes who said the morning and
/// evening adhkar and sent salawat; the week shows who kept their prayers best, and can be shared.
/// Store `familyMembers` [{id, name, c}], `familyLog` {date: {id: [prayer keys]}},
/// `familyAzkar` {date: {m|e|s: [ids]}} (60 days).

const _palette = [Color(0xFF3FA37A), Color(0xFF3A86A8), Color(0xFFE0893A), Color(0xFF8E6BC4), Color(0xFFD45D79), Color(0xFF4F9D9A), Color(0xFFE0A93A), Color(0xFF5468C4)];

const _azkar = [
  ('m', 'أذكار الصباح', Icons.wb_sunny_rounded, Color(0xFFE0A93A)),
  ('e', 'أذكار المساء', Icons.nightlight_round, Color(0xFF5468C4)),
  ('s', 'الصلاة على النبي ﷺ', Icons.favorite_rounded, Color(0xFF3FA37A)),
];

class FamilyPrayersScreen extends StatefulWidget {
  const FamilyPrayersScreen({super.key});
  @override
  State<FamilyPrayersScreen> createState() => _FamilyPrayersScreenState();
}

class _FamilyPrayersScreenState extends State<FamilyPrayersScreen> {
  List<Map<String, dynamic>> members = [];
  Map<String, dynamic> log = {}, azkar = {};
  Map<String, DateTime> times = {};
  List<String> suggestions = [];
  bool loaded = false;
  int burst = 0;

  @override
  void initState() {
    super.initState();
    _load();
    Prayer.days(1).then((d) => mounted && d.isNotEmpty ? setState(() => times = d.first.t) : null).catchError((_) => null);
  }

  Future<void> _load() async {
    final v = await Future.wait([Store.get<List>('familyMembers', []), Store.get<Map>('familyLog', {}), Store.get<Map>('familyAzkar', {}), Store.get<List>('familyNames', [])]);
    if (!mounted) return;
    setState(() {
      members = [for (final m in v[0] as List) Map<String, dynamic>.from(m as Map)];
      log = Map<String, dynamic>.from(v[1] as Map);
      azkar = Map<String, dynamic>.from(v[2] as Map);
      final have = members.map((m) => m['name']).toSet();
      suggestions = [for (final n in v[3] as List) if ('$n'.trim().isNotEmpty && !have.contains('$n'.trim())) '$n'.trim()];
      loaded = true;
    });
  }

  Set<String> _prayed(String id, [String? day]) => {for (final x in ((log[day ?? dateKey()] as Map?)?[id] as List?) ?? const []) '$x'};
  Set<String> _said(String kind) => {for (final x in ((azkar[dateKey()] as Map?)?[kind] as List?) ?? const []) '$x'};
  int _week(String id) => [for (var i = 0; i < 7; i++) _prayed(id, dateKey(DateTime.now().subtract(Duration(days: i)))).length].fold(0, (a, b) => a + b);

  Future<void> _toggle(String id, String prayer) async {
    final key = dateKey();
    final day = Map<String, dynamic>.from((log[key] as Map?) ?? {});
    final set = _prayed(id);
    final added = !set.contains(prayer);
    added ? set.add(prayer) : set.remove(prayer);
    HapticFeedback.selectionClick();
    day[id] = set.toList();
    setState(() {
      log[key] = day;
      if (added && set.length == 5) burst++;
    });
    await Store.set('familyLog', log);
    if (added && set.length == 5 && mounted) {
      final name = members.firstWhere((m) => m['id'] == id)['name'];
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('ما شاء الله! أتمّ $name صلوات اليوم الخمس 🤍')));
    }
  }

  Future<void> _saveMembers() => Store.set('familyMembers', members);

  Future<String?> _askName({String initial = '', String title = 'اسم فرد من الأسرة'}) async {
    final c = TextEditingController(text: initial);
    final v = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: c,
          autofocus: true,
          maxLength: 20,
          textInputAction: TextInputAction.done,
          onSubmitted: (s) => Navigator.pop(ctx, s),
          decoration: const InputDecoration(hintText: 'مثل: أبي، أمي، أحمد', counterText: ''),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(ctx, c.text), child: const Text('حفظ')),
        ],
      ),
    );
    c.dispose();
    final t = v?.trim() ?? '';
    return t.isEmpty ? null : t;
  }

  Future<void> _add([String? name]) async {
    if (members.length >= 12) return;
    final n = name ?? await _askName();
    if (n == null || !mounted) return;
    setState(() {
      members.add({'id': 'm${DateTime.now().microsecondsSinceEpoch}', 'name': n, 'c': members.length % _palette.length});
      suggestions.remove(n);
    });
    await _saveMembers();
  }

  Future<void> _manage(Map<String, dynamic> m) async {
    final action = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(m['name'], style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18)),
          const SizedBox(height: S.sm),
          ListTile(leading: const Icon(Icons.edit_rounded), title: const Text('تعديل الاسم'), onTap: () => Navigator.pop(ctx, 'rename')),
          ListTile(leading: const Icon(Icons.palette_rounded), title: const Text('تغيير اللون'), onTap: () => Navigator.pop(ctx, 'color')),
          ListTile(leading: Icon(Icons.person_remove_rounded, color: C.danger), title: Text('إزالة من الأسرة', style: TextStyle(color: C.danger)), onTap: () => Navigator.pop(ctx, 'remove')),
        ]),
      ),
    );
    if (!mounted || action == null) return;
    if (action == 'rename') {
      final n = await _askName(initial: m['name'], title: 'تعديل الاسم');
      if (n == null) return;
      setState(() => m['name'] = n);
    } else if (action == 'color') {
      setState(() => m['c'] = (((m['c'] ?? 0) as int) + 1) % _palette.length);
    } else {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text('إزالة «${m['name']}»؟'),
          content: const Text('سيُحذف سجلّ صلواته من هذه الشاشة.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('إزالة')),
          ],
        ),
      );
      if (ok != true) return;
      setState(() => members.remove(m));
    }
    await _saveMembers();
  }

  Future<void> _azkarSheet((String, String, IconData, Color) z) async {
    final (kind, title, icon, color) = z;
    await showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) {
          final said = _said(kind);
          Future<void> toggle(String id) async {
            final day = Map<String, dynamic>.from((azkar[dateKey()] as Map?) ?? {});
            said.contains(id) ? said.remove(id) : said.add(id);
            day[kind] = said.toList();
            HapticFeedback.selectionClick();
            azkar[dateKey()] = day;
            final keys = azkar.keys.toList()..sort();
            for (final k in keys.take(math.max(0, keys.length - 60))) {
              azkar.remove(k);
            }
            set(() {});
            setState(() {});
            await Store.set('familyAzkar', azkar);
          }

          return Padding(
            padding: const EdgeInsets.fromLTRB(S.lg, 0, S.lg, S.xl),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                Icon(icon, color: color),
                const SizedBox(width: S.sm),
                Expanded(child: Text(title, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18))),
              ]),
              const SizedBox(height: 4),
              Text('من قالها اليوم؟ اضغط على اسمه.', style: mutedStyle),
              const SizedBox(height: S.md),
              Wrap(spacing: S.sm, runSpacing: S.sm, children: [
                for (final m in members)
                  FilterChip(
                    selected: said.contains(m['id']),
                    onSelected: (_) => toggle(m['id']),
                    avatar: CircleAvatar(backgroundColor: _palette[(m['c'] ?? 0) as int], child: Text('${m['name']}'.characters.first, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w800))),
                    label: Text(m['name']),
                  ),
              ]),
              const SizedBox(height: S.lg),
              AppButton(
                kind == 's' ? 'افتح الصلاة على النبي ﷺ' : 'اقرأ $title الآن',
                icon: Icons.menu_book_rounded,
                onPressed: () {
                  Navigator.pop(ctx);
                  go(context, kind == 's' ? routeFor('/salawat')! : AzkarReader(id: kind == 'm' ? 'morning' : 'evening'));
                },
              ),
            ]),
          );
        },
      ),
    );
  }

  void _share() {
    final rows = [...members]..sort((a, b) => _week(b['id']).compareTo(_week(a['id'])));
    final text = [
      'صلاة أسرتنا في آخر سبعة أيام 🕌',
      for (final m in rows) '• ${m['name']}: ${toAr(_week(m['id']))} من ٣٥ صلاة',
      '',
      '«وَأْمُرْ أَهْلَكَ بِالصَّلَاةِ وَاصْطَبِرْ عَلَيْهَا»',
      '— من تطبيق «صدقة جارية» · $appLink',
    ].join('\n');
    SharePlus.instance.share(ShareParams(text: text));
  }

  @override
  Widget build(BuildContext context) {
    if (!loaded) return const LoadingPage(title: 'صلاة الأسرة');
    final now = DateTime.now();
    String? nextKey;
    for (final k in prayerKeys) {
      if (times[k]?.isAfter(now) ?? false) {
        nextKey = k;
        break;
      }
    }
    final complete = members.where((m) => _prayed(m['id']).length == 5).length;
    final best = members.isEmpty ? null : members.reduce((a, b) => _week(b['id']) > _week(a['id']) ? b : a);
    return AppPage(
      title: 'صلاة الأسرة',
      actions: [
        if (members.isNotEmpty) IconButton(onPressed: _share, icon: const Icon(Icons.ios_share_rounded), tooltip: 'شارك صلاة الأسبوع'),
        if (members.isNotEmpty && members.length < 12) IconButton(onPressed: _add, icon: const Icon(Icons.person_add_alt_1_rounded), tooltip: 'أضف فردًا'),
      ],
      children: [
        // Header: the family, the next prayer, and how many finished today's prayers.
        Container(
          padding: const EdgeInsets.all(S.lg),
          decoration: BoxDecoration(gradient: const LinearGradient(begin: Alignment.topRight, end: Alignment.bottomLeft, colors: G.primary), borderRadius: BorderRadius.circular(R.xl), boxShadow: raisedShadow),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Icon(Icons.family_restroom_rounded, color: C.goldOnDark, size: 30),
              const SizedBox(width: S.sm),
              const Expanded(child: Text('الأسرة', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 24))),
              _Avatars(members: members),
            ]),
            Text(members.isEmpty ? 'تابعوا صلواتكم معًا وذكّروا بعضكم' : arCount(members.length, const Noun('فرد واحد', 'فردان', 'أفراد', 'فردًا')), style: const TextStyle(color: C.onPrimaryMuted, fontWeight: FontWeight.w600)),
            const SizedBox(height: S.md),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: S.md, vertical: S.sm),
              decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(R.md)),
              child: Row(children: [
                Float(child: Icon(nextKey == null ? Icons.nights_stay_rounded : Icons.wb_sunny_rounded, color: C.goldOnDark)),
                const SizedBox(width: S.sm),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(nextKey == null ? 'انتهت صلوات اليوم' : 'الصلاة القادمة: ${prayerNames[nextKey]} ${clock(times[nextKey]!)}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
                    if (members.isNotEmpty) Text('أتمّ صلوات اليوم ${toAr(complete)} من ${toAr(members.length)}', style: const TextStyle(color: C.onPrimaryMuted, fontSize: 12.5)),
                  ]),
                ),
              ]),
            ),
          ]),
        ),
        if (members.isEmpty) ...[
          AppCard(
            child: Column(children: [
              Pulse(child: Icon(Icons.groups_rounded, size: 64, color: C.primary)),
              const SizedBox(height: S.sm),
              const Text('أضف أفراد أسرتك', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18)),
              const SizedBox(height: 4),
              Text('سجّلوا صلواتكم كل يوم على هذا الهاتف، وتشجّعوا معًا. لا حساب ولا إنترنت.', textAlign: TextAlign.center, style: mutedStyle.copyWith(height: 1.7)),
              const SizedBox(height: S.md),
              AppButton('أضف فردًا من الأسرة', icon: Icons.person_add_alt_1_rounded, onPressed: _add),
              if (suggestions.isNotEmpty) ...[
                const SizedBox(height: S.md),
                Text('من «تحدي العائلة»:', style: mutedStyle),
                const SizedBox(height: 4),
                Wrap(spacing: S.sm, children: [for (final n in suggestions.take(6)) ActionChip(avatar: const Icon(Icons.add_rounded, size: 18), label: Text(n), onPressed: () => _add(n))]),
              ],
            ]),
          ),
        ] else ...[
          const SectionTitle('ذكر أسرتك'),
          Row(children: [
            for (final (i, z) in _azkar.indexed) ...[
              if (i > 0) const SizedBox(width: S.sm),
              Expanded(child: FadeIn(index: i, child: _AzkarCard(z: z, said: _said(z.$1), members: members, onTap: () => _azkarSheet(z)))),
            ],
          ]),
          if (best != null && _week(best['id']) > 0)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: S.md, vertical: S.sm),
              decoration: BoxDecoration(color: C.goldSoft, borderRadius: BorderRadius.circular(R.lg)),
              child: Row(children: [
                Swing(child: Icon(Icons.emoji_events_rounded, color: C.gold, size: 28)),
                const SizedBox(width: S.sm),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('الأكثر محافظة هذا الأسبوع', maxLines: 1, overflow: TextOverflow.ellipsis, style: mutedStyle.copyWith(fontSize: 12.5)),
                    Text('${best['name']} · ${arCount(_week(best['id']), prayersN)}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
                  ]),
                ),
              ]),
            ),
          SectionTitle('اليوم · ${weekdays[now.weekday % 7]} ${toAr(now.day)} ${gregMonths[now.month - 1]}'),
          for (final (i, m) in members.indexed)
            FadeIn(
              index: i,
              child: _MemberCard(
                member: m,
                color: _palette[(m['c'] ?? 0) as int],
                prayed: _prayed(m['id']),
                week: _week(m['id']),
                next: nextKey,
                burst: burst,
                onToggle: (p) => _toggle(m['id'], p),
                onManage: () => _manage(m),
              ),
            ),
          Text('اضغط على الصلاة بعد أدائها · اضغط على الاسم للتعديل', textAlign: TextAlign.center, style: mutedStyle.copyWith(fontSize: 12.5)),
        ],
        Container(
          padding: const EdgeInsets.all(S.md),
          decoration: BoxDecoration(color: C.primarySoft, borderRadius: BorderRadius.circular(R.lg)),
          child: Text('قال الله تعالى: «وَأْمُرْ أَهْلَكَ بِالصَّلَاةِ وَاصْطَبِرْ عَلَيْهَا» [طه: ١٣٢]. كل ما تسجّلونه يبقى على هذا الهاتف فقط.', style: TextStyle(fontSize: 13.5, height: 1.8, color: C.text)),
        ),
      ],
    );
  }
}

class _Avatars extends StatelessWidget {
  final List<Map<String, dynamic>> members;
  const _Avatars({required this.members});
  @override
  Widget build(BuildContext context) {
    final shown = members.take(4).toList();
    return SizedBox(
      width: shown.isEmpty ? 0 : 26.0 + (shown.length - 1) * 20,
      height: 30,
      child: Stack(children: [
        for (final (i, m) in shown.indexed)
          PositionedDirectional(
            start: i * 20.0,
            child: CircleAvatar(
              radius: 15,
              backgroundColor: Colors.white,
              child: CircleAvatar(radius: 13, backgroundColor: _palette[(m['c'] ?? 0) as int], child: Text('${m['name']}'.characters.first, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w900))),
            ),
          ),
      ]),
    );
  }
}

class _AzkarCard extends StatelessWidget {
  final (String, String, IconData, Color) z;
  final Set<String> said;
  final List<Map<String, dynamic>> members;
  final VoidCallback onTap;
  const _AzkarCard({required this.z, required this.said, required this.members, required this.onTap});
  @override
  Widget build(BuildContext context) {
    final (_, title, icon, color) = z;
    final all = members.isNotEmpty && members.every((m) => said.contains(m['id']));
    final names = [for (final m in members) if (said.contains(m['id'])) m['name']];
    return PressScale(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        height: 128,
        padding: const EdgeInsets.all(S.sm + 2),
        decoration: BoxDecoration(
          color: all ? Color.alphaBlend(color.withValues(alpha: 0.14), C.card) : C.card,
          borderRadius: BorderRadius.circular(R.lg),
          border: Border.all(color: all ? color : C.border, width: all ? 2 : 1),
          boxShadow: cardShadow,
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(width: 40, height: 40, decoration: BoxDecoration(color: color.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(12)), child: Icon(icon, color: color, size: 22)),
          const Spacer(),
          FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerStart, child: Text(title, maxLines: 1, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14))),
          Text(
            all ? 'ذكر الجميع ✓' : (names.isEmpty ? 'لم يُذكر بعد' : (names.length == 1 ? 'قالها ${names.first}' : 'قالها ${toAr(names.length)} من ${toAr(members.length)}')),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: all ? color : C.muted),
          ),
        ]),
      ),
    );
  }
}

class _MemberCard extends StatelessWidget {
  final Map<String, dynamic> member;
  final Color color;
  final Set<String> prayed;
  final int week, burst;
  final String? next;
  final void Function(String) onToggle;
  final VoidCallback onManage;
  const _MemberCard({required this.member, required this.color, required this.prayed, required this.week, required this.next, required this.burst, required this.onToggle, required this.onManage});

  @override
  Widget build(BuildContext context) {
    final full = prayed.length == 5;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      padding: const EdgeInsets.all(S.md),
      decoration: BoxDecoration(
        color: C.card,
        borderRadius: BorderRadius.circular(R.lg),
        border: Border.all(color: full ? color : C.border, width: full ? 2 : 1),
        boxShadow: cardShadow,
      ),
      child: Column(children: [
        InkWell(
          onTap: onManage,
          borderRadius: BorderRadius.circular(R.md),
          child: Row(children: [
            Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
              CircleAvatar(radius: 22, backgroundColor: color, child: Text('${member['name']}'.characters.first, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 18))),
              Celebration(trigger: full ? burst : 0, count: 14, spread: 70),
            ]),
            const SizedBox(width: S.md),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(member['name'], maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 17)),
                Text('${toAr(prayed.length)} من ٥ اليوم · ${toAr(week)} هذا الأسبوع', style: mutedStyle.copyWith(fontSize: 12.5)),
              ]),
            ),
            if (full) Pop(child: Icon(Icons.verified_rounded, color: color, size: 26)),
          ]),
        ),
        const SizedBox(height: S.sm),
        Row(children: [
          for (final (i, k) in prayerKeys.indexed) ...[
            if (i > 0) const SizedBox(width: 6),
            Expanded(
              child: PressScale(
                scale: 0.92,
                onTap: () => onToggle(k),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  padding: const EdgeInsets.symmetric(vertical: 7),
                  decoration: BoxDecoration(
                    color: prayed.contains(k) ? color : (k == next ? color.withValues(alpha: 0.1) : C.bg),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: prayed.contains(k) ? color : (k == next ? color.withValues(alpha: 0.6) : C.border)),
                  ),
                  child: Column(children: [
                    Icon(prayed.contains(k) ? Icons.check_rounded : Icons.circle_outlined, size: prayed.contains(k) ? 18 : 14, color: prayed.contains(k) ? Colors.white : C.muted),
                    const SizedBox(height: 2),
                    FittedBox(fit: BoxFit.scaleDown, child: Text(prayerNames[k]!, maxLines: 1, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: prayed.contains(k) ? Colors.white : C.text))),
                  ]),
                ),
              ),
            ),
          ],
        ]),
      ]),
    );
  }
}
