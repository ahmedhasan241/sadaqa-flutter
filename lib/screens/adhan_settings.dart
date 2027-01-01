import 'dart:async';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import '../routes.dart';
import '../services/adhan.dart';
import '../services/muezzins.dart';
import '../services/notify.dart';
import '../services/prayer.dart';
import '../services/settings.dart';
import '../services/sounds.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../util/platform.dart';
import '../widgets/ui.dart';
import 'alert_sounds.dart';
import 'recitation_sound.dart';

const _prayers = ['Fajr', 'Dhuhr', 'Asr', 'Maghrib', 'Isha'];
const _icons = {'Fajr': Icons.wb_twilight_rounded, 'Dhuhr': Icons.wb_sunny_rounded, 'Asr': Icons.light_mode_rounded, 'Maghrib': Icons.nights_stay_rounded, 'Isha': Icons.nightlight_round};

/// «الأذان والمؤذن»: who calls the adhan (for all prayers, Fajr, or each prayer), how much of it,
/// how loud, and that it keeps going until the person stops it.
class AdhanScreen extends StatefulWidget {
  const AdhanScreen({super.key});
  @override
  State<AdhanScreen> createState() => _AdhanScreenState();
}

class _AdhanScreenState extends State<AdhanScreen> {
  AlertSounds? a;
  NotifySettings? n;
  List<Muezzin> list = const [];
  Timer? _debounce;
  String? msg;

  @override
  void initState() {
    super.initState();
    _load();
    Muezzins.changed.addListener(_load);
  }

  @override
  void dispose() {
    Muezzins.changed.removeListener(_load);
    Adhan.stopPreview();
    super.dispose();
  }

  Future<void> _load() async {
    final x = await AlertSounds.load();
    final y = await NotifySettings.load();
    final m = await Muezzins.all();
    if (mounted) setState(() => (a = x, n = y, list = m));
  }

