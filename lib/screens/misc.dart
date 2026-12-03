import 'package:flutter_compass/flutter_compass.dart';
import 'package:material_ui/material_ui.dart';
import '../data/repo.dart';
import '../routes.dart';
import '../services/prayer.dart';
import '../services/store.dart';
import '../theme.dart';
import '../util/ar.dart';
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

// ---------------- Qibla ----------------

/// Live qibla compass: the dial turns with the phone, the mosque points to the Kaaba.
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
    final qibla = Prayer.qibla(c);
    return StreamBuilder<CompassEvent>(
      stream: FlutterCompass.events,
      builder: (_, snap) {
        final heading = snap.data?.heading;
        final live = heading != null;
        final turn = live ? (qibla - heading) : qibla; // angle of the Kaaba relative to the top of the phone
        final facing = live && ((turn % 360 + 360) % 360 < 5 || (turn % 360 + 360) % 360 > 355);
        return AppPage(title: 'اتجاه القبلة', children: [
          HeroBanner(
            kicker: c.name,
            title: '${toAr(qibla.round())}° من الشمال',
            subtitle: live ? (facing ? '✓ أنت متجه إلى القبلة' : 'أدر الهاتف حتى يصل المسجد إلى الأعلى') : 'البوصلة غير متاحة في هذا الهاتف — استخدم الزاوية من الشمال',
            icon: Icons.explore_rounded,
            colors: facing ? G.gold : G.primary,
          ),
          Center(
            child: SizedBox(
              width: 280,
              height: 280,
              child: Stack(alignment: Alignment.center, children: [
                AnimatedRotation(
                  turns: live ? -heading / 360 : 0,
                  duration: const Duration(milliseconds: 250),
                  child: Container(
                    decoration: BoxDecoration(shape: BoxShape.circle, color: C.card, boxShadow: cardShadow, border: Border.all(color: facing ? C.gold : C.border, width: 3)),
                    child: const Stack(children: [
                      Align(alignment: Alignment.topCenter, child: Padding(padding: EdgeInsets.only(top: 8), child: Text('ش', style: TextStyle(fontWeight: FontWeight.w700, color: C.rose, fontSize: 18)))),
                      Align(alignment: Alignment.bottomCenter, child: Padding(padding: EdgeInsets.only(bottom: 8), child: Text('ج', style: mutedStyle))),
                      Align(alignment: Alignment.centerLeft, child: Padding(padding: EdgeInsets.only(left: 10), child: Text('غ', style: mutedStyle))),
                      Align(alignment: Alignment.centerRight, child: Padding(padding: EdgeInsets.only(right: 10), child: Text('ق', style: mutedStyle))),
                    ]),
                  ),
                ),
                AnimatedRotation(
                  turns: turn / 360,
                  duration: const Duration(milliseconds: 250),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.mosque_rounded, color: facing ? C.gold : C.primary, size: 38),
                    Container(width: 4, height: 90, color: C.gold),
                    const SizedBox(height: 100),
                  ]),
                ),
                Container(width: 14, height: 14, decoration: const BoxDecoration(color: C.primary, shape: BoxShape.circle)),
              ]),
            ),
          ),
          const Text('ضع الهاتف مستويًا بعيدًا عن المعادن والمغناطيس، وحرّك الهاتف على شكل ٨ إن بدت البوصلة غير دقيقة.', textAlign: TextAlign.center, style: mutedStyle),
        ]);
      },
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
