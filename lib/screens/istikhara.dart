import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../data/repo.dart';
import '../routes.dart' show go;
import '../services/prayer.dart' show gregMonths, weekdays;
import '../services/store.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../widgets/ui.dart';
import 'learn.dart' show TopicScreen;

// v1.62.6 «صلاة الاستخارة»: write the matter you are asking Allah to choose for you, and the dua shows it in brackets
// after each «هذا الأمر», where the article says to name it; then how to pray it and the reminders. «استخاراتي»
// keeps the matters you prayed about on this device (Store `istikhara`), so you can later mark how it went: made
// easy, or turned away from you. Every text is copied word for word from «صلاة الاستخارة» in «المرجع الديني»
// (istikhara.json, built from learn.json; a test checks it).

/// The words in the dua after which the matter is named.
const istikharaMatterAt = 'هَذَا الْأَمْرَ';

/// The dua split where the matter is named: three parts around its two «هذا الأمر».
List<String> istikharaParts(String dua) => dua.split(istikharaMatterAt);

/// One prayed istikhara: the matter, the day (yyyy-mm-dd), and how it went ('easy', 'away' or null).
typedef Istikhara = ({String matter, String day, String? outcome});

List<Istikhara> istikharaRead(Object? raw) => [
      for (final x in (raw is List ? raw : const []))
        if (x is Map && x['m'] is String) (matter: x['m'] as String, day: '${x['d'] ?? ''}', outcome: x['o'] as String?),
    ];

List<Map<String, Object?>> istikharaWrite(List<Istikhara> l) => [
      for (final x in l) {'m': x.matter, 'd': x.day, if (x.outcome != null) 'o': x.outcome},
    ];

/// A new one goes first; the list keeps the last 50.
List<Istikhara> istikharaAdd(List<Istikhara> l, String matter, DateTime now) =>
    [(matter: matter.trim(), day: dateKey(now), outcome: null), ...l].take(50).toList();

class IstikharaScreen extends StatefulWidget {
  const IstikharaScreen({super.key});
  @override
  State<IstikharaScreen> createState() => _IstikharaScreenState();
}

class _IstikharaScreenState extends State<IstikharaScreen> {
  Map? data;
  List<Istikhara> mine = [];
  final ctl = TextEditingController();

  @override
  void initState() {
    super.initState();
    Repo.load('istikhara').then((d) {
      if (mounted) setState(() => data = d as Map);
    });
    Store.get<List>('istikhara', const []).then((l) {
      if (mounted) setState(() => mine = istikharaRead(l));
    });
  }

  @override
  void dispose() {
    ctl.dispose();
    super.dispose();
  }

  Future<void> _keep(List<Istikhara> l) async {
    setState(() => mine = l);
    await Store.set('istikhara', istikharaWrite(l));
  }

