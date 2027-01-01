import 'dart:async';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../routes.dart';
import '../services/adhan.dart';
import '../services/notify.dart';
import '../services/prayer.dart';
import '../services/settings.dart';
import '../services/sounds.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../widgets/motion.dart';
import '../widgets/ui.dart';
import 'alert_sounds.dart';

String _hm(DateTime d) {
  final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
  return '${toAr(h)}:${toAr(two(d.minute))} ${d.hour < 12 ? 'ص' : 'م'}';
}

/// Shown when a prayer alarm is opened (or lights up the lock screen): stop it or snooze it.
class AlarmScreen extends StatefulWidget {
  final String day, prayer;
  const AlarmScreen({super.key, required this.day, required this.prayer});
  @override
  State<AlarmScreen> createState() => _AlarmScreenState();
}

class _AlarmScreenState extends State<AlarmScreen> {
  DateTime? adhan;
  Timer? tick;
  String? done;
  // Rung by the app: its «مهمة الاستيقاظ» ('' = none) and its snooze minutes (0 = no «غفوة»).
  bool ringing = false;
  String mission = '';
  int snoozeMins = snoozeMinutes, count = 0;
  DateTime shown = DateTime.now();

  @override
  void initState() {
    super.initState();
    tick = Timer.periodic(const Duration(seconds: 1), (_) => mounted ? setState(() {}) : null);
    _load();
  }

  Future<void> _load() async {
    final c = await Prayer.city();
    final d = Prayer.dayFor(c, DateTime.tryParse(widget.day) ?? DateTime.now(), hijriOffset: await Prayer.hijriOffset());
    final a = await AlertSounds.load();
    final cur = await Adhan.current();
    if (!mounted) return;
    setState(() {
      adhan = d.t[widget.prayer];
      ringing = cur != null && cur['kind'] == 'alarm';
      mission = ringing ? '${cur?['mission'] ?? ''}' : '';
      if (ringing) snoozeMins = a.snooze;
      shown = DateTime.now();
    });
  }

  @override
  void dispose() {
    tick?.cancel();
    super.dispose();
  }

  Future<void> _stop({String how = 'stop'}) async {
    HapticFeedback.heavyImpact();
    await Adhan.stop(how: how);
    await Adhan.clearSnoozes();
    await Notify.stopAlarm(widget.day, widget.prayer);
    if (!mounted) return;
    setState(() => done = how == 'mission' ? 'أحسنت، استيقظت — تقبّل الله صلاتك' : 'أوقفت المنبه — تقبّل الله صلاتك');
    await Future.delayed(const Duration(milliseconds: 1200));
    if (mounted) Navigator.of(context).maybePop();
  }

  Future<void> _snooze() async {
    HapticFeedback.mediumImpact();
    final qiyamUntil = widget.prayer == 'Qiyam' ? DateTime.now().add(const Duration(minutes: 15)) : null;
    final until = qiyamUntil ?? (adhan ?? DateTime.now().add(const Duration(minutes: 30))).subtract(const Duration(minutes: 1));
    // Rung by the app: it snoozes it itself, for the minutes chosen in «أصوات التنبيهات».
    final mins = (await AlertSounds.load()).snooze;
    if (await Adhan.snooze()) {
      final ok = mins > 0 && DateTime.now().add(Duration(minutes: mins + 1)).isBefore(until);
      if (mounted) setState(() => done = mins == 0 ? 'الغفوة متوقفة من «أصوات التنبيهات» — أوقفت المنبه' : (ok ? 'سيرن المنبه مرة أخرى بعد ${arCount(mins, minutesN)}' : 'الأذان قريب جدًا — لن يرن المنبه مرة أخرى'));
      return;
    }
    await Notify.stopAlarm(widget.day, widget.prayer);
    await Notify.snooze('alarm|${widget.day}|${widget.prayer}|${until.millisecondsSinceEpoch}');
    final ok = DateTime.now().add(const Duration(minutes: snoozeMinutes)).isBefore(until);
    setState(() => done = ok ? 'سيرن المنبه مرة أخرى بعد ${arCount(snoozeMinutes, minutesN)}' : 'الأذان قريب جدًا — لن يرن المنبه مرة أخرى');
  }

