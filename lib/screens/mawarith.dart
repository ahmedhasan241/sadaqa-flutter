import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';
import '../data/quran_text.dart';
import '../routes.dart';
import '../services/store.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../util/mawarith.dart';
import '../widgets/share_card.dart' show appLink;
import '../widgets/ui.dart';
import 'mushaf.dart';

/// «حاسبة المواريث» (/mawarith): pick the living heirs (and, if you like, the estate's value) and see each
/// heir's share, how they inherit and why, the base of the case, increase and return. The rules are in
/// lib/util/mawarith.dart. The choices stay on the phone (Store key `mawarith`).
class MawarithScreen extends StatefulWidget {
  const MawarithScreen({super.key});
  @override
  State<MawarithScreen> createState() => _MawarithScreenState();
}

const _sahmN = Noun('سهم واحد', 'سهمان', 'أسهم', 'سهمًا');

const _groups = <(String, List<Heir>)>[
  ('الأبناء والأحفاد', [Heir.son, Heir.daughter, Heir.sonsSon, Heir.sonsDaughter]),
  ('الآباء والأجداد', [Heir.father, Heir.mother, Heir.grandfather, Heir.grandmotherF, Heir.grandmotherM]),
  ('الإخوة والأخوات', [Heir.fullBrother, Heir.fullSister, Heir.patBrother, Heir.patSister, Heir.matBrother, Heir.matSister]),
  ('أبناء الإخوة والأعمام', [Heir.fullNephew, Heir.patNephew, Heir.fullUncle, Heir.patUncle, Heir.fullCousin, Heir.patCousin]),
];

