import 'package:flutter/services.dart';
import 'package:hijri/hijri_calendar.dart';
import 'package:material_ui/material_ui.dart';
import '../data/repo.dart';
import '../routes.dart';
import '../services/prayer.dart';
import '../services/seasons.dart';
import '../services/store.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../widgets/ui.dart';

// ---------------- Hijri ↔ Gregorian converter ----------------

/// «محوّل التاريخ»: Gregorian → Hijri and Hijri → Gregorian on the Umm al-Qura calendar, with the
/// person's Hijri adjustment from the settings, the weekday, how far it is from today, and any
/// occasion that falls on it.
class DateConverterScreen extends StatefulWidget {
  const DateConverterScreen({super.key});
  @override
  State<DateConverterScreen> createState() => _DateConverterScreenState();
}

class _DateConverterScreenState extends State<DateConverterScreen> {
  // The Umm al-Qura table in the hijri package runs 1356–1500 AH; stay safely inside it.
  static const _minH = 1357, _maxH = 1499;
  static final _minG = DateTime(1938, 1, 1), _maxG = DateTime(2075, 12, 31);

  String mode = 'g2h';
  int offset = 0;
  List occasions = [];
  late DateTime greg;
  late int hd, hm, hy;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    greg = DateTime(now.year, now.month, now.day);
    final h = hijriToday(0);
    hd = h.d;
    hm = h.m;
    hy = h.y;
    Future.wait([Prayer.hijriOffset(), Repo.load('hijri')]).then((v) {
      if (!mounted) return;
      setState(() {
        offset = v[0] as int;
        occasions = (v[1] as Map)['OCCASIONS'] as List;
        final t = hijriToday(offset);
        hd = t.d;
        hm = t.m;
        hy = t.y;
      });
    });
  }

  int get _monthLength => HijriCalendar().getDaysInMonth(hy, hm);

  ({int d, int m, int y}) get _hijriOfGreg => hijriOf(greg.add(Duration(days: offset)));
  DateTime get _gregOfHijri => gregorianOf(hd.clamp(1, _monthLength), hm, hy, offset);

  Future<void> _pickGreg() async {
    final d = await showDatePicker(
      context: context,
      initialDate: greg.isBefore(_minG) || greg.isAfter(_maxG) ? DateTime.now() : greg,
      firstDate: _minG,
      lastDate: _maxG,
      helpText: 'اختر التاريخ الميلادي',
      confirmText: 'تم',
      cancelText: 'إلغاء',
    );
    if (d != null) setState(() => greg = d);
  }

  String _weekday(DateTime d) => weekdays[d.weekday % 7];

  String _distance(DateTime d) {
    final n = daysBetween(DateTime.now(), d);
    if (n == 0) return 'اليوم';
    if (n == 1) return 'غدًا';
    if (n == -1) return 'أمس';
    return n > 0 ? 'بعد ${arCount(n, daysN)}' : 'منذ ${arCount(-n, daysN)}';
  }

  String? _occasion(int m, int d) {
    final o = occasions.where((x) => x['hm'] == m && x['hd'] == d).firstOrNull;
    if (o != null) return o['name'];
    if ([13, 14, 15].contains(d) && !(m == 12 && d == 13)) return 'من الأيام البيض — يُستحب صيامها';
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final g2h = mode == 'g2h';
    final h = _hijriOfGreg;
    final g = _gregOfHijri;
    final resultDate = g2h ? greg : g;
    final (rd, rm, ry) = g2h ? (h.d, h.m, h.y) : (hd.clamp(1, _monthLength), hm, hy);
    final occ = _occasion(rm, rd);
    return AppPage(title: 'محوّل التاريخ', children: [
      const HeroBanner(
        kicker: 'تقويم أم القرى',
        title: 'هجري ↔ ميلادي',
        subtitle: 'حوّل أي تاريخ بين التقويمين واعرف يومه وكم يفصلك عنه',
        icon: Icons.event_repeat_rounded,
        colors: G.night,
      ),
      ChipBar<String>(
        items: const [('g2h', 'من الميلادي إلى الهجري'), ('h2g', 'من الهجري إلى الميلادي')],
        value: mode,
        onChanged: (v) => setState(() => mode = v),
      ),
      if (g2h)
        AppCard(
          onTap: _pickGreg,
          child: Row(children: [
            const IconCircle(Icons.calendar_today_rounded),
            const SizedBox(width: S.md),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('التاريخ الميلادي', style: mutedStyle),
                Text('${_weekday(greg)} ${toAr(greg.day)} ${gregMonths[greg.month - 1]} ${toAr(greg.year)} م', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 17)),
              ]),
            ),
            Text('تغيير', style: TextStyle(color: C.primary, fontWeight: FontWeight.w700)),
          ]),
        )
      else
        AppCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('التاريخ الهجري', style: mutedStyle),
            const SizedBox(height: S.sm),
            Row(children: [
              Expanded(
                flex: 2,
                child: _Drop<int>(
                  label: 'اليوم',
                  value: hd.clamp(1, _monthLength),
                  items: [for (var d = 1; d <= _monthLength; d++) (d, toAr(d))],
                  onChanged: (v) => setState(() => hd = v),
                ),
              ),
              const SizedBox(width: S.sm),
              Expanded(
                flex: 4,
                child: _Drop<int>(
                  label: 'الشهر',
                  value: hm,
                  items: [for (var m = 1; m <= 12; m++) (m, hijriMonths[m - 1])],
                  onChanged: (v) => setState(() => hm = v),
                ),
              ),
            ]),
            const SizedBox(height: S.sm),
            Row(children: [
              const Text('السنة', style: TextStyle(fontWeight: FontWeight.w700)),
              const Spacer(),
              IconButton.filledTonal(onPressed: hy > _minH ? () => setState(() => hy--) : null, icon: const Icon(Icons.remove_rounded)),
              SizedBox(width: 90, child: Text('${toAr(hy)} هـ', textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 18, color: C.primary))),
              IconButton.filledTonal(onPressed: hy < _maxH ? () => setState(() => hy++) : null, icon: const Icon(Icons.add_rounded)),
            ]),
          ]),
        ),
      Container(
        padding: const EdgeInsets.all(S.lg),
        decoration: BoxDecoration(gradient: const LinearGradient(colors: G.primary, begin: Alignment.topRight, end: Alignment.bottomLeft), borderRadius: BorderRadius.circular(R.lg), boxShadow: raisedShadow),
        child: Column(children: [
          Text(g2h ? 'يوافق بالتقويم الهجري' : 'يوافق بالتقويم الميلادي', style: TextStyle(color: C.goldLight, fontSize: 13)),
          const SizedBox(height: 4),
          Text(
            g2h ? '${toAr(h.d)} ${hijriMonths[h.m - 1]} ${toAr(h.y)} هـ' : '${toAr(g.day)} ${gregMonths[g.month - 1]} ${toAr(g.year)} م',
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 26, height: 1.6),
          ),
          Text('${_weekday(resultDate)} · ${_distance(resultDate)}', style: const TextStyle(color: C.onPrimaryMuted, fontSize: 14)),
          if (!g2h) Text('${toAr(g.day)}/${toAr(g.month)}/${toAr(g.year)}', style: const TextStyle(color: C.onPrimaryMuted, fontSize: 13)),
          if (g2h) Text('${toAr(ry)}/${toAr(rm)}/${toAr(rd)} هـ', style: const TextStyle(color: C.onPrimaryMuted, fontSize: 13)),
          if (occ != null) ...[
            const SizedBox(height: S.sm),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
              decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(99)),
              child: Text(occ, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13)),
            ),
          ],
        ]),
      ),
      Row(children: [
        Expanded(
          child: AppButton('اليوم', outline: true, icon: Icons.today_rounded, onPressed: () {
            final now = DateTime.now();
            final t = hijriToday(offset);
            setState(() {
              greg = DateTime(now.year, now.month, now.day);
              hd = t.d;
              hm = t.m;
              hy = t.y;
            });
          }),
        ),
        const SizedBox(width: S.sm),
        Expanded(
          child: AppButton('اعكس التحويل', outline: true, icon: Icons.swap_horiz_rounded, onPressed: () {
            setState(() {
              if (g2h) {
                hd = h.d;
                hm = h.m;
                hy = h.y.clamp(_minH, _maxH);
                mode = 'h2g';
              } else {
                final x = g.isBefore(_minG) ? _minG : (g.isAfter(_maxG) ? _maxG : g);
                greg = x;
                mode = 'g2h';
              }
            });
          }),
        ),
      ]),
      AppButton('عمري بالهجري', icon: Icons.hourglass_bottom_rounded, outline: true, onPressed: () => go(context, routeFor('/hijri-age')!)),
      Text(
        'الحساب وفق تقويم أم القرى${offset != 0 ? '، مع تعديل ${offset > 0 ? '+' : '−'}${toAr(offset.abs())} يوم من الإعدادات' : ''}. قد يختلف يومًا عن رؤية الهلال في بلدك.',
        textAlign: TextAlign.center,
        style: mutedStyle.copyWith(fontSize: 12),
      ),
    ]);
  }
}

