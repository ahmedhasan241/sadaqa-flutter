import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';
import '../data/repo.dart';
import '../routes.dart' show go, routeFor;
import '../services/prayer.dart';
import '../services/store.dart';
import '../services/sun_qibla.dart' show qiblaBearingOf;
import '../theme.dart';
import '../util/ar.dart';
import '../widgets/ui.dart';
import 'learn.dart' show TopicScreen;

// v1.62.3 «رفيق السفر»: where you are going, how far it is and whether that is the distance of shortening for
// most jurists, how the prayer is shortened and joined, the qibla there, what to do before leaving, and the
// travel du'a. Every ruling and du'a is copied word for word from the reference articles (safar.json, built
// from learn.json); cities come from Open-Meteo's search, as in the prayer-city screen.

/// The distance of shortening for most jurists: four burud, about 80 km (salah-traveler).
const safarQasrKm = 80;

/// Great-circle distance in km, rounded.
int safarKm(double lat1, double lng1, double lat2, double lng2) {
  const r = math.pi / 180;
  final a = math.pow(math.sin((lat2 - lat1) * r / 2), 2) + math.cos(lat1 * r) * math.cos(lat2 * r) * math.pow(math.sin((lng2 - lng1) * r / 2), 2);
  return (6371 * 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a))).round();
}

/// What a straight-line distance says: the road is what counts, and it is usually longer.
String safarVerdict(int km) => km >= safarQasrKm
    ? 'تبلغ مسافة القصر عند جمهور الفقهاء (نحو ٨٠ كم) ولو بخط مستقيم، والطريق أطول عادة.'
    : 'المسافة بخط مستقيم أقل من ٨٠ كم، والعبرة بطول الطريق نفسه: فإن بلغ نحو ٨٠ كم فهو سفر قصر عند جمهور الفقهاء.';

/// The five prayers in travel: rak'as, and what the four-rak'a ones become when shortened.
const _rakaN = Noun('ركعة واحدة', 'ركعتان', 'ركعات', 'ركعة');

/// «٤ ركعات ← ركعتان», or «٣ ركعات» for a prayer that is not shortened.
String safarRakaat(int full, int? short) => short == null ? arCount(full, _rakaN) : '${arCount(full, _rakaN)} ← ${arCount(short, _rakaN)}';

const safarPrayers = [('الفجر', 2, null), ('الظهر', 4, 2), ('العصر', 4, 2), ('المغرب', 3, null), ('العشاء', 4, 2)];

/// Kept under 'safar': {dest: {name, country, lat, lng} or null, done: [indices of the checklist ticked]}.
City? safarDest(Map s) => s['dest'] is Map ? City.fromJson(s['dest'] as Map) : null;
List<int> safarDone(Map s) => [for (final x in (s['done'] as List?) ?? const []) (x as num).toInt()];
Map<String, dynamic> safarSetDest(Map s, City? c) => {...s, 'dest': c == null ? null : {'name': c.name, 'country': c.country, 'lat': c.lat, 'lng': c.lng}};
Map<String, dynamic> safarToggle(Map s, int i) {
  final d = safarDone(s).toSet();
  if (!d.remove(i)) d.add(i);
  return {...s, 'done': d.toList()..sort()};
}

class SafarScreen extends StatefulWidget {
  const SafarScreen({super.key});
  @override
  State<SafarScreen> createState() => _SafarScreenState();
}

class _SafarScreenState extends State<SafarScreen> {
  Map? data;
  Map<String, dynamic>? state;
  City? home;
  final q = TextEditingController();
  List<City>? results;
  bool searching = false, editing = false;
  String? error;

  @override
  void initState() {
    super.initState();
    () async {
      final d = await Repo.load('safar');
      final s = Map<String, dynamic>.from(await Store.get<Map>('safar', const {}));
      final h = await Prayer.city();
      if (!mounted) return;
      setState(() {
        data = d;
        state = s;
        home = h;
      });
    }();
  }

  @override
  void dispose() {
    q.dispose();
    super.dispose();
  }

  Future<void> _put(Map<String, dynamic> s) async {
    setState(() => state = s);
    await Store.set('safar', s);
  }

  Future<void> _search() async {
    final text = q.text.trim();
    if (text.length < 2) return;
    FocusScope.of(context).unfocus();
    setState(() {
      searching = true;
      error = null;
    });
    try {
      final r = await Prayer.search(text);
      if (!mounted) return;
      setState(() {
        results = r;
        error = r.isEmpty ? 'لم نجد مدينة بهذا الاسم، جرّب اسمًا آخر.' : null;
      });
    } catch (_) {
      if (mounted) setState(() => error = 'تعذّر البحث، تحقّق من اتصالك بالإنترنت.');
    }
    if (mounted) setState(() => searching = false);
  }

