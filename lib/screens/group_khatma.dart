import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';
import '../routes.dart';
import '../services/api.dart';
import '../services/store.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../widgets/ui.dart';
import 'mushaf.dart';
import 'surah_tools.dart' show SurahData;

/// «ختمة جماعية» (v1.61): a khatma read together for someone who died. Whoever starts it shares a
/// link; each reader takes a juz', reads it and marks it read. The link opens on the site for anyone
/// without the app, and in the app through «انضم برابط ختمة». When all thirty are read, the khatma is
/// complete and the next one can start on the same link.

const khatmaSite = 'https://sadaqa-zeta.vercel.app/khatma/';

/// The khatmas this phone started or opened, newest first: {code, name, gender, serverId?, localId?}.
class GroupKhatmas {
  static const _key = 'groupKhatmas';

  static Future<List<Map<String, dynamic>>> all() async => [for (final x in await Store.get<List>(_key, [])) Map<String, dynamic>.from(x as Map)];

  /// Keeps [view] (a khatma as the server shows it) in the list, with the «أحبابي» entry it was started from.
  static Future<void> remember(Map view, {String? localId}) async {
    final list = await all();
    final old = list.where((x) => x['code'] == view['code']).firstOrNull;
    list.removeWhere((x) => x['code'] == view['code']);
    list.insert(0, {
      'code': view['code'],
      'name': view['name'],
      'gender': view['gender'],
      'serverId': ?view['deceasedId'],
      'localId': ?(localId ?? old?['localId']),
    });
    await Store.set(_key, list.take(30).toList());
  }

  static Future<void> forget(String code) async => Store.set(_key, (await all())..removeWhere((x) => x['code'] == code));

  /// The khatma already started for this person, if any.
  static Future<Map<String, dynamic>?> forPerson({int? serverId, String? localId}) async =>
      (await all()).where((x) => (serverId != null && x['serverId'] == serverId) || (localId != null && x['localId'] == localId)).firstOrNull;

  /// The code in a pasted link («…/khatma/abcd2345») or a bare code.
  static String? codeIn(String text) {
    final t = text.trim().toLowerCase();
    final m = RegExp(r'khatma/([a-z0-9]{6,12})').firstMatch(t) ?? RegExp(r'^([a-z0-9]{6,12})$').firstMatch(t);
    return m?.group(1);
  }
}

/// From a dua page: opens this person's khatma, or starts one after saying what it is.
Future<void> openGroupKhatma(BuildContext context, Map person) async {
  final published = person['public'] == true || person['publicStatus'] == 'approved';
  final serverId = published ? person['serverId'] as int? : null;
  final localId = person['public'] == true ? null : '${person['id']}';
  final have = await GroupKhatmas.forPerson(serverId: serverId, localId: localId);
  if (!context.mounted) return;
  if (have != null) return go(context, GroupKhatmaScreen(code: have['code'] as String));
  final male = person['gender'] != 'f';
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      icon: Icon(Icons.menu_book_rounded, color: C.gold, size: 40),
      title: Text('ختمة جماعية لـ${person['name']}', textAlign: TextAlign.center),
      content: Text('تبدأ ختمة يشارك فيها أهلك وأصحابك برابط: كل واحد يختار جزءًا يقرؤه، ويسجّل أنه قرأه، حتى تتم الثلاثون جزءًا وتُهدى ${male ? 'له' : 'لها'}.',
          textAlign: TextAlign.center, style: bodyStyle),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('ابدأ الختمة')),
      ],
    ),
  );
  if (ok != true || !context.mounted) return;
  try {
    final v = await Api.khatmaCreate(name: '${person['name']}', gender: male ? 'm' : 'f', deceasedId: serverId);
    await GroupKhatmas.remember(v, localId: localId);
    if (context.mounted) await go(context, GroupKhatmaScreen(code: v['code'] as String, initial: v));
  } catch (e) {
    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(apiErrorMessage(e))));
  }
}

