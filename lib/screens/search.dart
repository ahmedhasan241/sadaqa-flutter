import 'dart:async';
import 'package:flutter/foundation.dart' show compute, debugPrint;
import 'package:material_ui/material_ui.dart';
import '../data/repo.dart';
import '../routes.dart';
import '../services/api.dart';
import '../services/plans.dart';
import '../services/reciters.dart';
import '../services/store.dart';
import '../theme.dart';
import '../util/ar.dart';
import '../util/platform.dart';
import '../util/search_match.dart';
import '../widgets/share_card.dart';
import '../widgets/ui.dart';
import 'azkar.dart';
import 'did_you_know.dart';
import 'duas.dart';
import 'glossary.dart';
import 'hadith.dart';
import 'hadith_reader.dart';
import 'hisn.dart';
import 'learn.dart';
import 'library.dart';
import 'listen.dart';
import 'misc.dart';
import 'mushaf.dart';
import 'plans.dart';
import 'podcasts.dart';
import 'prophets.dart';
import 'feelings.dart';
import 'sahaba.dart';
import 'shamail.dart';
import 'ayat_topics.dart';
import 'sunnah_stories.dart';
import 'tajweed.dart';
import 'quran_stories.dart';
import 'nawawi.dart';
import 'matn.dart' show Matn, MatnLessonScreen, MatnScreen;
import 'quran_duas.dart';
import 'quran_extra.dart' show shortSurah;
import 'seasons.dart';
import 'watch.dart';

/// What the universal search looks through, in the order the chips and sections appear.
enum SearchGroup { places, quran, duas, worship, learn, mutun, glossary, hadith, books, podcasts, lessons, reciters, names, nasiha, facts }

const _groupLook = <SearchGroup, (String, IconData)>{
  SearchGroup.places: ('أقسام التطبيق', Icons.apps_rounded),
  SearchGroup.quran: ('القرآن', Icons.menu_book_rounded),
  SearchGroup.duas: ('الأذكار والأدعية', Icons.volunteer_activism_rounded),
  SearchGroup.worship: ('السنن والمواسم', Icons.wb_twilight_rounded),
  SearchGroup.learn: ('الموسوعة', Icons.local_library_rounded),
  SearchGroup.mutun: ('المتون', Icons.history_edu_rounded),
  SearchGroup.glossary: ('المصطلحات', Icons.translate_rounded),
  SearchGroup.hadith: ('الحديث', Icons.format_quote_rounded),
  SearchGroup.books: ('الكتب', Icons.auto_stories_rounded),
  SearchGroup.podcasts: ('البودكاست', Icons.podcasts_rounded),
  SearchGroup.lessons: ('الدروس', Icons.smart_display_rounded),
  SearchGroup.reciters: ('القرّاء', Icons.mic_rounded),
  SearchGroup.names: ('أسماء الله', Icons.auto_awesome_rounded),
  SearchGroup.nasiha: ('النصائح', Icons.lightbulb_rounded),
  SearchGroup.facts: ('هل تعلم؟', Icons.tips_and_updates_rounded),
};

/// Searched on the server (need the internet); everything else is on the phone.
const _onlineGroups = [SearchGroup.hadith, SearchGroup.books, SearchGroup.podcasts];

enum _Look { place, quran, serif, plain }

/// One thing the search can find, and how to open it.
class _Hit {
  final SearchGroup g;
  final String title, where, sub;
  final _Look look;
  final IconData? icon;
  final String? image;
  /// Long text (an encyclopedia topic's body): when the match is only in it, a snippet is shown.
  final String? body;
  final String? dedupe;
  final void Function(BuildContext) open;
  final String _raw, _rawTitle;
  String key = '', tkey = '';
  String? _snippet;

  _Hit(this.g, this.title, {required this.open, this.where = '', this.sub = '', this.look = _Look.plain, this.icon, this.image, this.body, this.dedupe, String extra = '', String? key, String? tkey})
      : _raw = key == null ? '$title $sub $where $extra ${body ?? ''}' : '',
        _rawTitle = tkey == null ? title : '' {
    if (key != null) this.key = key;
    if (tkey != null) this.tkey = tkey;
  }
}

/// Normalises the raw texts of a batch of hits (run in a background isolate).
List<String> _keysOf(List<String> raw) => [for (final s in raw) searchKey(s)];

/// The offline index: built once per app run, after the search opens, in a few stages so results
/// start showing straight away (the Quran and the encyclopedia join a moment later).
class _Index {
  static final byGroup = <SearchGroup, List<_Hit>>{};
  static final version = ValueNotifier<int>(0);
  static bool _started = false, done = false;
  static int ayat = 0, topics = 0, terms = 0;

  static Future<void> _stage(Future<void> Function(List<_Hit> out) fill) async {
    final out = <_Hit>[];
    try {
      await fill(out);
      final need = [for (final h in out) if (h.key.isEmpty || h.tkey.isEmpty) h];
      final raw = <String>[for (final h in need) ...[h._raw, h._rawTitle]];
      // Normalising thousands of texts is done off the UI thread, so typing never stutters.
      final keys = raw.isEmpty ? const <String>[] : await compute(_keysOf, raw);
      for (var i = 0; i < need.length; i++) {
        if (need[i].key.isEmpty) need[i].key = keys[i * 2];
        if (need[i].tkey.isEmpty) need[i].tkey = keys[i * 2 + 1];
      }
    } catch (e) {
      debugPrint('search index: $e');
    }
    for (final h in out) {
      (byGroup[h.g] ??= []).add(h);
    }
    version.value++;
    await Future<void>.delayed(Duration.zero);
  }

  static Future<void> build() async {
    if (_started) return;
    _started = true;
    await _stage(_basics);
    await _stage(_texts);
    await _stage(_learn);
    await _stage(_stories);
    await _stage(_mutun);
    await _stage(_quran);
    done = true;
    version.value++;
    // Reciters come from the internet (kept on the phone for a week once fetched).
    unawaited(_stage(_reciters));
  }

  static void _path(BuildContext c, String p) {
    final page = routeFor(p);
    if (page != null) go(c, page);
  }

