export 'qibla.dart';
import 'package:material_ui/material_ui.dart';
import '../data/repo.dart';
import '../routes.dart';
import '../services/store.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../widgets/motion.dart';
import '../widgets/share_card.dart';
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
            Text(n['title'], style: TextStyle(fontWeight: FontWeight.w700, fontSize: 17, color: C.primary)),
            Text(n['body'], maxLines: 2, overflow: TextOverflow.ellipsis, style: mutedStyle),
          ]),
        ),
    ]);
  }
}

String _topicName(String id) => nasihaTopics[id] ?? id;

/// The topics of «مواعظ ونصائح» (assets/data/nasiha.json), by id.
const nasihaTopics = {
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
      'time': 'اغتنام الوقت',
      'lisan': 'حفظ اللسان',
      'phone': 'الهاتف والتواصل',
      'hamm': 'الهم والقلق',
      'suhba': 'الصحبة والأخوة',
      'amal': 'العمل والكسب',
      'ilm': 'طلب العلم',
      'sadaqa': 'الصدقة والإحسان',
    };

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
          tooltip: 'مشاركة كصورة',
          onPressed: () => shareCard(
            context,
            q is Map && (q['text'] as String?)?.isNotEmpty == true
                ? ShareContent(label: item['title'], text: q['text'], source: q['source'] ?? '', font: (q['text'] as String).startsWith('﴿') ? CardFont.quran : CardFont.serif)
                : ShareContent(label: 'نصيحة', text: item['body'], source: item['title']),
          ),
          icon: const Icon(Icons.ios_share_rounded),
        ),
      ],
      children: [
        Text(item['title'], style: TextStyle(fontFamily: F.serif, fontWeight: FontWeight.w700, fontSize: 28, color: C.primary)),
        Text(item['body'], style: bodyStyle.copyWith(fontSize: 17)),
        if (q is Map)
          Container(
            padding: const EdgeInsets.all(S.lg),
            decoration: BoxDecoration(color: C.paper, borderRadius: BorderRadius.circular(R.lg), border: BorderDirectional(start: BorderSide(color: C.gold, width: 4))),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              // Ayat are copied from the mushaf data in its script: the Quran font draws its marks.
              Text(q['text'] ?? '', style: (q['text'] as String? ?? '').startsWith('﴿') ? quranStyle.copyWith(fontSize: 21, height: 1.9) : serifStyle),
              if (q['source'] != null) Text(q['source'], style: mutedStyle.copyWith(color: C.gold)),
            ]),
          ),
        if (item['action'] != null)
          AppCard(
            color: C.primarySoft,
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(Icons.flag_rounded, color: C.primary),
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
  /// Index (0–98) of a name to open right away, e.g. from the search.
  final int? open;
  const NamesScreen({super.key, this.open});
  @override
  State<NamesScreen> createState() => _NamesScreenState();
}

class _NamesScreenState extends State<NamesScreen> {
  List<dynamic> names = [];
  List<dynamic> meanings = [];
  List<dynamic> evidence = [];
  String q = '';
  @override
  void initState() {
    super.initState();
    Repo.load('asma').then((v) {
      if (!mounted) return;
      setState(() => (names = v['ASMA'] as List, meanings = (v['MEANINGS'] as List?) ?? [], evidence = (v['EVIDENCE'] as List?) ?? []));
      final i = widget.open;
      if (i != null && i >= 0 && i < names.length) WidgetsBinding.instance.addPostFrameCallback((_) => mounted ? _open(i) : null);
    });
  }

  String _meaning(int i) => i < meanings.length ? meanings[i] as String : '';

