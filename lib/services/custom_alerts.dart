import 'dart:math';
import '../util/ar.dart';
import 'prayer.dart';
import 'sounds.dart';
import 'store.dart';

/// «تنبيهاتي»: alerts the person makes, each with its own moment, days, sound and volume.
///
/// The moment is a clock time or a prayer time with minutes before or after it (or the middle or the last
/// third of the night, worked out from Maghrib and the next Fajr), so it follows the prayer times through the
/// year. The days are every day, some weekdays, some days of the Hijri month (the white days), or one date;
/// and it can be kept to one Hijri month (Ramadan).
class CustomAlert {
  String id;
  String title;
  String note;
  bool on;
  String anchor; // time | Fajr | Sunrise | Dhuhr | Asr | Maghrib | Isha | prayers | midnight | lastThird
  String time; // HH:mm, when anchor == time
  int offset; // minutes from the anchor (negative = before)
  String repeat; // daily | weekdays | hijri | once
  List<int> days; // weekdays, 0 = Sunday … 6 = Saturday
  List<int> hijriDays; // 1..30
  int hijriMonth; // 0 = every month, 9 = Ramadan…
  String date; // yyyy-MM-dd, when repeat == once
  String sound;
  int volume; // -1 = the phone's alarm volume
  bool loop; // rings until stopped
  bool vibrate;
  String route; // screen to open ('' = home)

  CustomAlert({
    required this.id,
    this.title = '',
    this.note = '',
    this.on = true,
    this.anchor = 'time',
    this.time = '21:00',
    this.offset = 0,
    this.repeat = 'daily',
    List<int>? days,
    List<int>? hijriDays,
    this.hijriMonth = 0,
    this.date = '',
    this.sound = 'raw:chime',
    this.volume = -1,
    this.loop = false,
    this.vibrate = true,
    this.route = '',
  })  : days = days ?? [],
        hijriDays = hijriDays ?? [];

  CustomAlert copy() => CustomAlert.fromJson(toJson());

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'note': note,
        'on': on,
        'anchor': anchor,
        'time': time,
        'offset': offset,
        'repeat': repeat,
        'days': days,
        'hijriDays': hijriDays,
        'hijriMonth': hijriMonth,
        'date': date,
        'sound': sound,
        'volume': volume,
        'loop': loop,
        'vibrate': vibrate,
        'route': route,
      };

  factory CustomAlert.fromJson(Map j) => CustomAlert(
        id: '${j['id'] ?? Random().nextInt(1 << 30)}',
        title: '${j['title'] ?? ''}',
        note: '${j['note'] ?? ''}',
        on: j['on'] != false,
        anchor: '${j['anchor'] ?? 'time'}',
        time: '${j['time'] ?? '21:00'}',
        offset: (j['offset'] as num?)?.toInt() ?? 0,
        repeat: '${j['repeat'] ?? 'daily'}',
        days: [for (final d in (j['days'] as List?) ?? []) (d as num).toInt()],
        hijriDays: [for (final d in (j['hijriDays'] as List?) ?? []) (d as num).toInt()],
        hijriMonth: (j['hijriMonth'] as num?)?.toInt() ?? 0,
        date: '${j['date'] ?? ''}',
        sound: '${j['sound'] ?? 'raw:chime'}',
        volume: (j['volume'] as num?)?.toInt() ?? -1,
        loop: j['loop'] == true,
        vibrate: j['vibrate'] != false,
        route: '${j['route'] ?? ''}',
      );

  /// «قبل المغرب بـ ١٠ دقائق» / «الساعة ٩:٠٠ م».
  String get whenText {
    if (anchor == 'time') return 'الساعة ${clock12(time)}';
    final name = anchorNames[anchor] ?? anchor;
    if (offset == 0) return anchor == 'prayers' ? 'مع أذان كل صلاة' : 'مع $name';
    final m = arCount(offset.abs(), minutesN);
    return '${offset < 0 ? 'قبل' : 'بعد'} $name بـ $m';
  }

  String get daysText {
    final month = hijriMonth > 0 ? ' من ${hijriMonths[hijriMonth - 1]}' : '';
    return switch (repeat) {
      'weekdays' => days.isEmpty ? 'لم تُختر أيام' : (days.length == 7 ? 'كل يوم' : 'كل ${[for (final d in [...days]..sort()) weekdayNames[d]].join('، ')}$month'),
      'hijri' => hijriDays.isEmpty ? 'لم تُختر أيام' : 'أيام ${[for (final d in [...hijriDays]..sort()) toAr(d)].join('، ')} ${hijriMonth > 0 ? 'من ${hijriMonths[hijriMonth - 1]}' : 'من كل شهر هجري'}',
      'once' => date.isEmpty ? 'مرة واحدة' : 'مرة واحدة: ${toAr(date)}',
      _ => hijriMonth > 0 ? 'كل يوم$month' : 'كل يوم',
    };
  }

  /// Does it ring on this day?
  bool onDay(PrayerDay d) {
    if (hijriMonth > 0 && d.hijriMonth != hijriMonth) return false;
    return switch (repeat) {
      'weekdays' => days.contains(d.weekday),
      'hijri' => hijriDays.contains(d.hijriDay),
      'once' => date == dateKey(d.date),
      _ => true,
    };
  }

  /// When it rings on this day ([next] gives the night's end); one per prayer for «كل صلاة».
  List<DateTime> momentsOn(PrayerDay d, PrayerDay? next) {
    final off = Duration(minutes: offset);
    switch (anchor) {
      case 'time':
        final p = time.split(':');
        return [DateTime(d.date.year, d.date.month, d.date.day, int.tryParse(p[0]) ?? 21, int.tryParse(p.length > 1 ? p[1] : '0') ?? 0).add(off)];
      case 'prayers':
        return [for (final k in prayerKeys) d.t[k]!.add(off)];
      case 'midnight':
      case 'lastThird':
        if (next == null) return [];
        final start = d.t['Maghrib']!, end = next.t['Fajr']!;
        final night = end.difference(start);
        return [start.add(anchor == 'midnight' ? night ~/ 2 : night * 2 ~/ 3).add(off)];
      default:
        final t = d.t[anchor];
        return t == null ? [] : [t.add(off)];
    }
  }
}

