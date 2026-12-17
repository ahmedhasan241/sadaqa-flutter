import 'dart:async';
import 'package:material_ui/material_ui.dart';
import '../data/repo.dart';
import '../routes.dart';
import '../services/quran_tools.dart';
import '../services/store.dart';
import '../services/tracker.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../widgets/share_card.dart';
import '../widgets/ui.dart';
import 'mushaf.dart';

/// v1.62.2 «شارك فرحتك»: a finished khatma as a designed card, with the Prophet's ﷺ words on seeing what he loved.
ShareContent khatmaShare(Map k) {
  final days = QuranTools.khatmaDays(k);
  return ShareContent(
    label: days == null ? 'أتممتُ ختمة القرآن الكريم' : 'أتممتُ ختمة القرآن في ${arCount(days, daysN)}',
    text: '«الحَمْدُ لِلَّهِ الَّذِي بِنِعْمَتِهِ تَتِمُّ الصَّالِحَاتُ»',
    source: 'رواه ابن ماجه وحسّنه الألباني',
    font: CardFont.quran,
  );
}

String shortSurah(String name) => name.replaceFirst(RegExp(r'^سُورَةُ\s*'), '');

/// Full-text search over the bundled Quran — works offline, with or without tashkeel.
class QuranSearchScreen extends StatefulWidget {
  const QuranSearchScreen({super.key});
  @override
  State<QuranSearchScreen> createState() => _QuranSearchScreenState();
}

class _QuranSearchScreenState extends State<QuranSearchScreen> {
  Timer? t;
  int total = 0;
  List<AyahHit> items = [];
  String q = '';
  List surahs = [];

  @override
  void initState() {
    super.initState();
    Repo.quran().then((d) => mounted ? setState(() => surahs = d['surahs']) : null);
  }

  void _changed(String v) {
    t?.cancel();
    t = Timer(const Duration(milliseconds: 250), () async {
      final r = await QuranTools.search(v);
      if (mounted) setState(() => (q = v, total = r.$1, items = r.$2));
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('البحث في القرآن')),
      body: ListView.separated(
        padding: const EdgeInsets.all(S.lg),
        itemCount: items.length + 1,
        separatorBuilder: (_, _) => const SizedBox(height: S.md),
        itemBuilder: (_, i) {
          if (i == 0) {
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              TextField(
                autofocus: true,
                onChanged: _changed,
                decoration: InputDecoration(
                  hintText: 'اكتب كلمة أو جزءًا من آية… (بدون تشكيل)',
                  filled: true,
                  fillColor: C.card,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(R.md), borderSide: BorderSide(color: C.border)),
                  enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(R.md), borderSide: BorderSide(color: C.border)),
                ),
              ),
              if (q.trim().length >= 2)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(total == 0 ? 'لا توجد نتائج' : '${toAr(total)} نتيجة${total > items.length ? ' (أول ${toAr(items.length)})' : ''}', style: mutedStyle),
                ),
            ]);
          }
          final x = items[i - 1];
          return AppCard(
            onTap: () => go(context, MushafScreen(page: x.page)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(x.text, style: quranStyle.copyWith(fontSize: 20)),
              Text('سورة ${surahs.isEmpty ? '' : shortSurah(surahs[x.s - 1]['name'])}، آية ${toAr(x.a)}، صفحة ${toAr(x.page)}', style: mutedStyle),
            ]),
          );
        },
      ),
    );
  }
}

/// Tafsir: pick a surah and read ayah + tafsir pairs page by page.
class TafsirIndexScreen extends StatefulWidget {
  const TafsirIndexScreen({super.key});
  @override
  State<TafsirIndexScreen> createState() => _TafsirIndexScreenState();
}

class _TafsirIndexScreenState extends State<TafsirIndexScreen> {
  List surahs = [];
  @override
  void initState() {
    super.initState();
    Repo.quran().then((d) => mounted ? setState(() => surahs = d['surahs']) : null);
  }

  @override
  Widget build(BuildContext context) => AppPage(title: 'التفسير', children: [
        const HeroBanner(
          kicker: 'ستة تفاسير',
          title: 'تفسير القرآن الكريم',
          subtitle: 'الميسر، الجلالين، الوسيط، البغوي، القرطبي، تنوير المقباس — آية بآية',
          icon: Icons.chrome_reader_mode_rounded,
        ),
        for (final s in surahs)
          AppCard(
            padding: const EdgeInsets.symmetric(horizontal: S.md, vertical: S.sm),
            onTap: () => go(context, MushafScreen(page: s['page'], tafsirMode: true)),
            child: Row(children: [
              Expanded(child: Text(s['name'], style: const TextStyle(fontFamily: F.quran, fontSize: 20, height: 1.9))),
              Text('${arCount(s['ayahs'], ayahsN)}، من صفحة ${toAr(s['page'])}', style: mutedStyle),
            ]),
          ),
      ]);
}

