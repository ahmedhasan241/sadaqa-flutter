import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';
import '../data/repo.dart';
import '../routes.dart';
import '../services/api.dart';
import '../services/store.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../widgets/ui.dart';

/// «صدقة جارية» tab: your own list (أحبابي) and the shared list everyone prays for (ادع للجميع).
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
  Timer? debounce;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final p = [for (final x in await Store.get<List>('deceased', [])) Map<String, dynamic>.from(x)];
    final i = await Repo.sadaqaIdeas();
    if (mounted) setState(() => (people = p, ideas = i));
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
    try {
      final r = await Api.publish(d['name'], d['gender']);
      d['serverId'] = r['id'];
      d['publicStatus'] = r['status'];
      d.remove('publishFailed');
    } catch (e) {
      d['publishFailed'] = true;
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(apiErrorMessage(e))));
    }
    await Store.set('deceased', people);
    if (mounted) setState(() {});
  }

  Future<void> _fetchPublic({bool more = false}) async {
    setState(() => (loadingPublic = true, publicError = ''));
    try {
      final r = await Api.deceasedList(q: q, offset: more ? public.length : 0);
      if (mounted) setState(() => (public = more ? [...public, ...r['items']] : r['items'], total = r['total'] ?? 0));
    } catch (e) {
      if (mounted) setState(() => publicError = apiErrorMessage(e));
    }
    if (mounted) setState(() => loadingPublic = false);
  }

  Future<void> _add() async {
    final name = TextEditingController();
    var g = 'm';
    var publish = true;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: const Text('إضافة اسم للدعاء له'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: name, autofocus: true, decoration: const InputDecoration(hintText: 'الاسم، مثل: أبي محمد')),
            const SizedBox(height: 12),
            ChipBar<String>(items: const [('m', 'ذكر'), ('f', 'أنثى')], value: g, onChanged: (v) => set(() => g = v)),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: publish,
              onChanged: (v) => set(() => publish = v ?? false),
              title: const Text('انشره ليدعو له المسلمون', style: TextStyle(fontSize: 14)),
              subtitle: const Text('يظهر في «ادع للجميع» بعد المراجعة', style: TextStyle(fontSize: 12)),
            ),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('إضافة')),
          ],
        ),
      ),
    );
    if (ok == true && name.text.trim().isNotEmpty) {
      final d = {'id': DateTime.now().millisecondsSinceEpoch.toString(), 'name': name.text.trim(), 'gender': g, 'prayers': 0};
      people.add(d);
      await Store.set('deceased', people);
      setState(() {});
      if (publish) await _publish(d);
    }
  }

  Widget _status(Map<String, dynamic> d) {
    if (d['publishFailed'] == true && d['serverId'] == null) {
      return GestureDetector(onTap: () => _publish(d), child: const Text('لم يُنشر بعد — اضغط لإعادة المحاولة', style: TextStyle(color: C.danger, fontSize: 13)));
    }
    if (d['serverId'] == null) return const SizedBox.shrink();
    final (icon, color, text) = switch (d['publicStatus']) {
      'approved' => (Icons.check_circle_rounded, C.primary, 'منشور للجميع · دعا ${d['gender'] == 'm' ? 'له' : 'لها'} ${toAr(d['publicPrayers'] ?? 0)} من المسلمين'),
      'rejected' => (Icons.cancel_rounded, C.muted, 'لم يُقبل للنشر العام'),
      _ => (Icons.schedule_rounded, C.gold, 'بانتظار المراجعة قبل النشر للجميع'),
    };
    return Row(children: [Icon(icon, size: 16, color: color), const SizedBox(width: 4), Expanded(child: Text(text, style: TextStyle(color: color, fontSize: 13)))]);
  }

  @override
  Widget build(BuildContext context) {
    final own = people.fold<int>(0, (n, p) => n + ((p['prayers'] ?? 0) as num).toInt());
    return Scaffold(
      appBar: AppBar(title: const Text('صدقة جارية')),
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
        ChipBar<String>(items: const [('mine', 'أحبابي'), ('all', 'ادع للجميع')], value: tab, onChanged: (v) {
          setState(() => tab = v);
          if (v == 'all' && public.isEmpty) _fetchPublic();
        }),
        const SizedBox(height: S.md),
        if (tab == 'mine') ...[
          AppButton('+ إضافة اسم للدعاء له', color: C.gold, onPressed: _add),
          const SizedBox(height: S.md),
          if (people.isEmpty)
            const AppCard(child: Text('أضف أسماء من فقدتهم لتتذكر الدعاء لهم، وانشرها ليدعو لهم المسلمون في كل مكان.', style: mutedStyle))
          else
            for (final p in people) ...[
              AppCard(
                onTap: () async {
                  await go(context, DuaScreen(person: p));
                  _load();
                },
                child: Row(children: [
                  const IconCircle(Icons.favorite_rounded, color: C.rose, bg: C.roseSoft),
                  const SizedBox(width: S.md),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(p['name'], style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 17)),
                      Text('${p['gender'] == 'm' ? 'رحمه الله' : 'رحمها الله'} · دُعي ${p['gender'] == 'm' ? 'له' : 'لها'} ${arCount(((p['prayers'] ?? 0) as num).toInt(), timesN)}', style: mutedStyle),
                      _status(p),
                    ]),
                  ),
                  const Icon(Icons.chevron_left_rounded, color: C.muted),
                ]),
              ),
              const SizedBox(height: S.sm),
            ],
          const SectionTitle('أفكار لصدقة جارية'),
          const SizedBox(height: S.sm),
          AppCard(
            child: Column(children: [
              for (final i in ideas)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Row(children: [
                    const Icon(Icons.eco_rounded, color: C.gold, size: 18),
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
            decoration: InputDecoration(hintText: 'ابحث عن اسم…', prefixIcon: const Icon(Icons.search_rounded), filled: true, fillColor: Colors.white, border: OutlineInputBorder(borderRadius: BorderRadius.circular(R.md))),
          ),
          const SizedBox(height: S.md),
          if (publicError.isNotEmpty) ...[Text(publicError, textAlign: TextAlign.center), AppButton('إعادة المحاولة', onPressed: _fetchPublic)],
          if (!loadingPublic && public.isEmpty && publicError.isEmpty)
            AppCard(child: Text(q.isNotEmpty ? 'لا توجد نتائج' : 'لا توجد أسماء منشورة بعد. أضف أحبابك من «أحبابي» وانشرها.', textAlign: TextAlign.center, style: mutedStyle)),
          for (final d in public) ...[
            AppCard(
              onTap: () async {
                await go(context, DuaScreen(person: {'id': 'pub-${d['id']}', 'serverId': d['id'], 'name': d['name'], 'gender': d['gender'], 'public': true}));
                _fetchPublic();
              },
              child: Row(children: [
                const IconCircle(Icons.volunteer_activism_rounded, bg: C.goldSoft),
                const SizedBox(width: S.md),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(d['name'], style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 17)),
                    Text('${d['gender'] == 'm' ? 'رحمه الله' : 'رحمها الله'} · دعا ${d['gender'] == 'm' ? 'له' : 'لها'} ${toAr(d['prayers'] ?? 0)} من المسلمين', style: mutedStyle),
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
            const SizedBox(height: S.sm),
          ],
          if (loadingPublic) const Center(child: Padding(padding: EdgeInsets.all(S.lg), child: CircularProgressIndicator())),
          if (!loadingPublic && public.length < total) AppButton('المزيد', outline: true, onPressed: () => _fetchPublic(more: true)),
        ],
      ]),
    );
  }
}