  /// App sections, plans, seasons, the du'a collections and the small offline lists.
  static Future<void> _basics(List<_Hit> out) async {
    for (final (title, kw, icon, href) in searchPlaces) {
      if (!androidAlerts && androidOnlyRoutes.contains(href)) continue;
      out.add(_Hit(SearchGroup.places, title, where: 'قسم في التطبيق', look: _Look.place, icon: icon, extra: kw, dedupe: 'p$title', open: (c) => _path(c, href)));
    }
    for (final p in await loadPlans()) {
      out.add(_Hit(SearchGroup.places, p['title'], where: 'خطة جاهزة', look: _Look.place, icon: Icons.checklist_rounded, extra: p['subtitle'] ?? '', open: (c) => go(c, PlanScreen(id: p['id']))));
    }
    final seasons = (await Repo.load('seasons'))['SEASONS'] as Map;
    for (final e in seasons.entries) {
      final sc = e.value as Map;
      void open(BuildContext c) => go(c, e.key == 'ramadan' ? const RamadanScreen() : SeasonScreen(id: e.key));
      out.add(_Hit(SearchGroup.places, sc['title'], where: 'موسم طاعة', look: _Look.place, icon: Icons.event_rounded, extra: sc['subtitle'] ?? '', open: open));
      for (final a in sc['acts'] as List) {
        out.add(_Hit(SearchGroup.worship, a['title'], where: sc['title'], sub: a['detail'] ?? '', open: open));
      }
    }
    for (final g in (await Repo.load('sunnah_daily'))['groups'] as List) {
      for (final it in g['items'] as List) {
        out.add(_Hit(SearchGroup.worship, it['title'], where: 'السنن اليومية · ${g['title']}', sub: it['detail'] ?? '', extra: 'سنه', open: (c) => _path(c, '/sunnah-daily')));
      }
    }
    final guide = await Repo.load('dua_guide');
    for (final k in const ['times', 'adab']) {
      for (final it in guide[k] as List) {
        out.add(_Hit(SearchGroup.worship, it['title'], where: k == 'times' ? 'أوقات إجابة الدعاء' : 'آداب الدعاء', sub: it['detail'] ?? '', extra: 'دعاء اجابه', open: (c) => _path(c, '/dua-guide')));
      }
    }
    // Names of Allah.
    final asma = await Repo.load('asma');
    final names = asma['ASMA'] as List, meanings = (asma['MEANINGS'] as List?) ?? [];
    for (var i = 0; i < names.length; i++) {
      out.add(_Hit(SearchGroup.names, names[i], where: 'الاسم ${toAr(i + 1)} من أسماء الله الحسنى', sub: i < meanings.length ? meanings[i] : '', open: (c) => go(c, NamesScreen(open: i))));
    }
    // Advice.
    for (final n in await Repo.nasiha()) {
      final quote = n['quote'] is Map ? '${n['quote']['text'] ?? ''} ${n['quote']['source'] ?? ''}' : '';
      out.add(_Hit(SearchGroup.nasiha, n['title'], where: 'مواعظ ونصائح', sub: n['body'] ?? '', extra: '$quote ${n['action'] ?? ''}', open: (c) => go(c, NasihaDetail(item: n))));
    }
    // «هل تعلم؟» facts.
    final dyk = await Repo.load('did_you_know');
    final dykCat = {for (final c in dyk['CATEGORIES'] as List) c['id']: c['title']};
    for (final f in dyk['FACTS'] as List) {
      final t = '${f['text']}';
      out.add(_Hit(SearchGroup.facts, t.length > 70 ? '${t.substring(0, 68)}…' : t, where: 'هل تعلم؟ · ${dykCat[f['c']] ?? ''}', sub: '${f['source']}', extra: t, open: (c) => go(c, DidYouKnowScreen(open: '${f['id']}'))));
    }
    // YouTube lesson channels.
    for (final g in (await Repo.load('channels'))['CHANNEL_GROUPS'] as List) {
      for (final ch in g['channels'] as List) {
        out.add(_Hit(SearchGroup.lessons, ch['name'], where: [ch['about'], g['title']].where((x) => x != null && '$x'.isNotEmpty).join(' · '), look: _Look.place, icon: Icons.smart_display_rounded, open: (c) => go(c, ChannelScreen(channel: ch))));
      }
    }
    // Glossary of terms.
    final gl = await Repo.load('glossary');
    final catTitle = {for (final c in gl['CATEGORIES'] as List) c['id']: c['title']};
    for (final t in gl['TERMS'] as List) {
      out.add(_Hit(SearchGroup.glossary, t['t'], where: 'معجم المصطلحات · ${catTitle[t['c']] ?? ''}', sub: t['d'], open: (c) => go(c, GlossaryScreen(focus: t['t']))));
    }
    terms = (gl['TERMS'] as List).length;
  }