const anchorNames = {
  'time': 'وقت محدد',
  'Fajr': 'الفجر',
  'Sunrise': 'الشروق',
  'Dhuhr': 'الظهر',
  'Asr': 'العصر',
  'Maghrib': 'المغرب',
  'Isha': 'العشاء',
  'prayers': 'كل صلاة',
  'midnight': 'منتصف الليل',
  'lastThird': 'الثلث الأخير من الليل',
};

const weekdayNames = ['أحد', 'اثنين', 'ثلاثاء', 'أربعاء', 'خميس', 'جمعة', 'سبت'];


String clock12(String hhmm) {
  final p = hhmm.split(':');
  final h = int.tryParse(p[0]) ?? 0, m = int.tryParse(p.length > 1 ? p[1] : '0') ?? 0;
  final h12 = h % 12 == 0 ? 12 : h % 12;
  return '${toAr(h12)}:${toAr(m.toString().padLeft(2, '0'))} ${h < 12 ? 'ص' : 'م'}';
}

class CustomAlerts {
  static Future<List<CustomAlert>> load() async => [for (final j in await Store.get<List>('customAlerts', const [])) CustomAlert.fromJson(j as Map)];

  static Future<void> save(List<CustomAlert> list) => Store.set('customAlerts', [for (final a in list) a.toJson()]);

  /// Every ring of the switched-on alerts over [days], after [now].
  static List<({DateTime at, CustomAlert a})> occurrences(List<CustomAlert> list, List<PrayerDay> days, DateTime now) {
    final out = <({DateTime at, CustomAlert a})>[];
    for (final a in list.where((a) => a.on)) {
      for (var i = 0; i < days.length; i++) {
        if (!a.onDay(days[i])) continue;
        for (final at in a.momentsOn(days[i], i + 1 < days.length ? days[i + 1] : null)) {
          if (at.isAfter(now.add(const Duration(seconds: 30)))) out.add((at: at, a: a));
        }
      }
    }
    out.sort((x, y) => x.at.compareTo(y.at));
    return out.length > 150 ? out.sublist(0, 150) : out;
  }

