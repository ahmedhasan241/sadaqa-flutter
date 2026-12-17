import 'package:material_ui/material_ui.dart';
import '../data/repo.dart';
import '../routes.dart';
import '../services/challenges.dart';
import '../services/notify.dart';
import '../services/prayer.dart' show weekdays;
import '../services/quran_tools.dart';
import '../services/store.dart';
import '../services/tracker.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../widgets/kids_ui.dart';
import '../widgets/ui.dart';
import '../util/days.dart';

Color tintOf(String? t) => switch (t) { 'gold' => C.gold, 'rose' => C.rose, 'sky' => C.sky, _ => C.primary };
Color softOf(String? t) => switch (t) { 'gold' => C.goldSoft, 'rose' => C.roseSoft, 'sky' => C.skySoft, _ => C.primarySoft };

/// «تحديات إيمانية»: small daily deeds to keep for a number of days.
class ChallengesScreen extends StatefulWidget {
  const ChallengesScreen({super.key});
  @override
  State<ChallengesScreen> createState() => _ChallengesScreenState();
}

class _ChallengesScreenState extends State<ChallengesScreen> {
  List all = [];
  Map store = {}, tracker = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final a = await Repo.challenges();
    final s = await Challenges.store();
    final t = await Tracker.all();
    if (mounted) setState(() => (all = a, store = s, tracker = t));
  }

  @override
  Widget build(BuildContext context) {
    final mine = all.where((c) => store.containsKey(c['id'])).toList();
    final others = all.where((c) => !store.containsKey(c['id'])).toList();
    Widget row(Map c) {
      final st = store[c['id']];
      final p = st != null ? Challenges.progress(c, st, tracker) : null;
      return AppCard(
        onTap: () async {
          await go(context, ChallengeScreen(ch: c));
          _load();
        },
        child: Row(children: [
          IconCircle(iconFor(c['icon']), color: tintOf(c['tint']), bg: softOf(c['tint'])),
          const SizedBox(width: S.md),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(c['title'], style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
              Text(
                p == null
                    ? c['goal']
                    : p.finished
                        ? '✓ أتممت التحدي'
                        : '${toAr(p.doneDays)} من ${arCount(c['target'], c['weekdays'] != null ? timesN : daysN)}${p.streak > 1 ? '، ${arCount(p.streak, daysN)} على التوالي' : ''}',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: mutedStyle,
              ),
              if (p != null) Padding(padding: const EdgeInsets.only(top: 4), child: LinearProgressIndicator(value: (p.doneDays / c['target']).clamp(0, 1).toDouble(), color: tintOf(c['tint']), backgroundColor: softOf(c['tint']), minHeight: 5, borderRadius: BorderRadius.circular(99))),
            ]),
          ),
          if (p == null) Column(children: [Text(toAr(c['target']), style: TextStyle(color: C.primary, fontWeight: FontWeight.w700, fontSize: 20)), Text(c['weekdays'] != null ? 'مرات' : 'أيام', style: mutedStyle)]),
        ]),
      );
    }

    return AppPage(title: 'تحديات إيمانية', children: [
      const HeroBanner(title: 'عملٌ قليل تداوم عليه', subtitle: '«أَحَبُّ الْأَعْمَالِ إِلَى اللَّهِ أَدْوَمُهَا وَإِنْ قَلَّ» متفق عليه', icon: Icons.emoji_events_rounded),
      if (mine.isNotEmpty) ...[const SectionTitle('تحدياتي'), for (final c in mine) row(c)],
      SectionTitle(mine.isEmpty ? 'اختر تحديك الأول' : 'تحديات أخرى'),
      for (final c in others) row(c),
    ]);
  }
}

class ChallengeScreen extends StatefulWidget {
  final Map ch;
  const ChallengeScreen({super.key, required this.ch});
  @override
  State<ChallengeScreen> createState() => _ChallengeScreenState();
}