class _Drop<T> extends StatelessWidget {
  final String label;
  final T value;
  final List<(T, String)> items;
  final ValueChanged<T> onChanged;
  const _Drop({required this.label, required this.value, required this.items, required this.onChanged});
  @override
  Widget build(BuildContext context) => DropdownButtonFormField<T>(
        key: ValueKey(value),
        initialValue: value,
        isExpanded: true,
        menuMaxHeight: 360,
        decoration: InputDecoration(
          labelText: label,
          filled: true,
          fillColor: C.paper,
          isDense: true,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(R.sm), borderSide: BorderSide(color: C.border)),
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(R.sm), borderSide: BorderSide(color: C.border)),
        ),
        items: [for (final (v, t) in items) DropdownMenuItem<T>(value: v, child: Text(t, style: const TextStyle(fontFamily: F.ui, fontSize: 15)))],
        onChanged: (v) => v == null ? null : onChanged(v),
      );
}

// ---------------- Qada (missed fasts and prayers) and fidya ----------------

const _prayerKeys = ['Fajr', 'Dhuhr', 'Asr', 'Maghrib', 'Isha'];
const _prayerAr = {'Fajr': 'الفجر', 'Dhuhr': 'الظهر', 'Asr': 'العصر', 'Maghrib': 'المغرب', 'Isha': 'العشاء'};

