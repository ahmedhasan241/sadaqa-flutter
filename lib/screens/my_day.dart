import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../services/prayer.dart';
import '../services/store.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../widgets/ui.dart';

// v1.62.3 «يومي مع الصلاة»: the day as the six spans between the prayers. The person puts what they mean to do in
// each span and ticks it off; the span they are in now is marked, a few sunnah acts of each span can be added
// with a tap, and what was left undone yesterday can be moved to today. The day starts at Fajr, so the night
// after Isha belongs to the day before it. Kept on the phone under 'myDay' (the last seven days).

typedef MyDaySlot = ({String id, String name, String from, String to, List<String> ideas});

const List<MyDaySlot> myDaySlots = [
  (id: 'fajr', name: 'بعد الفجر', from: 'Fajr', to: 'Sunrise', ideas: ['أذكار الصباح', 'ورد القرآن']),
  (id: 'duha', name: 'الضحى', from: 'Sunrise', to: 'Dhuhr', ideas: ['صلاة الضحى']),
  (id: 'dhuhr', name: 'بعد الظهر', from: 'Dhuhr', to: 'Asr', ideas: ['راتبة الظهر']),
  (id: 'asr', name: 'بعد العصر', from: 'Asr', to: 'Maghrib', ideas: ['أذكار المساء']),
  (id: 'maghrib', name: 'بعد المغرب', from: 'Maghrib', to: 'Isha', ideas: ['راتبة المغرب']),
  (id: 'isha', name: 'بعد العشاء', from: 'Isha', to: 'Fajr', ideas: ['الوتر', 'أذكار النوم', 'سورة الملك']),
];

/// The span [now] (minutes since midnight) falls in, given the day's prayer times in minutes; before Fajr it
/// is still the night after Isha.
String myDaySlotAt(Map<String, int> t, int now) {
  if (now < t['Fajr']!) return 'isha';
  for (final s in myDaySlots.take(5)) {
    if (now >= t[s.from]! && now < t[s.to]!) return s.id;
  }
  return 'isha';
}

/// The day a plan belongs to: it starts at Fajr, so before Fajr it is still yesterday's.
String myDayKey(DateTime today, int now, int fajr) => dateKey(now < fajr ? DateTime(today.year, today.month, today.day - 1) : today);

List<Map> myDayTasks(Map s, String day) => [for (final x in (((s['plans'] as Map?) ?? const {})[day] as List?) ?? const []) Map.of(x as Map)];

Map<String, dynamic> _withDay(Map s, String day, List<Map> tasks) {
  final plans = Map<String, dynamic>.from((s['plans'] as Map?) ?? const {})..[day] = tasks;
  if (tasks.isEmpty) plans.remove(day);
  // Only the last seven days are kept.
  final keys = plans.keys.toList()..sort();
  for (final k in keys.take(keys.length > 7 ? keys.length - 7 : 0)) {
    plans.remove(k);
  }
  return {...s, 'plans': plans};
}

Map<String, dynamic> myDayAdd(Map s, String day, String slot, String text, String id) =>
    _withDay(s, day, [...myDayTasks(s, day), {'id': id, 'slot': slot, 'text': text.trim(), 'done': false}]);
Map<String, dynamic> myDayToggle(Map s, String day, String id) =>
    _withDay(s, day, [for (final x in myDayTasks(s, day)) x['id'] == id ? {...x, 'done': x['done'] != true} : x]);
Map<String, dynamic> myDayRemove(Map s, String day, String id) => _withDay(s, day, [for (final x in myDayTasks(s, day)) if (x['id'] != id) x]);

/// The latest day before [day] with tasks left undone, if any.
String? myDayLeftover(Map s, String day) {
  final keys = [for (final k in ((s['plans'] as Map?) ?? const {}).keys) '$k']..sort();
  for (final k in keys.reversed) {
    if (k.compareTo(day) < 0 && myDayTasks(s, k).any((x) => x['done'] != true)) return k;
  }
  return null;
}

