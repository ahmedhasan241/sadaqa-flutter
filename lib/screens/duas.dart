import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../data/repo.dart';
import '../routes.dart';
import '../services/store.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../widgets/motion.dart';
import '../widgets/share_card.dart';
import '../widgets/ui.dart';
import 'azkar.dart';
import 'hisn.dart';
import 'plans.dart';
import 'quran_duas.dart';
import 'search.dart';
import '../util/days.dart';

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

  /// Du'as starred from any shelf, newest first.
  static Future<List<Map>> favs() async => [for (final d in await Store.get<List>('favLibDuas', [])) Map.from(d as Map)];

  static Future<bool> toggleFav(Map d) async {
    final l = await favs();
    final i = l.indexWhere((x) => x['text'] == d['text']);
    i >= 0 ? l.removeAt(i) : l.insert(0, {'title': d['title'], 'text': d['text'], 'source': d['source']});
    await Store.set('favLibDuas', l);
    return i < 0;
  }

  /// One Prophetic du'a per day, the same for everyone on that date.
  static Future<Map> ofTheDay() async {
    final all = [for (final s in await sunnah()) ...s.items];
    final now = DateTime.now();
    final day = dayOfYear(now) + now.year * 366;
    return all[day % all.length];
  }

  static Future<({String title, List<LibSection> sections})?> shelf(String id) async => switch (id) {
        'fav' => (title: 'أدعيتي المفضلة', sections: [(id: 'fav', title: 'المفضلة', sub: 'ما حفظته بالنجمة من كل الرفوف — اضغط النجمة مرة أخرى لإزالته', quran: false, items: await favs())]),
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
  Map? today;
  int favCount = 0;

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
    final t = await DuaLibrary.ofTheDay();
    final fc = (await DuaLibrary.favs()).length;
    if (mounted) setState(() => (counts = c, today = t, favCount = fc));
  }

  @override
  Widget build(BuildContext context) {
    final shelves = <(String, String, String, IconData, List<Color>, Widget)>[
      ('sunnah', 'جوامع الدعاء من السنة', 'المغفرة والهداية والكرب والشفاء والأهل والثناء — بأسانيد صحيحة', Icons.auto_awesome_rounded, const [Color(0xFF536628), Color(0xFF445622)], const DuaShelfScreen(id: 'sunnah')),
      ('quran', 'أدعية من القرآن', 'دعوات الأنبياء و«ربّنا» في كتاب الله', Icons.menu_book_rounded, G.night, const QuranDuasScreen()),
      ('hisn', 'حصن المسلم كاملًا', 'أذكار اليوم والليلة وكل المناسبات', Icons.shield_rounded, G.gold, const HisnScreen()),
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
          color: C.card,
          borderRadius: BorderRadius.circular(99),
          child: InkWell(
            borderRadius: BorderRadius.circular(99),
            onTap: () => go(context, const UniversalSearchScreen(group: SearchGroup.duas)),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: S.lg, vertical: 12),
              child: Row(children: [Icon(Icons.search_rounded, color: C.primary), SizedBox(width: S.sm), Text('ابحث في كل الأدعية والأذكار…', style: mutedStyle)]),
            ),
          ),
        ),
      ),
      if (today != null) _DuaOfDay(today!),
      if (favCount > 0)
        AppCard(
          onTap: () async {
            await go(context, const DuaShelfScreen(id: 'fav'));
            _load();
          },
          child: Row(children: [
            IconCircle(Icons.star_rounded, color: C.gold, bg: C.goldSoft),
            const SizedBox(width: S.md),
            const Expanded(child: Text('أدعيتي المفضلة', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16))),
            Text(toAr(favCount), style: TextStyle(color: C.primary, fontWeight: FontWeight.w700, fontSize: 18)),
            Icon(Icons.chevron_right_rounded, color: C.muted),
          ]),
        ),
      const SectionTitle('المكتبة'),
      for (final (i, (id, title, sub, icon, colors, page)) in shelves.indexed)
        FadeIn(
          index: i,
          child: AppCard(
            gradient: LinearGradient(colors: colors, begin: Alignment.topRight, end: Alignment.bottomLeft),
            shine: true,
            onTap: () async {
              await go(context, page);
              _load();
            },
            child: Row(children: [
              Container(width: 48, height: 48, decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(16)), child: Icon(icon, color: C.goldLight)),
              const SizedBox(width: S.md),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 17)),
                  Text(sub, style: const TextStyle(color: C.onPrimaryMuted, fontSize: 13)),
                ]),
              ),
              if (counts[id] != null)
                Column(children: [
                  Text(toAr(counts[id]!), style: TextStyle(color: C.goldLight, fontWeight: FontWeight.w700, fontSize: 19)),
                  const Text('دعاء', style: TextStyle(color: C.onPrimaryMuted, fontSize: 11)),
                ]),
            ]),
          ),
        ),
      AppCard(
        onTap: () => go(context, routeFor('/dua-guide')!),
        child: Row(children: [
          IconCircle(Icons.back_hand_rounded, color: C.gold, bg: C.goldSoft),
          SizedBox(width: S.md),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('آداب الدعاء وأوقات الإجابة', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
            Text('متى يُستجاب الدعاء؟ وكيف تدعو؟ — بالأدلة الصحيحة', style: mutedStyle),
          ])),
          Icon(Icons.chevron_right_rounded, color: C.muted),
        ]),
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
  double font = 20;
  Set<String> favs = {};

  @override
  void initState() {
    super.initState();
    Store.get<num>('duaFont', 20).then((v) => mounted ? setState(() => font = v.toDouble()) : null);
    _load();
  }

  Future<void> _load() async {
    final s = await DuaLibrary.shelf(widget.id);
    final f = {for (final d in await DuaLibrary.favs()) d['text'] as String};
    if (!mounted || s == null) return;
    setState(() {
      shelf = s;
      favs = f;
      section = s.sections.any((x) => x.id == (section ?? widget.section)) ? (section ?? widget.section) : s.sections.first.id;
    });
  }

  Future<void> _font(double d) async {
    HapticFeedback.selectionClick();
    setState(() => font = (font + d).clamp(16.0, 30.0));
    await Store.set('duaFont', font);
  }

  @override
  Widget build(BuildContext context) {
    final sh = shelf;
    if (sh == null) return const LoadingPage();
    final cur = sh.sections.firstWhere((x) => x.id == section, orElse: () => sh.sections.first);
    return AppPage(title: sh.title, actions: [
      IconButton(tooltip: 'تصغير الخط', onPressed: font > 16 ? () => _font(-2) : null, icon: const Icon(Icons.text_decrease_rounded)),
      IconButton(tooltip: 'تكبير الخط', onPressed: font < 30 ? () => _font(2) : null, icon: const Icon(Icons.text_increase_rounded)),
    ], children: [
      if (sh.sections.length > 1) ChipBar<String>(items: [for (final s in sh.sections) (s.id, '${s.title} (${toAr(s.items.length)})')], value: cur.id, onChanged: (v) => setState(() => section = v)),
      Text(cur.sub, style: mutedStyle),
      if (cur.items.isEmpty) AppCard(child: Text('لا شيء هنا بعد — اضغط النجمة على أي دعاء ليظهر هنا.', textAlign: TextAlign.center, style: mutedStyle)),
      if (widget.id == 'deceased')
        Container(
          padding: const EdgeInsets.all(S.sm),
          decoration: BoxDecoration(color: C.primarySoft, borderRadius: BorderRadius.circular(R.md)),
          child: Text('ضع اسم الميت مكان «فلان»، أو أضفه في «أحبابنا» لتظهر الأدعية باسمه.', style: TextStyle(color: C.primary, fontSize: 13)),
        ),
      for (final (i, d) in cur.items.indexed)
        FadeIn(
          key: ValueKey('${cur.id}$i'),
          index: i < 6 ? i : 6,
          child: AppCard(
            color: C.paper,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                CircleAvatar(radius: 13, backgroundColor: C.goldSoft, child: Text(toAr(i + 1), style: TextStyle(color: C.primary, fontWeight: FontWeight.w700, fontSize: 12))),
                const SizedBox(width: S.sm),
                Expanded(child: Text(d['title'] ?? '', style: TextStyle(color: C.primary, fontWeight: FontWeight.w700, fontSize: 15.5))),
              ]),
              const SizedBox(height: S.sm),
              Text(cur.quran ? '﴿${d['text']}﴾' : d['text'], textAlign: TextAlign.center, style: cur.quran ? TextStyle(fontFamily: F.quran, fontSize: font + 1, height: 2) : serifStyle.copyWith(fontSize: font)),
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
                const Spacer(),
                IconButton(
                  tooltip: 'المفضلة',
                  onPressed: () async {
                    final on = await DuaLibrary.toggleFav(d);
                    on ? HapticFeedback.lightImpact() : HapticFeedback.selectionClick();
                    widget.id == 'fav' ? _load() : setState(() => on ? favs.add(d['text']) : favs.remove(d['text']));
                  },
                  icon: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 280),
                    transitionBuilder: (c, a) => ScaleTransition(scale: CurvedAnimation(parent: a, curve: Curves.easeOutBack), child: c),
                    child: Icon(favs.contains(d['text']) ? Icons.star_rounded : Icons.star_border_rounded, key: ValueKey(favs.contains(d['text'])), color: C.gold, size: 24),
                  ),
                ),
              ]),
            ]),
          ),
        ),
    ]);
  }
}