/// «قضاء الفوائت»: keep count of the fasts and prayers still owed and tick them off as they are
/// made up; plus a simple fidya calculator. Everything stays on the phone.
class QadaScreen extends StatefulWidget {
  const QadaScreen({super.key});
  @override
  State<QadaScreen> createState() => _QadaScreenState();
}

class _QadaScreenState extends State<QadaScreen> {
  String tab = 'fast';
  int fasts = 0, fastsDone = 0, prayersDone = 0, fidyaDays = 0;
  Map<String, int> prayers = {for (final k in _prayerKeys) k: 0};
  final meal = TextEditingController();
  final days = TextEditingController();
  String? ayah; // 2:184, from the bundled Quran text

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final m = await Store.get<Map>('qada', {});
    final q = await Repo.quran();
    String? a;
    for (final page in q['pages'] as List) {
      for (final x in page as List) {
        if (x[0] == 2 && x[1] == 184) a = x[2] as String;
      }
      if (a != null) break;
    }
    if (!mounted) return;
    setState(() {
      fasts = (m['fasts'] as num?)?.toInt() ?? 0;
      fastsDone = (m['fastsDone'] as num?)?.toInt() ?? 0;
      prayersDone = (m['prayersDone'] as num?)?.toInt() ?? 0;
      final p = (m['prayers'] as Map?) ?? {};
      prayers = {for (final k in _prayerKeys) k: (p[k] as num?)?.toInt() ?? 0};
      meal.text = (m['meal'] ?? '').toString();
      fidyaDays = (m['fidyaDays'] as num?)?.toInt() ?? 0;
      days.text = fidyaDays > 0 ? '$fidyaDays' : '';
      ayah = a;
    });
  }

  void _save() => Store.set('qada', {'fasts': fasts, 'fastsDone': fastsDone, 'prayers': prayers, 'prayersDone': prayersDone, 'meal': meal.text.trim(), 'fidyaDays': fidyaDays});

  void _set(VoidCallback f) {
    HapticFeedback.selectionClick();
    setState(f);
    _save();
  }

  @override
  void dispose() {
    meal.dispose();
    days.dispose();
    super.dispose();
  }

  int get _prayersLeft => prayers.values.fold(0, (a, b) => a + b);

  @override
  Widget build(BuildContext context) => AppPage(title: 'قضاء الفوائت', children: [
        HeroBanner(
          kicker: '«فَدَيْنُ اللَّهِ أَحَقُّ أَنْ يُقْضَى» متفق عليه',
          title: 'قضاء الفوائت والفدية',
          subtitle: 'سجّل ما عليك من صيام أو صلوات، وعلِّم ما تقضيه حتى تُتمّه بإذن الله',
          icon: Icons.history_rounded,
          colors: G.dusk,
          stats: [(fasts, 'يوم صيام متبقٍ'), (_prayersLeft, 'صلاة متبقية')],
        ),
        ChipBar<String>(
          items: const [('fast', 'قضاء الصيام'), ('prayer', 'قضاء الصلوات'), ('fidya', 'حاسبة الفدية')],
          value: tab,
          onChanged: (v) => setState(() => tab = v),
        ),
        ...switch (tab) {
          'fast' => _fast(),
          'prayer' => _prayer(),
          _ => _fidya(),
        },
        Text('العدّاد للتذكير والمتابعة فقط ويبقى على هاتفك. وللمسائل الخاصة اسأل عالمًا موثوقًا أو دار الإفتاء في بلدك.', textAlign: TextAlign.center, style: TextStyle(color: C.muted, fontSize: 12, height: 1.7)),
      ]);

  Widget _counter(int value, ValueChanged<int> onChanged, {double size = 40}) => Row(mainAxisSize: MainAxisSize.min, children: [
        IconButton.filledTonal(onPressed: value > 0 ? () => onChanged(value - 1) : null, icon: const Icon(Icons.remove_rounded)),
        SizedBox(width: size + 16, child: Text(toAr(value), textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w700, fontSize: size * 0.6, color: C.primary))),
        IconButton.filledTonal(onPressed: () => onChanged(value + 1), icon: const Icon(Icons.add_rounded)),
      ]);

  List<Widget> _fast() {
    final total = fasts + fastsDone;
    return [
      AppCard(
        child: Column(children: [
          const Text('أيام الصيام التي عليك', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
          const SizedBox(height: S.sm),
          _counter(fasts, (v) => _set(() => fasts = v), size: 56),
          const SizedBox(height: S.sm),
          if (total > 0) ...[
            LinearProgressIndicator(value: fastsDone / total, color: C.gold, backgroundColor: C.goldSoft, minHeight: 7, borderRadius: BorderRadius.circular(99)),
            const SizedBox(height: 4),
            Text('قضيت ${arCount(fastsDone, daysN)} من ${arCount(total, daysN)}', style: mutedStyle),
          ],
          const SizedBox(height: S.sm),
          AppButton(
            fasts == 0 ? (fastsDone > 0 ? 'أتممت القضاء — تقبّل الله منك' : 'أضف الأيام التي عليك أولًا') : 'صمت يومًا من القضاء',
            icon: Icons.check_circle_rounded,
            onPressed: fasts == 0
                ? null
                : () {
                    _set(() => (fasts--, fastsDone++));
                    if (fasts == 0 && mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('أتممت قضاء ما عليك من صيام — تقبّل الله منك 🤍')));
                  },
          ),
          if (fastsDone > 0)
            TextButton(onPressed: () => _set(() => fastsDone = 0), child: const Text('تصفير عدّاد ما قضيته')),
        ]),
      ),
      if (ayah != null)
        Container(
          padding: const EdgeInsets.all(S.lg),
          decoration: BoxDecoration(color: C.paper, borderRadius: BorderRadius.circular(R.lg), border: BorderDirectional(start: BorderSide(color: C.gold, width: 4))),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('﴿$ayah﴾', style: quranStyle.copyWith(fontSize: 20)),
            Text('سورة البقرة · آية ${toAr(184)}', style: mutedStyle.copyWith(color: C.gold)),
          ]),
        ),
      AppCard(
        color: C.primarySoft,
        child: const Text(
          'من أفطر في رمضان لعذر يزول كالمرض العارض والسفر والحيض والنفاس فعليه قضاء الأيام بعددها، ويحسن أن يبادر به قبل دخول رمضان التالي. أما من لا يستطيع الصيام لكبر أو مرض لا يُرجى شفاؤه فعليه الفدية (انظر «حاسبة الفدية»).',
          style: TextStyle(fontSize: 14, height: 1.8),
        ),
      ),
    ];
  }

  List<Widget> _prayer() => [
        AppCard(
          child: Column(children: [
            for (final k in _prayerKeys)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(children: [
                  Expanded(child: Text(_prayerAr[k]!, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16))),
                  _counter(prayers[k]!, (v) => _set(() => prayers[k] = v), size: 30),
                  const SizedBox(width: 4),
                  IconButton(
                    tooltip: 'صلّيت واحدة قضاءً',
                    onPressed: prayers[k]! > 0
                        ? () => _set(() {
                              prayers[k] = prayers[k]! - 1;
                              prayersDone++;
                            })
                        : null,
                    icon: Icon(Icons.check_circle_rounded, color: prayers[k]! > 0 ? C.primary : C.border, size: 30),
                  ),
                ]),
              ),
            const Divider(),
            Row(children: [
              Expanded(child: Text('المتبقي: ${toAr(_prayersLeft)}، قضيت: ${toAr(prayersDone)}', style: mutedStyle)),
              TextButton.icon(
                onPressed: () => _set(() {
                  for (final k in _prayerKeys) {
                    prayers[k] = prayers[k]! + 1;
                  }
                }),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('يوم كامل (٥ صلوات)'),
              ),
            ]),
          ]),
        ),
        AppCard(
          color: C.primarySoft,
          child: const Text(
            'اضغط ✓ بجانب الصلاة كلما صلّيت واحدة قضاءً. قال النبي ﷺ: «مَنْ نَسِيَ صَلَاةً أَوْ نَامَ عَنْهَا فَكَفَّارَتُهَا أَنْ يُصَلِّيَهَا إِذَا ذَكَرَهَا» رواه مسلم.',
            style: TextStyle(fontSize: 14, height: 1.8),
          ),
        ),
      ];

  List<Widget> _fidya() {
    final price = double.tryParse(meal.text.trim().replaceAll(',', '.').replaceAllMapped(RegExp('[٠-٩]'), (m) => '${'٠١٢٣٤٥٦٧٨٩'.indexOf(m[0]!)}')) ?? 0;
    final total = price * fidyaDays;
    String money(double v) => toAr(v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2));
    return [
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('عدد الأيام', style: TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Center(child: _counter(fidyaDays, (v) => _set(() => fidyaDays = v), size: 44)),
          const SizedBox(height: S.md),
          TextField(
            controller: meal,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            onChanged: (_) => _set(() {}),
            decoration: InputDecoration(
              labelText: 'قيمة إطعام مسكين ليوم واحد (بعملتك)',
              filled: true,
              fillColor: C.paper,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(R.sm)),
            ),
          ),
          const SizedBox(height: S.md),
          Container(
            padding: const EdgeInsets.all(S.md),
            decoration: BoxDecoration(color: C.goldSoft, borderRadius: BorderRadius.circular(R.md)),
            child: Column(children: [
              Text('الفدية: إطعام ${arCount(fidyaDays, const Noun('مسكين واحد', 'مسكينين', 'مساكين', 'مسكينًا'))}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
              if (total > 0) Text('بقيمة تقريبية ${money(total)}', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 22, color: C.primary)),
            ]),
          ),
        ]),
      ),
      AppCard(
        color: C.primarySoft,
        child: const Text(
          'الفدية إطعام مسكين عن كل يوم لمن لا يستطيع الصيام لكِبَر سنّ أو مرض لا يُرجى شفاؤه، ولا قضاء عليه. ويُرجع في تقدير مقدار الإطعام وقيمته إلى دار الإفتاء في بلدك.',
          style: TextStyle(fontSize: 14, height: 1.8),
        ),
      ),
    ];
  }
}
