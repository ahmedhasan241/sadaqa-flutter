import 'package:material_ui/material_ui.dart';
import '../data/repo.dart';
import '../routes.dart';
import '../services/store.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../widgets/ui.dart';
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

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final data = await Repo.quran();
    final lp = (await Store.get<num>('lastPage', 1)).toInt();
    if (mounted) setState(() => (q = data, lastPage = lp));
  }

  @override
  Widget build(BuildContext context) {
    final data = q;
    if (data == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));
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
          child: AppButton('افتح المصحف', icon: Icons.chevron_left_rounded, color: C.gold, onPressed: () async {
            await go(context, MushafScreen(page: lastPage));
            _load();
          }),
        ),
        const SizedBox(height: S.md),
        TileGrid(columns: 3, [
          Tile(icon: Icons.school_rounded, label: 'الحفظ', onTap: () => go(context, const HifzScreen())),
          Tile(icon: Icons.search_rounded, label: 'البحث', onTap: () => go(context, const QuranSearchScreen())),
          Tile(icon: Icons.chrome_reader_mode_rounded, label: 'التفسير', onTap: () => go(context, const TafsirIndexScreen())),
          Tile(icon: Icons.task_alt_rounded, label: 'الختمة', onTap: () => go(context, const KhatmaScreen())),
          Tile(icon: Icons.headphones_rounded, label: 'الاستماع', onTap: () => go(context, const ListenScreen())),
          Tile(icon: Icons.radio_rounded, label: 'الإذاعة', onTap: () => go(context, const RadioScreen())),
        ]),
        const SizedBox(height: S.md),
        TextField(
          onChanged: (v) => setState(() => query = v.trim()),
          decoration: InputDecoration(
            hintText: 'ابحث باسم السورة أو رقمها',
            prefixIcon: const Icon(Icons.search_rounded),
            filled: true,
            fillColor: Colors.white,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(R.md), borderSide: const BorderSide(color: C.border)),
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(R.md), borderSide: const BorderSide(color: C.border)),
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
                    Text('${s['type'] == 'm' ? 'مكية' : 'مدنية'} · ${arCount(s['ayahs'], ayahsN)}', style: mutedStyle),
                  ]),
                ),
                Text(toAr(s['page']), style: const TextStyle(color: C.gold, fontWeight: FontWeight.w700)),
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
            const SizedBox(height: S.sm),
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
        decoration: const BoxDecoration(color: C.goldSoft, shape: BoxShape.circle),
        child: Text(toAr(n), style: const TextStyle(color: C.primary, fontWeight: FontWeight.w700, fontSize: 13)),
      );
}
