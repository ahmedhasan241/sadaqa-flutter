import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../routes.dart';
import '../services/store.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../widgets/ui.dart';

/// «دعواتي»: the user's own list of du'as — what they keep asking Allah for, for themselves and
/// for others. Each du'a counts how often it was made, and can be marked «استُجيبت» with the date,
/// so the list becomes a record of Allah's answers. Saved on the phone only (Store `myDuas`).
class MyDuasScreen extends StatefulWidget {
  const MyDuasScreen({super.key});
  @override
  State<MyDuasScreen> createState() => _MyDuasScreenState();
}

/// Who or what a du'a is for.
const duaKinds = <(String, String, IconData)>[
  ('self', 'لنفسي', Icons.person_rounded),
  ('parents', 'لوالديّ', Icons.favorite_rounded),
  ('family', 'لأهلي وذريتي', Icons.home_rounded),
  ('sick', 'للمرضى', Icons.healing_rounded),
  ('dead', 'للأموات', Icons.spa_rounded),
  ('ummah', 'للمسلمين', Icons.public_rounded),
  ('need', 'حاجة وأمنية', Icons.star_rounded),
];

(String, String, IconData) kindOf(String? id) => duaKinds.firstWhere((k) => k.$1 == id, orElse: () => duaKinds.first);

/// Comprehensive du'as from the Qur'an and the Sunnah, offered as ready-made entries.
/// Hadith texts and numbers checked against the Arabic editions; ayat copied from the mushaf data.
const duaIdeas = <(String, String, String)>[
  ('self', 'رَبَّنَآ ءَاتِنَا فِى ٱلدُّنْيَا حَسَنَةًۭ وَفِى ٱلْءَاخِرَةِ حَسَنَةًۭ وَقِنَا عَذَابَ ٱلنَّارِ', 'البقرة: ٢٠١ — وكان أكثر دعاء النبي ﷺ، رواه البخاري (6389)'),
  ('self', 'اللَّهُمَّ إِنِّي أَسْأَلُكَ الْهُدَى وَالتُّقَى وَالْعَفَافَ وَالْغِنَى', 'رواه مسلم (2721)'),
  ('self', 'يَا مُقَلِّبَ الْقُلُوبِ ثَبِّتْ قَلْبِي عَلَى دِينِكَ', 'رواه الترمذي (2140) وصححه الألباني'),
  ('self', 'اللَّهُمَّ أَصْلِحْ لِي دِينِيَ الَّذِي هُوَ عِصْمَةُ أَمْرِي، وَأَصْلِحْ لِي دُنْيَايَ الَّتِي فِيهَا مَعَاشِي، وَأَصْلِحْ لِي آخِرَتِي الَّتِي فِيهَا مَعَادِي، وَاجْعَلِ الْحَيَاةَ زِيَادَةً لِي فِي كُلِّ خَيْرٍ، وَاجْعَلِ الْمَوْتَ رَاحَةً لِي مِنْ كُلِّ شَرٍّ', 'رواه مسلم (2720)'),
  ('self', 'اللَّهُمَّ إِنَّكَ عَفُوٌّ تُحِبُّ الْعَفْوَ فَاعْفُ عَنِّي', 'رواه الترمذي (3513) وصححه الألباني'),
  ('self', 'اللَّهُمَّ انْفَعْنِي بِمَا عَلَّمْتَنِي، وَعَلِّمْنِي مَا يَنْفَعُنِي، وَزِدْنِي عِلْمًا', 'رواه الترمذي (3599) وصححه الألباني'),
  ('parents', 'رَّبِّ ٱرْحَمْهُمَا كَمَا رَبَّيَانِى صَغِيرًۭا', 'الإسراء: ٢٤'),
  ('parents', 'رَبَّنَا ٱغْفِرْ لِى وَلِوَٰلِدَىَّ وَلِلْمُؤْمِنِينَ يَوْمَ يَقُومُ ٱلْحِسَابُ', 'إبراهيم: ٤١'),
  ('family', 'رَبَّنَا هَبْ لَنَا مِنْ أَزْوَٰجِنَا وَذُرِّيَّٰتِنَا قُرَّةَ أَعْيُنٍۢ وَٱجْعَلْنَا لِلْمُتَّقِينَ إِمَامًا', 'الفرقان: ٧٤'),
  ('family', 'رَبِّ ٱجْعَلْنِى مُقِيمَ ٱلصَّلَوٰةِ وَمِن ذُرِّيَّتِى ۚ رَبَّنَا وَتَقَبَّلْ دُعَآءِ', 'إبراهيم: ٤٠'),
  ('sick', 'اللَّهُمَّ رَبَّ النَّاسِ، أَذْهِبِ الْبَاسَ، اشْفِهِ وَأَنْتَ الشَّافِي، لَا شَافِيَ إِلَّا أَنْتَ، شِفَاءً لَا يُغَادِرُ سَقَمًا', 'رواه البخاري (5743)'),
  ('sick', 'أَسْأَلُ اللَّهَ الْعَظِيمَ رَبَّ الْعَرْشِ الْعَظِيمِ أَنْ يَشْفِيَكَ (سبع مرات)', 'رواه أبو داود (3106) والترمذي (2083) وصححه الألباني'),
  ('dead', 'اللَّهُمَّ اغْفِرْ لَهُ وَارْحَمْهُ، وَعَافِهِ وَاعْفُ عَنْهُ، وَأَكْرِمْ نُزُلَهُ، وَوَسِّعْ مُدْخَلَهُ', 'رواه مسلم (963)'),
  ('ummah', 'رَبَّنَا ٱغْفِرْ لَنَا وَلِإِخْوَٰنِنَا ٱلَّذِينَ سَبَقُونَا بِٱلْإِيمَٰنِ وَلَا تَجْعَلْ فِى قُلُوبِنَا غِلًّۭا لِّلَّذِينَ ءَامَنُوا۟ رَبَّنَآ إِنَّكَ رَءُوفٌۭ رَّحِيمٌ', 'الحشر: ١٠'),
  ('need', 'اللَّهُمَّ إِنِّي أَعُوذُ بِكَ مِنَ الْهَمِّ وَالْحَزَنِ، وَالْعَجْزِ وَالْكَسَلِ، وَالْبُخْلِ وَالْجُبْنِ، وَضَلَعِ الدَّيْنِ، وَغَلَبَةِ الرِّجَالِ', 'رواه البخاري (6369)'),
  ('need', 'اللَّهُمَّ اكْفِنِي بِحَلَالِكَ عَنْ حَرَامِكَ، وَأَغْنِنِي بِفَضْلِكَ عَمَّنْ سِوَاكَ', 'رواه الترمذي (3563) وحسّنه الألباني'),
];

