import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../services/prayer.dart' show gregMonths;
import '../services/store.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../widgets/ui.dart';

// v1.56.0: «صلة الرحم» (the relatives you keep in touch with, and when you last did) and «رسالة إلى نفسي»
// (a letter sealed until the day you chose). Both are written by the user and add no religious text.

DateTime _day(DateTime t) => DateTime.utc(t.year, t.month, t.day);
DateTime _keyDay(String k) => _day(DateTime.parse(k));
int _daysBetween(String from, DateTime to) => _day(to).difference(_keyDay(from)).inDays;

String fullDateLabel(String k) {
  final d = DateTime.parse(k);
  return '${toAr(d.day)} ${gregMonths[d.month - 1]} ${toAr(d.year)}';
}

Future<bool> _confirmDelete(BuildContext context, String title) async =>
    await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title, textAlign: TextAlign.center),
        content: const Text('لا يمكن استرجاعه بعد الحذف.', textAlign: TextAlign.center),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          FilledButton(style: FilledButton.styleFrom(backgroundColor: C.danger), onPressed: () => Navigator.pop(ctx, true), child: const Text('احذف')),
        ],
      ),
    ) ==
    true;

InputDecoration _field(String hint, {IconData? icon}) => InputDecoration(
      counterText: '',
      hintText: hint,
      prefixIcon: icon == null ? null : Icon(icon, color: C.muted, size: 20),
      filled: true,
      fillColor: C.paper,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(R.button), borderSide: BorderSide(color: C.hairline)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(R.button), borderSide: BorderSide(color: C.hairline)),
    );

// ───────────────────────────── صلة الرحم ─────────────────────────────

const kinRelations = ['أب', 'أم', 'أخ', 'أخت', 'جد', 'جدة', 'عم', 'عمة', 'خال', 'خالة', 'قريب'];
const kinEvery = [(7, 'كل أسبوع'), (14, 'كل أسبوعين'), (30, 'كل شهر')];

/// A relative: {id, name, rel, every (days), log: [date keys of each call or visit]}, kept under 'kin'.
List<String> kinLog(Map p) => [for (final d in (p['log'] as List?) ?? const []) '$d']..sort();

/// Days since the last call or visit, or null before the first.
int? kinDaysSince(Map p, DateTime today) {
  final log = kinLog(p);
  return log.isEmpty ? null : _daysBetween(log.last, today);
}

int kinEveryOf(Map p) => (p['every'] as num?)?.toInt() ?? 14;

/// Time to get in touch: never yet, or as many days as the chosen rhythm have gone by.
bool kinDue(Map p, DateTime today) {
  final d = kinDaysSince(p, today);
  return d == null || d >= kinEveryOf(p);
}

/// Those whose time has come first (the longest overdue first), then the rest by how soon theirs comes.
List<Map> kinOrder(List<Map> kin, DateTime today) {
  int left(Map p) {
    final d = kinDaysSince(p, today);
    return d == null ? -100000 : kinEveryOf(p) - d;
  }

  return [...kin]..sort((a, b) {
      final c = left(a).compareTo(left(b));
      return c != 0 ? c : '${a['name']}'.compareTo('${b['name']}');
    });
}

/// Calls and visits in the last 30 days, today included.
int kinThisMonth(List<Map> kin, DateTime today) => kin.fold(0, (n, p) => n + kinLog(p).where((k) => _daysBetween(k, today) < 30).length);

/// Today marked (or unmarked again) for [p].
Map kinToggleToday(Map p, DateTime today) {
  final k = dateKey(today);
  final log = kinLog(p);
  return {...p, 'log': log.contains(k) ? (log..remove(k)) : (log..add(k))};
}

class KinScreen extends StatefulWidget {
  final DateTime? now;
  const KinScreen({super.key, this.now});
  @override
  State<KinScreen> createState() => _KinScreenState();
}

class _KinScreenState extends State<KinScreen> {
  List<Map>? kin;
  final name = TextEditingController();
  String rel = 'قريب';
  int every = 14;
  late final DateTime now = widget.now ?? DateTime.now();

