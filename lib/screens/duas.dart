import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../data/repo.dart';
import '../routes.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../widgets/motion.dart';
import '../widgets/share_card.dart';
import '../widgets/ui.dart';
import 'azkar.dart';
import 'hisn.dart';
import 'plans.dart';
import 'quran_duas.dart';

/// A shelf section: title, short description, and its du'as ({title, text, source}).
typedef LibSection = ({String id, String title, String sub, bool quran, List<Map> items});

/// Every du'a collection in the app, by shelf (same JSON files as the RN app).
class DuaLibrary {
  static Future<List<LibSection>> sunnah() async => [
        for (final s in (await Repo.load('sunnah_duas'))['sections'] as List)
          (id: s['id'] as String, title: s['title'] as String, sub: s['sub'] as String, quran: false, items: [for (final d in s['items'] as List) d as Map]),
      ];

  /// Du'as for the dead in their general form («فلان» stands for the name).
  static Future<List<LibSection>> deceased() async => [
        for (final s in (await Repo.load('deceased_duas'))['sections'] as List)
          (
            id: 'deceased-${s['id']}',
            title: s['title'] as String,
            sub: s['sub'] as String,
            quran: s['id'] == 'quran',
            items: [for (final d in s['duas'] as List) {'title': d['title'], 'source': d['source'], 'text': (d['m'] as String).replaceAll('{n}', 'فُلَان')}],
          ),
      ];

  /// The du'as quoted in the seasons of worship, one section per season.
  static Future<List<LibSection>> seasons() async {
    final all = (await Repo.load('seasons'))['SEASONS'] as Map;
    return [
      for (final e in all.entries)
        if (((e.value as Map)['duas'] as List?)?.isNotEmpty ?? false)
          (id: 'season-${e.key}', title: e.value['title'] as String, sub: e.value['subtitle'] as String, quran: false, items: [for (final d in e.value['duas'] as List) d as Map]),
    ];
  }

  static Future<({String title, List<LibSection> sections})?> shelf(String id) async => switch (id) {
        'sunnah' => (title: 'جوامع الدعاء من السنة', sections: await sunnah()),
        'deceased' => (title: 'أدعية للميت', sections: await deceased()),
        'seasons' => (title: 'أدعية المواسم', sections: await seasons()),
        _ => null,
      };

  static int count(List<LibSection> l) => l.fold(0, (n, s) => n + s.items.length);
}

/// «موسوعة الأدعية»: every collection of du'as, with one search over all of them.
class DuaLibraryScreen extends StatefulWidget {
  const DuaLibraryScreen({super.key});
  @override
  State<DuaLibraryScreen> createState() => _DuaLibraryScreenState();
}

