import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../routes.dart';
import '../services/store.dart';
import '../services/tracker.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../widgets/motion.dart';
import '../widgets/ui.dart';
import 'azkar.dart' show AzkarReader;
import 'mushaf.dart';

/// «سنن النوم»: a nightly checklist of authentic bedtime sunnahs, each with a short proof and its
/// source. Ticks are kept per night in Store `sleepSunnah` {night: [ids]} for the last 60 nights; a
/// night is named after its evening and runs until 5 a.m., so ticking at 1 a.m. still counts for it.
/// A night with every sunnah ticked is «complete»; complete nights in a row make the streak.
/// Same keys and wording as the web app's app/sleep-sunnah.tsx.

class _Sunnah {
  final String id, title, evidence, source;
  final IconData icon;

  /// Mushaf page to open (Ayat al-Kursi 42, end of al-Baqarah 49, al-Mulk 562, the three Quls 604).
  final int? page;

  /// The words to say, when they are not already the title.
  final String? dua;
  const _Sunnah(this.id, this.title, this.icon, this.evidence, this.source, {this.page, this.dua});
}

const _items = [
  _Sunnah('wudu', 'الوضوء قبل النوم', Icons.water_drop_rounded, '«إذا أتيتَ مضجعك فتوضّأ وضوءك للصلاة»', 'متفق عليه'),
  _Sunnah('nafd', 'نفض الفراش', Icons.bed_rounded, '«إذا أوى أحدكم إلى فراشه فلينفض فراشه بداخلة إزاره»', 'متفق عليه'),
  _Sunnah('right', 'النوم على الشق الأيمن', Icons.airline_seat_flat_rounded, '«ثم اضطجع على شقك الأيمن»', 'متفق عليه'),
  _Sunnah('kursi', 'قراءة آية الكرسي', Icons.shield_rounded, '«لن يزال عليك من الله حافظ ولا يقربك شيطان حتى تصبح»', 'رواه البخاري من حديث أبي هريرة', page: 42),
  _Sunnah('baqara', 'آخر آيتين من سورة البقرة', Icons.menu_book_rounded, '«من قرأ بالآيتين من آخر سورة البقرة في ليلة كفتاه»', 'متفق عليه', page: 49),
  _Sunnah(
    'quls',
    'المعوّذات والنفث في الكفّين',
    Icons.back_hand_rounded,
    'كان ﷺ إذا أوى إلى فراشه جمع كفّيه فنفث فيهما وقرأ الإخلاص والفلق والناس، ثم مسح بهما ما استطاع من جسده، يفعل ذلك ثلاث مرات',
    'رواه البخاري من حديث عائشة',
    page: 604,
  ),
  _Sunnah('mulk', 'قراءة سورة الملك', Icons.auto_stories_rounded, '«سورة من القرآن ثلاثون آية شفعت لرجل حتى غُفر له»', 'رواه الترمذي وحسّنه', page: 562),
  _Sunnah('tasbih', 'التسبيح والتحميد والتكبير', Icons.blur_circular_rounded, 'سبحان الله ٣٣، والحمد لله ٣٣، والله أكبر ٣٤ عند أخذ المضجع؛ وصيّة النبي ﷺ لعليّ وفاطمة', 'متفق عليه'),
  _Sunnah('bismika', 'باسمك اللهم أموت وأحيا', Icons.bedtime_rounded, 'كان ﷺ يقولها إذا أخذ مضجعه من الليل', 'رواه البخاري'),
  _Sunnah(
    'aslamtu',
    'اللهم أسلمت نفسي إليك…',
    Icons.volunteer_activism_rounded,
    '«فإن متَّ من ليلتك فأنت على الفطرة، واجعلهنّ آخر ما تتكلم به»',
    'متفق عليه من حديث البراء',
    dua: '«اللَّهُمَّ أَسْلَمْتُ نَفْسِي إِلَيْكَ، وَفَوَّضْتُ أَمْرِي إِلَيْكَ، وَوَجَّهْتُ وَجْهِي إِلَيْكَ، وَأَلْجَأْتُ ظَهْرِي إِلَيْكَ، رَغْبَةً وَرَهْبَةً إِلَيْكَ، لاَ مَلْجَأَ وَلاَ مَنْجَا مِنْكَ إِلاَّ إِلَيْكَ، آمَنْتُ بِكِتَابِكَ الَّذِي أَنْزَلْتَ، وَبِنَبِيِّكَ الَّذِي أَرْسَلْتَ»',
  ),
];

const _key = 'sleepSunnah';
const _keep = 60;
const _nightsN = Noun('ليلة واحدة', 'ليلتين', 'ليالٍ', 'ليلة');

/// Short weekday names, indexed by DateTime.weekday % 7 (Sunday = 0).
const _shortDays = ['أحد', 'اثنين', 'ثلاثاء', 'أربعاء', 'خميس', 'جمعة', 'سبت'];

/// The night [t] belongs to (its evening's date): until 5 a.m. it is still the night before.
DateTime _nightOf(DateTime t) {
  final x = t.subtract(const Duration(hours: 5));
  return DateTime(x.year, x.month, x.day);
}