  @override
  void initState() {
    super.initState();
    Store.get<List>('kin', const []).then((l) {
      if (mounted) setState(() => kin = [for (final p in l) if (p is Map) Map<String, dynamic>.from(p)]);
    });
  }

  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  Future<void> _put(List<Map> l) async {
    setState(() => kin = l);
    await Store.set('kin', l);
  }

  void _add() {
    final n = name.text.trim();
    if (n.isEmpty) return;
    FocusManager.instance.primaryFocus?.unfocus();
    HapticFeedback.lightImpact();
    name.clear();
    _put([...?kin, {'id': '${DateTime.now().microsecondsSinceEpoch}', 'name': n, 'rel': rel, 'every': every, 'log': <String>[]}]);
  }

  void _toggle(Map p) {
    HapticFeedback.selectionClick();
    _put([for (final x in kin!) x['id'] == p['id'] ? kinToggleToday(x, now) : x]);
  }

  Future<void> _remove(Map p) async {
    if (!await _confirmDelete(context, 'حذف ${p['name']}؟')) return;
    _put([for (final x in kin!) if (x['id'] != p['id']) x]);
  }

  @override
  Widget build(BuildContext context) {
    final l = kin;
    if (l == null) return const LoadingPage(title: 'صلة الرحم');
    final due = l.where((p) => kinDue(p, now)).length;
    return AppPage(title: 'صلة الرحم', children: [
      HeroBanner(
        colors: G.rose,
        icon: Icons.family_restroom_rounded,
        kicker: 'تواصل مع أهلك',
        title: 'صلة الرحم',
        subtitle: 'أضف أقاربك وكم مرة تحب أن تتواصل مع كل واحد، وسجّل كل اتصال أو زيارة',
        stats: [(l.length, 'قريب'), (due, 'حان وقتهم'), (kinThisMonth(l, now), 'تواصل خلال شهر')],
      ),
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('أضف قريبًا', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: C.text)),
          const SizedBox(height: S.sm),
          TextField(controller: name, maxLength: 40, textInputAction: TextInputAction.done, onSubmitted: (_) => _add(), decoration: _field('الاسم', icon: Icons.person_rounded)),
          const SizedBox(height: S.sm),
          ChipBar<String>(items: [for (final r in kinRelations) (r, r)], value: rel, onChanged: (r) => setState(() => rel = r)),
          const SizedBox(height: S.sm),
          ChipBar<int>(items: kinEvery, value: every, onChanged: (e) => setState(() => every = e)),
          const SizedBox(height: S.md),
          AppButton('أضف', icon: Icons.person_add_alt_1_rounded, onPressed: _add),
        ]),
      ),
      if (l.isEmpty)
        AppCard(child: Text('لم تضف أحدًا بعد. ابدأ بوالديك وإخوتك.', style: TextStyle(color: C.muted, fontSize: 14, height: 1.7)))
      else ...[
        const SectionTitle('أقاربك'),
        for (final p in kinOrder(l, now)) _person(p),
      ],
      Text('يبقى ما تكتبه على جهازك فقط.', style: TextStyle(color: C.muted, fontSize: 12.5)),
    ]);
  }

  Widget _person(Map p) {
    final d = kinDaysSince(p, now);
    final isDue = kinDue(p, now);
    final today = d == 0;
    final times = kinLog(p).length;
    final every = kinEvery.firstWhere((e) => e.$1 == kinEveryOf(p), orElse: () => (kinEveryOf(p), 'كل ${arCount(kinEveryOf(p), daysN)}')).$2;
    final status = d == null ? 'لم تسجّل تواصلًا بعد' : (today ? 'تواصلت اليوم' : 'آخر تواصل منذ ${arCount(d, daysN)}');
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          CircleAvatar(
            radius: 22,
            backgroundColor: C.roseSoft,
            child: Text(('${p['name']}'.characters.firstOrNull ?? '؟'), style: TextStyle(color: C.rose, fontWeight: FontWeight.w800, fontSize: 18)),
          ),
          const SizedBox(width: S.md),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${p['name']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: C.text, fontWeight: FontWeight.w800, fontSize: 16)),
              Text('${p['rel']}، $every', style: TextStyle(color: C.muted, fontSize: 12.5)),
            ]),
          ),
          IconButton(tooltip: 'حذف', onPressed: () => _remove(p), icon: Icon(Icons.delete_outline_rounded, color: C.muted)),
        ]),
        const SizedBox(height: S.sm),
        Row(children: [
          Icon(isDue ? Icons.notifications_active_rounded : Icons.check_circle_rounded, size: 18, color: isDue ? C.rose : C.primary),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              isDue ? '$status، حان وقت التواصل' : status,
              style: TextStyle(color: isDue ? C.rose : C.text, fontSize: 13.5, fontWeight: isDue ? FontWeight.w700 : FontWeight.w500),
            ),
          ),
          if (times > 0) Text(arCount(times, timesN), style: TextStyle(color: C.muted, fontSize: 12.5)),
        ]),
        const SizedBox(height: S.sm),
        today
            ? AppButton('سُجّل اليوم', icon: Icons.done_all_rounded, outline: true, onPressed: () => _toggle(p))
            : AppButton('تواصلت اليوم', icon: Icons.call_rounded, color: C.rose, onPressed: () => _toggle(p)),
      ]),
    );
  }
}

