import 'package:flutter/foundation.dart' show ValueNotifier;
import '../util/ar.dart';
import 'api.dart';
import 'prayer.dart' show gregMonths;
import 'store.dart';

/// Death dates and their yearly reminder (v1.61). A name is added with the day its person died; on
/// that day each year, everyone with the app is reminded once (after Dhuhr) to pray for the published
/// names, and each phone for its own names in «أحبابي». The reminder has no switch in the app.

/// A death date as the app keeps it (YYYY-MM-DD), or null for none or an old free-text one.
DateTime? deathDay(Object? s) {
  if (s is! String || !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(s)) return null;
  final d = DateTime.tryParse(s);
  return d == null ? null : DateTime(d.year, d.month, d.day);
}

/// 2019-05-01 for a date.
String isoDay(DateTime d) => '${d.year.toString().padLeft(4, '0')}-${two(d.month)}-${two(d.day)}';

/// «١ مايو ٢٠١٩».
String arDay(DateTime d) => '${toAr(d.day)} ${gregMonths[d.month - 1]} ${toAr(d.year)}';

bool _leap(int y) => (y % 4 == 0 && y % 100 != 0) || y % 400 == 0;

/// How many years [day] is after [died] when it is its anniversary, else null. Someone who died on
/// 29 February is remembered on the 28th in other years; the day of death itself is no anniversary.
int? anniversaryYears(DateTime died, DateTime day) {
  final years = day.year - died.year;
  if (years < 1) return null;
  if (died.month == day.month && died.day == day.day) return years;
  if (died.month == 2 && died.day == 29 && day.month == 2 && day.day == 28 && !_leap(day.year)) return years;
  return null;
}

class Anniversary {
  final String name, gender;
  final DateTime died, on;
  final int years;
  /// The published name (its dua page), or this phone's own entry in «أحبابي».
  final int? serverId;
  final String? localId;
  const Anniversary({required this.name, required this.gender, required this.died, required this.on, required this.years, this.serverId, this.localId});
  bool get male => gender == 'm';
}

class Anniversaries {
  static const _key = 'anniversaries';
  /// Days fetched ahead: Android plans two weeks of reminders, iPhone eight days.
  static const fetchDays = 16;

  /// The anniversaries in the [days] days from [from]: this phone's own names with a date, then the
  /// published ones (as last fetched, so they still come with no network), each name once.
  static Future<List<Anniversary>> upcoming(DateTime from, int days) async {
    final start = DateTime(from.year, from.month, from.day);
    final out = <Anniversary>[];
    final seen = <int>{};
    void each(Map m, {required bool own}) {
      final died = deathDay(m['date']);
      if (died == null) return;
      for (var i = 0; i < days; i++) {
        final day = DateTime(start.year, start.month, start.day + i);
        final years = anniversaryYears(died, day);
        if (years == null) continue;
        out.add(Anniversary(
          name: '${m['name']}',
          gender: m['gender'] == 'f' ? 'f' : 'm',
          died: died,
          on: day,
          years: years,
          serverId: own ? (m['publicStatus'] == 'rejected' ? null : m['serverId'] as int?) : m['id'] as int?,
          localId: own ? '${m['id']}' : null,
        ));
      }
    }

    for (final x in await Store.get<List>('deceased', [])) {
      final m = Map<String, dynamic>.from(x as Map);
      each(m, own: true);
      if (m['serverId'] is int && m['publicStatus'] != 'rejected') seen.add(m['serverId'] as int);
    }
    final cached = await Store.get<Map>(_key, {});
    for (final x in (cached['items'] as List?) ?? const []) {
      final m = Map<String, dynamic>.from(x as Map);
      if (!seen.add(m['id'] as int)) continue;
      each(m, own: false);
    }
    out.sort((a, b) => a.on.compareTo(b.on));
    return out;
  }

  /// Today's anniversaries.
  static Future<List<Anniversary>> today() => upcoming(DateTime.now(), 1);