class _MyDuasScreenState extends State<MyDuasScreen> {
  List<Map<String, dynamic>> duas = [];
  bool loaded = false;
  String tab = 'open';
  String kind = 'all';

  @override
  void initState() {
    super.initState();
    Store.get<List>('myDuas', const []).then((v) {
      if (!mounted) return;
      setState(() {
        duas = [for (final d in v) Map<String, dynamic>.from(d as Map)];
        loaded = true;
      });
    });
  }

  Future<void> _save() => Store.set('myDuas', duas);

  int _days(String? from, [String? to]) {
    if (from == null) return 0;
    final a = DateTime.tryParse(from), b = to == null ? DateTime.now() : DateTime.tryParse(to);
    if (a == null || b == null) return 0;
    return DateTime(b.year, b.month, b.day).difference(DateTime(a.year, a.month, a.day)).inDays;
  }

  void _prayed(Map<String, dynamic> d) {
    HapticFeedback.lightImpact();
    setState(() {
      d['count'] = ((d['count'] as num?) ?? 0) + 1;
      d['last'] = dateKey();
    });
    _save();
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('آمين… تقبّل الله دعاءك 🤲'), duration: Duration(seconds: 2)));
  }

  void _answered(Map<String, dynamic> d, bool yes) {
    if (yes) HapticFeedback.mediumImpact();
    setState(() => yes ? d['answered'] = dateKey() : d.remove('answered'));
    _save();
    if (yes) {
      showDialog(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('الحمد لله الذي بنعمته تتم الصالحات', textAlign: TextAlign.center),
          content: Text(
            'سجّلناها في «استُجيبت». من شُكر النعمة أن تحمد الله عليها وتُحدّث بها: ﴿وَأَمَّا بِنِعْمَةِ رَبِّكَ فَحَدِّثْ﴾',
            textAlign: TextAlign.center,
            style: bodyStyle.copyWith(color: C.text),
          ),
          actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('الحمد لله'))],
        ),
      );
    }
  }

  Future<void> _edit([Map<String, dynamic>? d, (String, String, String)? idea]) async {
    final text = TextEditingController(text: d?['text'] ?? idea?.$2 ?? '');
    final who = TextEditingController(text: d?['who'] ?? '');
    var k = (d?['kind'] ?? idea?.$1 ?? (kind == 'all' ? 'self' : kind)).toString();
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => Padding(
          padding: EdgeInsets.fromLTRB(S.lg, 0, S.lg, MediaQuery.of(c).viewInsets.bottom + S.lg),
          child: SingleChildScrollView(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
              Text(d == null ? 'دعوة جديدة' : 'تعديل الدعوة', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18, color: C.primary)),
              const SizedBox(height: S.md),
              TextField(
                controller: text,
                autofocus: d == null && idea == null,
                minLines: 3,
                maxLines: 8,
                decoration: const InputDecoration(hintText: 'اكتب ما تريد أن تسأل الله إياه…'),
              ),
              const SizedBox(height: S.md),
              Text('لمن هذه الدعوة؟', style: mutedStyle),
              const SizedBox(height: 6),
              Wrap(spacing: 6, runSpacing: 6, children: [
                for (final x in duaKinds)
                  ChoiceChip(
                    avatar: Icon(x.$3, size: 16, color: k == x.$1 ? Colors.white : C.primary),
                    label: Text(x.$2),
                    selected: k == x.$1,
                    selectedColor: C.primaryFill,
                    labelStyle: TextStyle(color: k == x.$1 ? Colors.white : C.text, fontWeight: FontWeight.w600),
                    showCheckmark: false,
                    onSelected: (_) => set(() => k = x.$1),
                  ),
              ]),
              const SizedBox(height: S.md),
              TextField(controller: who, decoration: const InputDecoration(hintText: 'اسم من تدعو له (اختياري)', prefixIcon: Icon(Icons.person_outline_rounded))),
              const SizedBox(height: S.lg),
              AppButton('حفظ', icon: Icons.check_rounded, onPressed: () => Navigator.pop(c, true)),
            ]),
          ),
        ),
      ),
    );
    final t = text.text.trim();
    if (saved != true || t.isEmpty) return;
    setState(() {
      if (d == null) {
        duas.insert(0, {
          'id': DateTime.now().microsecondsSinceEpoch.toString(),
          'text': t,
          'kind': k,
          if (who.text.trim().isNotEmpty) 'who': who.text.trim(),
          if (idea != null) 'source': idea.$3,
          'created': dateKey(),
          'count': 0,
        });
        tab = 'open';
      } else {
        d['text'] = t;
        d['kind'] = k;
        who.text.trim().isEmpty ? d.remove('who') : d['who'] = who.text.trim();
      }
    });
    _save();
  }

  Future<void> _delete(Map<String, dynamic> d) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('حذف الدعوة؟'),
        content: const Text('ستُحذف من قائمتك نهائيًا.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: Text('حذف', style: TextStyle(color: C.danger))),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => duas.remove(d));
    _save();
  }

  @override
  Widget build(BuildContext context) {
    if (!loaded) return const LoadingPage(title: 'دعواتي');
    final open = duas.where((d) => d['answered'] == null).toList();
    final answered = duas.where((d) => d['answered'] != null).toList()..sort((a, b) => '${b['answered']}'.compareTo('${a['answered']}'));
    final today = duas.where((d) => d['last'] == dateKey()).length;
    final list = (tab == 'open' ? open : answered).where((d) => kind == 'all' || d['kind'] == kind).toList();
    final kindsHere = {for (final d in (tab == 'open' ? open : answered)) d['kind']};
    final ideas = duaIdeas.where((i) => !duas.any((d) => d['text'] == i.$2)).toList();

    return AppPage(
      title: 'دعواتي',
      actions: [IconButton(tooltip: 'دعوة جديدة', icon: const Icon(Icons.add_rounded), onPressed: _edit)],
      children: [
        HeroBanner(
          kicker: '﴿وَقَالَ رَبُّكُمُ ٱدْعُونِىٓ أَسْتَجِبْ لَكُمْ﴾',
          title: 'دعواتي',
          subtitle: 'اكتب ما تسأل الله إياه لك ولمن تحب، وادعُ به في مواطن الإجابة، وسجّل ما استجاب الله لك.',
          icon: Icons.volunteer_activism_rounded,
          colors: G.dusk,
          stats: [(open.length, 'أدعو بها'), (answered.length, 'استُجيبت'), (today, 'دعوت بها اليوم')],
          child: Row(children: [
            Expanded(
              child: FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: C.primaryDark, minimumSize: const Size.fromHeight(42)),
                onPressed: _edit,
                icon: const Icon(Icons.add_rounded),
                label: const Text('دعوة جديدة', style: TextStyle(fontWeight: FontWeight.w800)),
              ),
            ),
            if (open.isNotEmpty) ...[
              const SizedBox(width: S.sm),
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: const BorderSide(color: Colors.white54), minimumSize: const Size.fromHeight(42)),
                  onPressed: () async {
                    await go(context, _PraySession(duas: open, onPrayed: (d) {
                      d['count'] = ((d['count'] as num?) ?? 0) + 1;
                      d['last'] = dateKey();
                      _save();
                    }));
                    if (mounted) setState(() {});
                  },
                  icon: const Icon(Icons.play_arrow_rounded),
                  label: const Text('جلسة دعاء', style: TextStyle(fontWeight: FontWeight.w800)),
                ),
              ),
            ],
          ]),
        ),
        _TimeHint(onMore: () => go(context, routeFor('/dua-guide')!)),
        ChipBar<String>(
          items: [('open', 'أدعو بها (${toAr(open.length)})'), ('answered', 'استُجيبت (${toAr(answered.length)})')],
          value: tab,
          onChanged: (v) => setState(() {
            tab = v;
            kind = 'all';
          }),
        ),
        if (kindsHere.length > 1)
          ChipBar<String>(
            items: [('all', 'الكل'), for (final k in duaKinds) if (kindsHere.contains(k.$1)) (k.$1, k.$2)],
            value: kind,
            onChanged: (v) => setState(() => kind = v),
            fill: C.paper,
          ),
        if (list.isEmpty)
          _Empty(answeredTab: tab == 'answered', onAdd: _edit)
        else
          for (final d in list)
            _DuaCard(
              d: d,
              days: _days(d['created'], d['answered']),
              onPrayed: () => _prayed(d),
              onAnswered: (v) => _answered(d, v),
              onEdit: () => _edit(d),
              onDelete: () => _delete(d),
            ),
        if (tab == 'open' && ideas.isNotEmpty) ...[
          const SectionTitle('من جوامع الدعاء — أضفها لقائمتك'),
          for (final i in ideas.take(duas.isEmpty ? 8 : 4))
            AppCard(
              padding: const EdgeInsets.fromLTRB(S.md, S.md, S.sm, S.md),
              child: Row(children: [
                IconCircle(kindOf(i.$1).$3, size: 36, bg: C.goldSoft, color: C.gold),
                const SizedBox(width: S.sm),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(i.$2, style: isAyahText(i.$2) ? quranStyle.copyWith(fontSize: 17.5, height: 2) : serifStyle.copyWith(fontSize: 17, height: 1.8)),
                    Text(i.$3, style: mutedStyle.copyWith(fontSize: 11.5)),
                  ]),
                ),
                IconButton(
                  tooltip: 'أضف إلى دعواتي',
                  icon: Icon(Icons.add_circle_rounded, color: C.primary, size: 30),
                  onPressed: () => _edit(null, i),
                ),
              ]),
            ),
        ],
        AppCard(
          color: C.goldSoft,
          padding: const EdgeInsets.all(S.md),
          child: Text.rich(TextSpan(style: const TextStyle(fontSize: 13.5, height: 1.8), children: [
            TextSpan(text: 'لا تستعجل: ', style: TextStyle(fontWeight: FontWeight.w800, color: C.gold)),
            const TextSpan(text: '«يُسْتَجَابُ لِأَحَدِكُمْ مَا لَمْ يَعْجَلْ، يَقُولُ: دَعَوْتُ فَلَمْ يُسْتَجَبْ لِي» '),
            TextSpan(text: 'متفق عليه: البخاري (6340) ومسلم (2735)', style: mutedStyle.copyWith(fontSize: 11.5)),
          ])),
        ),
        Text('دعواتك محفوظة على هاتفك فقط، ولا يطّلع عليها أحد.', textAlign: TextAlign.center, style: mutedStyle.copyWith(fontSize: 12)),
      ],
    );
  }
}

