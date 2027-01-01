import 'dart:async';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../routes.dart';
import '../services/adhan.dart';
import '../services/muezzins.dart';
import '../services/notify.dart';
import '../services/prayer.dart';
import '../services/settings.dart';
import '../services/sounds.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../widgets/ui.dart';
import 'recitation_sound.dart';

// ---- Pieces shared by the adhan, alert sounds and custom alert screens ----

/// ▶ / ⏹ for one sound, at the volume being chosen. Only one sound plays at a time.
class PreviewButton extends StatelessWidget {
  final String sound;
  final int volume;
  final bool small;
  const PreviewButton({super.key, required this.sound, this.volume = -1, this.small = false});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String?>(
      valueListenable: Adhan.previewing,
      builder: (_, now, _) => ValueListenableBuilder<String?>(
        valueListenable: Adhan.previewState,
        builder: (_, state, _) {
          final mine = now == sound && state != null;
          final loading = mine && state == 'loading';
          return IconButton.filledTonal(
            iconSize: small ? 20 : 24,
            tooltip: mine ? 'إيقاف' : 'استمع',
            onPressed: sound == 'none'
                ? null
                : () {
                    HapticFeedback.selectionClick();
                    mine ? Adhan.stopPreview() : Adhan.preview(sound, volume);
                  },
            icon: loading
                ? SizedBox(width: small ? 16 : 20, height: small ? 16 : 20, child: const CircularProgressIndicator(strokeWidth: 2))
                : Icon(mine ? Icons.stop_rounded : Icons.play_arrow_rounded),
          );
        },
      ),
    );
  }
}

/// The volume of one kind: the phone's alarm volume, or its own level (set while it rings, put back after).
class VolumeControl extends StatelessWidget {
  final int value;
  final ValueChanged<int> onChanged;
  final String label;
  const VolumeControl({super.key, required this.value, required this.onChanged, this.label = 'مستوى الصوت'});

  @override
  Widget build(BuildContext context) {
    final own = value >= 0;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Icon(value == 0 ? Icons.volume_off_rounded : Icons.volume_up_rounded, color: C.primary, size: 22),
        const SizedBox(width: S.sm),
        Expanded(child: Text(label, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15))),
        Text(volumeLabel(value), style: TextStyle(color: own ? C.primary : C.muted, fontWeight: FontWeight.w700, fontSize: 13)),
      ]),
      Slider(
        value: own ? value.toDouble() : 70,
        min: 0,
        max: 100,
        divisions: 20,
        label: own ? '${toAr(value)}٪' : null,
        // Following the phone: drawn faded, so it doesn't look like a level of its own.
        activeColor: own ? null : C.muted.withValues(alpha: 0.45),
        thumbColor: own ? null : C.muted,
        onChanged: (x) => onChanged(x.round()),
      ),
      Row(children: [
        Expanded(child: Text(own ? 'مستقل عن صوت الهاتف، ويعود صوت المنبه كما كان بعده' : 'يتبع صوت المنبه في الهاتف (حرّك الشريط لتحدد له صوتًا خاصًا)', style: mutedStyle.copyWith(fontSize: 12))),
        if (own)
          TextButton(onPressed: () => onChanged(-1), child: const Text('مثل الهاتف')),
      ]),
    ]);
  }
}

/// A sound's row: its name, ▶, and a tap to choose another.
class SoundTile extends StatelessWidget {
  final String label;
  final String sound;
  final int volume;
  final AlertSounds a;
  final List<Muezzin> muezzins;
  final ValueChanged<String> onChanged;
  final bool adhanFirst;
  const SoundTile({super.key, required this.label, required this.sound, required this.volume, required this.a, required this.onChanged, this.muezzins = const [], this.adhanFirst = false});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(R.md),
      onTap: () async {
        final x = await pickSound(context, current: sound, a: a, muezzins: muezzins, volume: volume, adhanFirst: adhanFirst);
        if (x != null) onChanged(x);
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: S.xs),
        child: Row(children: [
          IconCircle(Icons.music_note_rounded, size: 40, bg: C.goldSoft, color: C.gold),
          const SizedBox(width: S.md),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label, style: mutedStyle.copyWith(fontSize: 12)),
              Text(soundName(sound, a, muezzins), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
            ]),
          ),
          PreviewButton(sound: AlertSounds.resolve(sound), volume: volume, small: true),
          Icon(Icons.chevron_right_rounded, color: C.muted),
        ]),
      ),
    );
  }
}

