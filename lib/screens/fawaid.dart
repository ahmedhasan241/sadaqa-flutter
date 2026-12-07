import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../services/prayer.dart' show gregMonths;
import '../services/store.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../widgets/motion.dart';
import '../widgets/share_card.dart';
import '../widgets/ui.dart';

/// «مفكرة الفوائد»: write down each benefit heard or read (a lesson, a book, an ayah), tag it, find it
/// again, pin the dearest, copy it or share it as an image card, and revisit one at random.
/// Store `fawaid`: [{id, text, source?, tag, at, pinned?}] (on this phone only).

const fawaidTags = ['عامة', 'قرآن وتفسير', 'حديث', 'عقيدة', 'فقه', 'تزكية وأخلاق', 'سيرة وتاريخ'];
const _max = 1500;

/// Without diacritics, alef/ya/ta-marbuta variants unified, lower case — for searching.
String _plain(String s) => stripTashkeel(s).toLowerCase();

String _dateOf(num t) {
  final d = DateTime.fromMillisecondsSinceEpoch(t.toInt());
  return '${toAr(d.day)} ${gregMonths[d.month - 1]} ${toAr(d.year)}';
}

class FawaidScreen extends StatefulWidget {
  const FawaidScreen({super.key});
  @override
  State<FawaidScreen> createState() => _FawaidScreenState();
}

class _FawaidScreenState extends State<FawaidScreen> {
  List<Map<String, dynamic>> list = [];
  final text = TextEditingController(), source = TextEditingController(), search = TextEditingController();
  String tag = fawaidTags.first;
  String? editing, review, confirm;
  String filter = 'all';
  Timer? _confirmTimer;
  final rnd = math.Random();

  @override
  void initState() {
    super.initState();
    Store.get<List>('fawaid', []).then((v) {
      if (!mounted) return;
      setState(() => list = [
            for (final x in v)
              if (x is Map && x['id'] != null && x['text'] != null) Map<String, dynamic>.from(x),
          ]);
    });
  }

  @override
  void dispose() {
    _confirmTimer?.cancel();
    text.dispose();
    source.dispose();
    search.dispose();
    super.dispose();
  }

  void _store(List<Map<String, dynamic>> next) {
    setState(() => list = next);
    Store.set('fawaid', next);
  }