/// Khatma plan: daily pages, moves forward as you read in the mushaf.
class KhatmaScreen extends StatefulWidget {
  const KhatmaScreen({super.key});
  @override
  State<KhatmaScreen> createState() => _KhatmaScreenState();
}

class _KhatmaScreenState extends State<KhatmaScreen> {
  Map<String, dynamic>? k;
  bool loaded = false;
  List surahs = [];
  List pages = [];

  static const plans = [(7, 'أسبوع'), (10, '١٠ أيام'), (15, '١٥ يومًا'), (30, 'شهر (جزء يوميًا)'), (60, 'شهران'), (120, '٤ أشهر')];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final v = await QuranTools.khatma();
    final q = await Repo.quran();
    if (mounted) setState(() => (k = v, loaded = true, surahs = q['surahs'], pages = q['pages']));
  }

  @override
  Widget build(BuildContext context) {
    if (!loaded) return const LoadingPage();
    final kk = k;
    if (kk == null || kk['ended'] == true || (kk['readTo'] as num) >= pageCount) {
      return AppPage(title: 'ختمة القرآن', children: [
        if (kk != null && kk['ended'] != true && (kk['readTo'] as num) >= pageCount)
          HeroBanner(
            title: 'مبارك! أتممت ختمة القرآن 🤍',
            subtitle: [
              'عدد الختمات: ${toAr(kk['completed'])}',
              if (QuranTools.khatmaDays(kk) case final d?) 'أتممتها في ${arCount(d, daysN)}',
            ].join('\n'),
            icon: Icons.emoji_events_rounded,
          ),
        if (kk != null && kk['ended'] != true && (kk['readTo'] as num) >= pageCount)
          AppButton('شارك فرحتك بالختمة', icon: Icons.ios_share_rounded, color: C.gold, onPressed: () => shareCard(context, khatmaShare(kk))),
        const Text('اختر مدة ختمتك، وسنقسّم لك الورد اليومي بالصفحات، ويتقدم تلقائيًا كلما قرأت في المصحف.', style: bodyStyle),
        for (final (days, label) in plans)
          AppCard(
            onTap: () async {
              final n = await QuranTools.startKhatma(days);
              setState(() => k = n);
            },
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(label, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 17)),
                  Text('${arCount((pageCount / days).ceil(), pagesN)} يوميًا تقريبًا', style: mutedStyle),
                ]),
              ),
              Icon(Icons.chevron_right_rounded, color: C.muted),
            ]),
          ),
      ]);
    }
    final plan = QuranTools.todayPlan(kk);
    final readTo = (kk['readTo'] as num).toInt();
    final pct = readTo / pageCount;
    final next = (readTo + 1).clamp(1, pageCount);
    final firstOnNext = (pages[next - 1] as List).first;
    final per = QuranTools.pagesPerDay(kk);
    return AppPage(title: 'ختمة القرآن', children: [
      HeroBanner(
        kicker: 'اليوم ${toAr(plan.day)} من ${arCount(kk['days'], daysN)}، ${arCount(per, pagesN)} يوميًا',
        title: 'وِرد اليوم: صفحة ${toAr(plan.from)} – ${toAr(plan.to)}',
        subtitle: 'قرأت ${toAr(readTo)} من ${toAr(pageCount)} صفحة (${toAr((pct * 100).round())}٪)'
            '${plan.done ? '\n✓ أتممت ورد اليوم — بارك الله فيك' : plan.behind > per ? '\nمتأخر ${arCount(plan.behind, pagesN)} عن الخطة' : ''}',
        icon: Icons.auto_stories_rounded,
        child: LinearProgressIndicator(value: pct, color: C.goldOnDark, backgroundColor: Colors.white24, minHeight: 8, borderRadius: BorderRadius.circular(99)),
      ),
      AppButton('متابعة القراءة — صفحة ${toAr(next)} (${shortSurah(surahs[firstOnNext[0] - 1]['name'])})', onPressed: () async {
        await go(context, MushafScreen(page: next));
        _load();
      }),
      if (!plan.done)
        AppButton('أنهيت ورد اليوم ✓', color: C.gold, onPressed: () async {
          await QuranTools.saveKhatma(QuranTools.advanceKhatma(kk, plan.to));
          final d = await Tracker.day(dateKey());
          if ((d['habits'] as Map)['quran'] != true) await Tracker.toggleHabit(dateKey(), 'quran');
          _load();
        }),
      const SectionTitle('كيف تعمل؟'),
      AppCard(
        child: Text(
          '• كلما قلّبت إلى الصفحة التالية في المصحف تتقدم الختمة تلقائيًا.\n• أو اضغط «أنهيت ورد اليوم» إذا قرأت من مصحف ورقي.\n• عدد الختمات المكتملة: ${toAr(kk['completed'] ?? 0)}',
          style: mutedStyle.copyWith(fontSize: 14),
        ),
      ),
      TextButton(
        onPressed: () async {
          kk['ended'] = true;
          await QuranTools.saveKhatma(kk);
          _load();
        },
        child: Text('إنهاء هذه الختمة والبدء من جديد', style: TextStyle(color: C.danger)),
      ),
    ]);
  }
}

