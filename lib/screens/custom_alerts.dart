import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../services/adhan.dart';
import '../services/custom_alerts.dart';
import '../services/muezzins.dart';
import '../services/notify.dart';
import '../services/prayer.dart';
import '../services/sounds.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../widgets/ui.dart';
import 'alert_sounds.dart';

/// «تنبيهاتي»: alerts the person makes — at a clock time or around any prayer, on chosen weekdays or
/// Hijri days, in one Hijri month or all year, each with its own sound, volume and «حتى أوقفه».
class CustomAlertsScreen extends StatefulWidget {
  const CustomAlertsScreen({super.key});
  @override
  State<CustomAlertsScreen> createState() => _CustomAlertsScreenState();
}

class _CustomAlertsScreenState extends State<CustomAlertsScreen> {
  List<CustomAlert>? list;
  AlertSounds? snd;
  List<Muezzin> muezzins = const [];
  List<PrayerDay> days = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final l = await CustomAlerts.load();
    final s = await AlertSounds.load();
    final m = await Muezzins.all();
    final d = await Prayer.days(30);
    if (mounted) setState(() => (list = l, snd = s, muezzins = m, days = d));
  }

  Future<void> _save() async {
    await CustomAlerts.save(list!);
    Notify.sync();
  }

  Future<void> _edit(CustomAlert a, {bool isNew = false}) async {
    final r = await Navigator.of(context).push<Object>(MaterialPageRoute(builder: (_) => CustomAlertEditor(alert: a.copy(), isNew: isNew)));
    if (r == null) return;
    setState(() {
      if (r == 'delete') {
        list!.removeWhere((x) => x.id == a.id);
      } else if (r is CustomAlert) {
        final i = list!.indexWhere((x) => x.id == r.id);
        i < 0 ? list!.add(r) : list![i] = r;
      }
    });
    await _save();
    snd = await AlertSounds.load();
    if (mounted) setState(() {});
  }

  DateTime? _next(CustomAlert a) {
    final o = CustomAlerts.occurrences([a..on = true], days, DateTime.now());
    return o.isEmpty ? null : o.first.at;
  }

  @override
  Widget build(BuildContext context) {
    final l = list, s = snd;
    if (l == null || s == null) return const LoadingPage(title: 'تنبيهاتي');
    final taken = {for (final a in l) a.title};
    final ideas = [for (final t in customTemplates()) if (!taken.contains(t.title)) t];
    return AppPage(
      title: 'تنبيهاتي',
      actions: [IconButton(tooltip: 'تنبيه جديد', icon: const Icon(Icons.add_rounded), onPressed: () => _edit(CustomAlert(id: '${DateTime.now().microsecondsSinceEpoch}', title: '', sound: 'raw:chime'), isNew: true))],
      children: [
        const HeroBanner(
          kicker: 'تصنعها بنفسك',
          title: 'تنبيهات على مقاسك',
          subtitle: 'في وقت تختاره، أو قبل أي صلاة وبعدها، أو في الثلث الأخير من الليل — كل يوم أو أيامًا من الأسبوع أو من الشهر الهجري — وبالصوت والعلوّ الذي تريد',
          icon: Icons.add_alert_rounded,
          colors: G.night,
        ),
        if (l.isEmpty)
          AppCard(child: Text('لا تنبيهات بعد — ابدأ من فكرة جاهزة بالأسفل أو اصنع تنبيهًا جديدًا', textAlign: TextAlign.center, style: mutedStyle)),
        for (final a in l) _card(a, s),
        AppButton('تنبيه جديد', icon: Icons.add_rounded, onPressed: () => _edit(CustomAlert(id: '${DateTime.now().microsecondsSinceEpoch}', title: '', sound: 'raw:chime'), isNew: true)),
        if (ideas.isNotEmpty) const SectionTitle('أفكار جاهزة'),
        for (final t in ideas)
          AppCard(
            padding: const EdgeInsets.all(S.md),
            onTap: () => _edit(t, isNew: true),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                  Text('${t.whenText}، ${t.daysText}', maxLines: 1, overflow: TextOverflow.ellipsis, style: mutedStyle.copyWith(fontSize: 12)),
                ]),
              ),
              Icon(Icons.add_circle_rounded, color: C.primary),
            ]),
          ),
      ],
    );
  }

  Widget _card(CustomAlert a, AlertSounds s) {
    final next = a.on ? _next(a.copy()) : null;
    return AppCard(
      padding: const EdgeInsets.all(S.md),
      onTap: () => _edit(a),
      child: Row(children: [
        IconCircle(a.loop ? Icons.alarm_rounded : Icons.notifications_rounded, size: 40, color: a.on ? C.primary : C.muted, bg: a.on ? C.primarySoft : C.bg),
        const SizedBox(width: S.md),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(a.title.isEmpty ? 'تنبيه' : a.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5, color: a.on ? C.text : C.muted)),
            Text('${a.whenText}، ${a.daysText}', maxLines: 1, overflow: TextOverflow.ellipsis, style: mutedStyle.copyWith(fontSize: 12)),
            Text(
              a.on ? (next == null ? 'لا موعد في الشهر القادم' : 'القادم: ${_when(next)}، ${soundName(a.sound, s, muezzins)}') : 'متوقف',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11.5, color: a.on ? C.gold : C.muted),
            ),
          ]),
        ),
        Switch(
          value: a.on,
          onChanged: (x) async {
            HapticFeedback.selectionClick();
            setState(() => a.on = x);
            await _save();
          },
        ),
      ]),
    );
  }
}

