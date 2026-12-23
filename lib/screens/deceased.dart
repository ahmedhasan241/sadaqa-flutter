import 'dart:async';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:material_ui/material_ui.dart';
import '../data/repo.dart';
import '../routes.dart';
import 'ayah_clip_screen.dart';
import 'duas.dart';
import 'group_khatma.dart';
import '../services/anniversaries.dart';
import '../services/api.dart';
import '../services/notify.dart';
import '../services/store.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../util/names.dart';
import '../widgets/share_card.dart';
import '../widgets/motion.dart';
import '../widgets/ui.dart';

/// The date picker for a death date: 1900 to today, opening on the years when none is set yet.
Future<DateTime?> pickDeathDate(BuildContext context, {DateTime? initial}) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  return showDatePicker(
    context: context,
    initialDate: initial ?? today,
    firstDate: DateTime(1900),
    lastDate: today,
    helpText: 'تاريخ الوفاة',
    initialDatePickerMode: initial == null ? DatePickerMode.year : DatePickerMode.day,
  );
}

/// v1.62.2: asks, when the app opens (once a day), for the death dates of own names added before it was asked.
Future<void> showUndatedSheet(BuildContext context) async {
  var names = await UndatedNames.all();
  if (names.isEmpty || !context.mounted) return;
  // Taken now: the screen that opened the sheet may be gone when a date is saved.
  final messenger = ScaffoldMessenger.of(context);
  await showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: C.bg,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * 0.8),
          child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(S.lg, 0, S.lg, S.lg), children: [
            Row(children: [
              IconCircle(Icons.event_rounded, color: C.gold, bg: C.goldSoft),
              const SizedBox(width: S.md),
              const Expanded(child: Text('أضف تواريخ وفاة أحبابك', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18))),
            ]),
            const SizedBox(height: S.sm),
            Text(
              'أضفتَ هذه الأسماء قبل أن نسأل عن تاريخ الوفاة. بالتاريخ يصلك تذكير بالدعاء لهم في ذكراهم كل عام، ويصل الجميعَ للأسماء المنشورة.',
              style: mutedStyle,
            ),
            const SizedBox(height: S.md),
            for (final p in names)
              Padding(
                padding: const EdgeInsets.only(bottom: S.sm),
                child: AppCard(
                  padding: const EdgeInsets.fromLTRB(S.md, S.sm, S.sm, S.sm),
                  child: Row(children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('${p['name'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                        Text([if (p['relation'] != null) '${p['relation']}', p['gender'] == 'f' ? 'رحمها الله' : 'رحمه الله'].join(' · '), style: mutedStyle.copyWith(fontSize: 13)),
                      ]),
                    ),
                    TextButton.icon(
                      onPressed: () async {
                        final d = await pickDeathDate(ctx);
                        if (d == null) return;
                        try {
                          await UndatedNames.setDate('${p['id']}', d);
                        } catch (e) {
                          if (ctx.mounted) messenger.showSnackBar(SnackBar(content: Text(apiErrorMessage(e))));
                        }
                        names = await UndatedNames.all();
                        unawaited(Notify.sync()); // the reminder on that day, and no more «أضف التاريخ» once all are in
                        if (!ctx.mounted) return;
                        if (names.isEmpty) {
                          Navigator.pop(ctx);
                          messenger.showSnackBar(const SnackBar(content: Text('جزاك الله خيرًا، اكتملت تواريخ أحبابك')));
                        } else {
                          set(() {});
                        }
                      },
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: const Text('أضف التاريخ', maxLines: 1),
                    ),
                  ]),
                ),
              ),
            const SizedBox(height: S.xs),
            OutlinedButton(onPressed: () => Navigator.pop(ctx), child: const Text('لاحقًا', maxLines: 1)),
          ]),
        ),
      ),
    ),
  );
}

/// «تُوفّي في ١ مايو ٢٠١٩».
String diedOn(DateTime d, bool male) => '${male ? 'تُوفّي' : 'تُوفّيت'} في ${arDay(d)}';

/// «ذكرى وفاته اليوم» on a name whose death anniversary is today, else null.
Widget? annivBadge(Object? date, bool male) {
  final died = deathDay(date);
  if (died == null || anniversaryYears(died, DateTime.now()) == null) return null;
  return Container(
    margin: const EdgeInsets.only(top: 4),
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
    decoration: BoxDecoration(color: C.goldSoft, borderRadius: BorderRadius.circular(99)),
    child: Text(male ? 'ذكرى وفاته اليوم' : 'ذكرى وفاتها اليوم', style: TextStyle(color: C.gold, fontSize: 12, fontWeight: FontWeight.w700)),
  );
}

/// «أحبابنا» tab: your own list (أحبابي) and the shared list everyone prays for (ادع للجميع).
class DeceasedScreen extends StatefulWidget {
  const DeceasedScreen({super.key});
  @override
  State<DeceasedScreen> createState() => _DeceasedScreenState();
}

class _DeceasedScreenState extends State<DeceasedScreen> {
  String tab = 'mine';
  List<Map<String, dynamic>> people = [];
  List<dynamic> ideas = [];
  Map stats = {};
  // Shared list
  List public = [];
  int total = 0;
  bool loadingPublic = false;
  String q = '', publicError = '';
  String sort = 'new'; // new | prayers | random
  Timer? debounce;
  /// Death anniversaries today (own names and published ones), and the shared khatmas of this phone.
  List<Anniversary> todays = [];
  List<Map<String, dynamic>> khatmas = [];

  @override
  void initState() {
    super.initState();
    _load();
    UndatedNames.changed.addListener(_load);
  }

  @override
  void dispose() {
    UndatedNames.changed.removeListener(_load);
    debounce?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    final p = [for (final x in await Store.get<List>('deceased', [])) Map<String, dynamic>.from(x)];
    final i = await Repo.sadaqaIdeas();
    final t = await Anniversaries.today();
    final k = await GroupKhatmas.all();
    if (mounted) setState(() => (people = p, ideas = i, todays = t, khatmas = k));
    Anniversaries.refresh().then((changed) async {
      if (!changed) return;
      final t2 = await Anniversaries.today();
      if (mounted) setState(() => todays = t2);
      unawaited(Notify.sync());
    });
    Api.stats().then((s) => mounted ? setState(() => stats = s) : null).catchError((_) => <String, dynamic>{});
    _syncStatuses();
  }

