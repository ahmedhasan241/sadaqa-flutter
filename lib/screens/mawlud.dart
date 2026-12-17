import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';
import '../data/repo.dart';
import '../routes.dart' show go;
import '../services/prayer.dart';
import '../services/seasons.dart' show daysBetween, hijriOf;
import '../services/store.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../widgets/ui.dart';
import 'kin_tools.dart' show fullDateLabel;
import 'learn.dart' show TopicScreen;

// v1.62.3 «مولودي»: the newborn's days. Pick the birth date (and boy or girl) to see the seventh day, the best day
// for the aqiqah (the day of birth counts as the first), then the fourteenth and twenty-first for those who miss
// it, each as weekday, Gregorian and Hijri dates and how far away it is; what the aqiqah is; and the newborn's
// sunan to tick. Kept on the phone under 'mawlud'. Every ruling is copied word for word from the aqiqah article
// in «المرجع الديني» (mawlud.json, built from learn.json; a test checks each text is there).

/// The seventh, fourteenth and twenty-first days, counting the day of birth as the first.
List<DateTime> mawludDays(DateTime birth) => [for (final n in [7, 14, 21]) DateTime(birth.year, birth.month, birth.day + n - 1)];

/// Which day of the child's life [today] is (the day of birth is the first).
int mawludDayNo(DateTime birth, DateTime today) => daysBetween(birth, today) + 1;

/// «اليوم»، «غدًا»، «بعد ٣ أيام» or «مضى».
String mawludWhen(DateTime day, DateTime today) {
  final n = daysBetween(today, day);
  if (n < 0) return 'مضى';
  if (n == 0) return 'اليوم';
  if (n == 1) return 'غدًا';
  return 'بعد ${arCount(n, daysN)}';
}

const _weekdays = ['الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت', 'الأحد'];

/// «الخميس ٢٤ ديسمبر ٢٠٢٦».
String mawludDate(DateTime d) => '${_weekdays[d.weekday - 1]} ${fullDateLabel(dateKey(d))}';

/// «١٤ رجب ١٤٤٨ هـ», after the Hijri day shift chosen in settings.
String mawludHijri(DateTime d, int offset) {
  final h = hijriOf(DateTime(d.year, d.month, d.day + offset));
  return '${toAr(h.d)} ${hijriMonths[h.m - 1]} ${toAr(h.y)} هـ';
}

/// The note to share with family: who was born and when the aqiqah is.
String mawludShareText({required String name, required bool boy, required DateTime seventh, required int offset}) {
  final who = name.trim().isNotEmpty ? 'رزقنا الله بـ«${name.trim()}»' : (boy ? 'رزقنا الله بمولود' : 'رزقنا الله بمولودة');
  return '$who، والحمد لله.\nالعقيقة إن شاء الله يوم ${mawludDate(seventh)}، الموافق ${mawludHijri(seventh, offset)}.';
}

class MawludScreen extends StatefulWidget {
  /// For tests: today's date.
  final DateTime? today;
  const MawludScreen({super.key, this.today});
  @override
  State<MawludScreen> createState() => _MawludScreenState();
}

class _MawludScreenState extends State<MawludScreen> {
  Map? data;
  Map<String, dynamic> s = {};
  int offset = 0;
  final name = TextEditingController();

  DateTime get today {
    final t = widget.today ?? DateTime.now();
    return DateTime(t.year, t.month, t.day);
  }

  @override
  void initState() {
    super.initState();
    () async {
      final d = await Repo.load('mawlud');
      final v = Map<String, dynamic>.from(await Store.get<Map>('mawlud', const {}));
      final o = await Prayer.hijriOffset();
      if (!mounted) return;
      setState(() {
        data = d as Map;
        s = v;
        offset = o;
        name.text = '${v['name'] ?? ''}';
      });
    }();
  }

  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  Future<void> _put(Map<String, dynamic> v) async {
    setState(() => s = v);
    await Store.set('mawlud', v);
  }

