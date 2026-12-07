import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../routes.dart';
import '../services/prayer.dart' show gregMonths;
import '../services/store.dart';
import '../services/tracker.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../widgets/motion.dart';
import '../widgets/share_card.dart';
import '../widgets/ui.dart';

/// «أعمالٌ يجري أجرها»: a guide to the deeds whose reward goes on after death, from three hadiths
/// (Muslim 1631; Ibn Majah 242, hasan by al-Albani; al-Bukhari 2320 / Muslim 1553). The hadith texts
/// are copied exactly, with their diacritics, from sunnah.com's Arabic text. Each deed is a card with
/// the hadiths it comes from, one or two practical ideas (the app's own wording, never presented as
/// hadith) and a link into the app where one fits. A private checklist «فعلتُه» is kept on the phone
/// in Store `lastingDeeds` {deedId: "YYYY-MM-DD" (the day it was ticked)}.
/// Same ids, keys and wording as the web app's app/lasting-deeds.tsx and src/lastingDeeds.ts.

class _Hadith {
  final String id, label, tag, narrator, text, source, grade;

  /// Long texts start collapsed behind «عرض المزيد» (the full text is always there).
  final bool long;
  const _Hadith(this.id, this.label, this.tag, this.narrator, this.text, this.source, this.grade, {this.long = false});
}

const _hadiths = [
  _Hadith(
    'muslim1631',
    'صحيح مسلم',
    'مسلم ١٦٣١',
    'عن أبي هريرة رضي الله عنه أن رسول الله ﷺ قال:',
    '«إِذَا مَاتَ الإِنْسَانُ انْقَطَعَ عَنْهُ عَمَلُهُ إِلاَّ مِنْ ثَلاَثَةٍ إِلاَّ مِنْ صَدَقَةٍ جَارِيَةٍ أَوْ عِلْمٍ يُنْتَفَعُ بِهِ أَوْ وَلَدٍ صَالِحٍ يَدْعُو لَهُ»',
    'رواه مسلم (١٦٣١)',
    'صحيح',
  ),
  _Hadith(
    'ibnmajah242',
    'سنن ابن ماجه',
    'ابن ماجه ٢٤٢',
    'عن أبي هريرة رضي الله عنه قال: قال رسول الله ﷺ:',
    '«إِنَّ مِمَّا يَلْحَقُ الْمُؤْمِنَ مِنْ عَمَلِهِ وَحَسَنَاتِهِ بَعْدَ مَوْتِهِ عِلْمًا عَلَّمَهُ وَنَشَرَهُ وَوَلَدًا صَالِحًا تَرَكَهُ وَمُصْحَفًا وَرَّثَهُ أَوْ مَسْجِدًا بَنَاهُ أَوْ بَيْتًا لاِبْنِ السَّبِيلِ بَنَاهُ أَوْ نَهْرًا أَجْرَاهُ أَوْ صَدَقَةً أَخْرَجَهَا مِنْ مَالِهِ فِي صِحَّتِهِ وَحَيَاتِهِ يَلْحَقُهُ مِنْ بَعْدِ مَوْتِهِ»',
    'رواه ابن ماجه (٢٤٢)، وحسّنه الألباني',
    'حسن',
    long: true,
  ),
  _Hadith(
    'bukhari2320',
    'متفق عليه',
    'البخاري ٢٣٢٠',
    'عن أنس رضي الله عنه قال: قال رسول الله ﷺ:',
    '«مَا مِنْ مُسْلِمٍ يَغْرِسُ غَرْسًا، أَوْ يَزْرَعُ زَرْعًا، فَيَأْكُلُ مِنْهُ طَيْرٌ أَوْ إِنْسَانٌ أَوْ بَهِيمَةٌ، إِلاَّ كَانَ لَهُ بِهِ صَدَقَةٌ»',
    'رواه البخاري (٢٣٢٠) ومسلم (١٥٥٣)',
    'صحيح',
  ),
];

class _Deed {
  final String id, title;
  final IconData icon;

