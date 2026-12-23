# «غَرْس» على App Store

نسخة آيفون بتتبني على Mac من GitHub (`.github/workflows/ios.yml`)، لأن مفيش Mac هنا.
- Bundle ID: `com.sadaqa.ghars`
- آيفون بس (مش آيباد)، ومن iOS 15 وطالع.
- رابط الخصوصية: https://sadaqa-zeta.vercel.app/privacy

## ١. خطوات على موقع Apple (صاحب الحساب بس اللي يعملها)

1. **سجّل الـ Bundle ID.** من developer.apple.com/account افتح Certificates, Identifiers & Profiles › Identifiers، ودوس **+** واختار App IDs ثم App.
   - Description: `Ghars`
   - Bundle ID: Explicit = `com.sadaqa.ghars`
   - مفيش Capabilities محتاجة. دوس Continue ثم Register.
2. **اعمل التطبيق في App Store Connect.** من appstoreconnect.apple.com افتح Apps، ودوس **+** ثم New App.
   - Platform: iOS
   - Name: `غَرْس - Ghars` (`غَرْس` لوحده محجوز). التطبيق اتعمل يوم ٩ ديسمبر ٢٠٢٦ ورقمه عند Apple ‏6844809621.
   - Primary Language: Arabic
   - Bundle ID: `com.sadaqa.ghars`
   - SKU: `ghars-ios`
   - User Access: Full Access
3. **اعمل مفتاح API للبناء.** من Users and Access › Integrations › App Store Connect API › Team Keys دوس **Generate API Key**.
   - الاسم: `GitHub build`
   - Access: **Admin**، عشان البناء يعمل شهادة التوقيع لوحده.
   - نزّل ملف `AuthKey_XXXX.p8`. بيتنزل **مرة واحدة بس**، فاحفظه.
   - انسخ **Key ID** و**Issuer ID** اللي فوق الجدول.
4. **هات الـ Team ID.** من developer.apple.com/account افتح Membership details، وهتلاقي Team ID من ١٠ حروف.
5. **حط الأسرار في GitHub.** من github.com/ahmedhasan241/sadaqa-flutter افتح Settings › Secrets and variables › Actions، ودوس **New repository secret** أربع مرات:

   | Name | القيمة |
   |---|---|
   | `APPLE_TEAM_ID` | الـ Team ID |
   | `ASC_KEY_ID` | الـ Key ID |
   | `ASC_ISSUER_ID` | الـ Issuer ID |
   | `ASC_KEY_P8` | افتح ملف `.p8` بالـ Notepad وانسخ النص كله، ومعاه سطري BEGIN وEND |

6. **ارفع البناء.** من Actions › iOS › Run workflow علّم على **upload** ودوس Run.
   - البناء بيظهر في App Store Connect › TestFlight بعد ١٥–٣٠ دقيقة. أول بناء نجح: 1.47.0 (58.8).
   - لو Apple رفض البناء في المعالجة، السبب بيظهر في TestFlight › Build Uploads لما تدوس على «Failed».
   - بعدها تقدر تجربه على آيفونك من تطبيق TestFlight.
7. **إرسال للمراجعة.** املأ الصفحة باللي تحت، وارفع الصور (القسم ٤)، واختار البناء، ثم **Add for Review** و**Submit**. الخطوة دي إنت اللي تعملها.

## ٢. صفحة التطبيق (جاهزة للنسخ)

**إزاي البحث في App Store بيشتغل:** Apple بيقرا **الاسم** و**الـ Subtitle** و**الـ Keywords** بس، والاسم هو الأقوى. الوصف والـ Promotional Text **مش** بيدخلوا في البحث. وكل كلمة بتتحسب مرة واحدة: لو موجودة في الاسم أو الـ Subtitle، تكرارها في الـ Keywords خسارة مكان.

**Name** (٣٠ حرف كحد أقصى، والمكتوب ٢٤):
```
غَرْس: قرآن وأذان وأذكار
```
الاسم القديم `غَرْس - Ghars` مكانه ضايع على كلمة إنجليزي. تقدر تغيّر الاسم مع أي نسخة جديدة تبعتها للمراجعة.

