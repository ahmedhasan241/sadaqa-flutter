import 'dart:async';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../services/prayer.dart' show gregMonths, weekdays;
import '../services/sadaqat.dart';
import '../services/tracker.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../widgets/motion.dart';
import '../widgets/share_card.dart';
import '../widgets/ui.dart';

/// «سجلّ صدقاتي»: a private log of the good the user does in their own life (money, food, clothing, a
/// good word, a smile, help, removing harm…), with this month's count, a streak, a «صدقة كل يوم» ring
/// for today, the log grouped by day (filter by kind, delete with confirmation) and a rotating authentic
/// reminder. It stays on this phone only; the app never takes or sends money. Store `sadaqatLog`
/// (see services/sadaqat.dart).

const _sadaqaN = Noun('صدقة واحدة', 'صدقتان', 'صدقات', 'صدقة');
const _pageDays = 14;

const _kindIcons = {
  'money': Icons.savings_rounded,
  'food': Icons.restaurant_rounded,
  'clothes': Icons.checkroom_rounded,
  'word': Icons.chat_bubble_rounded,
  'smile': Icons.sentiment_satisfied_alt_rounded,
  'help': Icons.handshake_rounded,
  'harm': Icons.signpost_rounded,
  'other': Icons.favorite_rounded,
};

/// First letters of the weekdays, Sunday first.
const _dayLetters = ['ح', 'ن', 'ث', 'ر', 'خ', 'ج', 'س'];

DateTime _dayOf(String k) {
  final p = k.split('-');
  return DateTime(int.parse(p[0]), int.parse(p[1]), int.parse(p[2]));
}

/// «اليوم», «أمس» or «الأحد ٥ ديسمبر» (with the year when it isn't this year).
String _dayLabel(String k) {
  final now = DateTime.now();
  if (k == dateKey(now)) return 'اليوم';
  if (k == dateKey(DateTime(now.year, now.month, now.day - 1))) return 'أمس';
  final d = _dayOf(k);
  return '${weekdays[d.weekday % 7]} ${toAr(d.day)} ${gregMonths[d.month - 1]}${d.year != now.year ? ' ${toAr(d.year)}' : ''}';
}

/// 100 → «١٠٠», 12.5 → «١٢٫٥».
String _amount(num v) => toAr(v == v.roundToDouble() ? '${v.toInt()}' : '$v').replaceAll('.', '٫');

class SadaqatLogScreen extends StatefulWidget {
  const SadaqatLogScreen({super.key});
  @override
  State<SadaqatLogScreen> createState() => _SadaqatLogScreenState();
}

class _SadaqatLogScreenState extends State<SadaqatLogScreen> {
  List<Map<String, dynamic>>? list;
  String kind = sadaqaKinds.first.$1;
  bool yesterday = false;
  final note = TextEditingController(), amount = TextEditingController();
  String filter = 'all';
  String? confirm;
  Timer? _confirmTimer, _tipTimer;
  int tip = DateTime.now().day % sadaqaReminders.length;
  int burst = 0, days = _pageDays;

  @override
  void initState() {
    super.initState();
    Sadaqat.load().then((v) => mounted ? setState(() => list = v) : null);
    // The reminder turns to the next hadith every few seconds (a tap turns it at once).
    _tipTimer = Timer.periodic(const Duration(seconds: 12), (_) {
      if (mounted) setState(() => tip = (tip + 1) % sadaqaReminders.length);
    });
  }

  @override
  void dispose() {
    _confirmTimer?.cancel();
    _tipTimer?.cancel();
    note.dispose();
    amount.dispose();
    super.dispose();
  }

  void _store(List<Map<String, dynamic>> next) {
    final tidy = Sadaqat.tidy(next);
    setState(() => list = tidy);
    Sadaqat.save(tidy);
  }

