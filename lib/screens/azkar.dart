import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../data/repo.dart';
import '../routes.dart';
import '../services/tracker.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../widgets/ui.dart';
import 'hisn.dart';
import 'tasbih.dart';

/// Adhkar tab: morning/evening cards, the other collections, and Hisn al-Muslim.
class AzkarScreen extends StatefulWidget {
  const AzkarScreen({super.key});
  @override
  State<AzkarScreen> createState() => _AzkarScreenState();
}

class _AzkarScreenState extends State<AzkarScreen> {
  List<dynamic> cats = [];

  @override
  void initState() {
    super.initState();
    Repo.azkar().then((c) => mounted ? setState(() => cats = c) : null);
  }

  @override
  Widget build(BuildContext context) {
    final morning = cats.where((c) => c['id'] == 'morning').firstOrNull;
    final evening = cats.where((c) => c['id'] == 'evening').firstOrNull;
    final rest = cats.where((c) => c['id'] != 'morning' && c['id'] != 'evening').toList();
    return Scaffold(
      appBar: AppBar(title: const Text('الأذكار')),
      body: ListView(padding: const EdgeInsets.fromLTRB(S.lg, S.sm, S.lg, 40), children: [
        if (morning != null && evening != null)
          Row(children: [
            Expanded(child: _BigCard(cat: morning, colors: G.gold, icon: Icons.wb_sunny_rounded)),
            const SizedBox(width: S.sm),
            Expanded(child: _BigCard(cat: evening, colors: G.night, icon: Icons.nightlight_round)),
          ]),
        const SizedBox(height: S.md),
        TileGrid([
          for (final c in rest) Tile(icon: iconFor(c['icon']), label: c['title'], onTap: () => go(context, AzkarReader(id: c['id']))),
          Tile(icon: Icons.fingerprint_rounded, label: 'المسبحة', tint: C.gold, bg: C.goldSoft, onTap: () => go(context, const TasbihScreen())),
        ]),
        const SectionTitle('حصن المسلم كاملًا'),
        const SizedBox(height: S.sm),
        AppCard(
          onTap: () => go(context, const HisnScreen()),
          child: Row(children: [
            const IconCircle(Icons.shield_rounded),
            const SizedBox(width: S.md),
            const Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('حصن المسلم', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 17)),
                Text('أذكار اليوم والليلة وكل المناسبات، مع الاستماع لكل ذكر', style: mutedStyle),
              ]),
            ),
            const Icon(Icons.chevron_left_rounded, color: C.muted),
          ]),
        ),
      ]),
    );
  }
}

class _BigCard extends StatelessWidget {
  final dynamic cat;
  final List<Color> colors;
  final IconData icon;
  const _BigCard({required this.cat, required this.colors, required this.icon});
  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => go(context, AzkarReader(id: cat['id'])),
      child: Container(
        height: 130,
        padding: const EdgeInsets.all(S.lg),
        decoration: BoxDecoration(gradient: LinearGradient(colors: colors, begin: Alignment.topRight, end: Alignment.bottomLeft), borderRadius: BorderRadius.circular(R.lg), boxShadow: raisedShadow),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, color: Colors.white, size: 30),
          const Spacer(),
          Text(cat['title'], style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 18)),
          Text(arCount((cat['items'] as List).length, dhikrsN), style: const TextStyle(color: Colors.white70, fontSize: 12.5)),
        ]),
      ),
    );
  }
}

/// One collection, read dhikr by dhikr with a counter (tap the card to count).
class AzkarReader extends StatefulWidget {
  final String id;
  const AzkarReader({super.key, required this.id});
  @override
  State<AzkarReader> createState() => _AzkarReaderState();
}

class _AzkarReaderState extends State<AzkarReader> {
  dynamic cat;
  List<int> left = [];

  @override
  void initState() {
    super.initState();
    Repo.azkar().then((all) {
      final c = all.firstWhere((x) => x['id'] == widget.id, orElse: () => all.first);
      if (mounted) setState(() => (cat = c, left = [for (final i in c['items']) (i['count'] ?? 1) as int]));
    });
  }

  void _tap(int i) {
    if (left[i] == 0) return;
    HapticFeedback.selectionClick();
    setState(() => left[i]--);
    if (left.every((x) => x == 0)) {
      if (widget.id == 'morning' || widget.id == 'evening') Tracker.toggleHabit(dateKey(), '${widget.id}Azkar');
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('أتممت الأذكار — تقبّل الله منك 🤍')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = cat;
    if (c == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    final items = c['items'] as List;
    final done = left.where((x) => x == 0).length;
    return AppPage(
      title: c['title'],
      children: [
        LinearProgressIndicator(value: items.isEmpty ? 0 : done / items.length, color: C.gold, backgroundColor: C.goldSoft, minHeight: 6, borderRadius: BorderRadius.circular(99)),
        for (var i = 0; i < items.length; i++)
          AppCard(
            onTap: () => _tap(i),
            color: left[i] == 0 ? C.primarySoft : C.card,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(items[i]['text'], style: serifStyle),
              if (items[i]['note'] != null) Padding(padding: const EdgeInsets.only(top: 4), child: Text(items[i]['note'], style: mutedStyle)),
              const SizedBox(height: S.sm),
              Row(children: [
                if (items[i]['fadl'] != null) Expanded(child: Text(items[i]['fadl'], style: mutedStyle.copyWith(color: C.gold))) else const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  decoration: BoxDecoration(color: left[i] == 0 ? C.primary : C.goldSoft, borderRadius: BorderRadius.circular(99)),
                  child: Text(
                    left[i] == 0 ? '✓ تم' : 'متبقٍ ${toAr(left[i])}',
                    style: TextStyle(fontWeight: FontWeight.w700, color: left[i] == 0 ? Colors.white : C.primary),
                  ),
                ),
              ]),
            ]),
          ),
      ],
    );
  }
}