**Subtitle** (٣٠، والمكتوب ٢٩):
```
مواقيت الصلاة والمصحف والقبلة
```

**Promotional Text** (١٧٠):
مجاني بالكامل لوجه الله: مصحف وتفسير، وأكثر من ١٥٠ قارئًا، ومواقيت الصلاة والأذان، والأذكار وحصن المسلم، وكتب الحديث، وركن للأطفال. بلا إعلانات ولا حساب.

**Keywords** (١٠٠، والمكتوب ١٠٠ بالظبط، من غير مسافات بعد الفواصل):
```
قران,اذان,اذكار,غرس,حصن,المسلم,دعاء,ادعية,تفسير,حديث,تسبيح,سبحة,رمضان,امساكية,ختمة,تلاوة,اسلامي,زكاة
```
- `قران` و`اذان` و`اذكار` من غير همزة **مقصودة**: أغلب الناس بتكتب كده في البحث، والاسم فيه الشكل الصح بالهمزة. كده الاتنين متغطيين.
- `غرس` من غير تشكيل، لأن اللي بيدوّر باسم التطبيق مش هيكتب الفتحة والسكون.
- ممنوع تحط أسماء تطبيقات تانية (Apple بيرفض ده، قاعدة 2.3.7).

### لغات زيادة = خانات كلمات بحث زيادة
كل دولة في App Store بتقرا لغتها الأساسية **ولغة أو اتنين جنبها**. السعودية ومصر بيقروا **English (U.K.)** جنب العربي، ومصر بتقرا **French** كمان ([جدول Apple](https://developer.apple.com/help/app-store-connect/reference/app-information/app-store-localizations)). يعني كل لغة بتضيفها هي ١٠٠ حرف كلمات بحث زيادة في الدول العربية، والمستخدم العربي بيفضل يشوف الصفحة بالعربي.

تضيف اللغة من App Store Connect › صفحة النسخة › القايمة اللي فوق على اليمين (مكتوب فيها **Arabic**) › Add Localization.

| اللغة | فايدتها | كلمات البحث فيها |
|---|---|---|
| English (U.K.) | بتتقري في السعودية ومصر والإمارات وغيرهم | **كلمات عربي** للبحث الطويل (دعاء للميت، أذكار الصباح…) |
| English (U.S.) | أمريكا ودول كتير بتتكلم إنجليزي | إنجليزي (Quran, prayer times…) |
| French | مصر والمغرب العربي وفرنسا | فرنساوي |

#### English (U.K.)
**Name:** `Ghars: Muslim Quran & Prayer` | **Subtitle:** `Adhan, Azkar, Qibla & Duas`

> Apple رفض `Ghars: Quran, Athan & Azkar` وكمان `Ghars: Quran, Adhan & Azkar` و`Ghars: Holy Quran & Adhan`، وقال إنهم «already being used». فالأسماء اللي هنا هي اللي اتقبلت فعلًا يوم ٩ ديسمبر ٢٠٢٦، ومحطوطة في App Store Connect.

**Keywords** (١٠٠، عربي **عن قصد**، لأن اللي بيقرا الخانة دي في الدول العربية هو البحث بالعربي):
```
الصباح,المساء,النوم,للميت,متوفي,صدقة,جارية,الكرسي,الكهف,رقية,شرعية,اطفال,قبلة,مسبحة,الكريم,مسلم,جمعة
```
الكلمات دي بتتركّب مع كلمات العربي في البحث، فتغطي مثلًا «اذكار الصباح»، «اذكار المساء»، «دعاء للميت»، «صدقة جارية»، «آية الكرسي»، «سورة الكهف»، «الرقية الشرعية»، «القرآن الكريم»، «اذكار اطفال». البحثات الطويلة دي **المنافسة فيها أقل بكتير** من «قرآن» لوحدها، وده المكان اللي تطبيق جديد يقدر يطلع فيه الأول.

**Description و Promotional Text:** نفس الإنجليزي اللي تحت.

#### English (U.S.)

**Name** (٢٧):
```
Ghars: Quran, Azan & Adhkar
```
**Subtitle** (٢٦):
```
Prayer Times, Qibla & Duas
```
**Keywords** (٩٩):
```
muslim,islam,islamic,adhan,athan,azkar,salah,salat,namaz,dua,tasbih,hadith,tafsir,mushaf,ramadan
```
**Description:** استخدم الوصف الإنجليزي من `docs/google-play.md`، من غير الإيموجي، واشيل منه «home-screen widget» لأن الويدجت مش موجودة على آيفون.
**Promotional Text:**
Completely free for the sake of Allah: Quran with tafsir, 150+ reciters, prayer times and athan, azkar and Hisnul Muslim, hadith and a kids corner. No ads, no account.

#### French
**Name**: `Ghars : Saint Coran et Adhan`
**Subtitle** (٣٠): `Heures de prière, Qibla, Douas`
**Keywords** (٩٥):
```
musulman,islam,islamique,priere,salat,azan,athan,azkar,dua,tasbih,hadith,tafsir,ramadan,mosquee
```
**Description:** ترجمة الوصف الإنجليزي، وأول سطر فيها: «L'interface de l'application est en arabe.» علشان محدش ينزّله ويفتكره بالفرنساوي ويقيّمه وحش.

### حدث رمضان (In-App Event)
الأحداث بتظهر **في نتايج البحث نفسها** وفي صفحة Today، وده من أقوى الحاجات في موسم رمضان (رمضان ١٤٤٨ بيبدأ حوالي ٨ فبراير ٢٠٢٧).
من App Store Connect › التطبيق › In-App Events › **+**. تقدر تنشره قبل بدايته بـ ١٤ يوم، وأقصى مدة ليه ٣١ يوم.
- **Event Name** (٣٠): `رمضان: الإمساكية والختمة`
- **Short Description** (٥٠): `مواعيد السحور والإفطار، وخطة لختم القرآن في رمضان`
- **Long Description** (١٢٠): `إمساكية رمضان لمدينتك، وتنبيه الإفطار مع أذان المغرب، وخطة ختمة يومية، وأذكار الصيام وأدعية رمضان. مجانًا بلا إعلانات.`
- **Badge:** Special Event. **Purpose:** Attract new users.
- **صورة الحدث:** 1920×1080 (ومن غير كلام كتير عليها). صورة الإمساكية من التطبيق مع اللوجو.
- **Deep link:** سيبه فاضي، والحدث هيفتح التطبيق على الرئيسية.

### صفحات مخصصة بكلمات بحث (Custom Product Pages)
من سنة ٢٠٢٥ تقدر تربط **صفحة متجر تانية** بكلمات بحث معينة، فاللي بيدوّر بيها يشوف صور تخص اللي بيدوّر عليه. الكلمات لازم تكون موجودة أصلًا في خانات Keywords اللي فوق.
- صفحة **«أدعية للميت»**: صور شاشة أحبابنا وأدعية المتوفين، وكلماتها: للميت، متوفي، صدقة، جارية.
- صفحة **«ركن الأطفال»**: صور شاشات الأطفال، وكلماتها: اطفال.
- صفحة **«رمضان»**: الإمساكية والختمة، وكلماتها: رمضان، امساكية، ختمة.

من App Store Connect › التطبيق، افتح **Custom Product Pages** من القايمة الجانبية ودوس **+**. بعد ما Apple يوافق على الصفحة، اختار **Keywords** وعلّم عليها.

**Description:**

غَرْس — ازرع اليوم ما تحصده غدًا

تطبيق إسلامي شامل، مجاني بالكامل لوجه الله تعالى: بلا إعلانات، ولا اشتراكات، ولا تبرعات، ولا حساب.

القرآن الكريم
• المصحف كاملًا، مع التفسير والبحث في كل آية
• الاستماع لأكثر من ١٥٠ قارئًا بروايات متعددة
• الختمة والورد اليومي وإحصاءات القراءة والتسميع بالكتابة
• موضوعات القرآن: ٢٢ كتابًا، منها الجنة والنار والتوبة والعلم وقصص الأنبياء، ومع كلٍّ اختبار

الصلاة
• مواقيت الصلاة حسب موقعك وطريقة الحساب التي تختارها، وإمساكية رمضان
• تنبيه الأذان وتنبيه قبل الصلاة وقبل الإقامة
• اتجاه القبلة والمساجد القريبة

الأذكار والأدعية
• أذكار الصباح والمساء والنوم، وحصن المسلم كاملًا
• موسوعة الأدعية من القرآن والسنة، ودعواتك الخاصة
• المسبحة، والتذكير بالصلاة على النبي صلى الله عليه وسلم

العلم النافع
• كتب الحديث مع البحث، والمكتبة الإسلامية
• قصص الأنبياء والصحابة والسيرة، وهل تعلم؟
• دروس من قنوات العلماء والقرّاء

أحبابنا
• أدعية للمتوفين، وأضف أسماء من فقدتهم ليدعو لهم المسلمون

أدوات
• حاسبة الزكاة، وحاسبة المواريث، والكفارات، ومحوّل التاريخ الهجري، ودليل العمرة والحج

ركن الأطفال
• حروف وقصص وألعاب وأذكار للصغار

الخصوصية: لا نطلب حسابًا ولا نتتبعك، وبياناتك تبقى على جهازك.

**Category:** Primary: Lifestyle. Secondary: Education.

**Privacy Policy URL:** https://sadaqa-zeta.vercel.app/privacy

**Support URL:** محتاج صفحة فيها وسيلة تواصل، زي بريد للدعم. (لسه ما اتحددش.)

## ٣. أسئلة App Store Connect

**App Privacy** (Data Collection: Yes):

| النوع | الاستخدام | Linked to user | Tracking |
|---|---|---|---|
| User Content › Other User Content (الأسماء المنشورة في «ادع للجميع») | App Functionality | No | No |
| Identifiers › Device ID (معرّف عشوائي) | App Functionality | No | No |
| Diagnostics › Crash Data | App Functionality | No | No |
| Location › Precise Location (لاسم المدينة والمساجد القريبة) | App Functionality | No | No |

**باقي الأسئلة:**
- **Age Rating:** User-generated content: Yes، والمحتوى أسماء متوفين بس، ومعاها زر إبلاغ. كتب الحديث والمكتبة فيها أبواب عن الغزوات والسلاح، وأبواب فقه للكبار. علشان كده اخترنا Infrequent في Mature or Suggestive Themes وRealistic Violence وGuns or Other Weapons، وباقي الأسئلة None/No. التصنيف طلع 13+.
- **السعر والدول:** مجاني ($0.00) في ١٧٤ دولة، كلها ما عدا الصين. الصين بتطلب تصريح للمحتوى الديني، وتقييم أمني، وإقرار AIGC.
- **Sign-in required:** لازم تكون مش متعلّمة، لأن التطبيق مفيهوش تسجيل دخول.
- **الوصف:** App Store بيرفض الرمز ﷺ (U+FDFA)، فاكتب «صلى الله عليه وسلم».
- **Content Rights:** التطبيق بيعرض محتوى من أطراف تانية: تلاوات من Internet Archive وmp3quran، وقنوات YouTube في مشغل YouTube نفسه، والمصادر مذكورة في الشاشات.
- **Encryption:** متجاوَب عليه في Info.plist (`ITSAppUsesNonExemptEncryption = NO`)، فمش هيتسأل.
- **الاتحاد الأوروبي (DSA):** لو هتنزّله في أوروبا، اختار إنك non-trader، لأن التطبيق مجاني ومفيهوش أي تجارة.

**App Review Information › Notes** (بالإنجليزي للمراجِع):

> Ghars is a free Islamic app (Quran, prayer times, adhkar, hadith). No login is required, and every feature works without an account.
> - Location is optional: it is used for prayer times, the qibla and nearby mosques. Without it, the user picks a city by name.
> - User-generated content: the only thing users can publish is the name of a departed relative in «ادع للجميع» (the أحبابنا tab), so other users pray for them. Every published name has a report button (⋮ › «إبلاغ عن اسم غير لائق أو مكرر»); reported names are reviewed and removed in our admin dashboard.
> - Notifications: the adhan alert plays the first 30 seconds of the call to prayer.
> - Recitations stream from the Internet Archive and mp3quran.net; lessons are YouTube channels shown in YouTube's own player.

## ٤. صور المتجر
- **الصور الجاهزة** في `E:\New folder (4)\app-store\screenshots`: ٩ صور، 1320×2868، ولكل صورة عنوان بخط Cairo فوق شاشة التطبيق.
- **المقاس المطلوب دلوقتي** هو «iPhone with Dynamic Island (medium display)»، يعني 6.1/6.3 بوصة. النسخة بالمقاس ده في `app-store\screenshots-6.3` (1206×2622، متصغّرة من اللي فوق).
  - من App Store Connect افتح صفحة النسخة، واختار تبويب **App Previews and Screenshots**، واسحب صور `screenshots-6.3` بالترتيب.
  - التبويب ده مش بيظهر لو الشاشة ضيقة؛ وسّع نافذة المتصفح.
  - مقاس 6.9 بوصة بقى اختياري. لو حبيت تحطه، استخدم الصور الأصلية (1320×2868) من Media Manager › iPhone with Dynamic Island (large display).
- **الصور الخام** من غير عناوين في `app-store\raw`.
- **إعادة التصوير** (لو الشاشات اتغيرت):
  1. من Actions شغّل **iOS screenshots**. بيفتح التطبيق على محاكي iPhone 17 Pro Max بتوقيت مكة، ويصوّر الشاشات المذكورة في `test_driver/shots_test.dart`.
  2. الصور بتطلع في الـ artifact اسمه `screenshots`.
  3. لعمل العناوين: من مجلد `sadaqa` شغّل `node scripts/make-store-shots.mjs <مجلد الصور الخام> <مجلد الناتج>`. العناوين نفسها مكتوبة في السكريبت ده.

### حدث «ختمة رمضان» (In-App Event)
- اللي منزّل التطبيق مش بيشوف الصور في البحث، بيشوف كارت الحدث لو فيه حدث شغال.
- الصور والنص والتواريخ في `app-store\حدث ختمة رمضان`. الصور بيرسمها `promo/tools/make-ramadan-event.mjs` (من غير كلام ولا لوجو، ده شرط Apple).
- الرابط `ghars://ramadan` شغال من نسخة 1.66.0، فالنسخة لازم تنزل على المتجر قبل ما الحدث يظهر.
- الحدث أقصاه ٣١ يوم، وبيظهر قبل بدايته بـ١٤ يوم على الأكتر، وبيتراجع لوحده من غير نسخة جديدة.

## ٥. الفرق بين آيفون وأندرويد
- **الأذان:** آيفون بيسمح بصوت تنبيه أقل من ٣٠ ثانية بس. فالأذان بيبقى أول نص دقيقة، وبيتجهز أسبوع قدّام، وكل ما تفتح التطبيق بيتجدد.
- **«الأذان والمؤذن» على آيفون:**
  - تختار المؤذن لكل الصلوات، أو للفجر، أو لكل صلاة لوحدها. كل صلاة كمان ممكن تخليها من غير أذان.
  - التطبيق بيحمّل التسجيل، ويعمل من أول ٢٩ ثانية فيه صوت تنبيه في `Library/Sounds/m_<id>.caf`، والكود ده في `AppDelegate.swift`.
  - تختار صوت التنبيه قبل الأذان وقبل الإقامة.
  - دعاء ما بعد الأذان بيظهر في إشعار الأذان.
  - لو دست على تنبيه الأذان في خلال ٥ دقايق، التطبيق بيكمّل الأذان من مكان ما وقف، وبيظهر شريط فيه زرار «إيقاف».
- **التنبيهات المنتظرة:** آيفون بيحتفظ بـ ٦٤ بس. علشان كده الأذان واخد الأولوية، والتذكيرات التانية بتملا الباقي.
- **«صلّي على محمد ﷺ»:** تنبيه واحد بيتكرر، ومبيقفش بالليل. توقّفه من الإعدادات أو من وضع التركيز في آيفون.
- **مش موجود على آيفون:** منبهات الصلاة اللي بترن لحد ما توقفها، والأذان كامل مع التنبيه، و«تنبيهاتي الخاصة»، وفحص وسجل التنبيهات، والتذكيرات المتنوعة كل كام دقيقة، وويدجت الشاشة الرئيسية. دول كلهم مبنيين على خدمات أندرويد.