/// One du'a: its text, who it is for, how often it was made, and its actions.
class _DuaCard extends StatelessWidget {
  final Map<String, dynamic> d;
  final int days;
  final VoidCallback onPrayed, onEdit, onDelete;
  final ValueChanged<bool> onAnswered;
  const _DuaCard({required this.d, required this.days, required this.onPrayed, required this.onAnswered, required this.onEdit, required this.onDelete});

  @override
  Widget build(BuildContext context) {
    final k = kindOf(d['kind']);
    final done = d['answered'] != null;
    final count = ((d['count'] as num?) ?? 0).toInt();
    final prayedToday = d['last'] == dateKey();
    return AppCard(
      color: done ? C.doneTint : null,
      padding: const EdgeInsets.fromLTRB(S.md, S.sm, S.xs, S.md),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(color: done ? C.primaryFill : C.primarySoft, borderRadius: BorderRadius.circular(99)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(done ? Icons.verified_rounded : k.$3, size: 14, color: done ? Colors.white : C.primary),
              const SizedBox(width: 4),
              Text(done ? 'استُجيبت' : k.$2, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: done ? Colors.white : C.primary)),
            ]),
          ),
          if ((d['who'] ?? '').toString().isNotEmpty) ...[
            const SizedBox(width: 6),
            Flexible(child: Text('لـ ${d['who']}', overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: C.gold))),
          ],
          const Spacer(),
          PopupMenuButton<String>(
            icon: Icon(Icons.more_vert_rounded, color: C.muted, size: 20),
            onSelected: (v) {
              switch (v) {
                case 'answered':
                  onAnswered(!done);
                case 'copy':
                  Clipboard.setData(ClipboardData(text: d['text'] ?? ''));
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('نُسخ الدعاء')));
                case 'edit':
                  onEdit();
                case 'delete':
                  onDelete();
              }
            },
            itemBuilder: (_) => [
              PopupMenuItem(value: 'answered', child: Text(done ? 'أعِدها إلى قائمة الدعاء' : 'استُجيبت — الحمد لله')),
              const PopupMenuItem(value: 'copy', child: Text('نسخ')),
              const PopupMenuItem(value: 'edit', child: Text('تعديل')),
              const PopupMenuItem(value: 'delete', child: Text('حذف')),
            ],
          ),
        ]),
        Padding(
          padding: const EdgeInsetsDirectional.only(end: S.sm),
          child: Text(d['text'] ?? '', style: isAyahText('${d['text']}') ? quranStyle.copyWith(fontSize: 19.5) : serifStyle.copyWith(fontSize: 19)),
        ),
        if ((d['source'] ?? '').toString().isNotEmpty) Text(d['source'], style: mutedStyle.copyWith(fontSize: 11.5)),
        const SizedBox(height: S.sm),
        Row(children: [
          Expanded(
            child: Text(
              done
                  ? 'استجاب الله لك بعد ${days == 0 ? 'يوم واحد' : arCount(days, daysN)}، دعوت بها ${arCount(count, timesN)}'
                  : '${count == 0 ? 'لم تدعُ بها بعد' : 'دعوت بها ${arCount(count, timesN)}'}${days > 0 ? ' · منذ ${arCount(days, daysN)}' : ''}',
              style: mutedStyle.copyWith(fontSize: 12),
            ),
          ),
          if (!done)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: S.sm),
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: prayedToday ? C.primarySoft : C.primaryFill,
                  foregroundColor: prayedToday ? C.primary : Colors.white,
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                ),
                onPressed: onPrayed,
                icon: Icon(prayedToday ? Icons.check_rounded : Icons.front_hand_rounded, size: 17),
                label: Text(prayedToday ? 'دعوت اليوم' : 'دعوت بها', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
              ),
            ),
        ]),
      ]),
    );
  }
}