  /// «مهمة الاستيقاظ»: the Fajr alarm stops once the task is done (chosen in «أصوات التنبيهات»).
  Widget _mission() {
    const note = TextStyle(color: C.onPrimaryMuted, fontSize: 14);
    if (mission == 'tasbih') {
      return Column(children: [
        const Text('مهمة الاستيقاظ: سبّح ٣٣ مرة ليتوقف المنبه', style: note),
        const SizedBox(height: S.md),
        SizedBox(
          width: 150,
          height: 150,
          child: Stack(alignment: Alignment.center, children: [
            SizedBox.expand(child: CircularProgressIndicator(value: count / 33, strokeWidth: 6, color: C.gold, backgroundColor: Colors.white12)),
            Material(
              color: C.goldFill,
              shape: const CircleBorder(),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: () {
                  HapticFeedback.selectionClick();
                  setState(() => count++);
                  if (count >= 33) _stop(how: 'mission');
                },
                child: SizedBox(
                  width: 128,
                  height: 128,
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    const Text('سبحان الله', style: TextStyle(fontFamily: F.serif, color: Colors.white, fontSize: 22, fontWeight: FontWeight.w700)),
                    Text('${toAr(count)} / ${toAr(33)}', style: const TextStyle(color: Colors.white, fontSize: 15)),
                  ]),
                ),
              ),
            ),
          ]),
        ),
      ]);
    }
    final wait = 6 - DateTime.now().difference(shown).inSeconds;
    return Column(children: [
      const Text('مهمة الاستيقاظ: اقرأ دعاء الاستيقاظ ثم أوقف المنبه', style: note),
      const SizedBox(height: S.sm),
      Container(
        width: double.infinity,
        padding: const EdgeInsets.all(S.md),
        decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(R.lg)),
        child: const Text(wakeDua, textAlign: TextAlign.center, style: TextStyle(fontFamily: F.serif, color: Colors.white, fontSize: 18, height: 1.8)),
      ),
      const SizedBox(height: S.md),
      SizedBox(
        width: double.infinity,
        height: 60,
        child: FilledButton.icon(
          onPressed: wait > 0 ? null : () => _stop(how: 'mission'),
          style: FilledButton.styleFrom(backgroundColor: C.goldFill, disabledBackgroundColor: Colors.white24, disabledForegroundColor: Colors.white70, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(R.xl)), textStyle: const TextStyle(fontFamily: F.ui, fontSize: 18, fontWeight: FontWeight.w700)),
          icon: const Icon(Icons.wb_twilight_rounded, size: 24),
          label: Text(wait > 0 ? 'اقرأه بتمهّل… ${toAr(wait)}' : 'قرأته — أوقف المنبه'),
        ),
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final qiyam = widget.prayer == 'Qiyam';
    final name = qiyam ? 'قيام الليل' : prayerNames[widget.prayer] ?? 'الصلاة';
    final left = adhan?.difference(now);
    final fajr = widget.prayer == 'Fajr';
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(gradient: LinearGradient(colors: fajr ? const [Color(0xFF1B2A4E), Color(0xFF0B1226)] : G.dusk, begin: Alignment.topCenter, end: Alignment.bottomCenter)),
        child: Stack(children: [
          Positioned.fill(child: CustomPaint(painter: StarPattern(Colors.white.withValues(alpha: 0.05)))),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(S.xl),
              child: Column(children: [
                Align(alignment: AlignmentDirectional.centerStart, child: IconButton(onPressed: () => Navigator.of(context).maybePop(), icon: const Icon(Icons.close_rounded, color: Colors.white70))),
                const Spacer(),
                // Ripples spread from the bell while it rings.
                Loop(
                  period: const Duration(milliseconds: 1800),
                  reverse: false,
                  builder: (_, t, child) => SizedBox(
                    width: 220,
                    height: 220,
                    child: Stack(alignment: Alignment.center, children: [
                      for (final k in [0.0, 0.33, 0.66])
                        Opacity(
                          opacity: (1 - ((t + k) % 1)) * 0.35,
                          child: Container(
                            width: 90 + 130 * ((t + k) % 1),
                            height: 90 + 130 * ((t + k) % 1),
                            decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: C.gold, width: 2)),
                          ),
                        ),
                      child!,
                    ]),
                  ),
                  child: Loop(
                    period: const Duration(milliseconds: 260),
                    active: done == null,
                    builder: (_, v, c) => Transform.rotate(angle: (v - 0.5) * 0.28, child: c),
                    child: Container(
                      width: 96,
                      height: 96,
                      decoration: const BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(colors: G.gold), boxShadow: [BoxShadow(color: Color(0x66C8963E), blurRadius: 30)]),
                      child: const Icon(Icons.alarm_rounded, size: 50, color: Colors.white),
                    ),
                  ),
                ),
                const SizedBox(height: S.lg),
                Text(_hm(now), style: const TextStyle(color: Colors.white, fontSize: 56, fontWeight: FontWeight.w700, height: 1.2)),
                Text(fajr ? 'منبه الفجر' : (qiyam ? 'منبه قيام الليل' : 'منبه صلاة $name'), style: TextStyle(color: C.goldLight, fontSize: 22, fontWeight: FontWeight.w700)),
                const SizedBox(height: S.xs),
                if (left != null && !qiyam)
                  Text(left.isNegative ? 'دخل وقت $name' : 'الأذان بعد ${arCount(left.inMinutes + 1, minutesN)} — ${_hm(adhan!)}', style: const TextStyle(color: C.onPrimaryMuted, fontSize: 15)),
                const SizedBox(height: S.lg),
                Text(
                  qiyam
                      ? '«أفضلُ الصلاةِ بعد الفريضةِ صلاةُ الليل» رواه مسلم'
                      : fajr ? '«مَن صلَّى الصُّبحَ فهو في ذِمَّةِ اللهِ» رواه مسلم' : '«أَحَبُّ الأعمالِ إلى اللهِ الصلاةُ على وقتِها» متفق عليه',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontFamily: F.serif, color: Colors.white, fontSize: 19, height: 1.8),
                ),
                const Spacer(),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 350),
                  child: done != null
                      ? Padding(key: const ValueKey('done'), padding: const EdgeInsets.all(S.lg), child: Text(done!, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700)))
                      : Column(key: const ValueKey('btns'), children: [
                          if (mission.isNotEmpty) _mission() else Pulse(
                            scale: 1.03,
                            child: SizedBox(
                              width: double.infinity,
                              height: 60,
                              child: FilledButton.icon(
                                onPressed: _stop,
                                style: FilledButton.styleFrom(backgroundColor: C.goldFill, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(R.xl)), textStyle: const TextStyle(fontFamily: F.ui, fontSize: 19, fontWeight: FontWeight.w700)),
                                icon: const Icon(Icons.stop_circle_rounded, size: 26),
                                label: const Text('إيقاف المنبه'),
                              ),
                            ),
                          ),
                          if (!ringing || snoozeMins > 0) ...[
                          const SizedBox(height: S.md),
                          SizedBox(
                            width: double.infinity,
                            height: 50,
                            child: OutlinedButton.icon(
                              onPressed: _snooze,
                              style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: const BorderSide(color: Colors.white38), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(R.xl)), textStyle: const TextStyle(fontFamily: F.ui, fontSize: 16, fontWeight: FontWeight.w700)),
                              icon: const Icon(Icons.snooze_rounded),
                              label: Text('غفوة ${arCount(snoozeMins, minutesN)}'),
                            ),
                          ),
                          ],
                        ]),
                ),
              ]),
            ),
          ),
        ]),
      ),
    );
  }
}