  /// Every dhikr and du'a: daily adhkar, Hisn al-Muslim, Sunnah and Quranic du'as, du'as for the
  /// departed and of the seasons.
  static Future<void> _texts(List<_Hit> out) async {
    String d(String t) => t.length > 60 ? t.substring(0, 60) : t;
    void text(String where, String t, String extra, void Function(BuildContext) open) =>
        out.add(_Hit(SearchGroup.duas, t, where: where, look: _Look.serif, extra: extra, dedupe: d(plain(t)), open: open));
    void place(String title, String where, IconData icon, String extra, void Function(BuildContext) open) =>
        out.add(_Hit(SearchGroup.duas, title, where: where, look: _Look.place, icon: icon, extra: extra, dedupe: 'p$where$title', open: open));

    for (final c in await Repo.azkar()) {
      for (final it in c['items'] as List) {
        text(c['title'], it['text'], '${it['note'] ?? ''} ${it['fadl'] ?? ''}', (ctx) => go(ctx, AzkarReader(id: c['id'])));
      }
    }
    final h = await Repo.hisn();
    for (final g in h['groups'] as List) {
      for (final c in g['chapters'] as List) {
        place(c['title'], 'باب من حصن المسلم · ${g['title']}', Icons.folder_open_rounded, '', (ctx) => go(ctx, HisnChapterScreen(chapter: c)));
        for (final it in c['items'] as List) {
          text('حصن المسلم · ${c['title']}', it['text'], '', (ctx) => go(ctx, HisnChapterScreen(chapter: c)));
        }
      }
    }
    for (final s in await DuaLibrary.sunnah()) {
      place(s.title, 'جوامع الدعاء من السنة', Icons.auto_awesome_rounded, s.sub, (ctx) => go(ctx, DuaShelfScreen(id: 'sunnah', section: s.id)));
      for (final x in s.items) {
        text('جوامع الدعاء · ${x['title']}', x['text'], s.title, (ctx) => go(ctx, DuaShelfScreen(id: 'sunnah', section: s.id)));
      }
    }
    for (final s in (await Repo.load('quran_duas'))['sections'] as List) {
      for (final x in s['items'] as List) {
        text('أدعية القرآن · ${x['title']}', x['text'], '', (ctx) => go(ctx, const QuranDuasScreen()));
      }
    }
    for (final s in await DuaLibrary.deceased()) {
      place(s.title, 'أدعية للميت', Icons.nightlight_round, s.sub, (ctx) => go(ctx, DuaShelfScreen(id: 'deceased', section: s.id)));
      for (final x in s.items) {
        text('أدعية للميت · ${x['title']}', x['text'], '${s.title} ${s.sub} ميت متوفي', (ctx) => go(ctx, DuaShelfScreen(id: 'deceased', section: s.id)));
      }
    }
    for (final s in await DuaLibrary.seasons()) {
      for (final x in s.items) {
        text('${s.title} · ${x['title']}', x['text'], '', (ctx) => go(ctx, DuaShelfScreen(id: 'seasons', section: s.id)));
      }
    }
  }

  /// The encyclopedia: title, summary and the whole text of every topic.
  static Future<void> _learn(List<_Hit> out) async {
    for (final c in await Repo.learnCategories()) {
      for (final t in c['topics'] as List) {
        final body = StringBuffer();
        for (final b in t['blocks'] as List) {
          if (b['text'] != null) body.write('${b['text']} ');
          if (b['source'] != null) body.write('(${b['source']}) ');
          if (b['items'] != null) body.write('${(b['items'] as List).join(' · ')} ');
        }
        out.add(_Hit(SearchGroup.learn, t['title'], where: c['title'], sub: t['summary'] ?? '', body: body.toString(), open: (ctx) => go(ctx, TopicScreen(topic: t))));
        topics++;
      }
    }
  }

  /// The explained texts, verse by verse or a sentence or two at a time: each opens the lesson that
  /// explains it, at that place.
  static Future<void> _mutun(List<_Hit> out) async {
    try {
      for (final m in await Matn.loadAll()) {
        final keys = await compute(_keysOf, [for (final u in m.units) u.join(' ')]);
        for (var u = 0; u < m.units.length; u++) {
          final l = m.lessonFor(u);
          out.add(_Hit(
            SearchGroup.mutun,
            m.text(u),
            where: '${m.title}، ${m.unitName(u)}',
            sub: [m.sectionOf(u), if (l != null) 'شرحه في الدرس ${toAr(l.n)}'].where((x) => x.isNotEmpty).join('، '),
            look: _Look.serif,
            key: keys[u],
            tkey: keys[u],
            open: (c) => go(c, l == null ? MatnScreen(id: m.id) : MatnLessonScreen(id: m.id, expl: l.expl, n: l.n, unit: u)),
          ));
        }
      }
    } catch (_) {}
  }

