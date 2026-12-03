import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';
import '../data/repo.dart';
import '../routes.dart';
import '../services/store.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../widgets/ui.dart';

/// «صدقة جارية» tab: the people you pray for, with duas in the right gender, and charity ideas.
class DeceasedScreen extends StatefulWidget {
  const DeceasedScreen({super.key});
  @override
  State<DeceasedScreen> createState() => _DeceasedScreenState();
}

class _DeceasedScreenState extends State<DeceasedScreen> {
  List<Map<String, dynamic>> people = [];
  List<dynamic> ideas = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final p = [for (final x in await Store.get<List>('deceased', [])) Map<String, dynamic>.from(x)];
    final i = await Repo.sadaqaIdeas();
    if (mounted) setState(() => (people = p, ideas = i));
  }

  Future<void> _add() async {
    final name = TextEditingController();
    var g = 'm';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: const Text('إضافة اسم للدعاء له'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: name, autofocus: true, decoration: const InputDecoration(hintText: 'الاسم، مثل: أبي محمد')),
            const SizedBox(height: 12),
            ChipBar<String>(items: const [('m', 'ذكر'), ('f', 'أنثى')], value: g, onChanged: (v) => set(() => g = v)),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('إضافة')),
          ],
        ),
      ),
    );
    if (ok == true && name.text.trim().isNotEmpty) {
      people.add({'id': DateTime.now().millisecondsSinceEpoch.toString(), 'name': name.text.trim(), 'gender': g, 'prayers': 0});
      await Store.set('deceased', people);
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final total = people.fold<int>(0, (n, p) => n + ((p['prayers'] ?? 0) as num).toInt());
    return Scaffold(
      appBar: AppBar(title: const Text('صدقة جارية')),
      body: ListView(padding: const EdgeInsets.fromLTRB(S.lg, S.sm, S.lg, 40), children: [
        HeroBanner(
          title: '«إِذَا مَاتَ الْإِنْسَانُ انْقَطَعَ عَنْهُ عَمَلُهُ إِلَّا مِنْ ثَلَاثَةٍ: إِلَّا مِنْ صَدَقَةٍ جَارِيَةٍ، أَوْ عِلْمٍ يُنْتَفَعُ بِهِ، أَوْ وَلَدٍ صَالِحٍ يَدْعُو لَهُ»',
          subtitle: 'رواه مسلم',
          stats: [(people.length, 'في قائمة الدعاء'), (total, 'دعوة')],
        ),
        const SizedBox(height: S.md),
        AppButton('+ إضافة اسم للدعاء له', color: C.gold, onPressed: _add),
        const SizedBox(height: S.md),
        if (people.isEmpty)
          const AppCard(child: Text('أضف أسماء من فقدتهم لتتذكر الدعاء لهم، وتصلك كل ليلة دعوة منك لهم.', style: mutedStyle))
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
      actions: [IconButton(onPressed: _remove, icon: const Icon(Icons.delete_outline_rounded))],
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