/// Choose a sound: the app's own, a downloaded muezzin, the phone's tones, or any audio file.
Future<String?> pickSound(BuildContext context, {required String current, required AlertSounds a, List<Muezzin> muezzins = const [], int volume = -1, bool adhanFirst = false}) async {
  await Muezzins.init();
  final list = muezzins.isEmpty ? await Muezzins.all() : muezzins;
  final have = [for (final m in list) if (!m.bundled && Muezzins.has(m.id)) m];
  if (!context.mounted) return null;
  final options = <(String, String, IconData)>[
    if (adhanFirst) ('raw:adhan', 'الأذان المرفق بالتطبيق', Icons.mosque_rounded),
    ('raw:chime', 'نغمة هادئة', Icons.notifications_rounded),
    ('tone:alarm', 'نغمة منبه الهاتف', Icons.alarm_rounded),
    ('tone:ringtone', 'نغمة رنين الهاتف', Icons.ring_volume_rounded),
    ('tone:notification', 'نغمة إشعارات الهاتف', Icons.notifications_active_rounded),
    ('raw:salawat_sheikh', 'الصلاة على النبي ﷺ (بصوت)', Icons.record_voice_over_rounded),
    if (!adhanFirst) ('raw:adhan', 'الأذان المرفق بالتطبيق', Icons.mosque_rounded),
    for (final m in have) ('muezzin:${m.id}', 'أذان: ${m.nameAr}', Icons.mosque_rounded),
    for (final e in a.names.entries) (e.key, e.value, e.key.startsWith('file:') ? Icons.audio_file_rounded : Icons.library_music_rounded),
    ('none', 'بلا صوت (اهتزاز فقط)', Icons.vibration_rounded),
  ];
  final picked = await showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: C.card,
    builder: (ctx) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.75,
      maxChildSize: 0.92,
      builder: (_, scroll) => ListView(controller: scroll, padding: const EdgeInsets.fromLTRB(S.lg, 0, S.lg, S.xl), children: [
        const Text('اختر الصوت', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
        const SizedBox(height: S.sm),
        for (final (ref, name, icon) in options)
          Material(
            color: ref == current ? C.primarySoft : Colors.transparent,
            borderRadius: BorderRadius.circular(R.md),
            child: ListTile(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(R.md)),
              leading: Icon(icon, color: ref == current ? C.primary : C.muted),
              title: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: ref == current ? FontWeight.w800 : FontWeight.w600)),
              trailing: PreviewButton(sound: AlertSounds.resolve(ref), volume: volume, small: true),
              onTap: () => Navigator.pop(ctx, ref),
            ),
          ),
        const Divider(height: S.xl),
        ListTile(
          leading: Icon(Icons.menu_book_rounded, color: C.primary),
          title: const Text('تلاوة من القرآن…', style: TextStyle(fontWeight: FontWeight.w700)),
          subtitle: Text('قارئ تحبه وسورة، تُحمَّل مرة وتعمل بلا إنترنت', style: mutedStyle.copyWith(fontSize: 12)),
          onTap: () async {
            await Adhan.stopPreview();
            if (!ctx.mounted) return;
            final r = await pickRecitation(ctx);
            if (r != null && ctx.mounted) {
              a.names[r['ref']!] = r['name']!;
              await a.save();
              if (ctx.mounted) Navigator.pop(ctx, r['ref']);
            }
          },
        ),
        ListTile(
          leading: Icon(Icons.library_music_rounded, color: C.primary),
          title: const Text('اختر من نغمات الهاتف…', style: TextStyle(fontWeight: FontWeight.w700)),
          onTap: () async {
            final r = await Adhan.pickTone('alarm', current: current.startsWith('uri:') ? current.substring(4) : null);
            if (r != null && ctx.mounted) {
              a.names['${r['ref']}'] = '${r['name']}';
              await a.save();
              if (ctx.mounted) Navigator.pop(ctx, '${r['ref']}');
            }
          },
        ),
        ListTile(
          leading: Icon(Icons.audio_file_rounded, color: C.primary),
          title: const Text('اختر ملف صوت من الهاتف…', style: TextStyle(fontWeight: FontWeight.w700)),
          subtitle: Text('أي تسجيل: أذان تحبه، دعاء، صوت قارئ', style: mutedStyle.copyWith(fontSize: 12)),
          onTap: () async {
            final r = await Adhan.pickFile();
            if (r != null && ctx.mounted) {
              a.names['${r['ref']}'] = '${r['name']}';
              await a.save();
              if (ctx.mounted) Navigator.pop(ctx, '${r['ref']}');
            }
          },
        ),
      ]),
    ),
  );
  await Adhan.stopPreview();
  return picked;
}

// ---- «أصوات التنبيهات» ----

class AlertSoundsScreen extends StatefulWidget {
  const AlertSoundsScreen({super.key});
  @override
  State<AlertSoundsScreen> createState() => _AlertSoundsScreenState();
}