  /// Approval status and everyone's prayer count for the names this phone published.
  Future<void> _syncStatuses() async {
    final ids = [for (final p in people) if (p['serverId'] != null) p['serverId'] as int];
    if (ids.isEmpty) return;
    try {
      final r = await Api.statuses(ids);
      final byId = {for (final s in r['items'] as List) s['id']: s};
      for (final p in people) {
        final s = byId[p['serverId']];
        if (s != null) {
          p['publicStatus'] = s['status'];
          p['publicPrayers'] = s['prayers'];
        }
      }
      await Store.set('deceased', people);
      if (mounted) setState(() {});
    } catch (_) {}
  }

  Future<void> _publish(Map<String, dynamic> d) async {
    // Names added before the date was asked: it is needed to publish now.
    if (deathDay(d['date']) == null) {
      final picked = await pickDeathDate(context);
      if (picked == null) return;
      d['date'] = isoDay(picked);
    }
    try {
      final r = await Api.publish(d['name'], d['gender'], d['date'] as String);
      d['serverId'] = r['id'];
      d['publicStatus'] = r['status'];
      d.remove('publishFailed');
    } catch (e) {
      // Already in the shared list, or already waiting from this phone: the name stays in «أحبابي»
      // only, with nothing to retry.
      // A name from before v1.62.6 that is not in full (the server asks for three parts) can't be sent either.
      final taken = e is ApiError && (e.code == 'already_published' || e.code == 'already_pending' || e.code == 'invalid_name');
      if (taken) {
        d.remove('publishFailed');
      } else {
        d['publishFailed'] = true;
      }
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(apiErrorMessage(e))));
    }
    await Store.set('deceased', people);
    if (mounted) setState(() {});
  }

  /// Gives a name in «أحبابي» its death date (or corrects it); a published one gets it on the server too.
  Future<void> _setDate(Map<String, dynamic> p) async {
    final picked = await pickDeathDate(context, initial: deathDay(p['date']));
    if (picked == null) return;
    p['date'] = isoDay(picked);
    await Store.set('deceased', people);
    if (mounted) setState(() {});
    if (p['serverId'] != null && p['publicStatus'] != 'rejected') {
      try {
        await Api.setDeathDate(p['serverId'] as int, p['date'] as String);
      } catch (e) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(apiErrorMessage(e))));
      }
    }
    final t = await Anniversaries.today();
    if (mounted) setState(() => todays = t);
    unawaited(Notify.sync()); // this phone's own reminder on that day
  }

  Future<void> _openAnniv(Anniversary a) async {
    final own = a.localId == null ? null : people.where((p) => '${p['id']}' == a.localId).firstOrNull;
    await go(context, DuaScreen(person: own ?? {'id': 'pub-${a.serverId}', 'serverId': a.serverId, 'name': a.name, 'gender': a.gender, 'public': true, 'date': isoDay(a.died)}));
    _load();
  }

  /// «اليوم ذكرى وفاة …» at the top of the tab.
  Widget _todayCard() {
    final one = todays.length == 1 ? todays.first : null;
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          IconCircle(Icons.local_florist_rounded, bg: C.goldSoft, color: C.gold),
          const SizedBox(width: S.md),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(one != null ? 'اليوم ذكرى وفاة ${one.name}' : 'اليوم ذكرى وفاة ${toAr(todays.length)} من أحبابنا', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
              Text(one != null ? '${one.male ? 'رحمه الله' : 'رحمها الله'}، لا ${one.male ? 'تنسَه' : 'تنسَها'} من دعائك اليوم' : 'لا تنسَهم من دعائك اليوم', style: mutedStyle),
            ]),
          ),
        ]),
        const SizedBox(height: S.sm),
        if (one != null)
          AppButton('ادعُ ${one.male ? 'له' : 'لها'}', icon: Icons.volunteer_activism_rounded, color: C.gold, onPressed: () => _openAnniv(one))
        else
          Wrap(spacing: 8, runSpacing: 8, children: [for (final a in todays) ActionChip(label: Text(a.name), onPressed: () => _openAnniv(a))]),
      ]),
    );
  }

  Future<void> _fetchPublic({bool more = false}) async {
    setState(() => (loadingPublic = true, publicError = ''));
    try {
      final r = await Api.deceasedList(q: q, offset: more ? public.length : 0, sort: sort);
      final got = r['items'] as List;
      // A random order can repeat names across pages; keep each name once.
      final seen = {for (final d in public) d['id']};
      if (mounted) setState(() => (public = more ? [...public, ...got.where((d) => !seen.contains(d['id']))] : got, total = r['total'] ?? 0));
    } catch (e) {
      if (mounted) setState(() => publicError = apiErrorMessage(e));
    }
    if (mounted) setState(() => loadingPublic = false);
  }

  static String _nameKey(String s) => plain(s).replaceAll(RegExp(r'\s+'), ' ').trim();

  /// Why [name] can't be added, or null. Your own list is checked first; a name to be published is
  /// then checked on the server: already in «ادع للجميع», or already waiting from this phone.
  Future<String?> _whyNot(String name, String g, bool publish) async {
    if (name.length < 2) return 'اكتب الاسم أولًا';
    if (!isFullName(name)) return nameNotFull;
    final key = _nameKey(name);
    final same = people.where((p) => p['gender'] == g && _nameKey('${p['name']}') == key).firstOrNull;
    if (same != null) {
      if (same['serverId'] == null || same['publicStatus'] == 'rejected') return 'هذا الاسم موجود في «أحبابي» من قبل';
      return same['publicStatus'] == 'approved' ? 'أضفت هذا الاسم من قبل، وهو منشور في «ادع للجميع»' : nameAlreadyPending;
    }
    if (!publish) return null;
    try {
      final r = await Api.checkName(name, g);
      if (r['match'] == 'approved') return nameAlreadyPublished;
      if (r['match'] == 'pending') return nameAlreadyPending;
    } catch (_) {} // offline: the server checks again when the name is sent
    return null;
  }

  Future<void> _add() async {
    final name = TextEditingController();
    var g = 'm';
    var publish = true;
    String? relation, error, dateError;
    DateTime? died;
    var checking = false;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          scrollable: true,
          title: const Text('إضافة اسم للدعاء له'),
          // A set width: the chip rows scroll sideways, and a dialog can't measure a scrolling row.
          content: SizedBox(
            width: double.maxFinite,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(
              controller: name,
              autofocus: true,
              decoration: InputDecoration(hintText: 'الاسم ثلاثيًا، مثل: محمد أحمد علي', errorText: error, errorMaxLines: 4),
              onChanged: (_) {
                if (error != null) set(() => error = null);
              },
            ),
            const SizedBox(height: 12),
            ChipBar<String>(items: const [('m', 'ذكر'), ('f', 'أنثى')], value: g, onChanged: (v) => set(() => (g = v, relation = null, error = null))),
            const SizedBox(height: 10),
            // Asked since v1.61: on that day each year the app reminds everyone (or this phone) to pray.
            InkWell(
              borderRadius: BorderRadius.circular(R.sm),
              onTap: () async {
                final d = await pickDeathDate(ctx, initial: died);
                if (d != null) set(() => (died = d, dateError = null));
              },
              child: InputDecorator(
                decoration: InputDecoration(labelText: 'تاريخ الوفاة', prefixIcon: const Icon(Icons.event_rounded), errorText: dateError, isDense: true),
                child: Text(died == null ? 'اختر تاريخ الوفاة' : arDay(died!), style: died == null ? mutedStyle : null),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                publish ? 'في هذا اليوم من كل سنة يُذكَّر الجميع بالدعاء ${g == 'm' ? 'له' : 'لها'}' : 'في هذا اليوم من كل سنة يذكّرك التطبيق بالدعاء ${g == 'm' ? 'له' : 'لها'}',
                style: mutedStyle.copyWith(fontSize: 12),
              ),
            ),
            const SizedBox(height: 8),
            Align(alignment: AlignmentDirectional.centerStart, child: Text('صلة القرابة (اختياري)', style: mutedStyle)),
            ChipBar<String?>(
              items: [
                for (final r in g == 'm' ? const ['أبي', 'جدي', 'أخي', 'ابني', 'زوجي', 'عمي', 'خالي', 'صديقي'] : const ['أمي', 'جدتي', 'أختي', 'ابنتي', 'زوجتي', 'عمتي', 'خالتي', 'صديقتي']) (r, r),
              ],
              value: relation,
              onChanged: (v) => set(() => relation = relation == v ? null : v),
            ),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: publish,
              onChanged: (v) => set(() => (publish = v ?? false, error = null)),
              title: const Text('انشره ليدعو له المسلمون', style: TextStyle(fontSize: 14)),
              subtitle: const Text('يظهر في «ادع للجميع» بعد المراجعة', style: TextStyle(fontSize: 12)),
            ),
          ])),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
            FilledButton(
              onPressed: checking
                  ? null
                  : () async {
                      // Both are said at once: the name's problem (if any) and a missing date.
                      if (died == null) set(() => dateError = 'اختر تاريخ الوفاة');
                      set(() => (checking = true, error = null));
                      final why = await _whyNot(name.text.trim(), g, publish);
                      if (!ctx.mounted) return;
                      if (why != null) {
                        set(() => (checking = false, error = why));
                        return;
                      }
                      if (died == null) {
                        set(() => checking = false);
                        return;
                      }
                      Navigator.pop(ctx, true);
                    },
              child: Text(checking ? 'جارٍ التحقق…' : 'إضافة'),
            ),
          ],
        ),
      ),
    );
    if (ok == true && name.text.trim().isNotEmpty) {
      final d = {'id': DateTime.now().millisecondsSinceEpoch.toString(), 'name': name.text.trim(), 'gender': g, 'prayers': 0, 'relation': ?relation, 'date': isoDay(died!)};
      people.add(d);
      await Store.set('deceased', people);
      setState(() {});
      if (publish) await _publish(d);
      unawaited(Notify.sync()); // this phone's own reminder on that day
    }
  }

  Widget _status(Map<String, dynamic> d) {
    if (d['publishFailed'] == true && d['serverId'] == null) {
      return GestureDetector(onTap: () => _publish(d), child: Text('لم يُنشر بعد — اضغط لإعادة المحاولة', style: TextStyle(color: C.danger, fontSize: 13)));
    }
    if (d['serverId'] == null) return const SizedBox.shrink();
    final (icon, color, text) = switch (d['publicStatus']) {
      'approved' => (Icons.check_circle_rounded, C.primary, 'منشور للجميع · دعا ${d['gender'] == 'm' ? 'له' : 'لها'} ${toAr(d['publicPrayers'] ?? 0)} من المسلمين'),
      'rejected' => (Icons.cancel_rounded, C.muted, 'لم يُقبل للنشر العام'),
      _ => (Icons.schedule_rounded, C.gold, 'بانتظار المراجعة قبل النشر للجميع'),
    };
    return Row(children: [Icon(icon, size: 16, color: color), const SizedBox(width: 4), Expanded(child: Text(text, style: TextStyle(color: color, fontSize: 13)))]);
  }

  Widget _libCard(IconData icon, String title, String sub, VoidCallback onTap) => AppCard(
        onTap: onTap,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(width: 40, height: 40, decoration: BoxDecoration(gradient: const LinearGradient(colors: G.night), borderRadius: BorderRadius.circular(13)), child: Icon(icon, color: C.goldOnDark, size: 20)),
          const SizedBox(height: 6),
          Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
          Text(sub, style: mutedStyle.copyWith(fontSize: 12.5)),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final own = people.fold<int>(0, (n, p) => n + ((p['prayers'] ?? 0) as num).toInt());
    return Scaffold(
      appBar: AppBar(title: const Text('أحبابنا')),
      body: ListView(padding: const EdgeInsets.fromLTRB(S.lg, S.sm, S.lg, 40), children: [
        HeroBanner(
          title: '«إِذَا مَاتَ الْإِنْسَانُ انْقَطَعَ عَنْهُ عَمَلُهُ إِلَّا مِنْ ثَلَاثَةٍ: إِلَّا مِنْ صَدَقَةٍ جَارِيَةٍ، أَوْ عِلْمٍ يُنْتَفَعُ بِهِ، أَوْ وَلَدٍ صَالِحٍ يَدْعُو لَهُ»',
          subtitle: 'رواه مسلم',
          stats: [
            if (stats['names'] != null) ((stats['names'] as num).toInt(), 'اسمًا في قائمة الدعاء') else (people.length, 'في قائمتك'),
            if (stats['prayers'] != null) ((stats['prayers'] as num).toInt(), 'دعوة') else (own, 'دعوة'),
          ],
        ),
        const SizedBox(height: S.md),
        if (todays.isNotEmpty) ...[_todayCard(), const SizedBox(height: S.md)],
        ChipBar<String>(items: const [('mine', 'أحبابي'), ('all', 'ادع للجميع')], value: tab, onChanged: (v) {
          setState(() => tab = v);
          if (v == 'all' && public.isEmpty) _fetchPublic();
        }),
        const SizedBox(height: S.md),
        if (tab == 'mine') ...[
          AppButton('+ إضافة اسم للدعاء له', color: C.gold, onPressed: _add),
          const SizedBox(height: S.md),
          if (people.isEmpty) ...[
            AppCard(child: Text('أضف أسماء من فقدتهم لتتذكر الدعاء لهم، وانشرها ليدعو لهم المسلمون في كل مكان.', style: mutedStyle)),
            const SizedBox(height: S.md),
          ] else
            for (final p in people) ...[
              AppCard(
                onTap: () async {
                  await go(context, DuaScreen(person: p));
                  _load();
                },
                child: Row(children: [
                  Pulse(scale: 1.1, ms: 1000, child: IconCircle(Icons.favorite_rounded, color: C.rose, bg: C.roseSoft)),
                  const SizedBox(width: S.md),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(p['name'], style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 17)),
                      Text(
                        [
                          if (p['relation'] != null) '${p['relation']}',
                          p['gender'] == 'm' ? 'رحمه الله' : 'رحمها الله',
                          // «دُعي له ٠ مرات» — the Arabic zero looks like a dot; say it in words instead.
                          switch (((p['prayers'] ?? 0) as num).toInt()) {
                            0 => 'لم تدعُ ${p['gender'] == 'm' ? 'له' : 'لها'} بعد',
                            final n => 'دعوتَ ${p['gender'] == 'm' ? 'له' : 'لها'} ${arCount(n, timesN)}',
                          },
                        ].join(' · '),
                        style: mutedStyle,
                      ),
                      if (deathDay(p['date']) case final died?)
                        Text(diedOn(died, p['gender'] != 'f'), style: mutedStyle.copyWith(fontSize: 13))
                      else
                        GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => _setDate(p),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 2),
                            child: Text('+ أضف تاريخ الوفاة', style: TextStyle(color: C.primary, fontWeight: FontWeight.w700, fontSize: 13)),
                          ),
                        ),
                      ?annivBadge(p['date'], p['gender'] != 'f'),
                      _status(p),
                    ]),
                  ),
                  Icon(Icons.chevron_right_rounded, color: C.muted),
                ]),
              ),
              const SizedBox(height: S.md),
            ],
          const SizedBox(height: S.xs),
          const SectionTitle('ختمات جماعية'),
          const SizedBox(height: S.md),
          if (khatmas.isEmpty)
            AppCard(child: Text('ابدأ ختمة جماعية من صفحة الدعاء لأي اسم، وشارك رابطها مع أهلك وأصحابك ليقرأ كل واحد جزءًا.', style: mutedStyle))
          else
            for (final k in khatmas) ...[
              AppCard(
                onTap: () async {
                  await go(context, GroupKhatmaScreen(code: k['code'] as String));
                  _load();
                },
                child: Row(children: [
                  IconCircle(Icons.menu_book_rounded, bg: C.goldSoft, color: C.gold),
                  const SizedBox(width: S.md),
                  Expanded(child: Text('ختمة لـ${k['name']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16))),
                  Icon(Icons.chevron_right_rounded, color: C.muted),
                ]),
              ),
              const SizedBox(height: S.sm),
            ],
          const SizedBox(height: S.sm),
          AppButton('انضم برابط ختمة', outline: true, icon: Icons.link_rounded, onPressed: () async {
            await joinGroupKhatma(context);
            _load();
          }),
          const SizedBox(height: S.lg),
          const SectionTitle('أدعية الأموات'),
          const SizedBox(height: S.md),
          // Side by side at the same height, whatever the length of each subtitle.
          IntrinsicHeight(
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Expanded(child: _libCard(Icons.nightlight_round, 'مكتبة أدعية الميت', 'من السنة والقرآن، للوالدين والطفل', () => go(context, const DuaShelfScreen(id: 'deceased')))),
              const SizedBox(width: S.md),
              Expanded(child: _libCard(Icons.eco_rounded, 'عند الوفاة والدفن', 'ما يقوله أهل الميت، والتعزية', () => go(context, const DuaShelfScreen(id: 'deceased', section: 'deceased-funeral')))),
            ]),
          ),
          const SizedBox(height: S.lg),
          const SectionTitle('أفكار لصدقة جارية'),
          const SizedBox(height: S.md),
          AppCard(
            child: Column(children: [
              for (final i in ideas)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Row(children: [
                    Icon(Icons.eco_rounded, color: C.gold, size: 18),
                    const SizedBox(width: S.sm),
                    Expanded(child: Text(i is String ? i : (i['title'] ?? i['text'] ?? '').toString(), style: const TextStyle(fontSize: 15))),
                  ]),
                ),
            ]),
          ),
        ] else ...[
          TextField(
            onChanged: (v) {
              q = v.trim();
              debounce?.cancel();
              debounce = Timer(const Duration(milliseconds: 300), _fetchPublic);
            },
            decoration: InputDecoration(hintText: 'ابحث عن اسم…', prefixIcon: const Icon(Icons.search_rounded), filled: true, fillColor: C.card, border: OutlineInputBorder(borderRadius: BorderRadius.circular(R.md))),
          ),
          const SizedBox(height: S.md),
          ChipBar<String>(
            items: const [('new', 'الأحدث'), ('prayers', 'الأكثر دعاءً'), ('random', 'عشوائي')],
            value: sort,
            onChanged: (v) {
              setState(() => (sort = v, public = []));
              _fetchPublic();
            },
          ),
          const SizedBox(height: S.md),
          if (publicError.isNotEmpty) ...[
            Text(publicError, textAlign: TextAlign.center),
            const SizedBox(height: S.sm),
            AppButton('إعادة المحاولة', onPressed: _fetchPublic),
            const SizedBox(height: S.md),
          ],
          if (!loadingPublic && public.isEmpty && publicError.isEmpty) ...[
            AppCard(child: Text(q.isNotEmpty ? 'لا توجد نتائج' : 'لا توجد أسماء منشورة بعد. أضف أحبابك من «أحبابي» وانشرها.', textAlign: TextAlign.center, style: mutedStyle)),
            const SizedBox(height: S.md),
          ],
          for (final d in public) ...[
            AppCard(
              onTap: () async {
                await go(context, DuaScreen(person: {'id': 'pub-${d['id']}', 'serverId': d['id'], 'name': d['name'], 'gender': d['gender'], 'public': true, 'date': d['date']}));
                _fetchPublic();
              },
              child: Row(children: [
                IconCircle(Icons.volunteer_activism_rounded, bg: C.goldSoft),
                const SizedBox(width: S.md),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(d['name'], style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 17)),
                    Text('${d['gender'] == 'm' ? 'رحمه الله' : 'رحمها الله'} · دعا ${d['gender'] == 'm' ? 'له' : 'لها'} ${toAr(d['prayers'] ?? 0)} من المسلمين', style: mutedStyle),
                    ?annivBadge(d['date'], d['gender'] == 'm'),
                  ]),
                ),
                PopupMenuButton<String>(
                  onSelected: (_) async {
                    await Api.report(d['id']).catchError((_) => <String, dynamic>{});
                    setState(() => public.remove(d));
                  },
                  itemBuilder: (_) => const [PopupMenuItem(value: 'report', child: Text('إبلاغ عن اسم غير لائق أو مكرر'))],
                ),
              ]),
            ),
            const SizedBox(height: S.md),
          ],
          if (loadingPublic) const Center(child: Padding(padding: EdgeInsets.all(S.lg), child: CircularProgressIndicator())),
          if (!loadingPublic && sort == 'random' && public.isNotEmpty) AppButton('أسماء أخرى', outline: true, icon: Icons.shuffle_rounded, onPressed: _fetchPublic)
          else if (!loadingPublic && public.length < total) AppButton('عرض المزيد', outline: true, onPressed: () => _fetchPublic(more: true)),
        ],
      ]),
    );
  }
}

