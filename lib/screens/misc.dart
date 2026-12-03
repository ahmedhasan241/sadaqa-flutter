import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';
import '../data/repo.dart';
import '../routes.dart';
import '../services/prayer.dart';
import '../services/store.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../widgets/ui.dart';

// ---------------- Nasiha ----------------

class NasihaScreen extends StatefulWidget {
  const NasihaScreen({super.key});
  @override
  State<NasihaScreen> createState() => _NasihaScreenState();
}

class _NasihaScreenState extends State<NasihaScreen> {
  List<dynamic> all = [];
  String? topic;

  @override
  void initState() {
    super.initState();
    Repo.nasiha().then((v) => mounted ? setState(() => all = v) : null);
  }

  @override
  Widget build(BuildContext context) {
    final topics = <String>{for (final n in all) n['topic'] as String}.toList();
    final list = topic == null ? all : all.where((n) => n['topic'] == topic).toList();
    final doy = DateTime.now().difference(DateTime(DateTime.now().year)).inDays;
    final today = all.isEmpty ? null : all[doy % all.length];
    return AppPage(title: 'مواعظ ونصائح', children: [
      if (today != null)
        HeroBanner(
          kicker: 'نصيحة اليوم',
          title: today['title'],
          subtitle: today['body'],
          icon: Icons.lightbulb_rounded,
          child: AppButton('اقرأها كاملة', color: C.gold, onPressed: () => go(context, NasihaDetail(item: today))),
        ),
      Text('كلمات قصيرة تعين على الطاعة، كل واحدة منها مع آية أو حديث صحيح وخطوة عملية لليوم. ${arCount(all.length, advicesN)}.', style: mutedStyle),
      ChipBar<String?>(items: [(null, 'الكل'), for (final t in topics) (t, _topicName(t))], value: topic, onChanged: (v) => setState(() => topic = v)),
      for (final n in list)
        AppCard(
          onTap: () => go(context, NasihaDetail(item: n)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(n['title'], style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 17, color: C.primary)),
            Text(n['body'], maxLines: 2, overflow: TextOverflow.ellipsis, style: mutedStyle),
          ]),
        ),
    ]);
  }
}

String _topicName(String id) => const {
      'salah': 'الصلاة',
      'quran': 'القرآن',
      'dhikr': 'الذكر والدعاء',
      'tawba': 'التوبة',
      'hope': 'الأمل وحسن الظن بالله',
      'sabr': 'الصبر',
      'shukr': 'الشكر والرضا',
      'rizq': 'الرزق والتوكل',
      'parents': 'بر الوالدين',
      'family': 'الأسرة والرحم',
      'akhlaq': 'الأخلاق',
      'heart': 'أعمال القلوب',
      'akhira': 'الموت والآخرة',
      'youth': 'للشباب',
    }[id] ??
    id;

class NasihaDetail extends StatelessWidget {
  final dynamic item;
  const NasihaDetail({super.key, required this.item});
  @override
  Widget build(BuildContext context) {
    final q = item['quote'];
    return AppPage(
      title: 'نصيحة',
      actions: [
        _SaveNasiha(id: item['id']),
        IconButton(
          onPressed: () => SharePlus.instance.share(ShareParams(text: '${item['title']}\n\n${item['body']}\n\n${q is Map ? '«${q['text']}» ${q['source'] ?? ''}' : ''}\n\n— من تطبيق «صدقة جارية»')),
          icon: const Icon(Icons.share_rounded),
        ),
      ],
      children: [
        Text(item['title'], style: const TextStyle(fontFamily: F.serif, fontWeight: FontWeight.w700, fontSize: 28, color: C.primary)),
        Text(item['body'], style: bodyStyle.copyWith(fontSize: 17)),
        if (q is Map)
          Container(
            padding: const EdgeInsets.all(S.lg),
            decoration: BoxDecoration(color: C.paper, borderRadius: BorderRadius.circular(R.lg), border: const BorderDirectional(start: BorderSide(color: C.gold, width: 4))),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(q['text'] ?? '', style: serifStyle),
              if (q['source'] != null) Text(q['source'], style: mutedStyle.copyWith(color: C.gold)),
            ]),
          ),
        if (item['action'] != null)
          AppCard(
            color: C.primarySoft,
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Icon(Icons.flag_rounded, color: C.primary),
              const SizedBox(width: S.sm),
              Expanded(child: Text('خطوة اليوم: ${item['action']}', style: bodyStyle)),
            ]),
          ),
      ],
    );
  }
}

