import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';
import '../data/repo.dart';
import '../routes.dart' show go;
import '../services/store.dart';
import '../theme.dart';
import '../widgets/ui.dart';
import 'kin_tools.dart' show fullDateLabel;
import 'learn.dart' show TopicScreen;

// v1.62.3 «وصيتي وحقوقي»: your will, the debts you owe and are owed, and what you hold in trust, in one place
// you can share as text with someone you trust. What the user writes stays on the device; the hadiths and verses
// shown come with their sources from wasiyya.json (copied from the reference articles).

/// The three lists, in the order of the tabs after «الوصية».
const wasiyyaKinds = ['owe', 'owed', 'trust'];

/// Everything is kept under 'wasiyya': {will, willAt (date key), items: [{id, kind, who, what, at, done, forgiven}]}.
List<Map> wasiyyaItems(Map s) => [for (final x in (s['items'] as List?) ?? const []) Map.of(x as Map)];

Map<String, dynamic> wasiyyaAdd(Map s, {required String kind, required String who, required String what, required String day, required String id}) => {
      ...s,
      'items': [
        ...wasiyyaItems(s),
        {'id': id, 'kind': kind, 'who': who.trim(), 'what': what.trim(), 'at': day, 'done': false, 'forgiven': false},
      ],
    };

/// Marks an entry paid, received or returned (done), or, for a debt owed to you, forgiven; false undoes it.
Map<String, dynamic> wasiyyaMark(Map s, String id, {bool? done, bool? forgiven}) => {
      ...s,
      'items': [
        for (final x in wasiyyaItems(s))
          x['id'] == id ? {...x, 'done': ?done, 'forgiven': ?forgiven} : x,
      ],
    };

Map<String, dynamic> wasiyyaRemove(Map s, String id) => {
      ...s,
      'items': [for (final x in wasiyyaItems(s)) if (x['id'] != id) x],
    };

Map<String, dynamic> wasiyyaSetWill(Map s, String text, String day) => {...s, 'will': text.trim(), 'willAt': day};

bool _closed(Map x) => x['done'] == true || x['forgiven'] == true;

/// The entries of one list still open (oldest first), and those settled.
List<Map> wasiyyaOpen(Map s, String kind) => [for (final x in wasiyyaItems(s)) if (x['kind'] == kind && !_closed(x)) x];
List<Map> wasiyyaClosed(Map s, String kind) => [for (final x in wasiyyaItems(s)) if (x['kind'] == kind && _closed(x)) x];

/// Everything still open, as text to send to someone you trust; empty when there is nothing to send.
String wasiyyaText(Map s) {
  final will = '${s['will'] ?? ''}'.trim();
  final parts = <String>[];
  if (will.isNotEmpty) parts.add('الوصية:\n$will');
  for (final (kind, title) in [('owe', 'ديون عليّ لم تُسدَّد:'), ('owed', 'ديون لي عند الناس:'), ('trust', 'أمانات عندي لأصحابها:')]) {
    final l = wasiyyaOpen(s, kind);
    if (l.isEmpty) continue;
    parts.add([title, for (final x in l) kind == 'trust' ? '• ${x['what']}، لـ${x['who']}' : '• ${x['who']}: ${x['what']}'].join('\n'));
  }
  if (parts.isEmpty) return '';
  final at = '${s['willAt'] ?? ''}';
  return [
    'وصيتي وحقوقي',
    if (at.isNotEmpty) 'آخر تعديل للوصية: ${fullDateLabel(at)}',
    '',
    parts.join('\n\n'),
    '',
    '— كُتبت في تطبيق «غَرْس»',
  ].join('\n');
}

String _dayKey(DateTime t) => '${t.year}-${'${t.month}'.padLeft(2, '0')}-${'${t.day}'.padLeft(2, '0')}';