  Future<void> _save() async {
    final m = ctl.text.trim();
    if (m.isEmpty) return;
    HapticFeedback.mediumImpact();
    await _keep(istikharaAdd(mine, m, DateTime.now()));
    ctl.clear();
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('سُجّلت في «استخاراتي»')));
  }

  Future<void> _remove(int i) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('حذف هذه الاستخارة؟'),
        content: Text(mine[i].matter),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('حذف')),
        ],
      ),
    );
    if (ok == true) await _keep([...mine]..removeAt(i));
  }

  Future<void> _open(String id) async {
    Map? found;
    void walk(Object? o) {
      if (found != null) return;
      if (o is List) o.forEach(walk);
      if (o is Map) {
        if (o['id'] == id && o['blocks'] != null) {
          found = o;
          return;
        }
        o.values.forEach(walk);
      }
    }

    walk(await Repo.learnCategories());
    if (found != null && mounted) await go(context, TopicScreen(topic: found));
  }

  String _dayLabel(String k) {
    final d = DateTime.tryParse(k);
    return d == null ? '' : '${weekdays[d.weekday % 7]} ${toAr(d.day)} ${gregMonths[d.month - 1]} ${toAr(d.year)}';
  }

  TextStyle get _title => TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: C.text);
  TextStyle get _body => TextStyle(fontSize: 14.5, height: 1.75, color: C.text);

  Widget _bullet(String t) => Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(padding: const EdgeInsets.only(top: 9), child: Container(width: 6, height: 6, decoration: BoxDecoration(color: C.primary, shape: BoxShape.circle))),
          const SizedBox(width: S.sm),
          Expanded(child: Text(t, style: _body)),
        ]),
      );

  Widget _step(int i, String t) => Padding(
        padding: const EdgeInsets.only(top: S.sm),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            width: 26,
            height: 26,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: C.primarySoft, shape: BoxShape.circle),
            child: Text(toAr(i + 1), style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: C.primary)),
          ),
          const SizedBox(width: S.sm),
          Expanded(child: Text(t, style: _body)),
        ]),
      );

  Widget _quote(Map x) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('«${x['text']}»', textAlign: TextAlign.center, style: serifStyle.copyWith(fontSize: 17, height: 1.9)),
          const SizedBox(height: 4),
          Text('${x['src']}', textAlign: TextAlign.center, style: mutedStyle.copyWith(fontSize: 12)),
        ]),
      );

  /// The dua, with the matter in brackets after each «هذا الأمر» (or where to name it, while none is written).
  Widget _dua(Map dua) {
    final parts = istikharaParts('${dua['text']}');
    final m = ctl.text.trim();
    final base = serifStyle.copyWith(fontSize: 18, height: 2.0);
    final named = base.copyWith(
      color: C.primary,
      fontWeight: FontWeight.w700,
      fontStyle: m.isEmpty ? FontStyle.italic : null,
      backgroundColor: C.primarySoft,
    );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text.rich(
        TextSpan(style: base, children: [
          const TextSpan(text: '«'),
          for (final (i, p) in parts.indexed) ...[
            TextSpan(text: p),
            if (i < parts.length - 1) ...[
              const TextSpan(text: istikharaMatterAt),
              TextSpan(text: ' (${m.isEmpty ? 'وتسمّي حاجتك' : m}) ', style: named),
            ],
          ],
          const TextSpan(text: '»'),
        ]),
        textAlign: TextAlign.center,
      ),
      const SizedBox(height: 4),
      Text('${dua['src']}', textAlign: TextAlign.center, style: mutedStyle.copyWith(fontSize: 12)),
    ]);
  }

  Widget _mine(int i) {
    final x = mine[i];
    Widget pick(String id, String label, IconData icon) {
      final on = x.outcome == id;
      return ChoiceChip(
        avatar: Icon(icon, size: 16, color: on ? Colors.white : C.primary),
        label: Text(label, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5, color: on ? Colors.white : C.text)),
        selected: on,
        showCheckmark: false,
        selectedColor: C.primaryFill,
        backgroundColor: C.card,
        side: BorderSide(color: on ? C.primary : C.border),
        shape: const StadiumBorder(),
        onSelected: (_) {
          HapticFeedback.selectionClick();
          _keep([...mine]..[i] = (matter: x.matter, day: x.day, outcome: on ? null : id));
        },
      );
    }

    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(x.matter, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: C.text, height: 1.5)),
              Text(_dayLabel(x.day), style: mutedStyle.copyWith(fontSize: 12.5)),
            ]),
          ),
          IconButton(tooltip: 'حذف', onPressed: () => _remove(i), icon: Icon(Icons.delete_outline_rounded, color: C.muted)),
        ]),
        const SizedBox(height: S.xs),
        Wrap(spacing: 6, runSpacing: 6, children: [
          pick('easy', 'تيسّر لي', Icons.check_circle_outline_rounded),
          pick('away', 'صُرف عني', Icons.undo_rounded),
        ]),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final d = data;
    if (d == null) return const LoadingPage(title: 'صلاة الاستخارة');
    final border = OutlineInputBorder(borderRadius: BorderRadius.circular(R.button), borderSide: BorderSide(color: C.hairline));
    return AppPage(title: 'صلاة الاستخارة', children: [
      HeroBanner(
        icon: Icons.signpost_rounded,
        kicker: 'طلب الخِيَرة من الله',
        title: 'صلاة الاستخارة',
        subtitle: 'اكتب حاجتك، فتراها في دعاء الاستخارة حيث تسمّيها',
        stats: [if (mine.isNotEmpty) (mine.length, 'استخارة')],
      ),
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('${d['INTRO']}', style: _body),
          _quote(d['HADITH'] as Map),
        ]),
      ),
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('ما حاجتك؟', style: _title),
          const SizedBox(height: S.sm),
          TextField(
            controller: ctl,
            maxLength: 80,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              counterText: '',
              hintText: 'مثلًا: سفري إلى كذا، أو عملي في كذا',
              prefixIcon: Icon(Icons.edit_note_rounded, color: C.primary),
              filled: true,
              fillColor: C.paper,
              border: border,
              enabledBorder: border,
            ),
          ),
        ]),
      ),
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('${d['DUA_H']}', style: _title),
          const SizedBox(height: S.sm),
          _dua(d['DUA'] as Map),
          const SizedBox(height: S.sm),
          Text('${d['OR_SAID']}', style: mutedStyle.copyWith(fontSize: 13.5, height: 1.7)),
        ]),
      ),
      AppButton('سجّل استخارتي', icon: Icons.bookmark_add_rounded, onPressed: ctl.text.trim().isEmpty ? null : _save),
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('${d['HOW_H']}', style: _title),
          for (final (i, t) in (d['HOW'] as List).cast<String>().indexed) _step(i, t),
        ]),
      ),
      if (mine.isNotEmpty) ...[
        const SectionTitle('استخاراتي'),
        for (var i = 0; i < mine.length; i++) _mine(i),
        Text('تبقى استخاراتك على جهازك وحده.', textAlign: TextAlign.center, style: mutedStyle.copyWith(fontSize: 12.5)),
      ],
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('${d['NOTES_H']}', style: _title),
          for (final t in (d['NOTES'] as List).cast<String>()) _bullet(t),
        ]),
      ),
      AppButton('أوقات النهي عن الصلاة', icon: Icons.do_not_disturb_on_outlined, outline: true, onPressed: () => _open('salah-forbidden-times')),
      AppButton('اقرأ المقال كاملًا', icon: Icons.menu_book_rounded, outline: true, onPressed: () => _open('${d['ARTICLE']}')),
      Text('النصوص منقولة كما هي من مقال «صلاة الاستخارة» في «المرجع الديني» في غَرْس.', textAlign: TextAlign.center, style: mutedStyle.copyWith(fontSize: 12.5)),
    ]);
  }
}