  void _open(int i) => showModalBottomSheet(
        context: context,
        showDragHandle: true,
        isScrollControlled: true,
        builder: (_) => SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(S.lg, 0, S.lg, S.lg),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text('الاسم ${toAr(i + 1)} من ٩٩', style: mutedStyle),
              Text(names[i], style: TextStyle(fontFamily: F.serif, fontWeight: FontWeight.w700, fontSize: 34, color: C.primary)),
              const SizedBox(height: S.sm),
              Text(_meaning(i), textAlign: TextAlign.center, style: const TextStyle(fontSize: 16, height: 1.8)),
              // An ayah that names Allah by it (some names are known from the Sunnah, not in this form in the Quran).
              if (i < evidence.length && evidence[i] is Map) ...[
                const SizedBox(height: S.md),
                Container(
                  padding: const EdgeInsets.all(S.md),
                  decoration: BoxDecoration(color: C.paper, borderRadius: BorderRadius.circular(R.md), border: Border.all(color: C.border)),
                  child: Column(children: [
                    Text('من الدليل في القرآن', style: TextStyle(color: C.gold, fontWeight: FontWeight.w700, fontSize: 12.5)),
                    Text('﴿${evidence[i]['text']}﴾', textAlign: TextAlign.center, style: quranStyle.copyWith(fontSize: 20)),
                    Text('سورة ${evidence[i]['name']}: ${toAr(evidence[i]['ayah'])}', style: mutedStyle.copyWith(fontSize: 12)),
                  ]),
                ),
              ],
              const SizedBox(height: S.md),
              FilledButton.icon(
                onPressed: () => shareCard(context, ShareContent(label: 'من أسماء الله الحسنى', text: '${names[i]}\n${_meaning(i)}', source: 'أسماء الله الحسنى')),
                icon: const Icon(Icons.image_rounded),
                label: const Text('مشاركة كصورة'),
              ),
            ]),
          ),
        ),
      );

  // Kept here so the search text survives its row scrolling out of the (lazy) list.
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Widget _tile(int i) => GestureDetector(
        onTap: () => _open(i),
        child: AppCard(
          padding: const EdgeInsets.symmetric(vertical: S.md, horizontal: 6),
          child: Column(children: [
            Text(toAr(i + 1), style: mutedStyle.copyWith(fontSize: 11)),
            Text(names[i], textAlign: TextAlign.center, style: TextStyle(fontFamily: F.serif, fontWeight: FontWeight.w700, fontSize: 20, color: C.primary)),
            if (_meaning(i).isNotEmpty) Text(_meaning(i), maxLines: 2, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: mutedStyle.copyWith(fontSize: 11, height: 1.5)),
          ]),
        ),
      );

  /// v1.57: the 99 names are built a row at a time as they scroll into view (they were all built,
  /// each a card, before the page could show), which made the page slow to open.
  @override
  Widget build(BuildContext context) {
    final shown = [
      for (var i = 0; i < names.length; i++)
        if (q.isEmpty || stripTashkeel(names[i]).contains(stripTashkeel(q)) || _meaning(i).contains(q)) i,
    ];
    final head = [
      Text('«إِنَّ لِلَّهِ تِسْعَةً وَتِسْعِينَ اسْمًا، مِائَةً إِلَّا وَاحِدًا، مَنْ أَحْصَاهَا دَخَلَ الْجَنَّةَ» متفق عليه', textAlign: TextAlign.center, style: serifStyle),
      AppButton('اختبر نفسك في الأسماء', icon: Icons.quiz_rounded, outline: true, onPressed: () => go(context, routeFor('/names-quiz')!)),
      TextField(
        controller: _search,
        decoration: const InputDecoration(hintText: 'ابحث في الأسماء أو معانيها', prefixIcon: Icon(Icons.search_rounded)),
        onChanged: (v) => setState(() => q = v.trim()),
      ),
    ];
    const gap = S.sm + 2;
    return AppPage(
      title: 'أسماء الله الحسنى',
      body: ListView.builder(
        padding: const EdgeInsets.fromLTRB(S.lg, S.md, S.lg, 48),
        itemCount: head.length + (shown.length / 3).ceil(),
        itemBuilder: (_, i) {
          if (i < head.length) return Padding(padding: const EdgeInsets.only(bottom: S.md), child: FadeIn(index: i, child: head[i]));
          final r = (i - head.length) * 3;
          return Padding(
            padding: const EdgeInsets.only(bottom: gap),
            child: FadeIn(
              index: i,
              child: IntrinsicHeight(
                child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  for (var k = 0; k < 3; k++) ...[
                    if (k > 0) const SizedBox(width: gap),
                    Expanded(child: r + k < shown.length ? _tile(shown[r + k]) : const SizedBox()),
                  ],
                ]),
              ),
            ),
          );
        },
      ),
    );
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