/// The words of each list.
typedef _Words = ({String tab, String title, String who, String what, String done, String doneState, String empty});
const Map<String, _Words> _words = {
  'owe': (tab: 'ديون عليّ', title: 'ديون عليك', who: 'لمن؟', what: 'المبلغ أو الشيء', done: 'سدّدته', doneState: 'سُدِّد', empty: 'لم تسجّل دينًا عليك.'),
  'owed': (tab: 'ديون لي', title: 'ديون لك', who: 'على من؟', what: 'المبلغ أو الشيء', done: 'استلمته', doneState: 'استُلم', empty: 'لم تسجّل دينًا لك عند أحد.'),
  'trust': (tab: 'أمانات', title: 'أمانات عندك', who: 'لمن؟', what: 'ما هي؟', done: 'رددتها', doneState: 'رُدَّت', empty: 'لم تسجّل أمانة عندك.'),
};

class WasiyyaScreen extends StatefulWidget {
  const WasiyyaScreen({super.key});
  @override
  State<WasiyyaScreen> createState() => _WasiyyaScreenState();
}

class _WasiyyaScreenState extends State<WasiyyaScreen> {
  Map<String, dynamic>? state;
  Map? data;
  String tab = 'will';
  final will = TextEditingController();
  final who = TextEditingController();
  final what = TextEditingController();
  bool willSaved = true;

  @override
  void initState() {
    super.initState();
    () async {
      final d = await Repo.load('wasiyya');
      final s = Map<String, dynamic>.from(await Store.get<Map>('wasiyya', const {}));
      if (!mounted) return;
      will.text = '${s['will'] ?? ''}';
      setState(() {
        data = d;
        state = s;
      });
    }();
    will.addListener(() {
      final changed = will.text.trim() != '${state?['will'] ?? ''}';
      if (changed == willSaved) setState(() => willSaved = !changed);
    });
  }

  @override
  void dispose() {
    // A will typed and not saved is kept anyway.
    final s = state;
    if (s != null && will.text.trim() != '${s['will'] ?? ''}') Store.set('wasiyya', wasiyyaSetWill(s, will.text, _dayKey(DateTime.now())));
    will.dispose();
    who.dispose();
    what.dispose();
    super.dispose();
  }

  Future<void> _put(Map<String, dynamic> s) async {
    setState(() => state = s);
    await Store.set('wasiyya', s);
  }

