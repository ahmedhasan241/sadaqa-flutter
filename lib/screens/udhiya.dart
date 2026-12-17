import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../data/repo.dart';
import '../routes.dart' show go;
import '../services/prayer.dart';
import '../services/seasons.dart' show daysBetween, gregorianOf, hijriToday;
import '../services/store.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../widgets/ui.dart';
import 'learn.dart' show TopicScreen;
import 'mawlud.dart' show mawludDate, mawludWhen;

// v1.62.3 «أضحيتي»: the sacrifice, in five parts. «مواعيدها»: this year's dates on the Hijri calendar (with the
// settings shift): when holding back from hair and nails starts, Eid and the days of slaughter, with how far each
// is, and the rulings of holding back. «شروطها»: pick the animal to see its age and how many share it, a split of
// the price between partners for a cow or camel, and the defects. «الذبح»: its time and manners. «التوزيع»: the
// thirds, with the meat's weight divided, and what is not allowed. «حكمها»: the ruling, the sacrifice for the
// dead, and the note to ask a scholar. The numbers typed stay on the phone ('udhiya'). Every ruling is copied
// word for word from the five articles in «المرجع الديني» (udhiya.json, built from learn.json; a test checks it).

/// The Hijri year whose sacrifice is next: this year until the 13th of Dhu al-Hijjah, then the next.
int udhiyaYear(({int d, int m, int y}) today) => (today.m < 12 || today.d <= 13) ? today.y : today.y + 1;

/// The evening holding back starts (the last day of Dhu al-Qa'dah), then the 10th to the 13th of Dhu al-Hijjah.
({DateTime start, List<DateTime> days}) udhiyaDates(int hy, int offset) {
  final first = gregorianOf(1, 12, hy, offset);
  return (
    start: DateTime(first.year, first.month, first.day - 1),
    days: [for (final hd in [10, 11, 12, 13]) gregorianOf(hd, 12, hy, offset)],
  );
}

/// The animals: name, the line of the ages list, and the line of the sharing list.
const udhiyaKinds = [
  ('sheep', 'ضأن', 0, 0),
  ('goat', 'ماعز', 1, 0),
  ('cow', 'بقر أو جاموس', 2, 1),
  ('camel', 'إبل', 3, 1),
];

/// A number typed with Arabic or Latin digits («١٢٫٥» or «12.5»), or null.
double? udhiyaParse(String s) {
  final t = s.trim().replaceAllMapped(RegExp('[٠-٩]'), (m) => '${m[0]!.codeUnitAt(0) - 0x660}').replaceAll('٫', '.').replaceAll(',', '.');
  final v = double.tryParse(t);
  return v == null || v <= 0 ? null : v;
}

/// «١٢» or «٣٫٣»: at most one decimal, in Arabic digits.
String udhiyaNum(double v) {
  final r = (v * 10).round() / 10;
  final s = r == r.roundToDouble() ? '${r.round()}' : r.toStringAsFixed(1);
  return toAr(s).replaceAll('.', '٫');
}

class UdhiyaScreen extends StatefulWidget {
  /// For tests: today's date.
  final DateTime? today;
  const UdhiyaScreen({super.key, this.today});
  @override
  State<UdhiyaScreen> createState() => _UdhiyaScreenState();
}

class _UdhiyaScreenState extends State<UdhiyaScreen> {
  Map? data;
  Map<String, dynamic> s = {};
  int offset = 0;
  String part = 'dates';
  final price = TextEditingController(), kg = TextEditingController();

  DateTime get today {
    final t = widget.today ?? DateTime.now();
    return DateTime(t.year, t.month, t.day);
  }

  @override
  void initState() {
    super.initState();
    () async {
      final d = await Repo.load('udhiya');
      final v = Map<String, dynamic>.from(await Store.get<Map>('udhiya', const {}));
      final o = await Prayer.hijriOffset();
      if (!mounted) return;
      setState(() {
        data = d as Map;
        s = v;
        offset = o;
        price.text = '${v['price'] ?? ''}';
        kg.text = '${v['kg'] ?? ''}';
      });
    }();
  }