class _ChallengeScreenState extends State<ChallengeScreen> {
  Map? st;
  Map tracker = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final s = await Challenges.store();
    final t = await Tracker.all();
    if (mounted) setState(() => (st = s[widget.ch['id']], tracker = t));
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.ch;
    final s = st;
    final p = s != null ? Challenges.progress(c, s, tracker) : null;
    final tint = tintOf(c['tint']);
    return AppPage(title: c['title'], children: [
      HeroBanner(title: c['title'], subtitle: c['goal'], icon: iconFor(c['icon']), stats: p == null ? [] : [(p.doneDays, 'من ${toAr(c['target'])}'), (p.streak, 'متتالية')]),
      if (c['virtue'] != null)
        Container(
          padding: const EdgeInsets.all(S.lg),
          decoration: BoxDecoration(color: C.paper, borderRadius: BorderRadius.circular(R.md), border: BorderDirectional(start: BorderSide(color: C.gold, width: 4))),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [Text(c['virtue']['text'], style: serifStyle.copyWith(fontSize: 19)), Text(c['virtue']['source'], style: mutedStyle.copyWith(color: C.gold))]),
        ),
      if (s == null)
        AppButton('ابدأ التحدي', color: tint, onPressed: () async {
          await Challenges.join(c['id']);
          await _load();
          Notify.sync();
        })
      else ...[
        if (p!.finished) const HeroBanner(colors: G.gold, title: 'مبارك! أتممت التحدي 🤍', subtitle: 'ثبّتك الله — جرّب تحديًا آخر'),
        if (!p.finished && !p.todayCounts) Text('اليوم ليس من أيام هذا التحدي — موعدك القادم في أيامه', textAlign: TextAlign.center, style: mutedStyle),
        if (c['count'] != null && p.todayCounts && !p.todayDone)
          Center(
            child: GestureDetector(
              onTap: () async {
                await Challenges.addToCounter(c);
                _load();
              },
              child: Container(
                width: 180,
                height: 180,
                alignment: Alignment.center,
                decoration: BoxDecoration(shape: BoxShape.circle, color: tint, boxShadow: raisedShadow),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(toAr(Challenges.counterToday(s)), style: const TextStyle(color: Colors.white, fontSize: 48, fontWeight: FontWeight.w700)),
                  Text('من ${toAr(c['count'])} — اضغط للعدّ', style: const TextStyle(color: C.onFillSoft)),
                ]),
              ),
            ),
          ),
        if (c['count'] == null && p.todayCounts)
          AppButton(p.todayDone ? '✓ أنجزته اليوم (اضغط للتراجع)' : 'أنجزته اليوم', color: p.todayDone ? C.gold : tint, onPressed: () async {
            await Challenges.setTodayDone(c, !p.todayDone);
            await _load();
            Notify.sync();
          }),
        if (c['href'] != null && routeFor(c['href']) != null) AppButton(c['hrefLabel'] ?? 'افتح', outline: true, onPressed: () => go(context, routeFor(c['href'])!)),
        const SectionTitle('أيامك'),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final (k, done) in p.days)
            Container(
              width: 36,
              height: 36,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: done ? tint : C.card, borderRadius: BorderRadius.circular(10), boxShadow: cardShadow),
              child: Text(toAr(int.parse(k.substring(8))), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: done ? Colors.white : C.muted)),
            ),
        ]),
        TextButton(
          onPressed: () async {
            await Challenges.leave(c['id']);
            await _load();
            Notify.sync();
          },
          child: Text('ترك التحدي', style: TextStyle(color: C.danger)),
        ),
      ],
    ]);
  }
}

/// «رحلتي»: streak, today's goals, and badges (same rules as RN `engage.ts`).
class JourneyScreen extends StatefulWidget {
  const JourneyScreen({super.key});
  @override
  State<JourneyScreen> createState() => _JourneyScreenState();
}