String _when(DateTime t) {
  final now = DateTime.now();
  final h = t.hour % 12 == 0 ? 12 : t.hour % 12;
  final clock = '${toAr(h)}:${toAr(two(t.minute))} ${t.hour < 12 ? 'ص' : 'م'}';
  if (DateUtils.isSameDay(t, now)) return 'اليوم $clock';
  if (DateUtils.isSameDay(t, now.add(const Duration(days: 1)))) return 'غدًا $clock';
  return '${weekdayNames[t.weekday % 7]} ${toAr(t.day)}/${toAr(t.month)} $clock';
}

class CustomAlertEditor extends StatefulWidget {
  final CustomAlert alert;
  final bool isNew;
  const CustomAlertEditor({super.key, required this.alert, this.isNew = false});
  @override
  State<CustomAlertEditor> createState() => _CustomAlertEditorState();
}

class _CustomAlertEditorState extends State<CustomAlertEditor> {
  late final CustomAlert a = widget.alert;
  late final title = TextEditingController(text: a.title);
  late final note = TextEditingController(text: a.note);
  AlertSounds? snd;
  List<Muezzin> muezzins = const [];
  List<PrayerDay> days = const [];
  String? msg;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    title.dispose();
    note.dispose();
    Adhan.stopPreview();
    super.dispose();
  }

  Future<void> _load() async {
    final s = await AlertSounds.load();
    final m = await Muezzins.all();
    final d = await Prayer.days(30);
    if (mounted) setState(() => (snd = s, muezzins = m, days = d));
  }

  void _set(VoidCallback f) {
    HapticFeedback.selectionClick();
    setState(f);
  }

  CustomAlert _result() => a
    ..title = title.text.trim()
    ..note = note.text.trim();

  Future<void> _pickTime() async {
    final p = a.time.split(':');
    final t = await showTimePicker(context: context, initialTime: TimeOfDay(hour: int.tryParse(p[0]) ?? 21, minute: int.tryParse(p.length > 1 ? p[1] : '0') ?? 0));
    if (t != null) _set(() => a.time = '${two(t.hour)}:${two(t.minute)}');
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final d = await showDatePicker(context: context, firstDate: now, lastDate: now.add(const Duration(days: 365)), initialDate: DateTime.tryParse(a.date) ?? now);
    if (d != null) _set(() => a.date = dateKey(d));
  }

  @override
  Widget build(BuildContext context) {
    final s = snd;
    if (s == null) return const LoadingPage();
    const gap = SizedBox(height: S.md);
    final sign = a.offset < 0 ? -1 : (a.offset > 0 ? 1 : 0);
    final mins = a.offset.abs();
    final next = days.isEmpty ? null : CustomAlerts.occurrences([_result().copy()..on = true], days, DateTime.now()).firstOrNull?.at;
    InputDecoration deco(String label, String hint) => InputDecoration(
          labelText: label,
          hintText: hint,
          filled: true,
          fillColor: C.bg,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(R.md), borderSide: BorderSide.none),
        );
    return AppPage(
      title: widget.isNew ? 'تنبيه جديد' : 'تعديل التنبيه',
      actions: [
        if (!widget.isNew)
          IconButton(
            tooltip: 'احذف',
            icon: const Icon(Icons.delete_outline_rounded),
            onPressed: () async {
              final ok = await showDialog<bool>(
                context: context,
                builder: (c) => AlertDialog(
                  title: const Text('حذف التنبيه؟'),
                  actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')), FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('احذف'))],
                ),
              );
              if (ok == true && context.mounted) Navigator.pop(context, 'delete');
            },
          ),
      ],
      children: [
        AppCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            TextField(controller: title, maxLength: 60, decoration: deco('العنوان', 'مثل: الوتر قبل النوم')),
            const SizedBox(height: S.sm),
            TextField(controller: note, maxLines: 3, minLines: 1, maxLength: 300, decoration: deco('النص (اختياري)', 'ما تريد أن تقرأه حين يرن')),
          ]),
        ),
        const SectionTitle('متى'),
        AppCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            ChipBar<String>(
              items: [for (final e in anchorNames.entries) (e.key, e.value)],
              value: a.anchor,
              onChanged: (x) => _set(() => a.anchor = x),
              fill: C.bg,
            ),
            gap,
            if (a.anchor == 'time')
              OutlinedButton.icon(onPressed: _pickTime, icon: const Icon(Icons.schedule_rounded), label: Text('الساعة ${clock12(a.time)}'))
            else ...[
              ChipBar<int>(items: const [(-1, 'قبل'), (0, 'مع الموعد'), (1, 'بعد')], value: sign, onChanged: (x) => _set(() => a.offset = x * (mins == 0 ? 10 : mins)), fill: C.bg),
              if (sign != 0) ...[
                const SizedBox(height: S.sm),
                ChipBar<int>(
                  items: [for (final m in const [2, 5, 10, 15, 20, 30, 45, 60, 90, 120, 180]) (m, m < 60 ? '${toAr(m)} د' : (m % 60 == 0 ? '${toAr(m ~/ 60)} س' : '${toAr(m / 60)} س'))],
                  value: mins,
                  onChanged: (x) => _set(() => a.offset = sign * x),
                  fill: C.bg,
                ),
              ],
            ],
            gap,
            Text(a.whenText, style: TextStyle(color: C.primary, fontWeight: FontWeight.w700)),
          ]),
        ),
        const SectionTitle('الأيام'),
        AppCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            ChipBar<String>(items: const [('daily', 'كل يوم'), ('weekdays', 'أيام من الأسبوع'), ('hijri', 'أيام من الشهر الهجري'), ('once', 'مرة واحدة')], value: a.repeat, onChanged: (x) => _set(() => a.repeat = x), fill: C.bg),
            gap,
            if (a.repeat == 'weekdays')
              Wrap(spacing: 6, runSpacing: 6, children: [
                for (final d in const [6, 0, 1, 2, 3, 4, 5])
                  FilterChip(
                    label: Text(weekdayNames[d]),
                    selected: a.days.contains(d),
                    onSelected: (x) => _set(() => x ? a.days.add(d) : a.days.remove(d)),
                  ),
              ]),
            if (a.repeat == 'hijri')
              Wrap(spacing: 4, runSpacing: 4, children: [
                for (var d = 1; d <= 30; d++)
                  SizedBox(
                    width: 44,
                    child: ChoiceChip(
                      padding: EdgeInsets.zero,
                      labelPadding: EdgeInsets.zero,
                      label: Center(child: Text(toAr(d))),
                      selected: a.hijriDays.contains(d),
                      onSelected: (x) => _set(() => x ? a.hijriDays.add(d) : a.hijriDays.remove(d)),
                    ),
                  ),
              ]),
            if (a.repeat == 'once') OutlinedButton.icon(onPressed: _pickDate, icon: const Icon(Icons.event_rounded), label: Text(a.date.isEmpty ? 'اختر التاريخ' : toAr(a.date))),
            if (a.repeat != 'once') ...[
              gap,
              Row(children: [
                const Expanded(child: Text('في شهر هجري واحد فقط', style: TextStyle(fontWeight: FontWeight.w700))),
                DropdownButton<int>(
                  value: a.hijriMonth,
                  underline: const SizedBox(),
                  items: [const DropdownMenuItem(value: 0, child: Text('كل الشهور')), for (var m = 1; m <= 12; m++) DropdownMenuItem(value: m, child: Text(hijriMonths[m - 1]))],
                  onChanged: (x) => _set(() => a.hijriMonth = x ?? 0),
                ),
              ]),
            ],
            const SizedBox(height: S.xs),
            Text(a.daysText, style: TextStyle(color: C.primary, fontWeight: FontWeight.w700)),
            if (next != null) Text('أقرب موعد: ${_when(next)}', style: mutedStyle.copyWith(fontSize: 12.5)),
            if (next == null && days.isNotEmpty) Text('لا موعد له في الشهر القادم', style: TextStyle(color: C.danger, fontSize: 12.5)),
          ]),
        ),
        const SectionTitle('الصوت'),
        AppCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            SoundTile(label: 'صوت التنبيه', sound: a.sound, volume: a.volume, a: s, muezzins: muezzins, onChanged: (x) => _set(() => a.sound = x)),
            gap,
            VolumeControl(value: a.volume, onChanged: (x) => _set(() => a.volume = x)),
            SwitchRow(label: 'يرن حتى أوقفه', sub: 'كمنبه: يتكرر حتى تضغط «إيقاف» (عشر دقائق على الأكثر)', value: a.loop, onChanged: (x) => _set(() => a.loop = x)),
            gap,
            SwitchRow(label: 'اهتزاز', value: a.vibrate, onChanged: (x) => _set(() => a.vibrate = x)),
          ]),
        ),
        const SectionTitle('يفتح عند الضغط'),
        ChipBar<String>(
          items: const [('', 'الرئيسية'), ('/quran', 'القرآن'), ('/azkar', 'الأذكار'), ('/tasbih', 'السبحة'), ('/duas', 'الأدعية'), ('/prayer-times', 'المواقيت')],
          value: a.route,
          onChanged: (x) => _set(() => a.route = x),
          fill: C.card,
        ),
        if (msg != null) Text(msg!, textAlign: TextAlign.center, style: mutedStyle),
        AppButton('جرّبه الآن', outline: true, icon: Icons.play_circle_rounded, onPressed: () async {
          final at = DateTime.now().add(const Duration(seconds: 3));
          final ok = await Notify.testSound('custom', event: CustomAlerts.event(_result(), at, s), at: at);
          setState(() => msg = ok ? 'يرن بعد ثوانٍ' : 'لم يتم السماح بالتنبيهات أو المنبهات الدقيقة');
        }),
        AppButton('احفظ', icon: Icons.check_rounded, onPressed: () {
          final r = _result();
          if (r.title.isEmpty) r.title = '🔔 تنبيه';
          if (r.repeat == 'once' && r.date.isEmpty) r.date = dateKey(DateTime.now());
          r.on = true;
          Navigator.pop(context, r);
        }),
      ],
    );
  }
}