  Future<void> _saveWill() async {
    FocusScope.of(context).unfocus();
    await _put(wasiyyaSetWill(state!, will.text, _dayKey(DateTime.now())));
    setState(() => willSaved = true);
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('حُفظت الوصية ✓')));
  }

  Future<void> _add() async {
    if (who.text.trim().isEmpty || what.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('اكتب الاسم وما هو أولًا')));
      return;
    }
    final now = DateTime.now();
    await _put(wasiyyaAdd(state!, kind: tab, who: who.text, what: what.text, day: _dayKey(now), id: '${now.microsecondsSinceEpoch}'));
    who.clear();
    what.clear();
    if (mounted) FocusScope.of(context).unfocus();
  }

  Future<void> _remove(Map x) async {
    final ok = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Text('حذف «${x['who']}»؟', textAlign: TextAlign.center),
            content: const Text('لا يمكن استرجاعه بعد الحذف.', textAlign: TextAlign.center),
            actionsAlignment: MainAxisAlignment.center,
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
              FilledButton(style: FilledButton.styleFrom(backgroundColor: C.danger), onPressed: () => Navigator.pop(ctx, true), child: const Text('احذف')),
            ],
          ),
        ) ==
        true;
    if (ok) await _put(wasiyyaRemove(state!, '${x['id']}'));
  }

  Future<void> _share() async {
    final s = state!;
    final t = wasiyyaText(will.text.trim() == '${s['will'] ?? ''}' ? s : wasiyyaSetWill(s, will.text, _dayKey(DateTime.now())));
    if (t.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('لا يوجد ما تشاركه بعد')));
      return;
    }
    await SharePlus.instance.share(ShareParams(text: t));
  }

  Future<void> _openArticle(String id) async {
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

  InputDecoration _field(String hint, IconData icon) => InputDecoration(
        counterText: '',
        hintText: hint,
        prefixIcon: Icon(icon, color: C.muted, size: 20),
        filled: true,
        fillColor: C.paper,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(R.button), borderSide: BorderSide(color: C.hairline)),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(R.button), borderSide: BorderSide(color: C.hairline)),
      );

  Widget _quotes(String key) => AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (final (i, q) in ((data!['QUOTES'] as Map)[key] as List).cast<Map>().indexed) ...[
            if (i > 0) Divider(height: S.lg, color: C.hairline),
            Text(
              RegExp(r'^[ء-ي ]+: [٠-٩]').hasMatch('${q['src']}') ? '﴿${q['text']}﴾' : '«${q['text']}»',
              textAlign: TextAlign.center,
              style: RegExp(r'^[ء-ي ]+: [٠-٩]').hasMatch('${q['src']}') ? quranStyle.copyWith(fontSize: 19) : serifStyle.copyWith(fontSize: 18),
            ),
            const SizedBox(height: 4),
            Text('${q['src']}', textAlign: TextAlign.center, style: mutedStyle.copyWith(fontSize: 12)),
          ],
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final s = state;
    if (s == null || data == null) return const LoadingPage(title: 'وصيتي وحقوقي');
    return AppPage(title: 'وصيتي وحقوقي', children: [
      HeroBanner(
        colors: G.dusk,
        icon: Icons.history_edu_rounded,
        kicker: 'اكتبها اليوم',
        title: 'وصيتي وحقوقي',
        subtitle: 'وصيتك، وما عليك وما لك من ديون، والأمانات التي عندك، في مكان واحد تشاركه مع من تثق به',
        stats: [(wasiyyaOpen(s, 'owe').length, 'دين عليك'), (wasiyyaOpen(s, 'owed').length, 'دين لك'), (wasiyyaOpen(s, 'trust').length, 'أمانة')],
      ),
      ChipBar<String>(
        items: [('will', 'الوصية'), for (final k in wasiyyaKinds) (k, _words[k]!.tab)],
        value: tab,
        onChanged: (t) => setState(() => tab = t),
      ),
      if (tab == 'will') ..._willTab(s) else ..._listTab(s, tab),
      AppButton('مشاركة كنص', icon: Icons.ios_share_rounded, outline: true, onPressed: _share),
      Text('يبقى ما تكتبه على جهازك فقط، ولا يخرج منه إلا إذا شاركته أنت.', textAlign: TextAlign.center, style: mutedStyle.copyWith(fontSize: 12.5)),
    ]);
  }

  List<Widget> _willTab(Map s) {
    final at = '${s['willAt'] ?? ''}';
    return [
      _quotes('will'),
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('وصيتك', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: C.text)),
          if (at.isNotEmpty) Text('آخر تعديل: ${fullDateLabel(at)}', style: mutedStyle.copyWith(fontSize: 12.5)),
          const SizedBox(height: S.sm),
          TextField(
            controller: will,
            minLines: 6,
            maxLines: 14,
            maxLength: 4000,
            keyboardType: TextInputType.multiline,
            decoration: _field('اكتب وصيتك هنا…', Icons.edit_note_rounded).copyWith(prefixIcon: null),
          ),
          const SizedBox(height: S.sm),
          Text('أفكار تكتبها', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, color: C.muted)),
          const SizedBox(height: 6),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final p in (data!['WILL_PROMPTS'] as List).cast<String>())
              ActionChip(
                label: Text(p, style: const TextStyle(fontSize: 12.5)),
                onPressed: () {
                  final t = will.text.trimRight();
                  will.text = '${t.isEmpty ? '' : '$t\n'}$p: ';
                  will.selection = TextSelection.collapsed(offset: will.text.length);
                },
              ),
          ]),
          const SizedBox(height: S.md),
          AppButton(willSaved ? 'محفوظة' : 'احفظ الوصية', icon: willSaved ? Icons.check_rounded : Icons.save_rounded, onPressed: willSaved ? null : _saveWill),
        ]),
      ),
      TextButton.icon(
        onPressed: () => _openArticle('${(data!['ARTICLES'] as Map)['will']}'),
        icon: const Icon(Icons.menu_book_rounded, size: 18),
        label: const Text('أحكام الوصية في المرجع الديني'),
      ),
    ];
  }

  List<Widget> _listTab(Map s, String kind) {
    final w = _words[kind]!;
    final open = wasiyyaOpen(s, kind);
    final closed = wasiyyaClosed(s, kind);
    return [
      _quotes(kind),
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('أضف', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: C.text)),
          const SizedBox(height: S.sm),
          TextField(controller: who, maxLength: 60, textInputAction: TextInputAction.next, decoration: _field(w.who, Icons.person_rounded)),
          const SizedBox(height: S.sm),
          TextField(controller: what, maxLength: 120, textInputAction: TextInputAction.done, onSubmitted: (_) => _add(), decoration: _field(w.what, Icons.notes_rounded)),
          const SizedBox(height: S.md),
          AppButton('أضف', icon: Icons.add_rounded, onPressed: _add),
        ]),
      ),
      if (open.isEmpty)
        AppCard(child: Text(w.empty, style: TextStyle(color: C.muted, fontSize: 14, height: 1.7)))
      else ...[
        SectionTitle(w.title),
        for (final x in open) _entry(x, kind, w),
      ],
      if (closed.isNotEmpty) ...[
        const SectionTitle('ما تمّ'),
        for (final x in closed) _entry(x, kind, w),
      ],
      if (kind == 'trust')
        TextButton.icon(
          onPressed: () => _openArticle('${(data!['ARTICLES'] as Map)['trust']}'),
          icon: const Icon(Icons.menu_book_rounded, size: 18),
          label: const Text('الأمانة في المرجع الديني'),
        ),
    ];
  }

  Widget _entry(Map x, String kind, _Words w) {
    final done = x['done'] == true, forgiven = x['forgiven'] == true;
    final closed = done || forgiven;
    final id = '${x['id']}';
    return Opacity(
      opacity: closed ? 0.6 : 1,
      child: AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${x['who']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: C.text, fontWeight: FontWeight.w800, fontSize: 16)),
                Text('${x['what']}', style: TextStyle(color: C.text, fontSize: 14, height: 1.6)),
                Text(
                  closed ? (forgiven ? 'سامحتَ فيه' : w.doneState) : 'سُجِّل في ${fullDateLabel('${x['at']}')}',
                  style: TextStyle(color: closed ? C.primary : C.muted, fontSize: 12.5, fontWeight: closed ? FontWeight.w700 : FontWeight.w500),
                ),
              ]),
            ),
            IconButton(tooltip: 'حذف', onPressed: () => _remove(x), icon: Icon(Icons.delete_outline_rounded, color: C.muted)),
          ]),
          const SizedBox(height: S.sm),
          if (closed)
            AppButton('تراجع', icon: Icons.undo_rounded, outline: true, onPressed: () => _put(wasiyyaMark(state!, id, done: false, forgiven: false)))
          else
            Row(children: [
              Expanded(child: AppButton(w.done, icon: Icons.check_rounded, onPressed: () => _put(wasiyyaMark(state!, id, done: true)))),
              if (kind == 'owed') ...[
                const SizedBox(width: S.sm),
                Expanded(child: AppButton('سامحته', icon: Icons.volunteer_activism_rounded, outline: true, onPressed: () => _put(wasiyyaMark(state!, id, forgiven: true)))),
              ],
            ]),
        ]),
      ),
    );
  }
}