class SleepSunnahScreen extends StatefulWidget {
  const SleepSunnahScreen({super.key});
  @override
  State<SleepSunnahScreen> createState() => _SleepSunnahScreenState();
}

class _SleepSunnahScreenState extends State<SleepSunnahScreen> {
  static final _ids = {for (final s in _items) s.id};
  Map<String, List<String>> log = {};
  bool loaded = false;
  int burst = 0;

  @override
  void initState() {
    super.initState();
    Store.get<Map>(_key, {}).then((v) {
      if (!mounted) return;
      setState(() {
        log = {
          for (final e in v.entries)
            if (e.value is List) '${e.key}': [for (final x in e.value as List) '$x'],
        };
        loaded = true;
      });
    });
  }

  Set<String> _doneOn(String night) => {for (final x in log[night] ?? const <String>[]) if (_ids.contains(x)) x};
  bool _complete(String night) => _doneOn(night).length == _items.length;

  /// Complete nights in a row, ending tonight (or last night while tonight is still open).
  int get _streak {
    var d = _nightOf(DateTime.now());
    if (!_complete(dateKey(d))) d = DateTime(d.year, d.month, d.day - 1);
    var n = 0;
    while (n <= _keep && _complete(dateKey(d))) {
      n++;
      d = DateTime(d.year, d.month, d.day - 1);
    }
    return n;
  }

  Future<void> _toggle(String id) async {
    final night = dateKey(_nightOf(DateTime.now()));
    final set = _doneOn(night);
    final adding = set.add(id);
    if (!adding) set.remove(id);
    final next = {...log, night: [for (final s in _items) if (set.contains(s.id)) s.id]};
    final keys = next.keys.toList()..sort();
    for (final k in keys.take((keys.length - _keep).clamp(0, keys.length))) {
      next.remove(k);
    }
    final all = adding && set.length == _items.length;
    all ? HapticFeedback.mediumImpact() : HapticFeedback.selectionClick();
    setState(() {
      log = next;
      if (all) burst++;
    });
    await Store.set(_key, next);
    if (adding) Tracker.markActive();
    if (all && mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('أتممت سنن النوم الليلة، نم في حفظ الله'), duration: Duration(milliseconds: 2600)));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!loaded) return const LoadingPage(title: 'سنن النوم');
    final tonight = _nightOf(DateTime.now());
    final done = _doneOn(dateKey(tonight));
    final total = _items.length;
    final streak = _streak;
    final completeNights = log.keys.where(_complete).length;
    final week = [for (var i = 6; i >= 0; i--) DateTime(tonight.year, tonight.month, tonight.day - i)];

    return AppPage(title: 'سنن النوم', children: [
      // Night-blue banner: tonight's ring, a burst of stars when every sunnah is done, and the streak.
      Container(
        padding: const EdgeInsets.all(S.lg),
        decoration: BoxDecoration(
          gradient: const LinearGradient(begin: Alignment.topRight, end: Alignment.bottomLeft, colors: G.night),
          borderRadius: BorderRadius.circular(R.xl),
          boxShadow: raisedShadow,
        ),
        child: Row(children: [
          Semantics(
            label: 'الليلة: ${toAr(done.length)} من ${toAr(total)}',
            excludeSemantics: true,
            child: SizedBox(
              width: 92,
              height: 92,
              child: Stack(alignment: Alignment.center, clipBehavior: Clip.none, children: [
                SizedBox.expand(
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(end: done.length / total),
                    duration: const Duration(milliseconds: 700),
                    curve: Curves.easeOutCubic,
                    builder: (_, v, _) => CircularProgressIndicator(value: v, strokeWidth: 8, strokeCap: StrokeCap.round, color: C.goldOnDark, backgroundColor: Colors.white12),
                  ),
                ),
                Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(toAr(done.length), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 26, height: 1.1)),
                  Text('من ${toAr(total)}', style: const TextStyle(color: C.onPrimaryMuted, fontSize: 12)),
                ]),
                Celebration(trigger: burst, count: 16, spread: 90),
              ]),
            ),
          ),
          const SizedBox(width: S.lg),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: Text('سنن النوم', maxLines: 1, style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 20)),
              ),
              Text(
                done.length == total ? 'أتممت سنن النوم الليلة' : 'نم على السنة، واختم يومك بذكر الله',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: C.onPrimaryMuted, fontSize: 13.5),
              ),
              const SizedBox(height: 6),
              Row(children: [
                Icon(Icons.nightlight_round, color: streak > 0 ? C.goldLight : Colors.white38, size: 18),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    streak > 0 ? 'سلسلتك: ${arCount(streak, _nightsN)}' : 'أتمّ السنن الليلة لتبدأ سلسلتك',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13),
                  ),
                ),
              ]),
            ]),
          ),
        ]),
      ),
      AppButton('أذكار النوم', icon: Icons.bedtime_rounded, onPressed: () => go(context, const AzkarReader(id: 'sleep'))),
      const SectionTitle('سنن النوم الليلة'),
      for (final (i, s) in _items.indexed)
        _SunnahCard(
          n: i + 1,
          s: s,
          on: done.contains(s.id),
          onTap: () => _toggle(s.id),
          onOpen: s.page == null ? null : () => go(context, MushafScreen(page: s.page!)),
        ),
      // The last seven nights: a full moon for a complete night, an outline for a started one.
      AppCard(
        padding: const EdgeInsets.all(S.md),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(child: Text('لياليك هذا الأسبوع', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: C.text))),
            Text('مكتملة: ${toAr(completeNights)}', maxLines: 1, style: mutedStyle.copyWith(fontSize: 12.5, fontWeight: FontWeight.w700)),
          ]),
          const SizedBox(height: S.sm),
          Row(children: [
            for (final n in week)
              Expanded(child: _NightDot(night: n, isTonight: n == tonight, done: _doneOn(dateKey(n)).length, total: total)),
          ]),
        ]),
      ),
      Text('تتجدّد القائمة كل ليلة، وتمتد الليلة حتى الخامسة صباحًا. تُحفظ على هذا الجهاز فقط.', textAlign: TextAlign.center, style: mutedStyle.copyWith(fontSize: 12.5)),
    ]);
  }
}