  /// Ids of the hadiths in [_hadiths] this deed comes from.
  final List<String> from;

  /// Practical ideas, in the app's own words (not hadith).
  final List<String> ideas;

  /// Where in the app you can act on it (a path for routeFor), with a fallback path if it isn't there yet.
  final String? route, fallback, linkLabel;
  final IconData? linkIcon;
  const _Deed(this.id, this.title, this.icon, this.from, this.ideas, {this.route, this.fallback, this.linkLabel, this.linkIcon});
}

const _deeds = [
  _Deed(
    'sadaqa',
    'صدقة جارية',
    Icons.all_inclusive_rounded,
    ['muslim1631'],
    ['شارك ولو بسهم صغير مع غيرك في وقف يدوم نفعه: بئر أو مدرسة أو مستشفى.', 'دوّن صدقاتك في سجلّك الخاص ليبقى حافزًا لك على الاستمرار.'],
    route: '/sadaqat-log',
    linkLabel: 'سجلّ صدقاتي',
    linkIcon: Icons.volunteer_activism_rounded,
  ),
  _Deed(
    'ilm',
    'علم يُنتفع به',
    Icons.lightbulb_rounded,
    ['muslim1631', 'ibnmajah242'],
    ['علّم غيرك ما تعلّمته، ولو آية أو ذكرًا أو حكمًا من أحكام الصلاة.', 'انشر فائدة صحيحة موثّقة المصدر، ولا تنشر ما لم تتثبّت منه.'],
    route: '/learn',
    linkLabel: 'تعلّم وانشر',
    linkIcon: Icons.local_library_rounded,
  ),
  _Deed(
    'walad',
    'ولد صالح يدعو له',
    Icons.favorite_rounded,
    ['muslim1631', 'ibnmajah242'],
    ['ربِّ أولادك على الصلاة والقرآن، وعلّمهم الدعاء لوالديهم.', 'وكن أنت الولد الصالح: ادعُ لوالديك وأحبابك كل يوم.'],
    route: '/deceased',
    linkLabel: 'الدعاء لأحبابنا',
    linkIcon: Icons.favorite_border_rounded,
  ),
  _Deed(
    'mushaf',
    'مصحف تورّثه',
    Icons.menu_book_rounded,
    ['ibnmajah242'],
    ['اجعل في بيتك مصحفًا يقرأ فيه أهلك من بعدك، أو أهدِ مصحفًا لمسجد.', 'اقرأ وردك اليوم، وعلّم أهلك التلاوة.'],
    route: '/mushaf',
    linkLabel: 'افتح المصحف',
    linkIcon: Icons.auto_stories_rounded,
  ),
  _Deed(
    'masjid',
    'مسجد تبنيه',
    Icons.mosque_rounded,
    ['ibnmajah242'],
    ['شارك مع غيرك في بناء مسجد أو ترميمه أو فرشه، ولو بسهم صغير.', 'اعتنِ بمسجد حيّك: نظافته ومصاحفه وماء وضوئه.'],
    route: '/mosques',
    linkLabel: 'المساجد القريبة',
    linkIcon: Icons.location_on_rounded,
  ),
  _Deed(
    'sabil',
    'بيت لابن السبيل',
    Icons.cottage_rounded,
    ['ibnmajah242'],
    ['أكرم المسافر والغريب، وساهم في مأوى أو استراحة على طريق الناس.'],
  ),
  _Deed(
    'water',
    'سقيا الماء',
    Icons.water_drop_rounded,
    ['ibnmajah242'],
    ['ساهم في حفر بئر أو توصيل الماء لمن يحتاجه، أو ضع ماءً باردًا في طريق الناس.'],
  ),
  _Deed(
    'sihha',
    'صدقة في صحتك',
    Icons.redeem_rounded,
    ['ibnmajah242'],
    ['لا تؤجّل الخير إلى الوصية؛ تصدّق اليوم وأنت صحيح، ولو بالقليل.'],
    route: '/sadaqat-log',
    linkLabel: 'سجّل صدقتك',
    linkIcon: Icons.edit_note_rounded,
  ),
  _Deed(
    'ghars',
    'الغرس والزرع',
    Icons.park_rounded,
    ['bukhari2320'],
    ['ازرع شجرة مثمرة أو ظليلة في بيتك أو حيّك أو مدرستك، وتعاهدها بالسقي.'],
    route: '/garden',
    fallback: '/tasbih',
    linkLabel: 'غِراس الجنة',
    linkIcon: Icons.eco_rounded,
  ),
];