/// «الحمد لله الذي أحيانا…»: what one says on waking (رواه البخاري).
const wakeDua = '«الحمدُ للهِ الذي أحيانا بعدَ ما أماتَنا وإليه النُّشور» رواه البخاري';

/// «منبهات الصلاة»: on by default; per prayer, how early, the tone, and a test.
class PrayerAlarmsScreen extends StatefulWidget {
  const PrayerAlarmsScreen({super.key});
  @override
  State<PrayerAlarmsScreen> createState() => _PrayerAlarmsScreenState();
}

class _PrayerAlarmsScreenState extends State<PrayerAlarmsScreen> {
  NotifySettings? s;
  AlertSounds? sounds;
  PrayerDay? today, tomorrow;
  String? msg;
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final v = await NotifySettings.load();
    final snd = await AlertSounds.load();
    final c = await Prayer.city();
    final off = await Prayer.hijriOffset();
    final now = DateTime.now();
    if (mounted) {
      setState(() => (s = v, sounds = snd, today = Prayer.dayFor(c, now, hijriOffset: off), tomorrow = Prayer.dayFor(c, now.add(const Duration(days: 1)), hijriOffset: off)));
    }
  }

  void _update(void Function(NotifySettings) f) {
    HapticFeedback.selectionClick();
    setState(() => f(s!));
    s!.save();
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 700), () => Notify.sync());
  }

  /// The alert before the adhan rings in this alarm's place.
  bool _replaced(String key) => sounds?.replacesAlarm(s!, key) ?? false;

  /// When this prayer's alarm rings next.
  DateTime? _next(String key) {
    final m = s!.alarmMinutes(key);
    if (m == 0 || _replaced(key) || today == null) return null;
    final a = today!.t[key]!.subtract(Duration(minutes: m));
    return a.isAfter(DateTime.now()) ? a : tomorrow!.t[key]!.subtract(Duration(minutes: m));
  }

  @override
  Widget build(BuildContext context) {
    final v = s;
    if (v == null) return const LoadingPage();
    const keys = ['Fajr', 'Dhuhr', 'Asr', 'Maghrib', 'Isha'];
    const icons = {'Fajr': Icons.wb_twilight_rounded, 'Dhuhr': Icons.wb_sunny_rounded, 'Asr': Icons.light_mode_rounded, 'Maghrib': Icons.nights_stay_rounded, 'Isha': Icons.nightlight_round};
    final upcoming = [for (final k in keys) if (_next(k) != null) (k, _next(k)!)]..sort((a, b) => a.$2.compareTo(b.$2));
    return AppPage(title: 'منبهات الصلاة', children: [
      HeroBanner(
        kicker: v.alarms ? 'مفعّلة تلقائيًا' : 'متوقفة',
        title: 'منبهات قبل كل صلاة',
        subtitle: upcoming.isEmpty ? 'لا منبهات مفعّلة الآن' : 'أقرب منبه: ${prayerNames[upcoming.first.$1]} الساعة ${_hm(upcoming.first.$2)}',
        icon: Icons.alarm_rounded,
        colors: const [Color(0xFF1B2A4E), Color(0xFF0B1226)],
        child: SwitchTheme(
          data: SwitchThemeData(trackColor: WidgetStateProperty.resolveWith((x) => x.contains(WidgetState.selected) ? C.gold : Colors.white24)),
          child: Row(children: [
            const Expanded(child: Text('تشغيل المنبهات', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 16))),
            Switch(value: v.alarms, onChanged: (x) => _update((s) => s.alarms = x)),
          ]),
        ),
      ),
      AppCard(
        color: C.goldSoft,
        child: Text('المنبه يرن بنغمة المنبه على صوت المنبه، ويُضيء الشاشة فوق القفل، ويرن دقيقة واحدة ثم يسكت وحده ويبقى إشعاره. '
            'تقدر توقفه قبلها بـ«إيقاف المنبه» أو «غفوة» أو بمسح إشعاره، ولا يرن فوق الأذان أبدًا.', style: TextStyle(fontSize: 13.5, height: 1.7)),
      ),
      AnimatedSize(
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
        alignment: Alignment.topCenter,
        child: !v.alarms
            ? const SizedBox(width: double.infinity)
            : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const SectionTitle('الصلوات'),
                const SizedBox(height: S.sm),
                for (final k in keys) ...[
                  _prayerCard(v, k, icons[k]!),
                  const SizedBox(height: S.md),
                ],
                const SectionTitle('منبهات إضافية'),
                const SizedBox(height: S.sm),
                AppCard(
                  child: SwitchRow(
                    label: 'منبه قيام الليل',
                    sub: 'عند بداية الثلث الأخير من الليل، يرن ١٠ دقائق حتى تُوقفه',
                    value: v.qiyamAlarm,
                    onChanged: (x) => _update((s) => s.qiyamAlarm = x),
                  ),
                ),
                const SectionTitle('النغمة والصوت'),
                const SizedBox(height: S.sm),
                AppCard(
                  onTap: () async {
                    await go(context, const AlertSoundsScreen());
                    _load();
                  },
                  child: Row(children: [
                    IconCircle(Icons.tune_rounded, bg: C.goldSoft, color: C.primary),
                    const SizedBox(width: S.md),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        const Text('نغمة المنبه وعلوّه والغفوة', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5)),
                        Text('أي نغمة من الهاتف أو ملف صوت، ويعلو تدريجيًا', maxLines: 1, overflow: TextOverflow.ellipsis, style: mutedStyle.copyWith(fontSize: 12.5)),
                      ]),
                    ),
                    Icon(Icons.chevron_right_rounded, color: C.muted),
                  ]),
                ),
                const SizedBox(height: S.md),
                AppButton('جرّب المنبه الآن (بعد ٥ ثوانٍ)', icon: Icons.alarm_on_rounded, color: C.primary, onPressed: () async {
                  final ok = await Notify.test('alarm');
                  setState(() => msg = ok ? 'سيرن المنبه بعد ٥ ثوانٍ — أوقفه من التنبيه أو من الشاشة' : 'لم يتم السماح بالتنبيهات من إعدادات الهاتف');
                }),
                if (msg != null) Padding(padding: const EdgeInsets.only(top: S.sm), child: Text(msg!, textAlign: TextAlign.center, style: mutedStyle)),
                const SizedBox(height: S.sm),
                AppButton('السماح بالظهور فوق شاشة القفل', outline: true, icon: Icons.screen_lock_portrait_rounded, onPressed: Notify.requestFullScreen),
              ]),
      ),
    ]);
  }

  Widget _prayerCard(NotifySettings v, String k, IconData icon) {
    final on = v.alarmFor.contains(k);
    final fajr = k == 'Fajr';
    final mins = fajr ? v.alarmFajrBefore : v.alarmBefore;
    final next = _next(k);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOutCubic,
      padding: const EdgeInsets.all(S.md),
      decoration: BoxDecoration(
        color: on ? (fajr ? C.pick(const Color(0xFFEFF1FA), const Color(0xFF1C2238)) : C.card) : C.card.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(R.lg),
        border: Border.all(color: on ? (fajr ? C.pick(const Color(0xFFB9C1E6), const Color(0xFF3A4570)) : C.border) : C.border),
        boxShadow: on ? cardShadow : null,
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          AnimatedScale(scale: on ? 1 : 0.85, duration: const Duration(milliseconds: 300), child: IconCircle(icon, size: 40, color: on ? C.primary : C.muted, bg: on ? C.primarySoft : C.bg)),
          const SizedBox(width: S.md),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(fajr ? 'الفجر ⭐' : prayerNames[k]!, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
              Text(on && next != null ? 'يرن ${_hm(next)} — قبل الأذان بـ${arCount(mins, minutesN)}' : (on && _replaced(k) ? 'يرن مكانه «تنبيه قبل الأذان» بالصوت الذي اخترته' : 'متوقف'), style: mutedStyle.copyWith(fontSize: 12.5)),
            ]),
          ),
          Switch(
            value: on,
            onChanged: (x) => _update((s) => s.alarmFor = x ? [...s.alarmFor, k] : [for (final p in s.alarmFor) if (p != k) p]),
          ),
        ]),
        if (on) ...[
          const SizedBox(height: S.sm),
          ChipBar<int>(
            items: [for (final m in fajr ? const [10, 15, 20, 30, 45, 60] : const [5, 10, 15, 20, 30]) (m, '${toAr(m)} د قبل')],
            value: mins,
            onChanged: (m) => _update((s) => fajr ? s.alarmFajrBefore = m : s.alarmBefore = m),
            fill: C.bg,
          ),
          if (!fajr) Padding(padding: EdgeInsets.only(top: 4), child: Text('المدة نفسها للظهر والعصر والمغرب والعشاء', style: TextStyle(color: C.muted, fontSize: 11.5))),
        ],
      ]),
    );
  }
}
