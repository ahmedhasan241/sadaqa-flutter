import 'dart:async';
import 'package:material_ui/material_ui.dart';
import '../data/repo.dart';
import '../services/appearance.dart';
import '../services/time_colors.dart';
import '../services/notify.dart';
import '../services/reciters.dart';
import 'listen.dart';
import '../services/prayer.dart';
import '../services/settings.dart';
import '../services/store.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../util/platform.dart';
import '../widgets/ui.dart';
import '../routes.dart';
import 'about.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  NotifySettings? s;
  City? city;
  bool autoCity = true;
  int? count;
  bool exact = true;
  int hijriOffset = 0;
  String reciter = '';
  String? msg;
  Timer? _debounce;
  List<Map> forms = const [];
  int pauseFor = 60;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final v = await NotifySettings.load();
    final c = await Prayer.city();
    final n = await Notify.pendingCount();
    final e = await Notify.canExact();
    final h = await Prayer.hijriOffset();
    final a = await Prayer.isAuto();
    reciter = (await Reciters.choice())['name'] ?? '';
    forms = await Repo.salawatForms();
    if (mounted) setState(() => (s = v, city = c, count = n, exact = e, hijriOffset = h, autoCity = a));
  }

  void _update(void Function(NotifySettings) f) {
    setState(() => f(s!));
    s!.save();
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 700), () async {
      final n = await Notify.sync();
      if (mounted) setState(() => count = n);
    });
  }

  Future<void> _test(String kind) async {
    final ok = await Notify.test(kind);
    setState(() => msg = ok ? 'سيصلك تنبيه تجريبي خلال ٥ ثوانٍ — اسمع الصوت' : 'لم يتم السماح بالتنبيهات من إعدادات الهاتف');
  }

  Widget _choice<T>(String label, T value, List<(T, String)> items, ValueChanged<T> on) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
        const SizedBox(height: 6),
        ChipBar<T>(items: items, value: value, onChanged: on, fill: C.bg),
      ]);

  /// A share of the phone's notification volume (Android: the app plays the sound; iPhone: a quieter copy).
  static const _levels = [(10, '١٠٪'), (25, '٢٥٪'), (50, '٥٠٪'), (75, '٧٥٪'), (100, 'كامل')];

  bool _paused(NotifySettings v) => v.pauseUntil > DateTime.now().millisecondsSinceEpoch;

  bool _formOn(NotifySettings v, String id) => v.salawatForms?.contains(id) ?? true;

  void _toggleForm(NotifySettings v, String id) {
    final on = List<String>.of(v.salawatForms ?? [for (final f in forms) f['id'] as String]);
    if (on.contains(id)) {
      if (on.length == 1) {
        setState(() => msg = 'اترك صيغة واحدة على الأقل، أو أوقف التذكير من «تذكير بالصلاة على النبي ﷺ»');
        return;
      }
      on.remove(id);
    } else {
      on.add(id);
    }
    _update((s) => s.salawatForms = on.length == forms.length ? null : on);
  }

  Widget _form(NotifySettings v, Map f) {
    final id = f['id'] as String;
    return InkWell(
      onTap: () => _toggleForm(v, id),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Checkbox(value: _formOn(v, id), onChanged: (_) => _toggleForm(v, id)),
          const SizedBox(width: 4),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(f['text'] as String, style: const TextStyle(fontSize: 16, height: 1.7)),
                if (f['voice'] != null && v.salawatSound == 'voice') Text(f['short'] == true ? '🗣️ ومعه صوت الشيخ بالصلاة على النبي ﷺ' : '🗣️ بصوت الشيخ', style: mutedStyle),
                if (f['source'] != null) Text(f['source'] as String, style: mutedStyle),
              ]),
            ),
          ),
        ]),
      ),
    );
  }

  static const _sounds = [('chime', '🔔 نغمة هادئة'), ('default', '📱 صوت الهاتف'), ('silent', '🔕 صامت')];

  @override
  Widget build(BuildContext context) {
    final v = s;
    if (v == null) return const LoadingPage();
    const gap = SizedBox(height: 14);
    return AppPage(title: 'الإعدادات والتنبيهات', children: [
      AppCard(
        color: C.primaryFill,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(count == null ? '…' : '${arCount(count!, scheduledN)} للأيام القادمة', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 17)),
          Text('تُحدَّث تلقائيًا حسب مواقيت مدينتك كلما فتحت التطبيق.', style: TextStyle(color: C.goldLight, fontSize: 13)),
          const SizedBox(height: S.sm),
          AppButton('إرسال تنبيه تجريبي', color: C.gold, onPressed: () => _test('reminders')),
          if (msg != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(msg!, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white))),
        ]),
      ),
      if (!exact && androidAlerts)
        AppCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Text('⏰ الأذان في وقته بالضبط', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
            Text('الهاتف قد يؤخّر التنبيهات لتوفير البطارية. فعّل «المنبّهات والتذكيرات» لغَرْس ليصلك الأذان في موعده تمامًا.', style: mutedStyle),
            const SizedBox(height: S.sm),
            AppButton('تفعيل المنبّهات والتذكيرات', outline: true, icon: Icons.alarm_rounded, onPressed: () async {
              await Notify.requestExact();
              await Future.delayed(const Duration(seconds: 1));
              _load();
            }),
          ]),
        ),
      const SectionTitle('المظهر'),
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _choice<String>('الوضع الليلي', Appearance.mode.value, const [('system', 'تلقائي حسب الهاتف'), ('night', '🌗 داكن ليلًا فقط'), ('light', '☀️ فاتح'), ('dark', '🌙 داكن')], (m) async {
            await Appearance.set(m);
            if (mounted) setState(() {});
          }),
          const SizedBox(height: 6),
          Text('الداكن أريح للعين في الليل ويوفّر البطارية في الشاشات الحديثة. «داكن ليلًا فقط» يجعله داكنًا من ٦ مساءً إلى ٦ صباحًا وفاتحًا في النهار.', style: mutedStyle),
          const SizedBox(height: S.md),
          SwitchRow(
            label: 'ألوان حسب وقت الصلاة',
            sub: TimeColors.on.value ? 'تتغيّر ألوان التطبيق مع كل صلاة حسب مواقيت مدينتك. الآن: ألوان ${dayTimeNames[C.time]}' : 'ألوان التطبيق زيتونية ثابتة طول اليوم',
            value: TimeColors.on.value,
            onChanged: (v) async {
              await TimeColors.set(v);
              if (mounted) setState(() {});
            },
          ),
          const SizedBox(height: S.sm),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final d in DayTime.values)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: C.dark ? dayTones[d]!.primarySoftD : dayTones[d]!.primarySoftL,
                  borderRadius: BorderRadius.circular(99),
                  border: Border.all(color: TimeColors.on.value && d == C.time ? (C.dark ? dayTones[d]!.primaryD : dayTones[d]!.primaryL) : Colors.transparent, width: 1.5),
                ),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Container(width: 10, height: 10, decoration: BoxDecoration(color: dayTones[d]!.primaryL, shape: BoxShape.circle)),
                  const SizedBox(width: 5),
                  Text(dayTimeNames[d]!, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: C.dark ? dayTones[d]!.primaryD : dayTones[d]!.primaryL)),
                ]),
              ),
          ]),
          const SizedBox(height: S.md),
          _choice<double>('حجم الخط في التطبيق', Appearance.textScale.value, const [(0.9, 'صغير'), (1.0, 'عادي'), (1.12, 'كبير'), (1.25, 'كبير جدًا')], (v) async {
            await Appearance.setTextScale(v);
            if (mounted) setState(() {});
          }),
        ]),
      ),
      const SectionTitle('المدينة ومواقيت الصلاة'),
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Icon(autoCity ? Icons.my_location_rounded : Icons.location_city_rounded, color: C.primary, size: 20),
            const SizedBox(width: S.sm),
            Expanded(child: Text(autoCity ? 'تلقائي حسب مكانك: ${city?.name ?? ''}' : 'مدينة مختارة: ${city?.name ?? ''}', style: const TextStyle(fontWeight: FontWeight.w700))),
          ]),
          Text(
            autoCity
                ? 'المواقيت والأذان بيتحدّثوا لوحدهم لما تسافر أو تتنقل — كل ما تفتح التطبيق'
                : 'المواقيت ثابتة على المدينة دي. اضغط «موقعي» عشان ترجع للتلقائي',
            style: mutedStyle.copyWith(fontSize: 12.5),
          ),
          const SizedBox(height: S.sm),
          Row(children: [
            Expanded(
              child: AppButton(autoCity ? 'حدّث موقعي' : 'موقعي (تلقائي)', outline: true, icon: Icons.my_location_rounded, onPressed: () async {
                final c = await Prayer.detect();
                if (c == null && context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('لم يتم السماح بالموقع')));
                await Notify.sync();
                _load();
              }),
            ),
            const SizedBox(width: S.sm),
            Expanded(
              child: AppButton('ابحث عن مدينة', outline: true, icon: Icons.search_rounded, onPressed: () async {
                final c = await showSearch<City?>(context: context, delegate: _CitySearch());
                if (c != null) {
                  await Prayer.setCity(c);
                  await Notify.sync();
                  _load();
                }
              }),
            ),
          ]),
          gap,
          InkWell(
            borderRadius: BorderRadius.circular(R.md),
            onTap: () async {
              await go(context, routeFor('/prayer-calc')!);
              _load();
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(children: [
                Icon(Icons.tune_rounded, color: C.primary, size: 20),
                const SizedBox(width: S.sm),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Text('طريقة حساب المواقيت', style: TextStyle(fontWeight: FontWeight.w700)),
                    Text(
                      '${city == null ? '' : methodName(city!, Prayer.calc)} · العصر ${Prayer.calc.hanafi ? 'حنفي' : 'جمهور'}${Prayer.calc.adjust.values.any((v) => v != 0) ? ' · تعديل يدوي' : ''}',
                      style: mutedStyle.copyWith(fontSize: 12.5),
                    ),
                  ]),
                ),
                Icon(Icons.chevron_right_rounded, color: C.muted),
              ]),
            ),
          ),
          gap,
          _choice<int>('ضبط التاريخ الهجري', hijriOffset, const [(-1, 'يوم قبل'), (0, 'كما هو'), (1, 'يوم بعد')], (x) async {
            await Store.set('hijriOffset', x);
            setState(() => hijriOffset = x);
            Notify.sync();
          }),
        ]),
      ),
      const SectionTitle('الصلاة'),
      if (androidAlerts) ...[
      AppCard(
        padding: const EdgeInsets.symmetric(horizontal: S.lg, vertical: S.sm),
        child: Column(children: [
          for (final (icon, title, sub, route) in const [
            (Icons.mosque_rounded, 'الأذان والمؤذن', 'اختر المؤذن، ويتكرر حتى توقفه', '/adhan'),
            (Icons.tune_rounded, 'أصوات التنبيهات', 'صوت وعلوّ المنبه وما قبل الصلاة والإقامة', '/alert-sounds'),
            (Icons.add_alert_rounded, 'تنبيهاتي الخاصة', 'بوقتك وأيامك وصوتك', '/custom-alerts'),
            (Icons.health_and_safety_rounded, 'فحص التنبيهات', 'ما قد يُسكت الأذان وكيف تصلحه', '/alert-check'),
            (Icons.receipt_long_rounded, 'سجل التنبيهات', 'متى رنّ كل أذان ومنبه وكيف توقف', '/alert-log'),
          ])
            InkWell(
              onTap: () async {
                await go(context, routeFor(route)!);
                _load();
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: S.sm),
                child: Row(children: [
                  IconCircle(icon, size: 40, bg: C.goldSoft, color: C.primary),
                  const SizedBox(width: S.md),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5)),
                      Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: mutedStyle.copyWith(fontSize: 12.5)),
                    ]),
                  ),
                  Icon(Icons.chevron_right_rounded, color: C.muted),
                ]),
              ),
            ),
        ]),
      ),
      AppCard(
        onTap: () async {
          await go(context, routeFor('/alarms')!);
          _load();
        },
        child: Row(children: [
          IconCircle(Icons.alarm_rounded, bg: C.goldSoft, color: C.primary),
          const SizedBox(width: S.md),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('منبهات قبل الصلاة', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
            Text(v.alarms ? 'مفعّلة — الفجر قبل ${toAr(v.alarmFajrBefore)} د، وباقي الصلوات قبل ${toAr(v.alarmBefore)} د' : 'متوقفة — اضغط لتفعيلها', style: mutedStyle),
          ])),
          Icon(Icons.chevron_right_rounded, color: C.muted),
        ]),
      ),
      ],
      if (onIOS)
        AppCard(
          onTap: () async {
            await go(context, routeFor('/adhan')!);
            _load();
          },
          child: Row(children: [
            IconCircle(Icons.mosque_rounded, bg: C.goldSoft, color: C.primary),
            const SizedBox(width: S.md),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('الأذان والمؤذن', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                Text('اختر المؤذن لكل الصلوات أو لكل صلاة', maxLines: 1, overflow: TextOverflow.ellipsis, style: mutedStyle),
              ]),
            ),
            Icon(Icons.chevron_right_rounded, color: C.muted),
          ]),
        ),
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SwitchRow(label: 'تنبيه عند دخول وقت كل صلاة', sub: 'الفجر، الظهر (الجمعة يوم الجمعة)، العصر، المغرب، العشاء', value: v.prayers, onChanged: (x) => _update((s) => s.prayers = x)),
          if (v.prayers) ...[
            if (androidAlerts) ...[
            gap,
            SwitchRow(
              label: 'التنبيه يبقى حتى تصلي',
              sub: 'لا يختفي إلا بزر «صلّيت» أو «إغلاق»، وزر «صلّيت» يسجّل الصلاة في المتابعة دون فتح التطبيق',
              value: v.prayerSticky,
              onChanged: (x) => _update((s) => s.prayerSticky = x),
            ),
            ],
            gap,
            _choice<int>('إن لم تسجّل الصلاة ذكّرني بعد', v.prayerNag, const [(0, 'بدون'), (10, '١٠ د'), (15, '١٥ د'), (20, '٢٠ د'), (30, '٣٠ د')], (x) => _update((s) => s.prayerNag = x)),
            if (v.prayerNag > 0) Text('تذكيران بعد الأذان — «هل صلّيت؟» ثم «لا تؤخّر صلاتك» — ويتوقفان فور تسجيل الصلاة.', style: mutedStyle),
            gap,
            _choice<String>('صوت تنبيه الصلاة', v.prayerSound, [('adhan', '🕌 الأذان'), ..._sounds], (x) => _update((s) => s.prayerSound = x)),
            if (onIOS && v.prayerSound == 'adhan') Text('على آيفون يُسمَع أول نصف دقيقة من الأذان مع التنبيه، وهذا أقصى ما يسمح به النظام.', style: mutedStyle),
            gap,
            _choice<int>('تنبيه قبل الأذان', v.preReminder, const [(0, 'بدون'), (5, '٥ د'), (10, '١٠ د'), (15, '١٥ د'), (20, '٢٠ د'), (30, '٣٠ د')], (x) => _update((s) => s.preReminder = x)),
            gap,
            _choice<int>('الإقامة بعد الأذان', v.iqama, const [(5, '٥ د'), (10, '١٠ د'), (15, '١٥ د'), (20, '٢٠ د'), (25, '٢٥ د'), (30, '٣٠ د')], (x) => _update((s) => s.iqama = x)),
            SwitchRow(label: 'تنبيه قبل الإقامة', sub: 'قبل الإقامة بدقيقتين، والعدّاد يظهر في الرئيسية', value: v.iqamaAlert, onChanged: (x) => _update((s) => s.iqamaAlert = x)),
            gap,
            AppButton(androidAlerts ? 'جرّب تنبيه الصلاة (بالأزرار)' : 'جرّب تنبيه الصلاة', outline: true, icon: Icons.notifications_active_rounded, onPressed: () => _test('prayer')),
          ],
        ]),
      ),
      if (androidAlerts) ...[
      const SectionTitle('تذكيرات متنوعة طوال اليوم'),
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('كل مرة تذكير مختلف: ذكر بصوت مسجَّل، أو آية، أو حديث صحيح، أو دعاء — وكل تذكير يفتح الشاشة المناسبة له.', style: mutedStyle),
          gap,
          _choice<int>('كل', v.dhikrEvery, const [(0, 'إيقاف'), (5, '٥ دقائق'), (10, '١٠ دقائق'), (15, '١٥ دقيقة'), (30, '٣٠ دقيقة'), (60, 'ساعة')], (x) => _update((s) => s.dhikrEvery = x)),
          if (v.dhikrEvery > 0) ...[
            gap,
            _choice<String>('الصوت', v.dhikrSound, const [('voice', '🗣️ الذكر بصوت'), ('chime', '🔔 نغمة'), ('silent', '🔕 صامت')], (x) => _update((s) => s.dhikrSound = x)),
            if (v.dhikrSound != 'silent') ...[gap, _choice<int>('مستوى الصوت', v.dhikrVolume, _levels, (x) => _update((s) => s.dhikrVolume = x))],
            gap,
            SwitchRow(label: 'أثناء الليل أيضًا', sub: 'من ١١ مساءً إلى ٦ صباحًا — أوقفه لو أزعجك وقت النوم', value: v.dhikrNight, onChanged: (x) => _update((s) => s.dhikrNight = x)),
            gap,
            AppButton('اسمع ذكرًا الآن', outline: true, icon: Icons.volume_up_rounded, onPressed: () => _test('dhikr')),
          ],
        ]),
      ),
      ],
      const SectionTitle('الصلاة على النبي ﷺ'),
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _choice<int>('تذكير بالصلاة على النبي ﷺ', v.salawatEvery, const [(0, 'إيقاف'), (2, 'كل دقيقتين'), (5, 'كل ٥ دقائق'), (10, '١٠ دقائق'), (15, '١٥ دقيقة'), (30, '٣٠ دقيقة'), (60, 'كل ساعة')], (x) => _update((s) => s.salawatEvery = x)),
          if (v.salawatEvery > 0) ...[
            Text('طوال اليوم والليل، ويحلّ كل تنبيه محل السابق فلا تتراكم. اضغط عليه لتفتح عدّاد الصلاة على النبي ﷺ.', style: mutedStyle),
            gap,
            _choice<String>('الصوت', v.salawatSound, const [('voice', '🗣️ بصوت الشيخ'), ('chime', '🔔 نغمة'), ('default', '📱 صوت الهاتف'), ('silent', '🔕 صامت')], (x) => _update((s) => s.salawatSound = x)),
            if (v.salawatSound == 'voice') Text('صوت الشيخ مع التذكير القصير والصيغة التي يقولها، وباقي الصيغ تأتي بنغمة.', style: mutedStyle),
            if (v.salawatSound != 'silent' && (androidAlerts || v.salawatSound != 'default')) ...[gap, _choice<int>('مستوى الصوت', v.salawatVolume, _levels, (x) => _update((s) => s.salawatVolume = x))],
            gap,
            Text('الصيغ', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
            Text('تأتي الصيغ المختارة بالتناوب. اختر ما تحب منها.', style: mutedStyle),
            const SizedBox(height: 6),
            Text('تذكير قصير', style: TextStyle(fontWeight: FontWeight.w700, color: C.muted)),
            for (final f in forms.where((f) => f['short'] == true)) _form(v, f),
            const SizedBox(height: 6),
            Text('صيغ الصلاة على النبي ﷺ', style: TextStyle(fontWeight: FontWeight.w700, color: C.muted)),
            for (final f in forms.where((f) => f['short'] != true)) _form(v, f),
            if (androidAlerts) SwitchRow(label: 'أثناء الليل أيضًا', sub: 'من ١١ مساءً إلى ٦ صباحًا', value: v.salawatNight, onChanged: (x) => _update((s) => s.salawatNight = x)),
            Align(alignment: AlignmentDirectional.centerStart, child: TextButton.icon(onPressed: () => _test('salawat'), icon: const Icon(Icons.volume_up_rounded), label: const Text('جرّب التنبيه'))),
          ],
        ]),
      ),
      if (androidAlerts) ...[
        const SectionTitle('تحكم أكثر في التنبيهات'),
        AppCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _choice<int>('إيقاف مؤقت للصلاة على النبي ﷺ والأذكار', _paused(v) ? pauseFor : 0, const [(0, 'لا'), (60, 'ساعة'), (180, '٣ ساعات'), (480, '٨ ساعات')], (x) {
              pauseFor = x;
              _update((s) => s.pauseUntil = x == 0 ? 0 : DateTime.now().add(Duration(minutes: x)).millisecondsSinceEpoch);
            }),
            Text(_paused(v) ? 'متوقفة حتى ${clock(DateTime.fromMillisecondsSinceEpoch(v.pauseUntil))}، وتعود وحدها بعدها.' : 'وتقدر توقفها ساعة من زر «⏸ إيقاف ساعة» على التنبيه نفسه.', style: mutedStyle),
            gap,
            SwitchRow(label: 'سكوت وقت الصلاة', sub: 'من الأذان حتى ١٠ دقائق بعد الإقامة: لا صلاة على النبي ﷺ ولا أذكار', value: v.prayerQuiet, onChanged: (x) => _update((s) => s.prayerQuiet = x)),
            SwitchRow(label: 'اهتزاز مع التنبيه', sub: 'الصلاة على النبي ﷺ والأذكار والتذكيرات', value: v.vibrate, onChanged: (x) => _update((s) => s.vibrate = x)),
            gap,
            _choice<String>('لو في مكالمة أو تسجيل أو صوت شغّال', v.busyMode, const [('silent', '🔕 بدون صوت'), ('skip', '🚫 لا يظهر'), ('off', '🔔 عادي')], (x) => _update((s) => s.busyMode = x)),
            Text('مكالمة عادية أو واتساب، تسجيل صوت، فويس أو فيديو أو قرآن شغّال: الصلاة على النبي ﷺ والأذكار والتذكيرات لا تصدر صوتًا، أو لا تظهر أصلًا. الأذان والمنبهات لها إعداداتها في «أصوات التنبيهات».', style: mutedStyle),
            gap,
            SwitchRow(label: 'بدون صوت والسماعة متوصلة', sub: 'سماعة سلك أو بلوتوث: يظهر التنبيه بدون صوت في أذنك', value: v.quietHeadphones, onChanged: (x) => _update((s) => s.quietHeadphones = x)),
          ]),
        ),
      ],
      const SectionTitle('القارئ الافتراضي'),
      AppCard(
        onTap: () async {
          await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ListenScreen()));
          _load();
        },
        child: Row(children: [
          const IconCircle(Icons.mic_rounded),
          const SizedBox(width: S.md),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(reciter, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)), Text('لتشغيل السور من المصحف — افتح أي قارئ واضغط «اجعله القارئ الافتراضي»', style: mutedStyle)])),
          Icon(Icons.chevron_right_rounded, color: C.muted),
        ]),
      ),
      const SectionTitle('الأذكار والتذكيرات'),
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _choice<String>('صوت الأذكار والتذكيرات', v.reminderSound, _sounds, (x) => _update((s) => s.reminderSound = x)),
          if (v.reminderSound != 'silent' && (androidAlerts || v.reminderSound != 'default')) ...[gap, _choice<int>('مستوى الصوت', v.reminderVolume, _levels, (x) => _update((s) => s.reminderVolume = x))],
          gap,
          SwitchRow(label: 'أذكار الصباح', sub: 'بعد الفجر بعشرين دقيقة', value: v.morningAzkar, onChanged: (x) => _update((s) => s.morningAzkar = x)),
          SwitchRow(label: 'أذكار المساء', sub: 'بعد العصر بعشرين دقيقة', value: v.eveningAzkar, onChanged: (x) => _update((s) => s.eveningAzkar = x)),
          SwitchRow(label: 'أذكار النوم', value: v.sleepAzkar, onChanged: (x) => _update((s) => s.sleepAzkar = x)),
          if (v.sleepAzkar) _choice<String>('موعد أذكار النوم', v.sleepTime, const [('21:30', '٩:٣٠'), ('22:00', '١٠:٠٠'), ('22:30', '١٠:٣٠'), ('23:00', '١١:٠٠'), ('23:30', '١١:٣٠')], (x) => _update((s) => s.sleepTime = x)),
          gap,
          _choice<int>('آية أو حديث أو ذكر خلال اليوم', v.remindersPerDay, const [(0, 'بدون'), (2, 'مرتان'), (3, '٣ مرات'), (5, '٥ مرات'), (8, '٨ مرات')], (x) => _update((s) => s.remindersPerDay = x)),
          gap,
          SwitchRow(label: 'الورد اليومي من القرآن', value: v.wird, onChanged: (x) => _update((s) => s.wird = x)),
          SwitchRow(label: 'نصيحة اليوم', value: v.nasiha, onChanged: (x) => _update((s) => s.nasiha = x)),
          SwitchRow(label: 'تذكيرات الجمعة', sub: 'ليلة الجمعة، سورة الكهف، ساعة الاستجابة', value: v.friday, onChanged: (x) => _update((s) => s.friday = x)),
          SwitchRow(label: 'تذكير بالصيام', sub: 'الاثنين والخميس والأيام البيض وعرفة وعاشوراء، والسحور والإفطار في رمضان', value: v.fasting, onChanged: (x) => _update((s) => s.fasting = x)),
          SwitchRow(label: 'قيام الليل', sub: 'عند بداية الثلث الأخير من الليل', value: v.qiyam, onChanged: (x) => _update((s) => s.qiyam = x)),
          SwitchRow(label: 'صلاة الضحى', sub: 'بعد الشروق بعشرين دقيقة', value: v.duha, onChanged: (x) => _update((s) => s.duha = x)),
          SwitchRow(label: 'ورد البقرة اليومي', sub: 'جزء بعد كل صلاة بنصف ساعة', value: v.baqara, onChanged: (x) => _update((s) => s.baqara = x)),
          SwitchRow(label: 'الدعاء لأحبابي', sub: 'كل يوم الساعة ٩ مساءً', value: v.deceased, onChanged: (x) => _update((s) => s.deceased = x)),
          SwitchRow(label: 'مواسم الطاعات', sub: 'قبل رمضان والعشر والعيدين وعرفة ورأس السنة', value: v.seasons, onChanged: (x) => _update((s) => s.seasons = x)),
          SwitchRow(label: 'التحديات الإيمانية', sub: 'تذكير مسائي ما دام لديك تحدٍّ', value: v.challenges, onChanged: (x) => _update((s) => s.challenges = x)),
          SwitchRow(label: 'سلسلة أيامك', sub: 'تذكير مسائي إن لم تسجّل عملًا اليوم', value: v.streak, onChanged: (x) => _update((s) => s.streak = x)),
        ]),
      ),
      AppCard(
        onTap: () => go(context, const AboutScreen()),
        child: Row(children: [
          IconCircle(Icons.info_rounded, bg: C.goldSoft, color: C.gold),
          const SizedBox(width: S.md),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('عن التطبيق', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
              Text('مجاني بالكامل، وخصوصيتك', style: mutedStyle),
            ]),
          ),
          Text(appVersion, style: mutedStyle),
          Icon(Icons.chevron_right_rounded, color: C.muted),
        ]),
      ),
    ]);
  }
}

class _CitySearch extends SearchDelegate<City?> {
  _CitySearch() : super(searchFieldLabel: 'اكتب اسم المدينة');

  @override
  List<Widget> buildActions(BuildContext context) => [IconButton(onPressed: () => query = '', icon: const Icon(Icons.clear))];
  @override
  Widget buildLeading(BuildContext context) => IconButton(onPressed: () => close(context, null), icon: const Icon(Icons.arrow_back_rounded));
  @override
  Widget buildSuggestions(BuildContext context) => query.trim().length < 2 ? const SizedBox() : buildResults(context);
  @override
  Widget buildResults(BuildContext context) => FutureBuilder<List<City>>(
        future: Prayer.search(query.trim()),
        builder: (_, snap) {
          if (snap.hasError) return const Center(child: Text('تعذّر البحث — تحقق من الاتصال'));
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          return ListView(children: [
            for (final c in snap.data!) ListTile(title: Text(c.name), subtitle: Text(c.country), onTap: () => close(context, c)),
          ]);
        },
      );
}