class DuaScreen extends StatefulWidget {
  final Map<String, dynamic> person;
  const DuaScreen({super.key, required this.person});
  @override
  State<DuaScreen> createState() => _DuaScreenState();
}

class _DuaScreenState extends State<DuaScreen> {
  Future<void> _prayed() async {
    // Shared names (and own published ones) are counted on the server too.
    if (widget.person['serverId'] != null) Api.pray(widget.person['serverId']).catchError((_) => <String, dynamic>{});
    final all = [for (final x in await Store.get<List>('deceased', [])) Map<String, dynamic>.from(x)];
    for (final x in all) {
      if (x['id'] == widget.person['id']) x['prayers'] = ((x['prayers'] ?? 0) as num) + 1;
    }
    await Store.set('deceased', all);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تقبّل الله دعاءك 🤍')));
      Navigator.pop(context);
    }
  }

  Future<void> _remove() async {
    final all = [for (final x in await Store.get<List>('deceased', [])) Map<String, dynamic>.from(x)]..removeWhere((x) => x['id'] == widget.person['id']);
    await Store.set('deceased', all);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final n = widget.person['name'] as String;
    final m = widget.person['gender'] == 'm';
    String h(String male, String female) => m ? male : female;
    final duas = [
      ('دعاء صلاة الجنازة', 'رواه مسلم',
          m
              ? 'اللَّهُمَّ اغْفِرْ لَهُ وَارْحَمْهُ، وَعَافِهِ وَاعْفُ عَنْهُ، وَأَكْرِمْ نُزُلَهُ، وَوَسِّعْ مُدْخَلَهُ، وَاغْسِلْهُ بِالْمَاءِ وَالثَّلْجِ وَالْبَرَدِ، وَنَقِّهِ مِنَ الْخَطَايَا كَمَا نَقَّيْتَ الثَّوْبَ الْأَبْيَضَ مِنَ الدَّنَسِ، وَأَبْدِلْهُ دَارًا خَيْرًا مِنْ دَارِهِ، وَأَهْلًا خَيْرًا مِنْ أَهْلِهِ، وَزَوْجًا خَيْرًا مِنْ زَوْجِهِ، وَأَدْخِلْهُ الْجَنَّةَ، وَأَعِذْهُ مِنْ عَذَابِ الْقَبْرِ وَمِنْ عَذَابِ النَّارِ'
              : 'اللَّهُمَّ اغْفِرْ لَهَا وَارْحَمْهَا، وَعَافِهَا وَاعْفُ عَنْهَا، وَأَكْرِمْ نُزُلَهَا، وَوَسِّعْ مُدْخَلَهَا، وَاغْسِلْهَا بِالْمَاءِ وَالثَّلْجِ وَالْبَرَدِ، وَنَقِّهَا مِنَ الْخَطَايَا كَمَا نَقَّيْتَ الثَّوْبَ الْأَبْيَضَ مِنَ الدَّنَسِ، وَأَبْدِلْهَا دَارًا خَيْرًا مِنْ دَارِهَا، وَأَهْلًا خَيْرًا مِنْ أَهْلِهَا، وَأَدْخِلْهَا الْجَنَّةَ، وَأَعِذْهَا مِنْ عَذَابِ الْقَبْرِ وَمِنْ عَذَابِ النَّارِ'),
      ('في ذمتك وحبل جوارك', 'رواه أبو داود',
          'اللَّهُمَّ إِنَّ $n فِي ذِمَّتِكَ وَحَبْلِ جِوَارِكَ، ${h('فَقِهِ', 'فَقِهَا')} مِنْ فِتْنَةِ الْقَبْرِ وَعَذَابِ النَّارِ، وَأَنْتَ أَهْلُ الْوَفَاءِ وَالْحَقِّ، فَاغْفِرْ ${h('لَهُ وَارْحَمْهُ', 'لَهَا وَارْحَمْهَا')}، إِنَّكَ أَنْتَ الْغَفُورُ الرَّحِيمُ'),
      ('ارفع درجته في المهديين', 'رواه مسلم',
          'اللَّهُمَّ اغْفِرْ لِـ$n، وَارْفَعْ ${h('دَرَجَتَهُ', 'دَرَجَتَهَا')} فِي الْمَهْدِيِّينَ، وَاخْلُفْ${h('هُ فِي عَقِبِهِ', 'هَا فِي عَقِبِهَا')} فِي الْغَابِرِينَ، وَاغْفِرْ لَنَا ${h('وَلَهُ', 'وَلَهَا')} يَا رَبَّ الْعَالَمِينَ، وَافْسَحْ ${h('لَهُ فِي قَبْرِهِ', 'لَهَا فِي قَبْرِهَا')}، وَنَوِّرْ ${h('لَهُ', 'لَهَا')} فِيهِ'),
      ('دعاء عام', null,
          'اللَّهُمَّ اجْعَلْ ${h('قَبْرَهُ', 'قَبْرَهَا')} رَوْضَةً مِنْ رِيَاضِ الْجَنَّةِ، وَلَا تَجْعَلْهُ حُفْرَةً مِنْ حُفَرِ النَّارِ، اللَّهُمَّ ${h('ثَبِّتْهُ', 'ثَبِّتْهَا')} عِنْدَ السُّؤَالِ، وَآنِسْ ${h('وَحْشَتَهُ', 'وَحْشَتَهَا')}، وَاجْمَعْنَا ${h('بِهِ', 'بِهَا')} فِي الْفِرْدَوْسِ الْأَعْلَى'),
    ];
    return AppPage(
      title: n,
      actions: [if (widget.person['public'] != true) IconButton(onPressed: _remove, icon: const Icon(Icons.delete_outline_rounded))],
      children: [
        Text('${h('رحمه الله', 'رحمها الله')} — ادعُ ${h('له', 'لها')} الآن', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 18, color: C.primary)),
        for (final (title, source, text) in duas)
          AppCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(title, style: const TextStyle(color: C.gold, fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Text(text, style: serifStyle.copyWith(fontSize: 20)),
              if (source != null) Text(source, style: mutedStyle),
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: IconButton(onPressed: () => SharePlus.instance.share(ShareParams(text: '$text\n\n— من تطبيق «صدقة جارية»')), icon: const Icon(Icons.share_rounded, color: C.muted)),
              ),
            ]),
          ),
        AppButton('🤲 دعوتُ ${h('له', 'لها')}', onPressed: _prayed),
      ],
    );
  }
}
