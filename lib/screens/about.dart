import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import '../routes.dart';
import '../theme.dart';
import '../widgets/ui.dart';
import 'library.dart' show libraryCredit;

/// Shown in «المزيد» and here; keep in step with `version:` in pubspec.yaml.
const appVersion = '1.42.0';

/// Where the app's content comes from, with each source's licence where it is known.
const _sources = <({String name, String use, String? licence, String url})>[
  (name: 'مشروع OpenITI (الإصدار 2025.1.9)', use: 'المكتبة الإسلامية: نصوص أكثر من ٤٠٠٠ كتاب من التراث. $libraryCredit', licence: 'CC BY-NC-SA 4.0', url: 'https://openiti.org'),
  (name: 'hadith-api — fawazahmed0', use: 'كتب الحديث: نصوص البخاري ومسلم والسنن والموطأ والأربعين النووية والأحاديث القدسية والأربعين للدهلوي، مع أحكام الشيخ الألباني حيث وُجدت — في قارئ كتب الحديث، وحديث اليوم، والبحث، والقراءة بالأبواب (عبر cdn.jsdelivr.net).', licence: null, url: 'https://github.com/fawazahmed0/hadith-api'),
  (name: 'Open-Hadith-Data', use: 'مسند الإمام أحمد وسنن الدارمي في قارئ كتب الحديث وفي «التحقق من حديث»، بلا حكم على أحاديثهما.', licence: 'ODbL', url: 'https://github.com/mhashim6/Open-Hadith-Data'),
  (name: 'Al Quran Cloud / Islamic Network', use: 'نص القرآن الكريم والتفاسير الستة (api.alquran.cloud)، وتلاوة الآية الواحدة (cdn.islamic.network).', licence: null, url: 'https://alquran.cloud'),
  (name: 'EveryAyah', use: 'تلاوات «احفظ مع المعلّم» في ركن الطفل: المنشاوي مع الأطفال والحصري المعلّم، آيةً آية.', licence: null, url: 'https://everyayah.com'),
  (name: 'mp3quran.net', use: 'تلاوات القرّاء وإذاعات القرآن الكريم، والمصاحف الكاملة لعشرات القرّاء في قسم «القرآن والتجويد» بالبودكاست.', licence: null, url: 'https://mp3quran.net'),
  (name: 'QuranicAudio', use: 'تلاوات إضافية: تراويح الحرمين، وروايات أخرى، والتلاوات مع الترجمة.', licence: null, url: 'https://quranicaudio.com'),
  (name: 'أرشيف الإنترنت (archive.org)', use: 'تلاوات قرّاء ليسوا في المصدرين السابقين: محمد أحمد حسن، وحجاج الهنداوي، وأحمد الرزيقي، والطنطاوي، وكبار المجوّدين المصريين مثل علي محمود والشعشاعي ومحمد عمران (مختارات)، والحافظ خليل إسماعيل، وأئمة الحرم، وقرّاء المغرب العربي، وغيرهم؛ وروايات أخرى لقرّاء موجودين فيهما، مثل يوسف بن نوح ومفتاح السلطني — رفعها أصحابها للاستماع غير التجاري، والتسجيلات ملك أصحابها.', licence: null, url: 'https://archive.org'),
  (name: 'تي في قرآن (tvquran.com)', use: 'تلاوة الشيخ الشحات محمد أنور كاملة، وتلاوات ٣٤ قارئًا آخرين بروايات حفص وورش وقالون ورواية روح عن يعقوب، وفق شروط الموقع (لغير الأغراض التجارية).', licence: null, url: 'https://www.tvquran.com'),
  (name: 'ويكي مصدر (ar.wikisource.org)', use: 'قوبلت أبيات «تحفة الأطفال» للجمزوري و«المقدمة الجزرية» لابن الجزري في «أحكام التجويد» على نسختيهما هناك.', licence: null, url: 'https://ar.wikisource.org'),
  (name: 'الموقع الرسمي للقارئ محمد أحمد حسن', use: 'سور من تسجيلاته لإذاعة القرآن الكريم.', licence: null, url: 'https://alqari-mohamed-ahmed-hassan.github.io/'),
  (name: 'حصن المسلم', use: 'أذكار حصن المسلم من تأليف الشيخ سعيد بن علي بن وهف القحطاني، والتسجيلات الصوتية من موقع حصن المسلم.', licence: null, url: 'https://www.hisnmuslim.com'),
  (name: 'مكتبة adhan', use: 'حساب مواقيت الصلاة واتجاه القبلة على الهاتف.', licence: 'MIT', url: 'https://pub.dev/packages/adhan'),
  (name: 'الأذان المرفق بالتطبيق', use: 'تسجيل «Beautiful adhan» من Adam-synagda على Wikimedia Commons.', licence: 'CC0', url: 'https://commons.wikimedia.org/wiki/File:Beautiful_adhan.mp3'),
  (name: 'تسجيلات المؤذنين', use: 'في «اختر المؤذن»: تُحمَّل عند طلبك من مواقعها الأصلية — Internet Archive وAssabile وAlAdhan وتطبيق Prayer Times مفتوح المصدر (metinkale38) وWikimedia Commons — ومصدر كل تسجيل مكتوب تحته. التسجيلات ملك أصحابها.', licence: null, url: 'https://archive.org/details/athan_sound'),
  (name: 'Wikimedia Commons', use: 'أذان عاقب عزيز (رفعه Atcovi) وأذان رفعه Andrewler، في «اختر المؤذن».', licence: 'CC BY-SA 4.0', url: 'https://commons.wikimedia.org/wiki/File:The_Adhan_-_Muslim_Call_to_Prayer_-_Aaqib_Azeez.mp3'),
  (name: 'مكتبة hijri', use: 'التاريخ الهجري وفق تقويم أم القرى، ومحوّل التاريخ.', licence: 'BSD-2-Clause', url: 'https://pub.dev/packages/hijri'),
  (name: 'Open-Meteo Geocoding', use: 'البحث عن المدن باسمها في الإعدادات.', licence: null, url: 'https://open-meteo.com'),
  (name: 'OpenStreetMap (Overpass وNominatim)', use: 'قائمة «المساجد القريبة» وأماكنها على الخريطة. © المساهمون في OpenStreetMap.', licence: 'ODbL', url: 'https://www.openstreetmap.org/copyright'),
  (name: 'BigDataCloud', use: 'معرفة اسم مدينتك من موقعك لحساب المواقيت.', licence: null, url: 'https://www.bigdatacloud.com'),
  (name: 'YouTube وApple Podcasts', use: 'الدروس والبودكاست: المحتوى ملك أصحابه، والتطبيق يعرض الروابط والخلاصات العامة فقط.', licence: null, url: 'https://www.youtube.com'),
  (name: 'خطّا Amiri وCairo', use: 'خطوط النصوص العربية في التطبيق.', licence: 'SIL OFL 1.1', url: 'https://fonts.google.com'),
];

