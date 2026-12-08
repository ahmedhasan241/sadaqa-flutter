import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../data/quran_text.dart';
import '../data/repo.dart';
import '../routes.dart';
import '../services/store.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../widgets/ui.dart';
import 'mushaf.dart';
import 'prophets.dart' show surahName;

/// «الكفارات» (/kaffarat): when each expiation is due, what it is (in order or by choice), its proof from the
/// Quran and the two Sahihs, and a calculator for what feeding the poor costs. The text is in
/// assets/data/kaffarat.json (shared with the web). The calculator's choices stay on the phone (Store `kaffarat`).
class KaffaratScreen extends StatefulWidget {
  const KaffaratScreen({super.key});
  @override
  State<KaffaratScreen> createState() => _KaffaratScreenState();
}

const _poorN = Noun('مسكين واحد', 'مسكينان', 'مساكين', 'مسكينًا');

/// «على الترتيب», «على التخيير» or nothing (one way only).
String kaffaraKind(String kind) => switch (kind) { 'tartib' => 'على الترتيب', 'takhyir' => 'على التخيير', _ => '' };

/// «[المجادلة: ٣–٤]».
String kaffaraRef(List r) => '[${surahName(r[0])}: ${toAr(r[1] as int)}${(r[2] as int) > (r[1] as int) ? '–${toAr(r[2] as int)}' : ''}]';