/// The duas for the deceased, loaded once from assets (same file as the web app).
Future<Map<String, dynamic>> deceasedDuas() async => (await Repo.load('deceased_duas')) as Map<String, dynamic>;

String fillDua(Map d, String name, bool male) => ((male ? d['m'] : d['f']) as String).replaceAll('{n}', name);

/// «والدي»، «أمي»، «الوالدة»… — the relation names a parent (same rule as the RN app).
bool isParent(String? relation) =>
    relationIs(relation, 'والد|والدة|والدتي|والدي|أب|أبي|ابي|أبويا|بابا|أم|أمي|امي|ماما|الأب|الأم');

/// Does the relation name one of these words ('أخي|أختي|…')?
bool relationIs(String? relation, String words) =>
    // The relation starts with the word; «ابن عمي» / «بنت خالتي» (cousins) don't count as a son or daughter.
    relation != null && RegExp(r'^(ال)?(' + words + r')(\s+(?!عم|خال)\S.*)?$').hasMatch(relation.trim());

/// Sections for this person: the ones written for this relation (parents, siblings, spouse…) first,
/// and those meant for another relation left out.
List sectionsFor(List all, String? relation) {
  final parent = isParent(relation);
  bool mine(Map s) => (s['forParents'] == true && parent) || (s['rel'] != null && relationIs(relation, s['rel'] as String));
  bool other(Map s) => !mine(s) && (s['forParents'] == true || s['rel'] != null);
  return [...all.where((s) => mine(s as Map)), ...all.where((s) => !mine(s as Map) && !other(s))];
}

