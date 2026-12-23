import 'package:hijri/hijri_calendar.dart';
import '../util/ar.dart';
import 'store.dart';
import 'tracker.dart';
import '../util/days.dart';

export '../util/days.dart' show daysBetween;

/// Seasons of worship worked out on the phone from the Umm al-Qura calendar (same rules as RN
/// `seasonDates.ts`); the person can shift the Hijri date ±2 days in settings.
DateTime _mid(DateTime d) => DateTime(d.year, d.month, d.day);
DateTime _add(DateTime d, int n) => DateTime(d.year, d.month, d.day + n);

({int d, int m, int y}) hijriOf(DateTime date) {
  final h = HijriCalendar.fromDate(date);
  return (d: h.hDay, m: h.hMonth, y: h.hYear);
}

({int d, int m, int y}) hijriToday(int offset, [DateTime? now]) => hijriOf(_add(now ?? DateTime.now(), offset));

DateTime gregorianOf(int hd, int hm, int hy, int offset) {
  final g = HijriCalendar().hijriToGregorian(hy, hm, hd);
  return _add(g, -offset);
}

sealed class _Window {}

class _Range extends _Window {
  final (int, int) from, to; // (month, day)
  _Range(this.from, this.to);
}

class _Weekly extends _Window {
  final List<int> days; // 0 = Sunday
  _Weekly(this.days);
}

class _Monthly extends _Window {
  final List<int> days;
  final List<(int, int)> skip;
  _Monthly(this.days, [this.skip = const []]);
}

final _windows = <String, _Window>{
  'muharram': _Range((1, 1), (1, 30)),
  'ashura': _Range((1, 9), (1, 10)),
  'rajab': _Range((7, 1), (7, 30)),
  'shaban': _Range((8, 1), (8, 30)),
  'dhulQadah': _Range((11, 1), (11, 30)),
  'ramadan': _Range((9, 1), (9, 30)),
  'last10': _Range((9, 21), (9, 30)),
  'eidFitr': _Range((10, 1), (10, 3)),
  'shawwal6': _Range((10, 2), (10, 30)),
  'dhulHijjah10': _Range((12, 1), (12, 10)),
  'arafah': _Range((12, 9), (12, 9)),
  'eidAdha': _Range((12, 10), (12, 13)),
  'whiteDays': _Monthly([13, 14, 15], [(12, 13)]),
  'mondayThursday': _Weekly([1, 4]),
  'friday': _Weekly([5]),
};

/// (month, day) a range season starts on, e.g. Ramadan → (9, 1); null for weekly/monthly ones.
(int, int)? seasonRangeStart(String id) => switch (_windows[id]) { _Range(:final from) => from, _ => null };

const seasonPriority = ['ramadan', 'last10', 'eidFitr', 'arafah', 'dhulHijjah10', 'eidAdha', 'ashura', 'shawwal6', 'muharram', 'dhulQadah', 'rajab', 'shaban', 'whiteDays', 'friday', 'mondayThursday'];
const recurringSeasons = ['whiteDays', 'mondayThursday', 'friday'];

class SeasonStatus {
  final String id;
  final bool active;
  final int day, length, startsIn;
  final DateTime start;
  SeasonStatus(this.id, this.active, this.day, this.length, this.startsIn, this.start);
}

bool _before((int, int) a, (int, int) b) => a.$1 < b.$1 || (a.$1 == b.$1 && a.$2 < b.$2);

