import 'package:material_ui/material_ui.dart';
import '../data/repo.dart';
import '../routes.dart';
import '../services/store.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../widgets/ui.dart';
import 'prophets.dart';
import 'study_tools.dart' show WhoIsScreen;

const sahabaColors = [Color(0xFF2D6E8E), Color(0xFF173E52)];

/// «قصص الصحابة»: short life stories of the Companions (the ten promised Paradise, other men,
/// and women Companions) from assets/data/sahaba.json, read in the same story page as the prophets.
class SahabaScreen extends StatefulWidget {
  const SahabaScreen({super.key});
  @override
  State<SahabaScreen> createState() => _SahabaScreenState();
}

class _SahabaScreenState extends State<SahabaScreen> {
  Map? data;
  Set<String> read = {};
  String group = 'all';
  String query = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final v = await Future.wait([Repo.load('sahaba'), Store.get<List>('sahabaRead', [])]);
    if (!mounted) return;
    setState(() {
      data = v[0] as Map;
      read = {for (final x in v[1] as List) x.toString()};
    });
  }

  @override
  Widget build(BuildContext context) {
    final d = data;
    if (d == null) return const LoadingPage(title: 'قصص الصحابة');
    final all = ((d['sahaba'] as List?) ?? const []).cast<Map>();
    final q = stripTashkeel(query);
    final list = all
        .where((s) => group == 'all' || s['group'] == group || (group == 'men' && s['group'] == 'ashara'))
        .where((s) => q.isEmpty || stripTashkeel('${s['name']} ${s['title']} ${s['summary']}').contains(q))
        .toList();
    return AppPage(title: 'قصص الصحابة', children: [
      HeroBanner(
        kicker: 'رضي الله عنهم وأرضاهم',
        title: 'قصص الصحابة',
        subtitle: (d['intro'] ?? '').toString(),
        icon: Icons.groups_rounded,
        colors: sahabaColors,
        stats: [(all.length, 'صحابيًّا وصحابية'), (read.length, 'قصة قرأتها')],
      ),
      AppButton('اختبار: مَن هو؟', icon: Icons.person_search_rounded, outline: true, onPressed: () => go(context, const WhoIsScreen(sahaba: true))),
      TextField(
        onChanged: (v) => setState(() => query = v.trim()),
        decoration: const InputDecoration(hintText: 'ابحث باسم الصحابي أو لقبه', prefixIcon: Icon(Icons.search_rounded)),
      ),
      ChipBar<String>(
        items: const [('all', 'الكل'), ('ashara', 'العشرة المبشرون بالجنة'), ('men', 'الصحابة'), ('women', 'الصحابيات')],
        value: group,
        onChanged: (v) => setState(() => group = v),
      ),
      if (list.isEmpty) Padding(padding: const EdgeInsets.all(S.xl), child: Text('لا نتائج', textAlign: TextAlign.center, style: mutedStyle)),
      for (var i = 0; i < list.length; i++)
        AppCard(
          padding: const EdgeInsets.all(S.md),
          onTap: () async {
            await go(
              context,
              ProphetScreen(
                all: list,
                index: i,
                readKey: 'sahabaRead',
                ayatTitle: 'من القرآن',
                colors: sahabaColors,
                icon: Icons.groups_rounded,
                footer: 'المصادر: القرآن الكريم وصحيح السنة وكتب السير المعتمدة. رضي الله عن الصحابة أجمعين.',
              ),
            );
            _load();
          },
          child: Row(children: [
            Container(
              width: 44,
              height: 44,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(colors: read.contains(list[i]['id']) ? G.primary : (list[i]['group'] == 'women' ? G.rose : sahabaColors)),
              ),
              child: read.contains(list[i]['id'])
                  ? const Icon(Icons.check_rounded, color: Colors.white)
                  : Icon(list[i]['group'] == 'women' ? Icons.face_3_rounded : Icons.person_rounded, color: Colors.white),
            ),
            const SizedBox(width: S.md),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${list[i]['name'] ?? ''}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5)),
                Row(children: [
                  if (list[i]['group'] == 'ashara')
                    Container(
                      margin: const EdgeInsetsDirectional.only(end: 6),
                      padding: const EdgeInsets.symmetric(horizontal: 7),
                      decoration: BoxDecoration(color: C.goldSoft, borderRadius: BorderRadius.circular(99)),
                      child: Text('مبشّر بالجنة', style: TextStyle(color: C.gold, fontWeight: FontWeight.w700, fontSize: 11)),
                    ),
                  Expanded(child: Text('${list[i]['title'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: C.primary, fontWeight: FontWeight.w700, fontSize: 12.5))),
                ]),
                Text('${list[i]['summary'] ?? ''}', maxLines: 2, overflow: TextOverflow.ellipsis, style: mutedStyle),
              ]),
            ),
            Icon(Icons.chevron_right_rounded, color: C.muted),
          ]),
        ),
      if (all.isNotEmpty) Text('${toAr(read.length)} من ${toAr(all.length)} قصة مقروءة', textAlign: TextAlign.center, style: mutedStyle.copyWith(fontSize: 12)),
    ]);
  }
}