  /// Prophets' stories, the seerah timeline, deeds with great rewards and the voluntary fasts.
  static Future<void> _stories(List<_Hit> out) async {
    try {
      final ss = ((await Repo.load('sunnah_stories'))['stories'] as List).cast<Map>();
      for (final (i, p) in ss.indexed) {
        final body = [for (final x in (p['sections'] as List? ?? const [])) '${x['title']} ${x['body']}', for (final h in (p['hadith'] as List? ?? const [])) '${h['text']} ${h['source']}', ...(p['lessons'] as List? ?? const [])].join(' ');
        out.add(_Hit(SearchGroup.learn, p['name'] ?? '', where: 'قصص من السنة', sub: p['title'] ?? '', body: '${p['summary'] ?? ''} $body', open: (c) => go(c, sunnahStoryPage(ss, i))));
      }
    } catch (_) {}
    try {
      final sm = await Repo.load('shamail');
      final chapters = shamailChapters(sm);
      for (final (i, c) in chapters.indexed) {
        final items = shamailItems(c);
        out.add(_Hit(SearchGroup.learn, c['title'] ?? '', where: 'الشمائل المحمدية', sub: arCount(items.length, hadithsN), body: [for (final it in items) '${it['text']} ${it['src']}'].join(' '), open: (ctx) => go(ctx, ShamailChapterScreen(chapters: chapters, index: i, sources: '${sm['sources'] ?? ''}'))));
      }
    } catch (_) {}
    for (final book in ayatTopicBooks) {
      try {
        final d = await Repo.load(book.data);
        final items = topicItems(d);
        final groups = topicGroups(d);
        for (final (i, it) in items.indexed) {
          out.add(_Hit(SearchGroup.learn, '${it['title'] ?? ''}', where: [book.title, if (groups[it['g']] != null) groups[it['g']]!].join(' · '), sub: topicRef(it), body: '${it['body'] ?? ''} ${it['lesson'] ?? ''}', open: (ctx) => go(ctx, AyatTopicScreen(book: book, items: items, index: i, groups: groups, sources: '${d['sources'] ?? ''}'))));
        }
      } catch (_) {}
    }
    try {
      final tj = await Repo.load('tajweed');
      final tl = (tj['lessons'] as List).cast<Map>();
      final groups = {for (final g in tj['groups'] as List) g['id']: '${g['title']}'};
      String gTitle(Object? id) => groups[id] ?? '';
      for (final (i, l) in tl.indexed) {
        out.add(_Hit(SearchGroup.learn, l['title'] ?? '', where: 'أحكام التجويد · ${gTitle(l['g'])}', sub: l['letters'] == null ? '' : 'حروفه: ${l['letters']}', body: '${l['body'] ?? ''} ${[for (final e in (l['examples'] as List? ?? const [])) e['note']].join(' ')}', open: (c) => go(c, TajweedLessonScreen(lessons: tl, index: i, groupTitle: gTitle))));
      }
    } catch (_) {}
    try {
      final ps = ((await Repo.load('prophets'))['prophets'] as List).cast<Map>();
      for (final (i, p) in ps.indexed) {
        final body = [for (final x in (p['sections'] as List? ?? const [])) '${x['title']} ${x['body']}', ...(p['lessons'] as List? ?? const [])].join(' ');
        out.add(_Hit(SearchGroup.learn, p['name'] ?? '', where: 'قصص الأنبياء', sub: p['summary'] ?? '', body: body, open: (c) => go(c, ProphetScreen(all: ps, index: i))));
      }
    } catch (_) {}
    try {
      final sr = await Repo.load('seerah');
      for (final ph in (sr['phases'] as List? ?? const []).cast<Map>()) {
        for (final e in (ph['events'] as List? ?? const []).cast<Map>()) {
          out.add(_Hit(SearchGroup.learn, e['title'] ?? '', where: 'السيرة النبوية · ${ph['title']}', sub: e['when'] ?? '', body: '${e['body'] ?? ''} ${e['lesson'] ?? ''}', open: (c) => _path(c, '/seerah')));
        }
      }
      for (final k in const ['wives', 'children', 'battles']) {
        for (final e in (sr[k] as List? ?? const []).cast<Map>()) {
          out.add(_Hit(SearchGroup.learn, e['name'] ?? '', where: 'السيرة النبوية', sub: e['note'] ?? '', open: (c) => _path(c, '/seerah')));
        }
      }
    } catch (_) {}
    try {
      for (final sc in ((await Repo.load('deeds'))['sections'] as List).cast<Map>()) {
        for (final it in (sc['items'] as List).cast<Map>()) {
          out.add(_Hit(SearchGroup.worship, it['title'] ?? '', where: 'أعمال بأجور عظيمة · ${sc['title']}', sub: it['reward'] ?? '', extra: it['text'] ?? '', open: (c) => _path(c, '/deeds')));
        }
      }
    } catch (_) {}
    try {
      for (final t in ((await Repo.load('fasting'))['types'] as List).cast<Map>()) {
        out.add(_Hit(SearchGroup.worship, t['title'] ?? '', where: 'صيام التطوع', sub: t['when'] ?? '', extra: t['virtue'] ?? '', open: (c) => _path(c, '/fasting')));
      }
    } catch (_) {}
    try {
      final sh = ((await Repo.load('sahaba'))['sahaba'] as List).cast<Map>();
      for (final (i, p) in sh.indexed) {
        final body = [for (final x in (p['sections'] as List? ?? const [])) '${x['title']} ${x['body']}', ...(p['lessons'] as List? ?? const [])].join(' ');
        out.add(_Hit(SearchGroup.learn, p['name'] ?? '', where: 'قصص الصحابة', sub: p['title'] ?? '', body: '${p['summary'] ?? ''} $body', open: (c) => go(c, ProphetScreen(all: sh, index: i, readKey: 'sahabaRead', ayatTitle: 'من القرآن', colors: sahabaColors, icon: Icons.groups_rounded, footer: 'المصادر: القرآن الكريم وصحيح السنة وكتب السير المعتمدة. رضي الله عن الصحابة أجمعين.'))));
      }
    } catch (_) {}
    try {
      final fl = ((await Repo.load('feelings'))['feelings'] as List).cast<Map>();
      for (final (i, f) in fl.indexed) {
        out.add(_Hit(SearchGroup.worship, '${f['emoji'] ?? ''} ${f['title'] ?? ''}', where: 'آيات وأدعية لمشاعرك', sub: f['lead'] ?? '', open: (c) => go(c, FeelingScreen(all: fl, index: i))));
      }
    } catch (_) {}
    try {
      final nw = ((await Repo.load('nawawi_sharh'))['hadith'] as List).cast<Map>();
      for (final (i, h) in nw.indexed) {
        out.add(_Hit(SearchGroup.learn, '${h['title'] ?? ''}', where: 'الأربعون النووية · الحديث ${toAr(h['n'] ?? i + 1)}', sub: '${h['text'] ?? ''}', body: '${h['sharh'] ?? ''}', open: (c) => go(c, NawawiHadithScreen(all: nw, index: i))));
      }
    } catch (_) {}
    try {
      final qd = ((await Repo.load('qudsi'))['hadith'] as List).cast<Map>();
      for (final (i, h) in qd.indexed) {
        out.add(_Hit(SearchGroup.learn, '${h['title'] ?? ''}', where: 'الأحاديث القدسية · الحديث ${toAr(h['n'] ?? i + 1)}', sub: '${h['text'] ?? ''}', body: '${h['sharh'] ?? ''}', extra: 'حديث قدسي', open: (c) => go(c, NawawiHadithScreen(all: qd, index: i, set: qudsiSet))));
      }
    } catch (_) {}
    try {
      final qs = ((await Repo.load('quran_stories'))['stories'] as List).cast<Map>();
      for (final (i, p) in qs.indexed) {
        final body = [for (final x in (p['sections'] as List? ?? const [])) '${x['title']} ${x['body']}', ...(p['lessons'] as List? ?? const [])].join(' ');
        out.add(_Hit(SearchGroup.learn, p['name'] ?? '', where: 'قصص القرآن', sub: p['summary'] ?? '', body: body, open: (c) => go(c, quranStoryPage(qs, i))));
      }
    } catch (_) {}
    try {
      for (final it in ((await Repo.load('surah_virtues'))['items'] as List).cast<Map>()) {
        out.add(_Hit(SearchGroup.learn, 'فضل ${it['title'] ?? ''}', where: 'فضائل السور والآيات', sub: it['virtue'] ?? '', open: (c) => _path(c, '/surah-virtues')));
      }
    } catch (_) {}
    try {
      final kd = await Repo.load('kids');
      for (final k in const ['duas', 'adab']) {
        for (final x in (kd[k] as List? ?? const []).cast<Map>()) {
          out.add(_Hit(k == 'duas' ? SearchGroup.duas : SearchGroup.worship, x['title'] ?? '', where: k == 'duas' ? 'ركن الطفل · أدعية' : 'ركن الطفل · آداب', sub: x['text'] ?? x['body'] ?? '', open: (c) => _path(c, '/kids')));
        }
      }
    } catch (_) {}
  }