SeasonStatus seasonStatus(String id, int offset, [DateTime? now]) {
  final w = _windows[id]!;
  final today = _mid(now ?? DateTime.now());
  switch (w) {
    case _Weekly(:final days):
      final wd = today.weekday % 7;
      final active = days.contains(wd);
      final ahead = active ? 0 : days.map((d) => (d - wd + 7) % 7 == 0 ? 7 : (d - wd + 7) % 7).reduce((a, b) => a < b ? a : b);
      return SeasonStatus(id, active, 1, 1, ahead, _add(today, ahead));
    case _Monthly(:final days, :final skip):
      final h = hijriToday(offset, now);
      bool skipped(int m, int d) => skip.any((s) => s.$1 == m && s.$2 == d);
      final active = days.contains(h.d) && !skipped(h.m, h.d);
      if (active) return SeasonStatus(id, true, days.indexOf(h.d) + 1, days.length, 0, today);
      final later = days.where((d) => d > h.d && !skipped(h.m, d)).firstOrNull;
      final (m, y) = later != null ? (h.m, h.y) : (h.m == 12 ? (1, h.y + 1) : (h.m + 1, h.y));
      final start = gregorianOf(later ?? days.first, m, y, offset);
      return SeasonStatus(id, false, 0, days.length, daysBetween(today, start).clamp(1, 9999), start);
    case _Range(:final from, :final to):
      final h = hijriToday(offset, now);
      final cur = (h.m, h.d);
      final active = !_before(cur, from) && !_before(to, cur);
      final length = to.$2 - from.$2 + 1;
      if (active) return SeasonStatus(id, true, h.d - from.$2 + 1, length, 0, gregorianOf(from.$2, from.$1, h.y, offset));
      final year = _before(cur, from) ? h.y : h.y + 1;
      final start = gregorianOf(from.$2, from.$1, year, offset);
      return SeasonStatus(id, false, 0, length, daysBetween(today, start).clamp(1, 9999), start);
  }
}

List<SeasonStatus> allSeasons(int offset, [DateTime? now]) => [for (final id in seasonPriority) seasonStatus(id, offset, now)];

({bool during, int day, DateTime start, int startsIn, bool eid, int hijriYear}) ramadanInfo(int offset, [DateTime? now]) {
  final s = seasonStatus('ramadan', offset, now);
  final h = hijriToday(offset, now);
  return (during: s.active, day: s.active ? h.d : 0, start: s.start, startsIn: s.startsIn, eid: h.m == 10 && h.d <= 3, hijriYear: s.active ? h.y : (h.m >= 9 ? h.y + 1 : h.y));
}

/// v1.66: how many days a khatma started on the [day]th of Ramadan has to end with it, counting 29 days so it is
/// done whichever way the month goes. Null when fewer than three are left: the Quran is not to be read in less.
int? ramadanKhatmaDays(int day) => 30 - day >= 3 ? 30 - day : null;

// ---- Acts ticked per day: { "2026-12-03": ["ramadan:fast", …] } ----
Future<Map<String, List<String>>> loadSeasonLog() async => {for (final e in (await Store.get<Map>('seasonLog', {})).entries) e.key as String: List<String>.from(e.value)};

Future<Map<String, List<String>>> toggleSeasonAct(String season, String act, [DateTime? date]) async {
  final log = await loadSeasonLog();
  final k = dateKey(date);
  final tag = '$season:$act';
  final day = log[k] ?? [];
  final on = !day.contains(tag);
  log[k] = on ? [...day, tag] : day.where((t) => t != tag).toList();
  final keys = log.keys.toList()..sort();
  for (final old in keys.take((keys.length - 400).clamp(0, keys.length))) {
    log.remove(old);
  }
  await Store.set('seasonLog', log);
  if (on) await Tracker.markActive();
  return log;
}

Set<String> doneOn(Map<String, List<String>> log, String season, [DateTime? date]) =>
    {for (final t in log[dateKey(date)] ?? <String>[]) if (t.startsWith('$season:')) t.split(':')[1]};

List<({DateTime date, int done})> seasonDays(Map<String, List<String>> log, String season, DateTime start, int length) => [
      for (var i = 0; i < length; i++)
        (date: _add(start, i), done: (log[dateKey(_add(start, i))] ?? []).where((t) => t.startsWith('$season:')).length),
    ];