class _AlertSoundsScreenState extends State<AlertSoundsScreen> {
  AlertSounds? a;
  NotifySettings? n;
  List<Muezzin> muezzins = const [];
  Timer? _debounce;
  String? msg;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    Adhan.stopPreview();
    super.dispose();
  }

  Future<void> _load() async {
    final x = await AlertSounds.load();
    final y = await NotifySettings.load();
    final m = await Muezzins.all();
    if (mounted) setState(() => (a = x, n = y, muezzins = m));
  }

  void _set(void Function(AlertSounds) f) {
    HapticFeedback.selectionClick();
    setState(() => f(a!));
    a!.save();
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 700), () => Notify.sync());
  }

  void _setN(void Function(NotifySettings) f) {
    HapticFeedback.selectionClick();
    setState(() => f(n!));
    n!.save();
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 700), () => Notify.sync());
  }

  Future<void> _test(String kind, String what) async {
    final ok = await Notify.testSound(kind);
    if (mounted) setState(() => msg = ok ? 'يرن $what بعد ثوانٍ — أوقفه من الإشعار أو باقلب الهاتف' : 'لم يتم السماح بالتنبيهات أو بالمنبهات الدقيقة — افتح «فحص التنبيهات»');
  }

  Widget _testButton(String kind, String what) => Padding(
        padding: const EdgeInsets.only(top: S.sm),
        child: AppButton('جرّب $what الآن', outline: true, icon: Icons.play_circle_rounded, onPressed: () => _test(kind, what)),
      );

  @override
  Widget build(BuildContext context) {
    final v = a, s = n;
    if (v == null || s == null) return const LoadingPage(title: 'أصوات التنبيهات');
    const gap = SizedBox(height: S.md);
    return AppPage(title: 'أصوات التنبيهات', children: [
      HeroBanner(
        kicker: 'تحكم كامل',
        title: 'لكل تنبيه صوته وعلوّه',
        subtitle: 'الأذان، والمنبه، وما قبل الصلاة، والإقامة — يرن كله على صوت المنبه، ولا يقطعه لمس الهاتف أو فتح الإشعارات',
        icon: Icons.tune_rounded,
      ),
      if (msg != null) AppCard(color: C.primarySoft, child: Text(msg!, style: const TextStyle(height: 1.6))),
      _linkCard(Icons.mosque_rounded, 'الأذان والمؤذن', 'المؤذن، وكل صلاة، والتكرار حتى توقفه', '/adhan'),
      // The alarm before the prayer.
      const SectionTitle('منبه ما قبل الصلاة'),
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SoundTile(label: 'نغمة المنبه', sound: v.alarmTone, volume: v.alarmVolume, a: v, muezzins: muezzins, onChanged: (x) => _set((a) => a.alarmTone = x)),
          gap,
          VolumeControl(value: v.alarmVolume, onChanged: (x) => _set((a) => a.alarmVolume = x)),
          Text('يعلو تدريجيًا', style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: S.xs),
          ChipBar<int>(items: const [(0, 'لا، فورًا'), (15, 'خلال ١٥ ث'), (30, 'خلال ٣٠ ث'), (60, 'خلال دقيقة')], value: v.alarmFade, onChanged: (x) => _set((a) => a.alarmFade = x), fill: C.bg),
          gap,
          Text('الغفوة', style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: S.xs),
          ChipBar<int>(items: const [(0, 'بدون غفوة'), (3, '٣ د'), (5, '٥ د'), (10, '١٠ د'), (15, '١٥ د')], value: v.snooze, onChanged: (x) => _set((a) => a.snooze = x), fill: C.bg),
          gap,
          Text('مهمة الاستيقاظ لمنبه الفجر', style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: S.xs),
          ChipBar<String>(items: const [('none', 'بدون'), ('tasbih', 'سبّح ٣٣ مرة'), ('dua', 'دعاء الاستيقاظ')], value: v.fajrMission, onChanged: (x) => _set((a) => a.fajrMission = x), fill: C.bg),
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(v.fajrMission == 'none' ? 'لتستيقظ فعلًا: لا يسكت منبه الفجر إلا بعد مهمة صغيرة في التطبيق' : 'لا يسكت منبه الفجر إلا بعد إتمامها في التطبيق — لا بزر الإشعار ولا بقلب الهاتف', style: mutedStyle.copyWith(fontSize: 12)),
          ),
          gap,
          SwitchRow(label: 'اهتزاز مع المنبه', value: v.alarmVibrate, onChanged: (x) => _set((a) => a.alarmVibrate = x)),
          _testButton('alarm', 'المنبه'),
          TextButton.icon(onPressed: () => go(context, routeFor('/alarms')!), icon: const Icon(Icons.alarm_rounded), label: const Text('مواعيد المنبهات لكل صلاة')),
        ]),
      ),
      // «اقترب موعد الصلاة».
      const SectionTitle('تنبيه قبل الأذان'),
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('قبل الأذان بـ', style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: S.xs),
          ChipBar<int>(items: const [(0, 'بدون'), (5, '٥ د'), (10, '١٠ د'), (15, '١٥ د'), (20, '٢٠ د'), (30, '٣٠ د')], value: s.preReminder, onChanged: (x) => _setN((n) => n.preReminder = x), fill: C.bg),
          if (s.prayers && s.preReminder > 0 && prayerKeys.any((k) => s.alarmMinutes(k) == s.preReminder))
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(v.preIsOwn ? 'يرن بدلًا من منبه الصلاة إذا كان موعدهما واحدًا' : 'منبه الصلاة في الموعد نفسه فيرن هو. اختر تلاوة ليرن القرآن بدلًا منه', style: mutedStyle.copyWith(fontSize: 12)),
            ),
          gap,
          SoundTile(label: 'صوته', sound: v.preSound, volume: v.preVolume, a: v, muezzins: muezzins, onChanged: (x) => _set((a) => a.preSound = x)),
          const SizedBox(height: S.sm),
          AppButton('اختر شيخًا وسورة', outline: true, icon: Icons.menu_book_rounded, onPressed: () async {
            await Adhan.stopPreview();
            if (!context.mounted) return;
            final r = await pickRecitation(context);
            if (r == null || !mounted) return;
            _set((a) {
              a.names[r['ref']!] = r['name']!;
              a.preSound = r['ref']!;
            });
          }),
          gap,
          VolumeControl(value: v.preVolume, onChanged: (x) => _set((a) => a.preVolume = x)),
          SwitchRow(label: 'يتكرر حتى أوقفه', sub: 'وإلا يرن مرة واحدة ويبقى نصه في الإشعارات', value: v.preRepeat, onChanged: (x) => _set((a) => a.preRepeat = x)),
          SwitchRow(label: 'اهتزاز', value: v.preVibrate, onChanged: (x) => _set((a) => a.preVibrate = x)),
          _testButton('pre', 'تنبيه ما قبل الأذان'),
        ]),
      ),
      // The iqama.
      const SectionTitle('تنبيه الإقامة'),
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('الإقامة بعد الأذان لكل صلاة', style: const TextStyle(fontWeight: FontWeight.w700)),
          Text('كما في مسجدك: يعدّ لها العدّاد في الرئيسية، ويصلك تنبيهها', style: mutedStyle.copyWith(fontSize: 12)),
          const SizedBox(height: S.xs),
          for (final k in prayerKeys) _iqamaRow(k, s),
          gap,
          SwitchRow(label: 'تنبيه قبل الإقامة بدقيقتين', value: s.iqamaAlert, onChanged: (x) => _setN((n) => n.iqamaAlert = x)),
          if (s.iqamaAlert) ...[
            gap,
            SoundTile(label: 'صوته', sound: v.iqamaSound, volume: v.iqamaVolume, a: v, muezzins: muezzins, onChanged: (x) => _set((a) => a.iqamaSound = x)),
            gap,
            VolumeControl(value: v.iqamaVolume, onChanged: (x) => _set((a) => a.iqamaVolume = x)),
            SwitchRow(label: 'اهتزاز', value: v.iqamaVibrate, onChanged: (x) => _set((a) => a.iqamaVibrate = x)),
            _testButton('iqama', 'تنبيه الإقامة'),
          ],
        ]),
      ),
      const SectionTitle('لكل التنبيهات'),
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SwitchRow(label: 'اقلب الهاتف لإيقاف الرنين', sub: 'ضع الهاتف على وجهه فيسكت الأذان أو المنبه فورًا', value: v.flipToStop, onChanged: (x) => _set((a) => a.flipToStop = x)),
          SwitchRow(label: 'ساعات الهدوء', sub: 'تسكت فيها الأذكار والتذكيرات، وما قرب نهايتها يتأخر إليها — الأذان والمنبهات وتنبيهات الصلاة كما هي', value: s.quietHours, onChanged: (x) => _setN((n) => n.quietHours = x)),
          if (s.quietHours)
            Row(children: [
              Expanded(child: _timeButton('من', s.quietFrom, (x) => _setN((n) => n.quietFrom = x))),
              const SizedBox(width: S.sm),
              Expanded(child: _timeButton('إلى', s.quietTo, (x) => _setN((n) => n.quietTo = x))),
            ]),
        ]),
      ),
      _linkCard(Icons.add_alert_rounded, 'تنبيهاتي الخاصة', 'اصنع تنبيهًا بوقتك وأيامك وصوتك', '/custom-alerts'),
      _linkCard(Icons.health_and_safety_rounded, 'فحص التنبيهات', 'ما قد يُسكت الأذان على هاتفك وكيف تصلحه', '/alert-check'),
      _linkCard(Icons.receipt_long_rounded, 'سجل التنبيهات', 'متى رنّ كل أذان ومنبه، وكيف توقف', '/alert-log'),
    ]);
  }

  /// One prayer's iqama: minutes after its adhan.
  Widget _iqamaRow(String k, NotifySettings s) {
    final m = s.iqamaMinutes(k);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(children: [
        Expanded(child: Text(prayerNames[k]!, style: const TextStyle(fontWeight: FontWeight.w600))),
        PopupMenuButton<int>(
          initialValue: m,
          tooltip: 'إقامة ${prayerNames[k]}',
          onSelected: (x) => _setN((n) => n.iqamaBy = {...n.iqamaBy, k: x}),
          itemBuilder: (_) => [for (final x in const [5, 7, 10, 12, 15, 20, 25, 30, 35, 40]) PopupMenuItem(value: x, child: Text('بعد ${arCount(x, minutesN)}'))],
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: S.md, vertical: S.xs + 2),
            decoration: BoxDecoration(color: C.bg, borderRadius: BorderRadius.circular(R.md)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Text('بعد ${arCount(m, minutesN)}', style: TextStyle(fontWeight: FontWeight.w700, color: C.primary)),
              Icon(Icons.expand_more_rounded, color: C.muted, size: 20),
            ]),
          ),
        ),
      ]),
    );
  }

  /// «من ١١:٠٠ م» / «إلى ٦:٠٠ ص» for the quiet hours.
  Widget _timeButton(String label, String hhmm, ValueChanged<String> onPick) {
    final m = NotifySettings.minuteOfDay(hhmm);
    final t = DateTime(2000, 1, 1, m ~/ 60, m % 60);
    return OutlinedButton(
      onPressed: () async {
        final x = await showTimePicker(context: context, initialTime: TimeOfDay(hour: t.hour, minute: t.minute));
        if (x != null) onPick('${two(x.hour)}:${two(x.minute)}');
      },
      child: Text('$label ${clock(t)}', maxLines: 1),
    );
  }

  Widget _linkCard(IconData icon, String title, String sub, String route) => AppCard(
        onTap: () async {
          await go(context, routeFor(route)!);
          _load();
        },
        child: Row(children: [
          IconCircle(icon, bg: C.goldSoft, color: C.primary),
          const SizedBox(width: S.md),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
              Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: mutedStyle),
            ]),
          ),
          Icon(Icons.chevron_right_rounded, color: C.muted),
        ]),
      );
}