  /// Every ayah of the Quran, searched in its plain spelling; opens the Mushaf on its page.
  static Future<void> _quran(List<_Hit> out) async {
    final q = await Repo.quran();
    final plainPages = (await Repo.load('quran_search')) as List;
    final keys = await compute(_keysOf, <String>[for (final p in plainPages) for (final a in p as List) a as String]);
    final surahs = [for (final s in q['surahs'] as List) shortSurah(s['name'] as String)];
    final pages = q['pages'] as List;
    // The search spelling puts the basmala before each surah's first ayah; the shown text doesn't.
    final basmala = '${searchKey('بسم الله الرحمن الرحيم')} ';
    var k = 0;
    for (var i = 0; i < pages.length; i++) {
      final page = i + 1;
      for (final a in pages[i] as List) {
        final s = a[0] as int, n = a[1] as int;
        var key = keys[k];
        if (n == 1 && s != 1 && key.startsWith(basmala)) key = key.substring(basmala.length);
        out.add(_Hit(SearchGroup.quran, a[2] as String, where: 'سورة ${surahs[s - 1]}، آية ${toAr(n)}، صفحة ${toAr(page)}', look: _Look.quran, key: key, tkey: key, open: (c) => go(c, MushafScreen(page: page))));
        k++;
      }
    }
    ayat = k;
  }

  static Future<void> _reciters(List<_Hit> out) async {
    final all = await Reciters.all().timeout(const Duration(seconds: 30));
    for (final r in all) {
      final n = r.moshaf.length;
      out.add(_Hit(SearchGroup.reciters, r.name, where: n > 1 ? 'قارئ، ${toAr(n)} تلاوات' : 'قارئ', look: _Look.place, icon: Icons.mic_rounded, extra: r.moshaf.map((m) => m.name).join(' '), open: (c) => go(c, ReciterScreen(reciter: r))));
    }
  }
}

/// Server-side group state.
class _Online {
  final bool loading, failed;
  final int total;
  final List<_Hit> items;
  const _Online({this.loading = false, this.failed = false, this.total = 0, this.items = const []});
}

/// «البحث الشامل»: one search over the whole app — sections, the Quran, every dhikr and du'a, the
/// encyclopedia, the glossary, Names of Allah, advice, lesson channels and reciters on the phone; and
/// hadith, books and podcasts from the server when online.
class UniversalSearchScreen extends StatefulWidget {
  final String? query;
  /// Chip selected on open (e.g. the adhkar tab opens on «الأذكار والأدعية»).
  final SearchGroup? group;
  const UniversalSearchScreen({super.key, this.query, this.group});
  @override
  State<UniversalSearchScreen> createState() => _UniversalSearchScreenState();
}

class _UniversalSearchScreenState extends State<UniversalSearchScreen> {
  final ctl = TextEditingController();
  final scroll = ScrollController();
  SearchGroup? chip;
  String q = '';
  List<String> words = [];
  var res = <SearchGroup, ({int total, List<_Hit> items})>{};
  final online = <SearchGroup, _Online>{};
  List<String> recent = [];
  Timer? _tLocal, _tOnline;
  int _req = 0;

  static const _suggestions = ['الميت', 'الوالدين', 'رمضان', 'ليلة القدر', 'الكرب', 'الهم', 'السفر', 'المطر', 'المريض', 'النوم', 'الاستخارة', 'الأشهر الحرم', 'عرفة', 'الهداية', 'المغفرة', 'الصبر', 'الوضوء', 'التوحيد', 'الحي القيوم', 'الرزق'];

  @override
  void initState() {
    super.initState();
    chip = widget.group;
    _Index.version.addListener(_local);
    WidgetsBinding.instance.addPostFrameCallback((_) => _Index.build());
    Store.get<List>('searchRecent', []).then((r) => mounted ? setState(() => recent = List<String>.from(r)) : null);
    if (widget.query?.trim().isNotEmpty == true) {
      ctl.text = widget.query!.trim();
      _changed(ctl.text, now: true);
    }
  }

  @override
  void dispose() {
    _Index.version.removeListener(_local);
    _tLocal?.cancel();
    _tOnline?.cancel();
    ctl.dispose();
    scroll.dispose();
    super.dispose();
  }

  void _changed(String v, {bool now = false}) {
    setState(() => q = v);
    _tLocal?.cancel();
    _tLocal = Timer(Duration(milliseconds: now ? 0 : 120), _local);
    _tOnline?.cancel();
    _req++;
    if (queryLetters(v) < 3) {
      setState(online.clear);
      return;
    }
    _tOnline = Timer(Duration(milliseconds: now ? 0 : 500), () => _remote(v.trim()));
  }

  /// Offline groups: quick enough to run on every pause in typing.
  void _local() {
    if (!mounted) return;
    final w = searchWords(q);
    final phrase = searchKey(q).trim();
    final out = <SearchGroup, ({int total, List<_Hit> items})>{};
    if (w.isNotEmpty) {
      for (final e in _Index.byGroup.entries) {
        out[e.key] = findIn<_Hit>(e.value, w, key: (h) => h.key, title: (h) => h.tkey, dedupe: (h) => h.dedupe, phrase: phrase, limit: e.key == SearchGroup.quran ? 300 : 150);
      }
    }
    setState(() => (words = w, res = out));
  }