/// Moves what was left undone on [from] to [to], in the same spans.
Map<String, dynamic> myDayCarry(Map s, String from, String to) {
  final left = [for (final x in myDayTasks(s, from)) if (x['done'] != true) x];
  final t = _withDay(s, from, [for (final x in myDayTasks(s, from)) if (x['done'] == true) x]);
  return _withDay(t, to, [...myDayTasks(t, to), ...left]);
}

/// «٥:١٢ ص» from minutes since midnight.
String myDayClock(int mins) {
  final m = ((mins % 1440) + 1440) % 1440, h = m ~/ 60;
  return '${toAr(h % 12 == 0 ? 12 : h % 12)}:${toAr(two(m % 60))} ${h < 12 ? 'ص' : 'م'}';
}

int _mins(DateTime t) => t.hour * 60 + t.minute;

class MyDayScreen extends StatefulWidget {
  /// For tests: the moment to plan from.
  final DateTime? now;
  const MyDayScreen({super.key, this.now});
  @override
  State<MyDayScreen> createState() => _MyDayScreenState();
}

class _MyDayScreenState extends State<MyDayScreen> {
  Map<String, dynamic>? state;
  Map<String, int>? times;
  late DateTime now;
  final text = TextEditingController();
  String? slot;

  @override
  void initState() {
    super.initState();
    now = widget.now ?? DateTime.now();
    () async {
      final c = await Prayer.city();
      final d = Prayer.dayFor(c, now);
      final s = Map<String, dynamic>.from(await Store.get<Map>('myDay', const {}));
      if (!mounted) return;
      setState(() {
        times = {for (final k in ['Fajr', 'Sunrise', 'Dhuhr', 'Asr', 'Maghrib', 'Isha']) k: _mins(d.t[k]!)};
        state = s;
      });
    }();
  }

  @override
  void dispose() {
    text.dispose();
    super.dispose();
  }

  Future<void> _put(Map<String, dynamic> s) async {
    setState(() => state = s);
    await Store.set('myDay', s);
  }

  String get _id => '${DateTime.now().microsecondsSinceEpoch}';