// ---- «فحص التنبيهات» ----

class AlertCheckScreen extends StatefulWidget {
  const AlertCheckScreen({super.key});
  @override
  State<AlertCheckScreen> createState() => _AlertCheckScreenState();
}

class _AlertCheckScreenState extends State<AlertCheckScreen> with WidgetsBindingObserver {
  Map? st;
  NotifySettings? n;
  String? next;
  String? msg;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // Back from a settings page: look again.
  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) _load(sync: true);
  }

  Future<void> _load({bool sync = false}) async {
    if (sync) await Notify.sync();
    final x = await Adhan.status();
    final y = await NotifySettings.load();
    final z = await Adhan.next();
    if (mounted) setState(() => (st = x, n = y, next = z));
  }

  String _nextText() {
    final j = next;
    if (j == null) return 'لا يوجد أذان أو منبه قادم مُجهّز — افتح التطبيق مرة ليجهّزها';
    final m = RegExp(r'"at":(\d+)').firstMatch(j);
    final t = RegExp(r'"title":"([^"]*)"').firstMatch(j)?.group(1) ?? '';
    if (m == null) return t;
    final at = DateTime.fromMillisecondsSinceEpoch(int.parse(m.group(1)!));
    final h = at.hour % 12 == 0 ? 12 : at.hour % 12;
    final day = DateUtils.isSameDay(at, DateTime.now()) ? 'اليوم' : (DateUtils.isSameDay(at, DateTime.now().add(const Duration(days: 1))) ? 'غدًا' : toAr('${at.day}/${at.month}'));
    return '$t\n$day الساعة ${toAr(h)}:${toAr(two(at.minute))} ${at.hour < 12 ? 'ص' : 'م'}';
  }

  @override
  Widget build(BuildContext context) {
    final s = st, ns = n;
    if (s == null || ns == null) return const LoadingPage(title: 'فحص التنبيهات');
    final vol = (s['alarmVolume'] as int?) ?? 0, max = (s['alarmMax'] as int?) ?? 7;
    final pct = max == 0 ? 0 : (vol * 100 / max).round();
    final maker = '${s['manufacturer'] ?? ''}'.toLowerCase();
    final strict = const ['xiaomi', 'redmi', 'poco', 'huawei', 'honor', 'oppo', 'realme', 'vivo', 'oneplus', 'samsung', 'tecno', 'infinix', 'itel'].any(maker.contains);
    final notif = s['notifications'] == true, exact = s['exact'] == true, battery = s['battery'] == true;
    final dndOk = !(s['dnd'] == true && s['dndAlarms'] != true), full = s['fullScreen'] == true, channel = s['channel'] == true;
    final checks = <(bool, String, String, String?, VoidCallback?)>[
      (notif, notif ? 'الإشعارات مسموحة' : 'الإشعارات ممنوعة', 'بدونها لا أذان ولا منبه ولا زر «إيقاف»', 'اسمح بها', () => Adhan.open('notifications')),
      (exact, exact ? 'المنبهات الدقيقة مسموحة' : 'المنبهات الدقيقة ممنوعة', 'ليُرفع الأذان في دقيقته بالضبط', 'اسمح بها', () => Adhan.open('exact')),
      (battery, battery ? 'مستثنى من توفير البطارية' : 'توفير البطارية قد يوقفه', 'بعض الهواتف توقف التطبيقات في الخلفية فيتأخر الأذان أو يسكت', 'استثنِ التطبيق', () => Adhan.open('battery')),
      (vol > 0, 'صوت المنبه في الهاتف: ${toAr(pct)}٪', vol > 0 ? 'الأذان يرن على صوت المنبه (أو على الصوت الذي اخترته له)' : 'صوت المنبه صفر — الأذان الذي يتبع صوت الهاتف لن يُسمع', 'اجعله ٨٠٪', () async {
        await Adhan.setAlarmVolume(80);
        _load();
      }),
      (dndOk, !dndOk ? '«عدم الإزعاج» يمنع المنبهات' : s['dnd'] == true ? '«عدم الإزعاج» يسمح بالمنبهات' : 'وضع «عدم الإزعاج» متوقف', 'إن كان يمنع المنبهات فلن يُسمع الأذان', 'افتح الإعدادات', () => Adhan.open('dnd')),
      (full, full ? 'المنبه يظهر فوق شاشة القفل' : 'لا يظهر فوق شاشة القفل', 'ليضيء الشاشة ويظهر زر الإيقاف كمنبه الساعة', 'اسمح به', Notify.requestFullScreen),
      (channel, channel ? 'إشعار «أثناء الرنين» ظاهر' : 'إشعار «أثناء الرنين» مخفي', 'فيه زر «إيقاف» و«غفوة»', 'افتحه', () => Adhan.open('channel')),
      (ns.prayerSound == 'adhan', ns.prayerSound == 'adhan' ? 'صوت تنبيه الصلاة: الأذان' : 'تنبيه الصلاة بلا أذان', ns.prayerSound == 'adhan' ? 'يُرفع الأذان كاملًا بالمؤذن الذي اخترته' : 'اخترت صوتًا آخر لتنبيه الصلاة، فلن يُرفع الأذان', 'اجعله الأذان', () async {
        ns.prayerSound = 'adhan';
        await ns.save();
        await _load(sync: true);
      }),
    ];
    final bad = checks.where((c) => !c.$1).length;
    return AppPage(title: 'فحص التنبيهات', children: [
      HeroBanner(
        kicker: bad == 0 ? 'كل شيء جاهز' : 'يحتاج انتباهك',
        title: bad == 0 ? 'الأذان والمنبهات ستعمل' : '${arCount(bad, const Noun('أمر واحد', 'أمران', 'أمور', 'أمرًا'))} قد يُسكت الأذان',
        subtitle: 'التنبيه القادم: ${_nextText()}',
        icon: bad == 0 ? Icons.verified_rounded : Icons.warning_amber_rounded,
        colors: bad == 0 ? G.primary : G.gold,
      ),
      for (final (ok, title, sub, fix, onFix) in checks)
        AppCard(
          child: Row(children: [
            Icon(ok ? Icons.check_circle_rounded : Icons.error_rounded, color: ok ? C.primary : C.danger, size: 28),
            const SizedBox(width: S.md),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(title, maxLines: 1, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                ),
                Text(sub, style: mutedStyle.copyWith(fontSize: 12.5)),
              ]),
            ),
            if (!ok && fix != null) ...[
              const SizedBox(width: S.sm),
              FilledButton(onPressed: onFix, style: FilledButton.styleFrom(backgroundColor: C.goldFill, visualDensity: VisualDensity.compact), child: Text(fix)),
            ],
          ]),
        ),
      if (s['powerSave'] == true) AppCard(color: C.goldSoft, child: Text('وضع توفير الطاقة مُفعّل الآن: قد يؤخّر بعض الهواتف التنبيهات فيه.', style: const TextStyle(height: 1.6))),
      if (strict)
        AppCard(
          color: C.goldSoft,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('هاتفك (${s['manufacturer']}) يوقف التطبيقات في الخلفية بقوة', style: const TextStyle(fontWeight: FontWeight.w800)),
            const SizedBox(height: S.xs),
            const Text('من صفحة التطبيق في الإعدادات: فعّل «التشغيل التلقائي» (Autostart)، واجعل البطارية «بلا قيود»، وثبّت التطبيق في قائمة التطبيقات الأخيرة (القفل). '
                'ولا تُغلق التطبيق بالقوة («إيقاف إجباري»): ذلك يلغي كل منبهاته حتى تفتحه مرة أخرى.', style: TextStyle(height: 1.7, fontSize: 13.5)),
            const SizedBox(height: S.sm),
            AppButton('صفحة التطبيق في الإعدادات', outline: true, icon: Icons.settings_rounded, onPressed: () => Adhan.open('app')),
          ]),
        ),
      if (msg != null) Text(msg!, textAlign: TextAlign.center, style: mutedStyle),
      AppButton('جرّب الأذان الآن', icon: Icons.mosque_rounded, onPressed: () async {
        final ok = await Notify.testSound('adhan');
        setState(() => msg = ok ? 'يُرفع الأذان بعد ثوانٍ — جرّب أن تلمس الهاتف أو تفتح تطبيقًا آخر: لن يقف' : 'لم يُسمح بالتنبيهات أو المنبهات الدقيقة بعد');
      }),
      AppButton('أعد الفحص', outline: true, icon: Icons.refresh_rounded, onPressed: () => _load(sync: true)),
      AppButton('سجل التنبيهات: متى رنّ كل تنبيه', outline: true, icon: Icons.receipt_long_rounded, onPressed: () => go(context, routeFor('/alert-log')!)),
    ]);
  }
}