/// «انضم برابط ختمة»: paste the link someone shared.
Future<void> joinGroupKhatma(BuildContext context) async {
  final field = TextEditingController();
  String? error;
  final code = await showDialog<String>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) => AlertDialog(
        title: const Text('انضم لختمة جماعية'),
        content: TextField(
          controller: field,
          autofocus: true,
          textDirection: TextDirection.ltr,
          decoration: InputDecoration(hintText: 'الصق رابط الختمة هنا', errorText: error),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
          FilledButton(
            onPressed: () {
              final c = GroupKhatmas.codeIn(field.text);
              if (c == null) return set(() => error = 'هذا ليس رابط ختمة');
              Navigator.pop(ctx, c);
            },
            child: const Text('افتح الختمة'),
          ),
        ],
      ),
    ),
  );
  if (code != null && context.mounted) await go(context, GroupKhatmaScreen(code: code));
}

class GroupKhatmaScreen extends StatefulWidget {
  final String code;
  /// The khatma as the server just returned it (when it was started here), shown before the first load.
  final Map? initial;
  const GroupKhatmaScreen({super.key, required this.code, this.initial});
  @override
  State<GroupKhatmaScreen> createState() => _GroupKhatmaScreenState();
}

class _GroupKhatmaScreenState extends State<GroupKhatmaScreen> {
  Map? k;
  String error = '';
  bool busy = false;

  bool get male => k?['gender'] != 'f';
  String h(String m, String f) => male ? m : f;
  List get parts => (k?['parts'] as List?) ?? const [];
  int get done => ((k?['done'] ?? 0) as num).toInt();

  @override
  void initState() {
    super.initState();
    k = widget.initial;
    _load();
  }

  Future<void> _load() async {
    try {
      final v = await Api.khatma(widget.code);
      await GroupKhatmas.remember(v);
      if (mounted) setState(() => (k = v, error = ''));
    } catch (e) {
      if (mounted) setState(() => error = e is ApiError && e.code == 'not_found' ? 'هذه الختمة غير موجودة' : apiErrorMessage(e));
    }
  }