/// Screens people look for by name in the search.
const searchPlaces = <(String, String, IconData, String)>[
  ('تقريري الأسبوعي', 'تقرير اسبوعي اسبوع ملخص صلوات اذكار قران صفحات انجاز مقارنه الاسبوع الماضي', Icons.assessment_rounded, '/weekly-report'),
  ('حصاد الشهر', 'حصاد الشهر تقرير شهري ملخص صلوات عادات صفحات مقارنه الشهر الماضي احصائيات', Icons.insights_rounded, '/month-report'),
  ('حصاد السنة', 'حصاد السنه تقرير سنوي ملخص صلوات عادات شهور مقارنه احصائيات العام', Icons.calendar_view_month_rounded, '/year-report'),
  ('أرقامي القياسية', 'ارقامي القياسيه رقم قياسي اطول سلسله افضل شهر اكثر يوم قراءه انجازاتي', Icons.emoji_events_rounded, '/records'),
  ('أيامي في الأسبوع', 'ايامي في الاسبوع ايام الاسبوع اعلى يوم اقل يوم متوسط الصلوات القراءه العادات الاختبارات نمط الاسبوع', Icons.calendar_view_week_rounded, '/week-pattern'),
  ('أهداف الأسبوع', 'اهداف الاسبوع هدف اسبوعي صلوات صفحات عادات اسئله تقدمي هذا الاسبوع', Icons.flag_rounded, '/week-goals'),
  ('أسابيعي الثمانية', 'اسابيعي الثمانيه مجموع كل اسبوع مقارنه الاسابيع تقدمي اسبوعا باسبوع صلوات قراءه عادات', Icons.stacked_bar_chart_rounded, '/week-trend'),
  ('سجلّ يومي', 'سجل يومي ماذا فعلت يوم سجل اليوم صلوات عادات قراءه اختبارات يوم سابق', Icons.event_note_rounded, '/day-log'),
  ('سنن النوم', 'سنن النوم اذكار النوم قبل النوم الوضوء النوم علي الشق الايمن المعوذات ايه الكرسي', Icons.bedtime_rounded, '/sleep-sunnah'),
  ('سجلّ صدقاتي', 'سجل صدقات صدقه صدقاتي تصدق مال طعام كسوه كلمه طيبه ابتسامه اماطه الاذي', Icons.volunteer_activism_rounded, '/sadaqat-log'),
  ('غِراس الجنة', 'غراس الجنه غرس شجر شجره نخله نخل جنه حديقه بستان حديقتي تسبيح سبحان الله العظيم وبحمده', Icons.park_rounded, '/garden'),
  ('أعمالٌ يجري أجرها', 'اعمال يجري اجرها صدقه جاريه علم ينتفع به ولد صالح مصحف مسجد ابن السبيل نهر سقيا بعد الموت اجر مستمر', Icons.all_inclusive_rounded, '/lasting-deeds'),
  ('احفظ الأربعين', 'حفظ الاربعين النوويه احاديث نووي اخفاء الكلمات مراجعه مجدوله تسميع', Icons.psychology_rounded, '/nawawi-hifz'),
  ('صلاة الأسرة', 'صلاه الاسره العائله الاهل الابناء الاولاد الزوجه متابعه صلوات اسرتي اذكار جماعيه', Icons.family_restroom_rounded, '/family-prayers'),
  ('ورد البقرة اليومي', 'سوره البقره ورد يومي كل يوم بعد كل صلاه خمسه اجزاء', Icons.auto_stories_rounded, '/baqara'),
  ('التسميع بالكتابة', 'تسميع كتابه اكتب الايه حفظ مراجعه اختبار تثبيت الحفظ', Icons.edit_note_rounded, '/recite-write'),
  ('إحصائيات القراءة', 'احصائيات احصاءات القراءه ورد يومي صفحات هدف عدد الصفحات سلسله ايام', Icons.insights_rounded, '/reading-stats'),
  ('أوائل الأرباع', 'اوائل الارباع ربع الحزب احزاب حزب اجزاء بدايات الارباع حفظ مراجعه تثبيت اختبار', Icons.segment_rounded, '/arbaa'),
  ('بطاقات السور', 'بطاقات السور معلومات السوره عدد الايات صفحات ترتيب مكيه مدنيه سجده اول ايه', Icons.style_rounded, '/surah-cards'),
  ('مقطع من القرآن', 'مقطع من القران فيديو ايات تلاوه قارئ شيخ مشاركه صوره ستوري ريلز حاله واتساب تحديد ايات المنشاوي الحصري عبد الباسط', Icons.movie_creation_rounded, '/ayah-clip'),
  ('اختبار السور', 'اختبار السور مسابقه اسئله عدد الايات ترتيب السوره السوره التاليه الجزء', Icons.psychology_alt_rounded, '/surah-quiz'),
  ('خريطة قراءتي', 'خريطه القراءه صفحات المصحف ما قراته الاجزاء تقدم الختمه', Icons.grid_view_rounded, '/reading-map'),
  ('متى أختم؟', 'متى اختم توقع الختمه موعد ختم القران معدل القراءه صفحات في اليوم الصفحات الباقيه', Icons.event_available_rounded, '/khatma-forecast'),
  ('قراءتي بالسور', 'قراءتي بالسور تقدم السور سور مكتمله سور ناقصه ما قراته من كل سوره صفحات السوره', Icons.format_list_numbered_rtl_rounded, '/surah-progress'),
  ('يوميات القراءة', 'يوميات القراءه سجل القراءه ايام القراءه صفحات كل يوم ما قراته في المصحف', Icons.auto_stories_rounded, '/reading-log'),
  ('موضع آية', 'موضع ايه رقم الايه اين الايه صفحه جزء حزب ربع اذهب الي ايه ايه عشوائيه', Icons.my_location_rounded, '/ayah-finder'),
  ('رتّب الآيات', 'رتب الايات ترتيب لعبه حفظ مراجعه جزء عم تسميع', Icons.sort_rounded, '/ayah-order'),
  ('الكلمة الناقصة', 'الكلمه الناقصه اكمل الايه لعبه حفظ مراجعه جزء عم تسميع اختبار', Icons.space_bar_rounded, '/missing-word'),
  ('الآية التالية', 'الايه التاليه ما بعدها اكمل لعبه حفظ مراجعه جزء عم تسميع اختبار', Icons.skip_next_rounded, '/next-ayah'),
  ('سور الصلوات', 'سور الصلوات ما يقرا في الصلاه الفجر الجمعه العيد المغرب العشاء الوتر سنه الفجر ركعتي الطواف السجده الانسان الاعلي الغاشيه', Icons.auto_stories_rounded, '/prayer-surahs'),
  ('اتجاه القبلة', 'قبله بوصله اتجاه', Icons.explore_rounded, '/qibla'),
  ('القبلة بالشمس', 'القبله بالشمس ظل الشمس تعامد الشمس على الكعبه القبله بدون بوصله', Icons.wb_sunny_rounded, '/qibla'),
  ('مواقيت الصلاة وجدول الشهر', 'مواقيت صلاه جدول شهر امساكيه ضحي منتصف الليل ثلث الليل الاخير اوقات النهي الكراهه', Icons.schedule_rounded, '/prayer-times'),
  ('إمساكية رمضان', 'امساكيه رمضان سحور افطار امساك', Icons.nightlight_round, '/imsakiya'),
  ('طريقة حساب المواقيت', 'طريقه حساب مواقيت هيئه مصريه ام القري حنفي عصر تعديل دقائق', Icons.tune_rounded, '/prayer-calc'),
  ('المساجد القريبة', 'مساجد مسجد جامع قريب قريبه خريطه', Icons.mosque_rounded, '/mosques'),
  ('سنن يوم الجمعة وساعة الإجابة', 'جمعه الجمعه سنن غسل طيب تبكير خطبه انصات الكهف ساعه الاجابه صلاه علي النبي يوم الجمعه', Icons.mosque_rounded, '/jumuah'),
  ('الأحاديث القدسية بشرحها', 'احاديث قدسيه حديث قدسي قال الله تعالى شرح', Icons.auto_awesome_rounded, '/qudsi'),
  ('دعواتي — قائمة دعائي الخاصة', 'دعواتي دعائي قائمه دعوات استجابه استجيبت جلسه دعاء امنيه حاجه', Icons.volunteer_activism_rounded, '/my-duas'),
  ('آيات وأدعية لمشاعرك', 'مشاعر مشاعري حزن حزين قلق خوف ضيق هم غضب وحده يأس فرح شكر اكتئاب توتر طمانينه', Icons.favorite_rounded, '/feelings'),
  ('المتون المشروحة بالصوت', 'متون متن مشروح مشروحه شرح صوتي دروس صوتيه عقيده ابن عثيمين العثيمين نونيه ثلاثه الاصول كتاب التوحيد', Icons.history_edu_rounded, '/matn'),
  ('ثلاثة الأصول بشرح ابن عثيمين صوتًا', 'ثلاثه الاصول الاصول الثلاثه محمد بن عبد الوهاب ابن عثيمين العثيمين شرح عقيده معرفه الرب الدين النبي', Icons.menu_book_rounded, '/matn/usul'),
  ('كتاب التوحيد بشرح ابن عثيمين صوتًا', 'كتاب التوحيد توحيد محمد بن عبد الوهاب ابن عثيمين العثيمين شرح عقيده شرك شفاعه رقي تمائم', Icons.menu_book_rounded, '/matn/tawhid'),
  ('النونية بشرح ابن عثيمين صوتًا', 'النونيه نونيه ابن القيم الكافيه الشافيه قصيده شعر ابيات ابن عثيمين العثيمين شرح عقيده اسماء صفات دروس صوتيه', Icons.history_edu_rounded, '/matn/nuniyya'),
  ('الأربعون النووية مع الشرح', 'الاربعين الاربعون النوويه النووي شرح حفظ احاديث جوامع الكلم', Icons.format_list_numbered_rtl_rounded, '/nawawi'),
  ('قصص القرآن', 'قصص القران اصحاب الكهف ذو القرنين لقمان قارون الخضر ملكه سبا اصحاب الفيل الاخدود طالوت جالوت', Icons.menu_book_rounded, '/quran-stories'),
  ('فضائل السور والآيات', 'فضل فضائل سوره سور ايه الكرسي الملك الكهف البقره الاخلاص المعوذتين يس الواقعه', Icons.auto_awesome_rounded, '/surah-virtues'),
  ('بطاقات التهنئة والدعاء', 'تهنئه تهاني بطاقه بطاقات عيد رمضان زواج مولود تعزيه عزاء مريض سفر نجاح شكر جزاك الله خيرا', Icons.card_giftcard_rounded, '/greetings'),
  ('محاسبة النفس', 'محاسبه النفس مراجعه اليوم قبل النوم تقصير توبه نيه غدا', Icons.fact_check_rounded, '/muhasaba'),
  ('قصص من السنة النبوية', 'قصص السنه النبويه حديث اصحاب الغار قاتل المائه مائه نفس الابرص الاقرع الاعمى جريج البطاقه الف دينار جره الذهب الكلب الهره بني اسرائيل', Icons.history_edu_rounded, '/sunnah-stories'),
  ('الشمائل المحمدية', 'الشمائل شمائل النبي صفه النبي صفات الرسول اخلاق النبي خلق النبي هدي النبي طعامه لباسه نومه تواضعه حلمه كرمه شجاعته حياؤه معجزات دلائل النبوه', Icons.light_mode_rounded, '/shamail'),
  ('أمثال القرآن', 'امثال القران مثل الامثال ضرب الله مثلا المثل النور المصباح العنكبوت الذباب الكلب الحمار الحبه السنابل الشجره الطيبه الكلمه الطيبه الرماد السراب المنافقين', Icons.emoji_objects_rounded, '/amthal'),
  ('أماكن في القرآن', 'اماكن اماكن القران مكان مدن بلاد مكه بكه يثرب المدينه مصر بابل الاقصى المسجد الحرام عرفات المشعر الصفا المروه طور سيناء الجودي الكهف الاحقاف ارم الحجر مدين الايكه سبا الاخدود بدر حنين', Icons.place_rounded, '/amakin'),
  ('نداءات المؤمنين', 'نداءات نداء يا ايها الذين امنوا الذين امنوا المومنين اوامر نواهي القران تسعه وثمانون', Icons.campaign_rounded, '/nidaa'),
  ('نداءات للناس', 'نداءات نداء يا ايها الناس يا بني ادم يا ايها الانسان يا اهل الكتاب يا عبادي الناس كافه', Icons.public_rounded, '/nidaa-nas'),
  ('حيوانات في القرآن', 'حيوانات حيوان القران البقره النحل النمل العنكبوت الفيل الهدهد الحوت الناقه الكلب الذيب الغراب الابل الانعام الطير', Icons.pets_rounded, '/hayawan'),
  ('نباتات وثمار في القرآن', 'نباتات نبات ثمار ثمره شجر شجره زرع القران النخل النخله الزيتون التين الرمان العنب الاعناب السدر الطلح اليقطين الزقوم الريحان الخردل الحب السنابل', Icons.park_rounded, '/nabat'),
  ('أقسام القرآن', 'اقسام القران قسم القسم اقسم الله حلف والشمس والليل والفجر والعصر والضحى والطور والنجم لعمرك لا اقسم', Icons.verified_rounded, '/aqsam'),
  ('أسئلة في القرآن', 'اسيله القران سوال يسالونك يستفتونك قل سالوا الصحابه سالك عبادي عني الساعه البعث الروح الجبال ذي القرنين الاهله الخمر الميسر اليتامى المحيض الانفال الكلاله', Icons.forum_rounded, '/asila'),
  ('وصايا القرآن', 'وصايا القران وصيه الوصايا العشر وصاكم ذلكم وصاكم به لقمان يا بني عباد الرحمن المفلحين قد افلح المومنون بر الوالدين الاخلاق الاداب العدل الاحسان العفو كظم الغيظ', Icons.checklist_rounded, '/wasaya'),
  ('نساء في القرآن', 'نساء النساء المراه امراه امرات القران مريم ام موسي اخت موسي امراه فرعون اسيه ساره هاجر امراه العزيز زليخا بلقيس ملكه سبا ابنتا شعيب مدين المجادله خوله امهات المومنين زوجات النبي عايشه حفصه الافك حماله الحطب الموءوده المهر الميراث المسلمات', Icons.woman_rounded, '/nisaa'),
  ('الملائكة في القرآن', 'الملايكه ملايكه ملك ملاك جبريل ميكال مالك خازن النار ملك الموت رقيب عتيد الكرام الكاتبين الحفظه المعقبات حمله العرش الروح الامين روح القدس اجنحه ضيف ابراهيم لوط زكريا ليله القدر بدر ابليس سجود ادم الملا الاعلي', Icons.cloud_rounded, '/malaika'),
  ('سنن الله في القرآن', 'سنن سنه الله السنن الالهيه لا تبديل التقوي مخرجا الرزق البركه الاستغفار الشكر لازيدنكم الابتلاء الامتحان الفتنه العسر يسرا النصر التمكين الجزاء من جنس العمل الظلم هلاك القري الاستدراج الامهال حسبنا الله', Icons.hourglass_bottom_rounded, '/sunan'),
  ('الجنة في القرآن', 'الجنه الجنات الفردوس جنات عدن نعيم اهل الجنه صفه الجنه انهار الجنه الحور العين الولدان رويه الله الزياده رضوان الدرجات الغرف الخلود السابقون المقربون الاعراف دعواهم فيها سبحانك', Icons.local_florist_rounded, '/jannah'),
  ('يوم القيامة في القرآن', 'القيامه يوم القيامه الساعه اليوم الاخر البعث النشور الحشر النفخ في الصور الحساب الميزان الصحف كتابه بيمينه الشفاعه الحاقه القارعه الغاشيه الطامه الصاخه يوم الدين يوم الفصل يوم التغابن الاهوال الاستعداد للاخره', Icons.balance_rounded, '/qiyama'),
  ('آيات الكون في القرآن', 'الكون ايات الكون السماء السماوات الارض الشمس القمر النجوم الكواكب الليل النهار الجبال البحار البحر الانهار الماء المطر الرياح السحاب البرق الرعد خلق الانسان الجنين التفكر في الخلق الفلك البرزخ', Icons.wb_sunny_rounded, '/kawn'),
  ('محمد ﷺ في القرآن', 'محمد النبي الرسول احمد صفات النبي خلق عظيم رحمه للعالمين خاتم النبيين السيره الهجره الغار الاسراء المعراج الكوثر المقام المحمود طاعه الرسول محبه النبي امهات المومنين يا ايها النبي يا ايها الرسول المزمل المدثر الضحي الشرح', Icons.light_rounded, '/rasul'),
  ('القلوب في القرآن', 'القلوب القلب قلب سليم صدر الصدور طمانينه ذكر الله قسوه القلب مرض القلب الران الختم الطبع اقفال زيغ ثبات القلب تاليف القلوب الاخوه الغل الحسد الاخلاص الخشيه التقوي السرائر النيه', Icons.favorite_rounded, '/qulub'),
  ('الشيطان في القرآن', 'الشيطان ابليس الشياطين عدو الوسوسه الوسواس الخناس خطوات الشيطان الاستعاذه اعوذ بالله القرين النزغ التزيين الاغواء الحصن من الشيطان ادم الشجره حزب الشيطان النسيان النجوي', Icons.shield_rounded, '/shaytan'),
  ('النار في القرآن', 'النار جهنم سقر لظي الحطمه الهاويه الجحيم السعير الدرك الاسفل ابواب جهنم خزنه النار مالك الزبانيه الزقوم الغسلين الصديد الحميم الغساق السلاسل الاغلال عذاب النار اهل النار النجاه من النار قنا عذاب النار', Icons.local_fire_department_rounded, '/nar'),
  ('التوبة في القرآن', 'التوبه توبه تاب التايبون التوابين التواب الاستغفار استغفر المغفره غفور رحيم توبه نصوحا الرجوع الي الله الندم سيد الاستغفار ادم ظلمنا انفسنا يونس لا تقنطوا من رحمه الله الذنوب الخطايا', Icons.restart_alt_rounded, '/tawba'),
  ('العلم في القرآن', 'العلم العلماء طلب العلم فضل العلم رب زدني علما اقرا القلم الكتابه التدبر التفكر التعقل اهل الذكر الحكمه الفقه في الدين موسي والخضر القول علي الله بغير علم الظن العمل بالعلم', Icons.history_edu_rounded, '/ilm'),
  ('موضوعات القرآن', 'موضوعات القران كتب الموضوعات كل الموضوعات الايات حسب الموضوع التفسير الموضوعي', Icons.collections_bookmark_rounded, '/quran-topics'),
  ('اختبار موضوعات القرآن', 'اختبار شامل اسيله مسابقه القران الامثال الاماكن النداءات السجدات الحيوانات النباتات الاقسام الاسيله الوصايا النساء الملايكه السنن الجنه القيامه الكون النبي الرسول محمد القلوب القلب الشيطان النار جهنم التوبه الاستغفار العلم', Icons.quiz_rounded, '/ayat-quiz'),
  ('سجدات التلاوة', 'سجود التلاوه سجدات سجده السجده مواضع السجود سجده القران دعاء سجود التلاوه سجد وجهي', Icons.mosque_rounded, '/sajdat'),
  ('المتشابهات اللفظية','متشابهات المتشابهات المتشابه اللفظي الايات المتشابهه حفظ الحفظ مراجعه تثبيت الحافظ اين الفرق', Icons.compare_arrows_rounded, '/mutashabihat'),
  ('أحكام التجويد', 'تجويد احكام التجويد النون الساكنه التنوين اظهار ادغام اقلاب اخفاء الميم الساكنه القلقله المد المدود الغنه اللام الشمسيه القمريه الراء تفخيم ترقيق الوقف السكت تحفه الاطفال الجزريه', Icons.record_voice_over_rounded, '/tajweed'),
  ('قصص الصحابة', 'صحابه صحابي صحابيات قصص سيره ابو بكر عمر عثمان علي العشره المبشرين بالجنه', Icons.groups_rounded, '/sahaba'),
  ('ركن الطفل المسلم', 'طفل اطفال اولاد ابناء تربيه ادعيه الاطفال اداب مسابقه سور قصيره نجوم مستويات', Icons.child_care_rounded, '/kids'),
  ('ألعاب الأطفال', 'العاب لعبه اطفال ذاكره بطاقات رتب خطوات الوضوء الصلاه اركان الايمان اكمل الايه نجوم', Icons.sports_esports_rounded, '/kids-games'),
  ('تحدي العائلة', 'تحدي العائله مسابقه جماعيه لاعبين اسره اخوه اطفال والدين اسئله بالدور', Icons.groups_rounded, '/family-quiz'),
  ('حروفي: الحروف العربية للأطفال', 'حروف الحروف العربيه الهجاء الف باء تاء اطفال تعلم القراءه اين الحرف', Icons.school_rounded, '/kids-letters'),
  ('قبل النوم مع نور', 'نوم النوم قبل النوم اطفال سنن النوم المعوذات ايه الكرسي باسمك اللهم اموت واحيا الوضوء تسبيح ليله نجمه', Icons.bedtime_rounded, '/kids-bedtime'),
  ('صح ولا غلط؟ (للأطفال)', 'صح غلط خطا صواب اسئله اطفال لعبه معلومات', Icons.swipe_rounded, '/kids-games'),
  ('عدّ معي (للأطفال)', 'عد عدد ارقام الارقام اطفال لعبه حساب كم', Icons.looks_one_rounded, '/kids-games'),
  ('سبّح مع نور', 'تسبيح اطفال سبحه مسبحه اذكار بعد الصلاه سبحان الله الحمد لله الله اكبر ٣٣', Icons.blur_circular_rounded, '/kids-tasbih'),
  ('صلواتي الخمس (للأطفال)', 'صلاتي صلواتي الخمس اطفال متابعه الصلاه الفجر الظهر العصر المغرب العشاء نجوم', Icons.mosque_rounded, '/kids-prayers'),
  ('أذكاري الصغيرة (للأطفال)', 'اذكار اطفال الصباح المساء الصغيره عداد', Icons.wb_twilight_rounded, '/kids-azkar'),
  ('ارسم ولوّن','رسم تلوين الوان لوحه اطفال ارسم لون', Icons.palette_rounded, '/kids-draw'),
  ('حكايات للأطفال','حكايات قصص اطفال الانبياء نوح ابراهيم يوسف موسى يونس سليمان الكهف الفيل لقمان الهجره بلال انس', Icons.auto_stories_rounded, '/kids-stories'),
  ('دليل العمرة والحج', 'عمره حج مناسك احرام طواف سعي عرفه منى مزدلفه رمي جمرات تلبيه', Icons.flight_takeoff_rounded, '/manasik'),
  ('صيام التطوع', 'صيام صوم تطوع نافله الاثنين الخميس الايام البيض عرفه عاشوراء تاسوعاء ست شوال داود سجل صيامي', Icons.nights_stay_rounded, '/fasting'),
  ('قصص الأنبياء', 'قصص قصه الانبياء الرسل نبي ادم نوح ابراهيم موسي عيسي يوسف يونس ايوب سليمان داود', Icons.auto_stories_rounded, '/prophets'),
  ('السيرة النبوية', 'سيره نبويه النبي محمد الرسول غزوات بدر احد زوجات امهات المؤمنين اولاده الهجره', Icons.mosque_rounded, '/seerah'),
  ('رتّب أحداث السيرة', 'رتب احداث السيره ترتيب لعبه الخط الزمني تواريخ غزوات الهجره', Icons.timeline_rounded, '/seerah-order'),
  ('مَن هو؟', 'من هو اختبار الانبياء الصحابه القاب لقب خليل الرحمن الفاروق سيف الله لعبه', Icons.person_search_rounded, '/who-is'),
  ('وصّل', 'وصل لعبه توصيل مطابقه الاسماء الحسنى معانيها اوائل السور القاب', Icons.compare_arrows_rounded, '/match'),
  ('اختباراتي', 'اختباراتي كل الاختبارات الالعاب افضل نتيجه مسابقات مراجعه', Icons.school_rounded, '/my-quizzes'),
  ('بطاقات المراجعة', 'بطاقات المراجعه حفظ الاسماء الحسنى المصطلحات الانبياء الصحابه اقلب البطاقه', Icons.style_rounded, '/flashcards'),
  ('اختبر ما قرأت', 'اختبر ما قرات قراءتي اليوم صفحات المصحف مراجعه اسئله الكلمه الناقصه الايه التاليه', Icons.fact_check_rounded, '/read-quiz'),
  ('أخطائي', 'اخطائي الاسئله الخاطئه مراجعه الاخطاء الاجابه الصحيحه اختبارات', Icons.rule_rounded, '/mistakes'),
  ('أين أخطئ؟', 'اين اخطئ اخطائي حسب الاختبار نقاط الضعف اكثر اخطائي تحليل الاخطاء', Icons.pie_chart_rounded, '/mistake-map'),
  ('الاختبار المنوّع', 'الاختبار المنوع اختبار متنوع شامل اسئله من كل الاختبارات السور الاسماء المصطلحات الانبياء الصحابه', Icons.shuffle_rounded, '/mixed-quiz'),
  ('اختبار مخصّص', 'اختبار مخصص اختر مصادر الاسئله عدد الاسئله اختبار على اختيارك سور اسماء مصطلحات انبياء صحابه', Icons.tune_rounded, '/custom-quiz'),
  ('اختبر سورة', 'اختبر سوره اختبار في سوره معينه حفظ مراجعه تسميع الكلمه الناقصه الايه التاليه', Icons.quiz_rounded, '/surah-test'),
  ('اختبر جزءًا', 'اختبر جزءا اختبار في جزء معين جزء عم تبارك حفظ مراجعه تسميع اجزاء القران', Icons.fact_check_rounded, '/juz-test'),
  ('تقدّمي في القراءة', 'تقدمي في القراءه ما قراته القصص الدروس الموضوعات نسبه الاتمام الباقي', Icons.insights_rounded, '/reading-progress'),
  ('صح أم خطأ', 'صح ام خطا صواب وخطا لعبه اختبار سريع عباره السور الاسماء الحسنى المصطلحات الانبياء الصحابه', Icons.rule_folder_rounded, '/true-false'),
  ('سباق الدقيقة', 'سباق الدقيقه ستون ثانيه تحدي الوقت لعبه سريعه صح ام خطا كم تجيب في دقيقه', Icons.timer_rounded, '/minute-race'),
  ('رتّب السور', 'رتب السور ترتيب السور في المصحف لعبه ترتيب قبل بعد', Icons.sort_rounded, '/surah-order'),
  ('مِن أي سورة؟', 'من اي سوره هذه الايه اختبار ايات السور معرفه السوره من ايتها جزء عم', Icons.travel_explore_rounded, '/which-surah'),
  ('في أي جزء؟', 'في اي جزء هذه الايه مكان الايه اجزاء القران اختبار الاجزاء حفظ', Icons.explore_rounded, '/which-juz'),
  ('بداية الجزء', 'بدايه الجزء في اي سوره يبدا الجزء اختبار الاجزاء', Icons.flag_rounded, '/juz-start'),
  ('تحدي اليوم', 'تحدي اليوم خمسه اسئله كل يوم سلسله ايام متتاليه اختبار يومي منوع', Icons.today_rounded, '/daily-challenge'),
  ('احزر السورة', 'احزر السوره خمن السوره تلميحات عدد الايات الجزء الصفحه لعبه', Icons.lightbulb_rounded, '/guess-surah'),
  ('خاتمة الآية', 'خاتمه الايه بماذا تنتهي الايه اكمل الايه نهايه الايه فواصل الايات اختبار حفظ', Icons.last_page_rounded, '/ayah-ending'),
  ('مراجعتي اليوم', 'مراجعتي اليوم خطه المراجعه خطوات تحدي اليوم اخطائي اختبر ما قرات الاختبار المنوع', Icons.checklist_rounded, '/today-review'),
  ('سجلّ الاختبارات', 'سجل الاختبارات نشاطي في الاختبارات احصاءات الاسئله نسبه الصواب الاسبوع سجل الاختبارات', Icons.insights_rounded, '/quiz-activity'),
  ('دقّتي في الاختبارات', 'دقتي في الاختبارات نسبه الاجابات الصحيحه لكل اختبار اضعف اختبار احصاءات', Icons.percent_rounded, '/quiz-accuracy'),
  ('أوسمة الاختبارات', 'اوسمه الاختبارات وسام شارات انجازات الاختبارات مئه سؤال العلامه الكامله', Icons.military_tech_rounded, '/quiz-badges'),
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
  ('خريطة صلاتي', 'خريطه صلاتي الصلوات سجل ايام محافظه علي الصلاه نسبه الفجر جماعه احصائيات', Icons.calendar_view_month_rounded, '/prayer-map'),
  ('خريطة عاداتي', 'خريطه عاداتي العادات اذكار الصباح المساء الضحي الوتر ورد القران صيام سلسله ايام متتاليه', Icons.grid_view_rounded, '/habit-map'),
  ('عمري بالهجري', 'عمري بالهجري العمر تاريخ الميلاد هجري كم عمري سنه رمضان جمعه ايام', Icons.hourglass_bottom_rounded, '/hijri-age'),
  ('اختبار الأسماء الحسنى', 'اختبار الاسماء الحسني اسماء الله معاني مسابقه اسئله', Icons.quiz_rounded, '/names-quiz'),
  ('السنن اليومية', 'سنن سنه يوميه سواك ضحي رواتب', Icons.wb_twilight_rounded, '/sunnah-daily'),
  ('آداب الدعاء وأوقات الإجابة', 'اداب دعاء اوقات اجابه استجابه', Icons.back_hand_rounded, '/dua-guide'),
  ('منبهات الصلاة', 'منبه فجر صلاه استيقاظ', Icons.alarm_rounded, '/alarms'),
  ('التنبيهات والإعدادات', 'تنبيهات اذان اعدادات منبه', Icons.notifications_rounded, '/settings'),
  ('مفكرة الفوائد', 'فوائد فائده مفكره ملاحظات دفتر كتابه دروس علم', Icons.edit_note_rounded, '/fawaid'),
  ('احفظ مع المعلم', 'حفظ تحفيظ معلم المنشاوي الحصري اطفال سور قصيره ردد ترديد استماع جزء عم', Icons.headphones_rounded, '/kids-teacher'),
  ('أسماء الله الحسنى للصغار', 'اسماء الله الحسني اطفال صغار معاني اختبار', Icons.auto_awesome_rounded, '/kids-asma'),
  ('معجم المصطلحات الشرعية', 'معجم مصطلحات مصطلح تعريف تعريفات قاموس معني', Icons.translate_rounded, '/glossary'),
  ('اختبار المصطلحات', 'اختبار المصطلحات الشرعيه معجم تعريف مسابقه اسئله', Icons.fact_check_rounded, '/glossary-quiz'),
  ('محوّل التاريخ الهجري والميلادي', 'تحويل محول تاريخ هجري ميلادي تقويم', Icons.event_repeat_rounded, '/date-converter'),
  ('قضاء الفوائت والفدية', 'قضاء صيام صوم صلاه صلوات فائته فوائت فديه رمضان', Icons.history_rounded, '/qada'),
  ('حاسبة المواريث', 'مواريث ميراث ورث ورثه تركه تركات فرائض فروض انصبه نصيب قسمه الارث حاسبه عصبه', Icons.account_balance_rounded, '/mawarith'),
  ('الكفارات', 'كفاره كفارات يمين حلف حنث نذر ظهار جماع رمضان قتل خطا فديه اذي احرام اطعام مساكين صيام شهرين', Icons.balance_rounded, '/kaffarat'),
  ('مفضلاتي', 'مفضلاتي محفوظات مفضله مفضلات علامات حفظ نجمه قلب', Icons.favorite_rounded, '/saved'),
  ('المكتبة الإسلامية', 'مكتبه كتب كتاب تراث قراءه', Icons.auto_stories_rounded, '/library'),
  ('المرجع الديني', 'مرجع موسوعه فقه عقيده سيره تعلم', Icons.local_library_rounded, '/learn'),
  ('البحث في القرآن', 'بحث ايه ايات قران', Icons.manage_search_rounded, '/quran-search'),
  ('الحفظ والمراجعة', 'حفظ تحفيظ مراجعه تسميع', Icons.school_rounded, '/hifz'),
  ('اختبر محفوظي', 'اختبر محفوظي اختبار في ما حفظت مراجعه الحفظ تسميع المحفوظ', Icons.psychology_alt_rounded, '/hifz-quiz'),
  ('حفظي بالأجزاء', 'حفظي بالاجزاء كم حفظت من كل جزء تقدم الحفظ اجزاء مكتمله', Icons.view_week_rounded, '/hifz-juz'),
  ('خطة الحفظ', 'خطه الحفظ كم يوما احتاج لحفظ جزء او القران ورد الحفظ اليومي موعد الختم', Icons.event_available_rounded, '/hifz-plan'),
  ('لحظة سكينة', 'لحظه سكينه تنفس هدوء استرخاء قلق توتر ذكر', Icons.spa_rounded, '/calm'),
  ('وصيتي وحقوقي', 'وصيتي وصيه الوصيه اكتب وصيتك ديون دين ديوني اللي علي اللي ليا امانات امانه حقوق سداد', Icons.history_edu_rounded, '/wasiyya'),
  ('رفيق السفر', 'سفر السفر مسافر صلاه المسافر قصر القصر جمع الجمع مسافه القصر دعاء السفر اداب السفر رحله', Icons.luggage_rounded, '/safar'),
  ('يومي مع الصلاة', 'يومي جدول اليوم تنظيم الوقت مهام مهامي خطه اليوم بين الصلوات تخطيط', Icons.view_timeline_rounded, '/my-day'),
  ('صلاة الجنازة', 'جنازه الجنازة الميت المتوفى التكبيرات اربع تكبيرات دعاء الميت قيراط قيراطان دفن غسل الميت تكفين عزاء تعزيه', Icons.mosque_rounded, '/janazah'),
  ('مولودي', 'مولود جديد المولود عقيقه العقيقة اليوم السابع سابع تحنيك حلق شعر تسميه اسم مولود طفل رضيع ولادة', Icons.child_care_rounded, '/mawlud'),
  ('سجود السهو', 'سهو السهو سهوت نسيت ركعه زدت ركعه شك شككت عدد الركعات التشهد الاول سلمت قبل التمام سجدتين خلف الامام', Icons.replay_rounded, '/sahw'),
  ('رفيق المريض', 'مريض المريض مرض عياده زياره مريض دعاء للمريض شفاء لا باس طهور اذهب الباس صلاه المريض جالسا كرسي على جنب', Icons.healing_rounded, '/sick'),
  ('أضحيتي', 'اضحيه الاضحية اضحيتي عيد الاضحى ذبح ذبيحه خروف ضان ماعز بقره جاموس ابل ناقه شركاء سبع الشعر والاظافر توزيع اللحم ثلث', Icons.festival_rounded, '/udhiya'),
  ('رأيت رؤيا', 'رؤيا رويا الرؤيا الرؤى احلام حلم الحلم كابوس كوابيس منام المنام حلم مزعج رؤيا حسنه تفسير الاحلام تعبير الرؤيا', Icons.nights_stay_rounded, '/ruya'),
  ('فاتتني ركعة', 'مسبوق المسبوق فاتتني ركعه فاتني ركعه فاتتني ركعتين ادركت ركعه دخلت مع الامام متاخر تاخرت عن الصلاه قضاء ما فات اتمام الصلاه', Icons.directions_walk_rounded, '/masbuq'),
  ('خلفيات إيمانية', 'خلفيات خلفيه خلفية شاشه القفل الرئيسيه وولبيبر wallpaper صوره للموبايل ايه ذكر', Icons.wallpaper_rounded, '/wallpapers'),
  ('صلاة الاستخارة', 'استخاره الاستخاره صلاه الاستخاره دعاء الاستخاره استخير استخرت اختيار قرار متردد حيران اسال الله الخير ركعتين الاستخاره', Icons.signpost_rounded, '/istikhara'),
  ('صلة الرحم', 'صله الرحم الاقارب الاهل الوالدين بر اتصال زياره تواصل', Icons.family_restroom_rounded, '/kin'),
  ('رسالة إلى نفسي', 'رساله الى نفسي المستقبل كبسوله زمنيه اكتب لنفسك تفتح بعد سنه', Icons.markunread_mailbox_rounded, '/letters'),
  ('نعم اليوم', 'نعم اليوم الحمد الشكر امتنان دفتر النعم اكتب ثلاث نعم', Icons.favorite_rounded, '/blessings'),
  ('الإذاعات', 'اذاعه راديو بث مباشر', Icons.radio_rounded, '/radio'),
  ('التنزيلات', 'تنزيل تحميل بدون انترنت بدون نت اوفلاين حفظ التلاوات الحلقات على الجهاز', Icons.download_for_offline_rounded, '/downloads'),
  ('البودكاست', 'بودكاست حلقات استماع', Icons.podcasts_rounded, '/podcasts'),
  ('قنوات ودروس يوتيوب', 'دروس محاضرات يوتيوب فيديو مشايخ علماء قنوات قراء برامج اشتراك', Icons.smart_display_rounded, '/youtube'),
  ('كتب الحديث', 'حديث احاديث بخاري مسلم سنن نوويه موطا مسند احمد دارمي دهلوي قدسيه قراءه تصفح', Icons.menu_book_rounded, '/hadith'),
  ('التحقق من حديث', 'تحقق حديث صحيح ضعيف موضوع تخريج', Icons.verified_rounded, '/hadith-check'),
  ('حصن المسلم', 'حصن مسلم اذكار ادعيه', Icons.shield_rounded, '/hisn'),
  ('أدعية القرآن والأنبياء', 'ادعيه قرانيه ربنا انبياء', Icons.volunteer_activism_rounded, '/quran-duas'),
  ('مواعظ ونصائح', 'نصيحه نصائح موعظه مواعظ', Icons.lightbulb_rounded, '/nasiha'),
  ('هل تعلم؟', 'هل تعلم فوائد معلومات حقائق اسلاميه', Icons.tips_and_updates_rounded, '/did-you-know'),
  ('أوقات الفضل اليوم', 'اوقات الفضل وقت مبارك ساعه اجابه ثلث الليل الضحى سنن اليوم', Icons.access_time_filled_rounded, '/blessed-times'),
  ('اختبر نفسك', 'اختبار مسابقه اسئله', Icons.quiz_rounded, '/quiz'),
  ('تحديات إيمانية', 'تحدي تحديات', Icons.emoji_events_rounded, '/challenges'),
  ('رحلتي', 'رحله ايام متتاليه انجازات اوسمه', Icons.local_fire_department_rounded, '/journey'),
  ('عن التطبيق', 'عن التطبيق خصوصيه مجاني اعلانات', Icons.info_rounded, '/about'),
];

