import 'package:material_ui/material_ui.dart';
import '../data/repo.dart';
import '../routes.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../widgets/ui.dart';
import 'about.dart' show appVersion;

const additionsN = Noun('إضافة واحدة', 'إضافتان', 'إضافات', 'إضافة');

const _months = ['يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو', 'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر'];

/// «٨ ديسمبر ٢٠٢٦» from «2026-12-08».
String changelogDate(String iso) {
  final d = DateTime.tryParse(iso);
  return d == null ? '' : '${toAr(d.day)} ${_months[d.month - 1]} ${toAr(d.year)}';
}

List<Map> changelogVersions(Map d) => ((d['versions'] as List?) ?? const []).cast<Map>();

/// «الجديد في غَرْس»: what each version added since the app became غَرْس (`assets/data/changelog.json`), newest
/// first. The newest version is open and the older ones fold; a line with a place opens it.
class ChangelogScreen extends StatefulWidget {
  const ChangelogScreen({super.key});
  @override
  State<ChangelogScreen> createState() => _ChangelogScreenState();
}

class _ChangelogScreenState extends State<ChangelogScreen> {
  Map? data;
  final open = <int>{0};

  @override
  void initState() {
    super.initState();
    Repo.load('changelog').then((d) => mounted ? setState(() => data = d) : null);
  }

  @override
  Widget build(BuildContext context) {
    final d = data;
    if (d == null) return const LoadingPage(title: 'الجديد في غَرْس');
    final versions = changelogVersions(d);
    final count = versions.fold<int>(0, (n, v) => n + (v['items'] as List).length);
    return AppPage(title: 'الجديد في غَرْس', children: [
      HeroBanner(
        kicker: 'ازرع اليوم ما تحصده غدًا',
        title: 'الجديد في غَرْس',
        subtitle: 'كل ما أضفناه منذ صار التطبيق «غَرْس»، إصدارًا بعد إصدار. اضغط أي سطر لتفتح مكانه.',
        icon: Icons.auto_awesome_rounded,
        stats: [(versions.length, 'إصدارات'), (count, 'إضافات')],
      ),
      for (var i = 0; i < versions.length; i++) _version(versions[i], i),
    ]);
  }

  Widget _version(Map v, int i) {
    final items = (v['items'] as List).cast<Map>();
    final isOpen = open.contains(i);
    final current = v['v'] == appVersion;
    return AppCard(
      padding: EdgeInsets.zero,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        InkWell(
          borderRadius: BorderRadius.circular(R.card),
          onTap: () => setState(() => isOpen ? open.remove(i) : open.add(i)),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(S.md, S.md, S.md, S.md),
            child: Row(children: [
              current ? IconCircle(Icons.auto_awesome_rounded, bg: C.goldSoft, color: C.gold, size: 42) : IconCircle(Icons.history_rounded, size: 42),
              const SizedBox(width: S.md),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${v['title'] ?? ''}', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16, height: 1.4)),
                  const SizedBox(height: 2),
                  Row(children: [
                    Flexible(
                      child: Text('الإصدار ${v['v']}، ${changelogDate('${v['date']}')}، ${arCount(items.length, additionsN)}',
                          maxLines: 1, overflow: TextOverflow.ellipsis, style: mutedStyle.copyWith(fontSize: 12.5)),
                    ),
                    if (current)
                      Container(
                        margin: const EdgeInsetsDirectional.only(start: S.sm),
                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 1),
                        decoration: BoxDecoration(color: C.primarySoft, borderRadius: BorderRadius.circular(99)),
                        child: Text('الحالي', style: TextStyle(color: C.primary, fontWeight: FontWeight.w800, fontSize: 11.5)),
                      ),
                  ]),
                ]),
              ),
              Icon(isOpen ? Icons.expand_less_rounded : Icons.expand_more_rounded, color: C.muted),
            ]),
          ),
        ),
        if (isOpen) ...[
          Divider(height: 1, color: C.hairline),
          for (final it in items) _item(it),
          const SizedBox(height: S.xs),
        ],
      ]),
    );
  }

  Widget _item(Map it) {
    final page = it['route'] == null ? null : routeFor('${it['route']}');
    return InkWell(
      onTap: page == null ? null : () => go(context, page),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: S.md, vertical: 10),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(padding: const EdgeInsets.only(top: 3), child: Icon(Icons.eco_rounded, size: 17, color: C.primary)),
          const SizedBox(width: S.sm),
          Expanded(child: Text('${it['text'] ?? ''}', style: const TextStyle(fontSize: 14.5, height: 1.6))),
          if (page != null) Icon(Icons.chevron_right_rounded, color: C.muted),
        ]),
      ),
    );
  }
}