class _KaffaratScreenState extends State<KaffaratScreen> {
  Map? data;
  Map<String, String> ayat = {};
  String? open, calc;
  int count = 1;
  final price = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    price.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final d = await Repo.load('kaffarat') as Map;
    await QuranText.load();
    final saved = await Store.get<Map>('kaffarat', {});
    final text = QuranText.text ?? {};
    final found = <String, String>{};
    for (final it in (d['items'] as List).cast<Map>()) {
      final r = it['ayat'] as List?;
      if (r == null) continue;
      found['${it['id']}'] = [for (var a = r[1] as int; a <= (r[2] as int); a++) text['${r[0]}:$a'] ?? ''].join(' ');
    }
    if (!mounted) return;
    setState(() {
      data = d;
      ayat = found;
      final ids = _calcItems.map((x) => '${x['id']}').toList();
      calc = ids.contains(saved['k']) ? saved['k'] as String : (ids.isEmpty ? null : ids.first);
      count = ((saved['n'] as num?)?.toInt() ?? 1).clamp(1, 999);
      price.text = '${saved['price'] ?? ''}';
    });
  }

  List<Map> get _items => ((data?['items'] as List?) ?? const []).cast<Map>();
  List<Map> get _calcItems => _items.where((x) => ((x['poor'] as num?) ?? 0) > 0).toList();

  void _save() => Store.set('kaffarat', {'k': calc, 'n': count, 'price': price.text.trim()});

  double get _price {
    final t = price.text.trim().replaceAllMapped(RegExp('[٠-٩]'), (m) => '${'٠١٢٣٤٥٦٧٨٩'.indexOf(m[0]!)}').replaceAll('٫', '.').replaceAll(RegExp('[,٬ ]'), '');
    return double.tryParse(t) ?? 0;
  }

  String _money(double v) {
    final s = v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);
    final parts = s.split('.');
    final whole = parts[0].replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => '٬');
    return toAr(parts.length > 1 ? '$whole٫${parts[1]}' : whole);
  }

  @override
  Widget build(BuildContext context) {
    final d = data;
    if (d == null) return const LoadingPage(title: 'الكفارات');
    return AppPage(title: 'الكفارات', children: [
      HeroBanner(
        kicker: '«فكفّر عن يمينك، وأْتِ الذي هو خير» رواه البخاري',
        title: 'الكفارات',
        subtitle: '${d['intro']}',
        icon: Icons.balance_rounded,
        colors: G.gold,
      ),
      for (final it in _items) _card(it),
      const SectionTitle('حاسبة الإطعام'),
      _calculator(d),
      Text('${d['sources']}', textAlign: TextAlign.center, style: TextStyle(color: C.muted, fontSize: 12, height: 1.7)),
      Text(
        'هذه خلاصة للتعليم على قول جمهور الفقهاء، ولا تغني عن سؤال أهل العلم في حالتك.',
        textAlign: TextAlign.center,
        style: TextStyle(color: C.muted, fontSize: 12, height: 1.7),
      ),
    ]);
  }

  Widget _card(Map it) {
    final id = '${it['id']}';
    final isOpen = open == id;
    final kind = kaffaraKind('${it['kind']}');
    final steps = (it['steps'] as List).cast<String>();
    final hadith = ((it['hadith'] as List?) ?? const []).cast<Map>();
    final notes = ((it['notes'] as List?) ?? const []).cast<String>();
    final r = it['ayat'] as List?;
    return AppCard(
      padding: const EdgeInsets.all(S.md),
      onTap: () {
        HapticFeedback.selectionClick();
        setState(() => open = isOpen ? null : id);
      },
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          IconCircle(_icon(id), color: C.gold, bg: C.goldSoft, size: 40),
          const SizedBox(width: S.md),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${it['title']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
              Text(
                '${it['summary'] ?? steps.first}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: mutedStyle,
              ),
            ]),
          ),
          Icon(isOpen ? Icons.keyboard_arrow_up_rounded : Icons.keyboard_arrow_down_rounded, color: C.muted),
        ]),
        if (isOpen) ...[
          const SizedBox(height: S.md),
          _label('متى تجب'),
          Text('${it['when']}', style: bodyStyle),
          const SizedBox(height: S.md),
          _label(kind.isEmpty ? 'الكفارة' : 'الكفارة $kind'),
          for (final (i, s) in steps.indexed)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Container(
                  width: 26,
                  height: 26,
                  alignment: Alignment.center,
                  margin: const EdgeInsetsDirectional.only(end: S.sm, top: 3),
                  decoration: BoxDecoration(color: C.goldSoft, shape: BoxShape.circle),
                  child: Text(toAr(i + 1), style: TextStyle(fontWeight: FontWeight.w800, color: C.gold, fontSize: 13)),
                ),
                Expanded(child: Text(s, style: bodyStyle)),
              ]),
            ),
          if (r != null || hadith.isNotEmpty) ...[
            const SizedBox(height: S.md),
            _label('الدليل'),
          ],
          if (r != null)
            Container(
              padding: const EdgeInsets.all(S.md),
              decoration: BoxDecoration(color: C.primarySoft, borderRadius: BorderRadius.circular(R.md)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text('﴿${ayat[id] ?? ''}﴾', style: quranStyle.copyWith(fontSize: 20)),
                Row(children: [
                  Expanded(child: Text(kaffaraRef(r), style: TextStyle(color: C.primary, fontWeight: FontWeight.w700, fontSize: 13))),
                  TextButton.icon(
                    onPressed: () => _openMushaf(r),
                    icon: const Icon(Icons.menu_book_rounded, size: 18),
                    label: const Text('في المصحف', maxLines: 1),
                  ),
                ]),
              ]),
            ),
          for (final h in hadith)
            Padding(
              padding: const EdgeInsets.only(top: S.sm),
              child: Text('«${h['text']}» (${h['ref']})', style: bodyStyle.copyWith(fontSize: 15)),
            ),
          if (notes.isNotEmpty) ...[
            const SizedBox(height: S.md),
            _label('تنبيهات'),
            for (final n in notes)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Padding(padding: const EdgeInsetsDirectional.only(end: S.sm, top: 11), child: Icon(Icons.circle, size: 6, color: C.gold)),
                  Expanded(child: Text(n, style: const TextStyle(fontSize: 14, height: 1.8))),
                ]),
              ),
          ],
          if (((it['poor'] as num?) ?? 0) > 0) ...[
            const SizedBox(height: S.md),
            AppButton('احسب الإطعام', icon: Icons.calculate_rounded, outline: true, onPressed: () => _set(() => calc = id)),
          ],
        ],
      ]),
    );
  }

  Widget _label(String t) => Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Text(t, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: C.gold)),
      );

  IconData _icon(String id) => switch (id) {
        'yamin' => Icons.front_hand_rounded,
        'nadhr' => Icons.handshake_rounded,
        'ramadan' => Icons.nightlight_round,
        'zihar' => Icons.family_restroom_rounded,
        'qatl' => Icons.car_crash_rounded,
        'adha' => Icons.mosque_rounded,
        _ => Icons.restaurant_rounded,
      };

  void _set(VoidCallback f) {
    HapticFeedback.selectionClick();
    setState(f);
    _save();
  }

  Widget _calculator(Map d) {
    final items = _calcItems;
    final it = items.firstWhere((x) => x['id'] == calc, orElse: () => items.first);
    final poor = ((it['poor'] as num?) ?? 0).toInt() * count;
    final p = _price;
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        ChipBar<String>(
          items: [for (final x in items) ('${x['id']}', '${x['title']}')],
          value: '${it['id']}',
          onChanged: (v) => _set(() => calc = v),
        ),
        const SizedBox(height: S.md),
        Row(children: [
          Expanded(child: Text('${it['countLabel']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15))),
          IconButton(
            visualDensity: VisualDensity.compact,
            onPressed: count > 1 ? () => _set(() => count--) : null,
            icon: const Icon(Icons.remove_circle_outline_rounded),
          ),
          SizedBox(width: 36, child: Text(toAr(count), textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17, color: C.primary))),
          IconButton(
            visualDensity: VisualDensity.compact,
            onPressed: count < 999 ? () => _set(() => count++) : null,
            icon: Icon(Icons.add_circle_rounded, color: C.primary),
          ),
        ]),
        const SizedBox(height: S.sm),
        TextField(
          controller: price,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          onChanged: (_) => _set(() {}),
          decoration: InputDecoration(
            labelText: 'تكلفة إطعام المسكين الواحد (اختياري)',
            filled: true,
            fillColor: C.paper,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(R.sm)),
          ),
        ),
        const SizedBox(height: S.md),
        Container(
          padding: const EdgeInsets.all(S.md),
          decoration: BoxDecoration(color: C.goldSoft, borderRadius: BorderRadius.circular(R.md)),
          child: Column(children: [
            Text('إطعام ${arCount(poor, _poorN)}', textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
            if (p > 0) Text('التكلفة التقريبية ${_money(p * poor)}', textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15, color: C.gold)),
            if (it['kind'] == 'tartib') Text('هذا لمن عجز عن العتق والصيام', textAlign: TextAlign.center, style: mutedStyle),
            if (it['kind'] == 'takhyir') Text('أو ما يقابله من الخصال الأخرى', textAlign: TextAlign.center, style: mutedStyle),
          ]),
        ),
        const SizedBox(height: S.md),
        Text('${d['feeding']}', style: const TextStyle(fontSize: 13.5, height: 1.8)),
      ]),
    );
  }

  Future<void> _openMushaf(List r) async {
    await QuranText.load();
    if (!mounted) return;
    go(context, MushafScreen(page: QuranText.page!['${r[0]}:${r[1]}'] ?? 1));
  }
}
