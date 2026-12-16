import 'package:material_ui/material_ui.dart';
import '../data/repo.dart';
import '../routes.dart';
import '../services/store.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../widgets/ui.dart';
import 'did_you_know.dart';
import 'mushaf.dart';
import 'hifz.dart';
import 'listen.dart';
import 'quran_extra.dart';

/// Quran tab: continue reading + list of surahs (with search) and juz.
class QuranScreen extends StatefulWidget {
  const QuranScreen({super.key});
  @override
  State<QuranScreen> createState() => _QuranScreenState();
}

class _QuranScreenState extends State<QuranScreen> {
  Map<String, dynamic>? q;
  String query = '';
  int mode = 0; // 0 surahs, 1 juz
  int lastPage = 1;
  Set<int> virtues = {}; // surahs with an authentic virtue (surah_virtues.json)

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final data = await Repo.quran();
    final lp = (await Store.get<num>('lastPage', 1)).toInt();
    if (mounted) setState(() => (q = data, lastPage = lp));
    if (virtues.isEmpty) {
      try {
        final v = await Repo.load('surah_virtues');
        // Whole-surah virtues only (an ayah such as آية الكرسي doesn't mark its surah); a few items cover sister surahs.
        const sisters = {'muawwidhatan': [114], 'takwir': [82, 84], 'ala': [88]};
        final set = <int>{};
        for (final it in ((v['items'] as List?) ?? const []).cast<Map>()) {
          if (it['from'] != 1 || it['s'] is! num) continue;
          set.add((it['s'] as num).toInt());
          set.addAll(sisters[it['id']] ?? const []);
        }
        if (mounted) setState(() => virtues = set);
      } catch (_) {}
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = q;
    if (data == null) return const LoadingPage();
    final surahs = data['surahs'] as List;
    final juz = data['juz'] as List;
    final pageSurah = _surahOfPage(data, lastPage);
    final filtered = query.isEmpty
        ? surahs
        : surahs.where((s) => plain(s['name']).contains(plain(query)) || toAr(s['n']).contains(query) || '${s['n']}' == query).toList();

    return Scaffold(
      appBar: AppBar(title: const Text('القرآن الكريم')),
      body: ListView(padding: const EdgeInsets.fromLTRB(S.lg, S.sm, S.lg, 40), children: [
        HeroBanner(
          kicker: 'تابع القراءة',
          title: pageSurah,
          subtitle: 'صفحة ${toAr(lastPage)} من ${toAr(604)}',
          icon: Icons.menu_book_rounded,
          child: AppButton('افتح المصحف', icon: Icons.chevron_right_rounded, iconEnd: true, color: C.gold, onPressed: () async {
            await go(context, MushafScreen(page: lastPage));
            _load();
          }),
        ),
        const SizedBox(height: S.md),
        TileGrid(columns: 3, [
          Tile(colors: const [Color(0xFF557A2E), Color(0xFF2E4A17)], icon: Icons.school_rounded, label: 'الحفظ', onTap: () => go(context, const HifzScreen())),
          Tile(colors: const [Color(0xFF7A8F3A), Color(0xFF4B5A1F)], icon: Icons.search_rounded, label: 'البحث', onTap: () => go(context, const QuranSearchScreen())),
          Tile(colors: const [Color(0xFF557A2E), Color(0xFF2E4A17)], icon: Icons.chrome_reader_mode_rounded, label: 'التفسير', onTap: () => go(context, const TafsirIndexScreen())),
          Tile(colors: const [Color(0xFFCF7A4E), Color(0xFF9E4826)], icon: Icons.task_alt_rounded, label: 'الختمة', onTap: () => go(context, const KhatmaScreen())),
          Tile(colors: const [Color(0xFF3A86A8), Color(0xFF1F4F68)], icon: Icons.headphones_rounded, label: 'الاستماع', onTap: () => go(context, const ListenScreen())),
          Tile(colors: const [Color(0xFF3A86A8), Color(0xFF1F4F68)], icon: Icons.radio_rounded, label: 'الإذاعة', onTap: () => go(context, const RadioScreen())),
          Tile(colors: const [Color(0xFF5B5BA8), Color(0xFF33336E)], icon: Icons.menu_book_rounded, label: 'قصص القرآن', onTap: () => go(context, routeFor('/quran-stories')!)),
          Tile(colors: const [Color(0xFF9A7440), Color(0xFF5A3F18)], icon: Icons.auto_stories_rounded, label: 'قصص الأنبياء', onTap: () => go(context, routeFor('/prophets')!)),
          Tile(colors: const [Color(0xFF7A8F3A), Color(0xFF4B5A1F)], icon: Icons.auto_awesome_rounded, label: 'فضائل السور', onTap: () => go(context, routeFor('/surah-virtues')!)),
          Tile(colors: const [Color(0xFFC4685E), Color(0xFF8C3B33)], icon: Icons.favorite_rounded, label: 'آيات لمشاعرك', onTap: () => go(context, routeFor('/feelings')!)),
          Tile(colors: const [Color(0xFF2E6B5E), Color(0xFF173D35)], icon: Icons.record_voice_over_rounded, label: 'أحكام التجويد', onTap: () => go(context, routeFor('/tajweed')!)),
          Tile(colors: const [Color(0xFF7A4E9C), Color(0xFF4A2C66)], icon: Icons.edit_note_rounded, label: 'التسميع بالكتابة', onTap: () => go(context, routeFor('/recite-write')!)),
          Tile(colors: const [Color(0xFFCF7A4E), Color(0xFF9E4826)], icon: Icons.auto_stories_rounded, label: 'ورد البقرة', onTap: () => go(context, routeFor('/baqara')!)),
          Tile(colors: const [Color(0xFF35577A), Color(0xFF1B2F44)], icon: Icons.compare_arrows_rounded, label: 'المتشابهات', onTap: () => go(context, routeFor('/mutashabihat')!)),
          Tile(colors: const [Color(0xFF4E6B3A), Color(0xFF27391B)], icon: Icons.collections_bookmark_rounded, label: 'موضوعات القرآن', onTap: () => go(context, routeFor('/quran-topics')!)),
          Tile(colors: const [Color(0xFF6B4E8A), Color(0xFF3B2A52)], icon: Icons.emoji_objects_rounded, label: 'أمثال القرآن', onTap: () => go(context, routeFor('/amthal')!)),
          Tile(colors: const [Color(0xFF8A6A2E), Color(0xFF4F3B14)], icon: Icons.place_rounded, label: 'أماكن في القرآن', onTap: () => go(context, routeFor('/amakin')!)),
          Tile(colors: const [Color(0xFF2E6B5E), Color(0xFF163B33)], icon: Icons.campaign_rounded, label: 'نداءات المؤمنين', onTap: () => go(context, routeFor('/nidaa')!)),
          Tile(colors: const [Color(0xFF2F5F7A), Color(0xFF17323F)], icon: Icons.public_rounded, label: 'نداءات للناس', onTap: () => go(context, routeFor('/nidaa-nas')!)),
          Tile(colors: const [Color(0xFF3F5E8C), Color(0xFF1F3354)], icon: Icons.mosque_rounded, label: 'سجدات التلاوة', onTap: () => go(context, routeFor('/sajdat')!)),
          Tile(colors: const [Color(0xFF5E7A3A), Color(0xFF2F3F1C)], icon: Icons.pets_rounded, label: 'حيوانات في القرآن', onTap: () => go(context, routeFor('/hayawan')!)),
          Tile(colors: const [Color(0xFF4E7A2E), Color(0xFF294515)], icon: Icons.park_rounded, label: 'نباتات وثمار', onTap: () => go(context, routeFor('/nabat')!)),
          Tile(colors: const [Color(0xFF7A4A3A), Color(0xFF45261C)], icon: Icons.verified_rounded, label: 'أقسام القرآن', onTap: () => go(context, routeFor('/aqsam')!)),
          Tile(colors: const [Color(0xFF8A4E6B), Color(0xFF52293D)], icon: Icons.forum_rounded, label: 'أسئلة في القرآن', onTap: () => go(context, routeFor('/asila')!)),
          Tile(colors: const [Color(0xFF2E7A7A), Color(0xFF174545)], icon: Icons.checklist_rounded, label: 'وصايا القرآن', onTap: () => go(context, routeFor('/wasaya')!)),
          Tile(colors: const [Color(0xFFB0656F), Color(0xFF6B2F38)], icon: Icons.woman_rounded, label: 'نساء في القرآن', onTap: () => go(context, routeFor('/nisaa')!)),
          Tile(colors: const [Color(0xFF5B6CC0), Color(0xFF2D376E)], icon: Icons.cloud_rounded, label: 'الملائكة في القرآن', onTap: () => go(context, routeFor('/malaika')!)),
          Tile(colors: const [Color(0xFF55697A), Color(0xFF2B3742)], icon: Icons.hourglass_bottom_rounded, label: 'سنن الله', onTap: () => go(context, routeFor('/sunan')!)),
          Tile(colors: const [Color(0xFF3A9A72), Color(0xFF1C5A40)], icon: Icons.local_florist_rounded, label: 'الجنة في القرآن', onTap: () => go(context, routeFor('/jannah')!)),
          Tile(colors: const [Color(0xFF7A4A8C), Color(0xFF3E2450)], icon: Icons.balance_rounded, label: 'يوم القيامة', onTap: () => go(context, routeFor('/qiyama')!)),
          Tile(colors: const [Color(0xFF1E5F9E), Color(0xFF0D2F52)], icon: Icons.wb_sunny_rounded, label: 'آيات الكون', onTap: () => go(context, routeFor('/kawn')!)),
          Tile(colors: const [Color(0xFF2E7D5B), Color(0xFF16402E)], icon: Icons.light_rounded, label: 'محمد ﷺ في القرآن', onTap: () => go(context, routeFor('/rasul')!)),
          Tile(colors: const [Color(0xFFB04A5A), Color(0xFF6B2531)], icon: Icons.favorite_rounded, label: 'القلوب في القرآن', onTap: () => go(context, routeFor('/qulub')!)),
          Tile(colors: const [Color(0xFF4A4F6B), Color(0xFF23263A)], icon: Icons.shield_rounded, label: 'الشيطان في القرآن', onTap: () => go(context, routeFor('/shaytan')!)),
          Tile(colors: const [Color(0xFFB5452A), Color(0xFF6E2213)], icon: Icons.local_fire_department_rounded, label: 'النار في القرآن', onTap: () => go(context, routeFor('/nar')!)),
          Tile(colors: const [Color(0xFF3D8A7E), Color(0xFF1D4A43)], icon: Icons.restart_alt_rounded, label: 'التوبة في القرآن', onTap: () => go(context, routeFor('/tawba')!)),
          Tile(colors: const [Color(0xFF3A6EA5), Color(0xFF1C3A5E)], icon: Icons.history_edu_rounded, label: 'العلم في القرآن', onTap: () => go(context, routeFor('/ilm')!)),
          Tile(colors: const [Color(0xFFC07A3A), Color(0xFF7A4520)], icon: Icons.tips_and_updates_rounded, label: 'هل تعلم؟', onTap: () => go(context, const DidYouKnowScreen(category: 'quran'))),
          Tile(colors: const [Color(0xFF7A5A1E), Color(0xFF45320F)], icon: Icons.quiz_rounded, label: 'اختبار شامل', onTap: () => go(context, routeFor('/ayat-quiz')!)),
          Tile(colors: const [Color(0xFF5E6B2E), Color(0xFF333B17)], icon: Icons.style_rounded, label: 'بطاقات السور', onTap: () => go(context, routeFor('/surah-cards')!)),
          Tile(colors: const [Color(0xFF9A4A2E), Color(0xFF5A2616)], icon: Icons.movie_creation_rounded, label: 'مقطع من القرآن', onTap: () => go(context, routeFor('/ayah-clip')!)),
          Tile(colors: const [Color(0xFF8A5A2E), Color(0xFF4E3016)], icon: Icons.segment_rounded, label: 'أوائل الأرباع', onTap: () => go(context, routeFor('/arbaa')!)),
          Tile(colors: const [Color(0xFF3A6E5E), Color(0xFF1C3D33)], icon: Icons.psychology_alt_rounded, label: 'اختبار السور', onTap: () => go(context, routeFor('/surah-quiz')!)),
          Tile(colors: const [Color(0xFF2F6B4F), Color(0xFF173A2A)], icon: Icons.grid_view_rounded, label: 'خريطة قراءتي', onTap: () => go(context, routeFor('/reading-map')!)),
          Tile(colors: const [Color(0xFF6A4E8A), Color(0xFF3A2852)], icon: Icons.my_location_rounded, label: 'موضع آية', onTap: () => go(context, routeFor('/ayah-finder')!)),
          Tile(colors: const [Color(0xFF8A6A1E), Color(0xFF4E3A0C)], icon: Icons.auto_stories_rounded, label: 'سور الصلوات', onTap: () => go(context, routeFor('/prayer-surahs')!)),
          Tile(colors: const [Color(0xFF3A86A8), Color(0xFF1F4F68)], icon: Icons.insights_rounded, label: 'إحصائيات القراءة', onTap: () => go(context, routeFor('/reading-stats')!)),
          Tile(colors: const [Color(0xFF3F5527), Color(0xFF26331A)], icon: Icons.volunteer_activism_rounded, label: 'أدعية القرآن', onTap: () => go(context, routeFor('/quran-duas')!)),
          Tile(colors: const [Color(0xFF2B3A6B), Color(0xFF0B1226)], icon: Icons.healing_rounded, label: 'الرقية الشرعية', onTap: () => go(context, routeFor('/ruqyah')!)),
        ]),
        const SizedBox(height: S.md),
        TextField(
          onChanged: (v) => setState(() => query = v.trim()),
          decoration: InputDecoration(
            hintText: 'ابحث باسم السورة أو رقمها',
            prefixIcon: const Icon(Icons.search_rounded),
            filled: true,
            fillColor: C.card,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(R.md), borderSide: BorderSide(color: C.border)),
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(R.md), borderSide: BorderSide(color: C.border)),
          ),
        ),
        const SizedBox(height: S.md),
        ChipBar<int>(items: const [(0, 'السور'), (1, 'الأجزاء')], value: mode, onChanged: (v) => setState(() => mode = v)),
        const SizedBox(height: S.md),
        if (mode == 0)
          for (final s in filtered) ...[
            AppCard(
              padding: const EdgeInsets.symmetric(horizontal: S.md, vertical: S.sm),
              onTap: () => go(context, MushafScreen(page: s['page'])),
              child: Row(children: [
                _Num(s['n']),
                const SizedBox(width: S.md),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(s['name'], style: const TextStyle(fontFamily: F.quran, fontSize: 20, height: 1.9)),
                    Row(children: [
                      Text('${s['type'] == 'm' ? 'مكية' : 'مدنية'}، ${arCount(s['ayahs'], ayahsN)}', style: mutedStyle),
                      if (virtues.contains(s['n'])) ...[
                        const SizedBox(width: S.sm),
                        InkWell(
                          borderRadius: BorderRadius.circular(99),
                          onTap: () => go(context, routeFor('/surah-virtues')!),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(color: C.goldSoft, borderRadius: BorderRadius.circular(99)),
                            child: Row(mainAxisSize: MainAxisSize.min, children: [
                              Icon(Icons.auto_awesome_rounded, size: 12, color: C.gold),
                              const SizedBox(width: 3),
                              Text('لها فضل ثابت', style: TextStyle(color: C.gold, fontSize: 11, fontWeight: FontWeight.w700)),
                            ]),
                          ),
                        ),
                      ],
                    ]),
                  ]),
                ),
                Text(toAr(s['page']), style: TextStyle(color: C.gold, fontWeight: FontWeight.w700)),
              ]),
            ),
            const SizedBox(height: S.sm),
          ]
        else
          for (final j in juz) ...[
            AppCard(
              padding: const EdgeInsets.symmetric(horizontal: S.md, vertical: S.md),
              onTap: () => go(context, MushafScreen(page: j['page'])),
              child: Row(children: [
                _Num(j['n']),
                const SizedBox(width: S.md),
                Expanded(child: Text('الجزء ${toAr(j['n'])}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16))),
                Text('صفحة ${toAr(j['page'])}', style: mutedStyle),
              ]),
            ),
            const SizedBox(height: S.md),
          ],
      ]),
    );
  }
}

String _surahOfPage(Map<String, dynamic> q, int page) {
  final first = ((q['pages'] as List)[page - 1] as List).first;
  return ((q['surahs'] as List)[first[0] - 1]['name'] as String);
}

class _Num extends StatelessWidget {
  final int n;
  const _Num(this.n);
  @override
  Widget build(BuildContext context) => Container(
        width: 38,
        height: 38,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: C.goldSoft, shape: BoxShape.circle),
        child: Text(toAr(n), style: TextStyle(color: C.primary, fontWeight: FontWeight.w700, fontSize: 13)),
      );
}