  @override
  void dispose() {
    price.dispose();
    kg.dispose();
    super.dispose();
  }

  Future<void> _put(Map<String, dynamic> v) async {
    setState(() => s = v);
    await Store.set('udhiya', v);
  }

  Future<void> _open(String id) async {
    Map? found;
    void walk(Object? o) {
      if (found != null) return;
      if (o is List) o.forEach(walk);
      if (o is Map) {
        if (o['id'] == id && o['blocks'] != null) {
          found = o;
          return;
        }
        o.values.forEach(walk);
      }
    }

    walk(await Repo.learnCategories());
    if (found != null && mounted) await go(context, TopicScreen(topic: found));
  }

  TextStyle get _title => TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: C.text);
  TextStyle get _body => TextStyle(fontSize: 14.5, height: 1.75, color: C.text);
  TextStyle get _note => mutedStyle.copyWith(fontSize: 13.5);

  Widget _bullet(String t) => Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(padding: const EdgeInsets.only(top: 9), child: Container(width: 6, height: 6, decoration: BoxDecoration(color: C.primary, shape: BoxShape.circle))),
          const SizedBox(width: S.sm),
          Expanded(child: Text(t, style: _body)),
        ]),
      );

  Widget _quote(Map x, {bool quran = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(quran ? '﴿${x['text']}﴾' : '«${x['text']}»', textAlign: TextAlign.center, style: quran ? quranStyle.copyWith(fontSize: 19) : serifStyle.copyWith(fontSize: 17, height: 1.9)),
          const SizedBox(height: 4),
          Text('${x['src']}', textAlign: TextAlign.center, style: mutedStyle.copyWith(fontSize: 12)),
        ]),
      );

  Widget _card(List<Widget> children) => AppCard(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children));

  Widget _article(String key) => Padding(
        padding: const EdgeInsets.only(top: S.sm),
        child: AppButton('اقرأ المقال كاملًا', icon: Icons.menu_book_rounded, outline: true, onPressed: () => _open('${(data!['ARTICLES'] as Map)[key]}')),
      );

  Widget _field(TextEditingController c, String hint, String key, IconData icon) => TextField(
        controller: c,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        maxLength: 10,
        onChanged: (v) => _put({...s, key: v.trim()}),
        decoration: InputDecoration(
          counterText: '',
          hintText: hint,
          prefixIcon: Icon(icon, color: C.muted),
          filled: true,
          fillColor: C.paper,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(R.button), borderSide: BorderSide(color: C.hairline)),
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(R.button), borderSide: BorderSide(color: C.hairline)),
        ),
      );

  Widget _row(String name, String date, String when, {bool strong = false}) => Container(
        margin: const EdgeInsets.only(top: S.sm),
        padding: const EdgeInsets.all(S.sm + 2),
        decoration: BoxDecoration(color: strong ? C.primarySoft : C.paper, borderRadius: BorderRadius.circular(R.md), border: Border.all(color: strong ? C.primary : C.hairline)),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(name, style: TextStyle(fontWeight: FontWeight.w800, color: strong ? C.primary : C.text)),
              Text(date, style: TextStyle(color: C.text, fontSize: 14)),
            ]),
          ),
          Text(when, style: TextStyle(fontWeight: FontWeight.w700, color: strong ? C.primary : C.muted, fontSize: 13)),
        ]),
      );

  List<Widget> _dates(Map d, ({DateTime start, List<DateTime> days}) dt, int hy) {
    final a = d['ABST'] as Map;
    const names = ['عيد الأضحى، ١٠ ذي الحجة', '١١ ذي الحجة', '١٢ ذي الحجة', '١٣ ذي الحجة'];
    return [
      _card([
        Text('مواعيد أضحية ${toAr(hy)} هـ', style: _title),
        _row('يبدأ الإمساك عن الشعر والأظفار', 'مساء ${mawludDate(dt.start)}', mawludWhen(dt.start, today)),
        for (final (i, day) in dt.days.indexed) _row(names[i], mawludDate(day), mawludWhen(day, today), strong: i == 0),
        const SizedBox(height: S.sm),
        Text('${(d['TIME'] as Map)['end']}', style: _note),
      ]),
      _card([
        Text('الإمساك لمن أراد أن يضحي', style: _title),
        _quote(a['hadith'] as Map),
        for (final t in (a['rules'] as List).cast<String>()) _bullet(t),
        const SizedBox(height: S.sm),
        Text('${a['hukm']}', style: _note),
        const SizedBox(height: S.xs),
        Text('${a['mistake']}', style: _body),
        const SizedBox(height: S.xs),
        Text('${a['wisdom']}', style: _note),
        _article('abstaining'),
      ]),
    ];
  }

  List<Widget> _animal(Map d) {
    final c = d['COND'] as Map;
    final kind = udhiyaKinds.firstWhere((k) => k.$1 == s['kind'], orElse: () => udhiyaKinds.first);
    final big = kind.$4 == 1;
    final partners = ((s['partners'] as num?) ?? 7).toInt().clamp(1, 7);
    final p = udhiyaParse(price.text);
    return [
      _card([
        Text('اختر أضحيتك', style: _title),
        const SizedBox(height: S.sm),
        ChipBar<String>(items: [for (final k in udhiyaKinds) (k.$1, k.$2)], value: kind.$1, onChanged: (v) => _put({...s, 'kind': v})),
        const SizedBox(height: S.xs),
        _bullet((c['ages'] as List)[kind.$3] as String),
        _bullet((c['share'] as List)[kind.$4] as String),
        if (big) ...[
          const SizedBox(height: S.sm),
          Text('اقسم الثمن على الشركاء', style: _title.copyWith(fontSize: 15)),
          const SizedBox(height: S.xs),
          _field(price, 'ثمن الأضحية كاملًا', 'price', Icons.payments_outlined),
          Row(children: [
            Expanded(child: Text('عدد الشركاء: ${toAr(partners)}', style: _body)),
            IconButton(onPressed: partners > 1 ? () => _put({...s, 'partners': partners - 1}) : null, icon: Icon(Icons.remove_circle_outline_rounded, color: partners > 1 ? C.muted : C.hairline), tooltip: 'شريك أقل'),
            IconButton(onPressed: partners < 7 ? () => _put({...s, 'partners': partners + 1}) : null, icon: Icon(Icons.add_circle_rounded, color: partners < 7 ? C.primary : C.hairline), tooltip: 'شريك آخر'),
          ]),
          if (p != null) Text('نصيب كل شريك: ${udhiyaNum(p / partners)}', style: TextStyle(fontWeight: FontWeight.w800, color: C.primary, fontSize: 16)),
        ],
        const SizedBox(height: S.sm),
        Text('${c['agesNote']}', style: _note),
      ]),
      _card([
        Text('أن تكون من بهيمة الأنعام', style: _title),
        Text('${c['kinds']}', style: _body),
        _quote(c['hadith'] as Map),
        Divider(height: S.lg, color: C.hairline),
        Text('السلامة من العيوب', style: _title),
        Text('${c['defectsIntro']}', style: _body),
        for (final t in (c['defects'] as List).cast<String>()) _bullet(t),
        const SizedBox(height: S.xs),
        Text('${c['defectsMore']}', style: _body),
        Divider(height: S.lg, color: C.hairline),
        _quote(c['shareHadith'] as Map),
        _bullet((c['share'] as List)[2] as String),
        _article('conditions'),
      ]),
    ];
  }

  List<Widget> _slaughter(Map d) {
    final t = d['TIME'] as Map;
    return [
      _card([
        Text('وقت الذبح', style: _title),
        _quote(t['hadith'] as Map),
        Text('${t['start']}', style: _body),
        const SizedBox(height: S.xs),
        Text('${t['night']}', style: _body),
      ]),
      _card([
        Text('آداب الذبح', style: _title),
        _quote(t['ihsan'] as Map),
        for (final x in (t['adab'] as List).cast<String>()) _bullet(x),
        const SizedBox(height: S.sm),
        Text('${t['health']}', style: _note),
        _article('time'),
      ]),
    ];
  }

  List<Widget> _share(Map d) {
    final x = d['DIST'] as Map;
    final thirds = (x['thirds'] as List).cast<String>();
    final w = udhiyaParse(kg.text);
    return [
      _card([
        _quote(x['ayah'] as Map, quran: true),
        Text('${x['intro']}', style: _body),
      ]),
      _card([
        Text('التقسيم المستحب', style: _title),
        const SizedBox(height: S.xs),
        _field(kg, 'وزن اللحم بالكيلو (اختياري)', 'kg', Icons.scale_outlined),
        for (final t in thirds)
          Padding(
            padding: const EdgeInsets.only(top: S.xs),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: Text(t, style: _body)),
              if (w != null) Text('${udhiyaNum(w / 3)} كجم', style: TextStyle(fontWeight: FontWeight.w800, color: C.primary)),
            ]),
          ),
        const SizedBox(height: S.sm),
        Text('${x['thirdsNote']}', style: _note),
      ]),
      _card([
        Text('ما لا يجوز في الأضحية', style: _title),
        for (final t in (x['notAllowed'] as List).cast<String>()) _bullet(t),
        Divider(height: S.lg, color: C.hairline),
        Text('${x['store']}', style: _body),
        const SizedBox(height: S.xs),
        Text('${x['agent']}', style: _body),
        _article('distribution'),
      ]),
    ];
  }

  List<Widget> _ruling(Map d) {
    final r = d['RULING'] as Map;
    return [
      _card([
        Text('${r['intro']}', style: _body),
        _quote(r['kawthar'] as Map, quran: true),
        _quote(r['hajj37'] as Map, quran: true),
        _quote(r['hadith'] as Map),
      ]),
      _card([
        Text('حكمها', style: _title),
        Text('${r['hukm']}', style: _body),
        Divider(height: S.lg, color: C.hairline),
        Text('مسائل مهمة', style: _title),
        for (final t in (r['issues'] as List).cast<String>()) _bullet(t),
        Divider(height: S.lg, color: C.hairline),
        Text('الأضحية عن الميت', style: _title),
        Text('${r['deceased']}', style: _body),
        const SizedBox(height: S.sm),
        Text('${r['disclaimer']}', style: _note),
        _article('ruling'),
      ]),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final d = data;
    if (d == null) return const LoadingPage(title: 'أضحيتي');
    final hy = udhiyaYear(hijriToday(offset, today));
    final dt = udhiyaDates(hy, offset);
    final toEid = math.max(0, daysBetween(today, dt.days.first));
    return AppPage(title: 'أضحيتي', children: [
      HeroBanner(
        colors: G.gold,
        icon: Icons.festival_rounded,
        kicker: 'فصلِّ لربك وانحر',
        title: 'أضحيتي',
        subtitle: 'مواعيدها وشروطها وذبحها وتوزيعها، من «المرجع الديني»',
        stats: toEid > 0 ? [(toEid, 'الأيام حتى العيد')] : const [],
      ),
      ChipBar<String>(
        items: const [('dates', 'مواعيدها'), ('animal', 'شروطها'), ('slaughter', 'الذبح'), ('share', 'التوزيع'), ('ruling', 'حكمها')],
        value: part,
        onChanged: (v) {
          HapticFeedback.selectionClick();
          setState(() => part = v);
        },
      ),
      ...switch (part) {
        'animal' => _animal(d),
        'slaughter' => _slaughter(d),
        'share' => _share(d),
        'ruling' => _ruling(d),
        _ => _dates(d, dt, hy),
      },
      Text('الأحكام منقولة كما هي من «المرجع الديني» في غَرْس. تُحسب التواريخ بتقويم أم القرى مع فرق التاريخ الهجري في الإعدادات.', textAlign: TextAlign.center, style: mutedStyle.copyWith(fontSize: 12.5)),
    ]);
  }
}