  void _say(String m) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(m), duration: const Duration(milliseconds: 2200)));
  }

  void _add() {
    final l = list;
    if (l == null) return;
    final now = DateTime.now();
    final day = yesterday ? DateTime(now.year, now.month, now.day - 1) : now;
    final t = note.text.trim();
    final raw = fromAr(amount.text.trim()).replaceAll('٫', '.').replaceAll(RegExp('[,٬\\s]'), '');
    final n = kind == 'money' ? num.tryParse(raw) : null;
    final firstToday = !yesterday && Sadaqat.today(l) == 0;
    _store([
      {
        'id': '${now.millisecondsSinceEpoch}',
        'kind': kind,
        if (t.isNotEmpty) 'note': t,
        if (n != null && n > 0 && n.isFinite) 'amount': n,
        'date': dateKey(day),
        'at': now.millisecondsSinceEpoch,
      },
      ...l,
    ]);
    if (!yesterday) Tracker.markActive();
    HapticFeedback.mediumImpact();
    FocusScope.of(context).unfocus();
    setState(() {
      note.clear();
      amount.clear();
      yesterday = false;
      if (firstToday) burst++;
    });
    _say('تقبّل الله منك');
  }

  /// First tap asks («تأكيد الحذف» for 3 seconds), the second deletes.
  void _remove(String id) {
    _confirmTimer?.cancel();
    if (confirm != id) {
      setState(() => confirm = id);
      _confirmTimer = Timer(const Duration(seconds: 3), () {
        if (mounted && confirm == id) setState(() => confirm = null);
      });
      return;
    }
    _store([for (final e in list ?? <Map<String, dynamic>>[]) if (e['id'] != id) e]);
    setState(() => confirm = null);
    _say('حُذفت من السجلّ');
  }

  void _nextTip() {
    HapticFeedback.selectionClick();
    _tipTimer?.cancel();
    setState(() => tip = (tip + 1) % sadaqaReminders.length);
    _tipTimer = Timer.periodic(const Duration(seconds: 12), (_) {
      if (mounted) setState(() => tip = (tip + 1) % sadaqaReminders.length);
    });
  }

  InputDecoration _field(String hint, IconData icon) => InputDecoration(
        hintText: hint,
        counterText: '',
        prefixIcon: Icon(icon, size: 20, color: C.muted),
        filled: true,
        fillColor: C.paper,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: S.md, vertical: S.md),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(R.md), borderSide: BorderSide(color: C.border)),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(R.md), borderSide: BorderSide(color: C.border)),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(R.md), borderSide: BorderSide(color: C.primary, width: 1.5)),
      );

  @override
  Widget build(BuildContext context) {
    final l = list;
    if (l == null) return const LoadingPage(title: 'سجلّ صدقاتي');
    final todayN = Sadaqat.today(l);
    final month = Sadaqat.thisMonth(l);
    final streak = Sadaqat.streak(l);
    final counts = [
      for (final (id, label) in sadaqaKinds)
        if (l.where((e) => e['kind'] == id).length case final n when n > 0) (id, label, n),
    ];
    // With one kind left the chips hide, so the filter must not stay on a kind that hides everything.
    final kf = counts.length > 1 ? filter : 'all';
    final groups = <String, List<Map<String, dynamic>>>{};
    for (final e in l) {
      if (kf == 'all' || e['kind'] == kf) groups.putIfAbsent('${e['date']}', () => []).add(e);
    }
    final keys = groups.keys.toList()..sort((a, b) => b.compareTo(a));

    return AppPage(title: 'سجلّ صدقاتي', children: [
      HeroBanner(
        kicker: 'بينك وبين ربك',
        title: 'سجلّ صدقاتي',
        subtitle: 'دوّن ما تقدّمه من خير كل يوم، ولو كلمة طيبة أو ابتسامة، ليبقى حافزًا لك على الاستمرار',
        icon: Icons.volunteer_activism_rounded,
        child: Wrap(spacing: 6, runSpacing: 6, children: [
          _HeroPill(icon: Icons.calendar_month_rounded, text: 'هذا الشهر: ${arCount(month, _sadaqaN)}'),
          _HeroPill(icon: Icons.local_fire_department_rounded, text: streak == 0 ? 'ابدأ سلسلتك اليوم' : 'سلسلة: ${arCount(streak, daysN)}'),
        ]),
      ),
      _goal(l, todayN),
      _reminder(),
      _form(),
      if (l.isNotEmpty) ...[
        SectionTitle('سجلّي (${toAr(l.length)})'),
        if (counts.length > 1)
          ChipBar<String>(
            items: [('all', 'الكل (${toAr(l.length)})'), for (final (id, label, n) in counts) (id, '$label (${toAr(n)})')],
            value: kf,
            onChanged: (v) => setState(() => (filter = v, days = _pageDays)),
          ),
      ],
      if (l.isEmpty)
        AppCard(
          child: Column(children: [
            Icon(Icons.volunteer_activism_rounded, size: 40, color: C.muted),
            const SizedBox(height: S.sm),
            Text('لم تسجّل شيئًا بعد. ابدأ بأول معروف تفعله اليوم، ولو كلمة طيبة.', textAlign: TextAlign.center, style: mutedStyle.copyWith(fontSize: 12.5)),
          ]),
        ),
      for (final k in keys.take(days)) _dayCard(k, groups[k]!),
      if (keys.length > days)
        Center(
          child: TextButton.icon(
            onPressed: () => setState(() => days += _pageDays),
            icon: const Icon(Icons.expand_more_rounded),
            label: const Text('أيام أقدم', maxLines: 1),
          ),
        ),
      _secret(),
    ]);
  }

  /// «صدقة كل يوم»: the ring fills once today has one; the last seven days as dots.
  Widget _goal(List<Map<String, dynamic>> l, int todayN) {
    final done = todayN > 0;
    final had = {for (final e in l) '${e['date']}'};
    final now = DateTime.now();
    return AppCard(
      child: Row(children: [
        SizedBox(
          width: 78,
          height: 78,
          child: Stack(alignment: Alignment.center, clipBehavior: Clip.none, children: [
            SizedBox.expand(
              child: TweenAnimationBuilder<double>(
                tween: Tween(end: done ? 1.0 : 0.0),
                duration: const Duration(milliseconds: 700),
                curve: Curves.easeOutCubic,
                builder: (_, v, _) => CircularProgressIndicator(value: v, strokeWidth: 7, strokeCap: StrokeCap.round, color: C.primary, backgroundColor: C.border),
              ),
            ),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 300),
              child: done
                  ? Pop(key: const ValueKey('done'), child: Icon(Icons.check_rounded, size: 34, color: C.primary))
                  : Icon(Icons.favorite_border_rounded, key: const ValueKey('todo'), size: 30, color: C.muted),
            ),
            Celebration(trigger: burst, count: 14, spread: 110),
          ]),
        ),
        const SizedBox(width: S.md),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: Text('صدقة كل يوم', maxLines: 1, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: C.text)),
            ),
            Text(
              done ? 'سجّلت اليوم ${arCount(todayN, _sadaqaN)}، تقبّل الله منك' : 'لم تسجّل صدقة اليوم بعد، ولو بكلمة طيبة',
              style: mutedStyle.copyWith(fontSize: 12.5),
            ),
            const SizedBox(height: 6),
            Row(children: [
              for (var i = 6; i >= 0; i--) ...[
                if (i < 6) const SizedBox(width: 6),
                Builder(builder: (_) {
                  final d = DateTime(now.year, now.month, now.day - i);
                  final on = had.contains(dateKey(d));
                  return Column(mainAxisSize: MainAxisSize.min, children: [
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 300),
                      width: 20,
                      height: 20,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: on ? C.primaryFill : Colors.transparent,
                        border: Border.all(color: on ? C.primary : (i == 0 ? C.gold : C.border), width: i == 0 && !on ? 2 : 1.5),
                      ),
                      child: on ? const Icon(Icons.check_rounded, size: 13, color: Colors.white) : null,
                    ),
                    const SizedBox(height: 2),
                    Text(_dayLetters[d.weekday % 7], style: TextStyle(fontSize: 10.5, height: 1.2, color: i == 0 ? C.gold : C.muted, fontWeight: FontWeight.w700)),
                  ]);
                }),
              ],
            ]),
          ]),
        ),
      ]),
    );
  }

  /// A rotating authentic reminder (tap for the next one).
  Widget _reminder() {
    final (text, source) = sadaqaReminders[tip];
    return AppCard(
      color: C.goldSoft,
      onTap: _nextTip,
      padding: const EdgeInsets.fromLTRB(S.lg, S.sm, S.lg, S.md),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(Icons.format_quote_rounded, size: 20, color: C.gold),
          const SizedBox(width: 6),
          Expanded(child: Text('من هدي النبي ﷺ', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: C.text))),
          ShareCardButton(ShareContent(label: 'من هدي النبي ﷺ', text: '«$text»', source: source)),
        ]),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 380),
          transitionBuilder: (c, a) => FadeTransition(opacity: a, child: SlideTransition(position: Tween(begin: const Offset(0, 0.15), end: Offset.zero).animate(a), child: c)),
          child: Column(
            key: ValueKey(tip),
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('«$text»', style: serifStyle.copyWith(fontSize: 21, height: 1.7)),
              Text(source, maxLines: 1, style: mutedStyle.copyWith(fontSize: 12.5)),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          for (var i = 0; i < sadaqaReminders.length; i++)
            AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              margin: const EdgeInsets.symmetric(horizontal: 2.5),
              width: i == tip ? 16 : 6,
              height: 6,
              decoration: BoxDecoration(color: i == tip ? C.gold : C.gold.withValues(alpha: 0.3), borderRadius: BorderRadius.circular(99)),
            ),
        ]),
      ]),
    );
  }

  Widget _form() {
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('صدقة جديدة', maxLines: 1, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: C.primary)),
        const SizedBox(height: S.sm),
        ChipBar<String>(items: [for (final (id, label) in sadaqaKinds) (id, label)], value: kind, onChanged: (v) => setState(() => kind = v)),
        const SizedBox(height: S.sm),
        TextField(
          controller: note,
          maxLength: 200,
          style: TextStyle(fontSize: 15, color: C.text),
          decoration: _field('ملاحظة لنفسك (اختياري)', Icons.edit_note_rounded),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: kind == 'money'
              ? Padding(
                  padding: const EdgeInsets.only(top: S.sm),
                  child: TextField(
                    controller: amount,
                    maxLength: 12,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    style: TextStyle(fontSize: 15, color: C.text),
                    decoration: _field('المبلغ (اختياري، لا يراه غيرك)', Icons.lock_outline_rounded),
                  ),
                )
              : const SizedBox(width: double.infinity),
        ),
        const SizedBox(height: S.sm),
        Row(children: [
          Icon(Icons.event_rounded, size: 20, color: C.muted),
          const SizedBox(width: 6),
          Expanded(child: ChipBar<bool>(items: const [(false, 'اليوم'), (true, 'أمس')], value: yesterday, onChanged: (v) => setState(() => yesterday = v))),
        ]),
        const SizedBox(height: S.md),
        AppButton('سجّل الصدقة', icon: Icons.add_rounded, onPressed: _add),
      ]),
    );
  }

  Widget _dayCard(String k, List<Map<String, dynamic>> items) {
    return AppCard(
      key: ValueKey('day$k'),
      padding: const EdgeInsets.fromLTRB(S.lg, S.md, S.md, S.sm),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: Text(_dayLabel(k), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: C.text))),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: S.sm, vertical: 1),
            decoration: BoxDecoration(color: C.primarySoft, borderRadius: BorderRadius.circular(99)),
            child: Text(arCount(items.length, _sadaqaN), maxLines: 1, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12, color: C.primary)),
          ),
        ]),
        for (final e in items) _entry(e),
      ]),
    );
  }

  Widget _entry(Map<String, dynamic> e) {
    final id = '${e['id']}';
    final t = '${e['note'] ?? ''}';
    final a = e['amount'];
    return Padding(
      key: ValueKey('e$id'),
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(children: [
        IconCircle(_kindIcons[e['kind']] ?? Icons.favorite_rounded, size: 38),
        const SizedBox(width: S.md),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(sadaqaLabel(e['kind']), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5, color: C.text)),
            if (t.isNotEmpty) Text(t, style: mutedStyle.copyWith(fontSize: 13)),
            if (a is num && a > 0)
              Row(children: [
                Icon(Icons.lock_outline_rounded, size: 13, color: C.muted),
                const SizedBox(width: 3),
                Flexible(child: Text('المبلغ: ${_amount(a)}', maxLines: 1, overflow: TextOverflow.ellipsis, style: mutedStyle.copyWith(fontSize: 12.5))),
              ]),
          ]),
        ),
        _Delete(confirming: confirm == id, onTap: () => _remove(id)),
      ]),
    );
  }

  /// Hiding a sadaqa is better, so the log never leaves this phone.
  Widget _secret() {
    return AppCard(
      color: C.primarySoft,
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(Icons.lock_rounded, size: 22, color: C.primary),
        const SizedBox(width: S.md),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('صدقة السرّ أفضل', maxLines: 1, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: C.primary)),
            const SizedBox(height: 2),
            Text(
              'من السبعة الذين يظلّهم الله في ظلّه: «ورجل تصدّق بصدقة فأخفاها حتى لا تعلم شماله ما تنفق يمينه» متفق عليه.',
              style: TextStyle(fontSize: 13.5, height: 1.75, color: C.text),
            ),
            const SizedBox(height: 4),
            Text(
              'لذلك يبقى هذا السجلّ على هذا الجهاز وحده، لا يُرفع ولا يُشارَك؛ هو لك تذكيرًا ومحاسبة. والتطبيق لا يجمع أموالًا ولا يرسلها، فصدقتك تؤدّيها أنت بنفسك.',
              style: mutedStyle.copyWith(fontSize: 12.5),
            ),
          ]),
        ),
      ]),
    );
  }
}

class _HeroPill extends StatelessWidget {
  final IconData icon;
  final String text;
  const _HeroPill({required this.icon, required this.text});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
        decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(99)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 15, color: C.goldLight),
          const SizedBox(width: 5),
          Text(text, maxLines: 1, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 12.5)),
        ]),
      );
}

class _Delete extends StatelessWidget {
  final bool confirming;
  final VoidCallback onTap;
  const _Delete({required this.confirming, required this.onTap});
  @override
  Widget build(BuildContext context) {
    final color = confirming ? C.rose : C.muted;
    return Semantics(
      button: true,
      label: confirming ? 'تأكيد الحذف' : 'حذف',
      excludeSemantics: true,
      child: PressScale(
        scale: 0.94,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: EdgeInsets.symmetric(horizontal: confirming ? S.sm : 6, vertical: 6),
          decoration: BoxDecoration(color: confirming ? C.roseSoft : Colors.transparent, borderRadius: BorderRadius.circular(99)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.delete_outline_rounded, size: 19, color: color),
            if (confirming) ...[
              const SizedBox(width: 4),
              Text('تأكيد الحذف', maxLines: 1, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5, color: color)),
            ],
          ]),
        ),
      ),
    );
  }
}