const _key = 'lastingDeeds';
final _dateRe = RegExp(r'^\d{4}-\d{2}-\d{2}$');

/// "2026-12-07" → «٧ ديسمبر» (with the year when it isn't this year).
String _dateLabel(String k) {
  final p = k.split('-').map(int.parse).toList();
  final now = DateTime.now();
  return '${toAr(p[2])} ${gregMonths[p[1] - 1]}${p[0] != now.year ? ' ${toAr(p[0])}' : ''}';
}

class LastingDeedsScreen extends StatefulWidget {
  const LastingDeedsScreen({super.key});
  @override
  State<LastingDeedsScreen> createState() => _LastingDeedsScreenState();
}

class _LastingDeedsScreenState extends State<LastingDeedsScreen> {
  static final _ids = {for (final d in _deeds) d.id};
  Map<String, String> done = {};
  final Set<String> open = {};
  bool loaded = false;
  int burst = 0;

  @override
  void initState() {
    super.initState();
    Store.get<Map>(_key, {}).then((v) {
      if (!mounted) return;
      setState(() {
        done = {
          for (final e in v.entries)
            if (_ids.contains('${e.key}') && _dateRe.hasMatch('${e.value}')) '${e.key}': '${e.value}',
        };
        loaded = true;
      });
    });
  }

  void _say(String m) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(m), duration: const Duration(milliseconds: 2200)));
  }

  Future<void> _toggle(String id) async {
    final next = {...done};
    final adding = !next.containsKey(id);
    if (adding) {
      next[id] = dateKey();
    } else {
      next.remove(id);
    }
    final all = adding && next.length == _deeds.length;
    all ? HapticFeedback.mediumImpact() : HapticFeedback.selectionClick();
    setState(() {
      done = next;
      if (all) burst++;
    });
    await Store.set(_key, next);
    if (adding) Tracker.markActive();
    if (adding && mounted) _say(all ? 'أتممت القائمة كلها، تقبّل الله منك' : 'تقبّل الله منك');
  }

  void _open(_Deed d) {
    // The garden is newer than this screen: until its route exists, fall back to [_Deed.fallback].
    final page = routeFor(d.route!) ?? (d.fallback == null ? null : routeFor(d.fallback!));
    if (page == null) {
      _say('هذه الصفحة غير متاحة بعد');
      return;
    }
    go(context, page);
  }

  void _share() {
    shareCard(
      context,
      ShareContent(
        label: 'أعمالٌ يجري أجرها',
        text: [for (final d in _deeds) d.title].join('\n'),
        source: 'من أحاديث رواها مسلم (١٦٣١)، وابن ماجه (٢٤٢) وحسّنه الألباني، والبخاري (٢٣٢٠)',
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!loaded) return const LoadingPage(title: 'أعمالٌ يجري أجرها');
    final total = _deeds.length, n = done.length;

    return AppPage(title: 'أعمالٌ يجري أجرها', children: [
      HeroBanner(
        kicker: 'ما يبقى لك بعد موتك',
        title: 'أعمالٌ يجري أجرها',
        subtitle: 'أعمال جاءت بها السنة يبقى أجرها بعد الموت، مع أفكار تبدأ بها اليوم',
        icon: Icons.park_rounded,
        child: Row(children: [
          Semantics(
            label: 'فعلتَ ${toAr(n)} من ${toAr(total)}',
            excludeSemantics: true,
            child: SizedBox(
              width: 56,
              height: 56,
              child: Stack(alignment: Alignment.center, clipBehavior: Clip.none, children: [
                SizedBox.expand(
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(end: n / total),
                    duration: const Duration(milliseconds: 700),
                    curve: Curves.easeOutCubic,
                    builder: (_, v, _) => CircularProgressIndicator(value: v, strokeWidth: 6, strokeCap: StrokeCap.round, color: C.goldOnDark, backgroundColor: Colors.white12),
                  ),
                ),
                Text(toAr(n), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 19, height: 1.1)),
                Celebration(trigger: burst, count: 16, spread: 90),
              ]),
            ),
          ),
          const SizedBox(width: S.md),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(
                'فعلتُ منها ${toAr(n)} من ${toAr(total)}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 15),
              ),
              Text(
                n == total ? 'أتممتها كلها، تقبّل الله منك' : 'قائمتك خاصة بك على هذا الجهاز',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: C.goldLight, fontSize: 12.5, fontWeight: FontWeight.w600),
              ),
            ]),
          ),
        ]),
      ),
      AppButton('شارك الدليل', icon: Icons.ios_share_rounded, outline: true, onPressed: _share),
      const SectionTitle('الأدلة من السنة'),
      for (final h in _hadiths)
        _HadithCard(
          h: h,
          open: open.contains(h.id),
          onToggle: () => setState(() => open.contains(h.id) ? open.remove(h.id) : open.add(h.id)),
        ),
      SectionTitle('الأعمال (${toAr(total)})'),
      for (final (i, d) in _deeds.indexed)
        _DeedCard(
          n: i + 1,
          d: d,
          date: done[d.id],
          onToggle: () => _toggle(d.id),
          onOpen: d.route == null ? null : () => _open(d),
        ),
      Text(
        'الأفكار تحت كل عمل اقتراحات من التطبيق للتيسير، وليست من نص الحديث. وقائمة «فعلتُه» لك وحدك، تُحفظ على هذا الجهاز فقط.',
        textAlign: TextAlign.center,
        style: mutedStyle.copyWith(fontSize: 12.5),
      ),
    ]);
  }
}