class _MawarithScreenState extends State<MawarithScreen> {
  bool man = true, more = false;
  final counts = <Heir, int>{};
  final amount = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    amount.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final m = await Store.get<Map>('mawarith', {});
    if (!mounted) return;
    setState(() {
      man = m['man'] != false;
      final n = (m['n'] as Map?) ?? {};
      for (final h in Heir.values) {
        final v = (n[h.name] as num?)?.toInt() ?? 0;
        if (v > 0) counts[h] = v.clamp(0, h.max);
      }
      amount.text = '${m['amount'] ?? ''}';
      more = [for (final g in _groups.skip(2)) ...g.$2].any((h) => (counts[h] ?? 0) > 0);
    });
  }

  void _save() => Store.set('mawarith', {
        'man': man,
        'n': {for (final e in counts.entries) if (e.value > 0) e.key.name: e.value},
        'amount': amount.text.trim(),
      });

  void _set(VoidCallback f) {
    HapticFeedback.selectionClick();
    setState(f);
    _save();
  }

  Map<Heir, int> get _input => {
        for (final e in counts.entries)
          if (e.value > 0 && !(man && e.key == Heir.husband) && !(!man && e.key == Heir.wife)) e.key: e.value,
      };

  double get _estate {
    final t = amount.text.trim().replaceAllMapped(RegExp('[٠-٩]'), (m) => '${'٠١٢٣٤٥٦٧٨٩'.indexOf(m[0]!)}').replaceAll('٫', '.').replaceAll(RegExp('[,٬ ]'), '');
    return double.tryParse(t) ?? 0;
  }

  @override
  Widget build(BuildContext context) {
    final d = divide(_input);
    return AppPage(title: 'حاسبة المواريث', children: [
      const HeroBanner(
        kicker: '«ألحقوا الفرائض بأهلها، فما بقي فهو لأولى رجل ذكر» رواه البخاري',
        title: 'حاسبة المواريث',
        subtitle: 'اختر الورثة الأحياء يوم الوفاة، فتظهر لك أنصبتهم وسببها على قول جمهور العلماء',
        icon: Icons.account_balance_rounded,
        colors: G.primary,
      ),
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('المتوفى', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
          const SizedBox(height: S.sm),
          ChipBar<bool>(items: const [(true, 'رجل'), (false, 'امرأة')], value: man, onChanged: (v) => _set(() => man = v)),
          const SizedBox(height: S.md),
          TextField(
            controller: amount,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            onChanged: (_) => _set(() {}),
            decoration: InputDecoration(
              labelText: 'قيمة التركة (اختياري)',
              helperText: 'بعد تكاليف التجهيز والديون والوصية',
              filled: true,
              fillColor: C.paper,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(R.sm)),
            ),
          ),
          const SizedBox(height: S.md),
          _row(man ? Heir.wife : Heir.husband),
        ]),
      ),
      for (final (title, heirs) in _groups.take(2)) _group(title, heirs),
      if (more)
        for (final (title, heirs) in _groups.skip(2)) _group(title, heirs)
      else
        Center(
          child: TextButton.icon(
            onPressed: () => setState(() => more = true),
            icon: const Icon(Icons.keyboard_arrow_down_rounded),
            label: const Text('الإخوة والأعمام', maxLines: 1),
          ),
        ),
      ..._result(d),
      Text(
        'الحاسبة للتعليم والاسترشاد على قول جمهور العلماء، ولا تغني عن سؤال أهل العلم أو المحكمة المختصة، خاصة في التركات الكبيرة والحالات الخاصة كالحمل والمفقود والغرقى وذوي الأرحام.',
        textAlign: TextAlign.center,
        style: TextStyle(color: C.muted, fontSize: 12, height: 1.7),
      ),
    ]);
  }

  Widget _group(String title, List<Heir> heirs) => AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
          const SizedBox(height: 4),
          for (final h in heirs) _row(h),
        ]),
      );

  Widget _row(Heir h) {
    final n = counts[h] ?? 0;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(children: [
        Expanded(child: Text(h.one, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 15, fontWeight: n > 0 ? FontWeight.w700 : FontWeight.w500, color: n > 0 ? C.text : C.muted))),
        IconButton(
          visualDensity: VisualDensity.compact,
          onPressed: n > 0 ? () => _set(() => counts[h] = n - 1) : null,
          icon: const Icon(Icons.remove_circle_outline_rounded),
        ),
        SizedBox(width: 28, child: Text(toAr(n), textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 17, color: n > 0 ? C.primary : C.muted))),
        IconButton(
          visualDensity: VisualDensity.compact,
          onPressed: n < h.max ? () => _set(() => counts[h] = n + 1) : null,
          icon: Icon(Icons.add_circle_rounded, color: n < h.max ? C.primary : C.border),
        ),
      ]),
    );
  }

  String _money(double v) {
    final s = v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);
    final parts = s.split('.');
    final whole = parts[0].replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => '٬');
    return toAr(parts.length > 1 ? '$whole٫${parts[1]}' : whole);
  }

  String _pct(Frac f) {
    final p = (f.value * 100).toStringAsFixed(1).replaceAll(RegExp(r'\.0$'), '');
    return '${toAr(p.replaceAll('.', '٫'))}٪';
  }

  /// «نصيبه»، «نصيبها»، «نصيبهما»، «نصيبهم»، «نصيبهن» and «لكل واحد/واحدة».
  String _theirs(HeirShare s, String all, String each) {
    final m = s.heir.male;
    final word = s.count == 1 ? (m ? 'نصيبه' : 'نصيبها') : (s.count == 2 ? 'نصيبهما' : (m ? 'نصيبهم' : 'نصيبهن'));
    return s.count > 1 ? '$word $all، لكل ${m ? 'واحد' : 'واحدة'} $each' : '$word $all';
  }

  String _who(HeirShare s) => s.count <= 2 ? s.heir.named(s.count) : '${s.heir.many} (${toAr(s.count)})';

  String _summary(Division d) => [
        'أصل المسألة ${toAr(d.base)}',
        if (d.awlTo != null) 'وعالت إلى ${toAr(d.awlTo!)}',
        if (d.radd) 'وفيها ردّ',
        if (d.finalBase != (d.awlTo ?? d.base)) 'وتصح من ${toAr(d.finalBase)}',
      ].join('، ');

  List<Widget> _result(Division d) {
    if (d.unsupported != null) {
      return [
        AppCard(color: C.roseSoft, child: Text(d.unsupported!, style: const TextStyle(fontSize: 14, height: 1.8))),
      ];
    }
    if (d.shares.isEmpty) {
      return [
        AppCard(child: Text('اختر الورثة الأحياء بالضغط على «+» لتظهر الأنصبة هنا.', textAlign: TextAlign.center, style: mutedStyle)),
      ];
    }
    final estate = _estate;
    return [
      const SectionTitle('الأنصبة'),
      AppCard(
        color: C.goldSoft,
        padding: const EdgeInsets.symmetric(horizontal: S.lg, vertical: S.md),
        child: Text(_summary(d), textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
      ),
      for (final s in d.shares) _share(s, d, estate),
      if (!d.left.isZero)
        AppCard(
          child: Row(children: [
            Expanded(child: Text('الباقي بلا وارث مذكور', style: TextStyle(fontWeight: FontWeight.w700, color: C.muted))),
            Text(_pct(d.left), style: TextStyle(fontWeight: FontWeight.w700, color: C.muted)),
            if (estate > 0) Text('  ${_money(estate * d.left.value)}', style: TextStyle(color: C.muted)),
          ]),
        ),
      AppCard(
        color: C.primarySoft,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (final (i, n) in d.notes.indexed) ...[
            if (i > 0) const SizedBox(height: S.sm),
            Text(n, style: const TextStyle(fontSize: 13.5, height: 1.8)),
          ],
        ]),
      ),
      Row(children: [
        Expanded(child: AppButton('مشاركة النتيجة', icon: Icons.share_rounded, outline: true, onPressed: () => _share2(d, estate))),
        const SizedBox(width: S.sm),
        Expanded(child: AppButton('آيات المواريث', icon: Icons.menu_book_rounded, outline: true, onPressed: _openAyat)),
      ]),
    ];
  }

  Widget _share(HeirShare s, Division d, double estate) {
    final sahm = s.total.n * (d.finalBase ~/ s.total.d);
    final faded = s.blocked || s.total.isZero;
    return AppCard(
      padding: const EdgeInsets.all(S.md),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(_who(s), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: faded ? C.muted : C.text)),
              const SizedBox(height: 2),
              Text(s.basis, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, color: s.blocked ? C.danger : C.gold)),
              if (s.why.isNotEmpty) Text(s.why, style: mutedStyle),
            ]),
          ),
          const SizedBox(width: S.sm),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(faded ? '٠٪' : _pct(s.total), style: TextStyle(fontWeight: FontWeight.w800, fontSize: 20, color: faded ? C.muted : C.primary)),
            if (!faded) Text('${arCount(sahm, _sahmN)} من ${toAr(d.finalBase)}', style: mutedStyle),
          ]),
        ]),
        if (!faded) ...[
          const SizedBox(height: S.sm),
          LinearProgressIndicator(value: s.total.value, color: C.primary, backgroundColor: C.primarySoft, minHeight: 6, borderRadius: BorderRadius.circular(99)),
          if (estate > 0) ...[
            const SizedBox(height: S.sm),
            Text(
              _theirs(s, _money(estate * s.total.value), _money(estate * s.each.value)),
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
            ),
          ],
        ],
      ]),
    );
  }

  void _share2(Division d, double estate) {
    final b = StringBuffer('حاسبة المواريث: المتوفى ${man ? 'رجل' : 'امرأة'}');
    if (estate > 0) b.write('، والتركة ${_money(estate)}');
    b.writeln('\n');
    for (final s in d.shares) {
      b.write('- ${_who(s)}: ${s.basis}');
      if (!s.blocked && !s.total.isZero) {
        b.write('، ${_pct(s.total)}');
        if (estate > 0) b.write(' = ${_money(estate * s.total.value)}');
      }
      b.writeln();
    }
    b.writeln('\n${_summary(d)}.');
    b.write('على قول جمهور العلماء، للاسترشاد. من تطبيق «غَرْس»: $appLink');
    SharePlus.instance.share(ShareParams(text: b.toString()));
  }

  Future<void> _openAyat() async {
    await QuranText.load();
    if (!mounted) return;
    go(context, MushafScreen(page: QuranText.page!['4:11'] ?? 79));
  }
}