class _DuaLibraryScreenState extends State<DuaLibraryScreen> {
  Map<String, int> counts = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final hisn = await Repo.hisn();
    var h = 0;
    for (final g in hisn['groups'] as List) {
      for (final c in g['chapters'] as List) {
        h += (c['items'] as List).length;
      }
    }
    final q = (await Repo.load('quran_duas'))['sections'] as List;
    final c = {
      'sunnah': DuaLibrary.count(await DuaLibrary.sunnah()),
      'quran': q.fold<int>(0, (n, s) => n + (s['items'] as List).length),
      'hisn': h,
      'deceased': DuaLibrary.count(await DuaLibrary.deceased()),
      'seasons': DuaLibrary.count(await DuaLibrary.seasons()),
    };
    if (mounted) setState(() => counts = c);
  }

  @override
  Widget build(BuildContext context) {
    final shelves = <(String, String, String, IconData, List<Color>, Widget)>[
      ('sunnah', 'جوامع الدعاء من السنة', 'أدعية النبي ﷺ الجامعة بأسانيد صحيحة', Icons.auto_awesome_rounded, const [Color(0xFF147A68), Color(0xFF0A4A40)], const DuaShelfScreen(id: 'sunnah')),
      ('quran', 'أدعية من القرآن', 'دعوات الأنبياء و«ربّنا» في كتاب الله', Icons.menu_book_rounded, const [Color(0xFF24486B), Color(0xFF12273D)], const QuranDuasScreen()),
      ('hisn', 'حصن المسلم كاملًا', 'أذكار اليوم والليلة وكل المناسبات', Icons.shield_rounded, const [Color(0xFFD9A955), Color(0xFF9C6A22)], const HisnScreen()),
      ('deceased', 'أدعية للميت', 'من السنة والقرآن، للوالدين والطفل، وعند الدفن والتعزية', Icons.nightlight_round, const [Color(0xFF2B2F5E), Color(0xFF141633)], const DuaShelfScreen(id: 'deceased')),
      ('seasons', 'أدعية المواسم', 'رمضان وليلة القدر وعرفة والأشهر الحرم', Icons.event_rounded, const [Color(0xFF6B4E8A), Color(0xFF3B2A52)], const DuaShelfScreen(id: 'seasons')),
    ];
    final total = counts.values.fold<int>(0, (a, b) => a + b);
    return AppPage(title: 'موسوعة الأدعية', children: [
      HeroBanner(
        kicker: 'كل الأدعية في مكان واحد',
        title: 'موسوعة الأدعية',
        subtitle: 'من القرآن والسنة الصحيحة، مرتّبة حسب الحاجة والمناسبة',
        icon: Icons.volunteer_activism_rounded,
        colors: G.night,
        stats: [if (total > 0) (total, 'دعاء وذكر')],
        child: Material(
          color: Colors.white,
          borderRadius: BorderRadius.circular(99),
          child: InkWell(
            borderRadius: BorderRadius.circular(99),
            onTap: () => go(context, const AzkarSearchScreen()),
            child: const Padding(
              padding: EdgeInsets.symmetric(horizontal: S.lg, vertical: 12),
              child: Row(children: [Icon(Icons.search_rounded, color: C.primary), SizedBox(width: S.sm), Text('ابحث في كل الأدعية والأذكار…', style: mutedStyle)]),
            ),
          ),
        ),
      ),
      const SectionTitle('المكتبة'),
      for (final (i, (id, title, sub, icon, colors, page)) in shelves.indexed)
        FadeIn(
          index: i,
          child: AppCard(
            gradient: LinearGradient(colors: colors, begin: Alignment.topRight, end: Alignment.bottomLeft),
            shine: true,
            onTap: () => go(context, page),
            child: Row(children: [
              Container(width: 48, height: 48, decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(16)), child: Icon(icon, color: C.goldSoft)),
              const SizedBox(width: S.md),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 17)),
                  Text(sub, style: const TextStyle(color: C.onPrimaryMuted, fontSize: 13)),
                ]),
              ),
              if (counts[id] != null)
                Column(children: [
                  Text(toAr(counts[id]!), style: const TextStyle(color: C.gold, fontWeight: FontWeight.w700, fontSize: 19)),
                  const Text('دعاء', style: TextStyle(color: C.onPrimaryMuted, fontSize: 11)),
                ]),
            ]),
          ),
        ),
      const SectionTitle('اختصارات'),
      TileGrid([
        Tile(icon: Icons.wb_sunny_rounded, label: 'أذكار الصباح', tint: C.gold, bg: C.goldSoft, onTap: () => go(context, const AzkarReader(id: 'morning'))),
        Tile(icon: Icons.nightlight_round, label: 'أذكار المساء', tint: C.gold, bg: C.goldSoft, onTap: () => go(context, const AzkarReader(id: 'evening'))),
        Tile(icon: Icons.checklist_rounded, label: 'خطط جاهزة', tint: C.gold, bg: C.goldSoft, onTap: () => go(context, const PlansScreen())),
      ]),
    ]);
  }
}

/// One shelf (Prophetic du'as, du'as for the dead, du'as of the seasons), by section.
class DuaShelfScreen extends StatefulWidget {
  final String id;
  final String? section;
  const DuaShelfScreen({super.key, required this.id, this.section});
  @override
  State<DuaShelfScreen> createState() => _DuaShelfScreenState();
}

class _DuaShelfScreenState extends State<DuaShelfScreen> {
  ({String title, List<LibSection> sections})? shelf;
  String? section;
  String copied = '';