class _HadithCard extends StatelessWidget {
  final _Hadith h;
  final bool open;
  final VoidCallback onToggle;
  const _HadithCard({required this.h, required this.open, required this.onToggle});

  @override
  Widget build(BuildContext context) {
    final clipped = h.long && !open;
    return AppCard(
      padding: const EdgeInsets.fromLTRB(S.lg, S.sm, S.lg, S.md),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(Icons.format_quote_rounded, size: 20, color: C.gold),
          const SizedBox(width: 6),
          Expanded(child: Text(h.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5, color: C.text))),
          ShareCardButton(ShareContent(label: h.label, text: h.text, source: '${h.source} · ${h.grade}')),
        ]),
        Text(h.narrator, style: mutedStyle.copyWith(fontSize: 12.5)),
        AnimatedSize(
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: Text(
            h.text,
            maxLines: clipped ? 3 : null,
            overflow: clipped ? TextOverflow.fade : null,
            style: serifStyle.copyWith(fontSize: 19.5, height: 1.85),
          ),
        ),
        if (h.long)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              onPressed: onToggle,
              style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 4), visualDensity: VisualDensity.compact),
              icon: Icon(open ? Icons.expand_less_rounded : Icons.expand_more_rounded, size: 18, color: C.primary),
              label: Text(open ? 'عرض أقل' : 'عرض المزيد', maxLines: 1, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: C.primary)),
            ),
          ),
        const SizedBox(height: 4),
        Row(children: [
          Expanded(child: Text(h.source, maxLines: 1, overflow: TextOverflow.ellipsis, style: mutedStyle.copyWith(fontSize: 12))),
          const SizedBox(width: S.sm),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: S.sm, vertical: 1),
            decoration: BoxDecoration(color: C.primarySoft, borderRadius: BorderRadius.circular(99)),
            child: Text(h.grade, maxLines: 1, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12, color: C.primary)),
          ),
        ]),
      ]),
    );
  }
}