const _sectionIcons = {
  'parents': Icons.favorite_rounded,
  'child': Icons.local_florist_rounded,
  'funeral': Icons.eco_rounded,
  'sunnah': Icons.nightlight_round,
  'quran': Icons.menu_book_rounded,
  'general': Icons.favorite_rounded,
  'graves': Icons.eco_rounded,
  'deeds': Icons.volunteer_activism_rounded,
  'grave': Icons.dark_mode_rounded,
  'qiyama': Icons.balance_rounded,
  'jannah': Icons.park_rounded,
  'forgive': Icons.water_drop_rounded,
  'names': Icons.auto_awesome_rounded,
  'times': Icons.schedule_rounded,
  'short': Icons.bolt_rounded,
  'popular': Icons.forum_rounded,
  'siblings': Icons.people_alt_rounded,
  'spouse': Icons.favorite_rounded,
  'children': Icons.child_care_rounded,
  'grandparents': Icons.elderly_rounded,
  'friends': Icons.handshake_rounded,
  'death': Icons.eco_rounded,
  'ayat': Icons.menu_book_rounded,
};

/// One name: every dua grouped by source, tap «آمين» on each as you read it; a guided
/// one-by-one mode; deeds that reach the deceased; and sharing a call to pray for them.
class DuaScreen extends StatefulWidget {
  final Map<String, dynamic> person;
  const DuaScreen({super.key, required this.person});
  @override
  State<DuaScreen> createState() => _DuaScreenState();
}