  @override
  void initState() {
    super.initState();
    DuaLibrary.shelf(widget.id).then((s) {
      if (!mounted || s == null) return;
      setState(() {
        shelf = s;
        section = s.sections.any((x) => x.id == widget.section) ? widget.section : s.sections.first.id;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final sh = shelf;
    if (sh == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    final cur = sh.sections.firstWhere((x) => x.id == section, orElse: () => sh.sections.first);
    return AppPage(title: sh.title, children: [
      ChipBar<String>(items: [for (final s in sh.sections) (s.id, '${s.title} (${toAr(s.items.length)})')], value: cur.id, onChanged: (v) => setState(() => section = v)),
      Text(cur.sub, style: mutedStyle),
      if (widget.id == 'deceased')
        Container(
          padding: const EdgeInsets.all(S.sm),
          decoration: BoxDecoration(color: C.primarySoft, borderRadius: BorderRadius.circular(R.md)),
          child: const Text('ضع اسم الميت مكان «فلان»، أو أضفه في «صدقة جارية» لتظهر الأدعية باسمه.', style: TextStyle(color: C.primary, fontSize: 13)),
        ),
      for (final (i, d) in cur.items.indexed)
        FadeIn(
          key: ValueKey('${cur.id}$i'),
          index: i < 6 ? i : 6,
          child: AppCard(
            color: C.paper,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                CircleAvatar(radius: 13, backgroundColor: C.goldSoft, child: Text(toAr(i + 1), style: const TextStyle(color: C.primary, fontWeight: FontWeight.w700, fontSize: 12))),
                const SizedBox(width: S.sm),
                Expanded(child: Text(d['title'] ?? '', style: const TextStyle(color: C.primary, fontWeight: FontWeight.w700, fontSize: 15.5))),
              ]),
              const SizedBox(height: S.sm),
              Text(cur.quran ? '﴿${d['text']}﴾' : d['text'], textAlign: TextAlign.center, style: cur.quran ? const TextStyle(fontFamily: F.quran, fontSize: 21, height: 2) : serifStyle.copyWith(fontSize: 20)),
              if ((d['source'] ?? '').toString().isNotEmpty) Text(d['source'], textAlign: TextAlign.center, style: mutedStyle.copyWith(fontSize: 12.5)),
              const Divider(height: S.lg),
              Row(children: [
                IconButton(
                  tooltip: 'نسخ',
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: '${d['text']}${d['source'] != null ? '\n(${d['source']})' : ''}'));
                    setState(() => copied = '${cur.id}$i');
                  },
                  icon: Icon(copied == '${cur.id}$i' ? Icons.check_rounded : Icons.copy_rounded, color: C.muted, size: 20),
                ),
                ShareCardButton(ShareContent(label: d['title'] ?? '', text: d['text'], source: d['source'] ?? '')),
              ]),
            ]),
          ),
        ),
    ]);
  }
}

/// Screens people look for by name in the search.
const searchPlaces = <(String, String, IconData, String)>[
  ('اتجاه القبلة', 'قبله بوصله اتجاه', Icons.explore_rounded, '/qibla'),
  ('حاسبة الزكاة', 'زكاه مال ذهب نصاب', Icons.calculate_rounded, '/zakat'),
  ('المصحف', 'قران مصحف قراءه', Icons.menu_book_rounded, '/mushaf'),
  ('ختمة القرآن', 'ختمه ختم ورد', Icons.workspace_premium_rounded, '/khatma'),
  ('التفسير', 'تفسير معاني', Icons.chrome_reader_mode_rounded, '/tafsir'),
  ('الاستماع للقرآن', 'استماع قارئ تلاوه', Icons.headphones_rounded, '/listen'),
  ('المسبحة', 'تسبيح سبحه عداد', Icons.radio_button_checked_rounded, '/tasbih'),
  ('الصلاة على النبي ﷺ', 'صلاه علي النبي محمد', Icons.favorite_rounded, '/salawat'),
  ('الرقية الشرعية', 'رقيه عين حسد سحر', Icons.healing_rounded, '/ruqyah'),
  ('أسماء الله الحسنى', 'اسماء الله الحسني', Icons.star_rounded, '/names'),
  ('رمضان', 'رمضان صيام تراويح سحور افطار', Icons.nightlight_round, '/ramadan'),
  ('مواسم الطاعات', 'مواسم عشر عرفه عاشوراء', Icons.auto_awesome_rounded, '/seasons'),
  ('خطط العبادة الجاهزة', 'خطه خطط برنامج استعداد', Icons.checklist_rounded, '/plans'),
  ('موسوعة الأدعية', 'ادعيه دعاء موسوعه', Icons.volunteer_activism_rounded, '/duas'),
  ('الدعاء للمتوفين', 'ميت متوفي اموات وفاه', Icons.favorite_rounded, '/deceased'),
  ('دليل الصلاة', 'صلاه كيفيه وضوء', Icons.accessibility_new_rounded, '/prayer-guide'),
  ('التقويم الهجري', 'تقويم هجري مناسبات', Icons.calendar_month_rounded, '/calendar'),
  ('أعمال بأجور عظيمة', 'اجور اعمال فضائل', Icons.workspace_premium_rounded, '/deeds'),
  ('متابعة العبادات', 'متابعه عبادات صلوات', Icons.task_alt_rounded, '/tracker'),
  ('التنبيهات والإعدادات', 'تنبيهات اذان اعدادات منبه', Icons.notifications_rounded, '/settings'),
];