/// A rotating reminder of a time when du'a is answered, from the du'a guide.
class _TimeHint extends StatelessWidget {
  final VoidCallback onMore;
  const _TimeHint({required this.onMore});

  static const _times = [
    ('الثلث الأخير من الليل', '«يَنْزِلُ رَبُّنَا… يَقُولُ: مَنْ يَدْعُونِي فَأَسْتَجِيبَ لَهُ»', 'متفق عليه'),
    ('بين الأذان والإقامة', '«الدُّعَاءُ لَا يُرَدُّ بَيْنَ الْأَذَانِ وَالْإِقَامَةِ»', 'رواه أبو داود والترمذي وصححه الألباني'),
    ('في السجود', '«أَقْرَبُ مَا يَكُونُ الْعَبْدُ مِنْ رَبِّهِ وَهُوَ سَاجِدٌ، فَأَكْثِرُوا الدُّعَاءَ»', 'رواه مسلم (482)'),
    ('دعاؤك لأخيك بظهر الغيب', '«… قَالَ الْمَلَكُ الْمُوَكَّلُ بِهِ: آمِينَ وَلَكَ بِمِثْلٍ»', 'رواه مسلم (2733)'),
    ('دبر الصلوات المكتوبة', 'سُئل ﷺ: أي الدعاء أسمع؟ قال: «جَوْفَ اللَّيْلِ الْآخِرِ، وَدُبُرَ الصَّلَوَاتِ الْمَكْتُوبَاتِ»', 'رواه الترمذي (3499) وحسّنه الألباني'),
    ('ساعة يوم الجمعة', '«فِيهِ سَاعَةٌ لَا يُوَافِقُهَا عَبْدٌ مُسْلِمٌ وَهُوَ قَائِمٌ يُصَلِّي يَسْأَلُ اللَّهَ شَيْئًا إِلَّا أَعْطَاهُ إِيَّاهُ»', 'متفق عليه'),
  ];

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    // Friday afternoon → the Friday hour; otherwise one per day.
    final t = now.weekday == DateTime.friday && now.hour >= 12 ? _times.last : _times[now.day % (_times.length - 1)];
    return AppCard(
      onTap: onMore,
      padding: const EdgeInsets.all(S.md),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        IconCircle(Icons.access_time_filled_rounded, size: 38, bg: C.skySoft, color: C.sky),
        const SizedBox(width: S.sm),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('من مواطن الإجابة: ${t.$1}', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5, color: C.sky)),
            Text(t.$2, style: const TextStyle(fontSize: 13.5, height: 1.7)),
            Text('${t.$3} · كل المواطن والآداب ←', style: mutedStyle.copyWith(fontSize: 11.5)),
          ]),
        ),
      ]),
    );
  }
}