class _DeedCard extends StatelessWidget {
  final int n;
  final _Deed d;

  /// The day it was ticked, or null.
  final String? date;
  final VoidCallback onToggle;
  final VoidCallback? onOpen;
  const _DeedCard({required this.n, required this.d, required this.date, required this.onToggle, this.onOpen});

  @override
  Widget build(BuildContext context) {
    final on = date != null;
    final tags = [for (final id in d.from) _hadiths.firstWhere((h) => h.id == id).tag].join(' · ');
    return AppCard(
      color: on ? C.doneTint : null,
      padding: const EdgeInsets.all(S.md),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          IconCircle(d.icon, size: 44),
          const SizedBox(width: S.md),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${toAr(n)}. ${d.title}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: C.text)),
              Text('الدليل: $tags', maxLines: 1, overflow: TextOverflow.ellipsis, style: mutedStyle.copyWith(fontSize: 12)),
            ]),
          ),
        ]),
        const SizedBox(height: S.sm),
        for (final idea in d.ideas)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Padding(padding: const EdgeInsets.only(top: 4), child: Icon(Icons.tips_and_updates_rounded, size: 15, color: C.gold)),
              const SizedBox(width: 6),
              Expanded(child: Text(idea, style: TextStyle(fontSize: 13.5, height: 1.7, color: C.text))),
            ]),
          ),
        const SizedBox(height: 4),
        Wrap(spacing: S.sm, runSpacing: S.sm, alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, children: [
          _DoneToggle(on: on, date: date, onTap: onToggle),
          if (onOpen != null) _LinkPill(label: d.linkLabel!, icon: d.linkIcon!, onTap: onOpen!),
        ]),
      ]),
    );
  }
}

/// «فعلتُه»: tap to tick (saves today's date), tap again to untick.
class _DoneToggle extends StatelessWidget {
  final bool on;
  final String? date;
  final VoidCallback onTap;
  const _DoneToggle({required this.on, required this.date, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final text = on ? 'فعلتُه · ${_dateLabel(date!)}' : 'فعلتُه';
    return Semantics(
      button: true,
      checked: on,
      label: text,
      excludeSemantics: true,
      child: PressScale(
        onTap: onTap,
        scale: 0.94,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 240),
          padding: const EdgeInsets.symmetric(horizontal: S.md, vertical: 5),
          decoration: BoxDecoration(
            color: on ? C.primaryFill : Colors.transparent,
            border: Border.all(color: on ? C.primaryFill : C.border, width: 1.5),
            borderRadius: BorderRadius.circular(99),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 240),
              transitionBuilder: (c, a) => ScaleTransition(scale: CurvedAnimation(parent: a, curve: Curves.easeOutBack), child: c),
              child: on
                  ? const Icon(Icons.check_circle_rounded, key: ValueKey('on'), size: 18, color: Colors.white)
                  : Icon(Icons.radio_button_unchecked_rounded, key: const ValueKey('off'), size: 18, color: C.muted),
            ),
            const SizedBox(width: 5),
            Text(text, maxLines: 1, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5, color: on ? Colors.white : C.text)),
          ]),
        ),
      ),
    );
  }
}

class _LinkPill extends StatelessWidget {
  final String label;
  final IconData icon;
  final VoidCallback onTap;
  const _LinkPill({required this.label, required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: PressScale(
        onTap: onTap,
        scale: 0.94,
        child: Container(
          padding: const EdgeInsetsDirectional.only(start: S.md, end: 6, top: 5, bottom: 5),
          decoration: BoxDecoration(color: C.primarySoft, borderRadius: BorderRadius.circular(99)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 16, color: C.primary),
            const SizedBox(width: 5),
            Text(label, maxLines: 1, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5, color: C.primary)),
            // Mirrors in RTL, so it points left («next»).
            Icon(Icons.chevron_right_rounded, size: 18, color: C.primary),
          ]),
        ),
      ),
    );
  }
}