  void _set(void Function(AlertSounds) f) {
    HapticFeedback.selectionClick();
    setState(() => f(a!));
    a!.save();
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 700), () => Notify.sync());
  }

  Muezzin _m(String id) => list.firstWhere((m) => m.id == id, orElse: () => Muezzins.bundled);

  Future<void> _choose(String target) async {
    await go(context, MuezzinsScreen(target: target));
    _load();
  }

  Future<void> _test(String kind) async {
    if (onIOS) {
      final ok = await Notify.test(kind);
      if (mounted) setState(() => msg = ok ? 'سيصلك تنبيه تجريبي خلال ٥ ثوانٍ — اقفل الشاشة واسمع الصوت' : 'لم يتم السماح بالتنبيهات من إعدادات الهاتف');
      return;
    }
    final ok = await Notify.testSound(kind);
    if (mounted) setState(() => msg = ok ? 'يُرفع الأذان بعد ثوانٍ — يقف بـ«إيقاف» أو بمسح إشعاره' : 'لم يتم السماح بالتنبيهات أو المنبهات الدقيقة — افتح «فحص التنبيهات»');
  }

  @override
  Widget build(BuildContext context) {
    final v = a, s = n;
    if (v == null || s == null) return const LoadingPage(title: 'الأذان والمؤذن');
    if (onIOS) return _ios(v, s);
    const gap = SizedBox(height: S.md);
    final main = _m(v.muezzin);
    return AppPage(title: 'الأذان والمؤذن', children: [
      HeroBanner(
        kicker: 'المؤذن',
        title: main.nameAr,
        subtitle: v.adhanRepeat ? 'يتكرر الأذان حتى توقفه أنت' : 'يُرفع الأذان كاملًا مرة واحدة',
        icon: Icons.mosque_rounded,
        child: Row(children: [
          Expanded(
            child: FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: C.primaryFill),
              onPressed: () => _choose('all'),
              icon: const Icon(Icons.swap_horiz_rounded),
              label: const Text('غيّر المؤذن'),
            ),
          ),
          const SizedBox(width: S.sm),
          Expanded(
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: const BorderSide(color: Colors.white54)),
              onPressed: () => _test('adhan'),
              icon: const Icon(Icons.play_circle_rounded),
              label: const Text('جرّب الآن'),
            ),
          ),
        ]),
      ),
      if (msg != null) AppCard(color: C.primarySoft, child: Text(msg!, style: const TextStyle(height: 1.6))),
      if (s.prayerSound != 'adhan')
        AppCard(
          color: C.goldSoft,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Text('صوت تنبيه الصلاة ليس «الأذان» الآن، فلن يُرفع الأذان.', style: TextStyle(fontWeight: FontWeight.w700, height: 1.6)),
            const SizedBox(height: S.sm),
            AppButton('اجعل تنبيه الصلاة هو الأذان', icon: Icons.mosque_rounded, onPressed: () async {
              s.prayerSound = 'adhan';
              await s.save();
              setState(() {});
              Notify.sync();
            }),
          ]),
        ),
      const SectionTitle('المؤذن'),
      AppCard(
        child: Column(children: [
          _muezzinRow('لكل الصلوات', main, () => _choose('all')),
          const Divider(height: S.lg),
          _muezzinRow('لصلاة الفجر', v.fajrMuezzin.isEmpty ? null : _m(v.fajrMuezzin), () => _choose('Fajr'), same: 'نفس المؤذن'),
          if (Muezzins.hasFajr(v.muezzinFor('Fajr')))
            Padding(padding: const EdgeInsets.only(top: S.xs), child: Text('في الفجر يُرفع أذانه الذي فيه «الصلاة خير من النوم»', style: mutedStyle.copyWith(fontSize: 12))),
        ]),
      ),
      const SectionTitle('كل صلاة على حدة'),
      for (final k in _prayers) _prayerCard(v, k),
      const SectionTitle('الصوت'),
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          VolumeControl(label: 'علوّ الأذان', value: v.adhanVolume, onChanged: (x) => _set((a) => a.adhanVolume = x)),
          Row(children: [
            Expanded(child: Text('استمع بهذا الصوت', style: mutedStyle)),
            PreviewButton(sound: Muezzins.ref(v.muezzin), volume: v.adhanVolume),
          ]),
          gap,
          const Text('يبدأ هادئًا ثم يعلو', style: TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: S.xs),
          ChipBar<int>(items: const [(0, 'لا، بصوته كاملًا'), (5, 'خلال ٥ ث'), (10, 'خلال ١٠ ث'), (20, 'خلال ٢٠ ث')], value: v.adhanFade, onChanged: (x) => _set((a) => a.adhanFade = x), fill: C.bg),
        ]),
      ),
      const SectionTitle('لا يقف إلا بأمرك'),
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SwitchRow(
            label: 'يتكرر الأذان حتى أوقفه',
            sub: 'بعد آخره يُعاد من أوله، ولا يقف وحده أبدًا — حتى تضغط «إيقاف الأذان»',
            value: v.adhanRepeat,
            onChanged: (x) => _set((a) => a.adhanRepeat = x),
          ),
          gap,
          SwitchRow(label: 'اقلب الهاتف لإيقافه', sub: 'ضعه على وجهه فيسكت فورًا', value: v.flipToStop, onChanged: (x) => _set((a) => a.flipToStop = x)),
          gap,
          SwitchRow(label: 'اهتزاز مع الأذان', value: v.adhanVibrate, onChanged: (x) => _set((a) => a.adhanVibrate = x)),
          gap,
          SwitchRow(label: 'دعاء ما بعد الأذان', sub: 'يظهر في إشعار الأذان لتقوله بعده', value: v.adhanDua, onChanged: (x) => _set((a) => a.adhanDua = x)),
        ]),
      ),
      AppCard(
        color: C.goldSoft,
        child: const Text('لا يوقف الأذانَ لمسُ الهاتف، ولا فتح تطبيق آخر، ولا صوت تطبيق آخر. '
            'يوقفه: زر «إيقاف الأذان»، أو مسح إشعاره، أو قلب الهاتف (إن فعّلته)، أو مكالمة هاتفية.', style: TextStyle(fontSize: 13.5, height: 1.7)),
      ),
      AppButton('فحص ما قد يُسكت الأذان', outline: true, icon: Icons.health_and_safety_rounded, onPressed: () => go(context, routeFor('/alert-check')!)),
      AppButton('أصوات المنبه والتنبيهات الأخرى', outline: true, icon: Icons.tune_rounded, onPressed: () => go(context, routeFor('/alert-sounds')!)),
    ]);
  }

  /// iPhone: an alert plays at most its first half-minute, so the muezzin, each prayer's adhan or silence,
  /// the sounds before the adhan and the iqama, and the dua are what can be chosen; tapping the adhan's
  /// alert plays the rest of it in the app.
  Widget _ios(AlertSounds v, NotifySettings s) {
    const gap = SizedBox(height: S.md);
    final main = _m(v.muezzin);
    Widget tone(String label, String sub, String value, ValueChanged<String> on, String kind) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: mutedStyle.copyWith(fontSize: 12.5)),
              ]),
            ),
            TextButton(onPressed: () => _test(kind), child: const Text('جرّب')),
          ]),
          const SizedBox(height: S.xs),
          ChipBar<String>(
            items: [...Notify.iosTones, if (value.startsWith('file:')) (value, '📖 ${soundName(value, v)}')],
            value: value.startsWith('file:') || Notify.iosTones.any((t) => t.$1 == value) ? value : 'raw:chime',
            onChanged: on,
            fill: C.bg,
          ),
          if (kind == 'pre') ...[
            const SizedBox(height: S.sm),
            AppButton('اختر شيخًا وسورة', outline: true, icon: Icons.menu_book_rounded, onPressed: () async {
              final r = await pickRecitation(context);
              if (r == null || !mounted) return;
              if (!await Notify.makeRecitation(r['ref']!)) {
                if (mounted) setState(() => msg = 'تعذّر تجهيز التلاوة، حاول مرة أخرى');
                return;
              }
              if (!mounted) return;
              _set((a) {
                a.names[r['ref']!] = r['name']!;
                a.preSound = r['ref']!;
              });
            }),
            Text('يُسمع أول نصف دقيقة من التلاوة، وهذا أقصى ما يسمح به آيفون', style: mutedStyle.copyWith(fontSize: 12)),
          ],
        ]);
    return AppPage(title: 'الأذان والمؤذن', children: [
      HeroBanner(
        kicker: 'المؤذن',
        title: main.nameAr,
        subtitle: 'يُرفع أول نصف دقيقة من أذانه مع التنبيه',
        icon: Icons.mosque_rounded,
        child: Row(children: [
          Expanded(
            child: FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: C.primaryFill),
              onPressed: () => _choose('all'),
              icon: const Icon(Icons.swap_horiz_rounded),
              label: const Text('غيّر المؤذن'),
            ),
          ),
          const SizedBox(width: S.sm),
          Expanded(
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: const BorderSide(color: Colors.white54)),
              onPressed: () => _test('adhan'),
              icon: const Icon(Icons.play_circle_rounded),
              label: const Text('جرّب الآن'),
            ),
          ),
        ]),
      ),
      if (msg != null) AppCard(color: C.primarySoft, child: Text(msg!, style: const TextStyle(height: 1.6))),
      if (s.prayerSound != 'adhan')
        AppCard(
          color: C.goldSoft,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Text('صوت تنبيه الصلاة ليس «الأذان» الآن، فلن يُرفع الأذان.', style: TextStyle(fontWeight: FontWeight.w700, height: 1.6)),
            const SizedBox(height: S.sm),
            AppButton('اجعل تنبيه الصلاة هو الأذان', icon: Icons.mosque_rounded, onPressed: () async {
              s.prayerSound = 'adhan';
              await s.save();
              setState(() {});
              Notify.sync();
            }),
          ]),
        ),
      const SectionTitle('المؤذن'),
      AppCard(
        child: Column(children: [
          _muezzinRow('لكل الصلوات', main, () => _choose('all')),
          const Divider(height: S.lg),
          _muezzinRow('لصلاة الفجر', v.fajrMuezzin.isEmpty ? null : _m(v.fajrMuezzin), () => _choose('Fajr'), same: 'نفس المؤذن'),
          const SizedBox(height: S.sm),
          Align(alignment: AlignmentDirectional.centerStart, child: TextButton.icon(onPressed: () => _test('fajr'), icon: const Icon(Icons.wb_twilight_rounded), label: const Text('جرّب أذان الفجر'))),
        ]),
      ),
      const SectionTitle('كل صلاة على حدة'),
      for (final k in _prayers) _prayerCard(v, k),
      const SectionTitle('قبل الأذان وقبل الإقامة'),
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          tone('صوت التنبيه قبل الأذان', s.preReminder > 0 ? 'قبل الأذان بـ${toAr(s.preReminder)} د' : 'متوقف، شغّله من الإعدادات', v.preSound, (x) => _set((a) => a.preSound = x), 'pre'),
          gap,
          tone('صوت التنبيه قبل الإقامة', s.iqamaAlert ? 'قبل الإقامة بدقيقتين' : 'متوقف، شغّله من الإعدادات', v.iqamaSound, (x) => _set((a) => a.iqamaSound = x), 'iqama'),
        ]),
      ),
      const SectionTitle('مع الأذان'),
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SwitchRow(label: 'دعاء ما بعد الأذان', sub: 'يظهر في إشعار الأذان لتقوله بعده', value: v.adhanDua, onChanged: (x) => _set((a) => a.adhanDua = x)),
        ]),
      ),
      AppCard(
        color: C.goldSoft,
        child: const Text(
          'آيفون لا يسمح لأي تطبيق أن يرفع الأذان كاملًا مع التنبيه، فيُسمَع أول نصف دقيقة منه. '
          'اضغط على تنبيه الأذان في خلال ٥ دقائق ليكمل الأذان في التطبيق من حيث توقف.\n'
          'الأذان يُسمع بصوت الرنين في الهاتف، ولا يُسمع لو زر الصامت مفعّل أو وضع التركيز شغّال (إلا لو سمحت لغَرْس في إعدادات التركيز).',
          style: TextStyle(fontSize: 13.5, height: 1.7),
        ),
      ),
    ]);
  }

  Widget _muezzinRow(String label, Muezzin? m, VoidCallback onTap, {String? same}) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(R.md),
        child: Row(children: [
          IconCircle(Icons.record_voice_over_rounded, size: 40),
          const SizedBox(width: S.md),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label, style: mutedStyle.copyWith(fontSize: 12)),
              Text(m?.nameAr ?? same ?? '', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5)),
            ]),
          ),
          if (m != null) PreviewButton(sound: Muezzins.previewRef(m), volume: a?.adhanVolume ?? -1, small: true),
          Icon(Icons.chevron_right_rounded, color: C.muted),
        ]),
      );

  Widget _prayerCard(AlertSounds v, String k) {
    final mode = v.modeFor(k);
    final own = v.prayerMuezzin[k] ?? '';
    final who = _m(v.muezzinFor(k));
    return AppCard(
      padding: const EdgeInsets.all(S.md),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          IconCircle(_icons[k]!, size: 38, color: mode == 'silent' ? C.muted : C.primary, bg: mode == 'silent' ? C.bg : C.primarySoft),
          const SizedBox(width: S.md),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(prayerNames[k]!, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
              Text(mode == 'silent' ? 'بلا أذان (الإشعار فقط)' : '${own.isEmpty ? '' : '⭐ '}${who.nameAr}', maxLines: 1, overflow: TextOverflow.ellipsis, style: mutedStyle.copyWith(fontSize: 12.5)),
            ]),
          ),
          TextButton(onPressed: () => _choose(k), child: Text(own.isEmpty ? 'مؤذن خاص' : 'غيّره')),
        ]),
        const SizedBox(height: S.xs),
        // iPhone sounds only the first half-minute anyway: the adhan, or the alert with no sound.
        onIOS
            ? ChipBar<String>(items: const [('full', '🕌 الأذان'), ('silent', '🔕 بلا صوت')], value: mode == 'silent' ? 'silent' : 'full', onChanged: (x) => _set((a) => a.adhanMode = {...a.adhanMode, k: x}), fill: C.bg)
            : ChipBar<String>(items: const [('full', '🕌 كاملًا'), ('short', '⏱ أوله فقط'), ('silent', '🔕 بلا صوت')], value: mode, onChanged: (x) => _set((a) => a.adhanMode = {...a.adhanMode, k: x}), fill: C.bg),
      ]),
    );
  }
}