  static Map<String, dynamic> event(CustomAlert a, DateTime at, AlertSounds s) => {
        'at': at.millisecondsSinceEpoch,
        'kind': 'custom',
        'title': a.title.isEmpty ? '🔔 تنبيه' : a.title,
        'body': a.note.isEmpty ? a.whenText : a.note,
        'sound': AlertSounds.resolve(a.sound),
        'volume': a.volume,
        'loop': a.loop,
        'maxMs': a.loop ? 10 * 60000 : 0,
        'vibrate': a.vibrate,
        'flip': s.flipToStop,
        'route': a.route.isEmpty ? '/' : a.route,
        'keep': true,
      };
}

/// Ready-made alerts to start from (each can be changed after).
List<CustomAlert> customTemplates() {
  String id() => '${DateTime.now().microsecondsSinceEpoch}${Random().nextInt(999)}';
  return [
    CustomAlert(id: id(), title: '🕌 الاستعداد لصلاة الجمعة', note: 'اغتسل وتطيّب والبس أحسن ثيابك وبكّر إلى المسجد — «من اغتسل يوم الجمعة غسل الجنابة ثم راح فكأنما قرّب بدنة» متفق عليه', anchor: 'Dhuhr', offset: -90, repeat: 'weekdays', days: [5], sound: 'raw:chime'),
    CustomAlert(id: id(), title: '🤲 الدعاء بين الأذان والإقامة', note: '«الدعاء لا يُرد بين الأذان والإقامة» رواه أبو داود والترمذي', anchor: 'prayers', offset: 4, repeat: 'daily', sound: 'raw:chime', vibrate: false),
    CustomAlert(id: id(), title: '🌙 آخر وقت العشاء يقترب', note: 'إن لم تكن صليت العشاء فصلّها الآن قبل منتصف الليل', anchor: 'midnight', offset: -20, repeat: 'daily', sound: 'tone:notification'),
    CustomAlert(id: id(), title: '✨ الوتر قبل النوم', note: '«اجعلوا آخر صلاتكم بالليل وترًا» متفق عليه', anchor: 'Isha', offset: 90, repeat: 'daily', sound: 'raw:chime'),
    CustomAlert(id: id(), title: '⏰ منبه السحور', note: '«تسحّروا فإن في السحور بركة» متفق عليه', anchor: 'Fajr', offset: -45, repeat: 'daily', hijriMonth: 9, sound: 'tone:alarm', loop: true),
    CustomAlert(id: id(), title: '🍽️ دعوة الصائم قبل المغرب', note: 'اقترب الإفطار — «ثلاث دعوات لا تُرد: دعوة الصائم…» رواه البيهقي — ادعُ الآن', anchor: 'Maghrib', offset: -15, repeat: 'weekdays', days: [1, 4], sound: 'raw:chime'),
    CustomAlert(id: id(), title: '⚪ غدًا من الأيام البيض', note: '«صوم ثلاثة أيام من كل شهر صوم الدهر كله» متفق عليه — انوِ صيام الغد', anchor: 'Maghrib', offset: 30, repeat: 'hijri', hijriDays: [12, 13, 14], sound: 'raw:chime'),
    CustomAlert(id: id(), title: '🌅 قيام الليل', note: '«ينزل ربنا كل ليلة إلى السماء الدنيا حين يبقى ثلث الليل الآخر» متفق عليه', anchor: 'lastThird', offset: 0, repeat: 'daily', sound: 'tone:alarm', loop: true),
    CustomAlert(id: id(), title: '📿 ورد الاستغفار', note: 'أستغفر الله العظيم الذي لا إله إلا هو الحي القيوم وأتوب إليه', anchor: 'time', time: '16:00', repeat: 'daily', sound: 'raw:chime', route: '/tasbih'),
    CustomAlert(id: id(), title: '📖 سورة الملك قبل النوم', note: '«هي المانعة، هي المنجية، تنجيه من عذاب القبر» رواه الترمذي', anchor: 'Isha', offset: 60, repeat: 'daily', sound: 'raw:chime', route: '/quran'),
  ];
}
