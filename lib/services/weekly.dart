import 'dart:math' as math;
import '../util/ar.dart' show dateKey;
import 'prayer.dart' show prayerKeys;
import 'quran_tools.dart';
import 'tracker.dart';

/// «تقريري الأسبوعي»: the last seven days against the seven before them, built only from what the
/// app already keeps — Store `tracker` (prayers 0/1/2 and habits per day), Store `pagesRead` and
/// Store `readGoal`. Nothing new is stored. Same rules as the web app's src/weekly.ts.

/// One day of the report.
class WeekDay {
  final DateTime date;

  /// The five prayers in order (Fajr … Isha): 0 = not logged, 1 = prayed, 2 = in congregation.
  final List<int> states;

  /// Morning and evening azkar ticked (0–2), other habits ticked, Mushaf pages read.
  final int azkar, habits, pages;
  const WeekDay(this.date, this.states, this.azkar, this.habits, this.pages);

  int get prayers => states.where((s) => s > 0).length;
  int get jamaah => states.where((s) => s == 2).length;
  bool get any => prayers > 0 || azkar > 0 || habits > 0 || pages > 0;

  /// 0–1: prayers weigh half, azkar and the Quran goal a fifth each, other habits a tenth.
  double score(int goal) => 0.5 * prayers / 5 + 0.2 * azkar / 2 + 0.2 * math.min(1, pages / goal) + 0.1 * math.min(1, habits / 2);
}

/// Seven days, oldest first.
class WeekStat {
  final List<WeekDay> days;
  const WeekStat(this.days);

  int _sum(int Function(WeekDay) f) => days.fold(0, (a, d) => a + f(d));
  int get prayers => _sum((d) => d.prayers);
  int get jamaah => _sum((d) => d.jamaah);
  int get fullDays => days.where((d) => d.prayers >= 5).length;
  int get azkar => _sum((d) => d.azkar);
  int get habits => _sum((d) => d.habits);
  int get pages => _sum((d) => d.pages);
  int goalDays(int goal) => days.where((d) => d.pages >= goal).length;
  bool get any => days.any((d) => d.any);

  /// 0–100, same weights as [WeekDay.score]: prayers out of 35, azkar out of 14, pages out of a
  /// week of the daily goal, other habits out of 14 (two a day).
  int score(int goal) => (100 *
          (0.5 * prayers / 35 + 0.2 * azkar / 14 + 0.2 * math.min(1, pages / (goal * 7)) + 0.1 * math.min(1, habits / 14)))
      .round()
      .clamp(0, 100);

  /// The day with the highest score (the latest one on a tie), or null for an empty week.
  WeekDay? best(int goal) {
    WeekDay? b;
    for (final d in days) {
      if (d.any && (b == null || d.score(goal) >= b.score(goal))) b = d;
    }
    return b;
  }
}

class WeeklyReport {
  final WeekStat week, prev;
  final int goal;

  /// Days in a row with all five prayers, ending today (or yesterday while today is not complete).
  final int streak;
  const WeeklyReport(this.week, this.prev, this.goal, this.streak);

  static const _azkar = {'morningAzkar', 'eveningAzkar'};

  static Future<WeeklyReport> load() async {
    final all = await Tracker.all();
    final pages = await QuranTools.pagesReadByDay();
    final goal = math.max(1, await QuranTools.readGoal());
    final now = DateTime.now();

    WeekDay day(DateTime d) {
      final k = dateKey(d);
      final rec = all[k] is Map ? all[k] as Map : const {};
      final p = rec['prayers'] is Map ? rec['prayers'] as Map : const {};
      final h = rec['habits'] is Map ? rec['habits'] as Map : const {};
      final states = [for (final key in prayerKeys) p[key] is num ? (p[key] as num).toInt().clamp(0, 2) : 0];
      var azkar = 0, habits = 0;
      for (final e in h.entries) {
        if (e.value != true) continue;
        _azkar.contains(e.key) ? azkar++ : habits++;
      }
      return WeekDay(d, states, azkar, habits, pages[k] ?? 0);
    }

    // Calendar days (not 24-hour steps), so a clock change never skips or repeats a day.
    final days = [for (var i = 13; i >= 0; i--) day(DateTime(now.year, now.month, now.day - i))];

    var d = DateTime(now.year, now.month, now.day);
    int full(DateTime x) => day(x).prayers;
    if (full(d) < 5) d = DateTime(d.year, d.month, d.day - 1);
    var streak = 0;
    while (streak < 1000 && full(d) >= 5) {
      streak++;
      d = DateTime(d.year, d.month, d.day - 1);
    }
    return WeeklyReport(WeekStat(days.sublist(7)), WeekStat(days.sublist(0, 7)), goal, streak);
  }

  bool get empty => !week.any && !prev.any;
  int get score => week.score(goal);

  /// One encouraging line chosen from the numbers (no quotations, nothing invented).
  String get cheer {
    if (!week.any) return 'أسبوع جديد وفرصة جديدة، ابدأ اليوم بصلاة تسجّلها';
    if (week.fullDays == 7) return 'حافظت على الصلوات الخمس طوال الأسبوع، ثبّتك الله';
    if (score >= 85) return 'أسبوع مبارك، زادك الله من فضله';
    if (prev.any && week.prayers > prev.prayers) return 'صلواتك هذا الأسبوع أكثر من الذي قبله، فاستمر';
    if (week.goalDays(goal) == 7) return 'بلغت وردك من القرآن كل يوم، بارك الله فيك';
    if (prev.any && week.pages > prev.pages) return 'قرأت من القرآن أكثر من الأسبوع الماضي، زادك الله';
    if (week.azkar < 7) return 'اجعل لأذكار الصباح والمساء وقتًا ثابتًا في يومك';
    if (week.prayers < 21) return 'ابدأ أسبوعك القادم بالمحافظة على الفجر، وما بعده أيسر';
    return 'كل خطوة في الطاعة محفوظة لك، فاستمر ولو بالقليل';
  }
}