// ---------------- 99 Names ----------------

class NamesScreen extends StatefulWidget {
  const NamesScreen({super.key});
  @override
  State<NamesScreen> createState() => _NamesScreenState();
}

class _NamesScreenState extends State<NamesScreen> {
  List<dynamic> names = [];
  @override
  void initState() {
    super.initState();
    Repo.asma().then((v) => mounted ? setState(() => names = v) : null);
  }

  @override
  Widget build(BuildContext context) => AppPage(title: 'أسماء الله الحسنى', children: [
        const Text('«إِنَّ لِلَّهِ تِسْعَةً وَتِسْعِينَ اسْمًا، مِائَةً إِلَّا وَاحِدًا، مَنْ أَحْصَاهَا دَخَلَ الْجَنَّةَ» متفق عليه', textAlign: TextAlign.center, style: serifStyle),
        TileGrid([
          for (var i = 0; i < names.length; i++)
            AppCard(
              padding: const EdgeInsets.symmetric(vertical: S.md, horizontal: 4),
              child: Column(children: [
                Text(toAr(i + 1), style: mutedStyle.copyWith(fontSize: 11)),
                Text(names[i], textAlign: TextAlign.center, style: const TextStyle(fontFamily: F.serif, fontWeight: FontWeight.w700, fontSize: 20, color: C.primary)),
              ]),
            ),
        ]),
      ]);
}

// ---------------- Quiz ----------------

class QuizScreen extends StatefulWidget {
  const QuizScreen({super.key});
  @override
  State<QuizScreen> createState() => _QuizScreenState();
}

class _QuizScreenState extends State<QuizScreen> {
  List<dynamic> round = [];
  int i = 0, score = 0, points = 0;
  int? picked;

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    final all = List.of(await Repo.quiz())..shuffle();
    final p = (await Store.get<num>('quizPoints', 0)).toInt();
    if (mounted) setState(() => (round = all.take(10).toList(), i = 0, score = 0, picked = null, points = p));
  }

  void _pick(int k) {
    if (picked != null) return;
    final right = k == round[i]['answer'];
    setState(() {
      picked = k;
      if (right) {
        score++;
        points += 10;
      }
    });
    Store.set('quizPoints', points);
    if (right) Store.get<num>('quizCorrect', 0).then((n) => Store.set('quizCorrect', n + 1));
  }

  @override
  Widget build(BuildContext context) {
    if (round.isEmpty) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    if (i >= round.length) {
      return AppPage(title: 'اختبر نفسك', children: [
        HeroBanner(title: 'أجبت ${toAr(score)} من ${toAr(round.length)}', subtitle: 'رصيدك: ${arCount(points, pointsN)}', icon: Icons.emoji_events_rounded),
        AppButton('جولة جديدة', icon: Icons.refresh_rounded, onPressed: _start),
      ]);
    }
    final q = round[i];
    final opts = q['options'] as List;
    return AppPage(title: 'اختبر نفسك', children: [
      Text('السؤال ${toAr(i + 1)} من ${toAr(round.length)} · ${arCount(points, pointsN)}', style: mutedStyle),
      AppCard(child: Text(q['q'], style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 18, height: 1.7))),
      for (var k = 0; k < opts.length; k++)
        AppCard(
          onTap: () => _pick(k),
          color: picked == null ? C.card : (k == q['answer'] ? C.primarySoft : (k == picked ? C.roseSoft : C.card)),
          padding: const EdgeInsets.symmetric(horizontal: S.lg, vertical: S.md),
          child: Row(children: [
            Expanded(child: Text(opts[k], style: const TextStyle(fontSize: 16))),
            if (picked != null && k == q['answer']) const Icon(Icons.check_circle_rounded, color: C.primary),
            if (picked == k && k != q['answer']) const Icon(Icons.cancel_rounded, color: C.rose),
          ]),
        ),
      if (picked != null) ...[
        if (q['explain'] != null) AppCard(color: C.goldSoft, child: Text(q['explain'], style: bodyStyle.copyWith(fontSize: 14.5))),
        AppButton(i == round.length - 1 ? 'النتيجة' : 'التالي', onPressed: () => setState(() => (i++, picked = null))),
      ],
    ]);
  }
}