// ---- «سجل التنبيهات» ----

/// When each alert the app played really rang against its planned minute, and how it ended: so
/// «it rang at the wrong time» can be seen. Kept on the phone only (the last 150).
class AlertLogScreen extends StatefulWidget {
  const AlertLogScreen({super.key});
  @override
  State<AlertLogScreen> createState() => _AlertLogScreenState();
}

class _AlertLogScreenState extends State<AlertLogScreen> {
  List<Map<String, dynamic>>? items;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final x = await Adhan.log();
    if (mounted) setState(() => items = x.reversed.toList());
  }

  static const _kinds = {'adhan': 'أذان', 'alarm': 'منبه', 'pre': 'قبل الأذان', 'iqama': 'الإقامة', 'custom': 'تنبيه خاص', 'notes': 'إشعار'};
  static const _icons = {'adhan': Icons.mosque_rounded, 'alarm': Icons.alarm_rounded, 'pre': Icons.hourglass_bottom_rounded, 'iqama': Icons.groups_rounded, 'custom': Icons.add_alert_rounded, 'notes': Icons.notifications_paused_rounded};

  /// How it ended, and whether it rang at all.
  static (String, bool) _how(String how) => switch (how) {
        'stop' => ('أوقفته أنت', true),
        'mission' => ('أوقفته بمهمة الاستيقاظ', true),
        'snooze' => ('غفوة', true),
        'flip' => ('أوقفته بقلب الهاتف', true),
        'dismiss' => ('أوقفته بمسح الإشعار', true),
        'call' => ('سكت لمكالمة', true),
        'done' => ('اكتمل صوته', true),
        'limit' => ('انتهت مدته', true),
        'replaced' => ('قطعه تنبيه آخر', true),
        'silent' => ('صامت', true),
        'error' => ('تعذّر تشغيل صوته', false),
        'busy' => ('لم يرن: كان تنبيه أهم يرن، فبقي إشعارًا', false),
        'late' => ('لم يرن: فات موعده والهاتف نائم أو مغلق', false),
        'expired' => ('لم يرن: فات وقته', false),
        'refused' => ('منعه النظام، فظهر إشعارًا', false),
        'blocked' => ('لم يرن: إشعارات التطبيق مقفولة من إعدادات الهاتف', false),
        // A salawat, dhikr or reminder notification that came more than 5 minutes after its time.
        'held' => ('لم يظهر: وصل بعد موعده بأكثر من ٥ دقائق', false),
        _ => (how, true),
      };

  String _dur(int ms) {
    final s = (ms / 1000).round();
    if (s < 60) return '${toAr(s)} ث';
    return s % 60 == 0 || s >= 600 ? arCount(s ~/ 60, minutesN) : '${toAr(s ~/ 60)} د ${toAr(s % 60)} ث';
  }

  String _day(DateTime t) {
    final now = DateTime.now();
    if (DateUtils.isSameDay(t, now)) return 'اليوم';
    if (DateUtils.isSameDay(t, now.subtract(const Duration(days: 1)))) return 'أمس';
    return toAr('${t.day}/${t.month}');
  }

  @override
  Widget build(BuildContext context) {
    final l = items;
    if (l == null) return const LoadingPage(title: 'سجل التنبيهات');
    final real = l.where((e) => e['test'] != true).toList();
    final rang = real.where((e) => _how('${e['how']}').$2).toList();
    final onTime = rang.where((e) => ((e['t'] as num) - (e['at'] as num)).abs() < 60000).length;
    return AppPage(
      title: 'سجل التنبيهات',
      actions: [
        if (l.isNotEmpty)
          IconButton(
            tooltip: 'امسح السجل',
            icon: const Icon(Icons.delete_sweep_rounded),
            onPressed: () async {
              final ok = await showDialog<bool>(
                context: context,
                builder: (c) => AlertDialog(
                  title: const Text('مسح السجل؟'),
                  content: const Text('يُمسح سجل التنبيهات من هذا الهاتف، ولا يؤثر ذلك في التنبيهات نفسها.'),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')),
                    FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('امسح')),
                  ],
                ),
              );
              if (ok == true) {
                await Adhan.clearLog();
                _load();
              }
            },
          ),
      ],
      children: [
        HeroBanner(
          kicker: 'للتأكد',
          title: real.isEmpty ? (l.isEmpty ? 'لم يرن تنبيه بعد' : 'لم يرن تنبيه حقيقي بعد') : '${toAr(onTime)} من ${toAr(rang.length)} رنّت في دقيقتها',
          subtitle: 'متى رنّ كل أذان ومنبه مقارنةً بموعده، وكيف توقف — محفوظ على هاتفك فقط',
          icon: Icons.receipt_long_rounded,
        ),
        if (l.isEmpty) AppCard(child: Text('سيظهر هنا كل أذان ومنبه وتنبيه يرنّ، بموعده ووقت رنينه الفعلي.', style: mutedStyle.copyWith(height: 1.6))),
        for (final e in l) _row(e),
      ],
    );
  }

  Widget _row(Map<String, dynamic> e) {
    final at = DateTime.fromMillisecondsSinceEpoch((e['at'] as num).toInt());
    final t = DateTime.fromMillisecondsSinceEpoch((e['t'] as num).toInt());
    final end = (e['end'] as num?)?.toInt();
    final kind = '${e['kind']}';
    var (how, rang) = _how('${e['how']}');
    final late = t.difference(at);
    // Late notifications that came together share one entry ([AlertLog.held]).
    final n = (e['n'] as num?)?.toInt() ?? 1;
    final to = DateTime.fromMillisecondsSinceEpoch(((e['to'] as num?) ?? (e['at'] as num)).toInt());
    final held = e['how'] == 'held';
    if (held && n > 1) how = 'لم تظهر: وصلت بعد مواعيدها بأكثر من ٥ دقائق';
    final when = held
        ? (n > 1 ? 'مواعيدها من ${clock(at)} إلى ${clock(to)} · وصلت ${clock(t)}' : 'موعده ${clock(at)} · وصل ${clock(t)}')
        : !rang
        ? 'موعده ${clock(at)}'
        : late.inSeconds.abs() < 60
            ? 'رنّ ${clock(t)} في موعده'
            : late.isNegative
                ? 'رنّ ${clock(t)} قبل موعده ${clock(at)}'
                : 'رنّ ${clock(t)} متأخرًا ${_dur(late.inMilliseconds)} عن ${clock(at)}';
    final good = rang && late.inSeconds.abs() < 60;
    return AppCard(
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        IconCircle(_icons[kind] ?? Icons.notifications_rounded, bg: good ? C.primarySoft : C.goldSoft, color: good ? C.primary : C.gold),
        const SizedBox(width: S.md),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(n > 1 ? '${arCount(n, notesN)} فات ${n == 2 ? 'موعدهما' : 'موعدها'}' : '${e['title']}'.isEmpty ? _kinds[kind] ?? 'تنبيه' : '${e['title']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
            Text('${_day(at)} · ${_kinds[kind] ?? kind}${e['test'] == true ? ' · تجربة' : ''}', style: mutedStyle.copyWith(fontSize: 12)),
            const SizedBox(height: 2),
            Text(when, style: TextStyle(fontSize: 13, color: good ? C.text : C.danger)),
            Text(end != null && rang ? '$how بعد ${_dur(end - t.millisecondsSinceEpoch)}' : how, style: mutedStyle.copyWith(fontSize: 12.5)),
          ]),
        ),
      ]),
    );
  }
}
