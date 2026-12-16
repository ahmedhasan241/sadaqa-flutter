/// Arabic digits and counted nouns with correct grammar (same rules as the RN app).
const _digits = '٠١٢٣٤٥٦٧٨٩';

String toAr(Object n) => n.toString().replaceAllMapped(RegExp(r'\d'), (m) => _digits[int.parse(m[0]!)]);

/// Arabic-Indic (and Persian) digits typed by the user → Western digits, for parsing numbers.
String fromAr(String s) {
  const persian = '۰۱۲۳۴۵۶۷۸۹';
  final out = StringBuffer();
  for (final ch in s.split('')) {
    final i = _digits.indexOf(ch), j = persian.indexOf(ch);
    out.write(i >= 0 ? '$i' : (j >= 0 ? '$j' : ch));
  }
  return out.toString();
}

class Noun {
  final String one, two, few, many;
  const Noun(this.one, this.two, this.few, this.many);
}

/// 0 → «٠ أيام», 1 → «يوم واحد», 2 → «يومين», 3–10 → «٥ أيام», 11+ → «١٥ يومًا».
/// The word for «days» after a number written in digits: ١ يوم، ٣ أيام، ١١ يومًا.
String daysWord(int n) => n <= 2 ? 'يوم' : (n % 100 >= 3 && n % 100 <= 10 ? 'أيام' : 'يومًا');

String arCount(int n, Noun w) {
  if (n == 0) return '${toAr(0)} ${w.few}';
  if (n == 1) return w.one;
  if (n == 2) return w.two;
  final tail = n % 100;
  return '${toAr(n)} ${tail >= 3 && tail <= 10 ? w.few : w.many}';
}

const topicsN = Noun('موضوع واحد', 'موضوعان', 'مواضيع', 'موضوعًا');
const dhikrsN = Noun('ذكر واحد', 'ذكران', 'أذكار', 'ذكرًا');
const chaptersN = Noun('باب واحد', 'بابان', 'أبواب', 'بابًا');
const ayahsN = Noun('آية واحدة', 'آيتان', 'آيات', 'آية');
const daysN = Noun('يوم واحد', 'يومين', 'أيام', 'يومًا');
const minutesN = Noun('دقيقة واحدة', 'دقيقتان', 'دقائق', 'دقيقة');
const pagesN = Noun('صفحة واحدة', 'صفحتين', 'صفحات', 'صفحة');
const timesN = Noun('مرة واحدة', 'مرتين', 'مرات', 'مرة');
const pointsN = Noun('نقطة واحدة', 'نقطتان', 'نقاط', 'نقطة');
const prayersN = Noun('صلاة واحدة', 'صلاتان', 'صلوات', 'صلاة');
const rakahsN = Noun('ركعة واحدة', 'ركعتان', 'ركعات', 'ركعة');
const notesN = Noun('إشعار واحد', 'إشعاران', 'إشعارات', 'إشعارًا');
const scheduledN = Noun('تنبيه واحد مجدول', 'تنبيهان مجدولان', 'تنبيهات مجدولة', 'تنبيهًا مجدولًا');
const advicesN = Noun('نصيحة واحدة', 'نصيحتان', 'نصائح', 'نصيحة');
const namesN = Noun('اسم واحد', 'اسمان', 'أسماء', 'اسمًا');
const readersN = Noun('قارئ واحد', 'قارئين', 'قرّاء', 'قارئًا');

String two(int n) => n.toString().padLeft(2, '0');

/// "2026-12-03"
String dateKey([DateTime? d]) {
  final x = d ?? DateTime.now();
  return '${x.year}-${two(x.month)}-${two(x.day)}';
}

/// 12-hour clock in Arabic digits, e.g. «٤:٥٥ ص».
String clock(DateTime t) {
  final h = t.hour % 12 == 0 ? 12 : t.hour % 12;
  return '${toAr(h)}:${toAr(two(t.minute))} ${t.hour < 12 ? 'ص' : 'م'}';
}

/// Removes Arabic diacritics so searches match with or without tashkeel.
String plain(String s) => s
    .replaceAll(RegExp(r'[ً-ْٰـۖ-ۭ]'), '')
    .replaceAll(RegExp('[أإآٱ]'), 'ا')
    .replaceAll('ة', 'ه')
    .replaceAll('ى', 'ي');

/// Arabic text without diacritics, with the alef/ya/ta-marbuta variants unified — for searching.
String stripTashkeel(String s) => s
    .replaceAll(RegExp('[\u064B-\u065F\u0670\u06D6-\u06ED\u0640]'), '')
    .replaceAll(RegExp('[ٱأإآ]'), 'ا')
    .replaceAll('ى', 'ي')
    .replaceAll('ة', 'ه');