// ---------------- Qibla ----------------

class QiblaScreen extends StatefulWidget {
  const QiblaScreen({super.key});
  @override
  State<QiblaScreen> createState() => _QiblaScreenState();
}

class _QiblaScreenState extends State<QiblaScreen> {
  City? city;
  @override
  void initState() {
    super.initState();
    Prayer.city().then((c) => mounted ? setState(() => city = c) : null);
  }

  @override
  Widget build(BuildContext context) {
    final c = city;
    if (c == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    final deg = Prayer.qibla(c);
    return AppPage(title: 'اتجاه القبلة', children: [
      HeroBanner(kicker: c.name, title: '${toAr(deg.round())}° من الشمال', subtitle: 'اتجاه الكعبة المشرفة بالنسبة للشمال الجغرافي، باتجاه عقارب الساعة', icon: Icons.explore_rounded),
      Center(
        child: SizedBox(
          width: 260,
          height: 260,
          child: Stack(alignment: Alignment.center, children: [
            Container(decoration: BoxDecoration(shape: BoxShape.circle, color: C.card, boxShadow: cardShadow, border: Border.all(color: C.border, width: 2))),
            const Positioned(top: 10, child: Text('ش', style: TextStyle(fontWeight: FontWeight.w700, color: C.rose, fontSize: 18))),
            Transform.rotate(
              angle: deg * math.pi / 180,
              child: const Column(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.mosque_rounded, color: C.primary, size: 34),
                SizedBox(height: 4, width: 4),
                SizedBox(height: 80, child: VerticalDivider(color: C.gold, thickness: 4)),
                SizedBox(height: 90),
              ]),
            ),
          ]),
        ),
      ),
      const Text('ضع الهاتف مستويًا ووجّه أعلاه نحو الشمال (بالبوصلة)، ثم اتجه حيث يشير المسجد.', textAlign: TextAlign.center, style: mutedStyle),
    ]);
  }
}

/// Star to keep a nasiha in «المحفوظة» (also counts toward the «جامع الحكمة» badge).
class _SaveNasiha extends StatefulWidget {
  final String id;
  const _SaveNasiha({required this.id});
  @override
  State<_SaveNasiha> createState() => _SaveNasihaState();
}

class _SaveNasihaState extends State<_SaveNasiha> {
  bool saved = false;
  @override
  void initState() {
    super.initState();
    Store.get<List>('savedNasiha', []).then((l) => mounted ? setState(() => saved = l.contains(widget.id)) : null);
  }

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: saved ? 'إزالة من المحفوظة' : 'حفظ',
        onPressed: () async {
          final l = List<String>.from(await Store.get<List>('savedNasiha', []));
          saved ? l.remove(widget.id) : l.insert(0, widget.id);
          await Store.set('savedNasiha', l);
          setState(() => saved = !saved);
        },
        icon: Icon(saved ? Icons.bookmark_rounded : Icons.bookmark_border_rounded, color: C.gold),
      );
}