// ───────────────────────────── رسالة إلى نفسي ─────────────────────────────

const letterAfter = [(30, 'بعد شهر'), (90, 'بعد ٣ أشهر'), (182, 'بعد ٦ أشهر'), (365, 'بعد سنة')];

/// A letter: {id, text, written, opens (date keys), opened (bool)}, kept under 'letters'.
String letterOpens(DateTime written, int days) => dateKey(DateTime(written.year, written.month, written.day + days));

/// Days until [l] may be opened (0 once its day has come).
int letterDaysLeft(Map l, DateTime today) {
  final d = _keyDay('${l['opens']}').difference(_day(today)).inDays;
  return d < 0 ? 0 : d;
}

bool letterReady(Map l, DateTime today) => letterDaysLeft(l, today) == 0;

class LettersScreen extends StatefulWidget {
  final DateTime? now;
  const LettersScreen({super.key, this.now});
  @override
  State<LettersScreen> createState() => _LettersScreenState();
}

class _LettersScreenState extends State<LettersScreen> {
  List<Map>? letters;
  final text = TextEditingController();
  int after = 30;
  bool sealed = false;
  late final DateTime now = widget.now ?? DateTime.now();

  @override
  void initState() {
    super.initState();
    Store.get<List>('letters', const []).then((l) {
      if (mounted) setState(() => letters = [for (final x in l) if (x is Map) Map<String, dynamic>.from(x)]);
    });
  }

  @override
  void dispose() {
    text.dispose();
    super.dispose();
  }

  Future<void> _put(List<Map> l) async {
    setState(() => letters = l);
    await Store.set('letters', l);
  }

  void _seal() {
    final t = text.text.trim();
    if (t.isEmpty) return;
    FocusManager.instance.primaryFocus?.unfocus();
    HapticFeedback.mediumImpact();
    text.clear();
    sealed = true;
    _put([...?letters, {'id': '${DateTime.now().microsecondsSinceEpoch}', 'text': t, 'written': dateKey(now), 'opens': letterOpens(now, after), 'opened': false}]);
  }

  void _open(Map l) {
    HapticFeedback.mediumImpact();
    _put([for (final x in letters!) x['id'] == l['id'] ? {...x, 'opened': true} : x]);
  }

  Future<void> _remove(Map l) async {
    if (!await _confirmDelete(context, 'حذف هذه الرسالة؟')) return;
    _put([for (final x in letters!) if (x['id'] != l['id']) x]);
  }