class _Empty extends StatelessWidget {
  final bool answeredTab;
  final VoidCallback onAdd;
  const _Empty({required this.answeredTab, required this.onAdd});
  @override
  Widget build(BuildContext context) => AppCard(
        padding: const EdgeInsets.all(S.xl),
        child: Column(children: [
          Icon(answeredTab ? Icons.verified_rounded : Icons.volunteer_activism_rounded, size: 52, color: C.gold),
          const SizedBox(height: S.sm),
          Text(
            answeredTab ? 'حين يستجيب الله دعوةً لك، علّمها هنا لتبقى شاهدًا على كرمه' : 'قائمتك فارغة — اكتب أول دعوة، أو اختر من جوامع الدعاء بالأسفل',
            textAlign: TextAlign.center,
            style: bodyStyle.copyWith(color: C.text),
          ),
        ]),
      );
}

/// «جلسة دعاء»: the open du'as one by one, big and calm, to make them all in one sitting.
class _PraySession extends StatefulWidget {
  final List<Map<String, dynamic>> duas;
  final void Function(Map<String, dynamic>) onPrayed;
  const _PraySession({required this.duas, required this.onPrayed});
  @override
  State<_PraySession> createState() => _PraySessionState();
}

class _PraySessionState extends State<_PraySession> {
  final page = PageController();
  int i = 0;
  final done = <int>{};