/// Zakat calculator: cash, gold 24/21, trade goods minus debts; nisab = 85 g of 24k gold.
class ZakatScreen extends StatefulWidget {
  const ZakatScreen({super.key});
  @override
  State<ZakatScreen> createState() => _ZakatScreenState();
}

class _ZakatScreenState extends State<ZakatScreen> {
  static const nisabGrams = 85;
  static const fields = [
    ('goldPrice', 'سعر جرام الذهب عيار ٢٤ اليوم', 'اكتب السعر بعملتك'),
    ('cash', 'النقود والمدخرات (في البيت والبنك)', '٠'),
    ('gold24', 'ذهب عيار ٢٤ (بالجرام)', '٠'),
    ('gold21', 'ذهب عيار ٢١ (بالجرام)', '٠'),
    ('trade', 'قيمة عروض التجارة', '٠'),
    ('debts', 'ديون عليك حالّة (تُخصم)', '٠'),
  ];
  final ctl = {for (final f in fields) f.$1: TextEditingController()};

  @override
  void initState() {
    super.initState();
    Store.get<Map>('zakat', {}).then((m) {
      for (final e in m.entries) {
        ctl[e.key]?.text = '${e.value}';
      }
      if (mounted) setState(() {});
    });
  }

  double _n(String k) => double.tryParse(ctl[k]!.text.replaceAllMapped(RegExp('[٠-٩]'), (m) => '${'٠١٢٣٤٥٦٧٨٩'.indexOf(m[0]!)}').replaceAll(RegExp(r'[^\d.]'), '')) ?? 0;
  String _money(double n) => toAr(n.round().toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ','));

  @override
  Widget build(BuildContext context) {
    final price = _n('goldPrice');
    final goldValue = _n('gold21') * 21 / 24 * price + _n('gold24') * price;
    final total = _n('cash') + goldValue + _n('trade') - _n('debts');
    final nisab = nisabGrams * price;
    final due = price > 0 && total >= nisab ? total * 0.025 : 0.0;
    return AppPage(title: 'حاسبة الزكاة', children: [
      AppCard(
        child: Column(children: [
          for (final (k, label, hint) in fields)
            Padding(
              padding: const EdgeInsets.only(bottom: S.md),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                TextField(
                  controller: ctl[k],
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  onChanged: (_) {
                    Store.set('zakat', {for (final e in ctl.entries) e.key: e.value.text});
                    setState(() {});
                  },
                  decoration: InputDecoration(hintText: hint, filled: true, fillColor: C.paper, border: OutlineInputBorder(borderRadius: BorderRadius.circular(R.md), borderSide: BorderSide.none)),
                ),
              ]),
            ),
        ]),
      ),
      AppCard(
        color: C.primaryFill,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('إجمالي المال الخاضع للزكاة', style: TextStyle(color: C.onPrimaryMuted)),
          Text(_money(total), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 24)),
          Text('النصاب (${toAr(nisabGrams)} جرام ذهب عيار ٢٤): ${price > 0 ? _money(nisab) : 'أدخل سعر الذهب'}', style: const TextStyle(color: C.onPrimaryMuted)),
          const Divider(color: Colors.white24),
          const Text('الزكاة الواجبة (٢٫٥٪)', style: TextStyle(color: C.onPrimaryMuted)),
          Text(_money(due), style: TextStyle(color: C.goldLight, fontWeight: FontWeight.w700, fontSize: 34)),
          if (price > 0 && total < nisab) const Text('المال لم يبلغ النصاب، فلا زكاة عليه.', style: TextStyle(color: C.onPrimaryMuted)),
        ]),
      ),
      Text('تجب الزكاة إذا بلغ المال النصاب ومرّ عليه عام هجري كامل. هذه الحاسبة للتقدير، وفي الحالات الخاصة يُرجع لأهل العلم.', style: mutedStyle),
    ]);
  }
}