  @override
  Widget build(BuildContext context) {
    final s = state, t = times;
    if (s == null || t == null) return const LoadingPage(title: 'يومي مع الصلاة');
    final nowMin = _mins(now);
    final day = myDayKey(now, nowMin, t['Fajr']!);
    final current = myDaySlotAt(t, nowMin);
    final target = slot ?? current;
    final tasks = myDayTasks(s, day);
    final done = tasks.where((x) => x['done'] == true).length;
    final left = myDayLeftover(s, day);
    final leftN = left == null ? 0 : myDayTasks(s, left).where((x) => x['done'] != true).length;

    void add(String slotId, String what) {
      if (what.trim().isEmpty) return;
      HapticFeedback.lightImpact();
      _put(myDayAdd(s, day, slotId, what, _id));
    }

    return AppPage(title: 'يومي مع الصلاة', children: [
      HeroBanner(
        colors: G.primary,
        icon: Icons.view_timeline_rounded,
        kicker: 'يبدأ يومك بالفجر',
        title: 'يومي مع الصلاة',
        subtitle: 'رتّب ما تريد فعله بين الصلوات، فتكون الصلاة محور يومك',
        stats: [(tasks.length, 'مهمة اليوم'), (done, 'تمّت')],
      ),
      if (left != null && leftN > 0)
        AppCard(
          child: Row(children: [
            Icon(Icons.history_rounded, color: C.primary),
            const SizedBox(width: S.sm),
            Expanded(child: Text('بقي من أمس ما لم يتم: ${toAr(leftN)}', style: TextStyle(color: C.text, fontWeight: FontWeight.w700))),
            TextButton(onPressed: () => _put(myDayCarry(s, left, day)), child: Text('انقلها إلى اليوم', style: TextStyle(color: C.primary, fontWeight: FontWeight.w700))),
          ]),
        ),
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('ماذا تريد أن تفعل؟', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: C.text)),
          const SizedBox(height: S.sm),
          TextField(
            controller: text,
            maxLength: 80,
            textInputAction: TextInputAction.done,
            onSubmitted: (v) {
              add(target, v);
              text.clear();
            },
            decoration: InputDecoration(
              counterText: '',
              hintText: 'مثلًا: مراجعة الدرس، زيارة أمي',
              prefixIcon: Icon(Icons.edit_note_rounded, color: C.muted),
              filled: true,
              fillColor: C.paper,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(R.button), borderSide: BorderSide(color: C.hairline)),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(R.button), borderSide: BorderSide(color: C.hairline)),
            ),
          ),
          const SizedBox(height: S.sm),
          ChipBar<String>(items: [for (final x in myDaySlots) (x.id, x.name)], value: target, onChanged: (v) => setState(() => slot = v)),
          const SizedBox(height: S.sm),
          AppButton('أضف', icon: Icons.add_rounded, onPressed: () {
            add(target, text.text);
            text.clear();
          }),
        ]),
      ),
      for (final x in myDaySlots) _slotCard(x, t, current, s, day, tasks, add),
      Text('يبقى ما تكتبه على جهازك فقط. تُحسب الأوقات لمدينتك في «مواقيت الصلاة».', textAlign: TextAlign.center, style: mutedStyle.copyWith(fontSize: 12.5)),
    ]);
  }

  Widget _slotCard(MyDaySlot x, Map<String, int> t, String current, Map s, String day, List<Map> tasks, void Function(String, String) add) {
    final mine = tasks.where((e) => e['slot'] == x.id).toList();
    final isNow = x.id == current;
    final have = mine.map((e) => e['text']).toSet();
    final ideas = x.ideas.where((i) => !have.contains(i)).toList();
    return AppCard(
      child: Container(
        decoration: isNow ? BoxDecoration(border: BorderDirectional(start: BorderSide(color: C.primary, width: 3))) : null,
        padding: isNow ? const EdgeInsetsDirectional.only(start: S.sm) : EdgeInsets.zero,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(child: Text(x.name, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: C.text))),
            if (isNow)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                decoration: BoxDecoration(color: C.primarySoft, borderRadius: BorderRadius.circular(99), border: Border.all(color: C.primary)),
                child: Text('الآن', style: TextStyle(color: C.primary, fontWeight: FontWeight.w800, fontSize: 12)),
              ),
          ]),
          Text('${myDayClock(t[x.from]!)} إلى ${myDayClock(t[x.to]!)}', style: mutedStyle.copyWith(fontSize: 12.5)),
          for (final e in mine)
            Row(children: [
              IconButton(
                onPressed: () {
                  HapticFeedback.selectionClick();
                  _put(myDayToggle(s, day, '${e['id']}'));
                },
                icon: Icon(e['done'] == true ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded, color: e['done'] == true ? C.primary : C.muted),
                tooltip: e['done'] == true ? 'لم يتم' : 'تمّ',
              ),
              Expanded(
                child: Text(
                  '${e['text']}',
                  style: TextStyle(color: e['done'] == true ? C.muted : C.text, fontSize: 15, decoration: e['done'] == true ? TextDecoration.lineThrough : null),
                ),
              ),
              IconButton(onPressed: () => _put(myDayRemove(s, day, '${e['id']}')), icon: Icon(Icons.close_rounded, color: C.muted, size: 18), tooltip: 'حذف'),
            ]),
          if (ideas.isNotEmpty) ...[
            const SizedBox(height: 4),
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (final i in ideas)
                ActionChip(
                  avatar: Icon(Icons.add_rounded, size: 16, color: C.primary),
                  label: Text(i, style: TextStyle(color: C.text, fontSize: 12.5)),
                  backgroundColor: C.card,
                  side: BorderSide(color: C.hairline),
                  onPressed: () => add(x.id, i),
                ),
            ]),
          ],
        ]),
      ),
    );
  }
}