  Future<void> _act(String action, [int? juz]) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      final v = await Api.khatmaAct(widget.code, action, juz);
      if (mounted) setState(() => k = v);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(apiErrorMessage(e))));
      await _load();
    }
    if (mounted) setState(() => busy = false);
  }

  void _share() {
    final v = k;
    if (v == null) return;
    SharePlus.instance.share(ShareParams(
      text: '📖 ختمة جماعية لروح ${v['name']} ${h('رحمه الله', 'رحمها الله')}\nاختر جزءًا تقرؤه، وسجّل أنك قرأته:\n$khatmaSite${v['code']}',
    ));
  }

  Future<void> _openJuz(int juz) async {
    final d = await SurahData.load();
    final page = d.juzStarts.firstWhere((x) => x.$1 == juz).$2;
    if (mounted) await go(context, MushafScreen(page: page));
  }

  void _sheet(Map p) {
    final juz = p['juz'] as int;
    final state = p['state'] as String;
    final mine = p['mine'] == true;
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (ctx) {
        Widget item(IconData icon, String label, VoidCallback onTap, {Color? color}) => ListTile(
              leading: Icon(icon, color: color ?? C.primary),
              title: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
              onTap: () {
                Navigator.pop(ctx);
                onTap();
              },
            );
        return SafeArea(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('الجزء ${toAr(juz)}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 18)),
            const SizedBox(height: S.sm),
            if (state == 'free') ...[
              item(Icons.bookmark_add_rounded, 'سأقرأ هذا الجزء', () => _act('take', juz)),
              item(Icons.check_circle_rounded, 'قرأته ✓', () => _act('done', juz)),
            ] else if (mine && state == 'taken') ...[
              item(Icons.menu_book_rounded, 'افتح الجزء في المصحف', () => _openJuz(juz)),
              item(Icons.check_circle_rounded, 'قرأته ✓', () => _act('done', juz)),
              item(Icons.undo_rounded, 'اترك الجزء', () => _act('release', juz), color: C.muted),
            ] else if (mine) ...[
              item(Icons.menu_book_rounded, 'افتح الجزء في المصحف', () => _openJuz(juz)),
            ] else
              Padding(
                padding: const EdgeInsets.all(S.lg),
                child: Text(state == 'done' ? 'قُرئ ✓' : 'يقرؤه غيرك الآن', style: mutedStyle),
              ),
            const SizedBox(height: S.md),
          ]),
        );
      },
    );
  }

  Widget _cell(Map p) {
    final state = p['state'] as String;
    final mine = p['mine'] == true;
    final (bg, fg, label) = switch (state) {
      'done' => (C.primary, Colors.white, mine ? 'قرأتُه ✓' : 'قُرئ ✓'),
      'taken' => (mine ? C.goldSoft : C.card, mine ? C.gold : C.muted, mine ? 'جزئي' : 'محجوز'),
      _ => (C.paper, C.text, 'متاح'),
    };
    return InkWell(
      borderRadius: BorderRadius.circular(R.md),
      onTap: busy ? null : () => _sheet(p),
      child: Container(
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(R.md),
          border: Border.all(color: mine ? C.gold : (state == 'done' ? C.primary : C.border), width: mine ? 2 : 1),
        ),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Text(toAr(p['juz']), style: TextStyle(fontWeight: FontWeight.w800, fontSize: 20, color: fg)),
          FittedBox(child: Text(label, maxLines: 1, style: TextStyle(fontSize: 11, color: fg))),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final v = k;
    return Scaffold(
      appBar: AppBar(
        title: const Text('ختمة جماعية'),
        actions: [if (v != null) IconButton(tooltip: 'ادعُ أصحابك للختمة', onPressed: _share, icon: const Icon(Icons.share_rounded))],
      ),
      body: v == null
          ? Center(
              child: error.isEmpty
                  ? const CircularProgressIndicator()
                  : Padding(
                      padding: const EdgeInsets.all(S.xl),
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        Text(error, textAlign: TextAlign.center, style: bodyStyle),
                        const SizedBox(height: S.md),
                        if (error != 'هذه الختمة غير موجودة') AppButton('إعادة المحاولة', onPressed: _load),
                      ]),
                    ),
            )
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(padding: const EdgeInsets.fromLTRB(S.lg, S.sm, S.lg, 40), children: [
                AppCard(
                  child: Column(children: [
                    Text('${v['name']}', textAlign: TextAlign.center, style: const TextStyle(fontFamily: F.serif, fontWeight: FontWeight.w700, fontSize: 26, height: 1.5)),
                    Text(h('رحمه الله', 'رحمها الله'), style: TextStyle(color: C.gold, fontSize: 15)),
                    const SizedBox(height: S.sm),
                    Text('قُرئ ${toAr(done)} من ٣٠ جزءًا', style: const TextStyle(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 6),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(99),
                      child: LinearProgressIndicator(value: done / 30, minHeight: 8, color: C.primary, backgroundColor: C.border),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      [
                        if (((v['completed'] ?? 0) as num) > 0) 'تمّت ${toAr(v['completed'])} ختمة',
                        if (((v['readers'] ?? 0) as num) > 0) 'شارك ${toAr(v['readers'])} قارئ',
                      ].join('، '),
                      style: mutedStyle,
                    ),
                  ]),
                ),
                const SizedBox(height: S.md),
                if (done == 30) ...[
                  AppCard(
                    child: Column(children: [
                      Icon(Icons.verified_rounded, color: C.primary, size: 40),
                      const Text('تمّت الختمة ✓ تقبّل الله', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 17)),
                      const SizedBox(height: S.sm),
                      AppButton('ابدأ ختمة جديدة', icon: Icons.replay_rounded, onPressed: () => _act('next')),
                    ]),
                  ),
                  const SizedBox(height: S.md),
                ],
                AppButton('ادعُ أصحابك للختمة', icon: Icons.share_rounded, color: C.gold, onPressed: _share),
                const SizedBox(height: S.md),
                Text('اضغط جزءًا لتختاره، ثم سجّل أنك قرأته', textAlign: TextAlign.center, style: mutedStyle),
                const SizedBox(height: S.sm),
                GridView.count(
                  crossAxisCount: 5,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                  childAspectRatio: 0.95,
                  children: [for (final p in parts) _cell(p as Map)],
                ),
              ]),
            ),
    );
  }
}