  void _say(String m) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(m), duration: const Duration(milliseconds: 2200)));
  }

  void _submit() {
    final t = text.text.trim();
    if (t.isEmpty) return;
    final src = source.text.trim();
    if (editing != null) {
      _store([
        for (final f in list)
          if (f['id'] == editing)
            ({...f, 'text': t, 'tag': tag}
              ..remove('source')
              ..addAll({if (src.isNotEmpty) 'source': src}))
          else
            f,
      ]);
      _say('حُفظ التعديل');
    } else {
      final now = DateTime.now().millisecondsSinceEpoch;
      _store([
        {'id': '$now', 'text': t, if (src.isNotEmpty) 'source': src, 'tag': tag, 'at': now},
        ...list,
      ]);
      _say('أُضيفت الفائدة، بارك الله فيك');
    }
    HapticFeedback.mediumImpact();
    FocusScope.of(context).unfocus();
    setState(() {
      text.clear();
      source.clear();
      editing = null;
    });
  }

  void _cancelEdit() => setState(() {
        editing = null;
        text.clear();
        source.clear();
      });

  void _edit(Map f) {
    setState(() {
      editing = '${f['id']}';
      text.text = '${f['text']}';
      source.text = '${f['source'] ?? ''}';
      tag = fawaidTags.contains(f['tag']) ? '${f['tag']}' : fawaidTags.first;
    });
    // Back up to the form.
    final c = PrimaryScrollController.maybeOf(context);
    if (c != null && c.hasClients && c.positions.length == 1) {
      final still = MediaQuery.of(context).disableAnimations;
      still ? c.jumpTo(0) : c.animateTo(0, duration: const Duration(milliseconds: 450), curve: Curves.easeOutCubic);
    }
  }

  /// First tap asks («تأكيد الحذف» for 3 seconds), the second deletes.
  void _remove(String id) {
    _confirmTimer?.cancel();
    if (confirm != id) {
      setState(() => confirm = id);
      _confirmTimer = Timer(const Duration(seconds: 3), () {
        if (mounted && confirm == id) setState(() => confirm = null);
      });
      return;
    }
    _store([for (final f in list) if (f['id'] != id) f]);
    setState(() {
      confirm = null;
      if (review == id) review = null;
      if (editing == id) {
        editing = null;
        text.clear();
        source.clear();
      }
    });
    _say('حُذفت الفائدة');
  }

  void _pin(String id) {
    HapticFeedback.selectionClick();
    _store([for (final f in list) f['id'] == id ? {...f, 'pinned': f['pinned'] != true} : f]);
  }

  void _another() {
    if (list.isEmpty) return;
    final pool = list.length > 1 ? [for (final f in list) if (f['id'] != review) f] : list;
    setState(() => review = '${pool[rnd.nextInt(pool.length)]['id']}');
  }

  void _share(Map f) => shareCard(
        context,
        ShareContent(label: 'فائدة', text: '${f['text']}', source: '${f['source'] ?? 'مفكرة الفوائد'}', font: CardFont.serif),
      );

  Future<void> _copy(Map f) async {
    await Clipboard.setData(ClipboardData(text: '${f['text']}${f['source'] != null ? '\n(${f['source']})' : ''}'));
    if (mounted) _say('نُسخت الفائدة');
  }

  InputDecoration _field(String hint, {Widget? prefix}) => InputDecoration(
        hintText: hint,
        counterText: '',
        prefixIcon: prefix,
        filled: true,
        fillColor: C.paper,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: S.md, vertical: S.md),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(R.md), borderSide: BorderSide(color: C.border)),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(R.md), borderSide: BorderSide(color: C.border)),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(R.md), borderSide: BorderSide(color: C.primary, width: 1.5)),
      );

  @override
  Widget build(BuildContext context) {
    final counts = [
      for (final t in fawaidTags)
        if (list.where((f) => f['tag'] == t).length case final n when n > 0) (t, n),
    ];
    // With one tag left the chips hide, so the filter must not stay on a tag that hides everything.
    final tagFilter = counts.length > 1 ? filter : 'all';
    final needle = _plain(search.text.trim());
    num atOf(Map f) => (f['at'] as num?) ?? 0;
    final shown = [
      for (final f in list)
        if ((tagFilter == 'all' || f['tag'] == tagFilter) && (needle.isEmpty || _plain('${f['text']} ${f['source'] ?? ''}').contains(needle))) f,
    ]..sort((a, b) {
        final p = (b['pinned'] == true ? 1 : 0) - (a['pinned'] == true ? 1 : 0);
        return p != 0 ? p : atOf(b).compareTo(atOf(a));
      });
    final reviewed = list.where((f) => f['id'] == review).firstOrNull;
    final pinned = list.where((f) => f['pinned'] == true).length;

    return AppPage(title: 'مفكرة الفوائد', children: [
      HeroBanner(
        kicker: 'اكتب ما تتعلّمه حتى لا تنساه',
        title: 'مفكرة الفوائد',
        subtitle: 'اكتب كل فائدة تسمعها أو تقرؤها: من درس أو كتاب أو آية، وارجع إليها متى شئت',
        icon: Icons.edit_note_rounded,
        stats: [(list.length, 'فائدة'), (pinned, 'مثبّتة')],
      ),
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(editing != null ? 'تعديل الفائدة' : 'فائدة جديدة', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: C.primary)),
          const SizedBox(height: S.sm),
          TextField(
            controller: text,
            minLines: 4,
            maxLines: 10,
            maxLength: _max,
            keyboardType: TextInputType.multiline,
            style: TextStyle(fontSize: 15, height: 1.75, color: C.text),
            decoration: _field('ماذا تعلّمت اليوم؟'),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: S.sm),
          TextField(
            controller: source,
            maxLength: 120,
            style: TextStyle(fontSize: 15, color: C.text),
            decoration: _field('المصدر (اختياري): كتاب، درس، شيخ…', prefix: Icon(Icons.bookmark_border_rounded, size: 20, color: C.muted)),
          ),
          const SizedBox(height: S.sm),
          ChipBar<String>(items: [for (final t in fawaidTags) (t, t)], value: tag, onChanged: (t) => setState(() => tag = t)),
          const SizedBox(height: S.md),
          Row(children: [
            Expanded(
              child: AppButton(
                editing != null ? 'احفظ التعديل' : 'أضف الفائدة',
                icon: editing != null ? Icons.check_rounded : Icons.add_rounded,
                onPressed: text.text.trim().isEmpty ? null : _submit,
              ),
            ),
            if (editing != null) ...[
              const SizedBox(width: S.sm),
              SizedBox(width: 110, child: AppButton('إلغاء', outline: true, onPressed: _cancelEdit)),
            ],
          ]),
        ]),
      ),
      if (list.isNotEmpty)
        AppCard(
          color: C.goldSoft,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Icon(Icons.auto_awesome_rounded, size: 18, color: C.gold),
              const SizedBox(width: 6),
              Expanded(child: Text('راجع فائدة', maxLines: 1, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: C.text))),
              PressScale(
                scale: 0.94,
                onTap: _another,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: S.md, vertical: 4),
                  decoration: BoxDecoration(color: C.card, borderRadius: BorderRadius.circular(99)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Text(reviewed != null ? 'فائدة أخرى' : 'اعرض فائدة', maxLines: 1, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: C.primary)),
                    const SizedBox(width: 4),
                    Icon(Icons.shuffle_rounded, size: 16, color: C.primary),
                  ]),
                ),
              ),
            ]),
            const SizedBox(height: S.sm),
            if (reviewed != null)
              Pop(
                key: ValueKey('review${reviewed['id']}'),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${reviewed['text']}', style: serifStyle.copyWith(fontSize: 18, height: 1.8)),
                  if ('${reviewed['source'] ?? ''}'.isNotEmpty) Text('${reviewed['source']}', style: mutedStyle.copyWith(fontSize: 12.5)),
                ]),
              )
            else
              Text('المراجعة تثبّت العلم: اعرض فائدة كتبتَها من قبل وتذكّرها.', style: mutedStyle.copyWith(fontSize: 12.5)),
          ]),
        ),
      if (list.isNotEmpty) ...[
        SectionTitle('فوائدي (${toAr(list.length)})'),
        if (list.length > 4)
          TextField(
            controller: search,
            onChanged: (_) => setState(() {}),
            style: TextStyle(fontSize: 15, color: C.text),
            decoration: InputDecoration(
              hintText: 'ابحث في فوائدك',
              isDense: true,
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: search.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'مسح',
                      onPressed: () => setState(search.clear),
                      icon: Icon(Icons.cancel_rounded, size: 18, color: C.muted),
                    ),
              filled: true,
              fillColor: C.card,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(99), borderSide: BorderSide(color: C.border)),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(99), borderSide: BorderSide(color: C.border)),
            ),
          ),
        if (counts.length > 1)
          ChipBar<String>(
            items: [('all', 'الكل (${toAr(list.length)})'), for (final (t, n) in counts) (t, '$t (${toAr(n)})')],
            value: tagFilter,
            onChanged: (v) => setState(() => filter = v),
          ),
      ],
      if (list.isEmpty)
        AppCard(
          child: Column(children: [
            Icon(Icons.edit_note_rounded, size: 40, color: C.muted),
            const SizedBox(height: S.sm),
            Text('لم تكتب فوائد بعد. ابدأ بأول فائدة سمعتها اليوم، ولو كانت جملة واحدة.', textAlign: TextAlign.center, style: mutedStyle.copyWith(fontSize: 12.5)),
          ]),
        ),
      if (list.isNotEmpty && shown.isEmpty) Text('لا نتائج.', textAlign: TextAlign.center, style: mutedStyle.copyWith(fontSize: 12.5)),
      for (final f in shown) _card(f),
      Text('فوائدك محفوظة على هذا الجهاز فقط.', textAlign: TextAlign.center, style: mutedStyle.copyWith(fontSize: 12.5)),
    ]);
  }

  Widget _card(Map<String, dynamic> f) {
    final id = '${f['id']}';
    final pinned = f['pinned'] == true;
    final src = '${f['source'] ?? ''}';
    final at = f['at'] as num?;
    return AnimatedContainer(
      key: ValueKey('faida$id'),
      duration: const Duration(milliseconds: 220),
      padding: const EdgeInsets.all(S.lg),
      decoration: BoxDecoration(
        color: C.card,
        borderRadius: BorderRadius.circular(R.lg),
        border: pinned ? Border.all(color: C.gold, width: 1.5) : (C.dark ? Border.all(color: C.border) : null),
        boxShadow: C.dark ? null : cardShadow,
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: S.sm, vertical: 2),
            decoration: BoxDecoration(color: C.primarySoft, borderRadius: BorderRadius.circular(99)),
            child: Text('${f['tag'] ?? ''}', maxLines: 1, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12, color: C.primary)),
          ),
          const SizedBox(width: S.sm),
          Expanded(child: Text(at == null ? '' : _dateOf(at), maxLines: 1, overflow: TextOverflow.ellipsis, style: mutedStyle.copyWith(fontSize: 12.5))),
          if (pinned) Icon(Icons.push_pin_rounded, size: 16, color: C.gold),
        ]),
        const SizedBox(height: 6),
        Text('${f['text']}', style: serifStyle.copyWith(fontSize: 18, height: 1.8)),
        if (src.isNotEmpty) Text(src, style: mutedStyle.copyWith(fontSize: 12.5)),
        const SizedBox(height: 6),
        Wrap(spacing: 4, runSpacing: 4, children: [
          _Action(icon: pinned ? Icons.push_pin_rounded : Icons.push_pin_outlined, label: pinned ? 'إلغاء التثبيت' : 'ثبّت', onTap: () => _pin(id)),
          _Action(icon: Icons.image_outlined, label: 'بطاقة', onTap: () => _share(f)),
          _Action(icon: Icons.copy_rounded, label: 'نسخ', onTap: () => _copy(f)),
          _Action(icon: Icons.edit_outlined, label: 'تعديل', onTap: () => _edit(f)),
          _Action(icon: Icons.delete_outline_rounded, label: confirm == id ? 'تأكيد الحذف' : 'حذف', danger: confirm == id, onTap: () => _remove(id)),
        ]),
      ]),
    );
  }
}

class _Action extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool danger;
  const _Action({required this.icon, required this.label, required this.onTap, this.danger = false});
  @override
  Widget build(BuildContext context) {
    final color = danger ? C.rose : C.muted;
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: PressScale(
        scale: 0.94,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: S.sm, vertical: 4),
          decoration: BoxDecoration(color: danger ? C.roseSoft : Colors.transparent, borderRadius: BorderRadius.circular(99)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 17, color: color),
            const SizedBox(width: 4),
            Text(label, maxLines: 1, style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5, color: color)),
          ]),
        ),
      ),
    );
  }
}
