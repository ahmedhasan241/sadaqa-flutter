// Counting calendar days. Subtracting two local DateTimes and taking `.inDays` floors whole 24-hour spans, so a
// span over the spring clock change (an hour short) loses a day: 149 days instead of 150 to Eid al-Adha 1448 from
// 17 December 2026 in Cairo, a «الجمعة القادمة» a day early, a streak broken across that night, and two days'
// prayer alerts sharing one id. Counting on the UTC calendar instead ignores the time of day and the clock change.

/// Whole calendar days from [a]'s date to [b]'s date (negative when [b] is earlier).
int daysBetween(DateTime a, DateTime b) => DateTime.utc(b.year, b.month, b.day).difference(DateTime.utc(a.year, a.month, a.day)).inDays;

/// Days since 1 January of [d]'s year: 0 on 1 January.
int dayOfYear(DateTime d) => daysBetween(DateTime(d.year), d);