class _NightDot extends StatelessWidget {
  final DateTime night;
  final bool isTonight;
  final int done, total;
  const _NightDot({required this.night, required this.isTonight, required this.done, required this.total});

  @override
  Widget build(BuildContext context) {
    final full = done >= total, name = isTonight ? 'الليلة' : _shortDays[night.weekday % 7];
    return Semantics(
      label: '$name: ${full ? 'مكتملة' : (done == 0 ? 'لم تبدأ' : '${toAr(done)} من ${toAr(total)}')}',
      excludeSemantics: true,
      child: Column(children: [
        SizedBox(
          height: 28,
          child: Center(
            child: full
                ? Pop(child: Icon(Icons.nightlight_round, size: 26, color: C.gold))
                : Icon(done > 0 ? Icons.nightlight_outlined : Icons.circle_outlined, size: done > 0 ? 24 : 14, color: done > 0 ? C.primary : C.border),
          ),
        ),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(name, maxLines: 1, style: mutedStyle.copyWith(fontSize: 11.5, height: 1.3, fontWeight: isTonight ? FontWeight.w800 : null, color: isTonight ? C.primary : null)),
        ),
      ]),
    );
  }
}

class _SunnahCard extends StatelessWidget {
  final int n;
  final _Sunnah s;
  final bool on;
  final VoidCallback onTap;
  final VoidCallback? onOpen;
  const _SunnahCard({required this.n, required this.s, required this.on, required this.onTap, this.onOpen});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      checked: on,
      label: s.title,
      child: PressScale(
        onTap: onTap,
        scale: 0.985,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 260),
          padding: const EdgeInsets.all(S.md),
          decoration: BoxDecoration(
            color: on ? C.doneTint : C.card,
            borderRadius: BorderRadius.circular(R.lg),
            border: Border.all(color: on ? C.primary : (C.dark ? C.border : Colors.transparent), width: on ? 1.5 : 1),
            boxShadow: C.dark ? null : cardShadow,
          ),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 260),
              width: 40,
              height: 40,
              decoration: BoxDecoration(color: on ? C.primaryFill : C.primarySoft, shape: BoxShape.circle),
              child: Icon(s.icon, size: 20, color: on ? Colors.white : C.primary),
            ),
            const SizedBox(width: S.md),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${toAr(n)}. ${s.title}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: C.text)),
                if (s.dua != null) ...[
                  const SizedBox(height: 4),
                  Text(s.dua!, style: serifStyle.copyWith(fontSize: 18, height: 1.9)),
                ],
                const SizedBox(height: 2),
                Text(s.evidence, style: TextStyle(fontSize: 13.5, height: 1.75, color: C.text)),
                Text(s.source, maxLines: 1, overflow: TextOverflow.ellipsis, style: mutedStyle.copyWith(fontSize: 12)),
                if (onOpen != null) ...[
                  const SizedBox(height: 6),
                  Semantics(
                    button: true,
                    label: 'افتح في المصحف',
                    excludeSemantics: true,
                    child: PressScale(
                      onTap: onOpen,
                      scale: 0.94,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: S.md, vertical: 4),
                        decoration: BoxDecoration(color: on ? C.card : C.primarySoft, borderRadius: BorderRadius.circular(99)),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          Icon(Icons.menu_book_rounded, size: 15, color: C.primary),
                          const SizedBox(width: 4),
                          Text('افتح في المصحف', maxLines: 1, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5, color: C.primary)),
                        ]),
                      ),
                    ),
                  ),
                ],
              ]),
            ),
            const SizedBox(width: S.sm),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 260),
              transitionBuilder: (c, a) => ScaleTransition(scale: CurvedAnimation(parent: a, curve: Curves.easeOutBack), child: c),
              child: on
                  ? Icon(Icons.check_circle_rounded, key: const ValueKey('on'), color: C.primary, size: 30)
                  : Icon(Icons.radio_button_unchecked_rounded, key: const ValueKey('off'), color: C.muted, size: 30),
            ),
          ]),
        ),
      ),
    );
  }
}