  Future<void> _pick(City c) async {
    await _put(safarSetDest(state!, c));
    setState(() {
      editing = false;
      results = null;
      q.clear();
    });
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

  Widget _note(String t) => Container(
        margin: const EdgeInsets.only(top: S.sm),
        padding: const EdgeInsets.all(S.sm),
        decoration: BoxDecoration(color: C.paper, borderRadius: BorderRadius.circular(R.sm), border: Border.all(color: C.hairline)),
        child: Text(t, style: mutedStyle.copyWith(fontSize: 13, height: 1.7)),
      );

  Widget _link(String label, String id) => InkWell(
        onTap: () => _open(id),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(children: [
            Icon(Icons.menu_book_rounded, color: C.primary, size: 18),
            const SizedBox(width: 6),
            Expanded(child: Text(label, style: TextStyle(color: C.primary, fontWeight: FontWeight.w700, fontSize: 14))),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final s = state, d = data, h = home;
    if (s == null || d == null || h == null) return const LoadingPage(title: 'رفيق السفر');
    final dest = safarDest(s);
    final km = dest == null ? null : safarKm(h.lat, h.lng, dest.lat, dest.lng);
    final qibla = dest == null ? null : qiblaBearingOf(dest.lat, dest.lng).round();
    final before = (d['BEFORE'] as List).cast<String>();
    final done = safarDone(s);
    final dua = d['DUA'] as Map;
    return AppPage(title: 'رفيق السفر', children: [
      HeroBanner(
        colors: G.sky,
        icon: Icons.luggage_rounded,
        kicker: 'قبل أن تسافر',
        title: 'رفيق السفر',
        subtitle: 'إلى أين؟ المسافة والقصر والجمع والقبلة هناك، وما تفعله قبل أن تخرج',
        stats: [if (km != null) (km, 'كم تقريبًا'), if (qibla != null) (qibla, 'درجة للقبلة هناك'), (done.length, 'من ${toAr(before.length)} قبل الخروج')],
      ),
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('إلى أين؟', style: _title),
          Text('من: ${h.name}', style: mutedStyle.copyWith(fontSize: 13)),
          const SizedBox(height: S.sm),
          if (dest == null || editing) ...[
            TextField(
              controller: q,
              maxLength: 60,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _search(),
              decoration: InputDecoration(
                counterText: '',
                hintText: 'اسم المدينة التي تسافر إليها',
                prefixIcon: Icon(Icons.search_rounded, color: C.muted, size: 20),
                filled: true,
                fillColor: C.paper,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(R.button), borderSide: BorderSide(color: C.hairline)),
                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(R.button), borderSide: BorderSide(color: C.hairline)),
              ),
            ),
            const SizedBox(height: S.sm),
            AppButton(searching ? 'جارٍ البحث…' : 'ابحث', icon: Icons.search_rounded, onPressed: searching ? null : _search),
            if (error != null) Padding(padding: const EdgeInsets.only(top: S.sm), child: Text(error!, style: mutedStyle.copyWith(fontSize: 13))),
            for (final r in results ?? const <City>[])
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.location_on_rounded, color: C.primary),
                title: Text(r.name, style: TextStyle(color: C.text, fontWeight: FontWeight.w700)),
                subtitle: r.country.isEmpty ? null : Text(r.country, style: mutedStyle.copyWith(fontSize: 12)),
                onTap: () => _pick(r),
              ),
            if (dest != null)
              TextButton(onPressed: () => setState(() => editing = false), child: Text('إلغاء', style: TextStyle(color: C.primary))),
          ] else ...[
            Row(children: [
              Icon(Icons.location_on_rounded, color: C.primary, size: 22),
              const SizedBox(width: 6),
              Expanded(child: Text(dest.name, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18, color: C.text))),
            ]),
            const SizedBox(height: 4),
            Text('نحو ${toAr(km!)} كم بخط مستقيم', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15, color: C.text)),
            Text(safarVerdict(km), style: _body),
            const SizedBox(height: 6),
            Row(children: [
              Icon(Icons.explore_rounded, color: C.primary, size: 18),
              const SizedBox(width: 6),
              Expanded(child: Text('القبلة هناك: ${toAr(qibla!)}° من الشمال', style: _body)),
            ]),
            const SizedBox(height: S.sm),
            AppButton('غيّر الوجهة', icon: Icons.edit_location_alt_rounded, outline: true, onPressed: () => setState(() => editing = true)),
          ],
        ]),
      ),
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (final (i, x) in (d['QUOTES'] as List).cast<Map>().indexed) ...[
            if (i > 0) Divider(height: S.lg, color: C.hairline),
            Text(
              i == 0 ? '﴿${x['text']}﴾' : '«${x['text']}»',
              textAlign: TextAlign.center,
              style: i == 0 ? quranStyle.copyWith(fontSize: 19) : serifStyle.copyWith(fontSize: 18),
            ),
            const SizedBox(height: 4),
            Text('${x['src']}', textAlign: TextAlign.center, style: mutedStyle.copyWith(fontSize: 12)),
          ],
        ]),
      ),
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('صلاتك في السفر', style: _title),
          const SizedBox(height: S.xs),
          for (final (name, full, short) in safarPrayers)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(children: [
                SizedBox(width: 72, child: Text(name, style: TextStyle(fontWeight: FontWeight.w700, color: C.text, fontSize: 15))),
                Expanded(
                  child: Text(
                    safarRakaat(full, short),
                    style: TextStyle(color: C.text, fontSize: 14.5),
                  ),
                ),
                Text(short == null ? 'لا تُقصر' : 'تُقصر', style: TextStyle(color: short == null ? C.muted : C.primary, fontWeight: FontWeight.w700, fontSize: 13)),
              ]),
            ),
          Divider(height: S.lg, color: C.hairline),
          Text('الجمع', style: _title),
          Text('${d['JAM']}', style: _body),
          _note('${d['JAM_NOTE']}'),
          const SizedBox(height: S.md),
          Text('القصر', style: _title),
          for (final t in (d['QASR'] as List).cast<String>()) _bullet(t),
          _note('${d['QASR_NOTE']}'),
        ]),
      ),
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(child: Text('قبل أن تخرج', style: _title)),
            Text('${toAr(done.length)} من ${toAr(before.length)}', style: mutedStyle.copyWith(fontSize: 13)),
          ]),
          for (final (i, t) in before.indexed)
            InkWell(
              onTap: () => _put(safarToggle(s, i)),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Icon(done.contains(i) ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded, color: done.contains(i) ? C.primary : C.muted, size: 22),
                  const SizedBox(width: S.sm),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(t, style: _body.copyWith(color: done.contains(i) ? C.muted : C.text)),
                      if (i == 1)
                        InkWell(
                          onTap: () => go(context, routeFor('/wasiyya')!),
                          child: Text('اكتبها في «وصيتي وحقوقي»', style: TextStyle(color: C.primary, fontWeight: FontWeight.w700, fontSize: 13)),
                        ),
                    ]),
                  ),
                ]),
              ),
            ),
          const SizedBox(height: S.xs),
          Text('${d['FAREWELL']}', style: serifStyle.copyWith(fontSize: 15.5, height: 1.8)),
          if (done.isNotEmpty)
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: TextButton(onPressed: () => _put({...s, 'done': <int>[]}), child: Text('ابدأ من جديد لسفر آخر', style: TextStyle(color: C.primary))),
            ),
        ]),
      ),
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('دعاء السفر', style: _title),
          Text('${d['DUA_INTRO']}', style: _body),
          const SizedBox(height: S.xs),
          Text('«${dua['text']}»', textAlign: TextAlign.center, style: serifStyle.copyWith(fontSize: 18, height: 1.9)),
          Text('${dua['src']}', textAlign: TextAlign.center, style: mutedStyle.copyWith(fontSize: 12)),
          const SizedBox(height: S.sm),
          Text('${d['RETURN']}', style: _body),
          const SizedBox(height: S.sm),
          AppButton('مشاركة الدعاء', icon: Icons.ios_share_rounded, outline: true, onPressed: () => SharePlus.instance.share(ShareParams(text: 'دعاء السفر\n«${dua['text']}»\n(${dua['src']})'))),
        ]),
      ),
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('أثناء السفر', style: _title),
          for (final t in (d['DURING'] as List).cast<String>()) _bullet(t),
          const SizedBox(height: S.sm),
          _link('صلاة المسافر: القصر والجمع', '${(d['ARTICLES'] as Map)['prayer']}'),
          _link('الصلاة في الطائرة والسيارة والقطار والسفينة', '${(d['ARTICLES'] as Map)['transport']}'),
          _link('آداب السفر', '${(d['ARTICLES'] as Map)['adab']}'),
        ]),
      ),
      Text(
        'الأحكام والأدعية من مقالات «المرجع الديني» في التطبيق بمصادرها، وأسماء المدن من خدمة Open-Meteo.',
        textAlign: TextAlign.center,
        style: mutedStyle.copyWith(fontSize: 12.5),
      ),
    ]);
  }
}