/// «اختر المؤذن»: every recording in the catalogue — listen online first, download once, choose it for
/// all prayers, for Fajr or for one prayer ([target]: all | Fajr | Dhuhr…).
class MuezzinsScreen extends StatefulWidget {
  final String target;
  const MuezzinsScreen({super.key, this.target = 'all'});
  @override
  State<MuezzinsScreen> createState() => _MuezzinsScreenState();
}

class _MuezzinsScreenState extends State<MuezzinsScreen> {
  AlertSounds? a;
  List<Muezzin> list = const [];
  String q = '';
  String filter = 'all';
  String? err;

  @override
  void initState() {
    super.initState();
    _load();
    Muezzins.changed.addListener(_refresh);
    Adhan.previewError.addListener(_previewFailed);
  }

  @override
  void dispose() {
    Muezzins.changed.removeListener(_refresh);
    Adhan.previewError.removeListener(_previewFailed);
    Adhan.stopPreview();
    super.dispose();
  }

  void _refresh() => mounted ? setState(() {}) : null;

  void _previewFailed() {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تعذّر تشغيل التسجيل — تأكد من الاتصال بالإنترنت')));
  }

  Future<void> _load() async {
    final x = await AlertSounds.load();
    final m = await Muezzins.all();
    if (mounted) setState(() => (a = x, list = m));
  }