/// «عن التطبيق والمصادر»: free for the sake of Allah, what is (and isn't) sent anywhere, and credits.
class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) => AppPage(title: 'عن التطبيق والمصادر', children: [
        const HeroBanner(
          kicker: 'ازرع اليوم ما تحصده غدًا',
          title: 'غَرْس',
          subtitle: 'تطبيق يجمع القرآن والأذكار والعلم النافع، صدقةً عن كل من ساهم فيه وعن أحبابنا الراحلين',
          icon: Icons.eco_rounded,
        ),
        AppButton('الجديد في غَرْس', icon: Icons.auto_awesome_rounded, outline: true, onPressed: () => go(context, routeFor('/whats-new')!)),
        AppCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Image.asset('assets/images/logo.png', width: 40, height: 40, semanticLabel: 'شعار غَرْس'),
              ),
              const SizedBox(width: S.md),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('لماذا «غَرْس»؟', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16.5)),
                  Text('الغَرْس: أن تزرع شجرة تبقى بعدك وتُثمر.', style: TextStyle(fontSize: 13, height: 1.7, color: C.muted)),
                ]),
              ),
            ]),
            const SizedBox(height: S.sm),
            Text('عن أنس رضي الله عنه قال: قال رسول الله ﷺ:', style: TextStyle(fontSize: 13, height: 1.7, color: C.muted)),
            Text(
              '«مَا مِنْ مُسْلِمٍ يَغْرِسُ غَرْسًا، أَوْ يَزْرَعُ زَرْعًا، فَيَأْكُلُ مِنْهُ طَيْرٌ أَوْ إِنْسَانٌ أَوْ بَهِيمَةٌ، إِلاَّ كَانَ لَهُ بِهِ صَدَقَةٌ»',
              style: TextStyle(fontFamily: F.serif, fontSize: 18, height: 1.9, color: C.text),
            ),
            const SizedBox(height: S.xs),
            Text('رواه البخاري (٢٣٢٠) ومسلم (١٥٥٣) — صحيح', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: C.pick(const Color(0xFF8F3F1F), C.gold))),
            const SizedBox(height: S.sm),
            const Text(
              'ومن هذا الحديث جاء الاسم: كل خير تزرعه اليوم — ذكرٌ تقوله، أو علمٌ تنشره، أو دعوةٌ لأحبابك — نرجو أن يبقى أجره ويُثمر لك غدًا.',
              style: TextStyle(fontSize: 14, height: 1.8),
            ),
          ]),
        ),
        AppCard(
          color: C.primarySoft,
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(Icons.verified_rounded, color: C.primary, size: 28),
            SizedBox(width: S.md),
            Expanded(
              child: Text(
                'التطبيق مجاني بالكامل لوجه الله تعالى: بلا إعلانات، ولا اشتراكات، ولا تبرعات، ولا أي مدفوعات — ولا يجمع بياناتك الشخصية.',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5, height: 1.8, color: C.pick(C.primaryDark, const Color(0xFFE6ECD6))),
              ),
            ),
          ]),
        ),
        AppCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [Icon(Icons.lock_rounded, color: C.gold, size: 20), SizedBox(width: S.sm), Text('خصوصيتك', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16.5))]),
            const SizedBox(height: S.sm),
            for (final t in const [
              'لا نطلب حسابًا ولا بريدًا ولا رقم هاتف.',
              'قائمة أحبابك الراحلين تبقى على هاتفك؛ والأسماء التي تختار نشرها في «ادع للجميع» تُرسل إلى خادمنا للمراجعة فقط.',
              'يُستخدم معرّف عشوائي مجهول للجهاز لمنع إساءة الاستخدام، وتُرسل تقارير الأعطال التقنية بلا أي بيانات شخصية.',
              'موقعك يُستخدم لحساب مواقيت الصلاة واتجاه القبلة، ولا يُرسل منه إلا الإحداثيات إلى خدمة معرفة اسم المدينة — وإلى OpenStreetMap حين تفتح «المساجد القريبة» فقط.',
              'المحفوظات والإعدادات وسجل عباداتك محفوظة على هاتفك وحده.',
            ])
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Padding(padding: EdgeInsets.only(top: 9), child: Icon(Icons.circle, size: 6, color: C.gold)),
                  const SizedBox(width: S.sm),
                  Expanded(child: Text(t, style: const TextStyle(fontSize: 14, height: 1.8))),
                ]),
              ),
          ]),
        ),
        const SectionTitle('المصادر والتراخيص'),
        for (final s in _sources)
          AppCard(
            padding: const EdgeInsets.all(S.md),
            onTap: () => launchUrl(Uri.parse(s.url), mode: LaunchMode.externalApplication),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text(s.name, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5, color: C.primary))),
                if (s.licence != null)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
                    decoration: BoxDecoration(color: C.goldSoft, borderRadius: BorderRadius.circular(99)),
                    child: Text(s.licence!, textDirection: TextDirection.ltr, style: TextStyle(color: C.pick(const Color(0xFF8A5E1C), C.gold), fontWeight: FontWeight.w700, fontSize: 11.5)),
                  ),
              ]),
              Text(s.use, style: mutedStyle),
              Row(children: [
                Icon(Icons.open_in_new_rounded, size: 14, color: C.sky),
                const SizedBox(width: 4),
                Flexible(child: Text(s.url.replaceFirst('https://', ''), textDirection: TextDirection.ltr, style: TextStyle(color: C.sky, fontSize: 12.5))),
              ]),
            ]),
          ),
        AppButton(
          'تراخيص المكتبات البرمجية',
          outline: true,
          icon: Icons.code_rounded,
          onPressed: () => showLicensePage(context: context, applicationName: 'غَرْس', applicationVersion: appVersion),
        ),
        AppCard(
          color: C.goldSoft,
          child: const Text(
            'المحتوى الشرعي مبسّط للتعلّم العام وفق ما عليه جمهور العلماء، والأحاديث منسوبة إلى مصادرها مع درجتها حيث وُجدت. وللمسائل الشخصية اسأل عالمًا موثوقًا أو دار الإفتاء في بلدك.',
            style: TextStyle(fontSize: 13, height: 1.8),
          ),
        ),
        Column(children: [
          Text('الإصدار $appVersion', style: mutedStyle),
          Text('غَرْس — ازرع اليوم ما تحصده غدًا', style: TextStyle(fontFamily: F.serif, fontWeight: FontWeight.w700, fontSize: 18, color: C.primary)),
        ]),
      ]);
}