  /// Server groups, once typing settles; each one fails on its own without disturbing the rest.
  Future<void> _remote(String query) async {
    final id = _req;
    setState(() {
      for (final g in _onlineGroups) {
        online[g] = const _Online(loading: true);
      }
    });
    Future<void> one(SearchGroup g, Future<_Online> Function() f) async {
      _Online r;
      try {
        r = await f();
      } on ApiError catch (e) {
        r = e.status == 400 ? const _Online() : const _Online(failed: true);
      } catch (_) {
        r = const _Online(failed: true);
      }
      if (mounted && id == _req) setState(() => online[g] = r);
    }

    unawaited(one(SearchGroup.hadith, () async {
      final r = await Api.hadithSearch(query);
      final items = [
        for (final h in (r['items'] as List? ?? []))
          _Hit(SearchGroup.hadith, '${h['text']}', where: '${h['bookName'] ?? ''} (${toAr(h['number'] ?? '')})${h['grade'] != null ? ' · ${h['grade']}' : ''}', look: _Look.serif, key: '-', tkey: '-', open: (c) => _hadithSheet(c, h as Map)),
      ];
      return _Online(total: ((r['total'] ?? items.length) as num).toInt(), items: items);
    }));
    unawaited(one(SearchGroup.books, () async {
      final r = await Api.call('/api/books?limit=20&q=${Uri.encodeComponent(query)}', cache: false);
      final items = [
        for (final b in (r['items'] as List? ?? []))
          _Hit(SearchGroup.books, '${b['t']}', where: [b['a'] ?? '', if ((b['d'] ?? 0) > 0) 'ت ${toAr(b['d'])}هـ'].where((x) => '$x'.isNotEmpty).join(' · '), look: _Look.place, icon: Icons.menu_book_rounded, key: '-', tkey: '-', open: (c) => go(c, BookScreen(book: b as Map))),
      ];
      return _Online(total: ((r['total'] ?? items.length) as num).toInt(), items: items);
    }));
    unawaited(one(SearchGroup.podcasts, () async {
      final r = await Api.searchCatalog(query);
      final items = [
        for (final p in (r['podcasts'] as List? ?? []))
          _Hit(SearchGroup.podcasts, '${p['title'] ?? ''}', where: 'بودكاست${p['author'] != null ? ' · ${p['author']}' : ''}', look: _Look.place, icon: Icons.podcasts_rounded, image: p['image'], key: '-', tkey: '-', open: (c) => go(c, PodcastScreen(id: p['id']))),
        for (final e in (r['episodes'] as List? ?? []))
          _Hit(SearchGroup.podcasts, '${e['title'] ?? ''}', where: 'حلقة${e['podcastTitle'] != null ? ' · ${e['podcastTitle']}' : ''}', look: _Look.place, icon: (e['videoId'] as String?)?.isNotEmpty == true ? Icons.smart_display_rounded : Icons.play_circle_rounded, image: e['image'], key: '-', tkey: '-', open: (c) => playEpisode(c, e as Map)),
      ];
      return _Online(total: items.length, items: items);
    }));
  }

  void _remember() {
    final t = ctl.text.trim();
    if (t.length < 2) return;
    recent = [t, ...recent.where((x) => x != t)].take(8).toList();
    Store.set('searchRecent', recent);
  }

  void _open(_Hit h) {
    _remember();
    FocusScope.of(context).unfocus();
    h.open(context);
  }

  void _use(String s) {
    ctl.text = s;
    ctl.selection = TextSelection.collapsed(offset: s.length);
    _changed(s, now: true);
    _remember();
  }

  int _count(SearchGroup g) => _onlineGroups.contains(g) ? (online[g]?.total ?? 0) : (res[g]?.total ?? 0);
  List<_Hit> _items(SearchGroup g) => _onlineGroups.contains(g) ? (online[g]?.items ?? const []) : (res[g]?.items ?? const []);
  bool _loading(SearchGroup g) => online[g]?.loading == true;
  bool _failed(SearchGroup g) => online[g]?.failed == true;
  bool _shows(SearchGroup g) => _count(g) > 0 || _loading(g) || _failed(g);