  String get _targetName => switch (widget.target) {
        'all' => 'لكل الصلوات',
        'Fajr' => 'لصلاة الفجر',
        _ => 'لصلاة ${prayerNames[widget.target] ?? ''}',
      };

  String _current() {
    final v = a!;
    return switch (widget.target) {
      'all' => v.muezzin,
      'Fajr' => v.prayerMuezzin['Fajr']?.isNotEmpty == true ? v.prayerMuezzin['Fajr']! : v.fajrMuezzin,
      _ => v.prayerMuezzin[widget.target] ?? '',
    };
  }

  Future<void> _select(Muezzin m) async {
    HapticFeedback.selectionClick();
    if (!Muezzins.has(m.id)) {
      final e = await Muezzins.download(m);
      if (e != null) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e)));
        return;
      }
    }
    final v = a!;
    switch (widget.target) {
      case 'all':
        v.muezzin = m.id;
      case 'Fajr':
        v.fajrMuezzin = m.id;
        v.prayerMuezzin = {...v.prayerMuezzin}..remove('Fajr');
      default:
        v.prayerMuezzin = {...v.prayerMuezzin, widget.target: m.id};
    }
    await v.save();
    Notify.sync();
    if (mounted) {
      setState(() {});
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${m.nameAr} — $_targetName')));
    }
  }

  Future<void> _clear() async {
    final v = a!;
    if (widget.target == 'Fajr') v.fajrMuezzin = '';
    v.prayerMuezzin = {...v.prayerMuezzin}..remove(widget.target);
    await v.save();
    Notify.sync();
    if (mounted) Navigator.of(context).maybePop();
  }

  static String _plain(String s) => s.replaceAll(RegExp('[ً-ْـ]'), '').replaceAll(RegExp('[أإآ]'), 'ا').replaceAll('ة', 'ه').replaceAll('ى', 'ي').toLowerCase();

  /// The filter chips, by where each muezzin calls the adhan (`region` in the catalogue).
  static const _regions = [
    ('haramain', 'الحرمان'),
    ('egypt', 'مصر'),
    ('gulf', 'الخليج'),
    ('sham', 'الأقصى والشام'),
    ('turkey', 'تركيا'),
    ('maghreb', 'المغرب العربي'),
    ('other', 'أخرى'),
  ];

  @override
  Widget build(BuildContext context) {
    final v = a;
    if (v == null) return const LoadingPage(title: 'اختر المؤذن');
    final cur = _current();
    final groups = {for (final m in list) m.region};
    final chips = <(String, String)>[
      ('all', 'الكل (${toAr(list.length)})'),
      ('have', 'المحمّلة'),
      if (!onIOS) ('fajr', 'معه أذان الفجر'),
      for (final (id, name) in _regions)
        if (groups.contains(id)) (id, name),
    ];
    final qq = _plain(q.trim());
    final shown = [
      for (final m in list)
        if ((filter == 'all' || (filter == 'have' ? Muezzins.has(m.id) : (filter == 'fajr' ? m.fajrUrl != null : m.region == filter))) && (qq.isEmpty || _plain('${m.nameAr} ${m.nameEn} ${m.place}').contains(qq))) m,
    ];
    return AppPage(title: 'اختر المؤذن', children: [
      AppCard(
        color: C.primarySoft,
        child: Row(children: [
          Icon(Icons.info_rounded, color: C.primary),
          const SizedBox(width: S.sm),
          Expanded(
            child: Text(
              'تختار $_targetName — استمع أولًا (يحتاج إنترنت)، وعند الاختيار يُحمَّل مرة واحدة ويعمل بعدها دون إنترنت.'
              '${onIOS ? ' ومع التنبيه يُسمَع أول نصف دقيقة من أذانه.' : ''}',
              style: const TextStyle(fontSize: 13, height: 1.6),
            ),
          ),
        ]),
      ),
      if (widget.target != 'all' && cur.isNotEmpty)
        AppButton(widget.target == 'Fajr' ? 'الفجر بنفس مؤذن كل الصلوات' : 'هذه الصلاة بنفس مؤذن كل الصلوات', outline: true, icon: Icons.undo_rounded, onPressed: _clear),
      TextField(
        onChanged: (x) => setState(() => q = x),
        decoration: InputDecoration(
          hintText: 'ابحث باسم المؤذن أو المسجد',
          prefixIcon: const Icon(Icons.search_rounded),
          filled: true,
          fillColor: C.card,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(R.lg), borderSide: BorderSide(color: C.border)),
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(R.lg), borderSide: BorderSide(color: C.border)),
        ),
      ),
      ChipBar<String>(items: chips, value: filter, onChanged: (x) => setState(() => filter = x), fill: C.card),
      if (shown.isEmpty) AppCard(child: Text('لا نتائج', textAlign: TextAlign.center, style: mutedStyle)),
      for (final m in shown) _card(m, cur),
      if (Muezzins.usedMb() > 0) Text('التسجيلات المحمّلة تأخذ ${toAr(Muezzins.usedMb().toStringAsFixed(1))} م.ب', textAlign: TextAlign.center, style: mutedStyle),
    ]);
  }

  Widget _card(Muezzin m, String cur) {
    final chosen = m.id == cur || (cur.isEmpty && widget.target == 'all' && m.bundled);
    final have = Muezzins.has(m.id);
    return ValueListenableBuilder<Map<String, double>>(
      valueListenable: Muezzins.progress,
      builder: (_, prog, _) {
        final p = prog[m.id];
        return AppCard(
          padding: const EdgeInsets.all(S.md),
          color: chosen ? C.doneTint : null,
          onTap: p != null ? null : () => _select(m),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              IconCircle(chosen ? Icons.check_rounded : Icons.mosque_rounded, size: 40, color: chosen ? Colors.white : C.primary, bg: chosen ? C.primaryFill : C.primarySoft),
              const SizedBox(width: S.md),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(m.nameAr, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5)),
                  Text(
                    [
                      if (m.place.isNotEmpty) m.place,
                      if (m.seconds > 0) '${toAr(m.seconds ~/ 60)}:${toAr(two(m.seconds % 60))} د',
                      if (m.fajrUrl != null && !onIOS) 'ومعه الفجر',
                      if (m.low) 'جودة منخفضة',
                      if (!m.bundled && m.bytes > 0) '${toAr((m.bytes / 1048576).toStringAsFixed(1))} م.ب',
                    ].join('، '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: mutedStyle.copyWith(fontSize: 12),
                  ),
                ]),
              ),
              PreviewButton(sound: Muezzins.previewRef(m), volume: a?.adhanVolume ?? -1, small: true),
              if (have && !m.bundled && !chosen)
                IconButton(
                  tooltip: 'احذف التسجيل',
                  icon: Icon(Icons.delete_outline_rounded, color: C.muted),
                  // He may still be chosen for another prayer: the plan falls back to the app's own adhan.
                  onPressed: () => Muezzins.delete(m.id).then((_) => Notify.sync()),
                ),
            ]),
            if (p != null) ...[
              const SizedBox(height: S.sm),
              LinearProgressIndicator(value: p == 0 ? null : p, borderRadius: BorderRadius.circular(4)),
              const SizedBox(height: 2),
              Text('يُحمَّل… ${toAr((p * 100).round())}٪', style: mutedStyle.copyWith(fontSize: 11.5)),
            ] else if (!m.bundled && m.sourcePage.isNotEmpty)
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: InkWell(
                  onTap: () => launchUrl(Uri.parse(m.sourcePage), mode: LaunchMode.externalApplication),
                  child: Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text('المصدر: ${m.source}${m.credit.isNotEmpty ? ' (${m.credit})' : ''}${m.licence.isNotEmpty ? ' · ${m.licence}' : ''}', style: TextStyle(color: C.sky, fontSize: 11.5)),
                  ),
                ),
              ),
          ]),
        );
      },
    );
  }
}
