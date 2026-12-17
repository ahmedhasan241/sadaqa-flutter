import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/review.dart';
import '../theme.dart';
import '../widgets/ui.dart';

/// Shown in «المزيد» and here; keep in step with `version:` in pubspec.yaml.
const appVersion = '1.62.6';

/// The full policy, also linked from the App Store listing.
const privacyUrl = 'https://sadaqa-zeta.vercel.app/privacy';

/// «عن التطبيق»: free for the sake of Allah, and what is (and isn't) sent anywhere. Sources are credited on
/// the screens that use them (library, mosques, hadith, each recitation), not listed here.
class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) => AppPage(title: 'عن التطبيق', children: [
        const HeroBanner(
          kicker: 'ازرع اليوم ما تحصده غدًا',
          title: 'غَرْس',
          subtitle: 'تطبيق يجمع القرآن والأذكار والعلم النافع، صدقةً عن كل من ساهم فيه وعن أحبابنا الراحلين',
          icon: Icons.eco_rounded,
        ),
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
              'قائمة أحبابك الراحلين تبقى على هاتفك؛ والأسماء التي تختار نشرها في «ادع للجميع» تُرسل إلى خادمنا للمراجعة فقط، ومعها تاريخ الوفاة الذي يظهر للجميع ليُذكَّروا بالدعاء في ذكراه.',
              'الختمة الجماعية تُحفظ على خادمنا باسم من تُهدى له، ويُعرف القارئ فيها بمعرّف الجهاز المجهول وحده.',
              'يُستخدم معرّف عشوائي مجهول للجهاز لمنع إساءة الاستخدام، وتُرسل تقارير الأعطال التقنية بلا أي بيانات شخصية.',
              'يُرسل التطبيق مرة في اليوم أنه فُتح ونوع الجهاز فقط، بلا معرّف، لنعرف عدد من يستخدمونه؛ ولا يُحفظ إلا العدد.',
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
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                onPressed: () => launchUrl(Uri.parse(privacyUrl), mode: LaunchMode.externalApplication),
                icon: const Icon(Icons.policy_rounded),
                label: const Text('سياسة الخصوصية كاملة'),
              ),
            ),
          ]),
        ),
        AppButton(
          'قيّم غَرْس في المتجر',
          icon: Icons.star_rounded,
          onPressed: Review.openStore,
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
