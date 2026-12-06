import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../data/repo.dart';
import '../services/store.dart';
import '../theme.dart';
import '../util/search_match.dart';
import '../widgets/share_card.dart';
import '../widgets/ui.dart';

String _today() {
  final d = DateTime.now();
  return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}

/// «أعمال بأجور عظيمة»: easy deeds with great rewards, each from an authentic hadith, with a
/// daily «عملتها اليوم» check that resets every day.
class DeedsScreen extends StatefulWidget {
  const DeedsScreen({super.key});
  @override
  State<DeedsScreen> createState() => _DeedsScreenState();
}

class _DeedsScreenState extends State<DeedsScreen> {
  List<Map> sections = [];
  String tab = 'all';
  Set<String> done = {};
  String q = '';

  @override
  void initState() {
    super.initState();
    Repo.load('deeds').then((d) => mounted ? setState(() => sections = (d['sections'] as List).cast<Map>()) : null);
    Store.get<Map>('deedsDone', {}).then((m) => mounted ? setState(() => done = ((m[_today()] as List?) ?? []).cast<String>().toSet()) : null);
  }

  Future<void> _toggle(String title) async {
    HapticFeedback.selectionClick();
    setState(() => done.contains(title) ? done.remove(title) : done.add(title));
    await Store.set('deedsDone', {_today(): done.toList()});
  }

  @override
  Widget build(BuildContext context) {
    final all = [for (final s in sections) ...(s['items'] as List).cast<Map>()];
    final inTab = tab == 'all' ? all : [for (final s in sections.where((s) => s['id'] == tab)) ...(s['items'] as List).cast<Map>()];
    final words = searchWords(q);
    final items = words.isEmpty ? inTab : inTab.where((d) => matchesAll(searchKey('${d['title']} ${d['reward']} ${d['text']}'), words)).toList();
    final now = DateTime.now();
    final pick = all.isEmpty ? null : all[(now.difference(DateTime(now.year)).inDays) % all.length];
    return AppPage(title: 'أعمال بأجور عظيمة', children: [
      HeroBanner(
        kicker: 'من السنة الصحيحة',
        title: 'أعمال يسيرة بأجور عظيمة',
        subtitle: '«لَا تَحْقِرَنَّ مِنَ الْمَعْرُوفِ شَيْئًا» — رواه مسلم',
        icon: Icons.workspace_premium_rounded,
        colors: G.gold,
        stats: [(done.length, 'عملتها اليوم'), (all.length, 'عملًا')],
        child: pick == null
            ? null
            : Container(
                padding: const EdgeInsets.all(S.md),
                decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(R.md)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('عمل اليوم', style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w700, fontSize: 12)),
                  Text(pick['title'], style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16)),
                  Text(pick['reward'], style: const TextStyle(color: Colors.white, fontSize: 13)),
                ]),
              ),
      ),
      TextField(
        onChanged: (v) => setState(() => q = v),
        decoration: InputDecoration(
          hintText: 'ابحث: صدقة، بر الوالدين، الوضوء…',
          prefixIcon: const Icon(Icons.search_rounded),
          filled: true,
          fillColor: C.card,
          isDense: true,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(R.md), borderSide: BorderSide(color: C.border)),
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(R.md), borderSide: BorderSide(color: C.border)),
        ),
      ),
      ChipBar<String>(
        items: [('all', 'الكل'), for (final s in sections) (s['id'] as String, s['title'] as String)],
        value: tab,
        onChanged: (v) => setState(() => tab = v),
      ),
      if (items.isEmpty) Text('لا نتائج — جرّب كلمة أخرى', style: mutedStyle, textAlign: TextAlign.center),
      for (final d in items)
        AppCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Expanded(child: Text(d['title'], style: TextStyle(color: C.primary, fontWeight: FontWeight.w700, fontSize: 16))),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                decoration: BoxDecoration(color: C.goldSoft, borderRadius: BorderRadius.circular(99)),
                child: Text(d['reward'], style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
              ),
            ]),
            const SizedBox(height: S.sm),
            Text(d['text'], textAlign: TextAlign.center, style: serifStyle.copyWith(fontSize: 19)),
            const SizedBox(height: 4),
            Text(d['source'], textAlign: TextAlign.center, style: mutedStyle.copyWith(fontSize: 12)),
            Divider(color: C.border),
            Row(children: [
              Expanded(
                child: TextButton.icon(
                  onPressed: () => _toggle(d['title']),
                  icon: Icon(done.contains(d['title']) ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded, color: C.primary),
                  label: Text(done.contains(d['title']) ? 'عملتها اليوم ✓' : 'عملتها اليوم؟'),
                ),
              ),
              ShareCardButton(ShareContent(label: d['reward'], text: d['text'], source: d['source'])),
            ]),
          ]),
        ),
    ]);
  }
}