  @override
  void dispose() {
    page.dispose();
    super.dispose();
  }

  void _amen() {
    HapticFeedback.lightImpact();
    if (done.add(i)) widget.onPrayed(widget.duas[i]);
    if (i < widget.duas.length - 1) {
      page.nextPage(duration: const Duration(milliseconds: 380), curve: Curves.easeOutCubic);
    } else {
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final n = widget.duas.length;
    final finished = done.length == n;
    return Scaffold(
      backgroundColor: C.dark ? const Color(0xFF0B1A17) : const Color(0xFF2A3516),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        foregroundColor: Colors.white,
        title: const Text('جلسة دعاء', style: TextStyle(color: Colors.white)),
      ),
      body: SafeArea(
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: S.xl),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(value: done.length / n, minHeight: 5, backgroundColor: Colors.white12, color: C.goldOnDark),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(top: S.sm),
            child: Text('الدعاء ${toAr(i + 1)} من ${toAr(n)}', style: const TextStyle(color: C.onFillSoft, fontWeight: FontWeight.w700)),
          ),
          Expanded(
            child: PageView.builder(
              controller: page,
              itemCount: n,
              onPageChanged: (v) => setState(() => i = v),
              itemBuilder: (_, k) {
                final d = widget.duas[k];
                final kk = kindOf(d['kind']);
                return Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(S.xl),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Icon(kk.$3, color: C.gold, size: 30),
                      const SizedBox(height: 6),
                      Text(
                        (d['who'] ?? '').toString().isNotEmpty ? '${kk.$2} · ${d['who']}' : kk.$2,
                        style: const TextStyle(color: C.onFillSoft, fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: S.lg),
                      Text(d['text'] ?? '', textAlign: TextAlign.center, style: TextStyle(fontFamily: isAyahText('${d['text']}') ? F.quran : F.serif, color: Colors.white, fontSize: 25, height: 2.1)),
                      if (done.contains(k)) ...[
                        const SizedBox(height: S.md),
                        const Icon(Icons.check_circle_rounded, color: Colors.white70),
                      ],
                    ]),
                  ),
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(S.xl, 0, S.xl, S.xl),
            child: finished
                ? Column(children: [
                    const Text('تقبّل الله منك، وأجاب دعاءك 🤍', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 17)),
                    const SizedBox(height: S.md),
                    AppButton('إنهاء', color: C.gold, onPressed: () => Navigator.pop(context)),
                  ])
                : AppButton(done.contains(i) ? 'التالي' : 'آمين', icon: Icons.front_hand_rounded, color: C.gold, onPressed: _amen),
          ),
        ]),
      ),
    );
  }
}

/// Adds a du'a to «دعواتي» from anywhere (feelings, kids…). Returns false if it is already there.
Future<bool> addToMyDuas(String text, {String kind = 'self', String? source}) async {
  final list = [for (final d in await Store.get<List>('myDuas', const [])) Map<String, dynamic>.from(d as Map)];
  if (list.any((d) => d['text'] == text)) return false;
  list.insert(0, {
    'id': DateTime.now().microsecondsSinceEpoch.toString(),
    'text': text,
    'kind': kind,
    if (source != null && source.isNotEmpty) 'source': source,
    'created': dateKey(),
    'count': 0,
  });
  await Store.set('myDuas', list);
  return true;
}

/// Ayat copied from the Mushaf data carry Uthmani marks that need the Quran font.
bool isAyahText(String t) => t.contains('ٱ') || RegExp('[ۖ-ۭ]').hasMatch(t);