class _JourneyScreenState extends State<JourneyScreen> {
  Map<String, int>? stats;
  Map today = {'prayers': {}, 'habits': {}};
  List<DateTime> week = [];
  Set<String> active = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final days = List<String>.from(await Store.get<List>('activeDays', []));
    final t = await Tracker.all();
    final recs = t.values.map((r) => Map.from(r)).toList();
    int count(bool Function(Map r) f) => recs.where(f).length;
    bool h(Map r, String k) => (r['habits'] as Map?)?[k] == true;
    final ch = await Repo.challenges();
    final cs = await Challenges.store();
    final kh = await QuranTools.khatma();
    final best = _bestStreak(days);
    final act = await Tracker.activity();
    final s = {
      'activeDays': days.toSet().length,
      'streak': act.$1,
      'best': best,
      'fullPrayerDays': count((r) => ((r['prayers'] as Map?) ?? {}).values.where((v) => (v as num) > 0).length == 5),
      'prayerStreak': await Tracker.prayerStreak(),
      'azkarDays': count((r) => h(r, 'morningAzkar') && h(r, 'eveningAzkar')),
      'quranDays': count((r) => h(r, 'quran')),
      'sadaqaDays': count((r) => h(r, 'sadaqa')),
      'parentsDays': count((r) => h(r, 'parents')),
      'challengesDone': ch.where((c) => cs[c['id']] != null && Challenges.progress(c, cs[c['id']], t).finished).length,
      'savedNasiha': (await Store.get<List>('savedNasiha', [])).length,
      'favDuas': (await Store.get<List>('favDuas', [])).length,
      'khatmas': ((kh?['completed'] ?? 0) as num).toInt(),
      'quizCorrect': (await Store.get<num>('quizCorrect', 0)).toInt(),
    };
    final myDuas = (await Store.get<List>('myDuas', [])).whereType<Map>().toList();
    final muh = await Store.get<Map>('muhasaba', {});
    final jum = await Store.get<Map>('jumuah', {});
    Future<int> len(String k) async => (await Store.get<List>(k, [])).length;
    s.addAll({
      'duasMade': myDuas.fold<int>(0, (n, d) => n + ((d['count'] as num?)?.toInt() ?? 0)),
      'duasAnswered': myDuas.where((d) => d['answered'] != null).length,
      'muhasabaDays': muh.values.where((v) => v is Map && ((v['done'] as List?)?.isNotEmpty ?? false)).length,
      'fastDays': await len('fastLog'),
      'nawawi': await len('nawawiHifz'),
      'qudsi': await len('qudsiHifz'),
      // Fridays on which at least half of the Friday sunan were kept.
      'jumuahs': jum.values.where((v) => v is List && v.length >= 5).length,
      'storiesRead': await len('prophetsRead') + await len('sahabaRead') + await len('qStoriesRead'),
    });
    final rec = await Tracker.day(dateKey());
    if (mounted) setState(() => (stats = s, today = rec, active = days.toSet(), week = [for (var i = 6; i >= 0; i--) DateTime.now().subtract(Duration(days: i))]));
    // A badge earned since the last visit gets a little celebration (the first visit only records them).
    final earned = [for (final b in _badges(s)) if (b.$7 >= b.$8) b.$3];
    final seen = await Store.get<List?>('seenBadges', null);
    await Store.set('seenBadges', earned);
    final fresh = seen == null ? const <String>[] : earned.where((t) => !seen.contains(t)).toList();
    if (fresh.isNotEmpty && mounted) {
      await celebrate(context, title: fresh.length == 1 ? 'وسام جديد: ${fresh.first}' : 'أوسمة جديدة!', message: fresh.length == 1 ? 'ما شاء الله، تقبّل الله منك وزادك من فضله.' : fresh.join('، '), stars: fresh.length.clamp(1, 3), button: 'الحمد لله');
    }
  }

  int _bestStreak(List<String> days) {
    final sorted = days.toSet().toList()..sort();
    var best = 0, cur = 0;
    DateTime? prev;
    for (final k in sorted) {
      final d = DateTime.parse(k);
      cur = prev != null && daysBetween(prev, d) == 1 ? cur + 1 : 1;
      if (cur > best) best = cur;
      prev = d;
    }
    return best;
  }

  @override
  Widget build(BuildContext context) {
    final s = stats;
    if (s == null) return const LoadingPage();
    final prayed = ((today['prayers'] as Map?) ?? {}).values.where((v) => (v as num) > 0).length;
    final hb = (today['habits'] as Map?) ?? {};
    final goals = [
      ('الصلوات الخمس', Icons.schedule_rounded, prayed == 5, '/tracker', '${toAr(prayed)}/٥'),
      ('أذكار الصباح', Icons.wb_sunny_rounded, hb['morningAzkar'] == true, '/azkar/morning', null),
      ('أذكار المساء', Icons.nightlight_round, hb['eveningAzkar'] == true, '/azkar/evening', null),
      ('وردك من القرآن', Icons.menu_book_rounded, hb['quran'] == true, '/mushaf', null),
    ];
    final badges = _badges(s);
    final earned = badges.where((b) => b.$7 >= b.$8).length;
    return AppPage(title: 'رحلتي', children: [
      HeroBanner(
        colors: G.night,
        kicker: 'سلسلة أيامك',
        title: '${arCount(s['streak']!, daysN)} على التوالي',
        subtitle: 'أطول سلسلة: ${arCount(s['best']!, daysN)}، مجموع أيام الطاعة: ${toAr(s['activeDays']!)}',
        icon: Icons.local_fire_department_rounded,
        child: Row(children: [
          for (final d in week)
            Expanded(
              child: Column(children: [
                Container(
                  width: 30,
                  height: 30,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: active.contains(dateKey(d)) ? C.goldFill : Colors.white12),
                  child: Text(toAr(d.day), style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700)),
                ),
                Text(weekdays[d.weekday % 7].substring(0, 1), style: const TextStyle(color: C.onPrimaryMuted, fontSize: 11)),
              ]),
            ),
        ]),
      ),
      AppCard(
        child: Column(children: [
          Row(children: [
            const Expanded(child: Text('أهداف اليوم', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 17))),
            Text('${toAr(goals.where((g) => g.$3).length)}/٤', style: TextStyle(color: C.gold, fontWeight: FontWeight.w700, fontSize: 18)),
          ]),
          for (final g in goals)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(g.$2, color: g.$3 ? C.primary : C.muted),
              title: Text(g.$1, style: TextStyle(decoration: g.$3 ? TextDecoration.lineThrough : null)),
              trailing: g.$3 ? Icon(Icons.check_circle_rounded, color: C.primary) : Text(g.$5 ?? '‹', style: mutedStyle),
              onTap: () async {
                final r = routeFor(g.$4);
                if (r != null) await go(context, r);
                _load();
              },
            ),
        ]),
      ),
      SectionTitle('أوسمتي (${toAr(earned)} من ${toAr(badges.length)})'),
      for (final group in const [('steady', 'الثبات'), ('prayer', 'الصلاة'), ('quran', 'القرآن والذكر'), ('good', 'الخير والبر'), ('knowledge', 'العلم والهمّة')]) ...[
        Text(group.$2, style: TextStyle(fontWeight: FontWeight.w700, color: C.primary)),
        TileGrid([
          for (final b in badges.where((b) => b.$1 == group.$1))
            AppCard(
              padding: const EdgeInsets.all(S.sm),
              onTap: () => showDialog(
                context: context,
                builder: (_) => AlertDialog(title: Text(b.$3), content: Text('${b.$4}\n\nكيف تحصل عليه: ${b.$5}\n\nتقدّمك: ${toAr(b.$7.clamp(0, b.$8))}/${toAr(b.$8)}')),
              ),
              child: Column(children: [
                Icon(b.$6, size: 34, color: b.$7 >= b.$8 ? (b.$2 == 'gold' ? C.gold : b.$2 == 'silver' ? C.sky : C.rose) : C.border),
                Text(b.$3, textAlign: TextAlign.center, maxLines: 2, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: b.$7 >= b.$8 ? C.text : C.muted)),
                if (b.$7 < b.$8) LinearProgressIndicator(value: (b.$7 / b.$8).clamp(0, 1).toDouble(), minHeight: 3, color: C.gold, backgroundColor: C.goldSoft),
              ]),
            ),
        ]),
      ],
    ]);
  }

  // (group, tier, title, detail, how, icon, value, target)
  List<(String, String, String, String, String, IconData, int, int)> _badges(Map<String, int> s) => [
        ('steady', 'bronze', 'أول خطوة', 'أول يوم طاعة في التطبيق', 'سجّل صلاة، أو أتمّ أذكارًا، أو اقرأ صفحة من المصحف.', Icons.directions_walk_rounded, s['activeDays']!, 1),
        ('steady', 'bronze', 'ثلاثة أيام متتالية', 'داوم ثلاثة أيام دون انقطاع', 'افعل عملًا صالحًا واحدًا على الأقل كل يوم في التطبيق.', Icons.local_fire_department_rounded, s['best']!, 3),
        ('steady', 'silver', 'أسبوع الثبات', 'سبعة أيام متتالية', 'حافظ على سلسلة أيامك سبعة أيام؛ يصلك تذكير مساءً إن لم تسجّل شيئًا.', Icons.local_fire_department_rounded, s['best']!, 7),
        ('steady', 'gold', 'شهر الثبات', 'ثلاثون يومًا متتالية', '«أحب الأعمال إلى الله أدومها وإن قل» — عمل يسير كل يوم لمدة شهر.', Icons.emoji_events_rounded, s['best']!, 30),
        ('prayer', 'bronze', 'يوم كامل', 'سجّلت الصلوات الخمس في يوم', 'اضغط على كل صلاة في بطاقة المواقيت بعد أدائها.', Icons.schedule_rounded, s['fullPrayerDays']!, 1),
        ('prayer', 'gold', 'محافظ على الصلاة', 'الصلوات الخمس سبعة أيام متتالية', 'سجّل الصلوات الخمس سبعة أيام متتالية.', Icons.shield_rounded, s['prayerStreak']!, 7),
        ('quran', 'silver', 'حصن الأذكار', 'أذكار الصباح والمساء في ٧ أيام', 'أتمّ أذكار الصباح وأذكار المساء في سبعة أيام.', Icons.auto_awesome_rounded, s['azkarDays']!, 7),
        ('quran', 'gold', 'صاحب الورد', 'ورد القرآن في ٣٠ يومًا', 'علّم «ورد القرآن» في متابعة العبادات أو ابدأ تحدي «صفحة كل يوم».', Icons.menu_book_rounded, s['quranDays']!, 30),
        ('quran', 'gold', 'ختمة كاملة', 'أتممت ختمة القرآن', 'ابدأ ختمة من صفحة «ختمة القرآن» وأتمّها.', Icons.workspace_premium_rounded, s['khatmas']!, 1),
        ('good', 'silver', 'يد معطاءة', 'صدقة في ٧ أيام', 'تصدّق ولو بالقليل وعلّمها في متابعة العبادات.', Icons.card_giftcard_rounded, s['sadaqaDays']!, 7),
        ('good', 'silver', 'بارّ بوالديه', 'بر الوالدين وصلة الرحم في ٧ أيام', 'اتصل بوالديك أو أرحامك أو اخدمهم، وعلّمها في المتابعة.', Icons.people_alt_rounded, s['parentsDays']!, 7),
        ('knowledge', 'bronze', 'أول تحدٍّ', 'أتممت تحديًا إيمانيًا', 'اختر تحديًا من «تحديات إيمانية» وأتمّه.', Icons.emoji_events_rounded, s['challengesDone']!, 1),
        ('knowledge', 'gold', 'صاحب همّة', 'أتممت ثلاثة تحديات', 'أتمّ ثلاثة تحديات إيمانية مختلفة.', Icons.military_tech_rounded, s['challengesDone']!, 3),
        ('knowledge', 'bronze', 'جامع الحكمة', 'حفظت ٥ نصائح', 'احفظ النصائح التي تؤثر فيك من «مواعظ ونصائح».', Icons.lightbulb_rounded, s['savedNasiha']!, 5),
        ('knowledge', 'silver', 'طالب علم', '١٠ إجابات صحيحة في المسابقة', 'أجب عن «سؤال اليوم» والجولات في المسابقة.', Icons.school_rounded, s['quizCorrect']!, 10),
        ('knowledge', 'gold', 'فقيه صغير', '٥٠ إجابة صحيحة', 'واصل جولات المسابقة في كل الأبواب.', Icons.local_library_rounded, s['quizCorrect']!, 50),
        ('steady', 'silver', 'محاسبة النفس', '٧ ليالٍ من محاسبة النفس', 'راجع يومك قبل النوم في «محاسبة النفس».', Icons.fact_check_rounded, s['muhasabaDays']!, 7),
        ('good', 'bronze', 'داعٍ لا يملّ', 'دعوت ٤٠ مرة من «دعواتي»', 'اكتب دعواتك في «دعواتي» واضغط «دعوت بها» كلما دعوت بها.', Icons.back_hand_rounded, s['duasMade']!, 40),
        ('good', 'gold', 'استجاب الله لي', 'علّمت دعوةً استُجيبت', 'حين يستجيب الله دعوة من «دعواتي» علّمها «استُجيبت» واحمده عليها.', Icons.verified_rounded, s['duasAnswered']!, 1),
        ('good', 'silver', 'صائم متطوّع', '١٠ أيام من صيام التطوع', 'سجّل صيامك في «صيام التطوع».', Icons.nights_stay_rounded, s['fastDays']!, 10),
        ('knowledge', 'silver', 'قارئ القصص', '٣٠ قصة من قصص الأنبياء والصحابة والقرآن', 'اقرأ القصص كاملة في «قصص الأنبياء» و«قصص الصحابة» و«قصص القرآن».', Icons.auto_stories_rounded, s['storiesRead']!, 30),
        ('knowledge', 'silver', 'عشرة من الأربعين', 'حفظت ١٠ أحاديث من الأربعين النووية', 'احفظ الأحاديث وعلّمها «حفظته» في «الأربعون النووية».', Icons.format_list_numbered_rtl_rounded, s['nawawi']!, 10),
        ('knowledge', 'gold', 'حافظ الأربعين', 'حفظت الأربعين النووية كلها', 'أتمّ حفظ الأحاديث الاثنين والأربعين.', Icons.workspace_premium_rounded, s['nawawi']!, 42),
        ('knowledge', 'silver', 'قال الله تعالى', 'حفظت ١٠ من الأحاديث القدسية', 'احفظها وعلّمها «حفظته» في «الأحاديث القدسية».', Icons.auto_awesome_rounded, s['qudsi']!, 10),
        ('good', 'silver', 'مُعظِّم الجمعة', '٤ جُمَع طبّقت فيها نصف سننها', 'علّم ما فعلته من سنن الجمعة في «سنن يوم الجمعة»: الغسل والتبكير والكهف والصلاة على النبي ﷺ…', Icons.mosque_rounded, s['jumuahs']!, 4),
        ('quran', 'bronze', 'أدعيتي', '١٠ أدعية في المفضلة', 'اضغط النجمة بجانب الأدعية التي تحبها في حصن المسلم.', Icons.star_rounded, s['favDuas']!, 10),
      ];
}