  @override
  Widget build(BuildContext context) {
    final active = words.isNotEmpty;
    final groups = SearchGroup.values.where(_shows).toList();
    return Scaffold(
      appBar: AppBar(title: const Text('البحث الشامل')),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(S.lg, S.sm, S.lg, S.sm),
          child: TextField(
            controller: ctl,
            autofocus: widget.query == null,
            textInputAction: TextInputAction.search,
            onChanged: _changed,
            onSubmitted: (_) => _remember(),
            decoration: InputDecoration(
              hintText: 'آية، دعاء، موضوع، مصطلح، حديث، كتاب، قارئ…',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: q.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'مسح',
                      onPressed: () {
                        ctl.clear();
                        _changed('', now: true);
                      },
                      icon: const Icon(Icons.close_rounded)),
              filled: true,
              fillColor: C.card,
              contentPadding: const EdgeInsets.symmetric(vertical: 12),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(R.md), borderSide: BorderSide(color: C.border)),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(R.md), borderSide: BorderSide(color: C.border)),
            ),
          ),
        ),
        if (active)
          Padding(
            padding: const EdgeInsets.fromLTRB(S.lg, 0, S.lg, S.sm),
            child: ChipBar<SearchGroup?>(
              items: [
                (null, 'الكل'),
                for (final g in SearchGroup.values)
                  if (_shows(g) || g == chip) (g, _loading(g) ? '${_groupLook[g]!.$1} …' : '${_groupLook[g]!.$1} ${toAr(_count(g))}'),
              ],
              value: chip,
              onChanged: (v) {
                setState(() => chip = v);
                if (scroll.hasClients) scroll.jumpTo(0);
              },
            ),
          ),
        if (!_Index.done) LinearProgressIndicator(minHeight: 2, color: C.gold, backgroundColor: Colors.transparent),
        Expanded(child: active ? _results(groups) : _empty()),
      ]),
    );
  }

  // ---- Empty state: recent searches, suggestions, and what the search covers ----

  Widget _empty() => ListView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.fromLTRB(S.lg, S.sm, S.lg, 40),
        children: [
          if (recent.isNotEmpty) ...[
            Row(children: [
              const Expanded(child: Text('عمليات بحث سابقة', style: TextStyle(fontWeight: FontWeight.w700))),
              TextButton(
                onPressed: () {
                  setState(() => recent = []);
                  Store.set('searchRecent', []);
                },
                child: const Text('مسح'),
              ),
            ]),
            ChipBar<String>(items: [for (final r in recent) (r, r)], value: null, onChanged: _use),
            const SizedBox(height: S.md),
          ],
          const Text('اقتراحات', style: TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: S.sm),
          ChipBar<String>(items: [for (final s in _suggestions) (s, s)], value: null, onChanged: _use),
          const SizedBox(height: S.lg),
          AppCard(
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const IconCircle(Icons.manage_search_rounded, size: 40),
              const SizedBox(width: S.md),
              Expanded(
                child: ValueListenableBuilder<int>(
                  valueListenable: _Index.version,
                  builder: (_, _, _) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Text('ابحث في كل شيء من مكان واحد', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5)),
                    const SizedBox(height: 2),
                    Text(
                      'بدون إنترنت: ${_Index.ayat > 0 ? 'القرآن كاملًا (${toAr(_Index.ayat)} آية)' : 'القرآن كاملًا'}، والأذكار والأدعية، والموسوعة${_Index.topics > 0 ? ' (${arCount(_Index.topics, topicsN)})' : ''}، ومعجم المصطلحات${_Index.terms > 0 ? ' (${toAr(_Index.terms)} مصطلحًا)' : ''}، وأسماء الله الحسنى، والنصائح، والسنن والمواسم، وقنوات الدروس، وأقسام التطبيق.\nومع الإنترنت: الأحاديث في الكتب التسعة، والمكتبة الإسلامية، والبودكاست.',
                      style: mutedStyle,
                    ),
                    if (!_Index.done) Text('يُجهَّز الفهرس…', style: mutedStyle.copyWith(color: C.gold)),
                  ]),
                ),
              ),
            ]),
          ),
        ],
      );

  // ---- Results ----

  Widget _results(List<SearchGroup> groups) {
    final rows = <Widget Function()>[];
    final c = chip;
    if (c == null) {
      for (final g in groups) {
        final n = _count(g);
        final top = _items(g).take(g == SearchGroup.places || g == SearchGroup.names || g == SearchGroup.glossary ? 4 : 3).toList();
        rows.add(() => _header(g, n, more: n > top.length || _items(g).length > top.length));
        if (_loading(g)) {
          rows.add(() => _note('جارٍ البحث…', spinner: true));
        } else if (_failed(g)) {
          rows.add(() => _note('تعذّر الاتصال'));
        } else {
          for (final h in top) {
            rows.add(() => _card(h));
          }
        }
      }
      final anyLoading = _onlineGroups.any(_loading) || !_Index.done;
      if (groups.isEmpty && !anyLoading) rows.add(() => _note('لا توجد نتائج — جرّب كلمة أخرى أو كلمات أقل', center: true));
      if (groups.isEmpty && anyLoading) rows.add(() => _note('جارٍ البحث…', spinner: true, center: true));
    } else {
      final items = _items(c);
      final n = _count(c);
      if (_loading(c)) {
        rows.add(() => _note('جارٍ البحث…', spinner: true, center: true));
      } else if (_failed(c)) {
        rows.add(() => _note('تعذّر الاتصال — تحقق من الإنترنت ثم أعد المحاولة', center: true));
        rows.add(() => Center(child: TextButton.icon(onPressed: () => _remote(ctl.text.trim()), icon: const Icon(Icons.refresh_rounded), label: const Text('إعادة المحاولة'))));
      } else if (items.isEmpty) {
        rows.add(() => _note(_onlineGroups.contains(c) && queryLetters(q) < 3 ? 'اكتب ثلاثة أحرف على الأقل للبحث هنا' : 'لا توجد نتائج في ${_groupLook[c]!.$1}', center: true));
      } else {
        if (n > items.length) rows.add(() => _note('أول ${toAr(items.length)} من ${toAr(n)} نتيجة — أضف كلمة لتضييق البحث'));
        for (final h in items) {
          rows.add(() => _card(h));
        }
        if (c == SearchGroup.books && n > 0) {
          rows.add(() => AppButton('كل النتائج في المكتبة', outline: true, icon: Icons.auto_stories_rounded, onPressed: () => go(context, LibraryListScreen(q: ctl.text.trim()))));
        }
        if (c == SearchGroup.hadith) {
          rows.add(() => AppButton('التحقق من حديث بنصّه', outline: true, icon: Icons.verified_rounded, onPressed: () => go(context, const HadithCheckScreen())));
        }
      }
    }
    return ListView.separated(
      controller: scroll,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(S.lg, S.xs, S.lg, 48),
      itemCount: rows.length,
      separatorBuilder: (_, _) => const SizedBox(height: S.md),
      itemBuilder: (_, i) => rows[i](),
    );
  }

  Widget _header(SearchGroup g, int n, {required bool more}) {
    final (label, icon) = _groupLook[g]!;
    return Padding(
      padding: const EdgeInsets.only(top: S.sm),
      child: Row(children: [
        Icon(icon, color: C.gold, size: 20),
        const SizedBox(width: S.sm),
        Expanded(
          child: Text.rich(TextSpan(children: [
            TextSpan(text: label, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16.5)),
            if (n > 0) TextSpan(text: '  ${toAr(n)}', style: mutedStyle),
          ])),
        ),
        if (more && n > 0)
          TextButton(
            onPressed: () {
              setState(() => chip = g);
              if (scroll.hasClients) scroll.jumpTo(0);
            },
            style: TextButton.styleFrom(foregroundColor: C.primary, textStyle: const TextStyle(fontFamily: F.ui, fontWeight: FontWeight.w700, fontSize: 13)),
            child: Text('عرض الكل (${toAr(n)})'),
          ),
      ]),
    );
  }

  Widget _note(String t, {bool spinner = false, bool center = false}) => Padding(
        padding: EdgeInsets.symmetric(vertical: center ? S.lg : 2),
        child: Row(mainAxisAlignment: center ? MainAxisAlignment.center : MainAxisAlignment.start, children: [
          if (spinner) ...[SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: C.gold)), const SizedBox(width: S.sm)],
          Flexible(child: Text(t, textAlign: center ? TextAlign.center : TextAlign.start, style: mutedStyle.copyWith(fontSize: 12.5))),
        ]),
      );

  /// The secondary line of a hit: its own text, or — when the words are only in a topic's body —
  /// a short excerpt around them.
  String _subOf(_Hit h) {
    if (h.body == null) return h.sub;
    final head = searchKey('${h.title} ${h.sub}');
    if (words.every(head.contains)) return h.sub;
    return h._snippet ??= snippetOf(h.body!, words);
  }

  Widget _card(_Hit h) {
    switch (h.look) {
      case _Look.place:
        return AppCard(
          onTap: () => _open(h),
          padding: const EdgeInsets.symmetric(horizontal: S.md, vertical: S.sm + 2),
          child: Row(children: [
            if (h.image != null)
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Image.network(h.image!, width: 44, height: 44, fit: BoxFit.cover, cacheWidth: 132, errorBuilder: (_, _, _) => IconCircle(h.icon ?? Icons.podcasts_rounded, size: 44, bg: C.goldSoft)),
              )
            else
              Icon(h.icon ?? Icons.chevron_right_rounded, color: C.gold),
            const SizedBox(width: S.md),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(h.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5, height: 1.5)),
                if (h.where.isNotEmpty) Text(h.where, maxLines: 1, overflow: TextOverflow.ellipsis, style: mutedStyle.copyWith(fontSize: 12.5)),
              ]),
            ),
            Icon(Icons.chevron_right_rounded, color: C.muted),
          ]),
        );
      case _Look.quran:
        return AppCard(
          onTap: () => _open(h),
          color: C.paper,
          padding: const EdgeInsets.all(S.md),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(h.title, maxLines: 5, overflow: TextOverflow.ellipsis, style: quranStyle.copyWith(fontSize: 20)),
            Text(h.where, style: TextStyle(color: C.primary, fontWeight: FontWeight.w600, fontSize: 12.5)),
          ]),
        );
      case _Look.serif:
        return AppCard(
          onTap: () => _open(h),
          padding: const EdgeInsets.all(S.md),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(h.title, maxLines: 4, overflow: TextOverflow.ellipsis, style: serifStyle.copyWith(fontSize: 18)),
            Text(h.where, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: h.g == SearchGroup.hadith ? gradeColor(_gradeIn(h.where)) : C.primary, fontWeight: FontWeight.w600, fontSize: 12.5)),
          ]),
        );
      case _Look.plain:
        final sub = _subOf(h);
        return AppCard(
          onTap: () => _open(h),
          padding: const EdgeInsets.all(S.md),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (h.where.isNotEmpty) Text(h.where, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: C.gold, fontWeight: FontWeight.w700, fontSize: 12)),
            Text(h.title, style: TextStyle(fontWeight: FontWeight.w700, fontSize: h.g == SearchGroup.names ? 20 : 16, fontFamily: h.g == SearchGroup.names ? F.serif : null, color: C.primary, height: 1.5)),
            if (sub.isNotEmpty) Text(sub, maxLines: 3, overflow: TextOverflow.ellipsis, style: mutedStyle),
          ]),
        );
    }
  }

  static String? _gradeIn(String where) => where.contains(' · ') ? where.split(' · ').last : null;

  /// A hadith from the search: full text, its grade, and sharing when it is authentic.
  static void _hadithSheet(BuildContext context, Map h) {
    SavedHadith.ensure();
    final grade = h['grade'] as String?;
    final shareable = grade != null && !RegExp('ضعيف|موضوع|منكر|لم يُحكم').hasMatch(grade);
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * 0.8),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(S.lg, 0, S.lg, S.lg),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                Expanded(child: Text('${h['bookName'] ?? ''} (${toAr(h['number'] ?? '')})', style: TextStyle(fontWeight: FontWeight.w700, color: C.primary, fontSize: 16))),
                if (grade != null)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                    decoration: BoxDecoration(color: gradeColor(grade).withValues(alpha: 0.12), borderRadius: BorderRadius.circular(99)),
                    child: Text('$grade${h['gradeBy'] != null ? ' — ${h['gradeBy']}' : ''}', style: TextStyle(color: gradeColor(grade), fontWeight: FontWeight.w700, fontSize: 12)),
                  ),
              ]),
              const SizedBox(height: S.sm),
              SelectableText('${h['text']}', style: serifStyle.copyWith(fontSize: 19)),
              const SizedBox(height: S.sm),
              if (grade == null || !shareable)
                Text('لا تنشره قبل التثبت من صحته وسؤال أهل العلم.', style: TextStyle(color: C.danger, fontSize: 12.5)),
              Row(children: [
                if (shareable) ShareCardButton(ShareContent(label: 'حديث شريف', text: '${h['text']}', source: '${h['bookName']} (${toAr(h['number'] ?? '')})، $grade')),
                ValueListenableBuilder(
                  valueListenable: SavedHadith.keys,
                  builder: (_, keys, _) {
                    final saved = keys.contains(SavedHadith.keyOf(h));
                    return IconButton(
                      tooltip: saved ? 'إزالة من مفضلاتي' : 'احفظه',
                      onPressed: () => SavedHadith.toggle(h),
                      icon: Icon(saved ? Icons.bookmark_rounded : Icons.bookmark_border_rounded, color: saved ? C.gold : C.muted),
                    );
                  },
                ),
                const Spacer(),
                if (h['book'] != null && h['number'] != null)
                  TextButton.icon(
                    onPressed: () {
                      Navigator.pop(ctx);
                      go(context, HadithReaderScreen(book: '${h['book']}', name: '${h['bookName'] ?? ''}', number: h['number'] as num));
                    },
                    icon: const Icon(Icons.menu_book_rounded, size: 18),
                    label: const Text('اقرأه في الكتاب'),
                  ),
              ]),
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: TextButton.icon(
                  onPressed: () {
                    Navigator.pop(ctx);
                    go(context, const HadithCheckScreen());
                  },
                  icon: const Icon(Icons.verified_rounded, size: 18),
                  label: const Text('تحقق من حديث آخر'),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
