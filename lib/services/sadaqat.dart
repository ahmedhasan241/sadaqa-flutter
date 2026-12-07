import '../util/ar.dart';
import 'store.dart';

/// «سجلّ صدقاتي»: a private log of the good the user does in their own life, kept on this phone only.
/// The app never takes, sends or asks for money: the amount (only for «مال») is a plain number the
/// user writes for themself and nobody else sees.
///
/// Store `sadaqatLog` (same shape as the web app, src/sadaqat.ts), newest first, the last 400 days:
/// [{id: '1733577600000', kind: 'money'|'food'|'clothes'|'word'|'smile'|'help'|'harm'|'other',
///   note?: String, amount?: num, date: 'YYYY-MM-DD', at: ms}]

const sadaqatKey = 'sadaqatLog';
const sadaqatKeepDays = 400;

/// (id, label): the id is what is stored.
const sadaqaKinds = [
  ('money', 'مال'),
  ('food', 'طعام'),
  ('clothes', 'كسوة'),
  ('word', 'كلمة طيبة'),
  ('smile', 'ابتسامة'),
  ('help', 'مساعدة'),
  ('harm', 'إماطة أذى'),
  ('other', 'أخرى'),
];

String sadaqaLabel(Object? kind) => sadaqaKinds.firstWhere((k) => k.$1 == kind, orElse: () => sadaqaKinds.last).$2;

/// The reminders shown on the log — authentic hadith only: (text, source).
const sadaqaReminders = [
  ('كل معروف صدقة', 'رواه البخاري'),
  ('تبسّمك في وجه أخيك لك صدقة', 'رواه الترمذي وحسّنه'),
  ('والكلمة الطيبة صدقة', 'متفق عليه'),
  ('ما نقصت صدقة من مال', 'رواه مسلم'),
  ('اتقوا النار ولو بشق تمرة', 'متفق عليه'),
  ('وتُميط الأذى عن الطريق صدقة', 'متفق عليه'),
];

class Sadaqat {
  static Future<List<Map<String, dynamic>>> load() async {
    final v = await Store.get<List>(sadaqatKey, []);
    return tidy([
      for (final x in v)
        if (x is Map && x['id'] != null && x['date'] is String) Map<String, dynamic>.from(x),
    ]);
  }

  static Future<void> save(List<Map<String, dynamic>> list) => Store.set(sadaqatKey, tidy(list));

  /// Newest first (by day, then by the time it was written), without what is older than 400 days.
  static List<Map<String, dynamic>> tidy(List<Map<String, dynamic>> list) {
    final now = DateTime.now();
    final oldest = dateKey(DateTime(now.year, now.month, now.day - sadaqatKeepDays));
    return [
      for (final e in list)
        if ('${e['date']}'.compareTo(oldest) >= 0) e,
    ]..sort((a, b) {
        final d = '${b['date']}'.compareTo('${a['date']}');
        return d != 0 ? d : ((b['at'] as num?) ?? 0).compareTo((a['at'] as num?) ?? 0);
      });
  }

  /// How many were written for today.
  static int today(List<Map> list) {
    final k = dateKey();
    return list.where((e) => e['date'] == k).length;
  }

  /// How many this calendar month.
  static int thisMonth(List<Map> list) {
    final m = dateKey().substring(0, 7);
    return list.where((e) => '${e['date']}'.startsWith(m)).length;
  }

  /// Days in a row with at least one, ending today (or yesterday, while today is still open).
  static int streak(List<Map> list) {
    final days = {for (final e in list) '${e['date']}'};
    final now = DateTime.now();
    var d = DateTime(now.year, now.month, now.day);
    if (!days.contains(dateKey(d))) d = DateTime(d.year, d.month, d.day - 1);
    var n = 0;
    while (days.contains(dateKey(d))) {
      n++;
      d = DateTime(d.year, d.month, d.day - 1);
    }
    return n;
  }
}