/// «دعاء اليوم»: one Prophetic du'a a day on a warm gold card.
class _DuaOfDay extends StatelessWidget {
  final Map d;
  const _DuaOfDay(this.d);
  @override
  Widget build(BuildContext context) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: C.dark ? const [Color(0xFF2A2416), Color(0xFF1E1A10)] : const [Color(0xFFFFF8E8), Color(0xFFF6E6C4)], begin: Alignment.topRight, end: Alignment.bottomLeft),
        borderRadius: BorderRadius.circular(R.xl),
        border: Border.all(color: C.pick(const Color(0xFFEBD7A8), const Color(0xFF4A3C1E))),
        boxShadow: C.dark ? null : cardShadow,
      ),
      child: Stack(children: [
        Positioned.fill(child: CustomPaint(painter: StarPattern(C.gold.withValues(alpha: 0.12)))),
        const Shine(everyMs: 6000, opacity: 0.35),
        Padding(
          padding: const EdgeInsets.fromLTRB(S.lg, S.md, S.lg, S.sm),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Swing(child: Icon(Icons.wb_twilight_rounded, color: C.gold, size: 22)),
              const SizedBox(width: S.sm),
              Text('دعاء اليوم', style: TextStyle(color: C.pick(const Color(0xFF9E4826), C.gold), fontWeight: FontWeight.w700, fontSize: 13.5)),
              const Spacer(),
              Flexible(child: Text(d['title'] ?? '', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: C.primary, fontWeight: FontWeight.w700, fontSize: 13))),
            ]),
            const SizedBox(height: S.sm),
            Text(d['text'], textAlign: TextAlign.center, style: serifStyle.copyWith(fontSize: 20.5, color: C.pick(const Color(0xFF3A2A10), const Color(0xFFF1E6CC)))),
            const SizedBox(height: S.xs),
            Text(d['source'] ?? '', textAlign: TextAlign.center, style: mutedStyle.copyWith(fontSize: 12)),
            Row(children: [
              ShareCardButton(ShareContent(label: 'دعاء اليوم', text: d['text'], source: d['source'] ?? '')),
              const Spacer(),
              TextButton.icon(
                onPressed: () => go(context, const DuaShelfScreen(id: 'sunnah')),
                icon: const Icon(Icons.auto_awesome_rounded, size: 18),
                label: const Text('كل جوامع الدعاء'),
                style: TextButton.styleFrom(foregroundColor: C.primary, textStyle: const TextStyle(fontFamily: F.ui, fontWeight: FontWeight.w700)),
              ),
            ]),
          ]),
        ),
      ]),
    );
  }
}