class _DuaScreenState extends State<DuaScreen> {
  Map<String, dynamic>? data;
  String? section;
  final said = <String>{}; // "section:index" read in this sitting
  bool counted = false;

  String get name => widget.person['name'] as String;
  bool get male => widget.person['gender'] == 'm';
  String h(String m, String f) => male ? m : f;

  @override
  void initState() {
    super.initState();
    deceasedDuas().then((d) => mounted ? setState(() => data = d) : null);
  }

  List get sections => sectionsFor(data!['sections'] as List, widget.person['relation'] as String?);
  /// The guided prayer and the progress cover the du'as said for the dead person (not the burial or condolence words).
  List get guidedSections => sections.where((s) => s['guided'] != false).toList();
  /// Progress also counts the long extra sections (count:true) that the guided prayer skips.
  List get countedSections => sections.where((s) => s['guided'] != false || s['count'] == true).toList();
  int get totalDuas => countedSections.fold<int>(0, (n, s) => n + (s['duas'] as List).length);
  int get saidCount => said.where((k) => countedSections.any((s) => k.startsWith('${s['id']}:'))).length;

  Future<void> _prayed({bool pop = false}) async {
    if (counted) {
      if (pop && mounted) Navigator.pop(context);
      return;
    }
    counted = true;
    // Shared names (and own published ones) are counted on the server too.
    if (widget.person['serverId'] != null) Api.pray(widget.person['serverId']).catchError((_) => <String, dynamic>{});
    final all = [for (final x in await Store.get<List>('deceased', [])) Map<String, dynamic>.from(x)];
    for (final x in all) {
      if (x['id'] == widget.person['id']) {
        x['prayers'] = ((x['prayers'] ?? 0) as num) + 1;
        x['lastPrayed'] = DateTime.now().millisecondsSinceEpoch;
      }
    }
    await Store.set('deceased', all);
    if (!mounted) return;
    setState(() {});
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: Icon(Icons.volunteer_activism_rounded, color: C.gold, size: 48),
        title: const Text('تقبّل الله دعاءك', textAlign: TextAlign.center),
        content: Text('جعله الله نورًا ${h('له', 'لها')} في قبره، وفي ميزان حسناتك.\nادعُ ${h('له', 'لها')} كل يوم ولو بدعوة واحدة 🤍', textAlign: TextAlign.center, style: bodyStyle),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              _shareMenu();
            },
            child: const Text('ادعُ غيرك يدعو معك'),
          ),
          FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('آمين')),
        ],
      ),
    );
    if (pop && mounted) Navigator.pop(context);
  }

  /// The published name's page on the site: anyone can pray there, app or not, and it counts.
  int? get linkId => widget.person['public'] == true || widget.person['publicStatus'] == 'approved' ? widget.person['serverId'] as int? : null;

  void _shareLink() => SharePlus.instance.share(ShareParams(
        text: '🤍 ادعوا لـ$name ${h('رحمه الله', 'رحمها الله')}\n${h('اللَّهُمَّ اغْفِرْ لَهُ وَارْحَمْهُ', 'اللَّهُمَّ اغْفِرْ لَهَا وَارْحَمْهَا')}\nادعُ ${h('له', 'لها')} واضغط «دعوت ${h('له', 'لها')}» من هنا، ولو بدون تحميل أي تطبيق:\nhttps://ghars.makkah.tech/deceased/p-$linkId',
      ));

  /// «مقطع من القرآن» with the video's first slide dedicated to this person.
  void _video() => go(context, AyahClipScreen(dedication: 'صدقة جارية عن روح $name ${h('رحمه الله', 'رحمها الله')}'));

  /// Every way to ask others to pray: the link, a card, a shared khatma, a recited video.
  void _shareMenu() => showModalBottomSheet(
        context: context,
        showDragHandle: true,
        builder: (ctx) {
          Widget item(IconData icon, String title, String sub, VoidCallback f) => ListTile(
                leading: IconCircle(icon, size: 40, bg: C.goldSoft, color: C.gold),
                title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text(sub),
                onTap: () {
                  Navigator.pop(ctx);
                  f();
                },
              );
          return SafeArea(
            child: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text('ادعُ غيرك يدعو ${h('له', 'لها')}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 17)),
                const SizedBox(height: S.sm),
                if (linkId != null) item(Icons.link_rounded, 'رابط الدعاء', 'يفتح بلا تطبيق، ويُحسب دعاء كل من يدعو', _shareLink),
                item(Icons.image_rounded, 'بطاقة دعاء', 'صورة للحالة أو المحادثات', _shareCall),
                item(Icons.menu_book_rounded, 'ختمة جماعية', 'يقرأ كل واحد جزءًا حتى تتم الختمة', () => openGroupKhatma(context, widget.person)),
                item(Icons.movie_rounded, 'فيديو قرآن ${h('له', 'لها')}', 'آيات بصوت قارئ، مُهداة ${h('له', 'لها')}', _video),
                const SizedBox(height: S.md),
              ]),
            ),
          );
        },
      );

  void _shareCall() => shareCard(
        context,
        ShareContent(
          label: 'ادعوا ${h('له', 'لها')} بالرحمة',
          text: 'اللَّهُمَّ اغْفِرْ لِـ$name وَارْحَمْ${h('هُ', 'هَا')}، وَأَسْكِنْ${h('هُ', 'هَا')} الْفِرْدَوْسَ الْأَعْلَى مِنَ الْجَنَّةِ',
          source: 'لا تنسوا ${h('أخانا', 'أختنا')} $name من صالح دعائكم',
        ),
      );

  Future<void> _remove() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('حذف «$name» من قائمتك؟'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          FilledButton(style: FilledButton.styleFrom(backgroundColor: C.danger), onPressed: () => Navigator.pop(ctx, true), child: const Text('حذف')),
        ],
      ),
    );
    if (ok != true) return;
    final all = [for (final x in await Store.get<List>('deceased', [])) Map<String, dynamic>.from(x)]..removeWhere((x) => x['id'] == widget.person['id']);
    await Store.set('deceased', all);
    if (mounted) Navigator.pop(context);
  }

  void _guided() {
    final all = [
      for (final s in guidedSections)
        for (final d in s['duas'] as List) (s['title'] as String, d as Map),
    ];
    Navigator.of(context).push(MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => _GuidedDuas(name: name, male: male, duas: all, onDone: () => _prayed()),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final d = data;
    final p = widget.person;
    final prayers = ((p['publicPrayers'] ?? p['prayers'] ?? 0) as num).toInt();
    return Scaffold(
      appBar: AppBar(
        title: Text(name),
        actions: [
          IconButton(tooltip: 'شارك ليدعو الناس', onPressed: _shareMenu, icon: const Icon(Icons.share_rounded)),
          if (p['public'] != true) IconButton(tooltip: 'حذف', onPressed: _remove, icon: const Icon(Icons.delete_outline_rounded)),
        ],
      ),
      body: d == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(padding: const EdgeInsets.fromLTRB(S.lg, S.sm, S.lg, 120), children: [
              _header(prayers),
              const SizedBox(height: S.md),
              AppButton('ابدأ الدعاء ${h('له', 'لها')} دعوةً دعوة', icon: Icons.play_arrow_rounded, color: C.gold, onPressed: _guided),
              const SizedBox(height: S.sm),
              Row(children: [
                Expanded(child: AppButton('ختمة جماعية', icon: Icons.menu_book_rounded, outline: true, onPressed: () => openGroupKhatma(context, widget.person))),
                const SizedBox(width: S.sm),
                Expanded(child: AppButton('فيديو قرآن', icon: Icons.movie_rounded, outline: true, onPressed: _video)),
              ]),
              const SizedBox(height: S.md),
              ChipBar<String>(
                items: [
                  for (final s in sections) (s['id'] as String, '${s['title']}، ${toAr((s['duas'] as List).length)}'),
                  ('deeds', 'أعمال تنفعه${male ? '' : 'ا'}'),
                ],
                value: section ?? sections.first['id'] as String,
                onChanged: (v) => setState(() => section = v),
              ),
              const SizedBox(height: S.md),
              if (section == 'deeds') ..._deeds() else ..._duas(section ?? sections.first['id'] as String),
            ]),
      bottomNavigationBar: d == null
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(S.lg, S.sm, S.lg, S.sm),
                child: AppButton(counted ? 'تقبّل الله — دعوتَ ${h('له', 'لها')} اليوم ✓' : '🤲 دعوتُ ${h('له', 'لها')}', outline: counted, onPressed: () => _prayed(pop: true)),
              ),
            ),
    );
  }

  Widget _header(int prayers) {
    final rel = widget.person['relation'] as String?;
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: G.night, begin: Alignment.topRight, end: Alignment.bottomLeft),
        borderRadius: BorderRadius.circular(R.xl),
        boxShadow: raisedShadow,
      ),
      child: Stack(children: [
        Positioned.fill(child: CustomPaint(painter: StarPattern(Colors.white.withValues(alpha: 0.06)))),
        PositionedDirectional(end: 14, top: 10, child: Float(distance: 4, ms: 3600, child: Icon(Icons.nightlight_round, color: C.goldOnDark, size: 34))),
        const PositionedDirectional(start: 18, top: 0, child: Swing(degrees: 8, ms: 3800, child: Lantern(size: 24))),
        const Shine(everyMs: 5500, opacity: 0.18),
        Padding(
          padding: const EdgeInsets.fromLTRB(S.xl, S.xl, S.xl, S.lg),
          child: Column(children: [
            Text(name, textAlign: TextAlign.center, style: const TextStyle(fontFamily: F.serif, fontWeight: FontWeight.w700, color: Colors.white, fontSize: 32, height: 1.5)),
            Text([if (rel != null && rel.isNotEmpty) rel, h('رحمه الله', 'رحمها الله')].join(' · '), style: TextStyle(color: C.goldLight, fontSize: 15)),
            if (deathDay(widget.person['date']) case final died?) Text(diedOn(died, male), style: const TextStyle(color: C.onPrimaryMuted, fontSize: 13)),
            const SizedBox(height: S.md),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              // On a narrow phone or with large text, the pills shrink rather than spill over.
              Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: _pill(toAr(prayers), 'دعوة ${h('له', 'لها')}'))),
              const SizedBox(width: S.sm),
              Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: _pill('${toAr(saidCount)}/${toAr(totalDuas)}', 'قرأتها الآن'))),
            ]),
            const SizedBox(height: S.sm),
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(value: totalDuas == 0 ? 0 : saidCount / totalDuas, minHeight: 6, color: C.goldOnDark, backgroundColor: Colors.white.withValues(alpha: 0.15)),
            ),
          ]),
        ),
      ]),
    );
  }

  Widget _pill(String v, String l) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
        decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(99)),
        child: Text.rich(TextSpan(children: [
          TextSpan(text: '$v ', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
          TextSpan(text: l, style: const TextStyle(color: C.onPrimaryMuted, fontSize: 12)),
        ])),
      );

  List<Widget> _duas(String section) {
    final s = sections.firstWhere((x) => x['id'] == section, orElse: () => sections.first);
    final quran = section == 'quran';
    return [
      Row(children: [
        IconCircle(_sectionIcons[section] ?? Icons.favorite_rounded, size: 34, bg: C.goldSoft, color: C.gold),
        const SizedBox(width: S.sm),
        Expanded(child: Text(s['sub'] ?? '', style: mutedStyle)),
      ]),
      const SizedBox(height: S.md),
      for (final (i, d) in (s['duas'] as List).indexed) ...[
        _duaCard(d as Map, '$section:$i', quran),
        const SizedBox(height: S.md),
      ],
    ];
  }

  Widget _duaCard(Map d, String key, bool quran) {
    final text = fillDua(d, name, male);
    final done = said.contains(key);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      decoration: BoxDecoration(
        color: done ? C.doneTint : C.paper,
        borderRadius: BorderRadius.circular(R.md),
        border: Border.all(color: done ? C.primary.withValues(alpha: 0.5) : C.border),
        boxShadow: cardShadow,
      ),
      // Even breathing room: 16 above the title, 12 between the parts, and the action row's own
      // touch padding below (so the «آمين» button sits as far from the edge as the title does).
      padding: const EdgeInsets.fromLTRB(S.lg, S.lg, S.sm, S.xs),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsetsDirectional.only(end: S.sm),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(margin: const EdgeInsets.only(top: 3), width: 4, height: 18, decoration: BoxDecoration(color: C.gold, borderRadius: BorderRadius.circular(2))),
            const SizedBox(width: S.sm),
            Expanded(child: Text(d['title'], style: TextStyle(color: C.primary, fontWeight: FontWeight.w700, fontSize: 15, height: 1.5))),
          ]),
        ),
        const SizedBox(height: S.md),
        Padding(
          padding: const EdgeInsetsDirectional.only(end: S.sm),
          child: Text(quran ? '﴿$text﴾' : text, textAlign: TextAlign.center, style: quran ? quranStyle.copyWith(fontSize: 22) : serifStyle.copyWith(fontSize: 20.5, height: 2)),
        ),
        if (d['source'] != null)
          Padding(
            padding: const EdgeInsetsDirectional.only(top: S.xs, end: S.sm),
            child: Text(d['source'], textAlign: TextAlign.center, style: mutedStyle.copyWith(fontSize: 12)),
          ),
        const SizedBox(height: S.md),
        Padding(padding: const EdgeInsetsDirectional.only(end: S.sm), child: Divider(color: C.border, height: 1)),
        const SizedBox(height: S.xs),
        Row(children: [
          IconButton(
            tooltip: 'نسخ',
            onPressed: () {
              Clipboard.setData(ClipboardData(text: text));
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('نُسخ الدعاء')));
            },
            icon: Icon(Icons.copy_rounded, color: C.muted, size: 20),
          ),
          ShareCardButton(ShareContent(label: 'دعاء للميت', text: text, source: d['source'] ?? '', font: quran ? CardFont.quran : CardFont.serif)),
          const Spacer(),
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: done ? C.primaryFill : C.goldFill, visualDensity: VisualDensity.compact),
            onPressed: () {
              HapticFeedback.lightImpact();
              setState(() => done ? said.remove(key) : said.add(key));
            },
            icon: Icon(done ? Icons.check_circle_rounded : Icons.front_hand_rounded, size: 18),
            label: Text(done ? 'آمين ✓' : 'آمين'),
          ),
        ]),
      ]),
    );
  }

  List<Widget> _deeds() => [
        Text('أعمال يصل ثوابها إلى ${h('الميت', 'الميتة')} بإذن الله، ثابتة بالسنة:', style: mutedStyle),
        const SizedBox(height: S.md),
        for (final (i, x) in (data!['deeds'] as List).indexed) ...[
          AppCard(
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(
                width: 30,
                height: 30,
                alignment: Alignment.center,
                decoration: const BoxDecoration(gradient: LinearGradient(colors: G.gold), shape: BoxShape.circle),
                child: Text(toAr(i + 1), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
              ),
              const SizedBox(width: S.md),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(x['title'], style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                  Text(x['text'], style: serifStyle.copyWith(fontSize: 17, height: 1.8)),
                  Text(x['source'], style: mutedStyle.copyWith(fontSize: 12)),
                ]),
              ),
            ]),
          ),
          const SizedBox(height: S.md),
        ],
      ];
}