  @override
  Widget build(BuildContext context) {
    final l = letters;
    if (l == null) return const LoadingPage(title: 'رسالة إلى نفسي');
    final opened = [for (final x in l) if (x['opened'] == true) x]..sort((a, b) => '${b['opens']}'.compareTo('${a['opens']}'));
    final ready = [for (final x in l) if (x['opened'] != true && letterReady(x, now)) x];
    final waiting = [for (final x in l) if (x['opened'] != true && !letterReady(x, now)) x]..sort((a, b) => '${a['opens']}'.compareTo('${b['opens']}'));
    return AppPage(title: 'رسالة إلى نفسي', children: [
      HeroBanner(
        colors: G.dusk,
        icon: Icons.markunread_mailbox_rounded,
        kicker: 'اكتب لنفسك اليوم',
        title: 'رسالة إلى نفسي',
        subtitle: 'اكتب ما تتمنّاه، وما تعزم عليه، وما تحب أن تتذكّره. تُختم الرسالة ولا تُفتح إلا في موعدها',
        stats: [(l.length, 'رسالة'), (waiting.length, 'مختومة'), (opened.length, 'فُتحت')],
      ),
      for (final x in ready)
        AppCard(
          color: C.goldSoft,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Icon(Icons.mark_email_unread_rounded, color: C.gold),
              const SizedBox(width: S.sm),
              Expanded(child: Text('حان موعد رسالتك', style: TextStyle(color: C.text, fontWeight: FontWeight.w800, fontSize: 16))),
            ]),
            const SizedBox(height: 4),
            Text('كتبتها لنفسك يوم ${fullDateLabel('${x['written']}')}', style: TextStyle(color: C.muted, fontSize: 13)),
            const SizedBox(height: S.sm),
            AppButton('افتح الرسالة', icon: Icons.drafts_rounded, onPressed: () => _open(x)),
          ]),
        ),
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('رسالة جديدة', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: C.text)),
          const SizedBox(height: S.sm),
          TextField(
            controller: text,
            minLines: 4,
            maxLines: 8,
            maxLength: 1000,
            onChanged: (_) => sealed ? setState(() => sealed = false) : null,
            decoration: _field('إلى نفسي حين تقرأ هذه الرسالة…'),
          ),
          const SizedBox(height: S.sm),
          Text('متى تُفتح؟', style: TextStyle(color: C.muted, fontSize: 13)),
          const SizedBox(height: 4),
          ChipBar<int>(items: letterAfter, value: after, onChanged: (a) => setState(() => after = a)),
          const SizedBox(height: S.md),
          AppButton(sealed ? 'خُتمت رسالتك' : 'اختم الرسالة', icon: sealed ? Icons.check_rounded : Icons.lock_rounded, onPressed: _seal),
        ]),
      ),
      if (waiting.isNotEmpty) ...[
        const SectionTitle('مختومة'),
        for (final x in waiting)
          AppCard(
            child: Row(children: [
              CircleAvatar(radius: 20, backgroundColor: C.primarySoft, child: Icon(Icons.lock_rounded, color: C.primary, size: 20)),
              const SizedBox(width: S.md),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('تُفتح بعد ${arCount(letterDaysLeft(x, now), daysN)}', style: TextStyle(color: C.text, fontWeight: FontWeight.w800, fontSize: 15)),
                  Text('يوم ${fullDateLabel('${x['opens']}')}، كتبتها يوم ${fullDateLabel('${x['written']}')}', style: TextStyle(color: C.muted, fontSize: 12.5, height: 1.6)),
                ]),
              ),
              IconButton(tooltip: 'حذف', onPressed: () => _remove(x), icon: Icon(Icons.delete_outline_rounded, color: C.muted)),
            ]),
          ),
      ],
      if (opened.isNotEmpty) ...[
        const SectionTitle('رسائل فُتحت'),
        for (final x in opened)
          AppCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text('كتبتها يوم ${fullDateLabel('${x['written']}')}', style: TextStyle(color: C.muted, fontSize: 12.5, fontWeight: FontWeight.w700))),
                IconButton(tooltip: 'حذف', onPressed: () => _remove(x), icon: Icon(Icons.delete_outline_rounded, color: C.muted)),
              ]),
              Text('${x['text']}', style: TextStyle(color: C.text, fontSize: 15.5, height: 1.8)),
            ]),
          ),
      ],
      Text('تبقى رسائلك على جهازك فقط، ولا يراها أحد غيرك.', style: TextStyle(color: C.muted, fontSize: 12.5)),
    ]);
  }
}
