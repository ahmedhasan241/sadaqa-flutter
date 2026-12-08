import 'package:material_ui/material_ui.dart';
import '../data/repo.dart';
import '../routes.dart';
import '../services/store.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../widgets/ui.dart';
import 'prophets.dart';

const sunnahStoryColors = [Color(0xFF8A5A2B), Color(0xFF4E3114)];

/// Opens one story the Prophet ﷺ told in the shared story page.
Widget sunnahStoryPage(List<Map> all, int i) => ProphetScreen(
      all: all,
      index: i,
      readKey: 'sunnahStoriesRead',
      colors: sunnahStoryColors,
      icon: Icons.history_edu_rounded,
      footer: 'المصادر: صحيح البخاري وصحيح مسلم وسنن الترمذي وابن ماجه بأرقامها. نروي القصة بمعناها، وما بين «» من لفظ الحديث.',
    );

/// «قصص من السنة النبوية»: stories the Prophet ﷺ told — أصحاب الغار، قاتل المائة، الأبرص والأقرع والأعمى،
/// جريج، صاحب البطاقة… (assets/data/sunnah_stories.json). Each quote carries its book and number, and a
/// hadith from al-Bukhari opens whole in the hadith reader. Read ticks: Store `sunnahStoriesRead`.
class SunnahStoriesScreen extends StatefulWidget {
  const SunnahStoriesScreen({super.key});
  @override
  State<SunnahStoriesScreen> createState() => _SunnahStoriesScreenState();
}

class _SunnahStoriesScreenState extends State<SunnahStoriesScreen> {
  List<Map>? list;
  String intro = '';
  Set<String> read = {};
  String q = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final v = await Future.wait([Repo.load('sunnah_stories'), Store.get<List>('sunnahStoriesRead', [])]);
    if (!mounted) return;
    setState(() {
      list = (((v[0] as Map)['stories'] as List?) ?? const []).cast<Map>();
      intro = '${(v[0] as Map)['intro'] ?? ''}';
      read = {for (final x in v[1] as List) '$x'};
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = list;
    if (l == null) return const LoadingPage(title: 'قصص من السنة');
    final words = plain(q).split(' ').where((w) => w.isNotEmpty).toList();
    final shown = [
      for (var i = 0; i < l.length; i++)
        if (words.isEmpty || words.every(plain('${l[i]['name']} ${l[i]['title']} ${l[i]['summary']}').contains)) i,
    ];
    return AppPage(title: 'قصص من السنة', children: [
      HeroBanner(
        kicker: '«إن ثلاثة في بني إسرائيل…» · من حديث النبي ﷺ',
        title: 'قصص من السنة النبوية',
        subtitle: intro,
        icon: Icons.history_edu_rounded,
        colors: sunnahStoryColors,
        stats: [(l.length, 'قصة'), (read.length, 'قرأتها')],
      ),
      TextField(
        decoration: const InputDecoration(hintText: 'ابحث في القصص', prefixIcon: Icon(Icons.search_rounded)),
        onChanged: (v) => setState(() => q = v.trim()),
      ),
      if (shown.isEmpty) Text('لا توجد قصة بهذه الكلمات', textAlign: TextAlign.center, style: mutedStyle),
      for (final i in shown)
        AppCard(
          padding: const EdgeInsets.all(S.md),
          onTap: () async {
            await go(context, sunnahStoryPage(l, i));
            _load();
          },
          child: Row(children: [
            Container(
              width: 44,
              height: 44,
              alignment: Alignment.center,
              decoration: BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(colors: read.contains(l[i]['id']) ? G.primary : sunnahStoryColors)),
              child: read.contains(l[i]['id'])
                  ? const Icon(Icons.check_rounded, color: Colors.white)
                  : Text(toAr(i + 1), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16)),
            ),
            const SizedBox(width: S.md),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${l[i]['name'] ?? ''}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                if ('${l[i]['title'] ?? ''}'.isNotEmpty) Text('${l[i]['title']}', style: TextStyle(color: C.gold, fontWeight: FontWeight.w700, fontSize: 12.5)),
                Text('${l[i]['summary'] ?? ''}', maxLines: 2, overflow: TextOverflow.ellipsis, style: mutedStyle),
              ]),
            ),
            Icon(Icons.chevron_right_rounded, color: C.muted),
          ]),
        ),
    ]);
  }
}