/// Full-screen, one dua at a time, with «آمين» moving to the next — then the prayer is counted.
class _GuidedDuas extends StatefulWidget {
  final String name;
  final bool male;
  final List<(String, Map)> duas;
  final VoidCallback onDone;
  const _GuidedDuas({required this.name, required this.male, required this.duas, required this.onDone});
  @override
  State<_GuidedDuas> createState() => _GuidedDuasState();
}

class _GuidedDuasState extends State<_GuidedDuas> {
  final ctl = PageController();
  int i = 0;

  void _next() {
    HapticFeedback.lightImpact();
    if (i + 1 >= widget.duas.length) {
      Navigator.pop(context);
      widget.onDone();
      return;
    }
    ctl.nextPage(duration: const Duration(milliseconds: 350), curve: Curves.easeOutCubic);
  }

  @override
  Widget build(BuildContext context) {
    final n = widget.duas.length;
    return Scaffold(
      backgroundColor: const Color(0xFF12273D),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        foregroundColor: Colors.white,
        title: Text('الدعاء لـ${widget.name}', style: const TextStyle(color: Colors.white)),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(6),
          child: TweenAnimationBuilder<double>(
            tween: Tween(end: (i + 1) / n),
            duration: const Duration(milliseconds: 300),
            builder: (_, v, _) => LinearProgressIndicator(value: v, color: C.goldOnDark, backgroundColor: Colors.white12, minHeight: 4),
          ),
        ),
      ),
      body: Stack(children: [
        Positioned.fill(child: CustomPaint(painter: StarPattern(Colors.white.withValues(alpha: 0.05)))),
        PageView.builder(
          controller: ctl,
          itemCount: n,
          onPageChanged: (v) => setState(() => i = v),
          itemBuilder: (_, k) {
            final (section, d) = widget.duas[k];
            final text = fillDua(d, widget.name, widget.male);
            final quran = section.contains('القرآن');
            return Padding(
              padding: const EdgeInsets.all(S.xl),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Text('${toAr(k + 1)} من ${toAr(n)}، $section', style: TextStyle(color: C.gold, fontWeight: FontWeight.w700)),
                const SizedBox(height: S.xs),
                Text(d['title'], textAlign: TextAlign.center, style: const TextStyle(color: C.onPrimaryMuted, fontSize: 15)),
                const SizedBox(height: S.lg),
                Flexible(
                  child: SingleChildScrollView(
                    child: Text(quran ? '﴿$text﴾' : text,
                        textAlign: TextAlign.center,
                        style: TextStyle(fontFamily: quran ? F.quran : F.serif, color: Colors.white, fontSize: 25, height: 2.1)),
                  ),
                ),
                if (d['source'] != null) Padding(padding: const EdgeInsets.only(top: S.md), child: Text(d['source'], textAlign: TextAlign.center, style: const TextStyle(color: C.onFillSoft, fontSize: 12.5))),
              ]),
            );
          },
        ),
      ]),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(S.lg),
          child: SizedBox(
            height: 56,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: C.goldFill, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(R.md))),
              onPressed: _next,
              icon: const Icon(Icons.front_hand_rounded),
              label: Text(i + 1 >= n ? 'آمين — انتهيت' : 'آمين — التالي', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            ),
          ),
        ),
      ),
    );
  }
}
