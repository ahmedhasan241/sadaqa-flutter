import '../data/repo.dart';
import '../util/ar.dart';
import 'seasons.dart';
import 'store.dart';
import 'tracker.dart';

/// Ready-made worship plans (assets/data/plans.json, same file and rules as the RN app): tasks
/// for every day plus tasks per stage (a day or a week). A plan runs by itself while one of its
/// anchor seasons is on (season start + offset), or from the day the person starts it by hand.
Future<List<Map<String, dynamic>>> loadPlans() async => [for (final p in (await Repo.load('plans'))['plans'] as List) Map<String, dynamic>.from(p)];

DateTime _mid(DateTime d) => DateTime(d.year, d.month, d.day);
DateTime _add(DateTime d, int n) => DateTime(d.year, d.month, d.day + n);
DateTime _fromKey(String k) {
  final p = k.split('-').map(int.parse).toList();
  return DateTime(p[0], p[1], p[2]);
}

const _key = 'planLogs';

/// planId → {started?: date, stopped?: bool, done: {date: [taskIds]}}
Future<Map<String, dynamic>> loadPlanLogs() async => Map<String, dynamic>.from(await Store.get<Map>(_key, {}));

Map<String, dynamic> _log(Map<String, dynamic> logs, String id) => Map<String, dynamic>.from(logs[id] ?? {'done': {}});

class PlanStatus {
  final bool active, manual;
  final int day, startsIn;
  final DateTime start;
  const PlanStatus(this.active, this.day, this.start, this.startsIn, this.manual);
}

int planLength(Map p) => (p['stages'] as List).fold<int>(0, (n, s) => n + (s['days'] as int));

/// When each anchor season starts in the Hijri years around today, shifted by the anchor offset.
(int, int)? _rangeStart(String season) => seasonRangeStart(season);

List<DateTime> _anchorStarts(Map plan, int offset, DateTime now) {
  final h = hijriToday(offset, now);
  final out = <DateTime>[];
  for (final a in plan['anchors'] as List) {
    final from = _rangeStart(a['season'] as String);
    if (from == null) continue;
    for (final y in [h.y - 1, h.y, h.y + 1]) {
      out.add(_add(gregorianOf(from.$2, from.$1, y, offset), a['offset'] as int));
    }
  }
  return out..sort();
}

PlanStatus planStatus(Map plan, Map? log, int offset, [DateTime? now]) {
  final today = _mid(now ?? DateTime.now());
  final len = planLength(plan);
  final stopped = log?['stopped'] == true;
  final started = log?['started'] as String?;
  if (started != null && !stopped) {
    final start = _fromKey(started);
    final day = daysBetween(start, today) + 1;
    if (day >= 1 && day <= len) return PlanStatus(true, day, start, 0, true);
  }
  final starts = _anchorStarts(plan, offset, today);
  if (!stopped) {
    for (final s in starts) {
      final day = daysBetween(s, today) + 1;
      if (day >= 1 && day <= len) return PlanStatus(true, day, s, 0, false);
    }
  }
  final next = starts.where((s) => s.isAfter(today)).firstOrNull;
  return next != null ? PlanStatus(false, 0, next, daysBetween(today, next), false) : PlanStatus(false, 0, today, -1, false);
}

/// Stage of a plan day (1-based): its index and the stage itself.
(int, Map) stageOf(Map plan, int day) {
  final stages = plan['stages'] as List;
  var left = day;
  for (var i = 0; i < stages.length; i++) {
    if (left <= (stages[i]['days'] as int)) return (i, stages[i] as Map);
    left -= stages[i]['days'] as int;
  }
  return (stages.length - 1, stages.last as Map);
}

List<Map> tasksFor(Map plan, int day) => [for (final t in plan['daily'] as List) t as Map, for (final t in stageOf(plan, day).$2['tasks'] as List) t as Map];

Set<String> doneOnDay(Map? log, DateTime date) => {...((log?['done'] as Map?)?[dateKey(date)] as List? ?? []).cast<String>()};

Future<Map<String, dynamic>> _save(Map<String, dynamic> logs) async {
  await Store.set(_key, logs);
  return logs;
}

Future<Map<String, dynamic>> startPlan(String id) async {
  final logs = await loadPlanLogs();
  final l = _log(logs, id)
    ..['started'] = dateKey(DateTime.now())
    ..['stopped'] = false;
  return _save(logs..[id] = l);
}

Future<Map<String, dynamic>> stopPlan(String id) async {
  final logs = await loadPlanLogs();
  final l = _log(logs, id)
    ..remove('started')
    ..['stopped'] = true;
  return _save(logs..[id] = l);
}

/// Undo "stop" so a seasonal plan runs by itself again.
Future<Map<String, dynamic>> resumePlan(String id) async {
  final logs = await loadPlanLogs();
  return _save(logs..[id] = (_log(logs, id)..['stopped'] = false));
}

Future<Map<String, dynamic>> togglePlanTask(String id, String task, [DateTime? date]) async {
  final logs = await loadPlanLogs();
  final l = _log(logs, id);
  final done = Map<String, dynamic>.from(l['done'] as Map? ?? {});
  final k = dateKey(date ?? DateTime.now());
  final list = [...(done[k] as List? ?? []).cast<String>()];
  final on = !list.contains(task);
  on ? list.add(task) : list.remove(task);
  done[k] = list;
  // Keep about a year of history.
  final keys = done.keys.toList()..sort();
  for (final old in keys.take((keys.length - 400).clamp(0, keys.length))) {
    done.remove(old);
  }
  if (on) Tracker.markActive();
  return _save(logs..[id] = (l..['done'] = done));
}

/// Ticked share of every day of the current run (for the days grid).
List<({int day, double ratio, bool future})> runDays(Map plan, Map? log, PlanStatus s) {
  if (!s.active) return [];
  final len = planLength(plan);
  return [
    for (var i = 0; i < len; i++)
      (
        day: i + 1,
        ratio: () {
          final total = tasksFor(plan, i + 1).length;
          final done = doneOnDay(log, _add(s.start, i)).length;
          return total == 0 ? 0.0 : (done / total).clamp(0.0, 1.0);
        }(),
        future: i + 1 > s.day,
      ),
  ];
}

/// «جارية — اليوم ٣ من ٣٠» / «تبدأ تلقائيًا بعد ١٢ يومًا» / «ابدأها متى شئت».
String planWhen(Map p, PlanStatus s) => s.active
    ? 'جارية — اليوم ${toAr(s.day)} من ${toAr(planLength(p))}'
    : s.startsIn == 1
        ? 'تبدأ غدًا'
        : s.startsIn > 0
            ? 'تبدأ تلقائيًا بعد ${toAr(s.startsIn)} ${s.startsIn <= 10 ? 'أيام' : 'يومًا'}'
            : 'ابدأها متى شئت';
