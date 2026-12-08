import 'dart:math' as math;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../data/repo.dart';
import '../theme.dart';
import '../util/ar.dart' show plain;
import '../widgets/share_card.dart';
import '../widgets/ui.dart';

/// «هل تعلم؟»: short facts with their sources (assets/data/did_you_know.json): the Quran, the
/// Seerah, the prophets, the Companions, worship, the holy places and daily manners.
class DidYouKnowScreen extends StatefulWidget {
  /// A fact to open right away (from the home card or the search).
  final String? open;
  /// The section to show first (a CATEGORIES id), such as 'quran' from the Quran tab.
  final String? category;
  const DidYouKnowScreen({super.key, this.open, this.category});
  @override
  State<DidYouKnowScreen> createState() => _DidYouKnowScreenState();
}

class _DidYouKnowScreenState extends State<DidYouKnowScreen> {
  List<Map> facts = [];
  List<Map> cats = [];
  late String? cat = widget.category;
  String q = '';
  final rnd = math.Random();

  @override
  void initState() {
    super.initState();
    Repo.load('did_you_know').then((v) {
      if (!mounted) return;
      setState(() {
        facts = ((v['FACTS'] as List?) ?? const []).cast<Map>();
        cats = ((v['CATEGORIES'] as List?) ?? const []).cast<Map>();
      });
      final f = facts.where((x) => x['id'] == widget.open).firstOrNull;
      if (f != null) WidgetsBinding.instance.addPostFrameCallback((_) => mounted ? _sheet(f) : null);
    });
  }

  String _cat(Object? id) => '${cats.where((c) => c['id'] == id).firstOrNull?['title'] ?? ''}';

  void _copy(Map f) {
    Clipboard.setData(ClipboardData(text: 'هل تعلم؟ ${f['text']}\n(${f['source']})'));
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('نُسخت الفائدة')));
  }

  /// One fact on its own, with «فائدة أخرى» to draw another at random.
  void _sheet(Map first) {
    var f = first;
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(S.lg, 0, S.lg, S.lg),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                Icon(Icons.tips_and_updates_rounded, color: C.sky),
                const SizedBox(width: 6),
                Text('هل تعلم؟', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 20, color: C.sky)),
                const Spacer(),
                Text(_cat(f['c']), style: mutedStyle.copyWith(fontSize: 12)),
              ]),
              const SizedBox(height: S.md),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 260),
                child: Column(
                  key: ValueKey(f['id']),
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('${f['text']}', style: const TextStyle(fontSize: 18, height: 1.9, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 4),
                    Text('${f['source']}', style: mutedStyle.copyWith(color: C.sky)),
                  ],
                ),
              ),
              const SizedBox(height: S.md),
              Row(children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () {
                      HapticFeedback.selectionClick();
                      set(() => f = facts[rnd.nextInt(facts.length)]);
                    },
                    icon: const Icon(Icons.shuffle_rounded),
                    label: const Text('فائدة أخرى'),
                  ),
                ),
                const SizedBox(width: S.sm),
                IconButton.outlined(tooltip: 'نسخ', onPressed: () => _copy(f), icon: const Icon(Icons.copy_rounded)),
                const SizedBox(width: 4),
                IconButton.outlined(
                  tooltip: 'مشاركة كصورة',
                  onPressed: () => shareCard(ctx, ShareContent(label: 'هل تعلم؟', text: '${f['text']}', source: '${f['source']}')),
                  icon: const Icon(Icons.ios_share_rounded),
                ),
              ]),
            ]),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final words = plain(q).split(' ').where((w) => w.isNotEmpty).toList();
    final list = facts.where((f) {
      if (cat != null && f['c'] != cat) return false;
      if (words.isEmpty) return true;
      final key = plain('${f['text']} ${f['source']}');
      return words.every(key.contains);
    }).toList();
    return AppPage(title: 'هل تعلم؟', children: [
      HeroBanner(
        kicker: 'فوائد قصيرة بمصادرها',
        title: 'هل تعلم؟',
        subtitle: 'من القرآن والسيرة وقصص الأنبياء والصحابة والعبادات والآداب، ولكل فائدة دليلها',
        icon: Icons.tips_and_updates_rounded,
        colors: G.sky,
        stats: [(facts.length, 'فائدة'), (cats.length, 'أبواب')],
        child: facts.isEmpty
            ? null
            : AppButton('فائدة عشوائية', icon: Icons.shuffle_rounded, color: C.gold, onPressed: () => _sheet(facts[rnd.nextInt(facts.length)])),
      ),
      TextField(
        decoration: const InputDecoration(hintText: 'ابحث في الفوائد', prefixIcon: Icon(Icons.search_rounded)),
        onChanged: (v) => setState(() => q = v.trim()),
      ),
      ChipBar<String?>(items: [(null, 'الكل'), for (final c in cats) ('${c['id']}', '${c['title']}')], value: cat, onChanged: (v) => setState(() => cat = v)),
      if (list.isEmpty && facts.isNotEmpty) Text('لا توجد فائدة بهذه الكلمات', textAlign: TextAlign.center, style: mutedStyle),
      for (final f in list)
        AppCard(
          onTap: () => _sheet(f),
          padding: const EdgeInsets.fromLTRB(S.lg, S.md, S.sm, S.sm),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(_cat(f['c']), style: TextStyle(color: C.sky, fontWeight: FontWeight.w700, fontSize: 12)),
            Padding(
              padding: const EdgeInsetsDirectional.only(end: S.sm),
              child: Text('${f['text']}', style: const TextStyle(fontSize: 15, height: 1.8, fontWeight: FontWeight.w600)),
            ),
            Row(children: [
              Expanded(child: Text('${f['source']}', style: mutedStyle.copyWith(fontSize: 12))),
              IconButton(tooltip: 'نسخ', visualDensity: VisualDensity.compact, onPressed: () => _copy(f), icon: Icon(Icons.copy_rounded, size: 18, color: C.muted)),
              ShareCardButton(ShareContent(label: 'هل تعلم؟', text: '${f['text']}', source: '${f['source']}'), color: C.sky),
            ]),
          ]),
        ),
    ]);
  }
}