  /// Fetches the published names' anniversaries for the coming days. True when they changed (the
  /// reminders are then planned again). At most every six hours, or when the day has changed.
  static Future<bool> refresh({bool force = false}) async {
    final cached = await Store.get<Map>(_key, {});
    final today = dateKey();
    final at = DateTime.tryParse('${cached['at'] ?? ''}');
    if (!force && cached['from'] == today && at != null && DateTime.now().difference(at).inHours < 6) return false;
    try {
      final r = await Api.anniversaries(today, fetchDays);
      final items = [
        for (final x in (r['items'] as List? ?? const []))
          {'id': x['id'], 'name': x['name'], 'gender': x['gender'], 'date': x['date']},
      ];
      // A name whose anniversary comes twice in the window (29 February) is kept once.
      final unique = {for (final i in items) i['id']: i}.values.toList();
      final changed = '${cached['items']}' != '$unique';
      await Store.set(_key, {'at': DateTime.now().toIso8601String(), 'from': today, 'items': unique});
      return changed;
    } catch (_) {
      return false; // no network: the last list stays
    }
  }
}

/// The reminder of an anniversary day: title and text.
(String, String) anniversaryNote(List<Anniversary> list) {
  if (list.length == 1) {
    final a = list.first;
    String h(String m, String f) => a.male ? m : f;
    return (
      'ذكرى وفاة ${a.name} ${h('رحمه الله', 'رحمها الله')}',
      'اليوم ذكرى ${h('وفاته', 'وفاتها')}، فلا ${h('تنسَه', 'تنسَها')} من دعائك: ${h('اللَّهُمَّ اغْفِرْ لَهُ وَارْحَمْهُ', 'اللَّهُمَّ اغْفِرْ لَهَا وَارْحَمْهَا')}',
    );
  }
  final names = list.map((a) => a.name).toList();
  final shown = names.length > 3 ? [...names.take(3), '${toAr(names.length - 3)} غيرهم'] : names;
  final joined = '${shown.sublist(0, shown.length - 1).join('، ')} و${shown.last}';
  return (
    'ذكرى وفاة ${toAr(list.length)} من أحبابنا',
    'اليوم ذكرى وفاة $joined، فلا تنسَهم من دعائك: اللَّهُمَّ اغْفِرْ لَهُمْ وَارْحَمْهُمْ',
  );
}

/// v1.62.2: this phone's own names in «أحبابي» with no death date (added before the date was asked). They are
/// asked for once a day when the app opens ([shouldAsk]), and reminded of daily until every one has its date.
class UndatedNames {
  /// Bumped when a date is saved here, so an open «أحبابنا» reads the list again (and doesn't write the old one back).
  static final changed = ValueNotifier<int>(0);

  static Future<List<Map<String, dynamic>>> all() async => [
        for (final x in await Store.get<List>('deceased', []))
          if (deathDay((x as Map)['date']) == null) Map<String, dynamic>.from(x),
      ];

  /// Gives own name [id] its date; a published one gets it on the server too (an error there is thrown, the
  /// date stays saved on the phone).
  static Future<void> setDate(String id, DateTime date) async {
    final list = [for (final x in await Store.get<List>('deceased', [])) Map<String, dynamic>.from(x as Map)];
    final p = list.where((x) => '${x['id']}' == id).firstOrNull;
    if (p == null) return;
    p['date'] = isoDay(date);
    await Store.set('deceased', list);
    changed.value++;
    if (p['serverId'] != null && p['publicStatus'] != 'rejected') await Api.setDeathDate(p['serverId'] as int, p['date'] as String);
  }

  /// True at most once a day, while some name still has no date.
  static Future<bool> shouldAsk([DateTime? now]) async {
    final today = dateKey(now);
    if (await Store.get<String?>('undatedAskedOn', null) == today || (await all()).isEmpty) return false;
    await Store.set('undatedAskedOn', today);
    return true;
  }
}

/// The daily reminder while names have no death date: (title, body).
(String, String) undatedNote(List<Map> names) {
  final n = names.map((x) => '${x['name'] ?? ''}'.trim()).where((x) => x.isNotEmpty).toList();
  final who = switch (n.length) {
    0 => 'بعض أحبابك',
    1 => n.first,
    2 => '${n[0]} و${n[1]}',
    _ => '${n[0]} و${n[1]} و${arCount(n.length - 2, const Noun('اسم آخر', 'اسمين آخرين', 'أسماء أخرى', 'اسمًا آخر'))}',
  };
  return (
    'أضف تاريخ وفاة أحبابك',
    '$who بلا تاريخ وفاة. أضِفه ليصلك تذكير بالدعاء في ذكراهم كل عام، ويصل الجميعَ للأسماء المنشورة',
  );
}