  Future<void> _pickBirth() async {
    final cur = s['birth'] is String ? DateTime.tryParse(s['birth']) : null;
    final picked = await showDatePicker(
      context: context,
      initialDate: cur ?? today,
      firstDate: DateTime(today.year - 3, today.month, today.day),
      lastDate: today,
      helpText: 'تاريخ الولادة',
    );
    if (picked != null) await _put({...s, 'birth': dateKey(picked)});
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

  Widget _bullet(String t) => Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(padding: const EdgeInsets.only(top: 9), child: Container(width: 6, height: 6, decoration: BoxDecoration(color: C.primary, shape: BoxShape.circle))),
          const SizedBox(width: S.sm),
          Expanded(child: Text(t, style: _body)),
        ]),
      );

  Widget _quote(Map x) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('«${x['text']}»', textAlign: TextAlign.center, style: serifStyle.copyWith(fontSize: 17.5, height: 1.9)),
        const SizedBox(height: 4),
        Text('${x['src']}', textAlign: TextAlign.center, style: mutedStyle.copyWith(fontSize: 12)),
      ]);

  @override
  Widget build(BuildContext context) {
    final d = data;
    if (d == null) return const LoadingPage(title: 'مولودي');
    final birth = s['birth'] is String ? DateTime.tryParse(s['birth']) : null;
    final boy = s['boy'] != false;
    final done = ((s['done'] as List?) ?? const []).cast<num>().map((e) => e.toInt()).toSet();
    final sunan = (d['SUNAN'] as List).cast<String>();
    final days = birth == null ? const <DateTime>[] : mawludDays(birth);
    const dayNames = ['اليوم السابع', 'اليوم الرابع عشر', 'اليوم الحادي والعشرون'];
    return AppPage(title: 'مولودي', children: [
      HeroBanner(
        colors: G.rose,
        icon: Icons.child_care_rounded,
        kicker: 'العقيقة وسنن المولود',
        title: 'مولودي',
        subtitle: 'موعد العقيقة بالميلادي والهجري، وسنن المولود من يوم ولادته',
        stats: [if (birth != null) (mawludDayNo(birth, today), 'يومه من الولادة'), (done.length, 'من سنن المولود')],
      ),
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('المولود', style: _title),
          const SizedBox(height: S.sm),
          TextField(
            controller: name,
            maxLength: 40,
            onChanged: (v) => _put({...s, 'name': v.trim()}),
            decoration: InputDecoration(
              counterText: '',
              hintText: 'اسمه (اختياري)',
              prefixIcon: Icon(Icons.badge_outlined, color: C.muted),
              filled: true,
              fillColor: C.paper,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(R.button), borderSide: BorderSide(color: C.hairline)),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(R.button), borderSide: BorderSide(color: C.hairline)),
            ),
          ),
          const SizedBox(height: S.sm),
          ChipBar<bool>(items: const [(true, 'ولد'), (false, 'بنت')], value: boy, onChanged: (v) => _put({...s, 'boy': v})),
          const SizedBox(height: S.sm),
          if (birth != null) ...[
            Text('وُلد ${mawludDate(birth)}', style: _body),
            Text('الموافق ${mawludHijri(birth, offset)}', style: mutedStyle),
            const SizedBox(height: S.sm),
          ],
          AppButton(birth == null ? 'اختر تاريخ الولادة' : 'غيّر تاريخ الولادة', icon: Icons.event_rounded, outline: birth != null, onPressed: _pickBirth),
        ]),
      ),
      if (birth != null)
        AppCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('موعد العقيقة', style: _title),
            for (final (i, day) in days.indexed)
              Container(
                margin: const EdgeInsets.only(top: S.sm),
                padding: const EdgeInsets.all(S.sm + 2),
                decoration: BoxDecoration(
                  color: i == 0 ? C.primarySoft : C.paper,
                  borderRadius: BorderRadius.circular(R.md),
                  border: Border.all(color: i == 0 ? C.primary : C.hairline),
                ),
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(dayNames[i], style: TextStyle(fontWeight: FontWeight.w800, color: i == 0 ? C.primary : C.text)),
                      Text(mawludDate(day), style: TextStyle(color: C.text, fontSize: 14)),
                      Text(mawludHijri(day, offset), style: mutedStyle.copyWith(fontSize: 12.5)),
                    ]),
                  ),
                  Text(mawludWhen(day, today), style: TextStyle(fontWeight: FontWeight.w700, color: i == 0 ? C.primary : C.muted, fontSize: 13)),
                ]),
              ),
            const SizedBox(height: S.sm),
            for (final t in (d['TIMES'] as List).cast<String>()) _bullet(t),
            const SizedBox(height: S.sm),
            AppButton('مشاركة موعد العقيقة', icon: Icons.ios_share_rounded, outline: true, onPressed: () {
              SharePlus.instance.share(ShareParams(text: mawludShareText(name: name.text, boy: boy, seventh: days.first, offset: offset)));
            }),
          ]),
        ),
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('مقدارها', style: _title),
          const SizedBox(height: S.xs),
          _quote(d['AMOUNT'] as Map),
          const SizedBox(height: S.sm),
          Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(color: C.primarySoft, borderRadius: BorderRadius.circular(99), border: Border.all(color: C.primary)),
              child: Text(boy ? 'عن الولد: شاتان مكافئتان' : 'عن البنت: شاة', style: TextStyle(color: C.primary, fontWeight: FontWeight.w800)),
            ),
          ),
          const SizedBox(height: S.sm),
          Text('${d['AMOUNT_NOTE']}', style: _body),
          const SizedBox(height: S.xs),
          Text('${d['MALIKI']}', style: mutedStyle.copyWith(fontSize: 13.5)),
        ]),
      ),
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(child: Text('سنن المولود', style: _title)),
            Text('${toAr(done.length)} من ${toAr(sunan.length)}', style: mutedStyle),
          ]),
          for (final (i, t) in sunan.indexed)
            InkWell(
              onTap: () {
                HapticFeedback.selectionClick();
                final next = {...done};
                if (!next.remove(i)) next.add(i);
                _put({...s, 'done': (next.toList()..sort())});
              },
              borderRadius: BorderRadius.circular(R.sm),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Icon(done.contains(i) ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded, color: done.contains(i) ? C.primary : C.muted, semanticLabel: done.contains(i) ? 'تمّت' : 'لم تتم'),
                  const SizedBox(width: S.sm),
                  Expanded(child: Text(t, style: _body)),
                ]),
              ),
            ),
        ]),
      ),
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _quote(d['HADITH'] as Map),
          Divider(height: S.lg, color: C.hairline),
          Text('${d['INTRO']}', style: _body),
          const SizedBox(height: S.sm),
          Text('${d['SHARING']}', style: _body),
          const SizedBox(height: S.sm),
          AppButton('اقرأ مقال العقيقة كاملًا', icon: Icons.menu_book_rounded, outline: true, onPressed: () => _open('${d['ARTICLE']}')),
        ]),
      ),
      if (birth != null)
        Center(
          child: TextButton(
            onPressed: () {
              name.clear();
              _put({});
            },
            child: Text('ابدأ لمولود آخر', style: TextStyle(color: C.primary)),
          ),
        ),
      Text('يبقى ما تكتبه على جهازك فقط. الأحكام منقولة كما هي من «المرجع الديني» في غَرْس.', textAlign: TextAlign.center, style: mutedStyle.copyWith(fontSize: 12.5)),
    ]);
  }
}
